local _, ns = ...
local L = ns.L

local function AddLines(tooltip, itemID)
    if not itemID or not UsedInDB or not UsedInDB.settings.tooltip then return end
    if tooltip.usedInDone == itemID then return end
    local recipes = ns.GetRecipesFor(itemID)
    if #recipes == 0 then return end
    tooltip.usedInDone = itemID

    tooltip:AddLine(" ")
    tooltip:AddLine(string.format(L.USED_IN_COUNT, #recipes), NORMAL_FONT_COLOR:GetRGB())
    local max = UsedInDB.settings.maxTooltipLines
    for i, r in ipairs(recipes) do
        if i > max then
            tooltip:AddLine(string.format(L.AND_MORE, #recipes - max), GRAY_FONT_COLOR:GetRGB())
            break
        end
        local known = ns.KnownBy(r)
        -- Le lien d'objet porte déjà la couleur de qualité de l'objet créé.
        local left = string.format("%s x%d", ns.RecipeLabel(r), ns.QuantityOf(r, itemID))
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
end

if TooltipDataProcessor and Enum.TooltipDataType then
    -- API moderne (client Mainline, utilisée par Forever).
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        -- En instance, Forever peut rendre les données d'infobulle « secrètes » :
        -- on ne peut alors ni les lire ni les comparer, donc on ne fait rien.
        if issecrettable and issecrettable(data) then return end
        if not data or (issecretvalue and issecretvalue(data.id)) or type(data.id) ~= "number" then return end
        local ok = pcall(AddLines, tooltip, data.id)
        if not ok then tooltip.usedInDone = nil end
    end)
else
    -- Ancienne API, au cas où.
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
