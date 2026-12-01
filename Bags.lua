local _, ns = ...

-- Gold gear in the top-right corner of bag items used by at least one recipe
-- (following the "my professions" and "learned recipes" filters), padlock on
-- locked items and star on wished items.

-- The game's borderless gear, tinted gold, with a black shadow to stay readable.
local MARKER_TEXTURE = "Interface\\WorldMap\\Gear_64Grey"
local GOLD = { 1, 0.82, 0 }
local cache = {}

function ns.ClearBagCache()
    wipe(cache)
end

local function IsUsed(itemID)
    local used = cache[itemID]
    if used == nil then
        used = #ns.GetRecipesFor(itemID) > 0
        cache[itemID] = used
    end
    return used
end

-- The raid target star: present in every client and easy to spot.
local STAR_TEXTURE = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"

-- Draws the padlock, star, gold frame and gear on a bag slot (also used by the
-- preview in the settings).
function ns.DecorateSlot(button, locked, showGear, showGlow, wished)
    -- Padlock on locked items (always shown).
    if locked and not button.usedInLock then
        local lock = button:CreateTexture(nil, "OVERLAY", nil, 7)
        lock:SetTexture("Interface\\Buttons\\LockButton-Locked-Up")
        lock:SetSize(16, 16)
        lock:SetPoint("TOPLEFT", -1, 1)
        button.usedInLock = lock
    end
    if button.usedInLock then
        button.usedInLock:SetShown(locked and true or false)
    end

    -- Star on wished items, in the bottom-left corner (the count is bottom-right).
    if wished and not button.usedInStar then
        local star = button:CreateTexture(nil, "OVERLAY", nil, 7)
        star:SetTexture(STAR_TEXTURE)
        star:SetSize(14, 14)
        star:SetPoint("BOTTOMLEFT", 1, 1)
        button.usedInStar = star
    end
    if button.usedInStar then
        button.usedInStar:SetShown(wished and true or false)
    end

    -- Glowing gold frame around the slot.
    if showGlow and not button.usedInGlow then
        local glow = button:CreateTexture(nil, "OVERLAY", nil, 6)
        glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        glow:SetBlendMode("ADD")
        glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.9)
        glow:SetPoint("CENTER")
        local w = button:GetWidth()
        glow:SetSize(w * 1.8, w * 1.8)
        button.usedInGlow = glow
    end
    if button.usedInGlow then
        button.usedInGlow:SetShown(showGlow and true or false)
    end

    if showGear and not button.usedInMarker then
        local marker = CreateFrame("Frame", nil, button)
        marker:SetSize(14, 14)
        marker:SetPoint("TOPRIGHT", -1, -1)
        marker:SetFrameLevel(button:GetFrameLevel() + 5)

        local shadow = marker:CreateTexture(nil, "ARTWORK")
        shadow:SetTexture(MARKER_TEXTURE)
        shadow:SetVertexColor(0, 0, 0, 0.9)
        shadow:SetPoint("TOPLEFT", 1, -1)
        shadow:SetPoint("BOTTOMRIGHT", 1, -1)

        local gear = marker:CreateTexture(nil, "OVERLAY")
        gear:SetTexture(MARKER_TEXTURE)
        gear:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
        gear:SetAllPoints()

        button.usedInMarker = marker
    end
    if button.usedInMarker then
        button.usedInMarker:SetShown(showGear and true or false)
    end
end

local function UpdateButton(button, itemID)
    local settings = UsedInDB and UsedInDB.settings
    local used = settings and (settings.bagMarker or settings.bagGlow) and itemID and IsUsed(itemID)
    ns.DecorateSlot(button, itemID and ns.IsLocked(itemID), used and settings.bagMarker, used and settings.bagGlow,
        itemID and ns.IsWished(itemID))
end

local function ButtonItemID(button)
    local bag = button.GetBagID and button:GetBagID()
    local slot = button:GetID()
    if not bag or not slot then return nil end
    return C_Container.GetContainerItemID(bag, slot)
end

-- Lock and wish shortcuts: modifier chosen in the settings + left-click.
local function ModifierMatches(modifier)
    local alt, ctrl, shift = IsAltKeyDown(), IsControlKeyDown(), IsShiftKeyDown()
    return alt == (modifier:find("ALT") ~= nil)
        and ctrl == (modifier:find("CTRL") ~= nil)
        and shift == (modifier:find("SHIFT") ~= nil)
end

local function OnItemClick(button, mouse)
    local s = UsedInDB and UsedInDB.settings
    if not s or mouse ~= "LeftButton" then return end
    -- The lock wins when both shortcuts use the same keys.
    local action
    if s.lockClick and ModifierMatches(s.lockModifier or "ALT") then
        action = ns.ToggleLocked
    elseif s.wishClick and ModifierMatches(s.wishModifier or "ALT-SHIFT") then
        action = ns.ToggleWished
    end
    if not action then return end
    local ok, itemID = pcall(ButtonItemID, button)
    if ok and itemID then
        -- Some shortcuts pick the item up: put it back.
        if GetCursorInfo() == "item" then ClearCursor() end
        -- With Shift, the game has just opened the split window on a stack: close it.
        -- This hook runs after the game's own click handler.
        if IsShiftKeyDown() and StackSplitFrame and StackSplitFrame:IsShown() then
            StackSplitFrame:Hide()
        end
        action(itemID)
    end
end

local clickHooked = {}

local function UpdateFrame(frame)
    if not frame.EnumerateValidItems then return end
    for _, button in frame:EnumerateValidItems() do
        if not clickHooked[button] then
            clickHooked[button] = true
            button:HookScript("OnClick", OnItemClick)
        end
        local ok, itemID = pcall(ButtonItemID, button)
        UpdateButton(button, ok and itemID or nil)
    end
end

local hooked = {}
local function HookFrame(frame)
    if not frame or hooked[frame] or not frame.UpdateItems then return end
    hooked[frame] = true
    hooksecurefunc(frame, "UpdateItems", UpdateFrame)
end

function ns.RefreshBags()
    ns.ClearBagCache()
    if ns.UpdateBagPreview then ns.UpdateBagPreview() end
    for frame in pairs(hooked) do
        if frame:IsShown() then UpdateFrame(frame) end
    end
end

function ns.InitBags()
    if not C_Container or not C_Container.GetContainerItemID then return end
    HookFrame(_G.ContainerFrameCombinedBags)
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        HookFrame(_G[string.format("ContainerFrame%d", i)])
    end
end
