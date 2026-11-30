local _, ns = ...
local L = ns.L

local ROW_HEIGHT = 22
local COL_PROF_W = 120
local COL_CHARS_W = 130
local MAX_ROWS = 300
local win, rows = nil, {}

local function ItemIcon(itemID)
    return itemID and C_Item.GetItemIconByID(itemID) or 134400 -- point d'interrogation
end

local function GetRow(i)
    if rows[i] then return rows[i] end
    local row = CreateFrame("Button", nil, win.content)
    row:SetHeight(ROW_HEIGHT)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
    row:SetPoint("RIGHT", win.content, "RIGHT")
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 2, 0)

    row.chars = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.chars:SetPoint("RIGHT", -4, 0)
    row.chars:SetWidth(COL_CHARS_W)
    row.chars:SetJustifyH("LEFT")
    row.chars:SetWordWrap(false)

    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.right:SetPoint("RIGHT", row.chars, "LEFT", -8, 0)
    row.right:SetWidth(COL_PROF_W)
    row.right:SetJustifyH("LEFT")
    row.right:SetWordWrap(false)

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.text:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)

    row:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemID)
        if self.knownBy and #self.knownBy > 0 then
            GameTooltip:AddLine(string.format(L.LEARNED_BY, table.concat(self.knownBy, ", ")), 0.4, 0.8, 1)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnClick", function(self)
        if not self.itemID then return end
        if IsModifiedClick("CHATLINK") then
            local _, link = C_Item.GetItemInfo(self.itemID)
            if link then ChatEdit_InsertLink(link) end
        elseif self.selectable then
            ns.ShowItem(self.itemID)
        end
    end)

    rows[i] = row
    return row
end

local function SetRows(entries)
    for i, e in ipairs(entries) do
        if i > MAX_ROWS then break end
        local row = GetRow(i)
        row.itemID = e.itemID
        row.selectable = e.selectable
        row.knownBy = e.knownBy
        row.icon:SetTexture(e.icon or ItemIcon(e.itemID))
        row.text:SetText(e.text or "")
        row.right:SetText(e.right or "")
        row.chars:SetText(e.chars or "")
        row:Show()
    end
    for i = #entries + 1, #rows do rows[i]:Hide() end
    win.content:SetHeight(math.max(1, math.min(#entries, MAX_ROWS) * ROW_HEIGHT))
    win.scroll:SetVerticalScroll(0)
end

local function SetHeader(itemID, text)
    win.slotIcon:SetTexture(itemID and ItemIcon(itemID) or nil)
    win.header:SetText(text or "")
end

-- Affiche les recettes qui utilisent un objet.
function ns.ShowItem(itemID)
    ns.ShowWindow()
    win.currentItem = itemID
    local _, link = C_Item.GetItemInfo(itemID)
    if not link then C_Item.RequestLoadItemDataByID(itemID) end
    local recipes = ns.GetRecipesFor(itemID)
    SetHeader(itemID, string.format("%s — %s", link or string.format("item:%d", itemID),
        #recipes > 0 and string.format(L.RECIPES, #recipes) or L.NO_RESULT))

    local entries = {}
    for _, r in ipairs(recipes) do
        local right = ns.ProfessionText(r)
        local known = ns.KnownBy(r)
        local text = string.format("%s x%d", ns.RecipeLabel(r), ns.QuantityOf(r, itemID))
        if #known > 0 then text = string.format("%s %s", ns.CHECK, text) end
        table.insert(entries, {
            itemID = (r.item and r.item > 0) and r.item or nil,
            icon = (not r.item or r.item == 0) and 136244 or nil, -- icône d'enchantement
            text = text,
            right = right,
            chars = ns.ShortNames(known, 3),
            knownBy = known,
        })
    end
    SetRows(entries)
end

-- Recherche par nom ou lien.
local function Search(text)
    local id = ns.ItemIDFromText(text) or tonumber(text or "")
    if id then
        ns.ShowItem(id)
        return
    end
    win.currentItem = nil
    local found = ns.FindReagentsByName(text)
    if #found == 1 then
        ns.ShowItem(found[1])
        return
    end
    SetHeader(nil, (#found == 0 and strtrim(text or "") ~= "") and L.NOT_FOUND or "")
    local entries = {}
    for _, fid in ipairs(found) do
        table.insert(entries, {
            itemID = fid,
            selectable = true,
            text = C_Item.GetItemNameByID(fid),
            right = string.format(L.RECIPES, #ns.GetRecipesFor(fid)),
        })
    end
    SetRows(entries)
end

local function ReceiveCursorItem()
    local kind, itemID = GetCursorInfo()
    if kind == "item" and itemID then
        ClearCursor()
        win.search:SetText("")
        ns.ShowItem(itemID)
    end
end

local function CreateWindow()
    win = CreateFrame("Frame", "UsedInFrame", UIParent, "BasicFrameTemplateWithInset")
    win:SetSize(600, 480)
    win:SetPoint("CENTER")
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetClampedToScreen(true)
    win:SetFrameStrata("HIGH")
    tinsert(UISpecialFrames, "UsedInFrame") -- fermeture avec Échap

    win.title = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.title:SetPoint("TOP", 0, -5)
    win.title:SetText(L.SEARCH_TITLE)

    -- Case où l'on dépose un objet.
    local slot = CreateFrame("Button", nil, win)
    slot:SetSize(40, 40)
    slot:SetPoint("TOPLEFT", 14, -32)
    local bg = slot:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture("Interface\\Buttons\\UI-EmptySlot-Disabled")
    bg:SetTexCoord(0.15, 0.85, 0.15, 0.85)
    win.slotIcon = slot:CreateTexture(nil, "ARTWORK")
    win.slotIcon:SetAllPoints()
    slot:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    slot:RegisterForClicks("LeftButtonUp")
    slot:SetScript("OnReceiveDrag", ReceiveCursorItem)
    slot:SetScript("OnClick", ReceiveCursorItem)
    slot:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if win.currentItem then
            GameTooltip:SetItemByID(win.currentItem)
        else
            GameTooltip:SetText(L.DROP_HINT)
        end
        GameTooltip:Show()
    end)
    slot:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Champ de recherche : nom d'objet, ou lien collé par Maj+clic.
    local search = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
    search:SetAutoFocus(false)
    search:SetHeight(22)
    search:SetPoint("TOPLEFT", slot, "TOPRIGHT", 14, 0)
    search:SetPoint("RIGHT", win, "RIGHT", -16, 0)
    search:SetScript("OnEnterPressed", function(self) Search(self:GetText()); self:ClearFocus() end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    search:SetScript("OnTextChanged", function(self, userInput)
        if userInput then Search(self:GetText()) end
    end)
    win.search = search

    local hint = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("LEFT", search, "LEFT", 2, 0)
    hint:SetText(L.SEARCH_HINT)
    search:HookScript("OnEditFocusGained", function() hint:Hide() end)
    search:HookScript("OnEditFocusLost", function(self) hint:SetShown(self:GetText() == "") end)

    win.header = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    win.header:SetPoint("TOPLEFT", search, "BOTTOMLEFT", -4, -4)
    win.header:SetPoint("RIGHT", win, "RIGHT", -16, 0)
    win.header:SetJustifyH("LEFT")
    win.header:SetWordWrap(false)

    -- Filtres (les mêmes que dans les options).
    win.checks = {}
    local prev
    for _, f in ipairs({
        { "onlyMyProfessions", L.OPT_MY_PROFS, L.OPT_MY_PROFS_DESC },
        { "onlyLearned", L.OPT_LEARNED, L.OPT_LEARNED_DESC },
        { "accountWide", L.OPT_ACCOUNT, L.OPT_ACCOUNT_DESC },
    }) do
        local cb = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        if prev then
            cb:SetPoint("LEFT", prev.label, "RIGHT", 12, 0)
        else
            cb:SetPoint("TOPLEFT", 12, -80)
        end
        cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        cb.label:SetText(f[2])
        cb.key = f[1]
        cb:SetScript("OnClick", function(self)
            UsedInDB.settings[self.key] = self:GetChecked() and true or false
            ns.RefreshWindow()
        end)
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(f[2])
            GameTooltip:AddLine(f[3], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        table.insert(win.checks, cb)
        prev = cb
    end

    -- En-têtes de colonnes, en doré comme dans l'interface du jeu.
    local function Header(text, anchorPoint, x, width)
        local fs = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", win, anchorPoint, x, -110)
        if width then fs:SetWidth(width) end
        fs:SetJustifyH("LEFT")
        fs:SetText(text)
        return fs
    end
    Header(L.COL_RECIPE, "TOPLEFT", 38, nil)
    Header(L.COL_PROF, "TOPRIGHT", -34 - COL_CHARS_W - 8 - COL_PROF_W, COL_PROF_W)
    Header(L.COL_CHARS, "TOPRIGHT", -34 - COL_CHARS_W, COL_CHARS_W)

    -- Liste des résultats.
    local scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -126)
    scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(550, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self, w) content:SetWidth(w) end)
    win.scroll, win.content = scroll, content

    -- Rafraîchit l'affichage quand le jeu reçoit les noms d'objets manquants.
    win:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    win:SetScript("OnEvent", function()
        if win.refreshPending then return end
        win.refreshPending = true
        C_Timer.After(0.3, function()
            win.refreshPending = false
            if not win:IsShown() then return end
            if win.currentItem then ns.ShowItem(win.currentItem) else Search(win.search:GetText()) end
        end)
    end)
end

-- Maj+clic sur un objet pendant que le champ de recherche a le focus : on colle le lien.
local function OnInsertLink(link)
    if win and win:IsShown() and win.search:HasFocus() and link then
        win.search:SetText(link)
        Search(link)
        return true
    end
end
if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", OnInsertLink) end
if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", OnInsertLink) end

function ns.ShowWindow(text)
    if not win then CreateWindow() end
    ns.PreloadReagentNames()
    for _, cb in ipairs(win.checks) do cb:SetChecked(UsedInDB.settings[cb.key]) end
    win:Show()
    if text and text ~= "" then
        win.search:SetText(text)
        Search(text)
    end
end

function ns.RefreshWindow()
    if not (win and win:IsShown()) then return end
    for _, cb in ipairs(win.checks) do cb:SetChecked(UsedInDB.settings[cb.key]) end
    if win.currentItem then ns.ShowItem(win.currentItem) else Search(win.search:GetText()) end
end
