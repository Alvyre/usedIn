local addonName, ns = ...
local L = ns.L

local DEFAULTS = {
    tooltip = true,
    onlyMyProfessions = false,
    onlyLearned = false,
    accountWide = true,
    maxTooltipLines = 8,
    bagMarker = true,
    bagGlow = false,
    showKnownBy = true,
    colorBySkill = true,
    warnUseful = true,
    lockDelete = true,
    lockSell = true,
    lockAuction = true,
    lockClick = true,
    lockModifier = "ALT",
    knownFirst = true,
    mailPanel = true,
    shareGuild = true,
    shareFriends = true,
    minimapButton = true,
    minimapAngle = 225,
}

ns.recipes = {}      -- toutes les recettes connues de l'addon
ns.byKey = {}        -- clé de recette -> recette
ns.byRecipeID = {}   -- id de recette (sort) -> recette
ns.byReagent = {}    -- id du composant -> liste de recettes

-- Une recette est identifiée par "métier:objet créé", ou "s:id de sort"
-- pour les recettes qui ne créent pas d'objet (enchantements).
local function RecipeKey(prof, itemID, recipeID)
    if itemID and itemID > 0 then
        return string.format("%d:%d", prof, itemID)
    end
    return string.format("s:%d", recipeID or 0)
end
ns.RecipeKey = RecipeKey

local function AddRecipe(r)
    local existing = ns.byKey[r.key]
    if existing then
        existing.recipeID = existing.recipeID or r.recipeID
        existing.name = existing.name or r.name
        return
    end
    ns.byKey[r.key] = r
    if r.recipeID then ns.byRecipeID[r.recipeID] = r end
    table.insert(ns.recipes, r)
    for i = 1, #r.reagents, 2 do
        local id = r.reagents[i]
        ns.byReagent[id] = ns.byReagent[id] or {}
        table.insert(ns.byReagent[id], r)
    end
end

local function BuildIndex()
    for _, row in ipairs(ns.StaticRecipes) do
        AddRecipe({
            prof = row[1], item = row[2], skill = row[3], recipeID = row[4], reagents = row[5],
            yellow = row[6], green = row[7], gray = row[8],
            key = RecipeKey(row[1], row[2], row[4]),
        })
    end
    -- Recettes découvertes en jeu (nouveautés de Forever, enchantements...).
    for recipeID, s in pairs(UsedInDB.scanned) do
        AddRecipe({
            prof = s.p, item = s.out, skill = s.sk or 0, reagents = s.r,
            recipeID = recipeID, name = s.n, key = RecipeKey(s.p, s.out, recipeID),
        })
    end
end

-- Personnages ----------------------------------------------------------------

local function CharKey()
    local name, realm = UnitFullName("player")
    realm = realm or GetNormalizedRealmName() or ""
    return string.format("%s-%s", name or "?", realm)
end

local function CurrentChar()
    local key = CharKey()
    local c = UsedInDB.chars[key]
    if not c then
        c = { profs = {}, learned = {} }
        UsedInDB.chars[key] = c
    end
    c.name = UnitName("player")
    c.class = select(2, UnitClass("player"))
    c.realm = GetNormalizedRealmName and GetNormalizedRealmName() or c.realm
    c.faction = UnitFactionGroup("player")
    return c
end
ns.CurrentChar = CurrentChar

-- Métiers connus du personnage. Forever a remplacé GetSkillLineInfo() et
-- GetProfessions() par C_SkillInfo ; on garde les anciennes fonctions en repli.
local function UpdateProfessions()
    local c = CurrentChar()
    local found = {}
    if C_SkillInfo and C_SkillInfo.GetNumSkillLines then
        for i = 1, C_SkillInfo.GetNumSkillLines() do
            local info = C_SkillInfo.GetSkillLineInfo(i)
            if info and not info.isHeader and info.skillID then
                found[info.skillID] = info.rank or true
            end
        end
    elseif GetProfessions then
        for _, idx in pairs({ GetProfessions() }) do
            local _, _, rank, _, _, _, skillLine = GetProfessionInfo(idx)
            if skillLine then found[skillLine] = rank or true end
        end
    else
        return
    end
    c.profs = found
end

function ns.ProfessionName(skillLine)
    if C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName then
        local ok, name = pcall(C_TradeSkillUI.GetTradeSkillDisplayName, skillLine)
        if ok and name and name ~= "" then return name end
    end
    return ns.ProfessionNames[skillLine] or string.format("#%d", skillLine)
end

-- Lecture des recettes à l'ouverture d'une fenêtre de métier --------------------

local function ScanOpenProfession()
    if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs) then return end
    if C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked() then return end
    if C_TradeSkillUI.IsTradeSkillGuild and C_TradeSkillUI.IsTradeSkillGuild() then return end

    local base = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
    local prof = base and base.professionID
    if not prof or prof == 0 then return end

    local c = CurrentChar()
    c.profs[prof] = c.profs[prof] or true

    local basicType = Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
    local count = 0
    for _, recipeID in ipairs(C_TradeSkillUI.GetAllRecipeIDs()) do
        local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
        local schem = C_TradeSkillUI.GetRecipeSchematic and C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
        if info and schem and not info.isRecraft then
            local reagents = {}
            for _, slot in ipairs(schem.reagentSlotSchematics or {}) do
                if not basicType or slot.reagentType == basicType then
                    for _, reagent in ipairs(slot.reagents or {}) do
                        if reagent.itemID then
                            table.insert(reagents, reagent.itemID)
                            table.insert(reagents, slot.quantityRequired or 1)
                        end
                    end
                end
            end
            local out = schem.outputItemID
            if out == 0 then out = nil end
            local key = RecipeKey(prof, out, recipeID)
            if #reagents > 0 then
                UsedInDB.scanned[recipeID] = { p = prof, out = out, r = reagents, n = info.name }
                AddRecipe({
                    prof = prof, item = out, skill = 0, reagents = reagents,
                    recipeID = recipeID, name = info.name, key = key,
                })
            end
            if info.learned then
                c.learned[key] = true
                count = count + 1
            end
        end
    end
    return prof, count
end

local scanPending = false
local function QueueScan()
    if scanPending then return end
    scanPending = true
    C_Timer.After(0.5, function()
        scanPending = false
        local ok, prof, count = pcall(ScanOpenProfession)
        if ok and prof and count and count > 0 and ns.lastReported ~= prof then
            ns.lastReported = prof
            print(string.format(L.SCANNED, count, ns.ProfessionName(prof)))
        end
        if ok then
            ns.RefreshBags()
            if prof and count and count > 0 then ns.QueueProfileBroadcast() end
        end
    end)
end

-- Requête principale ------------------------------------------------------------

local function CharsInScope()
    if UsedInDB.settings.accountWide then
        return UsedInDB.chars
    end
    return { [CharKey()] = CurrentChar() }
end

local function Allowed(r, chars)
    local s = UsedInDB.settings
    if not s.onlyMyProfessions and not s.onlyLearned then return true end
    for _, c in pairs(chars) do
        local ok = true
        if s.onlyMyProfessions and not c.profs[r.prof] then ok = false end
        if ok and s.onlyLearned and not c.learned[r.key] then ok = false end
        if ok then return true end
    end
    return false
end

local function ClassColoredName(c)
    local name = c.name or "?"
    local color = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    if color and color.colorStr then
        return string.format("|c%s%s|r", color.colorStr, name)
    end
    return name
end

-- Personnages du compte qui connaissent une recette, en couleur de classe.
-- Sans l'option « tous mes personnages », seul le personnage actuel compte.
function ns.KnownBy(r)
    local names = {}
    if not UsedInDB.settings.showKnownBy then return names end
    local current = CurrentChar()
    for _, c in pairs(UsedInDB.chars) do
        if c.learned[r.key] and (UsedInDB.settings.accountWide or c == current) then
            table.insert(names, { sort = c.name or "", text = ClassColoredName(c) })
        end
    end
    table.sort(names, function(a, b) return a.sort < b.sort end)
    for i, n in ipairs(names) do names[i] = n.text end
    return names
end

ns.CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t"

-- « Alvyre, Bob +2 » : les deux premiers noms puis le nombre restant.
function ns.ShortNames(names, max)
    max = max or 2
    if #names <= max then return table.concat(names, ", ") end
    local shown = {}
    for i = 1, max do shown[i] = names[i] end
    return string.format("%s +%d", table.concat(shown, ", "), #names - max)
end

function ns.QuantityOf(r, itemID)
    for i = 1, #r.reagents, 2 do
        if r.reagents[i] == itemID then return r.reagents[i + 1] end
    end
    return 0
end

function ns.GetRecipesFor(itemID)
    local list = ns.byReagent[itemID]
    if not list then return {} end
    local chars = CharsInScope()
    local result = {}
    for _, r in ipairs(list) do
        if Allowed(r, chars) then table.insert(result, r) end
    end
    -- Option : d'abord les recettes connues du personnage actif.
    local s = UsedInDB.settings
    local learned = s.knownFirst and not s.onlyMyProfessions and CurrentChar().learned
    table.sort(result, function(a, b)
        if learned then
            local ka, kb = learned[a.key] and true or false, learned[b.key] and true or false
            if ka ~= kb then return ka end
        end
        if a.prof ~= b.prof then return a.prof < b.prof end
        if a.skill ~= b.skill then return a.skill < b.skill end
        return (a.item or 0) < (b.item or 0)
    end)
    return result
end

-- Couleurs de difficulté des métiers, comme dans la fenêtre de métier du jeu.
local DIFFICULTY = {
    impossible = "ffff1a1a", -- rouge : niveau trop bas pour l'apprendre
    optimal = "ffff8040",    -- orange
    medium = "ffffff00",     -- jaune
    easy = "ff40bf40",       -- vert
    trivial = "ff808080",    -- gris
}

-- « Couture 75 », avec le niveau coloré selon la compétence du personnage actuel.
-- profile : personnage dont on prend le niveau (par défaut le personnage actif).
function ns.ProfessionText(r, profile)
    local name = ns.ProfessionName(r.prof)
    if not r.skill or r.skill <= 0 then return name end
    local rank = (profile or ns.CurrentChar()).profs[r.prof]
    local color
    if UsedInDB.settings.colorBySkill and type(rank) == "number" and r.gray and r.gray > 0 then
        if rank < r.skill then color = DIFFICULTY.impossible
        elseif rank < r.yellow then color = DIFFICULTY.optimal
        elseif rank < r.green then color = DIFFICULTY.medium
        elseif rank < r.gray then color = DIFFICULTY.easy
        else color = DIFFICULTY.trivial end
    end
    if color then
        return string.format("%s |c%s%d|r", name, color, r.skill)
    end
    return string.format("%s %d", name, r.skill)
end

-- Nom affichable d'une recette (objet créé ou nom du sort).
function ns.RecipeLabel(r)
    if r.item and r.item > 0 then
        local name, link = C_Item.GetItemInfo(r.item)
        if link then return link end
        C_Item.RequestLoadItemDataByID(r.item)
        return r.name or string.format("item:%d", r.item)
    end
    if not r.name and r.recipeID and C_Spell and C_Spell.GetSpellName then
        r.name = C_Spell.GetSpellName(r.recipeID)
    end
    return r.name or string.format("spell:%d", r.recipeID or 0)
end

-- Recherche d'un composant par son nom (noms localisés du client).
function ns.FindReagentsByName(text)
    text = strlower(strtrim(text or ""))
    local found = {}
    if text == "" then return found end
    for id in pairs(ns.byReagent) do
        local name = C_Item.GetItemNameByID(id)
        if name and strfind(strlower(name), text, 1, true) then
            table.insert(found, id)
        end
    end
    table.sort(found, function(a, b)
        return (C_Item.GetItemNameByID(a) or "") < (C_Item.GetItemNameByID(b) or "")
    end)
    return found
end

function ns.PreloadReagentNames()
    if ns.preloaded then return end
    ns.preloaded = true
    for id in pairs(ns.byReagent) do
        C_Item.RequestLoadItemDataByID(id)
    end
end

-- Extrait l'id d'objet d'un lien ou d'un texte "item:1234".
function ns.ItemIDFromText(text)
    local id = text and text:match("item:(%d+)")
    return id and tonumber(id)
end

-- Événements ------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("SKILL_LINES_CHANGED")
frame:RegisterEvent("TRADE_SKILL_SHOW")
frame:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        UsedInDB = UsedInDB or {}
        UsedInDB.settings = UsedInDB.settings or {}
        for k, v in pairs(DEFAULTS) do
            if UsedInDB.settings[k] == nil then UsedInDB.settings[k] = v end
        end
        UsedInDB.chars = UsedInDB.chars or {}
        UsedInDB.scanned = UsedInDB.scanned or {}
        UsedInDB.locked = UsedInDB.locked or {}
        UsedInDB.remote = UsedInDB.remote or {}
        UsedInDB.mailUI = UsedInDB.mailUI or {}
        UsedInDB.mailUI.folded = UsedInDB.mailUI.folded or {}
        BuildIndex()
    elseif event == "PLAYER_LOGIN" then
        -- Anciennes versions : verrous communs au compte. On les donne au premier perso connecté.
        if next(UsedInDB.locked) then
            local me = CurrentChar()
            me.locked = me.locked or {}
            for itemID in pairs(UsedInDB.locked) do me.locked[itemID] = true end
            wipe(UsedInDB.locked)
        end
        UpdateProfessions()
        if ns.InitOptions then ns.InitOptions() end
        ns.InitBags()
        ns.UpdateMinimapButton()
    elseif event == "SKILL_LINES_CHANGED" then
        UpdateProfessions()
        ns.RefreshBags()
        ns.QueueProfileBroadcast()
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
        QueueScan()
    end
end)

-- Commande /usedin --------------------------------------------------------------

SLASH_USEDIN1 = "/usedin"
SlashCmdList.USEDIN = function(msg)
    msg = strtrim(msg or "")
    if msg == "options" or msg == "config" then
        if ns.OpenOptions then ns.OpenOptions() end
    elseif msg == "locks" or msg == "lock" then
        ns.ShowLockedList()
    elseif msg:match("^lock ") or msg:match("^unlock ") then
        local itemID = ns.ItemIDFromText(msg) or tonumber(msg:match("%d+$") or "")
        if itemID then ns.SetLocked(itemID, msg:match("^lock ") ~= nil) end
    elseif msg == "mail" or msg == "courrier" then
        ns.MailDebug()
    elseif msg == "welcome" or msg == "bienvenue" then
        ns.ShowWelcome()
    elseif msg == "news" or msg == "nouveautes" or msg == "nouveautés" then
        ns.ShowNews()
    elseif msg == "help" or msg == "aide" then
        print(L.HELP)
    else
        ns.ShowWindow(msg)
    end
end
