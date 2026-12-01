local addonName, ns = ...
local L = ns.L

local category

-- Key combinations offered for the lock shortcut. Ctrl-click opens the dressing room
-- and Shift-click is used for links and splitting stacks.
local MODIFIERS = { "ALT", "CTRL", "SHIFT", "ALT-CTRL", "ALT-SHIFT", "CTRL-SHIFT" }
local MODIFIER_CONFLICTS = { CTRL = L.CONFLICT_DRESSUP, SHIFT = L.CONFLICT_LINK }

local function ModifierLabel(mod)
    local names = { ALT = ALT_KEY or "Alt", CTRL = CTRL_KEY or "Ctrl", SHIFT = SHIFT_KEY or "Shift" }
    local parts = {}
    for key in mod:gmatch("[^-]+") do table.insert(parts, names[key] or key) end
    return string.format("%s+%s", table.concat(parts, "+"), L.CLICK)
end

local function AddCheckbox(cat, key, label, desc)
    local setting = Settings.RegisterAddOnSetting(cat, string.format("UsedIn_%s", key), key,
        UsedInDB.settings, Settings.VarType.Boolean, label, UsedInDB.settings[key])
    setting:SetValueChangedCallback(function() ns.RefreshWindow() end)
    return Settings.CreateCheckbox(cat, setting, desc)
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
        local myProfs = AddCheckbox(cat, "onlyMyProfessions", L.OPT_MY_PROFS, L.OPT_MY_PROFS_DESC)
        AddCheckbox(cat, "onlyLearned", L.OPT_LEARNED, L.OPT_LEARNED_DESC)
        AddCheckbox(cat, "accountWide", L.OPT_ACCOUNT, L.OPT_ACCOUNT_DESC)
        local knownFirst = AddCheckbox(cat, "knownFirst", L.OPT_KNOWN_FIRST, L.OPT_KNOWN_FIRST_DESC)
        -- Greyed out when "Only my professions" is checked.
        if knownFirst and myProfs and knownFirst.SetParentInitializer then
            knownFirst:SetParentInitializer(myProfs, function() return not UsedInDB.settings.onlyMyProfessions end)
        end
        AddCheckbox(cat, "showKnownBy", L.OPT_KNOWN_BY, L.OPT_KNOWN_BY_DESC)
        AddCheckbox(cat, "colorBySkill", L.OPT_COLOR_SKILL, L.OPT_COLOR_SKILL_DESC)

        Section(L.OPT_SECTION_BAGS)
        AddCheckbox(cat, "bagMarker", L.OPT_BAG_MARKER, L.OPT_BAG_MARKER_DESC)
        AddCheckbox(cat, "bagGlow", L.OPT_BAG_GLOW, L.OPT_BAG_GLOW_DESC)

        Section(L.OPT_SECTION_PROTECT)
        AddCheckbox(cat, "warnUseful", L.OPT_WARN, L.OPT_WARN_DESC)
        AddCheckbox(cat, "lockDelete", L.OPT_LOCK_DELETE, L.OPT_LOCK_DELETE_DESC)
        AddCheckbox(cat, "lockSell", L.OPT_LOCK_SELL, L.OPT_LOCK_SELL_DESC)
        AddCheckbox(cat, "lockAuction", L.OPT_LOCK_AUCTION, L.OPT_LOCK_AUCTION_DESC)
        AddCheckbox(cat, "lockTrade", L.OPT_LOCK_TRADE, L.OPT_LOCK_TRADE_DESC)

        -- Lock shortcut in bags + key choice.
        local lockClick = AddCheckbox(cat, "lockClick", L.OPT_LOCK_CLICK, L.OPT_LOCK_CLICK_DESC)
        local modSetting = Settings.RegisterAddOnSetting(cat, "UsedIn_lockModifier", "lockModifier",
            UsedInDB.settings, Settings.VarType.String, L.OPT_LOCK_KEY, UsedInDB.settings.lockModifier)
        modSetting:SetValueChangedCallback(function(_, value)
            local conflict = MODIFIER_CONFLICTS[value]
            if conflict then print(string.format(L.LOCK_KEY_CONFLICT, ModifierLabel(value), conflict)) end
        end)
        local function GetModifierOptions()
            local container = Settings.CreateControlTextContainer()
            for _, mod in ipairs(MODIFIERS) do
                local label = ModifierLabel(mod)
                if MODIFIER_CONFLICTS[mod] then label = string.format("%s (%s)", label, L.LOCK_KEY_WARN) end
                container:Add(mod, label)
            end
            return container:GetData()
        end
        local createDropdown = Settings.CreateDropdown or Settings.CreateDropDown
        local modInit = createDropdown(cat, modSetting, GetModifierOptions, L.OPT_LOCK_KEY_DESC)
        if modInit and lockClick and modInit.SetParentInitializer then
            modInit:SetParentInitializer(lockClick, function() return UsedInDB.settings.lockClick end)
        end

        Section(L.OPT_SECTION_MAIL)
        AddCheckbox(cat, "mailPanel", L.OPT_MAIL, L.OPT_MAIL_DESC)
        AddCheckbox(cat, "shareGuild", L.OPT_SHARE_GUILD, L.OPT_SHARE_GUILD_DESC)
        AddCheckbox(cat, "shareFriends", L.OPT_SHARE_FRIENDS, L.OPT_SHARE_FRIENDS_DESC)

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
