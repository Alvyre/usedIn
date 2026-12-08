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
    lockTrade = true,
    lockClick = true,
    lockModifier = "ALT",
    wishClick = true,
    wishModifier = "ALT-SHIFT",
    knownFirst = true,
    mailPanel = true,
    shareGuild = true,
    shareFriends = true,
    -- "Could be useful" suggestions (items nobody wished for). Wished items always show.
    usefulOwn = true,      -- for my other characters
    usefulShared = false,  -- for guild and friends: off to avoid unwanted mail
    minimapButton = true,
    minimapAngle = 225,
}

ns.recipes = {}      -- every recipe the addon knows
ns.byKey = {}        -- recipe key -> recipe
ns.byRecipeID = {}   -- recipe (spell) id -> recipe
ns.byReagent = {}    -- reagent id -> list of recipes

-- A recipe is keyed by "profession:created item", or "s:spell id" for
-- recipes that create no item (enchants).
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
        -- Recipes learned from an item often have 1 as required skill in the game
        -- files: take the real level from WhatsTraining, or leave it unknown (0).
        local skill = row[3]
        if skill <= 1 then
            local src = ns.RecipeSources and ns.RecipeSources[row[4]]
            skill = src and src.k or 0
        end
        AddRecipe({
            prof = row[1], item = row[2], skill = skill, recipeID = row[4], reagents = row[5],
            yellow = row[6], green = row[7], gray = row[8],
            key = RecipeKey(row[1], row[2], row[4]),
        })
    end
    -- Recipes found in game (Forever additions, enchants...).
    for recipeID, s in pairs(UsedInDB.scanned) do
        AddRecipe({
            prof = s.p, item = s.out, skill = s.sk or 0, reagents = s.r,
            recipeID = recipeID, name = s.n, key = RecipeKey(s.p, s.out, recipeID),
        })
    end
end

-- Characters -------------------------------------------------------------------

-- Realm name without spaces or hyphens. GetNormalizedRealmName() can return nil or ""
-- on Forever (seen in game), so fall back on GetRealmName().
function ns.MyRealm()
    local realm = GetNormalizedRealmName and GetNormalizedRealmName()
    if not realm or realm == "" then realm = GetRealmName and GetRealmName() or "" end
    return (realm:gsub("[%s%-]", ""))
end

local function CharKey()
    local name, realm = UnitFullName("player")
    realm = realm or GetNormalizedRealmName() or ""
    return string.format("%s-%s", name or "?", realm)
end

-- The active character can't change once logged in: CurrentChar() keeps it after
-- PLAYER_LOGIN instead of asking the game again (it runs for every bag slot and
-- tooltip line). PLAYER_ENTERING_WORLD reads the name, class and faction again.
local loggedIn = false
local currentKey, currentChar

local function CurrentChar()
    if currentChar and UsedInDB.chars[currentKey] == currentChar then
        return currentChar
    end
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
    if loggedIn then
        currentKey, currentChar = key, c
    end
    return c
end
ns.CurrentChar = CurrentChar

-- Forget the kept character: the next CurrentChar() reads it from the game again.
local function ResetCurrentChar()
    currentKey, currentChar = nil, nil
end

-- Skill lines that are professions. C_SkillInfo also lists weapon skills, languages...
local PROFESSIONS = {
    [164] = true, [165] = true, [171] = true, [182] = true, [185] = true, [186] = true,
    [197] = true, [202] = true, [333] = true, [356] = true, [393] = true, [129] = true,
    [40] = true, -- poisons (rogue)
}
ns.PROFESSIONS = PROFESSIONS

-- Base profession of a skill line: some APIs return a variant (expansion) id.
local function BaseProfession(id, parent)
    if PROFESSIONS[id] then return id end
    if parent and PROFESSIONS[parent] then return parent end
    if C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID then
        local ok, info = pcall(C_TradeSkillUI.GetProfessionInfoBySkillLineID, id)
        if ok and info and PROFESSIONS[info.parentProfessionID] then return info.parentProfessionID end
    end
end
ns.BaseProfession = BaseProfession

-- Professions of the character. Forever replaced GetSkillLineInfo() and
-- GetProfessions() with C_SkillInfo; the old functions are kept as a fallback.
-- A profession read from its window (see ScanOpenProfession) is kept even if
-- C_SkillInfo doesn't list it.
local function UpdateProfessions()
    local c = CurrentChar()
    local found = {}
    local ok = false
    if C_SkillInfo and C_SkillInfo.GetNumSkillLines then
        ok = true
        for i = 1, C_SkillInfo.GetNumSkillLines() do
            local info = C_SkillInfo.GetSkillLineInfo(i)
            local id = info and not info.isHeader and info.skillID and BaseProfession(info.skillID)
            if id then found[id] = info.rank or found[id] or true end
        end
    end
    if GetProfessions then
        ok = true
        for _, idx in pairs({ GetProfessions() }) do
            local _, _, rank, _, _, _, skillLine = GetProfessionInfo(idx)
            local id = skillLine and BaseProfession(skillLine)
            if id then found[id] = rank or found[id] or true end
        end
    end
    if not ok then return end
    for id, rank in pairs(c.profs or {}) do
        if PROFESSIONS[id] and found[id] == nil and c.scannedProfs and c.scannedProfs[id] then
            found[id] = rank
        end
    end
    c.profs = found
    -- Profession links of professions the character no longer has: dropped.
    for id in pairs(c.links or {}) do
        if not found[id] then c.links[id] = nil end
    end
end

function ns.ProfessionName(skillLine)
    if C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName then
        local ok, name = pcall(C_TradeSkillUI.GetTradeSkillDisplayName, skillLine)
        if ok and name and name ~= "" then return name end
    end
    return ns.ProfessionNames[skillLine] or string.format("#%d", skillLine)
end

-- Profession links ----------------------------------------------------------------

-- Link data of a profession link ("trade:Player-1234-0ABCDEF0:7411:333"), from our
-- own window or from another player. Nil if it isn't a plain trade link.
function ns.CleanLinkData(d)
    if type(d) ~= "string" or #d > 120 then return nil end
    return d:match("^trade:[%w%-:]+$")
end

-- Label of a profession link ("Enchanting", in the sender's language): no "|"
-- (escape codes), separators or control characters, at most 40 bytes cut on a
-- UTF-8 boundary. Nil if nothing is left.
local MAX_LABEL = 40
function ns.CleanLinkLabel(l)
    if type(l) ~= "string" then return nil end
    l = l:gsub("[%c;,|]", " ")
    if #l > MAX_LABEL then
        local cut = MAX_LABEL
        -- Step back while the next byte continues a multi-byte character.
        while cut > 0 do
            local b = l:byte(cut + 1)
            if b < 0x80 or b >= 0xC0 then break end
            cut = cut - 1
        end
        l = l:sub(1, cut)
    end
    l = l:match("^%s*(.-)%s*$")
    if l == "" then return nil end
    return l
end

-- Link of the profession window open on our own character, as the game builds it
-- for chat: "|cffffd000|Htrade:Player-1234-0ABCDEF0:7411:333|h[Enchanting]|h|r".
-- Returns the link data and the label, or nil.
local function ReadProfessionLink()
    if not C_TradeSkillUI.GetTradeSkillListLink then return nil end
    local ok, text = pcall(C_TradeSkillUI.GetTradeSkillListLink)
    if not ok or (issecretvalue and issecretvalue(text)) or type(text) ~= "string" then return nil end
    local d = ns.CleanLinkData(text:match("|H(trade:[^|]+)|h"))
    local l = ns.CleanLinkLabel(text:match("|h%[([^|]+)%]|h"))
    if d and l then return d, l end
end

-- Read recipes when a profession window opens -----------------------------------

local function ScanOpenProfession()
    if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs) then return end
    if C_TradeSkillUI.IsTradeSkillLinked and C_TradeSkillUI.IsTradeSkillLinked() then return end
    if C_TradeSkillUI.IsTradeSkillGuild and C_TradeSkillUI.IsTradeSkillGuild() then return end

    local base = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
    local prof = base and base.professionID and BaseProfession(base.professionID, base.parentProfessionID)
    if not prof then return end

    local c = CurrentChar()
    local level = base.skillLevel
    c.profs[prof] = (type(level) == "number" and level > 0) and level or c.profs[prof] or true
    c.scannedProfs = c.scannedProfs or {}
    c.scannedProfs[prof] = true
    -- Shared with the profile, so that others can open our recipe list.
    local linkData, linkLabel = ReadProfessionLink()
    if linkData then
        c.links = c.links or {}
        c.links[prof] = { d = linkData, l = linkLabel }
    end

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

-- Main query --------------------------------------------------------------------

-- filters: { onlyMyProfessions, onlyLearned, accountWide }. The settings hold the
-- tooltip's filters (also used by the bag markers); the search window has its own.
local function CharsInScope(f)
    if f.accountWide then
        return UsedInDB.chars
    end
    return { CurrentChar() }
end

local function Allowed(r, chars, s)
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

-- Account characters who know a recipe, in class color.
-- Without the "all my characters" filter, only the current character counts.
function ns.KnownBy(r, filters)
    local names = {}
    if not UsedInDB.settings.showKnownBy then return names end
    local accountWide = (filters or UsedInDB.settings).accountWide
    local current = CurrentChar()
    for _, c in pairs(UsedInDB.chars) do
        if c.learned[r.key] and (accountWide or c == current) then
            table.insert(names, { sort = c.name or "", text = ClassColoredName(c) })
        end
    end
    table.sort(names, function(a, b) return a.sort < b.sort end)
    for i, n in ipairs(names) do names[i] = n.text end
    return names
end

ns.CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t"

-- "Alvyre, Bob +2": the first two names, then how many more.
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

-- Number of recipes shown for an item, without building and sorting the list.
-- filters: same as GetRecipesFor.
function ns.CountRecipesFor(itemID, filters)
    local list = ns.byReagent[itemID]
    if not list then return 0 end
    local f = filters or UsedInDB.settings
    local chars = CharsInScope(f)
    local n = 0
    for _, r in ipairs(list) do
        if not ns.IsHiddenRecipe(r) and Allowed(r, chars, f) then n = n + 1 end
    end
    return n
end

-- True when at least one recipe is shown for the item (stops at the first one).
function ns.HasRecipesFor(itemID, filters)
    local list = ns.byReagent[itemID]
    if not list then return false end
    local f = filters or UsedInDB.settings
    local chars = CharsInScope(f)
    for _, r in ipairs(list) do
        if not ns.IsHiddenRecipe(r) and Allowed(r, chars, f) then return true end
    end
    return false
end

-- filters: the search window's own filters, or nil for the tooltip's (the settings).
function ns.GetRecipesFor(itemID, filters)
    local list = ns.byReagent[itemID]
    if not list then return {} end
    local f = filters or UsedInDB.settings
    local chars = CharsInScope(f)
    local result = {}
    for _, r in ipairs(list) do
        if not ns.IsHiddenRecipe(r) and Allowed(r, chars, f) then table.insert(result, r) end
    end
    -- Option: recipes known by the active character first (pointless when only
    -- learned recipes are shown).
    local learned = UsedInDB.settings.knownFirst and not f.onlyLearned and CurrentChar().learned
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

-- Profession difficulty colors, as in the game's profession window.
local DIFFICULTY = {
    impossible = "ffff1a1a", -- red: skill too low to learn it
    optimal = "ffff8040",    -- orange
    medium = "ffffff00",     -- yellow
    easy = "ff40bf40",       -- green
    trivial = "ff808080",    -- grey
}

-- "Tailoring 75", with the level colored by the current character's skill.
-- profile: character whose skill is used (the active character by default).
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

-- Item cache ---------------------------------------------------------------------
-- The client only knows the items it has already seen. For the others,
-- C_Item.GetItemInfo returns nil until the server sends the data, then the game
-- fires GET_ITEM_INFO_RECEIVED(itemID, success). success = false means the server
-- doesn't know the item (not released yet on Forever, for instance).

local RETRY_DELAY = 10      -- seconds before asking again for an item still missing
local requestedAt = {}      -- itemID -> GetTime() of the last request
ns.unknownItems = {}        -- itemID -> true when the server answered "no such item"

-- Ask the server for an item, at most once every RETRY_DELAY seconds.
-- Asking on every refresh would make the window refresh forever.
function ns.RequestItem(itemID)
    if not itemID or ns.unknownItems[itemID] then return end
    local now = GetTime()
    if requestedAt[itemID] and now - requestedAt[itemID] < RETRY_DELAY then return end
    requestedAt[itemID] = now
    C_Item.RequestLoadItemDataByID(itemID)
end

-- True when a name is only a placeholder: empty, or "item:1234". Forever gives
-- such names to items that are in the client files but not in the game.
local function IsPlaceholderName(name)
    return not name or name == "" or name:find("^item:%d+") ~= nil
end
ns.IsPlaceholderName = IsPlaceholderName

-- Chat link of an item, or nil while its data is missing.
function ns.ItemLink(itemID)
    if not itemID then return nil end
    local name, link = C_Item.GetItemInfo(itemID)
    if link then
        -- Text shown by the link, between "|h[" and "]|h".
        local shown = link:match("|h%[(.-)%]|h")
        if not IsPlaceholderName(name) and (shown == nil or not IsPlaceholderName(shown)) then
            return link
        end
        -- "item:1234" as name: the client has the item but no real name,
        -- asking the server again won't help.
        if name and name:find("^item:%d+") then
            ns.unknownItems[itemID] = true
            return nil
        end
    end
    ns.RequestItem(itemID)
    return nil
end

-- Text that shows an item: its link when the data is there, else a plain
-- placeholder (the given name, "Unknown item (1234)" or "Loading...").
-- The window refreshes itself when the data arrives.
function ns.ItemText(itemID, fallbackName)
    local link = ns.ItemLink(itemID)
    if link then return link end
    if fallbackName and fallbackName ~= "" then return fallbackName end
    if ns.unknownItems[itemID] then return string.format(L.ITEM_UNKNOWN, itemID) end
    return string.format("|cff808080%s|r", L.ITEM_LOADING)
end

-- Recipes whose created item isn't in the game (unknown to the server, or only
-- a placeholder "item:1234" name) are hidden everywhere, counts included.
-- Items still loading stay visible: they show "Loading..." until the data arrives.
function ns.IsHiddenRecipe(r)
    local itemID = r.item
    if not itemID or itemID <= 0 then return false end
    if ns.unknownItems[itemID] then return true end
    local name = C_Item.GetItemInfo(itemID)
    if name and name:find("^item:%d+") then
        ns.unknownItems[itemID] = true
        return true
    end
    return false
end

-- Spell name of a recipe. Spells are in the client files, so the name is there
-- even when the created item is not loaded yet.
local function RecipeSpellName(r)
    if IsPlaceholderName(r.name) and r.recipeID and C_Spell and C_Spell.GetSpellName then
        r.name = C_Spell.GetSpellName(r.recipeID)
    end
    if IsPlaceholderName(r.name) then return nil end
    return r.name
end

-- Display name of a recipe (created item, else spell name).
-- The second value is true when the text is a placeholder (item data missing).
function ns.RecipeLabel(r)
    if r.item and r.item > 0 then
        local link = ns.ItemLink(r.item)
        if link then return link, false end
        return ns.ItemText(r.item, RecipeSpellName(r)), true
    end
    return RecipeSpellName(r) or string.format("spell:%d", r.recipeID or 0), false
end

-- Functions called when an item's data arrives (or the server says it doesn't exist).
local itemListeners = {}
function ns.OnItemInfoReceived(callback)
    table.insert(itemListeners, callback)
end

local itemFrame = CreateFrame("Frame")
itemFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
itemFrame:SetScript("OnEvent", function(_, _, itemID, success)
    if not itemID then return end
    if success == false then ns.unknownItems[itemID] = true end
    requestedAt[itemID] = nil
    for _, callback in ipairs(itemListeners) do
        pcall(callback, itemID, success)
    end
end)

-- Reagent names (as shown, and in lower case), kept once the client knows them:
-- an item name doesn't change during the session. Missing and placeholder names
-- are not kept, so they are asked again next time.
local reagentNames, lowerNames = {}, {}

-- Find a reagent by name (client's localized names).
function ns.FindReagentsByName(text)
    text = strlower(strtrim(text or ""))
    local found = {}
    if text == "" then return found end
    for id in pairs(ns.byReagent) do
        local lower = lowerNames[id]
        if not lower then
            local name = C_Item.GetItemNameByID(id)
            if not ns.IsPlaceholderName(name) then
                lower = strlower(name)
                reagentNames[id], lowerNames[id] = name, lower
            end
        end
        if lower and strfind(lower, text, 1, true) then
            table.insert(found, id)
        end
    end
    -- The sort compares names many times: use the kept ones, not the game API.
    table.sort(found, function(a, b)
        return reagentNames[a] < reagentNames[b]
    end)
    return found
end

function ns.PreloadReagentNames()
    if ns.preloaded then return end
    ns.preloaded = true
    for id in pairs(ns.byReagent) do
        ns.RequestItem(id)
    end
end

-- Extract the item id from a link or an "item:1234" text.
function ns.ItemIDFromText(text)
    local id = text and text:match("item:(%d+)")
    return id and tonumber(id)
end

-- Events -----------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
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
        loggedIn = true
        ResetCurrentChar()
        -- Older versions: account-wide locks. Give them to the first character logged in.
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
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- Loading screen: read the character again (name, class and faction).
        ResetCurrentChar()
    elseif event == "SKILL_LINES_CHANGED" then
        UpdateProfessions()
        ns.RefreshBags()
        ns.QueueProfileBroadcast()
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
        QueueScan()
    end
end)

-- /usedin profs: what the game reports and what UsedIn kept, to debug professions.
function ns.ProfessionDebug()
    print("UsedIn: C_SkillInfo")
    if C_SkillInfo and C_SkillInfo.GetNumSkillLines then
        for i = 1, C_SkillInfo.GetNumSkillLines() do
            local info = C_SkillInfo.GetSkillLineInfo(i)
            if info then
                print(string.format("  %s id=%s rank=%s%s", tostring(info.name), tostring(info.skillID),
                    tostring(info.rank), info.isHeader and " (header)" or ""))
            end
        end
    end
    if GetProfessions then
        print("UsedIn: GetProfessions")
        for _, idx in pairs({ GetProfessions() }) do
            local name, _, rank, _, _, _, skillLine = GetProfessionInfo(idx)
            print(string.format("  %s id=%s rank=%s", tostring(name), tostring(skillLine), tostring(rank)))
        end
    end
    local c = CurrentChar()
    local learned = {}
    for key in pairs(c.learned or {}) do
        local r = ns.byKey[key]
        local prof = r and r.prof or "?"
        learned[prof] = (learned[prof] or 0) + 1
    end
    print("UsedIn: saved")
    for id, rank in pairs(c.profs or {}) do
        print(string.format("  %s id=%d rank=%s recipes=%d", ns.ProfessionName(id), id, tostring(rank), learned[id] or 0))
    end
    for prof, n in pairs(learned) do
        if not (c.profs or {})[prof] then print(string.format("  recipes without profession: id=%s (%d)", tostring(prof), n)) end
    end
end

-- /usedin command ---------------------------------------------------------------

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
    elseif msg == "wishes" then
        ns.ShowWishedList()
    elseif msg:match("^wish ") or msg:match("^unwish ") then
        local itemID = ns.ItemIDFromText(msg) or tonumber(msg:match("%d+$") or "")
        if itemID then ns.SetWished(itemID, msg:match("^wish ") ~= nil) end
    elseif msg == "mail" then
        ns.MailDebug()
    elseif msg == "profs" then
        ns.ProfessionDebug()
    elseif msg == "welcome" then
        ns.ShowWelcome()
    elseif msg == "news" then
        ns.ShowNews()
    elseif msg == "help" then
        print(L.HELP)
    else
        ns.ShowWindow(msg)
    end
end
