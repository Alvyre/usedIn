local _, ns = ...
local L = ns.L

-- Reagent protection:
-- 1. warns before destroying or selling a reagent that still levels a profession;
-- 2. prevents destroying or selling reagents locked by hand.

local DELETE_POPUPS = {
    DELETE_ITEM = true, DELETE_GOOD_ITEM = true,
    DELETE_QUEST_ITEM = true, DELETE_GOOD_QUEST_ITEM = true,
}

-- Locks ------------------------------------------------------------------------

-- Each character has its own locks: they protect the item on that character only,
-- and the mail panel offers the item to that character from the others.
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

-- Items locked by a character (the active one by default), sorted.
function ns.CharLockedItems(c)
    local list = {}
    for itemID in pairs((c or ns.CurrentChar()).locked or {}) do table.insert(list, itemID) end
    table.sort(list)
    return list
end

function ns.LockedItems()
    return ns.CharLockedItems(ns.CurrentChar())
end

-- Useful reagent: used by a recipe this character (the active one by default) has
-- learned and that still gives it skill points (orange, yellow or green).
-- Also works with a profile received from a friend or a guild member.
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

-- Warning popup placed above the game's confirmation popup.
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

-- Destroying --------------------------------------------------------------------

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
            -- The game's popup shows right after the event: wait one frame.
            C_Timer.After(0, function()
                ShowWarning(FindDeletePopup(), itemID, recipes)
            end)
        end
    end
end

-- Selling ------------------------------------------------------------------------

local pending = {}   -- items sold a moment ago: [itemID] = time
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
    -- The latest sale is at the end of the list.
    for index = count, math.max(1, count - 2), -1 do
        local itemID = BuybackItemID(index)
        if itemID and (pending[itemID] or index == count) then
            pending[itemID] = nil
            if UsedInDB.settings.lockSell and ns.IsLocked(itemID) then
                -- Locked reagent: buy it back right away (same price as the sale).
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

-- Auction house: warning when a locked item is put up for sale -------------------

-- Remove the item from the sell slot: remove() does it for the game's interface.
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

-- Modern interface (AuctionHouseFrame): loaded on demand, hook both sell slots
-- (items and commodities).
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

-- Classic interface (AuctionFrame): NEW_AUCTION_UPDATE when the slot changes.
local function OnNewAuction()
    if not GetAuctionSellItemInfo then return end
    local name, _, _, _, _, _, _, _, _, itemID = GetAuctionSellItemInfo()
    if not name then return end
    CheckAuctionItem(itemID, function()
        ClickAuctionSellItemButton()
        ClearCursor()
    end)
end

-- Trade: warning when a locked item is put in the trade window ------------------

local function AskTrade(itemID, slot)
    StaticPopupDialogs.USEDIN_TRADE = StaticPopupDialogs.USEDIN_TRADE or {
        button1 = L.AUCTION_REMOVE,
        button2 = L.AUCTION_KEEP,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        -- Pick the item up from the trade slot, then put it back in the bags.
        OnAccept = function(_, data)
            if data and not GetCursorInfo() then
                ClickTradeButton(data)
                ClearCursor()
            end
        end,
    }
    local _, link = C_Item.GetItemInfo(itemID)
    StaticPopupDialogs.USEDIN_TRADE.text = string.format(L.WARN_TRADE, link or string.format("item:%d", itemID))
    StaticPopup_Show("USEDIN_TRADE", nil, nil, slot)
end

-- Slots 1 to 6 are traded; the last one (enchant) is not.
local function OnTradeItemChanged(slot)
    if not (slot and slot >= 1 and slot <= 6) or not UsedInDB.settings.lockTrade then return end
    local link = GetTradePlayerItemLink(slot)
    local itemID = link and ns.ItemIDFromText(link)
    if itemID and ns.IsLocked(itemID) then AskTrade(itemID, slot) end
end

-- Events -------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("DELETE_ITEM_CONFIRM")
frame:RegisterEvent("MERCHANT_UPDATE")
frame:RegisterEvent("CURSOR_CHANGED")
frame:RegisterEvent("MERCHANT_CLOSED")
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:RegisterEvent("AUCTION_HOUSE_CLOSED")
frame:RegisterEvent("TRADE_PLAYER_ITEM_CHANGED")
frame:RegisterEvent("TRADE_CLOSED")
-- Only exists in the classic interface: RegisterEvent fails otherwise.
pcall(frame.RegisterEvent, frame, "NEW_AUCTION_UPDATE")
frame:SetScript("OnEvent", function(_, event, arg1)
    if event == "TRADE_PLAYER_ITEM_CHANGED" then
        OnTradeItemChanged(arg1)
    elseif event == "TRADE_CLOSED" then
        StaticPopup_Hide("USEDIN_TRADE")
    elseif event == "AUCTION_HOUSE_SHOW" then
        -- The auction house interface loads on this event: wait one frame.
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
        -- Item destroyed or put back: the game's popup closes, and so does the warning.
        if not GetCursorInfo() and not (StaticPopup_Visible and StaticPopup_Visible("USEDIN_BUYBACK")) then
            HideWarning()
        end
    elseif event == "MERCHANT_CLOSED" then
        wipe(pending)
        StaticPopup_Hide("USEDIN_BUYBACK")
        HideWarning()
    end
end)
