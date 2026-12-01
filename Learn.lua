local _, ns = ...
local L = ns.L


local function ZoneName(areaID)
    return C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(areaID) or string.format("#%d", areaID)
end

local function QuestName(questID)
    local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID)
    if not title and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
        C_QuestLog.RequestLoadQuestByID(questID)
    end
    return title or string.format("#%d", questID)
end

local function FactionName(factionID)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local data = C_Reputation.GetFactionDataByID(factionID)
        if data and data.name then return data.name end
    end
    if GetFactionInfoByID then
        local name = GetFactionInfoByID(factionID)
        if name then return name end
    end
    return string.format("#%d", factionID)
end

local function StandingName(standing)
    return _G[string.format("FACTION_STANDING_LABEL%d", standing)] or tostring(standing)
end

local function NpcName(npcID)
    local localized = ns.NpcNames and ns.NpcNames[npcID]
    if localized then return localized end
    local npc = ns.Npcs and ns.Npcs[npcID]
    return npc and npc[1]
end

-- Coordonnées du PNJ dans la zone donnée (ou sa première position connue).
local function NpcPosition(npcID, area)
    local npc = ns.Npcs and ns.Npcs[npcID]
    if not npc or #npc < 4 then return nil end
    for i = 2, #npc, 3 do
        if npc[i] == area then return npc[i], npc[i + 1], npc[i + 2] end
    end
    return npc[2], npc[3], npc[4]
end

-- Marchands de la faction du joueur (ou neutres), ceux de la zone actuelle en premier.
-- Chaque entrée : { name = nom du PNJ ou nil, zone = nom de zone, x = , y = }.
local function Vendors(list)
    local playerFaction = UnitFactionGroup("player")
    local mine = playerFaction == "Alliance" and "A" or (playerFaction == "Horde" and "H" or nil)
    local here = GetRealZoneText and GetRealZoneText()
    local vendors, seen = {}, {}
    for i = 1, #list, 3 do
        local npcID, area, faction = list[i], list[i + 1], list[i + 2]
        if faction == "" or not mine or faction == mine then
            local name = NpcName(npcID)
            local zoneID, x, y = NpcPosition(npcID, area)
            local zone = ZoneName(zoneID or area)
            local key = string.format("%s|%s", name or "", zone)
            if not seen[key] then
                seen[key] = true
                table.insert(vendors, { name = name, zone = zone, x = x, y = y, here = zone == here })
            end
        end
    end
    table.sort(vendors, function(a, b)
        if a.here ~= b.here then return a.here end
        return (a.name or "") < (b.name or "")
    end)
    return vendors
end

-- « Kendor Kabonka (Hurlevent 77.5, 52.7) », ou seulement la zone si le PNJ est inconnu.
local function VendorText(v, sep)
    local place = v.zone
    if v.x then place = string.format("%s %.1f%s%.1f", v.zone, v.x, sep, v.y) end
    if v.name then return string.format("%s (%s)", v.name, place) end
    return place
end

local function JoinLimited(items, max)
    if #items <= max then return table.concat(items, ", ") end
    local shown = {}
    for i = 1, max do shown[i] = items[i] end
    return string.format("%s, +%d", table.concat(shown, ", "), #items - max)
end

-- Lignes « Où apprendre » d'une recette, à ajouter à une infobulle.
-- Chaque ligne : { texte, r, g, b }.
function ns.LearnLines(r)
    local info = r.recipeID and ns.RecipeSources and ns.RecipeSources[r.recipeID]
    if not info then return {} end
    local lines = {}
    local function add(text) table.insert(lines, { text, 1, 1, 1 }) end

    for source in string.gmatch(info.s, "[^,]+") do
        if source == "trainer" then
            if info.c and info.c > 0 and GetCoinTextureString then
                add(string.format("%s (%s)", L.SRC_TRAINER, GetCoinTextureString(info.c)))
            else
                add(L.SRC_TRAINER)
            end
        elseif source == "vendor" then
            local vendors = info.v and Vendors(info.v) or {}
            if #vendors == 0 then add(L.SRC_VENDOR) end
            for i, v in ipairs(vendors) do
                if i > 3 then
                    add(string.format(L.MORE_VENDORS, #vendors - 3))
                    break
                end
                add(string.format(L.LABEL, L.SRC_VENDOR, VendorText(v, ", ")))
            end
        elseif source == "drop" then
            add(L.SRC_DROP)
        elseif source == "quest" then
            local names = {}
            for _, id in ipairs(info.q or {}) do table.insert(names, QuestName(id)) end
            if #names > 0 then
                add(string.format(L.LABEL, L.SRC_QUEST, JoinLimited(names, 2)))
            else
                add(L.SRC_QUEST)
            end
        elseif source == "world_object" then
            add(L.SRC_OBJECT)
        elseif source == "crafted" then
            add(L.SRC_CRAFTED)
        end
    end

    if info.t then
        local _, link = C_Item.GetItemInfo(info.t)
        if not link then C_Item.RequestLoadItemDataByID(info.t) end
        add(string.format(L.LABEL, L.SRC_RECIPE_ITEM, link or string.format("item:%d", info.t)))
    end
    if info.r then
        for i = 1, #info.r, 2 do
            table.insert(lines, {
                string.format(L.LABEL_PAREN, L.SRC_REPUTATION, FactionName(info.r[i]), StandingName(info.r[i + 1])),
                1, 0.82, 0,
            })
        end
    end
    return lines
end

-- Ajoute la section « Où apprendre » à une infobulle déjà ouverte.
function ns.AddLearnSection(tooltip, r)
    local lines = ns.LearnLines(r)
    if #lines == 0 then return end
    tooltip:AddLine(" ")
    tooltip:AddLine(L.LEARN_AT, NORMAL_FONT_COLOR:GetRGB())
    for _, line in ipairs(lines) do
        tooltip:AddLine(line[1], line[2], line[3], line[4], true)
    end
end

-- Partage dans le chat (Maj+clic sur une recette dans la fenêtre) -----------------

-- Lien de la recette : l'objet « Recette : … » s'il existe, sinon le lien de métier,
-- sinon le sort, sinon l'objet créé.
local function RecipeLink(r)
    local info = r.recipeID and ns.RecipeSources and ns.RecipeSources[r.recipeID]
    if info and info.t then
        local _, link = C_Item.GetItemInfo(info.t)
        if link then return link end
        C_Item.RequestLoadItemDataByID(info.t)
    end
    if r.recipeID and C_TradeSkillUI and C_TradeSkillUI.GetRecipeLink then
        local ok, link = pcall(C_TradeSkillUI.GetRecipeLink, r.recipeID)
        if ok and link then return link end
    end
    if r.recipeID and C_Spell and C_Spell.GetSpellLink then
        local link = C_Spell.GetSpellLink(r.recipeID)
        if link then return link end
    end
    if r.item and r.item > 0 then
        local _, link = C_Item.GetItemInfo(r.item)
        return link
    end
end

-- Texte court et sans icône (le chat n'affiche pas les textures) : où obtenir la recette.
local function ShareSources(r)
    local info = r.recipeID and ns.RecipeSources and ns.RecipeSources[r.recipeID]
    if not info then return nil end
    local parts = {}
    for source in string.gmatch(info.s, "[^,]+") do
        if source == "trainer" then
            if info.c and info.c > 0 and GetCoinText then
                table.insert(parts, string.format("%s (%s)", L.SHARE_TRAINER, GetCoinText(info.c, " ")))
            else
                table.insert(parts, L.SHARE_TRAINER)
            end
        elseif source == "vendor" then
            -- Le marchand le plus proche (zone actuelle) ; le chat est limité à 255 caractères.
            local v = info.v and Vendors(info.v)[1]
            if v and v.name then
                table.insert(parts, string.format(L.SHARE_VENDOR_AT, VendorText(v, ";")))
            elseif v then
                table.insert(parts, string.format("%s (%s)", L.SHARE_VENDOR, v.zone))
            else
                table.insert(parts, L.SHARE_VENDOR)
            end
        elseif source == "drop" then
            table.insert(parts, L.SHARE_DROP)
        elseif source == "quest" then
            local id = info.q and info.q[1]
            if id then
                table.insert(parts, string.format("%s (%s)", L.SHARE_QUEST, QuestName(id)))
            else
                table.insert(parts, L.SHARE_QUEST)
            end
        end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, ", ")
end

function ns.ShareRecipe(r)
    local link = RecipeLink(r)
    if not link then return end
    local text = link
    if not ns.CurrentChar().learned[r.key] then
        local where = ShareSources(r)
        if where then text = string.format(L.SHARE_FORMAT, link, where) end
    end
    ChatEdit_InsertLink(text)
end
