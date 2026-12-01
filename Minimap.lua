local _, ns = ...
local L = ns.L

-- Round button on the minimap edge: left-click opens /usedin,
-- right-click opens the settings, drag moves it around the map.

local button

local function UpdatePosition()
    local angle = math.rad(UsedInDB.settings.minimapAngle or 225)
    local radius = (Minimap:GetWidth() / 2) + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function OnDragUpdate()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    px, py = px / scale, py / scale
    UsedInDB.settings.minimapAngle = math.deg(math.atan2(py - my, px - mx)) % 360
    UpdatePosition()
end

local function Create()
    button = CreateFrame("Button", "UsedInMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(20, 20)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(17, 17)
    icon:SetTexture("Interface\\Icons\\INV_Scroll_03") -- recipe scroll
    icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
    icon:SetPoint("TOPLEFT", 7, -6)

    -- Red wax seal in the bottom-right corner of the scroll, with a cream "?".
    -- The circle is the round portrait mask, tinted red, on a dark circle.
    local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
    local sealEdge = button:CreateTexture(nil, "OVERLAY", nil, 1)
    sealEdge:SetTexture(CIRCLE)
    sealEdge:SetVertexColor(0.25, 0, 0)
    sealEdge:SetSize(11, 11)
    sealEdge:SetPoint("CENTER", icon, "BOTTOMRIGHT", -2, 2)

    local seal = button:CreateTexture(nil, "OVERLAY", nil, 2)
    seal:SetTexture(CIRCLE)
    seal:SetVertexColor(0.75, 0.08, 0.06)
    seal:SetSize(9, 9)
    seal:SetPoint("CENTER", sealEdge, "CENTER")

    local mark = button:CreateFontString(nil, "OVERLAY")
    mark:SetFont(STANDARD_TEXT_FONT, 8, "OUTLINE")
    mark:SetTextColor(1, 0.92, 0.7)
    mark:SetText("?")
    mark:SetPoint("CENTER", seal, "CENTER", 0.5, 0)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            ns.OpenOptions()
        else
            ns.ToggleWindow()
        end
    end)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", OnDragUpdate)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("UsedIn")
        GameTooltip:AddLine(L.MINIMAP_LEFT, 1, 1, 1)
        GameTooltip:AddLine(L.MINIMAP_RIGHT, 1, 1, 1)
        GameTooltip:AddLine(L.MINIMAP_DRAG, 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    UpdatePosition()
end

function ns.UpdateMinimapButton()
    if not Minimap then return end
    if UsedInDB.settings.minimapButton then
        if not button then Create() end
        button:Show()
    elseif button then
        button:Hide()
    end
end

-- Entry in the minimap addon menu (Mainline client), declared in the .toc.
function UsedIn_OnAddonCompartmentClick(_, mouse)
    if mouse == "RightButton" then ns.OpenOptions() else ns.ToggleWindow() end
end
