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
local STRANGER = "Sample Stranger" -- not one of the demo's characters: the warning step sends to them
-- This character, renamed for the demo (ns.UseMe): every window that says "this character" shows this name.
local ME = "Ellie Thornbury"
local realMe -- your real name, put back when the demo stops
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
    [ME] = mine,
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
  realMe = ns.UseMe(ME)
  ns.DemoItems, swappedOut = Demo.Items, true
  ns.M.Refresh()
  return true
end

-- quiet: no chat line (the caller says why). why: "mailbox" when a mailbox opened.
function Demo.Stop(quiet, why)
  if not ns.demo then return end
  ns.UseDB(real)
  if realMe then ns.UseMe(realMe); realMe = nil end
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

---------------------------------------------------------------------------------------------------
-- The tour: one step per feature, in the README's order. Each step opens the window it shows; the tour
-- panel sits beside that window's right edge (top center when there's none), and its lines repeat in chat.

local panel
local step = 0
local MA = ns.MA

local function Only(keep)
  for _, name in ipairs(WINDOWS) do
    local f = _G[name]
    if f and f:IsShown() and not keep[name] then f:Hide() end
  end
end
local function Bar(on)
  ns.demoBar = on or nil
  if ns.PlaceHolder then ns.PlaceHolder() end
end
-- Where the demo sends: the bank, or for the warning step someone who isn't one of your characters.
local function SendTo(name)
  local db, _, realm, faction = ns.DB(), ns.M.Me()
  if db and db.dest and realm then db.dest[realm .. "|" .. (faction or "?")] = { name = name } end
end
local function Settings(also, to)
  Bar(false)
  if to then SendTo(to) end
  Only({ StandingOrdersMailSettingsFrame = true, [also or ""] = true })
  MA:ShowSettings()
end

local STEPS = {
  { key = "buttons", title = "One click at the mailbox", frame = "StandingOrdersMailBar",
    run = function() Only({}); Bar(true) end, lines = {
    "These buttons sit under the mailbox. Mail marked sends what you marked Mail in Standing Orders: Custodian (it shows when Custodian is installed); Mail all sends everything unbound you haven't decided otherwise about.",
    "At a real mailbox they send letter after letter, 12 items each, checking postage first. In the demo, a click sends nothing.",
    "The numbers are stacks to send (here from made-up bags). The gear opens the settings." } },
  { key = "protect", title = "Nothing protected leaves", frame = "StandingOrdersMailSettingsFrame",
    run = function() Settings() end, lines = {
    "Items Standing Orders protects (Confirm, Locked, Always on me) and Junk, which is for selling here, never go, with either button. Soulbound items can't be mailed.",
    "The minimum stack slider keeps small stacks in your bags until you hold enough of a stack." } },
  { key = "alts", title = "Your alts in a dropdown", frame = "StandingOrdersMailCharsFrame",
    run = function() Settings("StandingOrdersMailCharsFrame"); MA:ShowChars() end, lines = {
    "Send to: pick your bank alt from a dropdown of your characters on this ruleset and faction (here Demo Bank). Guild members and typed names work too, with a warning.",
    "Characters... lists every character Mail knows. Each one is added when it logs in with Mail enabled." } },
  { key = "warning", title = "A warning for other names", frame = "StandingOrdersMailSettingsFrame",
    run = function() Settings(nil, STRANGER) end, lines = {
    "Type a name that isn't one of your characters (here Sample Stranger) and Mail asks first, then keeps this orange warning in view.",
    "What you mail to someone else is theirs: you can't take it back." } },
  { key = "routes", title = "Routes to the point of use", frame = "StandingOrdersMailRoutesFrame",
    run = function() Settings("StandingOrdersMailRoutesFrame"); MA:ShowRoutes() end, lines = {
    "Routes send items where they're used: lockboxes and Superior Healing Potions to Demo Rogue, metal and Runecloth to Sample Smith.",
    "Sample Tailor is levelling Tailoring, so the cloth its orange and yellow recipes still need goes to it.",
    "Through the bank (the default): every alt mails the bank, which forwards. Direct: straight to their character." } },
  { key = "autopilot", title = "Optional autopilot", frame = "StandingOrdersMailSettingsFrame",
    run = function() Settings() end, lines = {
    "Autopilot: off, Mail marked or Mail all, a second after you open a mailbox. Off by default, and paused during the demo.",
    "Mail all empties your bags of everything unbound that isn't Junk or protected, so mark what you keep Locked first." } },
  { key = "po", title = "Send PO for crafters", frame = "StandingOrdersMailIntegrationsFrame",
    run = function() Settings("StandingOrdersMailIntegrationsFrame"); MA:ShowIntegrations() end, lines = {
    "With Standing Orders: Professional, Send PO mails every crafter exactly the materials their crafting list still needs: yours, your guild's and your friends'.",
    "This Standing Orders window turns Custodian's marks or Send PO off, sets Send PO's autopilot (your own characters only), and where marked items go among the crafters." } },
  { key = "start", title = "Start for real",
    run = function() Bar(false); Only({}) end, lines = {
    "To start: log into each of your characters once, then open a mailbox and click Mail marked or Mail all. The first time, pick your bank alt.",
    "Click End tour (or /som demo off) to get your own settings back; /som demo replays this tour." } },
}
Demo.STEPS = STEPS

local function Place(s)
  local f = s.frame and _G[s.frame]
  panel:ClearAllPoints()
  if f and f:IsShown() then panel:SetPoint("TOPLEFT", f, "TOPRIGHT", 8, 0) else panel:SetPoint("TOP", UIParent, "TOP", 0, -120) end
end

local function Show(i)
  step = i
  local s = STEPS[i]
  SendTo(BANK) -- every step but the warning sends to the demo's bank
  s.run()
  if panel then
    panel.count:SetText(("%d/%d"):format(i, #STEPS))
    panel.step:SetText(s.title)
    panel.body:SetText(table.concat(s.lines, "\n\n"))
    panel:SetHeight(math.max(140, (panel.body:GetStringHeight() or 0) + 104))
    panel.back:SetEnabled(i > 1)
    panel.next:SetText(i == #STEPS and "Finish" or "Next")
    Place(s)
    panel:SetShown(not ns.demoShots)
  end
  ns.DemoMarks()
  ns.M.Print("|cffffd200Tour %d/%d: %s|r", i, #STEPS, s.title)
  for _, line in ipairs(s.lines) do print("  " .. line) end
end

local function MakePanel()
  panel = CreateFrame("Frame", "StandingOrdersMailTour", UIParent, "BasicFrameTemplateWithInset")
  panel:SetSize(330, 160)
  panel:SetPoint("TOP", UIParent, "TOP", 0, -120)
  panel:SetFrameStrata("DIALOG")
  panel:SetClampedToScreen(true)
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton") -- drag it anywhere; the next step puts it beside its window again
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
  if panel.TitleText then panel.TitleText:SetText("Mail tour") end
  local close = rawget(panel, "CloseButton") -- the template's X ends the tour too
  if type(close) == "table" then close:SetScript("OnClick", function() Demo.Stop() end) end
  panel.step = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  panel.step:SetPoint("TOPLEFT", 14, -32)
  panel.count = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  panel.count:SetPoint("TOPRIGHT", -14, -33)
  panel.body = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  panel.body:SetPoint("TOPLEFT", 14, -52)
  panel.body:SetWidth(302)
  panel.body:SetJustifyH("LEFT")
  local function B(label, x, fn)
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetSize(96, 22)
    b:SetPoint("BOTTOM", x, 12)
    b:SetText(label)
    b:SetScript("OnClick", fn)
    return b
  end
  panel.back = B("Back", -102, function() Demo.Back() end)
  panel.next = B("Next", 0, function() Demo.Next() end)
  panel.done = B("End tour", 102, function() Demo.Stop() end)
end

function Demo.OnStop()
  step = 0
  if panel then panel:Hide() end
end

function Demo.Tour(key)
  local at = 1
  for i, s in ipairs(STEPS) do if s.key == key then at = i end end
  if not ns.demo and not Demo.Start() then return end
  if not panel then MakePanel() end
  Show(at)
end
function Demo.Next()
  if not ns.demo then return ns.M.Print("No tour running: /som demo starts it.") end
  if step >= #STEPS then return Demo.Stop() end
  Show(step + 1)
end
function Demo.Back()
  if not ns.demo then return ns.M.Print("No tour running: /som demo starts it.") end
  Show(math.max(1, step - 1))
end
function Demo.Step() return step end

-- /som demo [next|back|off|list|shots|<step>]
function Demo.Command(rest)
  local word = (rest or ""):lower():match("^(%S*)")
  if word == "" then return Demo.Tour(STEPS[step] and STEPS[step].key or nil) end
  if word == "next" then return Demo.Next() end
  if word == "back" then return Demo.Back() end
  if word == "off" or word == "end" or word == "stop" then
    if not ns.demo then return ns.M.Print("The demo isn't running.") end
    return Demo.Stop()
  end
  if word == "shots" then
    if ns.DemoShots then return ns.DemoShots() end
    return ns.M.Print("Screenshot mode is only in development builds.")
  end
  if word == "list" then
    local keys = {}
    for _, s in ipairs(STEPS) do keys[#keys + 1] = s.key end
    return ns.M.Print("Demo steps: %s. /som demo <name> jumps to one.", table.concat(keys, ", "))
  end
  for _, s in ipairs(STEPS) do if s.key == word then return Demo.Tour(word) end end
  ns.M.Err("No demo step '%s': /som demo list names them.", word)
end
