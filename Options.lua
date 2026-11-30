local addonName, ns = ...
local L = ns.L

local category

local function AddCheckbox(cat, key, label, desc)
    local setting = Settings.RegisterAddOnSetting(cat, string.format("UsedIn_%s", key), key,
        UsedInDB.settings, Settings.VarType.Boolean, label, UsedInDB.settings[key])
    setting:SetValueChangedCallback(function() ns.RefreshWindow() end)
    Settings.CreateCheckbox(cat, setting, desc)
end

function ns.InitOptions()
    if not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
    local ok, err = pcall(function()
        local cat = Settings.RegisterVerticalLayoutCategory("UsedIn")
        AddCheckbox(cat, "tooltip", L.OPT_TOOLTIP, L.OPT_TOOLTIP_DESC)
        AddCheckbox(cat, "onlyMyProfessions", L.OPT_MY_PROFS, L.OPT_MY_PROFS_DESC)
        AddCheckbox(cat, "onlyLearned", L.OPT_LEARNED, L.OPT_LEARNED_DESC)
        AddCheckbox(cat, "accountWide", L.OPT_ACCOUNT, L.OPT_ACCOUNT_DESC)

        local lines = Settings.RegisterAddOnSetting(cat, "UsedIn_maxTooltipLines", "maxTooltipLines",
            UsedInDB.settings, Settings.VarType.Number, L.OPT_MAX_LINES, UsedInDB.settings.maxTooltipLines)
        local slider = Settings.CreateSliderOptions(1, 30, 1)
        slider:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
        Settings.CreateSlider(cat, lines, slider)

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
        -- Repli : bascule des options par commande.
        local s = UsedInDB.settings
        print(string.format("UsedIn: tooltip=%s, onlyMyProfessions=%s, onlyLearned=%s, accountWide=%s",
            tostring(s.tooltip), tostring(s.onlyMyProfessions), tostring(s.onlyLearned), tostring(s.accountWide)))
    end
end
