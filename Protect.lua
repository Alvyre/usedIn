local _, ns = ...
local L = ns.L

-- Protection des composants :
-- 1. avertit quand on détruit ou vend un composant utile pour monter un métier ;
-- 2. empêche de détruire ou de vendre les composants verrouillés à la main.

local DELETE_POPUPS = {
    DELETE_ITEM = true, DELETE_GOOD_ITEM = true,
    DELETE_QUEST_ITEM = true, DELETE_GOOD_QUEST_ITEM = true,
}

-- Verrouillage ------------------------------------------------------------------

-- Chaque perso a ses propres verrous : ils protègent l'objet sur ce perso seulement,
-- et le panneau du courrier propose l'objet à ce perso depuis les autres.
local function MyLocks()
    local me = ns.CurrentChar()
    me.locked = me.locked or {}
    return me.locked
end

function ns.IsLocked(itemID)
    return itemID and MyLocks()[itemID] and true or false
end

function ns.SetLocked(itemID, locked)
    if not itemID then return end
    MyLocks()[itemID] = locked and true or nil
    ns.QueueProfileBroadcast()
    local _, link = C_Item.GetItemInfo(itemID)
    print(string.format(locked and L.LOCKED_MSG or L.UNLOCKED_MSG, link or string.format("item:%d", itemID)))
    ns.RefreshWindow()
end

function ns.ToggleLocked(itemID)
    ns.SetLocked(itemID, not ns.IsLocked(itemID))
end

-- Objets verrouillés par un perso (le perso actif par défaut), triés.
function ns.CharLockedItems(c)
    local list = {}
    for itemID in pairs((c or ns.CurrentChar()).locked or {}) do table.insert(list, itemID) end
    table.sort(list)
    return list
end

function ns.LockedItems()
    return ns.CharLockedItems(ns.CurrentChar())
end

-- Composant utile : utilisé par une recette apprise par ce personnage (le personnage
-- actif par défaut) qui lui rapporte encore des points (orange, jaune ou vert).
-- Fonctionne aussi avec un profil reçu d'un ami ou d'un membre de guilde.
function ns.SkillUpRecipes(itemID, profile)
    local list = {}
    local recipes = itemID and ns.byReagent[itemID]
    if not recipes then return list end
    local c = profile or ns.CurrentChar()
    for _, r in ipairs(recipes) do
        local rank = c.profs and c.profs[r.prof]
        if c.learned and c.learned[r.key] and type(rank) == "number"
            and r.gray and r.gray > 0 and rank >= (r.skill or 0) and rank < r.gray then
            table.insert(list, r)
        end
    end
    return list
end

local function ShowError(text)
    if UIErrorsFrame then
        UIErrorsFrame:AddMessage(text, 1, 0.1, 0.1)
    end
    print(text)
end

-- Fenêtre d'avertissement placée au-dessus de la fenêtre de confirmation du jeu.
local warning
local function ShowWarning(anchor, itemID, recipes)
    if not warning then
        warning = CreateFrame("GameTooltip", "UsedInWarningTooltip", UIParent, "GameTooltipTemplate")
        warning:SetFrameStrata("DIALOG")
    end
    warning:SetOwner(anchor or UIParent, anchor and "ANCHOR_TOP" or "ANCHOR_CURSOR")
    warning:AddLine(L.WARN_TITLE, 1, 0.2, 0.2)
    local _, link = C_Item.GetItemInfo(itemID)
    warning:AddLine(string.format(L.WARN_USEFUL, link or string.format("item:%d", itemID)), 1, 1, 1, true)
    for i, r in ipairs(recipes) do
        if i > 5 then
            warning:AddLine(string.format(L.AND_MORE, #recipes - 5), 0.6, 0.6, 0.6)
            break
        end
        warning:AddDoubleLine(ns.RecipeLabel(r), ns.ProfessionText(r), 1, 1, 1, 0.6, 0.6, 0.6)
    end
    warning:Show()
end

local function HideWarning()
    if warning then warning:Hide() end
end

-- Destruction ---------------------------------------------------------------------

local function FindDeletePopup()
    for i = 1, (STATICPOPUP_NUMDIALOGS or 4) do
        local dialog = _G[string.format("StaticPopup%d", i)]
        if dialog and dialog:IsShown() and DELETE_POPUPS[dialog.which] then
            return dialog
        end
    end
end

local function OnDeleteConfirm()
    local kind, itemID = GetCursorInfo()
    if kind ~= "item" or not itemID then return end
    if UsedInDB.settings.lockDelete and ns.IsLocked(itemID) then
        for which in pairs(DELETE_POPUPS) do StaticPopup_Hide(which) end
        ClearCursor()
        ShowError(L.LOCKED_DELETE)
        return
    end
    if UsedInDB.settings.warnUseful then
        local recipes = ns.SkillUpRecipes(itemID)
        if #recipes > 0 then
            -- La fenêtre du jeu apparaît juste après l'événement : on attend une image.
            C_Timer.After(0, function()
                ShowWarning(FindDeletePopup(), itemID, recipes)
            end)
        end
    end
end

-- Vente --------------------------------------------------------------------------

local pending = {}   -- objets vendus il y a un instant : [itemID] = heure
local lastSale = 0

hooksecurefunc(C_Container, "UseContainerItem", function(bag, slot)
    if not (MerchantFrame and MerchantFrame:IsShown()) then return end
    lastSale = GetTime()
    local itemID = C_Container.GetContainerItemID(bag, slot)
    if itemID then pending[itemID] = lastSale end
end)

local function BuybackItemID(index)
    local link = GetBuybackItemLink(index)
    return ns.ItemIDFromText(link), link
end

local function AskBuyback(index, itemID, recipes)
    StaticPopupDialogs.USEDIN_BUYBACK = StaticPopupDialogs.USEDIN_BUYBACK or {
        button1 = L.BUYBACK,
        button2 = CANCEL,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        OnAccept = function(_, data) BuybackItem(data) end,
        OnHide = HideWarning,
    }
    local _, link = C_Item.GetItemInfo(itemID)
    StaticPopupDialogs.USEDIN_BUYBACK.text = string.format(L.WARN_SOLD, link or string.format("item:%d", itemID))
    local dialog = StaticPopup_Show("USEDIN_BUYBACK", nil, nil, index)
    if dialog then
        if recipes then ShowWarning(dialog, itemID, recipes) end
    end
end

local function OnMerchantUpdate()
    if GetTime() - lastSale > 3 then return end
    local count = GetNumBuybackItems()
    -- La vente la plus récente est en fin de liste.
    for index = count, math.max(1, count - 2), -1 do
        local itemID = BuybackItemID(index)
        if itemID and (pending[itemID] or index == count) then
            pending[itemID] = nil
            if UsedInDB.settings.lockSell and ns.IsLocked(itemID) then
                -- Composant verrouillé : on le rachète aussitôt (même prix qu'à la vente).
                local ok = pcall(BuybackItem, index)
                if ok then
                    ShowError(L.LOCKED_SOLD)
                else
                    AskBuyback(index, itemID, nil)
                end
                return
            elseif UsedInDB.settings.warnUseful then
                local recipes = ns.SkillUpRecipes(itemID)
                if #recipes > 0 then
                    AskBuyback(index, itemID, recipes)
                    return
                end
            end
        end
    end
end

-- Hôtel des ventes : avertissement quand on met en vente un objet verrouillé ----------

-- Retire l'objet de la case de vente : remove() le fait selon l'interface du jeu.
local function AskAuction(itemID, remove)
    StaticPopupDialogs.USEDIN_AUCTION = StaticPopupDialogs.USEDIN_AUCTION or {
        button1 = L.AUCTION_REMOVE,
        button2 = L.AUCTION_KEEP,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        OnAccept = function(_, data) if data then pcall(data) end end,
    }
    local _, link = C_Item.GetItemInfo(itemID)
    StaticPopupDialogs.USEDIN_AUCTION.text = string.format(L.WARN_AUCTION, link or string.format("item:%d", itemID))
    StaticPopup_Show("USEDIN_AUCTION", nil, nil, remove)
end

local function CheckAuctionItem(itemID, remove)
    if itemID and UsedInDB.settings.lockAuction and ns.IsLocked(itemID) then
        AskAuction(itemID, remove)
    end
end

-- Interface récente (AuctionHouseFrame) : chargée à la demande, on s'accroche aux
-- deux cases de vente (objets et marchandises).
local hookedAuction = false
local function HookAuctionHouse()
    if hookedAuction or not AuctionHouseFrame then return end
    hookedAuction = true
    for _, key in ipairs({ "ItemSellFrame", "CommoditiesSellFrame" }) do
        local sell = AuctionHouseFrame[key]
        if sell and sell.SetItem then
            hooksecurefunc(sell, "SetItem", function(self, itemLocation)
                if not (itemLocation and C_Item.DoesItemExist(itemLocation)) then return end
                local itemID = C_Item.GetItemID(itemLocation)
                CheckAuctionItem(itemID, function() self:SetItem(nil) end)
            end)
        end
    end
end

-- Interface classique (AuctionFrame) : NEW_AUCTION_UPDATE quand la case change.
local function OnNewAuction()
    if not GetAuctionSellItemInfo then return end
    local name, _, _, _, _, _, _, _, _, itemID = GetAuctionSellItemInfo()
    if not name then return end
    CheckAuctionItem(itemID, function()
        ClickAuctionSellItemButton()
        ClearCursor()
    end)
end

-- Événements ----------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("DELETE_ITEM_CONFIRM")
frame:RegisterEvent("MERCHANT_UPDATE")
frame:RegisterEvent("CURSOR_CHANGED")
frame:RegisterEvent("MERCHANT_CLOSED")
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:RegisterEvent("AUCTION_HOUSE_CLOSED")
-- N'existe que dans l'interface classique : RegisterEvent échoue sinon.
pcall(frame.RegisterEvent, frame, "NEW_AUCTION_UPDATE")
frame:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_SHOW" then
        -- L'interface de l'hôtel des ventes se charge à cet événement : on attend une image.
        C_Timer.After(0, HookAuctionHouse)
    elseif event == "NEW_AUCTION_UPDATE" then
        OnNewAuction()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        StaticPopup_Hide("USEDIN_AUCTION")
    elseif event == "DELETE_ITEM_CONFIRM" then
        OnDeleteConfirm()
    elseif event == "MERCHANT_UPDATE" then
        OnMerchantUpdate()
    elseif event == "CURSOR_CHANGED" then
        -- Objet détruit ou reposé : la fenêtre du jeu se ferme, l'avertissement aussi.
        if not GetCursorInfo() and not (StaticPopup_Visible and StaticPopup_Visible("USEDIN_BUYBACK")) then
            HideWarning()
        end
    elseif event == "MERCHANT_CLOSED" then
        wipe(pending)
        StaticPopup_Hide("USEDIN_BUYBACK")
        HideWarning()
    end
end)
