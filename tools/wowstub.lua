-- Minimal WoW API stubs to load Standing Orders: Mail and drive it (tools/run.js smoke). SCENARIO is set first:
--   custodian    Custodian loaded, no Mechanic
--   nocustodian  neither Custodian nor Mechanic (players without them)
--   mechanic     Custodian and a MechanicLib stub
--   fail         Custodian; the server rejects the letter (MAIL_FAILED)
LOG = {}
local function log(s) LOG[#LOG + 1] = s end

-- Events that exist on Forever (checked against other Forever addons). Registering anything else throws,
-- like the real client, which stops the rest of the file loading.
KNOWN_EVENTS = { ADDON_LOADED = true, PLAYER_LOGIN = true, PLAYER_LEVEL_UP = true, MAIL_SHOW = true,
  MAIL_CLOSED = true, MAIL_FAILED = true, MAIL_SEND_SUCCESS = true, MAIL_SUCCESS = true, BAG_UPDATE_DELAYED = true,
  TRADE_SKILL_SHOW = true, TRADE_SKILL_UPDATE = true, CRAFT_SHOW = true, CRAFT_UPDATE = true,
  TIME_PLAYED_MSG = true, PLAYER_INTERACTION_MANAGER_FRAME_HIDE = true,
  PLAYER_ENTERING_WORLD = true, PLAYER_REGEN_ENABLED = true }

local frames = {}
local function stub(name)
  return setmetatable({ __name = name }, { __index = function(t, k)
    return function(self, ...)
      local a = { ... }
      if k == "CreateTexture" or k == "CreateFontString" then return stub(name .. "." .. k) end
      if k == "GetText" then return rawget(t, "__text") or "" end
      if k == "SetText" then rawset(t, "__text", a[1]); return end
      if k == "IsShown" or k == "IsVisible" then return rawget(t, "__shown") or false end
      if k == "Show" then rawset(t, "__shown", true); local s = rawget(t, "__s_OnShow"); if s then s(t) end return end
      if k == "Hide" then rawset(t, "__shown", false); local s = rawget(t, "__s_OnHide"); if s then s(t) end return end
      if k == "SetShown" then return t[a[1] and "Show" or "Hide"](t) end
      if k == "SetScript" then rawset(t, "__s_" .. a[1], a[2]); return end
      if k == "GetScript" then return rawget(t, "__s_" .. a[1]) end
      if k == "SetAlpha" then rawset(t, "__alpha", a[1]); return end
      if k == "GetAlpha" or k == "GetEffectiveAlpha" then return rawget(t, "__alpha") or 1 end
      if k == "SetChecked" then rawset(t, "__checked", a[1] and true or false); return end
      if k == "GetChecked" then return rawget(t, "__checked") or false end
      if k == "SetEnabled" then rawset(t, "__enabled", a[1] and true or false); return end
      if k == "IsEnabled" then return rawget(t, "__enabled") ~= false end
      if k == "RegisterEvent" then
        if not KNOWN_EVENTS[a[1]] then error("Frame:RegisterEvent(): Attempt to register unknown event \"" .. tostring(a[1]) .. "\"", 2) end
        local ev = rawget(t, "__ev") or {}; ev[a[1]] = true; rawset(t, "__ev", ev); return
      end
      if k == "UnregisterEvent" then local ev = rawget(t, "__ev"); if ev then ev[a[1]] = nil end return end
      if k == "IsEventRegistered" then local ev = rawget(t, "__ev"); return ev and ev[a[1]] or false end
      return nil
    end
  end })
end
STUB = stub

function CreateFrame(kind, name, parent, template)
  local f = stub(name or kind)
  frames[#frames + 1] = f
  if name then _G[name] = f end
  if template == "BasicFrameTemplateWithInset" then rawset(f, "TitleText", stub("TitleText")) end
  if template == "UICheckButtonTemplate" then rawset(f, "Text", stub("Text")) end
  if template == "UIRadioButtonTemplate" then rawset(f, "text", stub("text")) end
  if template == "OptionsSliderTemplate" and name then
    for _, s in ipairs({ "Low", "High", "Text" }) do _G[name .. s] = stub(name .. s) end
    rawset(f, "SetValue", function(self, v) rawset(self, "__value", v); local s = rawget(self, "__s_OnValueChanged"); if s then s(self, v) end end)
    rawset(f, "GetValue", function(self) return rawget(self, "__value") or 0 end)
  end
  return f
end

function FIRE(event, ...)
  for _, f in ipairs(frames) do
    local ev, fn = rawget(f, "__ev"), rawget(f, "__s_OnEvent")
    if ev and ev[event] and fn then
      local ok, err = xpcall(fn, debug.traceback, f, event, ...)
      if not ok then log("ERROR in " .. event .. ": " .. err) end
    end
  end
end

function CALL(label, fn, ...)
  if type(fn) ~= "function" then log("ERROR " .. label .. ": not a function"); return end
  local ok, err = xpcall(fn, debug.traceback, ...)
  log((ok and "ok    " or "ERROR ") .. label .. (ok and "" or (": " .. err)))
end

function CHECK(label, cond, detail)
  log((cond and "ok    " or "FAIL  ") .. label .. ((not cond and detail) and (" (" .. tostring(detail) .. ")") or ""))
end

-- Timers wait in a queue; RUNTIMERS drains it (timers added while draining run too).
-- The clock moves on by each timer's delay as it runs, so waits that count seconds (GetTime) end.
-- FRAMES(n) plays n frames of 1/60 s instead (FRAME counts them): a timer runs in the first frame after it's due, and
-- one set in a frame waits for the next, like the game's.
local timers = {}
CLOCK, FRAME = 1, 0
C_Timer = { After = function(d, f) timers[#timers + 1] = { d = d or 0, at = CLOCK + (d or 0), f = f } end }
local function runTimer(t)
  local ok, err = xpcall(t.f, debug.traceback)
  if not ok then log("ERROR in timer: " .. err) end
end
function RUNTIMERS()
  local n = 0
  while #timers > 0 and n < 500 do
    local t = table.remove(timers, 1)
    n = n + 1
    CLOCK = CLOCK + t.d
    runTimer(t)
  end
end
function FRAMES(n)
  for _ = 1, n do
    FRAME, CLOCK = FRAME + 1, CLOCK + 1 / 60
    local waiting = timers
    timers = {}
    for _, t in ipairs(waiting) do if t.at <= CLOCK then runTimer(t) else timers[#timers + 1] = t end end
  end
end

-- Chat and errors are captured so the smoke script can look at them.
CHAT = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) CHAT[#CHAT + 1] = m end }
UIErrorsFrame = { AddMessage = function(_, m) CHAT[#CHAT + 1] = "UIERROR " .. m end }
print = function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end CHAT[#CHAT + 1] = table.concat(t, " ") end
function CHAT_HAS(pattern)
  for _, m in ipairs(CHAT) do if m:find(pattern) then return true end end
  return false
end

-- Bags: BAGS[bag][slot] = item info. Mail: attachments, the cursor, sent letters.
BAGS = { [0] = {} }
SENT = {}
local attached, cursor = {}, nil
-- Yours on the cursor: CURSOR_ITEM = an item ID, TARGETING = true for a spell waiting for its target. Mail never
-- picks an item up then: the game would swap the two, or cast the spell on it.
local function hold(c)
  if CURSOR_ITEM or TARGETING then log("FAIL  an item picked up with something of yours on the cursor") end
  cursor = c
end
C_Container = {
  GetContainerNumSlots = function(bag) return BAGS[bag] and 20 or 0 end,
  GetContainerItemInfo = function(bag, slot) return BAGS[bag] and BAGS[bag][slot] end,
  PickupContainerItem = function(bag, slot) if SCENARIO == "mechanic" then PRECISE = PRECISE + 0.01 end hold({ bag = bag, slot = slot }) end,
  -- Part of a stack on the cursor: attached as `split` of it, and the stack keeps the rest when the letter goes.
  SplitContainerItem = function(bag, slot, n) hold({ bag = bag, slot = slot, split = n }) end,
}
function ClearCursor() cursor, CURSOR_ITEM = nil, nil end
function SpellIsTargeting() return TARGETING ~= nil end
-- Another addon's items on the Send Mail page: FOREIGN[slot] = itemID. FOREIGN_ON_ATTACH = itemID puts one
-- in slot 12 the next time something is attached (another addon filling the page mid-letter). MAIL_BUSY = n
-- makes C_Mail.IsCommandPending say yes n more times (another addon's mail command in flight).
-- clear: a right-click on an attachment takes it off again. ATTACHES[frame] = how many were put on in it.
FOREIGN, ATTACHES = {}, {}
function ClickSendMailItemButton(i, clear)
  if clear then
    local info = attached[i] and BAGS[attached[i].bag][attached[i].slot]
    if info then info.isLocked = nil end
    attached[i] = nil
    return
  end
  if not cursor then return end
  if GetSendMailItem(i) then log("FAIL  an item put on a place of the letter that was taken") end
  ATTACHES[FRAME] = (ATTACHES[FRAME] or 0) + 1
  if SCENARIO == "mechanic" then PRECISE = PRECISE + 0.0004 end
  local info = BAGS[cursor.bag][cursor.slot]
  if info and not info.isLocked then info.isLocked = true; attached[i] = cursor end
  cursor = nil
  if FOREIGN_ON_ATTACH then FOREIGN[12] = FOREIGN_ON_ATTACH; FOREIGN_ON_ATTACH = nil end
end
function GetSendMailItem(i)
  if FOREIGN[i] then return "Item " .. FOREIGN[i], FOREIGN[i], 0, 1, 2 end
  local a = attached[i]
  local info = a and BAGS[a.bag][a.slot]
  if info then return "Item " .. info.itemID, info.itemID, 0, a.split or info.stackCount or 1, 2 end
end
MAIL_BUSY = 0
C_Mail = { IsCommandPending = function()
  if MAIL_BUSY > 0 then MAIL_BUSY = MAIL_BUSY - 1; return true end
  return false
end }
function GetSendMailPrice() local n = 0 for _ in pairs(attached) do n = n + 1 end return 30 * n end
function ClearSendMail()
  for _, a in pairs(attached) do local info = BAGS[a.bag][a.slot]; if info then info.isLocked = nil end end
  attached = {}
  FOREIGN = {}
end
-- SENT[n] = { to, subject, body, items = { the itemID of each attachment }, counts = { [itemID] = n }, at = CLOCK }.
-- MAIL_REFUSED = true: the server says no, as it does for a full mailbox. "no answer": it says nothing at all.
function SendMail(to, subject, body)
  if MAIL_BUSY > 0 then log("FAIL  a letter sent into another addon's mail command") end
  local items, counts = {}, {}
  for _, a in pairs(attached) do
    local info = BAGS[a.bag][a.slot]
    items[#items + 1] = info.itemID
    counts[info.itemID] = (counts[info.itemID] or 0) + (a.split or info.stackCount or 1)
  end
  SENT[#SENT + 1] = { to = to, subject = subject, body = body, items = items, counts = counts, at = CLOCK }
  if SCENARIO == "fail" or MAIL_REFUSED then
    if MAIL_REFUSED ~= "no answer" then C_Timer.After(0, function() FIRE("MAIL_FAILED") end) end
  else
    for _, a in pairs(attached) do
      local info = BAGS[a.bag][a.slot]
      if a.split and (info.stackCount or 1) > a.split then info.stackCount, info.isLocked = info.stackCount - a.split, nil
      else BAGS[a.bag][a.slot] = nil end
    end
    attached = {}
    -- Like Professional: a letter with its [SOP:] tag counts down that crafter's needs.
    if PROF_NEEDS and subject and subject:find("[SOP:", 1, true) then
      local left = {}
      for id, n in pairs(counts) do left[id] = n end
      for _, list in ipairs({ PROF_NEEDS, PROF_SHARED }) do
        for _, n in ipairs(list) do
          local d = n.to == to and math.min(n.count, left[n.id] or 0) or 0
          n.count, left[n.id] = n.count - d, (left[n.id] or 0) - d
        end
      end
    end
    C_Timer.After(0, function() FIRE("MAIL_SEND_SUCCESS"); FIRE("MAIL_SUCCESS") end)
  end
end
function GetMoney() return 100000 end
ATTACHMENTS_MAX_SEND = 12
NUM_BAG_SLOTS = 4

-- Character: Forever names have surnames.
function UnitName(u) if u == "player" then return "Aldren", "Brightwater" end end
function UnitClass() return "Mage", "MAGE" end
function UnitLevel() return 60 end
function UnitFactionGroup() return "Horde", "Horde" end
function GetRealmName() return "Forever" end
function RegionalUniqueNamesEnabled() return true end
function time() return 1000 end
function GetTime() return CLOCK end
function debugprofilestop() return 0 end
PRECISE = 0 -- the precise clock, in seconds; in the "mechanic" scenario each item picked up takes 10 ms
function GetTimePreciseSec() return PRECISE end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
-- Guild and friends: GUILD = "Guild name" puts this character in a guild; ROSTER = { { name, rank, rankName } };
-- FRIENDS = { "Name Surname" }.
GUILD, ROSTER, FRIENDS = nil, {}, {}
function IsInGuild() return GUILD ~= nil end
function GetGuildInfo(unit) if unit == "player" then return GUILD end end
function GetNumGuildMembers() return #ROSTER end
function GetGuildRosterInfo(i) local r = ROSTER[i]; if r then return r.name, r.rankName or "Member", r.rank or 3, 60 end end
C_FriendList = { GetNumFriends = function() return #FRIENDS end,
  GetFriendInfoByIndex = function(i) return FRIENDS[i] and { name = FRIENDS[i] } end }
-- The Send Mail page's fields, for a letter Mail fills and leaves for you to send.
SendMailNameEditBox, SendMailSubjectEditBox = stub("SendMailNameEditBox"), stub("SendMailSubjectEditBox")
SendMailBodyEditBox = stub("SendMailBodyEditBox")
function Ambiguate(n) return n end
tinsert = table.insert
-- Other addons: INSTALLED[folder] = true has a Title; LOADED[folder] = true is loaded now.
INSTALLED, LOADED = {}, {}
C_AddOns = {
  GetAddOnMetadata = function(name, k)
    if k == "Version" then return "1.0.0" end
    if k == "Title" and INSTALLED[name] then return name end
  end,
  IsAddOnLoaded = function(name) return LOADED[name] == true end,
}
RAID_CLASS_COLORS = { MAGE = { colorStr = "ff3fc7eb" } }
UISpecialFrames = {}
StaticPopupDialogs = {}
POPUPS = {}
function StaticPopup_Show(which, a, b, data) POPUPS[#POPUPS + 1] = { which = which, data = data } end
GameTooltip = stub("GameTooltip")
function GameTooltip_Hide() end
-- The tooltip remembers an item set by ID or link, as the game's GetItem reports it.
function GameTooltip:SetOwner() rawset(self, "__item", nil) end
function GameTooltip:ClearLines() rawset(self, "__item", nil) end
function GameTooltip:SetItemByID(id) rawset(self, "__item", "item:" .. tostring(id)) end
function GameTooltip:SetHyperlink(l) rawset(self, "__item", l) end
function GameTooltip:GetItem() local l = rawget(self, "__item"); if l then return "Item", l end end
UIParent = stub("UIParent")
MailFrame = stub("MailFrame")
SlashCmdList = {}

-- Custodian, when the scenario has it (loaded before Standing Orders: Mail, like ## OptionalDeps).
if SCENARIO ~= "nocustodian" then
  CUS_LEVELS = {}
  StandingOrdersCustodian = {
    LEVELS = { JUNK = 1, DISENCHANT = 1.25, MAIL = 1.5, NORMAL = 2, CONFIRM = 3, LOCK = 4, ONME = 5 },
    GetLevel = function(id) return CUS_LEVELS[id] or 2 end,
  }
end

-- Standing Orders: Professional's API for Send PO, when Custodian is there too: PROF_NEEDS and PROF_SHARED are
-- what GetMailNeeds and GetSharedMailNeeds return, PROF_ENTRIES this character's crafting list (GetEntries).
if SCENARIO ~= "nocustodian" then
  PROF_NEEDS, PROF_SHARED, PROF_ENTRIES = {}, {}, {}
  StandingOrdersProfessional = {
    GetMailNeeds = function() return PROF_NEEDS end,
    GetSharedMailNeeds = function() return PROF_SHARED end,
    GetEntries = function() return PROF_ENTRIES end,
    LetterSubject = function() return "Crafting materials [SOP:t1]", "t1" end,
    HandOffMail = function(_, owner) PROF_HANDOFF = owner end,
  }
end

-- MechanicLib, when the scenario has it.
if SCENARIO == "mechanic" then
  MECH = { registered = {}, logs = {}, Categories = { CORE = "[Core]" } }
  function MECH:Register(name, caps) self.registered[name] = caps end
  function MECH:Log(name, msg) self.logs[#self.logs + 1] = msg end
  function LibStub(name, silent) if name == "MechanicLib-1.0" then return MECH end end
end

-- Each addon file runs with ("StandingOrders_Mail", the shared addon table), like WoW does.
NS = {}
function LOADFILE(src, name)
  local chunk, err = load(src, "@" .. name)
  if not chunk then log("ERROR loading " .. name .. ": " .. err); return end
  local ok, e = xpcall(chunk, debug.traceback, "StandingOrders_Mail", NS)
  if not ok then log("ERROR running " .. name .. ": " .. e) end
end

-- Item kinds for routing: ITEM_CLASS[id] = { classID, subclassID } (GetItemInfoInstant's 6th and 7th values).
ITEM_CLASS = { [4632] = { 15, 0 }, [4634] = { 15, 0 }, [14256] = { 7, 5 } }
C_Item = { GetItemInfoInstant = function(id)
  local c = ITEM_CLASS[id]
  if c then return id, nil, nil, nil, nil, c[1], c[2] end
end }
-- Stack sizes for the minimum stack: MAX_STACK[id] = n (unset: unknown, so the item always goes).
MAX_STACK = {}
-- Like Forever: GetItemMaxStackSize wants an ItemLocation and errors on an item ID; the ID form is ...ByID.
C_Item.GetItemMaxStackSize = function(loc) if type(loc) ~= "table" then error("Usage: local stackSize = C_Item.GetItemMaxStackSize(itemLocation)", 2) end end
C_Item.GetItemMaxStackSizeByID = function(id) return MAX_STACK[id] end

-- The cursor, for the routes window's item slot: set CURSOR_ITEM to an item ID.
function GetCursorInfo() if CURSOR_ITEM then return "item", CURSOR_ITEM end end

-- The profession window: TRADE_SKILLS = { line = { name, rank, max }, { name, kind, { reagent IDs } }... }.
TRADE_SKILLS = { line = { "Tailoring", 120, 150 },
  { "Woolen Boots", "optimal", { 2592 } }, { "Gray Woolen Shirt", "medium", { 2592, 2321 } }, { "Linen Bag", "trivial", { 2589 } } }
function GetNumTradeSkills() return #TRADE_SKILLS end
function GetTradeSkillLine() return TRADE_SKILLS.line[1], TRADE_SKILLS.line[2], TRADE_SKILLS.line[3] end
function GetTradeSkillInfo(i) local r = TRADE_SKILLS[i]; if r then return r[1], r[2] end end
function GetTradeSkillNumReagents(i) return #TRADE_SKILLS[i][3] end
function GetTradeSkillReagentItemLink(i, r) return "|cffffffff|Hitem:" .. TRADE_SKILLS[i][3][r] .. "::::::::60:::::|h[x]|h|r" end

-- /played: the default chat frame prints it; RequestTimePlayed answers with TIME_PLAYED_MSG (total, this level).
NUM_CHAT_WINDOWS = 1
PLAYED = { total = 3 * 86400, level = 3600 }
ChatFrame1 = CreateFrame("Frame", "ChatFrame1")
ChatFrame1:RegisterEvent("TIME_PLAYED_MSG")
PLAYED_ASKED = 0
function RequestTimePlayed()
  PLAYED_ASKED = PLAYED_ASKED + 1
  C_Timer.After(0, function()
    CHATFRAME_GOT_PLAYED = ChatFrame1:IsEventRegistered("TIME_PLAYED_MSG")
    FIRE("TIME_PLAYED_MSG", PLAYED.total, PLAYED.level)
  end)
end

-- LagLens (optional, its API): present in the "mechanic" scenario only, recording what Mail reports.
LAGLENS = { counts = {}, marks = {}, providers = {} }
if SCENARIO == "mechanic" then
  LagLens = {
    Count = function(addon, key, n) LAGLENS.counts[addon .. ":" .. key] = (LAGLENS.counts[addon .. ":" .. key] or 0) + (n or 1) end,
    Mark = function(addon, text) table.insert(LAGLENS.marks, addon .. ":" .. text) end,
    Provide = function(addon, fn) LAGLENS.providers[addon] = fn end,
  }
end

-- Item tooltips as data: CONJURED[id] items carry the game's "Conjured Item" line.
ITEM_CONJURED, CONJURED = "Conjured Item", {}
C_TooltipInfo = { GetBagItem = function(bag, slot)
  local info = BAGS[bag] and BAGS[bag][slot]
  if not info then return nil end
  return { lines = { { leftText = "Item" }, { leftText = CONJURED[info.itemID] and ITEM_CONJURED or "Trade Goods" } } }
end }
