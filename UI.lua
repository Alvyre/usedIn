local _, ns = ...
local L = ns.L

local ROW_HEIGHT = 22
local COL_PROF_W = 120
local COL_CHARS_W = 130
local MAX_ROWS = 300
local SEARCH_DELAY = 0.2 -- seconds without typing before the search runs
local win, rows = nil, {}
local RefreshContent -- defined at the end of the file
local SetTab, CreateTabs, CreateSendView -- tabs: defined below the search screen

-- Search window filters when it opens: everything shown, all characters counted.
function ns.DefaultSearchFilters()
    return { onlyMyProfessions = false, onlyLearned = false, accountWide = true }
end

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
        -- An item the server doesn't know would show "Retrieving item information"
        -- forever: show the recipe spell instead.
        if self.itemID and not (ns.unknownItems[self.itemID] and self.recipe and self.recipe.recipeID) then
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
                local link = ns.ItemLink(self.itemID)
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
    local all = {}
    for _, r in ipairs(ns.byReagent[itemID] or {}) do
        if not ns.IsHiddenRecipe(r) then table.insert(all, r) end
    end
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
    if ns.IsWished(itemID) then
        line1 = string.format("%s  |cffffd100%s|r", line1, L.DETAIL_WISHED)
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

-- History for the "Back" button: shown item, locked or wished list, or current search
-- (empty text = home screen).
local history, restoring = {}, false

local function UpdateBackButton()
    if win then win.back:SetEnabled(#history > 0) end
end

local function PushState()
    if restoring or not win then return end
    table.insert(history, {
        item = win.currentItem,
        list = win.showingList,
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
    SetTab("search")
    win.currentItem = itemID
    local recipes = ns.GetRecipesFor(itemID, win.filters)
    SetHeader(itemID, string.format("%s — %s", ns.ItemText(itemID),
        #recipes > 0 and string.format(L.RECIPES, #recipes) or L.NO_RESULT))

    local entries = {}
    for _, r in ipairs(recipes) do
        local right = ns.ProfessionText(r)
        local known = ns.KnownBy(r, win.filters)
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

-- List of locked or wished items (click: see its recipes). kind: "locks" or "wishes".
local function ShowItemList(kind)
    if win and win.showingList ~= kind then PushState() end
    ns.ShowWindow()
    SetTab("search")
    win.currentItem = nil
    win.search:SetText("")
    local list = kind == "wishes" and ns.WishedItems() or ns.LockedItems()
    SetHeader(nil, string.format(kind == "wishes" and L.WISHED_LIST or L.LOCKED_LIST, #list))
    local entries = {}
    for _, itemID in ipairs(list) do
        table.insert(entries, {
            itemID = itemID,
            selectable = true,
            text = ns.ItemText(itemID),
            right = string.format(L.RECIPES, ns.CountRecipesFor(itemID, win.filters)),
        })
    end
    SetRows(entries, kind)
    win.showingList = kind
    ShowHome(false)
    ApplyLayout(false)
    ns.UpdateLockButton()
end

function ns.ShowLockedList() ShowItemList("locks") end
function ns.ShowWishedList() ShowItemList("wishes") end

-- Updates the lock and wish buttons for the shown item (or the lists).
function ns.UpdateLockButton()
    if not win then return end
    if win.currentItem then
        win.showingList = nil
        win.lockButton:SetText(ns.IsLocked(win.currentItem) and L.UNLOCK or L.LOCK)
        win.wishButton:SetText(ns.IsWished(win.currentItem) and L.UNWISH or L.WISH)
    else
        win.lockButton:SetText(string.format(L.LOCKED_BUTTON, #ns.LockedItems()))
        win.wishButton:SetText(string.format(L.WISHED_BUTTON, #ns.WishedItems()))
    end
    -- Longer labels ("Remove wish" in some languages): the button grows to fit.
    local fs = win.wishButton:GetFontString()
    local textWidth = fs and fs:GetStringWidth() or 0
    win.wishButton:SetWidth(math.max(100, math.min(170, textWidth + 24)))
end

-- Search by name or link.
local function Search(text)
    local id = ns.ItemIDFromText(text) or tonumber(text or "")
    if id then
        ns.ShowItem(id)
        return
    end
    win.currentItem = nil
    win.showingList = nil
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
            right = string.format(L.RECIPES, ns.CountRecipesFor(fid, win.filters)),
        })
    end
    SetRows(entries, string.format("search:%s", text))
    ns.UpdateLockButton()
end

-- Remove the shown item and go back to the home screen.
local function ClearItem()
    if not (win.currentItem or win.showingList or win.search:GetText() ~= "") then return end
    PushState()
    win.currentItem = nil
    win.showingList = nil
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
    elseif state.list then
        ShowItemList(state.list)
    else
        win.currentItem = nil
        win.showingList = nil
        win.search:SetText(state.text or "")
        Search(state.text or "")
    end
    restoring = false
    UpdateBackButton()
end


-- Tabs (bank style, right of the window) ------------------------------------------------
-- Search: the screens above. My characters / Guild and friends: reagents in the bags
-- useful to others, like the mail panel but anywhere.

local TABS = {
    { id = "search", icon = "Interface\\Icons\\INV_Misc_Spyglass_02", label = "TAB_SEARCH", desc = "TAB_SEARCH_DESC" },
    { id = "own", icon = "Interface\\Icons\\INV_Misc_Head_Human_01", label = "TAB_OWN", desc = "TAB_OWN_DESC" },
    { id = "shared", icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01", label = "TAB_SHARED", desc = "TAB_SHARED_DESC" },
}
local SEND_HEADER_H, SEND_SUB_H, SEND_ITEM_H = 22, 16, 30
local GOLD = { 1, 0.82, 0 }
local sendRows = { headers = {}, subs = {}, items = {} }

-- Selected tab: gold border and glow. Others: dimmed a little, never grey.
local function StyleTabButton(b, selected)
    b.glow:SetShown(selected)
    if selected then
        b:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
        b.icon:SetVertexColor(1, 1, 1)
    else
        b:SetBackdropBorderColor(0.37, 0.33, 0.27, 1)
        b.icon:SetVertexColor(0.7, 0.7, 0.7)
    end
end

CreateTabs = function()
    win.tabs = {}
    for i, t in ipairs(TABS) do
        local b = CreateFrame("Button", nil, win, "BackdropTemplate")
        b:SetSize(38, 38)
        b:SetPoint("TOPLEFT", win, "TOPRIGHT", 2, -36 - (i - 1) * 46)
        b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
        b:SetBackdropColor(0, 0, 0, 0.9)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", 3, -3)
        b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
        b.icon:SetTexture(t.icon)
        -- The glow needs ADD blending: as a checked texture its black background hid
        -- the icon (seen in game).
        b.glow = b:CreateTexture(nil, "OVERLAY")
        b.glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        b.glow:SetBlendMode("ADD")
        b.glow:SetAllPoints(b.icon)
        b.glow:Hide()
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        b.id = t.id
        b:SetScript("OnClick", function(self)
            SetTab(self.id)
            if self.id == "search" then RefreshContent() end
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L[t.label])
            GameTooltip:AddLine(L[t.desc], 1, 0.82, 0, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        win.tabs[t.id] = b
    end
end

-- Switches the visible tab (no refresh of the search screen: callers do it).
SetTab = function(id)
    if not win or win.tab == id then return end
    win.tab = id
    for tabID, b in pairs(win.tabs or {}) do StyleTabButton(b, tabID == id) end
    local search = id == "search"
    for _, w in ipairs(win.searchWidgets or {}) do w:SetShown(search) end
    if search then
        win.send:Hide()
        win.hint:SetShown(win.search:GetText() == "" and not win.search:HasFocus())
    else
        win.search:ClearFocus()
        win.hint:Hide()
        win.home:Hide()
        win.details:Hide()
        win.scroll:Hide()
        for _, cb in ipairs(win.checks) do cb:Hide() end
        for _, col in ipairs(win.cols) do col.fs:Hide() end
        win.send:Show()
        win.send.scroll:SetVerticalScroll(0)
        ns.RefreshSendView()
    end
end

local function ShowSendTooltip(self)
    local e = self.entry
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(e.itemID)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(string.format(L.MAIL_FOR, ns.ClassColored(e.recipient.name, e.recipient.class)), 1, 0.82, 0)
    GameTooltip:AddLine(e.reason, 1, 1, 1)
    if e.unsure then GameTooltip:AddLine(L.MAIL_RECIPE_UNSURE_DESC, 0.6, 0.6, 0.6, true) end
    if e.recipient.remote then
        local source = e.recipient.remote.source == "guild" and L.MAIL_SOURCE_GUILD or L.MAIL_SOURCE_FRIEND
        GameTooltip:AddLine(string.format(L.MAIL_SHARED, source, ns.ProfileAge(e.recipient.remote)), 0.6, 0.6, 0.6)
    end
    GameTooltip:AddLine(L.SEND_CLICK, 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

local function SendHeader(i)
    local h = sendRows.headers[i]
    if h then return h end
    h = CreateFrame("Button", nil, win.send.content)
    h:SetHeight(SEND_HEADER_H)
    local bg = h:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.24, 0.19, 0.08, 0.9)
    h:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    h.toggle = h:CreateTexture(nil, "ARTWORK")
    h.toggle:SetSize(14, 14)
    h.toggle:SetPoint("LEFT", 4, 0)
    h.name = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h.name:SetPoint("LEFT", h.toggle, "RIGHT", 4, 0)
    h.tag = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    h.tag:SetPoint("LEFT", h.name, "RIGHT", 6, 0)
    h.info = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    h.info:SetPoint("RIGHT", -6, 0)
    h:SetScript("OnClick", function(self)
        win.send.folded[self.key] = not win.send.folded[self.key] or nil
        ns.RefreshSendView()
    end)
    sendRows.headers[i] = h
    return h
end

local function SendSub(i)
    local fs = sendRows.subs[i]
    if fs then return fs end
    fs = win.send.content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetJustifyH("LEFT")
    sendRows.subs[i] = fs
    return fs
end

local function SendItem(i)
    local row = sendRows.items[i]
    if row then return row end
    row = CreateFrame("Button", nil, win.send.content)
    row:SetHeight(SEND_ITEM_H)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(26, 26)
    row.icon:SetPoint("LEFT", 22, 0)
    row.count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    row.count:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 1, -1)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, -1)
    row.text:SetPoint("RIGHT", -6, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.reason = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.reason:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
    row.reason:SetPoint("RIGHT", -6, 0)
    row.reason:SetJustifyH("LEFT")
    row.reason:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
        local e = self.entry
        if not e then return end
        if IsModifiedClick("CHATLINK") then
            local link = e.link or ns.ItemLink(e.itemID)
            if link then ChatEdit_InsertLink(link) end
        else
            win.search:SetText("")
            ns.ShowItem(e.itemID)
        end
    end)
    row:SetScript("OnEnter", ShowSendTooltip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    sendRows.items[i] = row
    return row
end

local function UpdateSendFooter()
    local send = win.send
    if win.tab ~= "shared" then
        send.updated:SetText("")
        send.sync:Hide()
        return
    end
    send.sync:Show()
    local t = ns.LastProfileTime()
    if not t then
        send.updated:SetText(L.MAIL_NEVER)
    elseif time() - t < 60 then
        send.updated:SetText(L.MAIL_UPDATED_NOW)
    else
        send.updated:SetText(string.format(L.MAIL_UPDATED, ns.ProfileAge({ time = t })))
    end
    local s = UsedInDB.settings
    local ready = (s.shareGuild or s.shareFriends) and ns.SyncCooldown() == 0
    send.sync:SetEnabled(ready)
    send.sync.icon:SetDesaturated(not ready)
    send.sync.icon:SetAlpha(ready and 1 or 0.5)
end

CreateSendView = function()
    local send = CreateFrame("Frame", nil, win)
    send:SetPoint("TOPLEFT", 12, -32)
    send:SetPoint("BOTTOMRIGHT", -10, 8)
    send:Hide()
    send.folded = {}

    send.title = send:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    send.title:SetPoint("TOPLEFT", 2, -2)
    send.sub = send:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    send.sub:SetPoint("TOPLEFT", send.title, "BOTTOMLEFT", 0, -4)
    send.sub:SetPoint("RIGHT", -4, 0)
    send.sub:SetJustifyH("LEFT")

    local scroll = CreateFrame("ScrollFrame", nil, send, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -46)
    scroll:SetPoint("BOTTOMRIGHT", -22, 24)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(560, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, w) content:SetWidth(w) end)
    send.scroll, send.content = scroll, content

    send.empty = send:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    send.empty:SetPoint("TOP", scroll, "TOP", 0, -40)
    send.empty:SetWidth(420)

    -- Footer (Guild and friends tab): age of shared profiles and sync button.
    local sync = CreateFrame("Button", nil, send)
    sync:SetSize(16, 16)
    sync:SetPoint("BOTTOMRIGHT", -4, 2)
    sync:SetMotionScriptsWhileDisabled(true)
    sync.icon = sync:CreateTexture(nil, "ARTWORK")
    sync.icon:SetAllPoints()
    sync.icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    sync:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    sync:SetScript("OnClick", function()
        if ns.ForceSync() then UpdateSendFooter() end
    end)
    sync:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.MAIL_SYNC)
        GameTooltip:AddLine(L.MAIL_SYNC_DESC, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    sync:SetScript("OnLeave", function() GameTooltip:Hide() end)
    send.sync = sync
    send.updated = send:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    send.updated:SetPoint("RIGHT", sync, "LEFT", -6, 0)

    -- Bags change: Mail.lua refreshes the list (ns.RefreshMailPanel, batched).
    -- The profile age changes over time.
    local elapsed = 0
    send:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 1 then return end
        elapsed = 0
        UpdateSendFooter()
    end)
    win.send = send
end

-- Fills the "My characters" or "Guild and friends" tab.
function ns.RefreshSendView()
    if not (win and win:IsShown() and win.send and win.send:IsShown()) then return end
    local send, kind = win.send, win.tab
    send.title:SetText(kind == "own" and L.SEND_OWN_TITLE or L.SEND_SHARED_TITLE)
    -- Guild and friends: with "Could be useful" off, only their wishes are listed.
    local sharedHint = UsedInDB.settings.usefulShared and L.SEND_SHARED_HINT or L.SEND_SHARED_HINT_WISHED
    send.sub:SetText(kind == "own" and L.SEND_HINT or sharedHint)
    local list = ns.SendSuggestions and ns.SendSuggestions(kind) or {}

    local groups, byKey = {}, {}
    for _, e in ipairs(list) do
        local key = string.format("%s:%s", e.recipient.source, e.recipient.name)
        local g = byKey[key]
        if not g then
            g = { key = key, recipient = e.recipient, entries = {} }
            byKey[key] = g
            table.insert(groups, g)
        end
        table.insert(g.entries, e)
    end

    local y, nh, ni, nsub = 0, 0, 0, 0
    for _, g in ipairs(groups) do
        nh = nh + 1
        local h = SendHeader(nh)
        local folded = send.folded[g.key]
        h.key = g.key
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", 0, -y)
        h:SetPoint("RIGHT", send.content, "RIGHT")
        h.toggle:SetTexture(folded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
        h.name:SetText(ns.ClassColored(g.recipient.name, g.recipient.class))
        h.tag:SetText(kind == "shared" and ns.RecipientTag(g.recipient) or "")
        local info
        if g.recipient.remote then
            info = string.format(L.SEND_AGE, ns.ProfileAge(g.recipient.remote))
        else
            info = tostring(#g.entries)
        end
        h.info:SetText(info)
        h:Show()
        y = y + SEND_HEADER_H + 2
        if not folded then
            local hasWanted, lastKind = g.entries[1] and g.entries[1].wanted, nil
            for _, e in ipairs(g.entries) do
                local entryKind = e.wanted and "wanted" or "useful"
                if hasWanted and entryKind ~= lastKind then
                    lastKind = entryKind
                    nsub = nsub + 1
                    local fs = SendSub(nsub)
                    fs:ClearAllPoints()
                    fs:SetPoint("TOPLEFT", 22, -y - 3)
                    fs:SetText(entryKind == "wanted" and string.format(L.MAIL_SUB_WANTED, g.recipient.name) or L.MAIL_SUB_USEFUL)
                    fs:Show()
                    y = y + SEND_SUB_H
                end
                ni = ni + 1
                local row = SendItem(ni)
                row.entry = e
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                row:SetPoint("RIGHT", send.content, "RIGHT")
                row.icon:SetTexture(C_Item.GetItemIconByID(e.itemID))
                row.count:SetText(e.count > 1 and e.count or "")
                row.text:SetText(e.link or ns.ItemText(e.itemID))
                row.reason:SetText(e.reason)
                row:Show()
                y = y + SEND_ITEM_H
            end
            y = y + 4
        end
    end
    for i = nh + 1, #sendRows.headers do sendRows.headers[i]:Hide() end
    for i = ni + 1, #sendRows.items do sendRows.items[i]:Hide(); sendRows.items[i].entry = nil end
    for i = nsub + 1, #sendRows.subs do sendRows.subs[i]:Hide() end
    send.content:SetHeight(math.max(1, y))

    local s = UsedInDB.settings
    if #groups > 0 then
        send.empty:SetText("")
    elseif kind == "shared" and not (s.shareGuild or s.shareFriends) then
        send.empty:SetText(L.MAIL_SYNC_OFF)
    else
        send.empty:SetText(L.MAIL_EMPTY)
    end
    UpdateSendFooter()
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

    -- Wish button: add the shown item to the wishes (or remove it), or open the wish list.
    local wishButton = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    wishButton:SetSize(120, 22)
    wishButton:SetPoint("RIGHT", lockButton, "LEFT", -6, 0)
    wishButton:SetScript("OnClick", function()
        if win.currentItem then
            ns.ToggleWished(win.currentItem)
        else
            ns.ShowWishedList()
        end
    end)
    wishButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.WISH_HELP, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    wishButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    win.wishButton = wishButton

    -- "Back" button: returns to the previous screen (item, list or home).
    local back = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    back:SetSize(90, 22)
    back:SetPoint("RIGHT", wishButton, "LEFT", -6, 0)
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
    -- Typing: search once the player pauses (SEARCH_DELAY), not on every key.
    -- typedID numbers the keystrokes: a newer one, or Enter, cancels the pending search.
    local typedID = 0
    search:SetScript("OnEnterPressed", function(self)
        typedID = typedID + 1
        Search(self:GetText())
        self:ClearFocus()
    end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    search:SetScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        typedID = typedID + 1
        local id = typedID
        C_Timer.After(SEARCH_DELAY, function()
            -- Skip it if the window closed or another tab hid the search box meanwhile.
            if id ~= typedID or not self:IsVisible() then return end
            Search(self:GetText())
        end)
    end)
    win.search = search

    local hint = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("LEFT", search, "LEFT", 2, 0)
    hint:SetText(L.SEARCH_HINT)
    search:HookScript("OnEditFocusGained", function() hint:Hide() end)
    search:HookScript("OnEditFocusLost", function(self) hint:SetShown(self:GetText() == "") end)
    win.hint = hint

    win.header = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    win.header:SetPoint("TOPLEFT", search, "BOTTOMLEFT", -4, -4)
    win.header:SetPoint("RIGHT", win, "RIGHT", -16, 0)
    win.header:SetJustifyH("LEFT")
    win.header:SetWordWrap(false)

    -- One-shot filters: they start from the defaults each time the window opens and
    -- never change the tooltip's filters (the settings).
    win.checks = {}
    win.filters = ns.DefaultSearchFilters()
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
            win.filters[self.key] = self:GetChecked() and true or false
            RefreshContent()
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
    -- Closing the window brings it back to the search tab for next time.
    win:HookScript("OnHide", function() SetTab("search") end)

    -- Widgets of the search tab that stay put (the others follow the screen shown).
    win.searchWidgets = { slot, lockButton, wishButton, back, search, win.header }
    CreateSendView()
    CreateTabs()

    -- Refresh the display when the game receives missing item data. Several items
    -- often arrive together: one refresh 0.3 s after the first one is enough.
    ns.OnItemInfoReceived(function()
        if win.refreshPending or not win:IsShown() then return end
        win.refreshPending = true
        C_Timer.After(0.3, function()
            win.refreshPending = false
            if not win:IsShown() then return end
            if win.tab ~= "search" then
                ns.RefreshSendView()
            elseif win.currentItem then
                ns.ShowItem(win.currentItem)
            else
                Search(win.search:GetText())
            end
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
    local reopened = not win:IsShown()
    if reopened then
        win.filters = ns.DefaultSearchFilters()
        for _, cb in ipairs(win.checks) do cb:SetChecked(win.filters[cb.key]) end
        -- The window always opens on the search tab.
        SetTab("search")
    end
    win:Show()
    if text and text ~= "" then
        SetTab("search")
        win.search:SetText(text)
        Search(text)
    elseif reopened then
        -- Shown item, locked list, search or home screen, as left.
        RefreshContent()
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
    if win.tab ~= "search" then
        ns.RefreshSendView()
        return
    end
    RefreshContent()
end

-- Redraws what the window shows (current item, locked or wished list, or search).
RefreshContent = function()
    if win.currentItem then
        ns.ShowItem(win.currentItem)
    elseif win.showingList then
        ShowItemList(win.showingList)
    else
        Search(win.search:GetText())
    end
end
