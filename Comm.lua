local _, ns = ...
local L = ns.L

-- Partage des métiers avec la guilde et les amis, par messages d'addon.
--
-- Ce qui est envoyé : classe, faction, niveau de chaque métier, recettes apprises
-- et objets verrouillés du personnage actif. Rien n'est envoyé si les deux options
-- de partage sont décochées (c'est le réglage par défaut).
--
-- Protocole (préfixe "UsedIn", champs séparés par « ; », nombres en base 36) :
--   Q                        demande de profil
--   H;seq;classe;faction;métiers   début de profil (métiers = "id:niveau,...")
--   R;seq;recettes           recettes apprises (plusieurs messages si besoin)
--   K;seq;objets             objets verrouillés
--   E;seq                    fin de profil
--
-- Déroulé, inspiré d'Attune (sondage de la guilde à la connexion, réponses en messages
-- privés, un message à la fois) et d'OpenMap (« bonjour » aux amis qui se connectent,
-- amis Battle.net via BNSendGameData, rien en instance, valeurs secrètes ignorées) :
--   connexion  -> profil envoyé une fois à la guilde, puis Q à la guilde et à chaque ami
--                 connecté (personnage ou Battle.net) ;
--   Q reçu     -> réponse privée avec notre profil ; si c'est un ami dont on n'a pas de
--                 profil récent, on lui renvoie un Q pour avoir le sien ;
--   changement -> métier appris, recettes enregistrées ou verrouillage : profil renvoyé
--                 une minute plus tard (les changements sont regroupés).
--
-- Limites : le jeu limite le débit des messages d'addon (on envoie au plus un message
-- par seconde), seuls les joueurs connectés qui ont UsedIn répondent, et les données
-- reçues datent de leur dernier envoi.

local PREFIX = "UsedIn"
local PROTOCOL = "1"
local SEND_INTERVAL = 1.1     -- secondes entre deux messages
local CHUNK = 200             -- caractères utiles par message
local REPLY_COOLDOWN = 300    -- on ne répond pas plus d'une fois par 5 min au même joueur
local MAX_AGE = 30 * 86400    -- profils oubliés au bout de 30 jours
local FRESH = 600             -- un profil de moins de 10 min n'est pas redemandé
local SYNC_COOLDOWN = 300     -- synchro manuelle : une fois toutes les 5 min (comme REPLY_COOLDOWN)

-- Base 36 ---------------------------------------------------------------------------

local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function Encode(n)
    n = math.floor(n)
    if n == 0 then return "0" end
    local out = ""
    while n > 0 do
        local d = n % 36
        out = DIGITS:sub(d + 1, d + 1) .. out
        n = math.floor(n / 36)
    end
    return out
end
local function Decode(s) return tonumber(s, 36) end

-- File d'envoi ----------------------------------------------------------------------

local queue, ticker = {}, nil

local function Pump()
    local msg = table.remove(queue, 1)
    if not msg then
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    -- En instance, Midnight/Forever peut bloquer les messages d'addon : on n'envoie rien.
    if IsInInstance() then return end
    if msg.bn then
        if BNSendGameData then pcall(BNSendGameData, msg.bn, PREFIX, msg.text) end
    else
        pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg.text, msg.channel, msg.target)
    end
end

-- dest : { channel = "GUILD" } ou { channel = "WHISPER", target = nom } ou { bn = id de compte de jeu }
local function Queue(text, dest)
    table.insert(queue, { text = text, channel = dest.channel, target = dest.target, bn = dest.bn })
    if not ticker then ticker = C_Timer.NewTicker(SEND_INTERVAL, Pump) end
end

-- Envoi du profil -------------------------------------------------------------------

local function Chunked(kind, seq, list, dest)
    local line = ""
    for _, value in ipairs(list) do
        local piece = Encode(value)
        if #line + #piece + 1 > CHUNK then
            Queue(string.format("%s;%s;%s", kind, seq, line), dest)
            line = ""
        end
        line = line == "" and piece or string.format("%s,%s", line, piece)
    end
    if line ~= "" then Queue(string.format("%s;%s;%s", kind, seq, line), dest) end
end

local function SendProfile(dest)
    local c = ns.CurrentChar()
    local seq = Encode(math.random(1, 1295))
    local profs = {}
    for skillLine, rank in pairs(c.profs) do
        if type(rank) == "number" then
            table.insert(profs, string.format("%s:%s", Encode(skillLine), Encode(rank)))
        end
    end
    Queue(string.format("H;%s;%s;%s;%s;%s", seq, PROTOCOL, c.class or "", c.faction or "", table.concat(profs, ",")), dest)

    local learned = {}
    for key in pairs(c.learned) do
        local r = ns.byKey[key]
        if r and r.recipeID then table.insert(learned, r.recipeID) end
    end
    Chunked("R", seq, learned, dest)
    Chunked("K", seq, ns.CharLockedItems(c), dest)
    Queue(string.format("E;%s", seq), dest)
end

local function IsSecret(v) return issecretvalue and issecretvalue(v) end

-- Amis connectés : personnages de la liste d'amis, et amis Battle.net qui jouent à Forever.
-- Renvoie une table nom complet -> destination.
local function OnlineFriends()
    local list = {}
    if C_FriendList and C_FriendList.GetNumFriends then
        for i = 1, C_FriendList.GetNumFriends() do
            local info = C_FriendList.GetFriendInfoByIndex(i)
            if info and info.connected and info.name then
                list[info.name] = { channel = "WHISPER", target = info.name }
            end
        end
    end
    if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
        for i = 1, (BNGetNumFriends() or 0) do
            local account = C_BattleNet.GetFriendAccountInfo(i)
            local g = account and account.gameAccountInfo
            if g and g.isOnline and g.clientProgram == (BNET_CLIENT_WOW or "WoW")
                and (not WOW_PROJECT_ID or g.wowProjectID == WOW_PROJECT_ID)
                and g.characterName and g.gameAccountID then
                local full = g.realmName and g.realmName ~= "" and string.format("%s-%s", g.characterName, g.realmName) or g.characterName
                list[full] = { bn = g.gameAccountID }
            end
        end
    end
    return list
end

local function IsFriend(name)
    if not (C_FriendList and C_FriendList.GetFriendInfo) then return false end
    return C_FriendList.GetFriendInfo(Ambiguate(name, "none")) ~= nil
end

local function IsGuildmate(name)
    return IsInGuild() and UnitIsInMyGuild and UnitIsInMyGuild(Ambiguate(name, "none")) or false
end

local known = {}   -- amis déjà salués pendant cette session
local users = {}   -- amis dont on a reçu un message (ils ont UsedIn) : nom -> destination

-- Ami qui vient de se connecter : on le salue avec un Q.
-- Un ami de la guilde reçoit déjà tout par la guilde.
local function GreetNewFriends()
    local s = UsedInDB.settings
    if not s.shareFriends or IsInInstance() then return end
    for full, dest in pairs(OnlineFriends()) do
        if not known[full] and not (s.shareGuild and IsGuildmate(full)) then
            known[full] = true
            Queue("Q", dest)
        end
    end
end

-- initial = true à la connexion : profil à la guilde + demandes (Q) à la guilde et aux amis.
-- Sinon (mise à jour) : profil à la guilde et aux amis qui ont UsedIn.
local didInitial = false
function ns.BroadcastProfile(initial)
    local s = UsedInDB.settings
    if IsInInstance() then return end
    -- Le partage vient d'être activé : on fait le premier tour complet.
    if not didInitial then initial = true end
    if initial and (s.shareGuild or s.shareFriends) then didInitial = true end
    if s.shareGuild and IsInGuild() then
        SendProfile({ channel = "GUILD" })
        if initial then Queue("Q", { channel = "GUILD" }) end
    end
    if s.shareFriends then
        if initial then
            GreetNewFriends()
        else
            for full, dest in pairs(users) do
                if not (s.shareGuild and IsGuildmate(full)) then SendProfile(dest) end
            end
        end
    end
end

-- Réception -------------------------------------------------------------------------

local pending = {}      -- profils en cours de réception, par expéditeur
local lastReply = {}    -- dernière réponse envoyée, par expéditeur

-- Découpe "a;b;;c" en { "a", "b", "", "c" } (sans dépendre du comportement de gmatch).
local function Split(text)
    local parts, start = {}, 1
    while true do
        local i = string.find(text, ";", start, true)
        if not i then
            table.insert(parts, string.sub(text, start))
            return parts
        end
        table.insert(parts, string.sub(text, start, i - 1))
        start = i + 1
    end
end

local function DecodeList(text, into, mapper)
    for piece in string.gmatch(text or "", "[^,]+") do
        local value = Decode(piece)
        if value then
            local key, v = mapper(value)
            if key then into[key] = v end
        end
    end
end

-- On n'accepte que la guilde (option guilde) et les amis (option amis).
local function Accepted(channel, sender, bn)
    local s = UsedInDB.settings
    if bn then return s.shareFriends end
    if channel == "GUILD" then return s.shareGuild end
    if channel == "WHISPER" then
        return (s.shareFriends and IsFriend(sender)) or (s.shareGuild and IsGuildmate(sender))
    end
    return false
end

-- bn : id de compte de jeu Battle.net si le message vient de BNSendGameData.
local function OnMessage(text, channel, sender, bn)
    local me = string.format("%s-%s", UnitName("player"), GetNormalizedRealmName() or "")
    -- Sur Forever, l'expéditeur peut arriver sous la forme « Prénom Nom » même après
    -- Ambiguate (constaté par Questie) : on compare aussi avec GetUnitName.
    if sender == me or sender == GetUnitName("player") or Ambiguate(sender, "none") == UnitName("player") then return end
    if not Accepted(channel, sender, bn) then return end
    local replyTo = bn and { bn = bn } or { channel = "WHISPER", target = sender }
    if channel ~= "GUILD" then users[sender] = replyTo end

    local f = Split(text)
    local kind = f[1]
    if kind == "Q" then
        if GetTime() - (lastReply[sender] or -REPLY_COOLDOWN) >= REPLY_COOLDOWN then
            lastReply[sender] = GetTime()
            SendProfile(replyTo)
            -- Un ami qui nous salue : on demande son profil si le nôtre est vieux.
            local cached = UsedInDB.remote[sender]
            if channel ~= "GUILD" and not (cached and time() - (cached.time or 0) < FRESH) then
                known[sender] = true
                Queue("Q", replyTo)
            end
        end
    elseif kind == "H" and f[3] == PROTOCOL then
        local p = { seq = f[2], class = f[4], faction = f[5], profs = {}, learned = {}, locked = {} }
        for pair in string.gmatch(f[6] or "", "[^,]+") do
            local skill, rank = pair:match("^(%w+):(%w+)$")
            if skill then p.profs[Decode(skill)] = Decode(rank) end
        end
        pending[sender] = p
    elseif kind == "R" or kind == "K" then
        local p = pending[sender]
        if not p or p.seq ~= f[2] then return end
        if kind == "R" then
            DecodeList(f[3], p.learned, function(id)
                local r = ns.byRecipeID[id]
                return r and r.key, true
            end)
        else
            DecodeList(f[3], p.locked, function(id) return id, true end)
        end
    elseif kind == "E" then
        local p = pending[sender]
        if not p or p.seq ~= f[2] then return end
        pending[sender] = nil
        UsedInDB.remote[sender] = {
            name = Ambiguate(sender, "none"),
            fullName = sender,
            class = p.class, faction = p.faction,
            profs = p.profs, learned = p.learned, locked = p.locked,
            source = (channel == "GUILD" or (not bn and IsGuildmate(sender))) and "guild" or "friend",
            time = time(),
        }
        if ns.RefreshMailPanel then ns.RefreshMailPanel() end
    end
end

local function Prune()
    local now = time()
    for name, p in pairs(UsedInDB.remote) do
        if not p.time or now - p.time > MAX_AGE then UsedInDB.remote[name] = nil end
    end
end

-- Événements ------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:RegisterEvent("BN_CHAT_MSG_ADDON")
frame:RegisterEvent("FRIENDLIST_UPDATE")
frame:RegisterEvent("BN_FRIEND_INFO_CHANGED")
local greetPending = false
frame:SetScript("OnEvent", function(_, event, prefix, text, channel, sender)
    if event == "PLAYER_LOGIN" then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        Prune()
        -- On laisse le temps à la liste d'amis et à la guilde de se charger.
        C_Timer.After(15, function() ns.BroadcastProfile(true) end)
    elseif event == "CHAT_MSG_ADDON" and prefix == PREFIX then
        if IsSecret(text) or IsSecret(sender) or IsSecret(channel) or type(text) ~= "string" then return end
        pcall(OnMessage, text, channel, sender)
    elseif event == "BN_CHAT_MSG_ADDON" and prefix == PREFIX then
        -- Arguments : préfixe, texte, canal, id du compte de jeu de l'expéditeur.
        local id = sender
        if IsSecret(text) or IsSecret(id) or type(text) ~= "string" or type(id) ~= "number" then return end
        local g = C_BattleNet and C_BattleNet.GetGameAccountInfoByID and C_BattleNet.GetGameAccountInfoByID(id)
        if not (g and g.characterName) then return end
        local full = g.realmName and g.realmName ~= "" and string.format("%s-%s", g.characterName, g.realmName) or g.characterName
        pcall(OnMessage, text, "WHISPER", full, id)
    elseif event == "FRIENDLIST_UPDATE" or event == "BN_FRIEND_INFO_CHANGED" then
        -- Regroupe les mises à jour de la liste d'amis (elles arrivent en rafale).
        if greetPending then return end
        greetPending = true
        C_Timer.After(10, function()
            greetPending = false
            GreetNewFriends()
        end)
    end
end)

-- Renvoi après un changement de métier ou de verrouillage, regroupé sur une minute.
local resendPending = false
function ns.QueueProfileBroadcast()
    local s = UsedInDB.settings
    if resendPending or not (s.shareGuild or s.shareFriends) then return end
    resendPending = true
    C_Timer.After(60, function()
        resendPending = false
        ns.BroadcastProfile()
    end)
end

-- Âge lisible d'un profil reçu (« 3 j », « 2 h », « 5 min »).
function ns.ProfileAge(p)
    local age = time() - (p.time or time())
    if age >= 86400 then return string.format(L.AGE_DAYS, math.floor(age / 86400)) end
    if age >= 3600 then return string.format(L.AGE_HOURS, math.floor(age / 3600)) end
    return string.format(L.AGE_MINUTES, math.max(1, math.floor(age / 60)))
end

-- Synchro manuelle (bouton du panneau du courrier) ------------------------------------

local lastSync = nil

-- Secondes avant la prochaine synchro possible (0 = possible tout de suite).
function ns.SyncCooldown()
    if not lastSync then return 0 end
    return math.max(0, SYNC_COOLDOWN - (GetTime() - lastSync))
end

-- Redemande les profils à la guilde et à tous les amis connectés, et envoie le nôtre
-- à la guilde. Les autres ne répondent qu'une fois par 5 min au même joueur.
function ns.ForceSync()
    local s = UsedInDB.settings
    if not (s.shareGuild or s.shareFriends) or IsInInstance() or ns.SyncCooldown() > 0 then
        return false
    end
    lastSync = GetTime()
    didInitial = true
    if s.shareGuild and IsInGuild() then
        SendProfile({ channel = "GUILD" })
        Queue("Q", { channel = "GUILD" })
    end
    if s.shareFriends then
        for full, dest in pairs(OnlineFriends()) do
            if not (s.shareGuild and IsGuildmate(full)) then
                known[full] = true
                Queue("Q", dest)
            end
        end
    end
    return true
end

-- Heure (time()) du profil partagé le plus récent, ou nil.
function ns.LastProfileTime()
    local newest
    for _, p in pairs(UsedInDB.remote) do
        if p.time and (not newest or p.time > newest) then newest = p.time end
    end
    return newest
end
