local _, ns = ...
local L = ns.L

-- Home screen of the /usedin window, when nothing is searched: how to search,
-- bag reagents, the character's professions, locked and wished items, and tips.

local ICON = 32
local GAP = 4
local MAX_BAG_ICONS = 32
local MAX_LOCK_ICONS = 8
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- Gathering professions have no recipes: don't list them.
local GATHERING = { [182] = true, [356] = true, [393] = true }

local home

local function IconButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(ICON, ICON)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", 1, -1)
    b.dot = b:CreateTexture(nil, "OVERLAY")
    b.dot:SetTexture(CIRCLE)
    b.dot:SetVertexColor(1, 0.5, 0.25)
    b.dot:SetSize(9, 9)
    b.dot:SetPoint("TOPRIGHT", 2, 2)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function(self) if self.itemID then ns.ShowItem(self.itemID) end end)
    b:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemID)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function Title(parent, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetText(text)
    return fs
end

local function Small(parent)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    return fs
end

function ns.CreateHome(win)
    home = CreateFrame("Frame", nil, win)
    home:SetPoint("TOPLEFT", 14, -80)
    home:SetPoint("BOTTOMRIGHT", -14, 12)
    win.home = home

    local drop = home:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    drop:SetPoint("TOPLEFT")
    drop:SetPoint("RIGHT")
    drop:SetJustifyH("LEFT")
    drop:SetText(L.HOME_DROP)

    -- Bag reagents.
    local bagsTitle = Title(home, L.HOME_BAGS)
    bagsTitle:SetPoint("TOPLEFT", drop, "BOTTOMLEFT", 0, -14)
    local bagsHint = home:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    bagsHint:SetPoint("LEFT", bagsTitle, "RIGHT", 10, 0)
    bagsHint:SetText(L.HOME_BAGS_HINT)
    home.bagIcons = {}
    local perRow = math.floor((win:GetWidth() - 28 + GAP) / (ICON + GAP))
    for i = 1, MAX_BAG_ICONS do
        local b = IconButton(home)
        local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
        b:SetPoint("TOPLEFT", bagsTitle, "BOTTOMLEFT", col * (ICON + GAP), -8 - row * (ICON + GAP))
        home.bagIcons[i] = b
    end
    home.bagsEmpty = home:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    home.bagsEmpty:SetPoint("TOPLEFT", bagsTitle, "BOTTOMLEFT", 0, -10)
    home.bagsEmpty:SetText(L.HOME_BAGS_EMPTY)

    -- Two columns: professions and locked items.
    local rows = math.ceil(MAX_BAG_ICONS / perRow)
    local columnsTop = -8 - rows * (ICON + GAP) - 14
    local half = (win:GetWidth() - 28) / 2 - 8

    local profsTitle = Title(home, L.HOME_PROFS)
    profsTitle:SetPoint("TOPLEFT", bagsTitle, "BOTTOMLEFT", 0, columnsTop)
    home.profLines = {}
    local previous = profsTitle
    for i = 1, 6 do
        local fs = Small(home)
        fs:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, i == 1 and -6 or -3)
        fs:SetWidth(half)
        home.profLines[i] = fs
        previous = fs
    end

    home.lockTitle = Title(home, "")
    home.lockTitle:SetPoint("LEFT", profsTitle, "LEFT", half + 16, 0)
    home.lockIcons = {}
    for i = 1, MAX_LOCK_ICONS do
        local b = IconButton(home)
        b:SetPoint("TOPLEFT", home.lockTitle, "BOTTOMLEFT", (i - 1) * (ICON + GAP), -8)
        home.lockIcons[i] = b
    end
    home.lockHint = home:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    home.lockHint:SetPoint("TOPLEFT", home.lockTitle, "BOTTOMLEFT", 0, -8 - ICON - 6)
    home.lockHint:SetWidth(half)
    home.lockHint:SetJustifyH("LEFT")
    home.lockHint:SetText(L.HOME_LOCKED_HINT)

    -- Wished items, under the locked ones.
    home.wishTitle = Title(home, "")
    home.wishTitle:SetPoint("TOPLEFT", home.lockHint, "BOTTOMLEFT", 0, -14)
    home.wishIcons = {}
    for i = 1, MAX_LOCK_ICONS do
        local b = IconButton(home)
        b:SetPoint("TOPLEFT", home.wishTitle, "BOTTOMLEFT", (i - 1) * (ICON + GAP), -8)
        home.wishIcons[i] = b
    end
    home.wishHint = home:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    home.wishHint:SetWidth(half)
    home.wishHint:SetJustifyH("LEFT")

    -- Tips: left column, below the wished items (the right column is the tallest).
    local tipsTitle = Title(home, L.HOME_TIPS)
    tipsTitle:SetPoint("LEFT", profsTitle, "LEFT")
    tipsTitle:SetPoint("TOP", home.wishHint, "BOTTOM", 0, -16)
    previous = tipsTitle
    for i, text in ipairs({ L.HOME_TIP1, L.HOME_TIP2, L.HOME_TIP3 }) do
        local fs = Small(home)
        fs:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, i == 1 and -6 or -3)
        fs:SetPoint("RIGHT", home, "RIGHT")
        fs:SetTextColor(0.75, 0.68, 0.55)
        fs:SetText(string.format("• %s", text))
        previous = fs
    end
    home:Hide()
end

-- Bag reagents used by at least one recipe, those that level one of the
-- character's professions first.
local function BagReagents()
    local counts, order = {}, {}
    local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, lastBag do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            if id and ns.byReagent[id] then
                if not counts[id] then table.insert(order, id) end
                counts[id] = (counts[id] or 0) + (info.stackCount or 1)
            end
        end
    end
    local useful = {}
    for _, id in ipairs(order) do useful[id] = #ns.SkillUpRecipes(id) > 0 end
    table.sort(order, function(a, b)
        if useful[a] ~= useful[b] then return useful[a] end
        return a < b
    end)
    return order, counts, useful
end

local function SetIcon(b, itemID, count, dot)
    b.itemID = itemID
    b.icon:SetTexture(C_Item.GetItemIconByID(itemID))
    b.count:SetText(count and count > 1 and count or "")
    b.dot:SetShown(dot and true or false)
    b:Show()
end

local function ProfessionLines()
    local c = ns.CurrentChar()
    local learned = {}
    for key in pairs(c.learned or {}) do
        local r = ns.byKey[key]
        if r then learned[r.prof] = (learned[r.prof] or 0) + 1 end
    end
    local lines = {}
    for prof, rank in pairs(c.profs or {}) do
        if ns.PROFESSIONS[prof] and not GATHERING[prof] then
            local name = ns.ProfessionName(prof)
            local text
            if (learned[prof] or 0) == 0 then
                text = string.format("|cffff8040%s|r", string.format(L.HOME_PROF_UNSCANNED, name))
            else
                local level = type(rank) == "number" and rank or "?"
                text = string.format(L.HOME_PROF_LINE, name, level, learned[prof])
            end
            table.insert(lines, { name = name, text = text })
        end
    end
    table.sort(lines, function(a, b) return a.name < b.name end)
    return lines
end

function ns.RefreshHome()
    if not home then return end
    local order, counts, useful = BagReagents()
    for i, b in ipairs(home.bagIcons) do
        local id = order[i]
        if id then SetIcon(b, id, counts[id], useful[id]) else b:Hide(); b.itemID = nil end
    end
    home.bagsEmpty:SetShown(#order == 0)

    local lines = ProfessionLines()
    for i, fs in ipairs(home.profLines) do
        if i == 1 and #lines == 0 then
            fs:SetText(L.HOME_PROFS_EMPTY)
        else
            fs:SetText(lines[i] and lines[i].text or "")
        end
    end

    local locked = ns.LockedItems()
    home.lockTitle:SetText(string.format(L.HOME_LOCKED, #locked))
    for i, b in ipairs(home.lockIcons) do
        local id = locked[i]
        if id then SetIcon(b, id, nil, false) else b:Hide(); b.itemID = nil end
    end
    home.lockHint:ClearAllPoints()
    if #locked > 0 then
        home.lockHint:SetPoint("TOPLEFT", home.lockTitle, "BOTTOMLEFT", 0, -8 - ICON - 6)
    else
        home.lockHint:SetPoint("TOPLEFT", home.lockTitle, "BOTTOMLEFT", 0, -8)
    end

    local wished = ns.WishedItems()
    home.wishTitle:SetText(string.format(L.HOME_WISHED, #wished))
    for i, b in ipairs(home.wishIcons) do
        local id = wished[i]
        if id then SetIcon(b, id, nil, false) else b:Hide(); b.itemID = nil end
    end
    local s = UsedInDB.settings
    home.wishHint:SetText(s.wishClick and ns.ModifierLabel
        and string.format(L.HOME_WISHED_HINT, ns.ModifierLabel(s.wishModifier or "ALT-SHIFT"))
        or L.HOME_WISHED_HINT_STAR)
    home.wishHint:ClearAllPoints()
    if #wished > 0 then
        home.wishHint:SetPoint("TOPLEFT", home.wishTitle, "BOTTOMLEFT", 0, -8 - ICON - 6)
    else
        home.wishHint:SetPoint("TOPLEFT", home.wishTitle, "BOTTOMLEFT", 0, -8)
    end
end

-- Bags change while the home screen is shown: refresh it.
local events = CreateFrame("Frame")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:SetScript("OnEvent", function()
    if home and home:IsVisible() then ns.RefreshHome() end
end)
