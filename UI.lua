local _, ns = ...
local L = ns.L

local ROW_HEIGHT = 22
local COL_PROF_W = 120
local COL_CHARS_W = 130
local MAX_ROWS = 300
local win, rows = nil, {}

local function ItemIcon(itemID)
    return itemID and C_Item.GetItemIconByID(itemID) or 134400 -- question mark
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
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.itemID then
            GameTooltip:SetItemByID(self.itemID)
        elseif self.recipe and self.recipe.recipeID then
            GameTooltip:SetSpellByID(self.recipe.recipeID) -- enchants: no created item
        else
            return
        end
        if self.knownBy and #self.knownBy > 0 then
            GameTooltip:AddLine(string.format(L.LEARNED_BY, table.concat(self.knownBy, ", ")), 0.4, 0.8, 1)
        end
        if self.recipe then
            ns.AddLearnSection(GameTooltip, self.recipe)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L.SHARE_HINT, 0.5, 0.5, 0.5)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnClick", function(self)
        if not self.itemID and not self.recipe then return end
        if IsModifiedClick("CHATLINK") then
            if self.recipe then
                ns.ShareRecipe(self.recipe)
            elseif self.itemID then
                local _, link = C_Item.GetItemInfo(self.itemID)
                if link then ChatEdit_InsertLink(link) end
            end
        elseif self.selectable then
            ns.ShowItem(self.itemID)
        end
    end)

    rows[i] = row
    return row
end

-- view: what the list shows (item, locks, search). The scroll position is kept when
-- the same view is refreshed (bag update, item names received...).
local function SetRows(entries, view)
    for i, e in ipairs(entries) do
        if i > MAX_ROWS then break end
        local row = GetRow(i)
        row.itemID = e.itemID
        row.selectable = e.selectable
        row.knownBy = e.knownBy
        row.recipe = e.recipe
        row.icon:SetTexture(e.icon or ItemIcon(e.itemID))
        row.text:SetText(e.text or "")
        row.right:SetText(e.right or "")
        row.chars:SetText(e.chars or "")
        row:Show()
    end
    for i = #entries + 1, #rows do rows[i]:Hide() end
    win.content:SetHeight(math.max(1, math.min(#entries, MAX_ROWS) * ROW_HEIGHT))
    if view ~= win.rowsView then win.scroll:SetVerticalScroll(0) end
    win.rowsView = view
end

local function SetHeader(itemID, text)
    win.slotIcon:SetTexture(itemID and ItemIcon(itemID) or nil)
    win.header:SetText(text or "")
end

-- Layout: the item card (when shown) pushes the filters and the list down.
local FILTERS_Y, DETAILS_H = -80, 74
local function ApplyLayout(hasDetails)
    local y = hasDetails and (FILTERS_Y - DETAILS_H) or FILTERS_Y
    win.details:SetShown(hasDetails)
    win.checks[1]:ClearAllPoints()
    win.checks[1]:SetPoint("TOPLEFT", 12, y)
    for _, col in ipairs(win.cols) do
        col.fs:ClearAllPoints()
        col.fs:SetPoint("TOPLEFT", win, col.anchor, col.x, y - 30)
    end
    win.scroll:ClearAllPoints()
    win.scroll:SetPoint("TOPLEFT", 12, y - 46)
    win.scroll:SetPoint("BOTTOMRIGHT", -30, 10)
end

-- Home screen (nothing searched) or result list.
local function ShowHome(show)
    win.home:SetShown(show)
    for _, cb in ipairs(win.checks) do cb:SetShown(not show) end
    for _, col in ipairs(win.cols) do col.fs:SetShown(not show) end
    win.scroll:SetShown(not show)
    if show then
        ApplyLayout(false)
        ns.RefreshHome()
    end
end

-- Item card: count, lock, counters, professions, interested characters.
local function UpdateDetails(itemID)
    local all = ns.byReagent[itemID] or {}
    local known, byProf, profOrder = 0, {}, {}
    for _, r in ipairs(all) do
        for _, c in pairs(UsedInDB.chars) do
            if c.learned and c.learned[r.key] then known = known + 1; break end
        end
        if not byProf[r.prof] then
            byProf[r.prof] = 0
            table.insert(profOrder, r.prof)
        end
        byProf[r.prof] = byProf[r.prof] + 1
    end
    table.sort(profOrder, function(a, b) return byProf[a] > byProf[b] end)

    local bags = C_Item.GetItemCount(itemID) or 0
    local total = C_Item.GetItemCount(itemID, true) or bags
    local line1 = string.format(L.DETAIL_COUNT, total, bags, total - bags)
    if ns.IsLocked(itemID) then
        line1 = string.format("%s  |cffe8c35a%s|r", line1, L.DETAIL_LOCKED)
    end
    win.details.line1:SetText(line1)
    win.details.line2:SetText(string.format(L.DETAIL_STATS, #all, known, #ns.SkillUpRecipes(itemID)))

    local profs = {}
    for _, prof in ipairs(profOrder) do
        table.insert(profs, string.format("%s %d", ns.ProfessionName(prof), byProf[prof]))
    end
    win.details.line3:SetText(#profs > 0 and string.format(L.DETAIL_BY_PROF, table.concat(profs, ", ")) or "")

    local useful = {}
    for i, u in ipairs(ns.UsefulTo and ns.UsefulTo(itemID) or {}) do
        if i > 4 then
            table.insert(useful, "…")
            break
        end
        table.insert(useful, string.format("%s (%s)", u.name, u.reason))
    end
    win.details.line4:SetText(#useful > 0 and string.format(L.DETAIL_USEFUL, table.concat(useful, ", ")) or "")
end

-- History for the "Back" button: shown item, locked list or current search
-- (empty text = home screen).
local history, restoring = {}, false

local function UpdateBackButton()
    if win then win.back:SetEnabled(#history > 0) end
end

local function PushState()
    if restoring or not win then return end
    table.insert(history, {
        item = win.currentItem,
        locks = win.showingLocks,
        text = win.search:GetText(),
    })
    if #history > 30 then table.remove(history, 1) end
    UpdateBackButton()
end

-- Show the recipes that use an item.
function ns.ShowItem(itemID)
    -- New item (not just a refresh): remember the previous screen.
    if win and itemID ~= win.currentItem then PushState() end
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
            icon = (not r.item or r.item == 0) and 136244 or nil, -- enchant icon
            text = text,
            right = right,
            chars = ns.ShortNames(known, 3),
            knownBy = known,
            recipe = r,
        })
    end
    SetRows(entries, string.format("item:%d", itemID))
    ShowHome(false)
    UpdateDetails(itemID)
    ApplyLayout(true)
    ns.UpdateLockButton()
end

-- List of locked reagents (click: see its recipes).
function ns.ShowLockedList()
    if win and not win.showingLocks then PushState() end
    ns.ShowWindow()
    win.currentItem = nil
    win.search:SetText("")
    local list = ns.LockedItems()
    SetHeader(nil, string.format(L.LOCKED_LIST, #list))
    local entries = {}
    for _, itemID in ipairs(list) do
        local name, link = C_Item.GetItemInfo(itemID)
        if not name then C_Item.RequestLoadItemDataByID(itemID) end
        table.insert(entries, {
            itemID = itemID,
            selectable = true,
            text = link or string.format("item:%d", itemID),
            right = string.format(L.RECIPES, #ns.GetRecipesFor(itemID)),
        })
    end
    SetRows(entries, "locks")
    win.showingLocks = true
    ShowHome(false)
    ApplyLayout(false)
    ns.UpdateLockButton()
end

function ns.UpdateLockButton()
    if not win then return end
    if win.currentItem then
        win.showingLocks = false
        win.lockButton:SetText(ns.IsLocked(win.currentItem) and L.UNLOCK or L.LOCK)
    else
        win.lockButton:SetText(string.format(L.LOCKED_BUTTON, #ns.LockedItems()))
    end
end

-- Search by name or link.
local function Search(text)
    local id = ns.ItemIDFromText(text) or tonumber(text or "")
    if id then
        ns.ShowItem(id)
        return
    end
    win.currentItem = nil
    win.showingLocks = false
    local found = ns.FindReagentsByName(text)
    if #found == 1 then
        ns.ShowItem(found[1])
        return
    end
    if strtrim(text or "") == "" then
        SetHeader(nil, "")
        SetRows({}, "home")
        ShowHome(true)
        ns.UpdateLockButton()
        return
    end
    ShowHome(false)
    ApplyLayout(false)
    SetHeader(nil, #found == 0 and L.NOT_FOUND or "")
    local entries = {}
    for _, fid in ipairs(found) do
        table.insert(entries, {
            itemID = fid,
            selectable = true,
            text = C_Item.GetItemNameByID(fid),
            right = string.format(L.RECIPES, #ns.GetRecipesFor(fid)),
        })
    end
    SetRows(entries, string.format("search:%s", text))
    ns.UpdateLockButton()
end

-- Remove the shown item and go back to the home screen.
local function ClearItem()
    if not (win.currentItem or win.showingLocks or win.search:GetText() ~= "") then return end
    PushState()
    win.currentItem = nil
    win.showingLocks = false
    win.search:SetText("")
    Search("")
end

local function GoBack()
    local state = table.remove(history)
    if not state then return end
    restoring = true
    if state.item then
        win.search:SetText(state.text or "")
        ns.ShowItem(state.item)
    elseif state.locks then
        ns.ShowLockedList()
    else
        win.currentItem = nil
        win.showingLocks = false
        win.search:SetText(state.text or "")
        Search(state.text or "")
    end
    restoring = false
    UpdateBackButton()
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
    win:SetSize(640, 580)
    win:SetPoint("CENTER")
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetClampedToScreen(true)
    win:SetFrameStrata("HIGH")
    tinsert(UISpecialFrames, "UsedInFrame") -- close with Escape

    win.title = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    win.title:SetPoint("TOP", 0, -5)
    win.title:SetText(L.SEARCH_TITLE)

    -- Slot to drop an item on.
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
    slot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    slot:RegisterForDrag("LeftButton")
    slot:SetScript("OnReceiveDrag", ReceiveCursorItem)
    -- Left-click: drop the held item. Right-click: remove the shown item.
    slot:SetScript("OnClick", function(_, button)
        if button == "RightButton" then ClearItem() else ReceiveCursorItem() end
    end)
    -- Dragging the item out of the slot also removes it.
    slot:SetScript("OnDragStart", function()
        if win.currentItem and not GetCursorInfo() then ClearItem() end
    end)
    slot:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if win.currentItem then
            GameTooltip:SetItemByID(win.currentItem)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L.SLOT_CLEAR_HINT, 0.5, 0.5, 0.5, true)
        else
            GameTooltip:SetText(L.DROP_HINT)
        end
        GameTooltip:Show()
    end)
    slot:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Button: lock the shown item, or open the list of locked items.
    local lockButton = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    lockButton:SetSize(120, 22)
    lockButton:SetPoint("TOPRIGHT", -12, -32)
    lockButton:SetScript("OnClick", function()
        if win.currentItem then
            ns.ToggleLocked(win.currentItem)
        else
            ns.ShowLockedList()
        end
    end)
    lockButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.LOCK_HELP, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    lockButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    win.lockButton = lockButton

    -- "Back" button: returns to the previous screen (item, list or home).
    local back = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    back:SetSize(90, 22)
    back:SetPoint("RIGHT", lockButton, "LEFT", -6, 0)
    back:SetText(L.BACK)
    back:SetScript("OnClick", GoBack)
    back:Disable()
    win.back = back

    -- Search box: item name, or link pasted with Shift-click.
    local search = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
    search:SetAutoFocus(false)
    search:SetHeight(22)
    search:SetPoint("TOPLEFT", slot, "TOPRIGHT", 14, 0)
    search:SetPoint("RIGHT", back, "LEFT", -10, 0)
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

    -- Filters (same as in the settings).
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

    -- Column headers, in gold like the game's interface.
    win.cols = {}
    local function Header(text, anchorPoint, x, width)
        local fs = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", win, anchorPoint, x, -110)
        if width then fs:SetWidth(width) end
        fs:SetJustifyH("LEFT")
        fs:SetText(text)
        table.insert(win.cols, { fs = fs, anchor = anchorPoint, x = x })
        return fs
    end
    Header(L.COL_RECIPE, "TOPLEFT", 38, nil)
    Header(L.COL_PROF, "TOPRIGHT", -34 - COL_CHARS_W - 8 - COL_PROF_W, COL_PROF_W)
    Header(L.COL_CHARS, "TOPRIGHT", -34 - COL_CHARS_W, COL_CHARS_W)

    -- Result list.
    local scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -126)
    scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(550, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self, w) content:SetWidth(w) end)
    win.scroll, win.content = scroll, content

    -- Card of the shown item.
    local details = CreateFrame("Frame", nil, win, "BackdropTemplate")
    details:SetPoint("TOPLEFT", 12, FILTERS_Y + 2)
    details:SetPoint("RIGHT", -12, 0)
    details:SetHeight(DETAILS_H - 6)
    details:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    details:SetBackdropColor(0.1, 0.075, 0.05, 0.9)
    details:SetBackdropBorderColor(0.23, 0.17, 0.09, 1)
    local previous
    for i = 1, 4 do
        local fs = details:CreateFontString(nil, "OVERLAY", i == 2 and "GameFontHighlightSmall" or "GameFontDisableSmall")
        if previous then
            fs:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -3)
        else
            fs:SetPoint("TOPLEFT", 8, -6)
        end
        fs:SetPoint("RIGHT", -8, 0)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        if i ~= 2 then fs:SetTextColor(0.75, 0.68, 0.55) end
        details[string.format("line%d", i)] = fs
        previous = fs
    end
    details:Hide()
    win.details = details

    ns.CreateHome(win)

    -- Refresh the display when the game receives missing item names.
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

-- Shift-click an item while the search box has focus: paste the link.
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
    elseif not win.currentItem and not win.showingLocks and win.search:GetText() == "" then
        ShowHome(true)
    end
end

function ns.ToggleWindow()
    if win and win:IsShown() then win:Hide() else ns.ShowWindow() end
end

-- Called when a setting changes: refreshes the window, bags and button.
function ns.RefreshWindow()
    ns.RefreshBags()
    ns.UpdateMinimapButton()
    ns.RefreshMailPanel()
    ns.QueueProfileBroadcast()
    if not (win and win:IsShown()) then return end
    for _, cb in ipairs(win.checks) do cb:SetChecked(UsedInDB.settings[cb.key]) end
    if win.currentItem then
        ns.ShowItem(win.currentItem)
    elseif win.showingLocks then
        ns.ShowLockedList()
    else
        Search(win.search:GetText())
    end
end
