local addonName, ns = ...
local L = ns.L

-- Fenêtre de bienvenue (premier lancement) et « Quoi de neuf » (après une mise à jour).
-- Elle s'ouvre seule quelques secondes après la connexion, une seule fois par version.
-- /usedin welcome et /usedin news la rouvrent.

local frame, page

local function CurrentVersion()
    local get = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    return get and get(addonName, "Version") or "?"
end

local function WelcomeText()
    local lines = ns.WelcomeLines()
    local parts = { lines[1] }
    for i = 2, #lines do
        table.insert(parts, string.format("• %s", lines[i]))
    end
    return table.concat(parts, "\n\n")
end

local function NewsText(since)
    local parts = {}
    for _, entry in ipairs(ns.ChangesSince(since)) do
        table.insert(parts, string.format("|cffffd100%s|r", string.format(L.NEWS_VERSION, entry.version)))
        for _, line in ipairs(entry.lines) do
            table.insert(parts, string.format("• %s", line))
        end
        table.insert(parts, "")
    end
    return table.concat(parts, "\n")
end

local function Create()
    frame = CreateFrame("Frame", "UsedInWelcomeFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(480, 440)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetClampedToScreen(true)
    tinsert(UISpecialFrames, "UsedInWelcomeFrame")   -- Échap la ferme

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.title:SetPoint("TOP", 0, -5)

    frame.heading = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.heading:SetPoint("TOPLEFT", 16, -34)

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -62)
    scroll:SetPoint("BOTTOMRIGHT", -34, 46)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(420, 1)
    scroll:SetScrollChild(content)
    frame.scroll = scroll

    frame.text = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.text:SetPoint("TOPLEFT")
    frame.text:SetWidth(420)
    frame.text:SetJustifyH("LEFT")
    frame.text:SetSpacing(2)
    frame.content = content

    -- Bascule entre les deux pages.
    frame.switch = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.switch:SetSize(140, 22)
    frame.switch:SetPoint("BOTTOMLEFT", 14, 14)
    frame.switch:SetScript("OnClick", function()
        if page == "welcome" then ns.ShowNews() else ns.ShowWelcome() end
    end)

    local options = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    options:SetSize(120, 22)
    options:SetPoint("LEFT", frame.switch, "RIGHT", 8, 0)
    options:SetText(L.WELCOME_OPTIONS)
    options:SetScript("OnClick", function()
        frame:Hide()
        ns.OpenOptions()
    end)

    local ok = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    ok:SetSize(100, 22)
    ok:SetPoint("BOTTOMRIGHT", -14, 14)
    ok:SetText(OKAY or "OK")
    ok:SetScript("OnClick", function() frame:Hide() end)
end

local function Show(kind, heading, text)
    if not frame then Create() end
    page = kind
    frame.title:SetText(string.format("UsedIn %s", CurrentVersion()))
    frame.heading:SetText(heading)
    frame.text:SetText(text)
    frame.content:SetHeight(frame.text:GetStringHeight() + 10)
    frame.scroll:SetVerticalScroll(0)
    frame.switch:SetText(kind == "welcome" and L.NEWS_TITLE or L.WELCOME_TITLE)
    frame:Show()
end

function ns.ShowWelcome()
    Show("welcome", L.WELCOME_TITLE, WelcomeText())
end

-- since : dernière version vue (nil = tout l'historique).
function ns.ShowNews(since)
    Show("news", L.NEWS_TITLE, NewsText(since))
end

-- Première utilisation (aucune version vue) : bienvenue seulement, jamais « Quoi de neuf ».
-- Après une mise à jour : quoi de neuf depuis la dernière version vue.
-- Ensuite plus rien jusqu'à la prochaine version.
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
    C_Timer.After(5, function()
        local current = CurrentVersion()
        local seen = UsedInDB.seenVersion
        if seen == current then return end
        if not seen then
            ns.ShowWelcome()
        else
            ns.ShowNews(seen)
        end
        UsedInDB.seenVersion = current
    end)
end)
