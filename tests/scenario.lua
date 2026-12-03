-- Scenario: loads saved characters, bags and settings, then records what the tooltip,
-- bags, search window, tabs and mail panel show. Used to compare before and after a change.
local ns = ADDON_NS
local OUT = {}
local function emit(fmt, ...) table.insert(OUT, string.format(fmt, ...)) end
local function snap(label)
  emit("== %s", label)
  for _, w in ipairs(WIDGETS) do
    if w._text and w._text ~= "" and w:IsVisible() then emit("%d %s", w._seq, tostring(w._text)) end
  end
end
local function list(t, f) local o = {} for i, v in ipairs(t) do o[i] = f and f(v) or tostring(v) end return table.concat(o, ",") end

UsedInDB = nil
FireEvent("ADDON_LOADED", "UsedIn")
-- Pick real reagents from the data.
local reagents = {}
for id, l in pairs(ns.byReagent) do table.insert(reagents, { id = id, n = #l }) end
table.sort(reagents, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.id < b.id end)
local big, mid, small = reagents[1].id, reagents[20].id, reagents[200].id
-- Some created items are placeholders or loading.
local k = 0
for _, r in ipairs(ns.byReagent[big]) do
  k = k + 1
  if r.item and r.item > 0 then
    if k % 11 == 0 then ITEM_STATE[r.item] = "placeholder" elseif k % 13 == 0 then ITEM_STATE[r.item] = "loading" end
  end
end
ITEM_STATE[reagents[30].id] = "loading"
-- A reagent whose only recipe creates an item that isn't in the game: hidden everywhere.
local hiddenOnly
for i = #reagents, 1, -1 do
  local l = ns.byReagent[reagents[i].id]
  if #l == 1 and l[1].item and l[1].item > 0 and not ITEM_STATE[reagents[i].id] then
    hiddenOnly = reagents[i].id; ITEM_STATE[l[1].item] = "placeholder"; break
  end
end

-- Saved variables: 3 own characters + remote profiles.
local function learnSome(prof, n, offset)
  local t = {}
  local i = 0
  for _, r in ipairs(ns.recipes) do
    if r.prof == prof then i = i + 1; if i > offset and i <= offset + n then t[r.key] = true end end
  end
  return t
end
local function merge(a, b) for k, v in pairs(b) do a[k] = v end return a end
UsedInDB.chars["Alvyre-"] = { name = "Alvyre", class = "MAGE", faction = "Alliance", profs = { [197] = 150, [333] = 120 },
  learned = merge(learnSome(197, 40, 0), learnSome(333, 20, 0)), scannedProfs = { [197] = true }, locked = { [big] = true }, wished = { [small] = true } }
UsedInDB.chars["Bob-"] = { name = "Bob", class = "WARRIOR", faction = "Alliance", profs = { [164] = 200, [186] = 180 },
  learned = learnSome(164, 60, 5), wished = { [mid] = true } }
UsedInDB.chars["Zed-"] = { name = "Zed", class = "PRIEST", faction = "Horde", profs = { [171] = 100 }, learned = learnSome(171, 10, 0) }
UsedInDB.chars["Cid-"] = { name = "Cid", class = "ROGUE", faction = "Alliance", profs = { [165] = 90, [202] = 50 }, learned = {} }
UsedInDB.remote["Guildie"] = { name = "Guildie", class = "DRUID", faction = "Alliance", source = "guild", time = 1700000000,
  profs = { [197] = 100, [171] = 200 }, learned = learnSome(171, 30, 3), wished = { [big] = true, [reagents[50].id] = true } }
UsedInDB.remote["Pal"] = { name = "Pal", class = "PALADIN", faction = "Alliance", source = "friend", friend = true, time = 1700000000,
  profs = { [164] = 250 }, learned = learnSome(164, 80, 0), wished = {} }
FireEvent("PLAYER_LOGIN")
FireEvent("PLAYER_ENTERING_WORLD", true, false)
Advance(120)

-- Bags: reagents, recipe scrolls, a bound item, empty slots.
local teachers = {}
for recipeID, src in pairs(ns.RecipeSources) do if src.t and ns.byRecipeID[recipeID] then table.insert(teachers, src.t) end end
table.sort(teachers)
BAGS[0], BAGS[1], BAGS[2] = {}, {}, {}
for i = 1, 20 do BAGS[0][i] = { id = reagents[i * 3].id, count = i } end
for i = 1, 12 do BAGS[1][i] = { id = teachers[i * 7], count = 1, bound = (i % 4 == 0) } end
BAGS[1][15] = { id = big, count = 20 }
BAGS[1][16] = { id = mid, count = 3, bound = true }
BAGS[2][1] = { id = 6948, count = 1 } -- hearthstone: no recipe
BAGS[2][2] = { id = reagents[50].id, count = 2 }
BAGS[2][3] = { id = hiddenOnly, count = 1 }

local function scenarioPass(tag)
  emit("##### pass %s", tag)
  -- Core queries.
  for _, id in ipairs({ big, mid, small, 6948 }) do
    emit("recipes %d: %s", id, list(ns.GetRecipesFor(id), function(r) return r.key end))
    emit("searchFilters %d: %s", id, list(ns.GetRecipesFor(id, { onlyMyProfessions = true, onlyLearned = false, accountWide = false }), function(r) return r.key end))
  end
  for _, q in ipairs({ "linen", "WOOL", " silk ", "zz", "", "a", "bar 1" }) do
    emit("find '%s': %s", q, list(ns.FindReagentsByName(q)))
  end
  -- Tooltip.
  for _, id in ipairs({ big, mid, small, 6948 }) do
    GameTooltip:SetItemByID(id)
    emit("tooltip %d:\n  %s", id, table.concat(GameTooltip.lines, "\n  "))
  end
  -- Bag markers.
  ContainerFrameCombinedBags:UpdateItems()
  local marks = {}
  for i, b in ipairs(BAG_BUTTONS) do
    local m = string.format("%s%s%s%s", b.usedInMarker and b.usedInMarker._shown and "G" or "-",
      b.usedInLock and b.usedInLock._shown and "L" or "-", b.usedInStar and b.usedInStar._shown and "S" or "-",
      b.usedInGlow and b.usedInGlow._shown and "O" or "-")
    if m ~= "----" then table.insert(marks, string.format("%d:%s", i, m)) end
  end
  emit("bags: %s", table.concat(marks, " "))
  -- Window: home, typed search, item, lists, tabs.
  ns.ShowWindow()
  Advance(1)
  snap("home")
  local search = UsedInFrame and nil
  for _, w in ipairs(WIDGETS) do if w._kind == "EditBox" and w._scripts.OnTextChanged then search = w end end
  for _, text in ipairs({ "l", "li", "lin", "line", "linen", "", "wool", "Iron Bar" }) do
    search:SetText(text); search:RunScript("OnTextChanged", true)
    Advance(1)
  end
  snap("after typing")
  ns.ShowWindow("silk")
  Advance(1)
  snap("search silk")
  ns.ShowItem(big)
  Advance(1)
  snap("item big")
  ns.ShowItem(mid)
  snap("item mid")
  ns.ShowLockedList(); snap("locks")
  ns.ShowWishedList(); snap("wishes")
  -- Tabs: my characters and guild/friends.
  for _, w in ipairs(WIDGETS) do
    if w._kind == "Button" and w._scripts.OnClick and w.tabID then end
  end
  emit("useful big: %s", list(ns.UsefulTo(big), function(u) return u.name .. "=" .. u.reason end))
  for _, kind in ipairs({ "own", "shared" }) do
    emit("send %s: %s", kind, list(ns.SendSuggestions(kind), function(e)
      return string.format("%s/%d/%d/%s/%s", e.recipient.name, e.itemID, e.count, e.reason, tostring(e.unsure)) end))
  end
  -- Window tabs: my characters, guild and friends.
  for _, tab in ipairs({ "own", "shared" }) do
    UsedInFrame.tabs[tab]:RunScript("OnClick")
    Advance(1)
    snap("tab " .. tab)
  end
  -- Mail panel, with the window still on the guild tab.
  MailFrame._shown = true
  FireEvent("MAIL_SHOW")
  Advance(1)
  local before = CALLS["C_Container.GetContainerItemInfo"] or 0
  FireEvent("BAG_UPDATE_DELAYED")
  Advance(1)
  emit("@@bagupdate item info calls: %d", (CALLS["C_Container.GetContainerItemInfo"] or 0) - before)
  snap("mail")
  FireEvent("MAIL_CLOSED"); MailFrame._shown = false
  -- Bags change while the "My characters" tab is open: the tab follows.
  UsedInFrame.tabs.own:RunScript("OnClick"); Advance(1)
  BAGS[2][4] = { id = mid, count = 7 } -- Bob wished it, this stack isn't bound
  FireEvent("BAG_UPDATE_DELAYED"); Advance(1)
  snap("own tab after bag change")
  BAGS[2][4] = nil
  FireEvent("BAG_UPDATE_DELAYED"); Advance(1)
  UsedInFrame.tabs.search:RunScript("OnClick")
  Advance(1)
  -- Home screen.
  ns.ShowWindow(""); Advance(1)
  if ns.RefreshHome then ns.RefreshHome() end
  snap("home again")
end

local function resetCalls() for k in pairs(CALLS) do CALLS[k] = nil end end
resetCalls()
scenarioPass("default")
local calls1 = {}
for k, v in pairs(CALLS) do calls1[k] = v end

-- Toggle locks and wishes, settings variants.
ns.ToggleLocked(mid); ns.ToggleWished(big); Advance(1)
UsedInDB.settings.onlyMyProfessions = true; UsedInDB.settings.knownFirst = false
UsedInDB.settings.usefulShared = true; UsedInDB.settings.bagGlow = true
ns.RefreshWindow(); Advance(1)
scenarioPass("my profs, useful shared")
UsedInDB.settings.onlyMyProfessions = false; UsedInDB.settings.onlyLearned = true; UsedInDB.settings.accountWide = false
UsedInDB.settings.usefulOwn = false
ns.RefreshWindow(); Advance(1)
scenarioPass("learned, current char only")
-- Item data arriving later.
ITEM_STATE[reagents[30].id] = nil
FireEvent("GET_ITEM_INFO_RECEIVED", reagents[30].id, true)
Advance(1)
snap("after item info")
emit("find loaded: %s", list(ns.FindReagentsByName(ItemName(reagents[30].id))))
emit("printed: %s", table.concat(PRINTED, " | "))

-- API call counts of the first pass (perf check, not compared).
local names = {}
for k in pairs(calls1) do table.insert(names, k) end
table.sort(names)
local c = {}
for _, k in ipairs(names) do table.insert(c, string.format("%s=%d", k, calls1[k])) end
PERF = table.concat(c, " ")
return table.concat(OUT, "\n") .. "\n@@PERF " .. PERF .. "\n"
