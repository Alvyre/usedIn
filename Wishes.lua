local _, ns = ...
local L = ns.L

-- Wished items: items a character wants (it doesn't have them, or wants more).
-- Unlike locks, wishes are shared with the guild and friends, and the mail panel
-- and the window's tabs offer these items to the character from the others.
-- A star marks them in the bags.

local function MyWishes()
    local me = ns.CurrentChar()
    me.wished = me.wished or {}
    return me.wished
end

function ns.IsWished(itemID)
    return itemID and MyWishes()[itemID] and true or false
end

function ns.SetWished(itemID, wished)
    if not itemID then return end
    MyWishes()[itemID] = wished and true or nil
    ns.QueueProfileBroadcast()
    local _, link = C_Item.GetItemInfo(itemID)
    print(string.format(wished and L.WISHED_MSG or L.UNWISHED_MSG, link or string.format("item:%d", itemID)))
    ns.RefreshWindow()
end

function ns.ToggleWished(itemID)
    ns.SetWished(itemID, not ns.IsWished(itemID))
end

-- Items wished by a character (the active one by default), sorted.
function ns.CharWishedItems(c)
    local list = {}
    for itemID in pairs((c or ns.CurrentChar()).wished or {}) do table.insert(list, itemID) end
    table.sort(list)
    return list
end

function ns.WishedItems()
    return ns.CharWishedItems(ns.CurrentChar())
end
