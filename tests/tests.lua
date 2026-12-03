-- Targeted tests for the new behaviour (run on the modified addon only).
local ns = ADDON_NS
local results, failed = {}, 0
local function check(name, ok, detail)
  if not ok then failed = failed + 1 end
  table.insert(results, string.format("%s %s%s", ok and "PASS" or "FAIL", name, detail and (" (" .. tostring(detail) .. ")") or ""))
end
FireEvent("ADDON_LOADED", "UsedIn")
UsedInDB.chars["Bob-"] = { name = "Bob", class = "WARRIOR", faction = "Alliance", profs = { [197] = 100 }, learned = {} }
FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); Advance(120)

-- 1. CurrentChar is kept after login.
local me = ns.CurrentChar() -- first call after the loading screen asks the game
local before = CALLS.UnitFullName or 0
for i = 1, 50 do ns.CurrentChar(); ns.IsLocked(2589); ns.IsWished(2589) end
check("CurrentChar kept after login", (CALLS.UnitFullName or 0) == before, (CALLS.UnitFullName or 0) - before)
check("CurrentChar is the saved entry", UsedInDB.chars["Alvyre-"] == me)
-- Entry replaced (e.g. another file resets it): a fresh one is used.
UsedInDB.chars["Alvyre-"] = nil
local me2 = ns.CurrentChar()
check("CurrentChar recreated when its entry is gone", me2 ~= me and UsedInDB.chars["Alvyre-"] == me2)
-- Loading screen: name read again.
PLAYER.name = "Alvyre"; local oldClass = PLAYER.class; PLAYER.class = "WARLOCK"
FireEvent("PLAYER_ENTERING_WORLD")
check("PLAYER_ENTERING_WORLD reads the character again", ns.CurrentChar().class == "WARLOCK")
PLAYER.class = oldClass; FireEvent("PLAYER_ENTERING_WORLD")
-- Locks still land on the active character.
ns.SetLocked(2589, true)
check("lock saved on the active character", UsedInDB.chars["Alvyre-"].locked[2589] == true)
ns.SetLocked(2589, false)

-- 2. Search box: one search after the pause, not one per key.
local searches = 0
local orig = ns.FindReagentsByName
ns.FindReagentsByName = function(...) searches = searches + 1; return orig(...) end
ns.ShowWindow(); Advance(1)
local box
for _, w in ipairs(WIDGETS) do if w._kind == "EditBox" and w._scripts.OnTextChanged then box = w end end
searches = 0
for _, t in ipairs({ "l", "li", "lin", "line", "linen" }) do box:SetText(t); box:RunScript("OnTextChanged", true); Advance(0.05) end
check("no search while typing", searches == 0, searches)
Advance(0.3)
check("one search after the pause", searches == 1, searches)
-- Enter: immediate search, pending one cancelled.
searches = 0
box:SetText("wool"); box:RunScript("OnTextChanged", true); box:RunScript("OnEnterPressed")
Advance(1)
check("Enter searches once and cancels the pending search", searches == 1, searches)
-- Text set by code (userInput false): no search.
searches = 0
box:SetText("silk"); box:RunScript("OnTextChanged", false); Advance(1)
check("text set by code: no search", searches == 0, searches)
-- Window closed before the pause: it stays closed.
box:SetText("Iron Bar"); box:RunScript("OnTextChanged", true)
UsedInFrame:Hide()
Advance(1)
check("closed window stays closed", not UsedInFrame:IsShown())
-- Another tab hides the search box: no search either.
ns.ShowWindow(); Advance(1); searches = 0
box:SetText("Iron Bar"); box:RunScript("OnTextChanged", true)
UsedInFrame.tabs.own:RunScript("OnClick")
Advance(1)
check("other tab: no search", searches == 0 and UsedInFrame.tab == "own", searches)
UsedInFrame.tabs.search:RunScript("OnClick"); Advance(1)
ns.FindReagentsByName = orig

-- 3. Reagent names: a name still loading is asked again later.
local id = next(ns.byReagent)
ITEM_STATE[id] = "loading"
local found = ns.FindReagentsByName("zzzz")
ITEM_STATE[id] = nil
local name = ItemName(id)
local hit = false
for _, f in ipairs(ns.FindReagentsByName(name)) do if f == id then hit = true end end
check("name loaded later is found", hit)
local n0 = CALLS["C_Item.GetItemNameByID"] or 0
ns.FindReagentsByName("a")
check("known names are not asked again", (CALLS["C_Item.GetItemNameByID"] or 0) - n0 < 10, (CALLS["C_Item.GetItemNameByID"] or 0) - n0)

-- 4. Counts match the full lists for every reagent and filter set.
local mismatch = 0
local filterSets = { nil, { onlyMyProfessions = true, accountWide = true }, { onlyLearned = true, accountWide = false },
  { onlyMyProfessions = true, onlyLearned = true, accountWide = false } }
for rid in pairs(ns.byReagent) do
  for i = 1, 4 do
    local f = filterSets[i]
    local full = #ns.GetRecipesFor(rid, f)
    if ns.CountRecipesFor(rid, f) ~= full or ns.HasRecipesFor(rid, f) ~= (full > 0) then mismatch = mismatch + 1 end
  end
end
check("CountRecipesFor / HasRecipesFor match GetRecipesFor", mismatch == 0, mismatch)

-- 5. isBound missing (older client): falls back on C_Item.IsBound.
UsedInDB.chars["Bob-"].wished = { [2589] = true }
BAGS[0] = { [1] = { id = 2589, count = 5, bound = true } }
local GetInfo = C_Container.GetContainerItemInfo
C_Container.GetContainerItemInfo = function(b, s) local i = GetInfo(b, s); if i then i.isBound = nil end return i end
local c0 = CALLS["C_Item.IsBound"] or 0
local list = ns.SendSuggestions("own")
check("fallback IsBound used when isBound is missing", (CALLS["C_Item.IsBound"] or 0) > c0 and #list == 0, #list)
C_Container.GetContainerItemInfo = GetInfo
BAGS[0][1].bound = false
check("unbound wished stack offered", #ns.SendSuggestions("own") == 1)
BAGS[0][1].bound = true
check("bound stack not offered (isBound field)", #ns.SendSuggestions("own") == 0)

-- 6. A profession read between two calls is seen (the checked list is rebuilt).
BAGS[0] = {}
local teach
for recipeID, src in pairs(ns.RecipeSources) do
  local r = src.t and ns.byRecipeID[recipeID]
  if r and r.prof == 197 then teach = { item = src.t, r = r }; break end
end
BAGS[0][1] = { id = teach.item, count = 1 }
UsedInDB.chars["Bob-"].wished = {}
local e = ns.SendSuggestions("own")[1]
check("recipe for an unread profession is 'unsure'", e and e.unsure == true, e and e.reason)
-- Bob opens his tailoring window: one learned tailoring recipe.
for k, r in pairs(ns.byKey) do if r.prof == 197 and r ~= teach.r then UsedInDB.chars["Bob-"].learned[k] = true; break end end
e = ns.SendSuggestions("own")[1]
check("after the scan it is no longer 'unsure'", e and e.unsure == false, e and e.reason)

return table.concat(results, "\n") .. string.format("\n%d failed\n", failed)
