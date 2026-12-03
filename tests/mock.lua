-- Mock WoW client for the UsedIn tests (Lua 5.1): frames, events, timers, bags,
-- items and tooltips, just enough to load every file of the addon. CALLS counts the
-- game API calls, to check performance changes.
CALLS = {}
local function count(name) CALLS[name] = (CALLS[name] or 0) + 1 end
local function wrap(tbl, prefix)
  for k, v in pairs(tbl) do
    if type(v) == "function" then
      tbl[k] = function(...) count(prefix .. k); return v(...) end
    end
  end
  return tbl
end

-- Stub: anything goes (used for Settings and other UI plumbing we don't test).
local Stub
Stub = setmetatable({}, {
  __index = function() return Stub end,
  __call = function() return Stub end,
})
STUB = Stub

-- Time and timers -----------------------------------------------------------
NOW = 1000
TIMERS = {}
function GetTime() return NOW end
function time() return 1700000000 + math.floor(NOW) end
function debugprofilestop() return os.clock() * 1000 end
C_Timer = {
  After = function(d, fn) table.insert(TIMERS, { at = NOW + d, fn = fn }) end,
  NewTicker = function(d, fn, n)
    local t = { cancelled = false }
    function t:Cancel() self.cancelled = true end
    function t:IsCancelled() return self.cancelled end
    local runs = 0
    local function tick()
      if t.cancelled then return end
      runs = runs + 1
      if runs > 60 or (n and runs > n) then return end
      fn(t)
      table.insert(TIMERS, { at = NOW + d, fn = tick })
    end
    table.insert(TIMERS, { at = NOW + d, fn = tick })
    return t
  end,
  NewTimer = function(d, fn) local t = { Cancel = function() end }; table.insert(TIMERS, { at = NOW + d, fn = function() fn(t) end }); return t end,
}
function FlushTimers(maxTime)
  local guard = 0
  while #TIMERS > 0 and guard < 5000 do
    guard = guard + 1
    table.sort(TIMERS, function(a, b) return a.at < b.at end)
    local t = table.remove(TIMERS, 1)
    if maxTime and t.at > maxTime then table.insert(TIMERS, 1, t); break end
    if t.at > NOW then NOW = t.at end
    t.fn()
  end
end
function Advance(dt) FlushTimers(NOW + dt); NOW = NOW + dt end

-- Widgets -------------------------------------------------------------------
WIDGETS = {}
local EVENTS = {}  -- list of { frame, event }
local Widget = {}
local NUMERIC = { GetFrameLevel = 1, GetWidth = 30, GetHeight = 20, GetStringWidth = 50, GetStringHeight = 12,
  GetEffectiveScale = 1, GetLeft = 0, GetTop = 0, GetRight = 0, GetBottom = 0, GetVerticalScroll = 0,
  GetNumPoints = 0, GetID = 0 }
local wmeta = {
  __index = function(t, k)
    local m = Widget[k]
    if m then return m end
    if NUMERIC[k] then return function() return NUMERIC[k] end end
    if type(k) == "string" and k:match("^%u") then return function() return nil end end
    return nil
  end,
}
local function NewWidget(kind, parent, name)
  local w = setmetatable({ _kind = kind, _parent = parent, _shown = true, _scripts = {}, _hooks = {}, _seq = #WIDGETS + 1 }, wmeta)
  table.insert(WIDGETS, w)
  if name then _G[name] = w end
  return w
end
function Widget:Show() self._shown = true; local s = self._scripts.OnShow; if s then s(self) end end
function Widget:Hide() local was = self._shown; self._shown = false; if was then local s = self._scripts.OnHide; if s then s(self) end for _, h in ipairs(self._hooks.OnHide or {}) do h(self) end end end
function Widget:SetShown(v) if v then self:Show() else self:Hide() end end
function Widget:IsShown() return self._shown end
function Widget:IsVisible()
  local w = self
  while w do if not w._shown then return false end w = w._parent end
  return true
end
function Widget:GetParent() return self._parent end
function Widget:SetParent(p) self._parent = p end
function Widget:SetText(t) self._text = t end
function Widget:GetText() return self._text end
function Widget:SetFormattedText(f, ...) self._text = string.format(f, ...) end
function Widget:SetTexture(t) self._tex = t end
function Widget:GetTexture() return self._tex end
function Widget:SetChecked(v) self._checked = v and true or false end
function Widget:GetChecked() return self._checked end
function Widget:SetEnabled(v) self._enabled = v end
function Widget:Enable() self._enabled = true end
function Widget:Disable() self._enabled = false end
function Widget:IsEnabled() return self._enabled ~= false end
function Widget:SetScript(n, f) self._scripts[n] = f end
function Widget:GetScript(n) return self._scripts[n] end
function Widget:HookScript(n, f) self._hooks[n] = self._hooks[n] or {}; table.insert(self._hooks[n], f) end
function Widget:RunScript(n, ...)
  local s = self._scripts[n]; if s then s(self, ...) end
  for _, h in ipairs(self._hooks[n] or {}) do h(self, ...) end
end
function Widget:RegisterEvent(e) table.insert(EVENTS, { self, e }) end
function Widget:UnregisterEvent(e) for i = #EVENTS, 1, -1 do if EVENTS[i][1] == self and EVENTS[i][2] == e then table.remove(EVENTS, i) end end end
function Widget:UnregisterAllEvents() for i = #EVENTS, 1, -1 do if EVENTS[i][1] == self then table.remove(EVENTS, i) end end end
function Widget:IsEventRegistered(e) for _, r in ipairs(EVENTS) do if r[1] == self and r[2] == e then return true end end return false end
function Widget:CreateAnimationGroup() return NewWidget("AnimationGroup", self) end
function Widget:CreateAnimation() return NewWidget("Animation", self) end
function Widget:CreateTexture(name) return NewWidget("Texture", self, name) end
function Widget:CreateFontString(name) return NewWidget("FontString", self, name) end
function Widget:GetFontString() self._fs = self._fs or NewWidget("FontString", self); return self._fs end
function Widget:SetFocus() self._focus = true end
function Widget:ClearFocus() self._focus = false end
function Widget:HasFocus() return self._focus end
function Widget:GetName() return nil end
function Widget:GetObjectType() return self._kind end
function Widget:GetCenter() return 0, 0 end
function Widget:GetSize() return 30, 20 end
function Widget:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function Widget:IsMouseOver() return false end
function CreateFrame(kind, name, parent, template)
  count("CreateFrame")
  local w = NewWidget(kind, parent, name)
  if template and template:find("UIPanelScrollFrameTemplate") then w.ScrollBar = NewWidget("Slider", w) end
  if template and template:find("BasicFrameTemplate") then w.TitleText = NewWidget("FontString", w); w.CloseButton = NewWidget("Button", w) end
  if template and template:find("UICheckButtonTemplate") then w.Text = NewWidget("FontString", w); w.text = w.Text end
  return w
end
function FireEvent(event, ...)
  local list = {}
  for _, r in ipairs(EVENTS) do if r[2] == event then table.insert(list, r[1]) end end
  for _, f in ipairs(list) do
    local s = f._scripts.OnEvent
    if s then s(f, event, ...) end
  end
end

function hooksecurefunc(a, b, c)
  local tbl, name, fn = a, b, c
  if type(a) == "string" then tbl, name, fn = _G, a, b end
  local orig = tbl[name]
  tbl[name] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end

UIParent = NewWidget("Frame")
Minimap = NewWidget("Frame", UIParent)
MailFrame = NewWidget("Frame", UIParent); MailFrame._shown = false
UIErrorsFrame = NewWidget("Frame", UIParent)
StackSplitFrame = NewWidget("Frame", UIParent); StackSplitFrame._shown = false
SendMailFrame = NewWidget("Frame", MailFrame)
SendMailNameEditBox = NewWidget("EditBox", SendMailFrame)
MailFrameTab2 = NewWidget("Button", MailFrame)

-- Tooltip ------------------------------------------------------------------------
TOOLTIP_POST = {}
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) table.insert(TOOLTIP_POST, fn) end }
Enum = { TooltipDataType = { Item = 0, Spell = 1 }, CraftingReagentType = { Basic = 1 } }
local function NewTooltip(name)
  local tt = NewWidget("GameTooltip", UIParent, name)
  tt._shown = false
  tt.lines = {}
  function tt:SetOwner() self:ClearLines() end
  function tt:ClearLines() self.lines = {}; self:RunScript("OnTooltipCleared") end
  function tt:AddLine(t) table.insert(self.lines, tostring(t)) end
  function tt:AddDoubleLine(a, b) table.insert(self.lines, string.format("%s || %s", tostring(a), tostring(b))) end
  function tt:SetText(t) self.lines = { tostring(t) } end
  function tt:SetItemByID(id)
    self:ClearLines(); self._shown = true
    self:AddLine(string.format("[item %d]", id))
    for _, fn in ipairs(TOOLTIP_POST) do fn(self, { id = id, type = 0 }) end
  end
  function tt:SetSpellByID(id) self:ClearLines(); self._shown = true; self:AddLine(string.format("[spell %d]", id)) end
  function tt:RefreshData() local id = self._lastID; if id then self:SetItemByID(id) end end
  function tt:NumLines() return #self.lines end
  return tt
end
GameTooltip = NewTooltip("GameTooltip")
ItemRefTooltip = NewTooltip("ItemRefTooltip")
NORMAL_FONT_COLOR = { GetRGB = function() return 1, 0.82, 0 end, r = 1, g = 0.82, b = 0 }
GRAY_FONT_COLOR = { GetRGB = function() return 0.5, 0.5, 0.5 end, r = 0.5, g = 0.5, b = 0.5 }
HIGHLIGHT_FONT_COLOR = NORMAL_FONT_COLOR
RAID_CLASS_COLORS = setmetatable({}, { __index = function(t, k) return { colorStr = "ff" .. string.lower(k):sub(1, 6), r = 1, g = 1, b = 1 } end })

-- Player -------------------------------------------------------------------------
PLAYER = { name = "Alvyre", realm = "", class = "MAGE", faction = "Alliance" }
local api = {}
function api.UnitFullName(u) if u == "player" then return PLAYER.name, PLAYER.realm ~= "" and PLAYER.realm or nil end end
function api.UnitName(u) if u == "player" then return PLAYER.name end end
function api.GetUnitName(u) if u == "player" then return PLAYER.name end end
function api.UnitClass(u) return "Mage", PLAYER.class end
function api.UnitFactionGroup(u) return PLAYER.faction end
function api.UnitGUID(u) return "Player-1-0001" end
function api.UnitIsInMyGuild() return false end
function api.GetNormalizedRealmName() return PLAYER.realm end
function api.GetRealmName() return PLAYER.realm end
function api.IsInInstance() return false end
function api.IsInGuild() return false end
function api.GetNumGuildMembers() return 0 end
function api.BNGetNumFriends() return 0, 0 end
function api.GetAutoCompleteRealms() return {} end
function api.GetLocale() return "frFR" end
function api.GetCursorInfo() return CURSOR_KIND, CURSOR_ITEM end
function api.ClearCursor() CURSOR_KIND, CURSOR_ITEM = nil, nil end
function api.IsAltKeyDown() return MOD.alt end
function api.IsShiftKeyDown() return MOD.shift end
function api.IsControlKeyDown() return MOD.ctrl end
function api.IsModifiedClick() return false end
function api.GetNumBuybackItems() return 0 end
function api.GetProfessions() return 1 end
function api.GetProfessionInfo(i) return "Tailoring", nil, 150, 300, 0, 0, 197 end
MOD = { alt = false, shift = false, ctrl = false }
wrap(api, "")
for k, v in pairs(api) do _G[k] = v end

-- Items --------------------------------------------------------------------------
local WORDS = { "Linen", "Wool", "Silk", "Copper", "Iron", "Bar", "Cloth", "Thread", "Dust", "Essence", "Leather", "Hide", "Vial", "Herb", "Root", "Ore" }
ITEM_STATE = {} -- id -> "loading" | "placeholder" | nil (known)
function ItemName(id)
  local st = ITEM_STATE[id]
  if st == "loading" then return nil end
  if st == "placeholder" then return string.format("item:%d", id) end
  return string.format("%s %s %d", WORDS[id % 16 + 1], WORDS[math.floor(id / 16) % 16 + 1], id % 97)
end
BAGS = {} -- bag -> slot -> { id, count, bound }
local item = {}
function item.GetItemInfo(id)
  local name = ItemName(id)
  if not name then return nil end
  return name, string.format("|cff1eff00|Hitem:%d::::|h[%s]|h|r", id, name), 2, 10, 1, "Trade Goods", "Cloth", 200, "", 134400
end
function item.GetItemNameByID(id) return ItemName(id) end
function item.GetItemIconByID(id) return 100000 + id end
function item.RequestLoadItemDataByID(id) end
function item.GetItemCount(id, bank)
  local n = 0
  for _, slots in pairs(BAGS) do for _, s in pairs(slots) do if s.id == id then n = n + s.count end end end
  return n + (bank and 1 or 0)
end
function item.DoesItemExist() return true end
function item.GetItemID(loc) return loc and loc.id end
function item.IsBound(loc) count("C_Item.IsBound"); local s = BAGS[loc.bag] and BAGS[loc.bag][loc.slot]; return s and s.bound or false end
C_Item = wrap(item, "C_Item.")
ItemLocation = { CreateFromBagAndSlot = function(self, bag, slot) count("ItemLocation.Create"); return { bag = bag, slot = slot } end }
local cont = {}
function cont.GetContainerNumSlots(bag) return BAGS[bag] and 20 or 0 end
function cont.GetContainerItemID(bag, slot) local s = BAGS[bag] and BAGS[bag][slot]; return s and s.id end
function cont.GetContainerItemInfo(bag, slot)
  local s = BAGS[bag] and BAGS[bag][slot]
  if not s then return nil end
  return { itemID = s.id, stackCount = s.count, isBound = s.bound or false,
    hyperlink = select(2, C_Item.GetItemInfo(s.id)), iconFileID = 1 }
end
function cont.UseContainerItem() end
C_Container = wrap(cont, "C_Container.")
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 4
NUM_CONTAINER_FRAMES = 13

-- Bag frame: combined bags with one button per slot.
ContainerFrameCombinedBags = NewWidget("Frame", UIParent)
local bagButtons = {}
for bag = 0, 4 do for slot = 1, 20 do
  local b = NewWidget("Button", ContainerFrameCombinedBags)
  function b:GetBagID() return bag end
  function b:GetID() return slot end
  table.insert(bagButtons, b)
end end
function ContainerFrameCombinedBags:EnumerateValidItems()
  local i = 0
  return function() i = i + 1; if bagButtons[i] then return i, bagButtons[i] end end
end
function ContainerFrameCombinedBags:UpdateItems() end
BAG_BUTTONS = bagButtons

-- Spells, skills, misc -------------------------------------------------------
C_Spell = wrap({ GetSpellName = function(id) return string.format("Spell %d", id) end,
  GetSpellLink = function(id) return string.format("|Hspell:%d|h[Spell %d]|h", id, id) end }, "C_Spell.")
C_SkillInfo = wrap({ GetNumSkillLines = function() return #SKILLS end,
  GetSkillLineInfo = function(i) return SKILLS[i] end }, "C_SkillInfo.")
SKILLS = { { skillID = 197, rank = 150, isHeader = false, name = "Tailoring" }, { skillID = 333, rank = 120, isHeader = false, name = "Enchanting" } }
C_TradeSkillUI = { GetTradeSkillDisplayName = function(id) return string.format("Prof%d", id) end }
C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end, SendAddonMessage = function(...) count("SendAddonMessage") end }
C_FriendList = { GetNumFriends = function() return 0 end, GetFriendInfoByIndex = function() return nil end, GetFriendInfo = function() end }
C_BattleNet = { GetFriendAccountInfo = function() end, GetFriendNumGameAccounts = function() return 0 end }
C_GuildInfo = { GuildRoster = function() end }
C_AddOns = { GetAddOnMetadata = function(_, k) if k == "Version" then return "0.3.8" end end }
C_Map = { GetAreaInfo = function(id) return string.format("Zone%d", id) end }
C_QuestLog = { GetTitleForQuestID = function(id) return string.format("Quest%d", id) end, RequestLoadQuestByID = function() end }
C_Reputation = { GetFactionDataByID = function(id) return { name = string.format("Faction%d", id) } end }
GetAddOnMetadata = C_AddOns.GetAddOnMetadata
Settings = Stub
SettingsPanel = NewWidget("Frame", UIParent)
StaticPopupDialogs = {}
STATICPOPUP_NUMDIALOGS = 4
function StaticPopup_Show() end
function StaticPopup_Hide() end
function ChatEdit_InsertLink() return false end
function PlaySound() end
function GetCoinTextureString(c) return tostring(c) end
function GetCoinText(c) return tostring(c) end
SOUNDKIT = Stub
WOW_PROJECT_ID = 1
BNET_CLIENT_WOW = "WoW"
STANDARD_TEXT_FONT = "font"
SlashCmdList = {}
function issecretvalue() return false end
function issecrettable() return false end
-- String helpers WoW adds to the global table.
strlower, strupper, strfind, strsub, strlen, format = string.lower, string.upper, string.find, string.sub, string.len, string.format
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
strsplit = function(sep, s) local out = {} for p in string.gmatch(s, "([^" .. sep .. "]+)") do out[#out + 1] = p end return unpack(out) end
tinsert, tremove, wipe = table.insert, table.remove, function(t) for k in pairs(t) do t[k] = nil end return t end
function Mixin(o, ...) for _, m in ipairs({ ... }) do for k, v in pairs(m) do o[k] = v end end return o end
function CreateFromMixins(...) return Mixin({}, ...) end
BackdropTemplateMixin = {}
function print(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end table.insert(PRINTED, table.concat(t, " ")) end
PRINTED = {}
UISpecialFrames = {}
function Ambiguate(n) return n end
local WidgetMethods = getmetatable(UIParent).__index
local W = {}
function Widget_Add(name, fn) end
