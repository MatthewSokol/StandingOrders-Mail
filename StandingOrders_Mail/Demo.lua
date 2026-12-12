-- The demo tour (/som demo): made-up characters, routes and bags in the real windows, one step per feature.
-- Started only by the player. While it runs:
--   * the saved data is swapped for an in-memory copy with made-up alts and routes (ns.UseDB), so nothing is saved;
--   * the mailbox buttons count made-up bags (ns.DemoItems), never yours;
--   * ns.DemoBlocked refuses every send (buttons, keys, /som, Send PO), the autopilots pause, and windows say DEMO;
--   * opening a mailbox ends it first (StandingOrders_Mail.lua, MAIL_SHOW), so what you can send is always real.
-- /reload and logging out end it too.

local _, ns = ...
local Demo = {}
ns.Demo = Demo

-- Made-up characters: obviously not real players. Real items are game data.
local BANK, TAILOR, ROGUE, SMITH = "Demo Bank", "Sample Tailor", "Demo Rogue", "Sample Smith"
local LINEN, WOOL, SILK, COPPER, TIN, JUNKBOX, POTION, RUNECLOTH = 2589, 2592, 4306, 2770, 2771, 16885, 3928, 14047

local real, swappedOut = nil, false

local function Copy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = Copy(v) end
  return out
end

-- The demo's saved data: your settings (copied), made-up alts, a bank, routes and a levelling tailor.
local function Build()
  local me, realm, faction = ns.M.Me()
  local key = realm .. "|" .. (faction or "?")
  local now = time()
  local db = Copy(real)
  db.journal = {}
  local mine = Copy(real.chars and real.chars[realm] and real.chars[realm][me] or {})
  mine.faction, mine.full = faction, true
  local function Alt(class, level, t)
    t = t or {}
    t.faction, t.class, t.level, t.seen, t.full = faction, class, level, now - 3600, true
    return t
  end
  db.chars = { [realm] = {
    [me] = mine,
    [BANK] = Alt("PRIEST", 12),
    [TAILOR] = Alt("MAGE", 34, { profs = { Tailoring = 180 }, needs = { Tailoring = { [SILK] = true, [WOOL] = true } }, played = 3 * 86400 }),
    [ROGUE] = Alt("ROGUE", 42),
    [SMITH] = Alt("WARRIOR", 60, { profs = { Blacksmithing = 300, Mining = 300 } }),
  } }
  db.dest = { [key] = { name = BANK } }
  db.routes = { [key] = { cats = { lockbox = ROGUE, metal = SMITH }, items = { [POTION] = ROGUE, [RUNECLOTH] = SMITH } } }
  db.model, db.levelling = { [key] = "hub" }, {}
  db.buttons = { marked = true, all = true }
  return db
end

-- Made-up bags: what the mailbox buttons and the settings window count. Through the bank, everything goes to it.
local MARKED = { { LINEN, 20 }, { WOOL, 20 }, { SILK, 14 }, { JUNKBOX, 1 }, { POTION, 5 } }
local ALL = { { COPPER, 20 }, { TIN, 12 }, { RUNECLOTH, 20 }, { LINEN, 8 } }
function Demo.Items(mode)
  local out = {}
  local function Add(list)
    for _, it in ipairs(list) do out[#out + 1] = { bag = 0, slot = #out + 1, id = it[1], count = it[2], to = BANK } end
  end
  Add(MARKED)
  if mode == "all" then Add(ALL) end
  return out
end

---------------------------------------------------------------------------------------------------
-- The DEMO marker: above every window of the addon while the demo runs (hidden in screenshot mode).

local FRAMES = { "StandingOrdersMailSettingsFrame", "StandingOrdersMailRoutesFrame", "StandingOrdersMailCharsFrame",
  "StandingOrdersMailIntegrationsFrame", "StandingOrdersMailBar", "StandingOrdersMailPOPanel", "StandingOrdersMailTour" }
local marks = {}
function ns.DemoMarks()
  local on = ns.demo and not ns.demoShots
  for _, name in ipairs(FRAMES) do
    local f = _G[name]
    if f and not marks[name] and on then
      local m = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
      m:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 4, 2)
      m:SetText("|cffff4040DEMO|r")
      marks[name] = m
    end
    if marks[name] then marks[name]:SetShown(on and true or false) end
  end
end

---------------------------------------------------------------------------------------------------
-- Start and stop

local WINDOWS = { "StandingOrdersMailSettingsFrame", "StandingOrdersMailRoutesFrame", "StandingOrdersMailCharsFrame",
  "StandingOrdersMailIntegrationsFrame" }

function Demo.Start()
  if ns.demo then return true end
  if ns.M.MailOpen() then ns.M.Err("Close the mailbox first: the demo never runs where you could send."); return false end
  if ns.M.Sending() or (ns.PO and ns.PO.Sending()) then ns.M.Err("Mail is sending: try the demo when it's done."); return false end
  real = ns.DB()
  if not real then return false end
  ns.demo = true
  ns.UseDB(Build())
  ns.DemoItems, swappedOut = Demo.Items, true
  ns.M.Refresh()
  return true
end

-- quiet: no chat line (the caller says why). why: "mailbox" when a mailbox opened.
function Demo.Stop(quiet, why)
  if not ns.demo then return end
  ns.UseDB(real)
  if swappedOut then ns.DemoItems, swappedOut = nil, false end
  ns.demo, ns.demoShots, ns.demoBar, real = nil, nil, nil, nil
  if Demo.OnStop then Demo.OnStop() end
  for _, name in ipairs(WINDOWS) do if _G[name] then _G[name]:Hide() end end
  GameTooltip:Hide()
  if ns.PlaceHolder then ns.PlaceHolder() end
  ns.DemoMarks()
  ns.M.Refresh()
  if why == "mailbox" then
    ns.M.Print("Demo ended: you opened a mailbox, and that always uses your real bags and settings. /som demo starts the tour again.")
  elseif not quiet then
    ns.M.Print("Demo ended: your own settings are back. /som demo replays the tour.")
  end
end

function Demo.On() return ns.demo == true end
