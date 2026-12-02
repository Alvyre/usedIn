local _, ns = ...
local L = ns.L

local function AddLines(tooltip, itemID)
    if not itemID or not UsedInDB or not UsedInDB.settings.tooltip then return end
    if tooltip.usedInDone == itemID then return end
    local recipes = ns.GetRecipesFor(itemID)
    if #recipes == 0 then return end
    tooltip.usedInDone = itemID
    tooltip.usedInPending = nil

    tooltip:AddLine(" ")
    tooltip:AddLine(string.format(L.USED_IN_COUNT, #recipes), NORMAL_FONT_COLOR:GetRGB())
    local max = UsedInDB.settings.maxTooltipLines
    for i, r in ipairs(recipes) do
        if i > max then
            tooltip:AddLine(string.format(L.AND_MORE, #recipes - max), GRAY_FONT_COLOR:GetRGB())
            break
        end
        local known = ns.KnownBy(r)
        -- The item link already carries the created item's quality color.
        local label, placeholder = ns.RecipeLabel(r)
        if placeholder then tooltip.usedInPending = true end
        local left = string.format("%s x%d", label, ns.QuantityOf(r, itemID))
        if #known > 0 then
            left = string.format("%s %s", ns.CHECK, left)
        end
        local right = ns.ProfessionText(r)
        if #known > 0 then
            right = string.format("%s · %s", right, ns.ShortNames(known))
        end
        tooltip:AddDoubleLine(left, right, 1, 1, 1, 0.6, 0.6, 0.6)
    end
end

local function ClearMark(tooltip)
    tooltip.usedInDone = nil
    tooltip.usedInPending = nil
end

-- A created item wasn't loaded when the tooltip was built: rebuild the tooltip
-- once the data arrives, so the placeholder becomes the real item link.
local refreshQueued = false
ns.OnItemInfoReceived(function()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.2, function()
        refreshQueued = false
        for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
            if tt:IsShown() and tt.usedInPending and tt.RefreshData then
                tt.usedInDone = nil
                tt.usedInPending = nil
                pcall(tt.RefreshData, tt)
            end
        end
    end)
end)

if TooltipDataProcessor and Enum.TooltipDataType then
    -- Modern API (Mainline client, used by Forever).
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        -- In instances, Forever can make tooltip data "secret":
        -- it can't be read or compared then, so do nothing.
        if issecrettable and issecrettable(data) then return end
        if not data or (issecretvalue and issecretvalue(data.id)) or type(data.id) ~= "number" then return end
        local ok = pcall(AddLines, tooltip, data.id)
        if not ok then tooltip.usedInDone = nil end
    end)
else
    -- Old API, just in case.
    for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
        tt:HookScript("OnTooltipSetItem", function(self)
            local _, link = self:GetItem()
            AddLines(self, ns.ItemIDFromText(link))
        end)
    end
end

for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
    tt:HookScript("OnTooltipCleared", ClearMark)
end
