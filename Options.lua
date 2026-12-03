local addonName, ns = ...
local L = ns.L

local category

-- Key combinations offered for the lock and wish shortcuts. Ctrl-click opens the dressing room
-- and Shift-click is used for links and splitting stacks.
local MODIFIERS = { "ALT", "CTRL", "SHIFT", "ALT-CTRL", "ALT-SHIFT", "CTRL-SHIFT" }
local MODIFIER_CONFLICTS = { CTRL = L.CONFLICT_DRESSUP, SHIFT = L.CONFLICT_LINK }

local function ModifierLabel(mod)
    local names = { ALT = ALT_KEY or "Alt", CTRL = CTRL_KEY or "Ctrl", SHIFT = SHIFT_KEY or "Shift" }
    local parts = {}
    for key in mod:gmatch("[^-]+") do table.insert(parts, names[key] or key) end
    return string.format("%s+%s", table.concat(parts, "+"), L.CLICK)
end

ns.ModifierLabel = ModifierLabel

local function AddCheckbox(cat, key, label, desc, onChange)
    local setting = Settings.RegisterAddOnSetting(cat, string.format("UsedIn_%s", key), key,
        UsedInDB.settings, Settings.VarType.Boolean, label, UsedInDB.settings[key])
    setting:SetValueChangedCallback(function()
        ns.RefreshWindow()
        if onChange then onChange() end
    end)
    return Settings.CreateCheckbox(cat, setting, desc)
end

-- Bag shortcut (checkbox) + key choice (dropdown under it). otherKey: the setting of
-- the other shortcut, to warn when both use the same keys.
local function AddShortcut(cat, clickKey, modKey, otherKey, label, desc, keyLabel, keyDesc)
    local click = AddCheckbox(cat, clickKey, label, desc)
    local modSetting = Settings.RegisterAddOnSetting(cat, string.format("UsedIn_%s", modKey), modKey,
        UsedInDB.settings, Settings.VarType.String, keyLabel, UsedInDB.settings[modKey])
    modSetting:SetValueChangedCallback(function(_, value)
        local conflict = MODIFIER_CONFLICTS[value]
        if value == UsedInDB.settings[otherKey] then conflict = L.CONFLICT_SAME end
        if conflict then print(string.format(L.LOCK_KEY_CONFLICT, ModifierLabel(value), conflict)) end
    end)
    local function GetModifierOptions()
        local container = Settings.CreateControlTextContainer()
        for _, mod in ipairs(MODIFIERS) do
            local text = ModifierLabel(mod)
            if MODIFIER_CONFLICTS[mod] then text = string.format("%s (%s)", text, L.LOCK_KEY_WARN) end
            container:Add(mod, text)
        end
        return container:GetData()
    end
    local createDropdown = Settings.CreateDropdown or Settings.CreateDropDown
    local modInit = createDropdown(cat, modSetting, GetModifierOptions, keyDesc)
    if modInit and click and modInit.SetParentInitializer then
        modInit:SetParentInitializer(click, function() return UsedInDB.settings[clickKey] end)
    end
end

-- Re-checks which options are greyed out in the open settings panel.
local function RefreshEnabledStates()
    local list = SettingsPanel and SettingsPanel.GetSettingsList and SettingsPanel:GetSettingsList()
    local box = list and list.ScrollBox
    if box and box.ForEachFrame then
        box:ForEachFrame(function(frame)
            if frame.EvaluateState then pcall(frame.EvaluateState, frame) end
        end)
    end
end

-- Bag preview (Bags section): one sample reagent slot, drawn like the bags
-- with the current settings.
local preview
local PREVIEW_ITEM = 4338 -- Mageweave Cloth
local PREVIEW_ICON = "Interface\\Icons\\INV_Fabric_Mageweave_01"
local PREVIEW_SIZE = 44

local function GetPreview()
    if preview then return preview end
    preview = CreateFrame("Frame")
    preview.slots = {}
    -- Same place and font as the other options' labels.
    preview.label = preview:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    preview.label:SetPoint("LEFT", 37, 6)
    preview.label:SetText(L.OPT_BAG_PREVIEW)
    -- Right half of the row, where the checkboxes are; the slot sits in its center.
    local area = CreateFrame("Frame", nil, preview)
    area:SetPoint("TOPLEFT", preview, "TOP")
    area:SetPoint("BOTTOMRIGHT")
    local slot = CreateFrame("Frame", nil, area)
    slot:SetSize(PREVIEW_SIZE, PREVIEW_SIZE)
    slot:SetPoint("CENTER", 0, 4)
    local bg = slot:CreateTexture(nil, "BACKGROUND")
    bg:SetColorTexture(0, 0, 0, 0.8)
    bg:SetPoint("TOPLEFT", -1, 1)
    bg:SetPoint("BOTTOMRIGHT", 1, -1)
    local icon = slot:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture(C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(PREVIEW_ITEM) or PREVIEW_ICON)
    table.insert(preview.slots, slot)
    return preview
end

function ns.UpdateBagPreview()
    if not (preview and ns.DecorateSlot) then return end
    local s = UsedInDB.settings
    for _, slot in ipairs(preview.slots) do
        ns.DecorateSlot(slot, false, s.bagMarker, s.bagGlow)
    end
end

-- Adds the preview row to the settings list. The row reuses the section header
-- template (the one this panel already shows) and draws everything itself: the
-- generic element template drew nothing in game. The list reuses its row frames, so
-- the preview hides itself when its row frame is given to another option.
local function AddBagPreview(layout)
    if not (layout and layout.AddInitializer) then return end
    local init
    if CreateSettingsListSectionHeaderInitializer then
        init = CreateSettingsListSectionHeaderInitializer("")
    elseif Settings.CreateElementInitializer then
        init = Settings.CreateElementInitializer("SettingsListElementTemplate", { name = "" })
    end
    if not init then return end
    init.GetExtent = function() return 64 end
    local baseInitFrame = init.InitFrame
    init.InitFrame = function(self, frame)
        if baseInitFrame then pcall(baseInitFrame, self, frame) end
        local p = GetPreview()
        p:SetParent(frame)
        p:ClearAllPoints()
        p:SetAllPoints(frame)
        p:SetFrameLevel(frame:GetFrameLevel() + 5)
        p:Show()
        ns.UpdateBagPreview()
        if not frame.usedInPreviewHook and frame.Init then
            frame.usedInPreviewHook = true
            hooksecurefunc(frame, "Init", function(f, initializer)
                if initializer ~= init and preview and preview:GetParent() == f then preview:Hide() end
            end)
        end
    end
    layout:AddInitializer(init)
end

function ns.InitOptions()
    if not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
    local ok, err = pcall(function()
        local cat, layout = Settings.RegisterVerticalLayoutCategory("UsedIn")
        -- Section headers to group settings (if the client supports them).
        local function Section(title)
            if layout and layout.AddInitializer and CreateSettingsListSectionHeaderInitializer then
                layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(title))
            end
        end

        Section(L.OPT_SECTION_TOOLTIP)
        AddCheckbox(cat, "tooltip", L.OPT_TOOLTIP, L.OPT_TOOLTIP_DESC)
        local lines = Settings.RegisterAddOnSetting(cat, "UsedIn_maxTooltipLines", "maxTooltipLines",
            UsedInDB.settings, Settings.VarType.Number, L.OPT_MAX_LINES, UsedInDB.settings.maxTooltipLines)
        local slider = Settings.CreateSliderOptions(1, 30, 1)
        slider:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
        Settings.CreateSlider(cat, lines, slider)

        -- Tooltip filters, also followed by the bag markers. The search window has its
        -- own one-shot filters.
        AddCheckbox(cat, "onlyMyProfessions", L.OPT_MY_PROFS, L.OPT_MY_PROFS_DESC)
        local learned = AddCheckbox(cat, "onlyLearned", L.OPT_LEARNED, L.OPT_LEARNED_DESC, RefreshEnabledStates)
        AddCheckbox(cat, "accountWide", L.OPT_ACCOUNT, L.OPT_ACCOUNT_DESC)

        -- How each recipe line looks, in the tooltip and the search window.
        Section(L.OPT_SECTION_DISPLAY)
        -- Greyed out with "Only learned recipes": every recipe shown is already known.
        -- A modify predicate keeps the normal font and alignment; a parent initializer
        -- (older clients) indents the option as a child of the filter.
        local knownFirst = AddCheckbox(cat, "knownFirst", L.OPT_KNOWN_FIRST, L.OPT_KNOWN_FIRST_DESC)
        local function KnownFirstEnabled() return not UsedInDB.settings.onlyLearned end
        if knownFirst and knownFirst.AddModifyPredicate then
            knownFirst:AddModifyPredicate(KnownFirstEnabled)
        elseif knownFirst and learned and knownFirst.SetParentInitializer then
            knownFirst:SetParentInitializer(learned, KnownFirstEnabled)
        end
        AddCheckbox(cat, "showKnownBy", L.OPT_KNOWN_BY, L.OPT_KNOWN_BY_DESC)
        AddCheckbox(cat, "colorBySkill", L.OPT_COLOR_SKILL, L.OPT_COLOR_SKILL_DESC)

        Section(L.OPT_SECTION_BAGS)
        AddCheckbox(cat, "bagMarker", L.OPT_BAG_MARKER, L.OPT_BAG_MARKER_DESC)
        AddCheckbox(cat, "bagGlow", L.OPT_BAG_GLOW, L.OPT_BAG_GLOW_DESC)
        pcall(AddBagPreview, layout)

        Section(L.OPT_SECTION_PROTECT)
        AddCheckbox(cat, "warnUseful", L.OPT_WARN, L.OPT_WARN_DESC)
        AddCheckbox(cat, "lockDelete", L.OPT_LOCK_DELETE, L.OPT_LOCK_DELETE_DESC)
        AddCheckbox(cat, "lockSell", L.OPT_LOCK_SELL, L.OPT_LOCK_SELL_DESC)
        AddCheckbox(cat, "lockAuction", L.OPT_LOCK_AUCTION, L.OPT_LOCK_AUCTION_DESC)
        AddCheckbox(cat, "lockTrade", L.OPT_LOCK_TRADE, L.OPT_LOCK_TRADE_DESC)

        AddShortcut(cat, "lockClick", "lockModifier", "wishModifier",
            L.OPT_LOCK_CLICK, L.OPT_LOCK_CLICK_DESC, L.OPT_LOCK_KEY, L.OPT_LOCK_KEY_DESC)

        Section(L.OPT_SECTION_WISHES)
        AddShortcut(cat, "wishClick", "wishModifier", "lockModifier",
            L.OPT_WISH_CLICK, L.OPT_WISH_CLICK_DESC, L.OPT_WISH_KEY, L.OPT_WISH_KEY_DESC)

        Section(L.OPT_SECTION_MAIL)
        AddCheckbox(cat, "mailPanel", L.OPT_MAIL, L.OPT_MAIL_DESC)
        AddCheckbox(cat, "shareGuild", L.OPT_SHARE_GUILD, L.OPT_SHARE_GUILD_DESC)
        AddCheckbox(cat, "shareFriends", L.OPT_SHARE_FRIENDS, L.OPT_SHARE_FRIENDS_DESC)
        -- "Could be useful" suggestions: the mail panel and the window's tabs follow them.
        local function RefreshMail() if ns.RefreshMailPanel then ns.RefreshMailPanel() end end
        AddCheckbox(cat, "usefulOwn", L.OPT_USEFUL_OWN, L.OPT_USEFUL_OWN_DESC, RefreshMail)
        AddCheckbox(cat, "usefulShared", L.OPT_USEFUL_SHARED, L.OPT_USEFUL_SHARED_DESC, RefreshMail)

        Section(L.OPT_SECTION_MISC)
        AddCheckbox(cat, "minimapButton", L.OPT_MINIMAP, L.OPT_MINIMAP_DESC)

        Settings.RegisterAddOnCategory(cat)
        category = cat
    end)
    if not ok then
        print(string.format("UsedIn: options indisponibles (%s)", tostring(err)))
    end
end

function ns.OpenOptions()
    if category and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    else
        -- Fallback: toggle settings by command.
        local s = UsedInDB.settings
        print(string.format("UsedIn: tooltip=%s, onlyMyProfessions=%s, onlyLearned=%s, accountWide=%s",
            tostring(s.tooltip), tostring(s.onlyMyProfessions), tostring(s.onlyLearned), tostring(s.accountWide)))
    end
end
