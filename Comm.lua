local _, ns = ...
local L = ns.L

-- Profession sharing with the guild and friends, through addon messages.
--
-- What is sent: class, faction, level of each profession, learned recipes and
-- wished items of the active character. Locked items stay private: never sent.
-- Nothing is sent when both sharing options are unchecked (both are on by default).
--
-- Protocol (prefix "UsedIn", fields separated by ";", numbers in base 36):
--   Q                        profile request
--   H;seq;class;faction;profs      profile start (profs = "id:level,...")
--   R;seq;recipes            learned recipes (several messages if needed)
--   W;seq;items              wished items (UsedIn 0.3.4+)
--   L;seq;skill;data;label   profession link of one profession (UsedIn 0.3.9+):
--                            data = "trade:GUID:spell:skillLine", label = its name
--   K;seq;items              locked items, sent by 0.3.3 and older: ignored
--   E;seq                    profile end
--
-- Flow, inspired by Attune (guild poll at login, whispered replies, one message at
-- a time) and OpenMap ("hello" to friends who log in, Battle.net friends through
-- BNSendGameData, nothing in instances, secret values ignored):
--   login      -> profile sent once to the guild, then Q to the guild and to each
--                 online friend (character or Battle.net);
--   Q received -> whispered reply with our profile; if it's a friend without a
--                 recent profile, send them a Q back to get theirs;
--   change     -> profession learned, recipes saved or wish changed: profile sent
--                 again one minute later (changes are batched).
--
-- Limits: the game throttles addon messages (at most one message per second is
-- sent), only online players with UsedIn answer, and received data is as old as
-- their last send.

local PREFIX = "UsedIn"
local PROTOCOL = "1"
local SEND_INTERVAL = 1.1     -- seconds between two messages
local CHUNK = 200             -- payload characters per message
local REPLY_COOLDOWN = 300    -- reply at most once every 5 min to the same player
local MAX_AGE = 30 * 86400    -- profiles dropped after 30 days
local FRESH = 600             -- a profile under 10 min old is not requested again
local SYNC_COOLDOWN = 300     -- manual sync: once every 5 min (same as REPLY_COOLDOWN)

-- Limits on what other players can make us store or send (forged or huge messages).
local MAX_QUEUE = 300         -- messages waiting to be sent
local MAX_REMOTE = 1000       -- shared profiles kept
local MAX_WISHED = 1000       -- wished items per profile
local MAX_ALTS = 50           -- other characters per Battle.net friend
local FACTIONS = { Alliance = true, Horde = true, Neutral = true }

-- A character name received from another player: kept only if it looks like one.
-- No "|" (WoW escape codes: colors, textures, links), no control or separator characters.
local function CleanName(name)
    if type(name) ~= "string" or #name < 2 or #name > 48 then return nil end
    if name:find("[%c|;,/]") then return nil end
    return name
end

-- Class token ("MAGE") and faction received from another player.
local function CleanClass(class)
    return type(class) == "string" and #class <= 20 and class:match("^%u+$") or nil
end

local function ValidID(n)
    return n and n >= 1 and n <= 10000000 and n == math.floor(n)
end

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

-- Send queue -----------------------------------------------------------------------

local queue, ticker = {}, nil

local function Pump()
    local msg = table.remove(queue, 1)
    if not msg then
        if ticker then ticker:Cancel(); ticker = nil end
        return
    end
    -- In instances, Midnight/Forever can block addon messages: send nothing.
    if IsInInstance() then return end
    if msg.bn then
        if BNSendGameData then pcall(BNSendGameData, msg.bn, PREFIX, msg.text) end
    else
        pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg.text, msg.channel, msg.target)
    end
end

-- dest: { channel = "GUILD" } or { channel = "WHISPER", target = name } or { bn = game account id }
local function Queue(text, dest)
    if #queue >= MAX_QUEUE then return end
    table.insert(queue, { text = text, channel = dest.channel, target = dest.target, bn = dest.bn })
    if not ticker then ticker = C_Timer.NewTicker(SEND_INTERVAL, Pump) end
end

-- Profile sending ------------------------------------------------------------------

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
    -- Last field: our own "Name-Realm". Battle.net messages don't always give the
    -- character name, and older versions ignore extra fields.
    local realm = ns.MyRealm()
    local self = realm ~= "" and string.format("%s-%s", ns.MyFullName(), realm) or ns.MyFullName()
    Queue(string.format("H;%s;%s;%s;%s;%s;%s", seq, PROTOCOL, c.class or "", c.faction or "",
        table.concat(profs, ","), self), dest)

    local learned = {}
    for key in pairs(c.learned) do
        local r = ns.byKey[key]
        if r and r.recipeID then table.insert(learned, r.recipeID) end
    end
    Chunked("R", seq, learned, dest)
    Chunked("W", seq, ns.CharWishedItems(c), dest)
    -- Battle.net friends only: our other characters ("Name/CLASS"), so the friend can
    -- list all of them under "Friends". Never sent to the guild.
    if dest.bn then
        local line = ""
        for _, other in pairs(UsedInDB.chars or {}) do
            local name = other.fullName or other.name
            if other ~= c and name and name ~= "" and other.class then
                local piece = string.format("%s/%s", name, other.class)
                if #line + #piece + 1 > CHUNK then
                    Queue(string.format("A;%s;%s", seq, line), dest)
                    line = ""
                end
                line = line == "" and piece or string.format("%s,%s", line, piece)
            end
        end
        if line ~= "" then Queue(string.format("A;%s;%s", seq, line), dest) end
    end
    -- Profession links (clickable in chat, read by FindMyCrafter). One short message
    -- each. Older versions have no "L" branch and ignore them.
    for skillLine, link in pairs(c.links or {}) do
        if c.profs[skillLine] and type(link) == "table" then
            local d, l = ns.CleanLinkData(link.d), ns.CleanLinkLabel(link.l)
            if d and l then
                Queue(string.format("L;%s;%s;%s;%s", seq, Encode(skillLine), d, l), dest)
            end
        end
    end
    Queue(string.format("E;%s", seq), dest)
end

local function IsSecret(v) return issecretvalue and issecretvalue(v) end


-- Online friends: characters on the friends list, and Battle.net friends playing Forever.
-- Returns a table full name -> destination.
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
            -- A friend can be online in several clients (Battle.net app, WoW...): look at
            -- every game account, not only the main one.
            local games = {}
            local n = C_BattleNet.GetFriendNumGameAccounts and C_BattleNet.GetFriendNumGameAccounts(i) or 0
            for j = 1, n do table.insert(games, C_BattleNet.GetFriendGameAccountInfo(i, j)) end
            if n == 0 then
                local account = C_BattleNet.GetFriendAccountInfo(i)
                table.insert(games, account and account.gameAccountInfo)
            end
            for _, g in ipairs(games) do
                -- Forever can report a friend in game with wowProjectID 0 (seen in game):
                -- accept 0 and nil too, a message to another WoW version just gets no answer.
                local project = g and g.wowProjectID
                if g and g.isOnline and g.clientProgram == (BNET_CLIENT_WOW or "WoW") and g.gameAccountID
                    and (not WOW_PROJECT_ID or not project or project == 0 or project == WOW_PROJECT_ID) then
                    local full
                    if not g.characterName or g.characterName == "" then
                        -- Forever often hides the character name: one key per game account.
                        full = string.format("bn%d", g.gameAccountID)
                    else
                        full = g.realmName and g.realmName ~= "" and string.format("%s-%s", g.characterName, g.realmName) or g.characterName
                    end
                    list[full] = { bn = g.gameAccountID }
                end
            end
        end
    end
    return list
end

-- Characters known to be on a Battle.net friend's account (normalized name -> true).
-- Forever's Battle.net API often gives no character name, so they are learned from
-- the profiles those friends send.
local function BnetChars()
    UsedInDB.bnChars = UsedInDB.bnChars or {}
    return UsedInDB.bnChars
end

local function IsFriend(name)
    if BnetChars()[(ns.NormalizeSender(name))] then return true end
    if not (C_FriendList and C_FriendList.GetFriendInfo) then return false end
    return C_FriendList.GetFriendInfo(Ambiguate(name, "none")) ~= nil
end
ns.IsFriend = IsFriend

-- Guild members by normalized "Name-Realm". UnitIsInMyGuild() only knows players
-- nearby or in the group, so the guild roster is the reference.
local roster = {}
local myGuildName -- our own full name as the guild roster gives it
local function UpdateRoster()
    wipe(roster)
    if not (IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo) then return end
    local guid = UnitGUID and UnitGUID("player")
    for i = 1, GetNumGuildMembers() do
        local name = GetGuildRosterInfo(i)
        if type(name) == "string" and not IsSecret(name) then
            roster[(ns.NormalizeSender(name))] = true
            local memberGuid = select(17, GetGuildRosterInfo(i))
            if guid and memberGuid == guid and not IsSecret(memberGuid) then
                myGuildName = select(2, ns.NormalizeSender(name))
                -- Saved so our other characters can send this one's full name.
                ns.CurrentChar().fullName = myGuildName
            end
        end
    end
end

-- Our character's full name. On Forever, UnitName("player") can give only the first
-- name ("Maze") while the guild and chat use "Maze Kean" (seen in game): take the
-- guild roster's name, else the longest name the game gives.
local function MyFullName()
    if myGuildName and myGuildName ~= "" then return myGuildName end
    local short = UnitName("player") or ""
    local full = GetUnitName and GetUnitName("player", false) or ""
    full = full:match("^(.-)%-") or full
    return #full > #short and full or short
end
ns.MyFullName = MyFullName

local function IsGuildmate(name)
    if not IsInGuild() then return false end
    if roster[(ns.NormalizeSender(name))] then return true end
    return UnitIsInMyGuild and UnitIsInMyGuild(Ambiguate(name, "none")) or false
end
ns.IsGuildmate = IsGuildmate

local known = {}   -- friends already greeted this session
local users = {}   -- friends we got a message from (they run UsedIn): name -> destination

-- A friend just logged in: greet them with a Q.
-- A friend in the guild already gets everything through the guild. Battle.net friends
-- are asked anyway: their answer is how we learn which guild members are friends.
local function GreetNewFriends()
    local s = UsedInDB.settings
    if not s.shareFriends or IsInInstance() then return end
    for full, dest in pairs(OnlineFriends()) do
        if not known[full] and (dest.bn or not (s.shareGuild and IsGuildmate(full))) then
            known[full] = true
            Queue("Q", dest)
        end
    end
end

-- initial = true at login: profile to the guild + requests (Q) to the guild and friends.
-- Otherwise (update): profile to the guild and to friends who run UsedIn.
local didInitial = false
function ns.BroadcastProfile(initial)
    local s = UsedInDB.settings
    if IsInInstance() then return end
    -- Sharing was just turned on: do the full first round.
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
                if (dest.bn or not (s.shareGuild and IsGuildmate(full))) then SendProfile(dest) end
            end
        end
    end
end

-- Receiving --------------------------------------------------------------------------

local pending = {}      -- profiles being received, per sender
local lastReply = {}    -- last reply sent, per sender

-- Split "a;b;;c" into { "a", "b", "", "c" } (without relying on gmatch behavior).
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

-- Only accept the guild (guild option) and friends (friends option).
local function Accepted(channel, sender, bn)
    local s = UsedInDB.settings
    if bn then return s.shareFriends end
    if channel == "GUILD" then return s.shareGuild end
    if channel == "WHISPER" then
        return (s.shareFriends and IsFriend(sender)) or (s.shareGuild and IsGuildmate(sender))
    end
    return false
end

-- "Name-Realm" with the realm in normalized form (no spaces or hyphens), so the same
-- player gets the same key from the guild, a whisper or Battle.net. Character names
-- have no hyphen (Forever names can have a space: "First Last").
-- A missing realm ("Name" or "Name-") means the player's own realm. Forever can have
-- no realm name at all: the key is then the name alone, never "Name-".
local function NormalizeSender(full)
    local name, realm = full:match("^(.-)%-(.*)$")
    if not name then name, realm = full, "" end
    realm = realm:gsub("[%s%-]", "")
    if realm == "" then realm = ns.MyRealm() end
    if realm == "" then return name, name end
    return string.format("%s-%s", name, realm), name
end
ns.NormalizeSender = NormalizeSender

-- Fingerprint of a profile, to recognize the same character without its name.
local function Signature(p)
    local profs, learned = {}, {}
    for id, rank in pairs(p.profs or {}) do table.insert(profs, string.format("%s:%s", id, rank)) end
    for key in pairs(p.learned or {}) do table.insert(learned, key) end
    table.sort(profs)
    table.sort(learned)
    if #learned == 0 then return nil end -- too common to identify anyone
    return string.format("%s|%s|%s|%s", p.class or "", p.faction or "",
        table.concat(profs, ","), table.concat(learned, ","))
end

-- Key of a known profile whose name is a longer form of this one ("Maze" -> "Maze Kean"),
-- same class and faction. UsedIn 0.3.2 could send only the first name.
local function LongerName(key, name, class, faction)
    local prefix = string.format("%s ", name)
    for k, other in pairs(UsedInDB.remote) do
        local otherName = select(2, NormalizeSender(k))
        if k ~= key and otherName:sub(1, #prefix) == prefix
            and other.class == class and other.faction == faction then
            return k, otherName
        end
    end
end

-- The other characters of a Battle.net friend's account (from their "A" messages):
-- marked as friends. A first name alone ("Mazie") is matched with a known full name
-- ("Mazie Kean") of the same class.
local function MarkAlts(alts)
    for _, alt in ipairs(alts or {}) do
        local key, name = NormalizeSender(alt.name)
        if not UsedInDB.remote[key] and not name:find(" ", 1, true) then
            local prefix = string.format("%s ", name)
            for k, other in pairs(UsedInDB.remote) do
                if select(2, NormalizeSender(k)):sub(1, #prefix) == prefix and other.class == alt.class then
                    key = k
                    break
                end
            end
        end
        BnetChars()[key] = true
        if UsedInDB.remote[key] then UsedInDB.remote[key].friend = true end
    end
end

-- bn: Battle.net game account id if the message comes from BNSendGameData.
local function OnMessage(text, channel, rawSender, bn)
    local sender, shortName = NormalizeSender(rawSender)
    local me = NormalizeSender(MyFullName())
    -- On Forever, the sender can come as "First Last" even after Ambiguate
    -- (seen by Questie): also compare with GetUnitName.
    if sender == me or rawSender == GetUnitName("player") or shortName == UnitName("player") or shortName == MyFullName() then return end
    if not Accepted(channel, rawSender, bn) then return end
    local replyTo = bn and { bn = bn } or { channel = "WHISPER", target = rawSender }
    if channel ~= "GUILD" then users[sender] = replyTo end

    local f = Split(text)
    local kind = f[1]
    if kind == "Q" then
        if GetTime() - (lastReply[sender] or -REPLY_COOLDOWN) >= REPLY_COOLDOWN then
            lastReply[sender] = GetTime()
            SendProfile(replyTo)
            -- A friend greets us: ask for their profile if ours is old.
            local cached = UsedInDB.remote[sender]
            if channel ~= "GUILD" and not (cached and time() - (cached.time or 0) < FRESH) then
                known[sender] = true
                Queue("Q", replyTo)
            end
        end
    elseif kind == "H" and f[3] == PROTOCOL then
        local p = { seq = f[2], class = CleanClass(f[4]), faction = FACTIONS[f[5]] and f[5] or nil,
            profs = {}, learned = {}, wished = {}, alts = {}, nWished = 0,
            -- Only Battle.net needs the name the player gives: elsewhere the game gives it.
            self = bn and CleanName(f[7]) or nil }
        for pair in string.gmatch(f[6] or "", "[^,]+") do
            local skill, rank = pair:match("^(%w+):(%w+)$")
            skill, rank = skill and Decode(skill), rank and Decode(rank)
            if skill and ns.PROFESSIONS[skill] and rank and rank >= 0 and rank <= 1000 then
                p.profs[skill] = rank
            end
        end
        pending[sender] = p
    elseif kind == "R" or kind == "W" then
        local p = pending[sender]
        if not p or p.seq ~= f[2] then return end
        if kind == "R" then
            DecodeList(f[3], p.learned, function(id)
                local r = ns.byRecipeID[id]
                return r and r.key, true
            end)
        else
            DecodeList(f[3], p.wished, function(id)
                if not ValidID(id) or p.wished[id] or p.nWished >= MAX_WISHED then return nil end
                p.nWished = p.nWished + 1
                return id, true
            end)
        end
    elseif kind == "A" then
        local p = pending[sender]
        if not p or p.seq ~= f[2] then return end
        for piece in string.gmatch(f[3] or "", "[^,]+") do
            local name, class = piece:match("^(.+)/(%u+)$")
            name, class = CleanName(name), CleanClass(class)
            if name and class and #p.alts < MAX_ALTS then table.insert(p.alts, { name = name, class = class }) end
        end
    elseif kind == "L" then
        local p = pending[sender]
        if not p or p.seq ~= f[2] then return end
        local skill = f[3] and Decode(f[3])
        local d, l = ns.CleanLinkData(f[4]), ns.CleanLinkLabel(f[5])
        if skill and ns.PROFESSIONS[skill] and d and l then
            p.links = p.links or {}
            p.links[skill] = { d = d, l = l }   -- one link per profession
        end
    elseif kind == "E" then
        local p = pending[sender]
        if not p or p.seq ~= f[2] then return end
        pending[sender] = nil
        -- The name the player gives for itself wins over the sender we saw.
        local key, name = sender, shortName
        if p.self then key, name = NormalizeSender(p.self) end
        if bn and not p.self and name:match("^bn%d+$") then
            -- Battle.net friend with an older UsedIn and no character name: if the same
            -- profile is already known (from the guild), mark that character as a friend.
            local sig = Signature(p)
            for k, other in pairs(UsedInDB.remote) do
                if sig and Signature(other) == sig then
                    other.friend = true
                    BnetChars()[k] = true
                end
            end
            if ns.RefreshMailPanel then ns.RefreshMailPanel() end
            return
        end
        if name == "" or key == me then return end
        if not UsedInDB.remote[key] then
            local count = 0
            for _ in pairs(UsedInDB.remote) do count = count + 1 end
            if count >= MAX_REMOTE then return end
        end
        -- Roster only: UnitIsInMyGuild("Maze") can say yes for "Maze Kean" standing nearby.
        if not roster[key] then
            local longKey, longName = LongerName(key, name, p.class, p.faction)
            if longKey then
                UsedInDB.remote[key] = nil
                key, name = longKey, longName
            end
        end
        if bn then BnetChars()[key] = true end
        local old = UsedInDB.remote[key]
        UsedInDB.remote[key] = {
            name = name,
            fullName = key,
            class = p.class, faction = p.faction,
            profs = p.profs, learned = p.learned, wished = p.wished,
            links = p.links,    -- nil when the profile has no profession link
            -- A guildmate who is also a friend stays under "Guild", whatever the channel.
            source = (channel == "GUILD" or IsGuildmate(key) or IsGuildmate(rawSender) or (old and old.source == "guild"
                and time() - (old.time or 0) < MAX_AGE)) and "guild" or "friend",
            -- Also a friend (friends list or Battle.net): listed in the "Friends" tab too.
            -- Guild members answer a guild request by whisper, so a whisper alone proves nothing.
            friend = (bn ~= nil or IsFriend(rawSender) or IsFriend(key) or (old and old.friend)) or nil,
            time = time(),
        }
        if bn then MarkAlts(p.alts) end
        if ns.RefreshMailPanel then ns.RefreshMailPanel() end
    end
end

-- A first name alone next to the full name of the same character ("Maze" and
-- "Maze Kean", sent by 0.3.2 over Battle.net): merged into the full name.
-- A first name that is itself in the guild roster is a real character: kept.
local function MergeFirstNames()
    local remote = UsedInDB.remote
    for key, p in pairs(remote) do
        local name = select(2, NormalizeSender(key))
        if not roster[key] and not name:find(" ", 1, true) then
            local longKey = LongerName(key, name, p.class, p.faction)
            local long = longKey and remote[longKey]
            if long then
                if p.friend then long.friend = true end
                if (p.time or 0) > (long.time or 0) then
                    long.profs, long.learned, long.wished, long.time = p.profs, p.learned, p.wished, p.time
                    long.links = p.links
                end
                remote[key] = nil
                if BnetChars()[key] then BnetChars()[key] = nil; BnetChars()[longKey] = true end
            end
        end
    end
end

-- Drops old profiles, and merges entries saved under different spellings of the same
-- player by older versions (one copy from the guild, one from Battle.net...).
local function Prune()
    local now = time()
    local merged = {}
    for key, p in pairs(UsedInDB.remote) do
        if p.time and now - p.time <= MAX_AGE then
            local norm, name = NormalizeSender(key)
            local other = merged[norm]
            -- Locks received from 0.3.3 and older: private now, not kept.
            p.locked = nil
            p.fullName, p.name = norm, name
            if not CleanName(name) or name:match("^bn%d+$") then
                -- Nameless entry (Battle.net without a character name) or bad name: dropped.
            elseif other then
                local keep = p.time > (other.time or 0) and p or other
                if other.source == "guild" or p.source == "guild" then keep.source = "guild" end
                if other.friend or p.friend then keep.friend = true end
                merged[norm] = keep
            else
                merged[norm] = p
            end
        end
    end
    UsedInDB.remote = merged
    MergeFirstNames()
    -- Same cleanup for the Battle.net characters list ("Name-" -> "Name").
    local chars = {}
    for key in pairs(BnetChars()) do chars[(NormalizeSender(key))] = true end
    UsedInDB.bnChars = chars
end

-- Events -------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("CHAT_MSG_ADDON")
frame:RegisterEvent("BN_CHAT_MSG_ADDON")
frame:RegisterEvent("FRIENDLIST_UPDATE")
frame:RegisterEvent("BN_FRIEND_INFO_CHANGED")
frame:RegisterEvent("GUILD_ROSTER_UPDATE")
local greetPending = false
frame:SetScript("OnEvent", function(_, event, prefix, text, channel, sender)
    if event == "GUILD_ROSTER_UPDATE" then
        UpdateRoster()
        MergeFirstNames()
    elseif event == "PLAYER_LOGIN" then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster()
        elseif GuildRoster then GuildRoster() end
        Prune()
        -- Give the friends list and the guild time to load.
        C_Timer.After(15, function() ns.BroadcastProfile(true) end)
    elseif event == "CHAT_MSG_ADDON" and prefix == PREFIX then
        if IsSecret(text) or IsSecret(sender) or IsSecret(channel) or type(text) ~= "string" then return end
        pcall(OnMessage, text, channel, sender)
    elseif event == "BN_CHAT_MSG_ADDON" and prefix == PREFIX then
        -- Arguments: prefix, text, channel, sender's game account id.
        local id = sender
        if IsSecret(text) or IsSecret(id) or type(text) ~= "string" or type(id) ~= "number" then return end
        local g = C_BattleNet and C_BattleNet.GetGameAccountInfoByID and C_BattleNet.GetGameAccountInfoByID(id)
        if not g then return end
        -- No character name: use the account id until the profile gives its own name.
        local full
        if g.characterName and g.characterName ~= "" then
            full = g.realmName and g.realmName ~= "" and string.format("%s-%s", g.characterName, g.realmName) or g.characterName
        else
            full = string.format("bn%d", id)
        end
        pcall(OnMessage, text, "WHISPER", full, id)
    elseif event == "FRIENDLIST_UPDATE" or event == "BN_FRIEND_INFO_CHANGED" then
        -- Batch friends list updates (they come in bursts).
        if greetPending then return end
        greetPending = true
        C_Timer.After(10, function()
            greetPending = false
            GreetNewFriends()
        end)
    end
end)

-- Send again after a profession or wish change, batched over one minute.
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

-- Readable age of a received profile ("3 d", "2 h", "5 min").
function ns.ProfileAge(p)
    local age = time() - (p.time or time())
    if age >= 86400 then return string.format(L.AGE_DAYS, math.floor(age / 86400)) end
    if age >= 3600 then return string.format(L.AGE_HOURS, math.floor(age / 3600)) end
    return string.format(L.AGE_MINUTES, math.max(1, math.floor(age / 60)))
end

-- Manual sync (mail panel button) ---------------------------------------------------

local lastSync = nil

-- Seconds before the next sync is allowed (0 = allowed now).
function ns.SyncCooldown()
    if not lastSync then return 0 end
    return math.max(0, SYNC_COOLDOWN - (GetTime() - lastSync))
end

-- Ask the guild and all online friends for their profiles again, and send ours to
-- the guild. Others only answer the same player once every 5 min.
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
            if (dest.bn or not (s.shareGuild and IsGuildmate(full))) then
                known[full] = true
                Queue("Q", dest)
            end
        end
    end
    return true
end

-- Time (time()) of the most recent shared profile, or nil.
function ns.LastProfileTime()
    local newest
    for _, p in pairs(UsedInDB.remote) do
        if p.time and (not newest or p.time > newest) then newest = p.time end
    end
    return newest
end
