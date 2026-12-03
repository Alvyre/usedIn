local _, ns = ...
local L = ns.L

-- Panel to the right of the mail window: bag reagents useful to your other
-- characters, and (if sharing is on) to your friends and guild members.
-- One click prepares the mail: recipient filled in and item attached.

local HEADER_HEIGHT = 22
local ITEM_HEIGHT = 30
local MAX_ITEMS = 100
local SOURCE_ORDER = { own = 1, guild = 2, friend = 3 }
local TABS = { "all", "own", "guild", "friend" }

local panel, tab            -- expanded panel, tab of the folded panel
local headers, items, subs = {}, {}, {}
local SUB_HEIGHT = 16
local active = false        -- the mail window is open

local function UI() return UsedInDB.mailUI end

local function ClassColored(name, class)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if color and color.colorStr then
        return string.format("|c%s%s|r", color.colorStr, name)
    end
    return name
end

-- Realms that can receive mail from here: mine and its connected realms
-- (a normal realm is never connected to a PvP realm).
local function MailableRealms()
    local mine = ns.MyRealm()
    local realms = { [mine] = true, [""] = true }
    if GetAutoCompleteRealms then
        for _, realm in ipairs(GetAutoCompleteRealms() or {}) do
            realms[(realm:gsub("[%s%-]", ""))] = true
        end
    end
    return realms, mine
end

local function RealmOf(fullName, default)
    local realm = fullName and fullName:match("%-(.+)$")
    return realm and realm:gsub("[%s%-]", "") or default
end

-- Possible recipients: my other characters, then profiles shared by my friends and
-- my guild. Only those of my faction, on my realm or a connected realm.
local function Recipients()
    local list = {}
    local me = ns.CurrentChar()
    local myFaction = UnitFactionGroup("player")
    local realms, myRealm = MailableRealms()
    local seen = {}
    for key, c in pairs(UsedInDB.chars) do
        local realm = RealmOf(key, myRealm)
        seen[ns.NormalizeSender(key)] = true
        if c ~= me and c.name and c.faction == myFaction and realms[realm] then
            local name = realm == myRealm and c.name or string.format("%s-%s", c.name, realm)
            table.insert(list, { profile = c, name = name, class = c.class, own = true, source = "own" })
        end
    end
    -- One entry per player: a friend who is also in the guild shows once, under "Guild".
    local remote = {}
    for fullName, p in pairs(UsedInDB.remote) do
        local key, short = ns.NormalizeSender(fullName)
        local other = remote[key]
        -- "bn47": Battle.net profile without a character name (older versions): never shown.
        if not seen[key] and short ~= "" and not short:match("^bn%d+$") and (not other or (p.time or 0) > (other.p.time or 0)) then
            remote[key] = { p = p, short = short, guild = p.source == "guild" or (other and other.guild),
                friend = p.friend or (other and other.friend) }
        elseif other then
            other.guild = other.guild or p.source == "guild"
            other.friend = other.friend or p.friend
        end
    end
    for key, e in pairs(remote) do
        local p = e.p
        local realm = RealmOf(key, myRealm)
        if p.faction == myFaction and realms[realm] then
            local name = realm == myRealm and e.short or key
            local guild = e.guild or ns.IsGuildmate(key)
            -- Guild wins in "All"; a guildmate who is also a friend shows in both tabs.
            table.insert(list, { profile = p, name = name, class = p.class, remote = p,
                source = guild and "guild" or "friend",
                alsoFriend = guild and (e.friend or ns.IsFriend(key)) or nil })
        end
    end
    return list
end

-- Recipes taught by an item (scroll, plans, formula...): item -> recipe.
local teach
local function RecipeTaughtBy(itemID)
    if not teach then
        teach = {}
        for recipeID, src in pairs(ns.RecipeSources or {}) do
            local r = src.t and ns.byRecipeID[recipeID]
            if r then teach[src.t] = r end
        end
    end
    return teach[itemID]
end

-- Professions read on each profile (window opened once), found from its learned
-- recipes. Built once per profile, then emptied by each Suggestions() and
-- UsefulTo() call so a new scan is seen.
local checkedProfs = {}

-- Has this profession been read on this character (window opened once)?
-- If not, we can't tell whether it already knows the recipe.
local function ProfessionChecked(profile, prof)
    local profs = checkedProfs[profile]
    if not profs then
        profs = {}
        for key in pairs(profile.learned or {}) do
            local r = ns.byKey[key]
            if r then profs[r.prof] = true end
        end
        checkedProfs[profile] = profs
    end
    return profs[prof] == true
end

-- A recipe is wanted by a character who has the profession and doesn't know it yet.
local function RecipeReason(r, profile)
    if not (profile.profs and profile.profs[r.prof]) then return end
    if profile.learned and profile.learned[r.key] then return end
    local text = string.format(L.MAIL_RECIPE, ns.ProfessionText(r, profile))
    if ProfessionChecked(profile, r.prof) then return text, false end
    return string.format("%s %s", text, L.MAIL_RECIPE_UNSURE), true
end

-- Why this item is useful to this recipient, or nil.
-- Second result: true if we don't know yet whether the character knows the recipe.
-- Third result: true if the recipient wished this item (it asked for it).
-- Locks are private and never count here.
local function Reason(itemID, recipient)
    local wishes = recipient.profile.wished
    local wanted = wishes and wishes[itemID] and true or false
    -- "Could be useful" (not wished) can be turned off, separately for my characters
    -- and for guild and friends.
    if not wanted then
        local s = UsedInDB.settings
        if recipient.source == "own" then
            if not s.usefulOwn then return end
        elseif not s.usefulShared then
            return
        end
    end
    local taught = RecipeTaughtBy(itemID)
    if taught then
        local text, unsure = RecipeReason(taught, recipient.profile)
        if text then return text, unsure, wanted end
    else
        -- Reagents any vendor sells (vials, threads, spices...) are only offered when wished.
        local bought = ns.VendorItems and ns.VendorItems[itemID]
        local recipes = (wanted or not bought) and ns.SkillUpRecipes(itemID, recipient.profile) or {}
        if #recipes > 0 then
            return ns.ProfessionText(recipes[1], recipient.profile), false, wanted
        end
    end
    if wanted then
        -- The subtitle already says who wants it: show what the item is used for, if anything.
        local r = ns.byReagent[itemID] and ns.byReagent[itemID][1]
        local prof = r and r.prof and ns.ProfessionName(r.prof)
        return prof or L.MAIL_WISHED_ITEM, false, true
    end
end

-- /usedin mail: explains why a character doesn't show up in the panel.
function ns.MailDebug()
    local me = ns.CurrentChar()
    local myFaction = UnitFactionGroup("player")
    local realms, myRealm = MailableRealms()
    print(string.format("UsedIn: %s (%s, %s)", me.name or "?", tostring(myFaction), myRealm))
    for key, c in pairs(UsedInDB.chars) do
        if c ~= me then
            local realm = RealmOf(key, myRealm)
            local wishes = {}
            for itemID in pairs(c.wished or {}) do
                table.insert(wishes, ns.ItemText(itemID))
            end
            local status
            if c.faction ~= myFaction then
                status = L.MAIL_DEBUG_FACTION
            elseif not realms[realm] then
                status = L.MAIL_DEBUG_REALM
            else
                status = L.MAIL_DEBUG_OK
            end
            print(string.format("- %s (%s, %s) : %s. %s", c.name or key, tostring(c.faction), realm, status,
                string.format(L.MAIL_DEBUG_WISHES, #wishes > 0 and table.concat(wishes, ", ") or "-")))
        end
    end
end

-- Characters (mine, guild, friends) this item would be useful to, for the /usedin window.
function ns.UsefulTo(itemID)
    wipe(checkedProfs)
    local list = {}
    for _, recipient in ipairs(Recipients()) do
        local reason = Reason(itemID, recipient)
        if reason then
            table.insert(list, { name = ClassColored(recipient.name, recipient.class), reason = reason })
        end
    end
    return list
end

-- info: the slot's C_Container.GetContainerItemInfo(). Its isBound field saves
-- building an ItemLocation for every slot; older clients without it use C_Item.IsBound.
local function IsBound(info, bag, slot)
    if info.isBound ~= nil then return info.isBound end
    if not (ItemLocation and C_Item.IsBound) then return false end
    local ok, bound = pcall(C_Item.IsBound, ItemLocation:CreateFromBagAndSlot(bag, slot))
    return ok and bound
end

local function Suggestions()
    wipe(checkedProfs)
    local recipients = Recipients()
    local list = {}
    if #recipients == 0 then return list end
    local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, lastBag do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID and not IsBound(info, bag, slot) then
                for _, recipient in ipairs(recipients) do
                    local reason, unsure, wanted = Reason(info.itemID, recipient)
                    if reason then
                        table.insert(list, {
                            bag = bag, slot = slot, itemID = info.itemID, count = info.stackCount or 1,
                            link = info.hyperlink, recipient = recipient, reason = reason, unsure = unsure,
                            wanted = wanted,
                        })
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b)
        local sa, sb = SOURCE_ORDER[a.recipient.source], SOURCE_ORDER[b.recipient.source]
        if sa ~= sb then return sa < sb end
        if a.recipient.name ~= b.recipient.name then return a.recipient.name < b.recipient.name end
        -- Under each character: the items it asked for (wished) first.
        if (a.wanted or false) ~= (b.wanted or false) then return a.wanted end
        return a.itemID < b.itemID
    end)
    return list
end

-- Same suggestions for the /usedin window, away from the mailbox. kind: "own" (my
-- characters) or "shared" (guild and friends). One entry per character and item, with
-- the stacks added up. Same order as the mail panel (wished items first).
function ns.SendSuggestions(kind)
    local out, byKey = {}, {}
    for _, e in ipairs(Suggestions()) do
        if (e.recipient.source == "own") == (kind == "own") then
            local key = string.format("%s:%s:%d", e.recipient.source, e.recipient.name, e.itemID)
            local known = byKey[key]
            if known then
                known.count = known.count + e.count
            else
                byKey[key] = e
                table.insert(out, e)
            end
        end
    end
    return out
end

-- "Guild", "Friend" or "Guild · Friend" for a recipient.
function ns.RecipientTag(recipient)
    if recipient.source == "guild" then
        return recipient.alsoFriend and string.format("%s · %s", L.MAIL_TAG_GUILD, L.MAIL_TAG_FRIEND) or L.MAIL_TAG_GUILD
    elseif recipient.source == "friend" then
        return L.MAIL_TAG_FRIEND
    end
    return ""
end
ns.ClassColored = ClassColored

-- Prepare the mail: "Send" tab, recipient, then attachment.
local function PrepareMail(entry)
    if MailFrameTab_OnClick and MailFrameTab2 then
        MailFrameTab_OnClick(MailFrameTab2, 2)
    end
    if SendMailNameEditBox then
        SendMailNameEditBox:SetText(entry.recipient.name)
    end
    local info = C_Container.GetContainerItemInfo(entry.bag, entry.slot)
    if info and info.itemID == entry.itemID and SendMailFrame and SendMailFrame:IsShown() then
        -- With the send tab open, "using" an item attaches it to the mail.
        C_Container.UseContainerItem(entry.bag, entry.slot)
    end
end

-- Rows: character headers (foldable) and items -------------------------------------

local function ShowItemTooltip(self)
    local e = self.entry
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetBagItem(e.bag, e.slot)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(string.format(L.MAIL_FOR, ClassColored(e.recipient.name, e.recipient.class)), 1, 0.82, 0)
    GameTooltip:AddLine(e.reason, 1, 1, 1)
    if e.unsure then GameTooltip:AddLine(L.MAIL_RECIPE_UNSURE_DESC, 0.6, 0.6, 0.6, true) end
    if e.recipient.remote then
        local source = e.recipient.remote.source == "guild" and L.MAIL_SOURCE_GUILD or L.MAIL_SOURCE_FRIEND
        GameTooltip:AddLine(string.format(L.MAIL_SHARED, source, ns.ProfileAge(e.recipient.remote)), 0.6, 0.6, 0.6)
    end
    GameTooltip:AddLine(L.MAIL_CLICK, 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

local function GetHeader(i)
    if headers[i] then return headers[i] end
    local h = CreateFrame("Button", nil, panel.content)
    h:SetHeight(HEADER_HEIGHT)
    h:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    h.toggle = h:CreateTexture(nil, "ARTWORK")
    h.toggle:SetSize(14, 14)
    h.toggle:SetPoint("LEFT", 2, 0)

    h.name = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h.name:SetPoint("LEFT", h.toggle, "RIGHT", 4, 0)

    h.tag = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    h.tag:SetPoint("LEFT", h.name, "RIGHT", 6, 0)

    h.count = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    h.count:SetPoint("RIGHT", -4, 0)

    h:SetScript("OnClick", function(self)
        local folded = UI().folded
        folded[self.key] = not folded[self.key] or nil
        ns.RefreshMailPanel(true)
    end)
    headers[i] = h
    return h
end

-- Small title above the "wanted" and "could be useful" parts of a character's items.
local function GetSub(i)
    if subs[i] then return subs[i] end
    local fs = panel.content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetJustifyH("LEFT")
    subs[i] = fs
    return fs
end

local function GetItem(i)
    if items[i] then return items[i] end
    local row = CreateFrame("Button", nil, panel.content)
    row:SetHeight(ITEM_HEIGHT)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(24, 24)
    row.icon:SetPoint("LEFT", 20, 0)

    row.count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    row.count:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 1, -1)

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, 0)
    row.text:SetPoint("RIGHT", -4, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)

    row.reason = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.reason:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 6, 0)
    row.reason:SetPoint("RIGHT", -4, 0)
    row.reason:SetJustifyH("LEFT")
    row.reason:SetWordWrap(false)

    row:SetScript("OnClick", function(self) if self.entry then PrepareMail(self.entry) end end)
    row:SetScript("OnEnter", ShowItemTooltip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    items[i] = row
    return row
end

-- Tabs -------------------------------------------------------------------------------

local TAB_LABELS = {
    all = function() return L.MAIL_TAB_ALL end,
    own = function() return L.MAIL_TAB_OWN end,
    guild = function() return L.MAIL_TAB_GUILD end,
    friend = function() return L.MAIL_TAB_FRIENDS end,
}
local TAG_LABELS = {
    own = function() return L.MAIL_TAG_OWN end,
    guild = function() return L.MAIL_TAG_GUILD end,
    friend = function() return L.MAIL_TAG_FRIEND end,
}

local WHITE = "Interface\\Buttons\\WHITE8x8"

local function StyleTab(button, selected)
    if selected then
        button:SetBackdropColor(0.23, 0.17, 0.09, 1)
        button:SetBackdropBorderColor(1, 0.82, 0, 1)
        button.text:SetTextColor(1, 0.82, 0)
    else
        button:SetBackdropColor(0, 0, 0, 0.3)
        button:SetBackdropBorderColor(0.35, 0.28, 0.18, 1)
        button.text:SetTextColor(0.75, 0.68, 0.55)
    end
end

local function CreateTabs()
    panel.tabs = {}
    local previous
    for _, key in ipairs(TABS) do
        local b = CreateFrame("Button", nil, panel, "BackdropTemplate")
        b:SetHeight(20)
        b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.text:SetPoint("CENTER")
        b.key = key
        if previous then
            b:SetPoint("LEFT", previous, "RIGHT", 4, 0)
        else
            b:SetPoint("TOPLEFT", panel.hint, "BOTTOMLEFT", 0, -8)
        end
        b:SetScript("OnClick", function(self)
            UI().tab = self.key
            ns.RefreshMailPanel(true)
        end)
        panel.tabs[key] = b
        previous = b
    end
end

local function UpdateTabs(counts)
    local current = UI().tab or "all"
    for _, key in ipairs(TABS) do
        local b = panel.tabs[key]
        b.text:SetText(string.format("%s |cffffffff%d|r", TAB_LABELS[key](), counts[key] or 0))
        b:SetWidth(b.text:GetStringWidth() + 14)
        StyleTab(b, key == current)
    end
end

-- Footer: age of shared profiles and sync button ------------------------------------

local function SharingOn()
    local s = UsedInDB.settings
    return s.shareGuild or s.shareFriends
end

local function FormatWait(seconds)
    seconds = math.ceil(seconds)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function ShowSyncTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L.MAIL_SYNC)
    GameTooltip:AddLine(L.MAIL_SYNC_DESC, 1, 1, 1, true)
    if not SharingOn() then
        GameTooltip:AddLine(L.MAIL_SYNC_OFF, 1, 0.3, 0.3, true)
    elseif ns.SyncCooldown() > 0 then
        GameTooltip:AddLine(string.format(L.MAIL_SYNC_WAIT, FormatWait(ns.SyncCooldown())), 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end

local function UpdateFooter()
    local t = ns.LastProfileTime()
    if not t then
        panel.updated:SetText(L.MAIL_NEVER)
    elseif time() - t < 60 then
        panel.updated:SetText(L.MAIL_UPDATED_NOW)
    else
        panel.updated:SetText(string.format(L.MAIL_UPDATED, ns.ProfileAge({ time = t })))
    end
    local ready = SharingOn() and ns.SyncCooldown() == 0
    panel.sync:SetEnabled(ready)
    panel.sync.icon:SetDesaturated(not ready)
    panel.sync.icon:SetAlpha(ready and 1 or 0.5)
    if GameTooltip:IsOwned(panel.sync) then ShowSyncTooltip(panel.sync) end
end

local function CreateFooter()
    local sync = CreateFrame("Button", nil, panel)
    sync:SetSize(16, 16)
    sync:SetPoint("BOTTOMRIGHT", -12, 10)
    sync:SetMotionScriptsWhileDisabled(true)
    sync.icon = sync:CreateTexture(nil, "ARTWORK")
    sync.icon:SetAllPoints()
    sync.icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    sync:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")

    local spin = sync.icon:CreateAnimationGroup()
    local rotation = spin:CreateAnimation("Rotation")
    rotation:SetDegrees(-360)
    rotation:SetDuration(0.6)
    sync.spin = spin

    sync:SetScript("OnClick", function(self)
        if ns.ForceSync() then
            self.spin:Play()
            UpdateFooter()
        end
    end)
    sync:SetScript("OnEnter", ShowSyncTooltip)
    sync:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.sync = sync

    panel.updated = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    panel.updated:SetPoint("RIGHT", sync, "LEFT", -6, 0)

    -- The cooldown and profile age change over time: update every second.
    local elapsed = 0
    panel:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 1 then return end
        elapsed = 0
        UpdateFooter()
    end)
end

-- Refresh ----------------------------------------------------------------------------

local function Layout(list)
    local current = UI().tab or "all"
    local folded = UI().folded
    local counts = { all = 0 }
    local groups, byKey = {}, {}
    for _, e in ipairs(list) do
        local source = e.recipient.source
        counts.all = counts.all + 1
        counts[source] = (counts[source] or 0) + 1
        if e.recipient.alsoFriend then counts.friend = (counts.friend or 0) + 1 end
        if current == "all" or current == source or (current == "friend" and e.recipient.alsoFriend) then
            local key = string.format("%s:%s", source, e.recipient.name)
            local g = byKey[key]
            if not g then
                g = { key = key, recipient = e.recipient, entries = {} }
                byKey[key] = g
                table.insert(groups, g)
            end
            table.insert(g.entries, e)
        end
    end
    UpdateTabs(counts)

    local y, nh, ni, ns_ = 0, 0, 0, 0
    for _, g in ipairs(groups) do
        nh = nh + 1
        local h = GetHeader(nh)
        local isFolded = folded[g.key]
        h.key = g.key
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", 0, -y)
        h:SetPoint("RIGHT", panel.content, "RIGHT")
        h.toggle:SetTexture(isFolded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
        h.name:SetText(ClassColored(g.recipient.name, g.recipient.class))
        -- The tag is only useful in the "All" tab: other tabs already filter by it.
        h.tag:SetText(current == "all" and TAG_LABELS[g.recipient.source]() or "")
        h.count:SetText(#g.entries)
        h:Show()
        y = y + HEADER_HEIGHT
        if not isFolded then
            local hasWanted, lastKind = g.entries[1] and g.entries[1].wanted, nil
            for _, e in ipairs(g.entries) do
                if ni >= MAX_ITEMS then break end
                -- Subtitles only when the character asked for something.
                local kind = e.wanted and "wanted" or "useful"
                if hasWanted and kind ~= lastKind then
                    lastKind = kind
                    ns_ = ns_ + 1
                    local fs = GetSub(ns_)
                    fs:ClearAllPoints()
                    fs:SetPoint("TOPLEFT", 20, -y - 3)
                    fs:SetText(kind == "wanted" and string.format(L.MAIL_SUB_WANTED, g.recipient.name) or L.MAIL_SUB_USEFUL)
                    fs:Show()
                    y = y + SUB_HEIGHT
                end
                ni = ni + 1
                local row = GetItem(ni)
                row.entry = e
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                row:SetPoint("RIGHT", panel.content, "RIGHT")
                row.icon:SetTexture(C_Item.GetItemIconByID(e.itemID))
                row.count:SetText(e.count > 1 and e.count or "")
                row.text:SetText(e.link or ns.ItemText(e.itemID))
                row.reason:SetText(e.reason)
                row:Show()
                y = y + ITEM_HEIGHT
            end
        end
    end
    for i = nh + 1, #headers do headers[i]:Hide() end
    for i = ni + 1, #items do items[i]:Hide(); items[i].entry = nil end
    for i = ns_ + 1, #subs do subs[i]:Hide() end
    panel.content:SetHeight(math.max(1, y))
    panel.empty:SetShown(#groups == 0)
    return counts.all
end

local function Refresh()
    if not active then return end
    local list = Suggestions()
    if UI().collapsed then
        panel:Hide()
        tab.count:SetText(#list)
        tab:Show()
        return
    end
    tab:Hide()
    panel:Show()
    Layout(list)
    UpdateFooter()
end

-- Creation ---------------------------------------------------------------------------

local function SetCollapsed(collapsed)
    UI().collapsed = collapsed or nil
    GameTooltip:Hide()
    Refresh()
end

local function CreateCollapsedTab()
    tab = CreateFrame("Button", "UsedInMailTab", MailFrame, "BackdropTemplate")
    tab:SetSize(30, 130)
    tab:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 0, -40)
    tab:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    tab:SetBackdropBorderColor(0.8, 0.65, 0.3)

    local arrow = tab:CreateTexture(nil, "ARTWORK")
    arrow:SetSize(22, 22)
    arrow:SetPoint("TOP", 0, -4)
    arrow:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")

    local icon = tab:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("TOP", arrow, "BOTTOM", 0, -2)
    icon:SetTexture("Interface\\Icons\\INV_Scroll_03")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- "UsedIn" written vertically, one letter per line.
    local label = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOP", icon, "BOTTOM", 0, -4)
    label:SetText("U\ns\ne\nd\nI\nn")
    label:SetSpacing(-2)

    tab.count = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tab.count:SetPoint("BOTTOM", 0, 8)

    tab:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    tab:SetScript("OnClick", function() SetCollapsed(false) end)
    tab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.MAIL_TITLE)
        GameTooltip:AddLine(L.MAIL_EXPAND, 1, 1, 1)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    tab:Hide()
end

local function Create()
    panel = CreateFrame("Frame", "UsedInMailPanel", MailFrame, "BasicFrameTemplateWithInset")
    panel:SetSize(320, 440)
    panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 4, 0)

    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    panel.title:SetPoint("TOP", 0, -5)
    panel.title:SetText(L.MAIL_TITLE)

    -- The template's close button is replaced by an arrow that folds the panel.
    if panel.CloseButton then panel.CloseButton:Hide() end
    local collapse = CreateFrame("Button", nil, panel)
    collapse:SetSize(24, 24)
    collapse:SetPoint("TOPRIGHT", -1, 1)
    collapse:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up")
    collapse:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Down")
    collapse:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    collapse:SetScript("OnClick", function() SetCollapsed(true) end)
    collapse:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.MAIL_COLLAPSE)
        GameTooltip:Show()
    end)
    collapse:SetScript("OnLeave", function() GameTooltip:Hide() end)

    panel.hint = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    panel.hint:SetPoint("TOPLEFT", 12, -30)
    panel.hint:SetPoint("RIGHT", -12, 0)
    panel.hint:SetJustifyH("LEFT")
    panel.hint:SetTextColor(0.75, 0.68, 0.55)
    panel.hint:SetText(L.MAIL_HINT)

    CreateTabs()

    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", panel.tabs.all, "BOTTOMLEFT", -2, -8)
    scroll:SetPoint("BOTTOMRIGHT", -30, 32)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(270, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, w) content:SetWidth(w) end)
    panel.content = content

    panel.empty = panel:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    panel.empty:SetPoint("TOP", scroll, "TOP", 0, -20)
    panel.empty:SetWidth(250)
    panel.empty:SetText(L.MAIL_EMPTY)

    CreateFooter()
    CreateCollapsedTab()
end

-- immediate = true after a click (tab, fold): no delay.
local pendingRefresh = false
-- The window's "My characters" and "Guild and friends" tabs show the same
-- suggestions: they are refreshed here too, with the same delay.
function ns.RefreshMailPanel(immediate)
    if immediate then
        if ns.RefreshSendView then ns.RefreshSendView() end
        Refresh()
        return
    end
    if pendingRefresh then return end
    pendingRefresh = true
    C_Timer.After(0.3, function()
        pendingRefresh = false
        if ns.RefreshSendView then ns.RefreshSendView() end
        Refresh()
    end)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("MAIL_SHOW")
frame:RegisterEvent("MAIL_CLOSED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SHOW" then
        if not UsedInDB.settings.mailPanel or not MailFrame then return end
        if not panel then Create() end
        active = true
        Refresh()
    elseif event == "MAIL_CLOSED" then
        active = false
        if panel then panel:Hide(); tab:Hide() end
    elseif event == "BAG_UPDATE_DELAYED" then
        ns.RefreshMailPanel()
    end
end)
