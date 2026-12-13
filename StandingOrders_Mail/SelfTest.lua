-- In-game self-tests: what only a live client can show (Forever's names, the mail API, Custodian). Run at
-- login into the test journal (StandingOrders_Mail.lua) and, when it's installed, from Mechanic's Tests tab.

local _, ns = ...
-- In-game tests: things only a live client can show (Forever's names, the mail API, Custodian).

local function Detail(label, value, ok, warn)
  return { label = label, value = tostring(value), status = ok and "pass" or (warn and "warn" or "fail") }
end

local TESTS = {
  { id = "loaded", name = "Loaded and set up", category = "Setup", type = "auto",
    description = "SavedVariables loaded, this character remembered, mailbox button built." },
  { id = "names", name = "Forever full names", category = "Names", type = "auto",
    description = "This character's name includes its surname, so alts get mailed by full name." },
  { id = "mailapi", name = "Mail API present", category = "Mail", type = "auto",
    description = "The mail functions it sends with exist on this client." },
  { id = "custodian", name = "Standing Orders: Custodian integration", category = "Setup", type = "auto",
    description = "Standing Orders: Custodian is loaded and has the Mail level (needed to send marked items)." },
  { id = "destination", name = "Destination", category = "Mail", type = "auto",
    description = "A destination is set for this realm and faction, and it isn't this character." },
  { id = "chatlog", name = "Chat logging", category = "Setup", type = "auto",
    description = "The chat-logging level is off, basic or verbose; without a saved choice it's off on every build, and a saved choice is kept." },
  { id = "demoguard", name = "Demo sends nothing", category = "Demo", type = "auto",
    description = "With the demo on, Mail marked, Mail all, Send PO and the autopilot are each refused by the one demo guard." },
  { id = "demotips", name = "Demo tooltips hold no real item", category = "Demo", type = "auto",
    description = "With the demo on, an item's tooltip is built by hand, so no other addon adds your real data to it." },
  { id = "whatsnew", name = "What's new highlights", category = "Setup", type = "auto",
    description = "The What's new table: versions newest first, each X.Y.Z, no line over 90 characters, none newer than this build." },
}

local function WhatsNewTable()
  local details, ok, prev = {}, true, nil
  local running = ns.RunningVersion()
  for i, e in ipairs(ns.WhatsNew or {}) do
    local valid = type(e.v) == "string" and e.v:match("^%d+%.%d+%.%d+$") ~= nil
    local order = i == 1 or ns.VersionNewer(prev, e.v)
    local short = true
    for _, line in ipairs(e) do if #line > 90 then short = false end end
    local fine = valid and order and short and #e > 0 and (i > 1 or not ns.VersionNewer(e.v, running))
    ok = ok and fine
    details[#details + 1] = Detail(tostring(e.v), fine and (#e .. " lines") or "bad entry", fine)
    prev = e.v
  end
  ok = ok and #(ns.WhatsNew or {}) > 0
  return { passed = ok, message = ok and ("Highlights up to " .. tostring(ns.WhatsNew[1].v)) or "The What's new table has a bad entry", details = details }
end

-- The demo guard (ns.DemoBlocked): turns the demo flag on quietly and calls every way to send. Each must be
-- refused before it does anything. Never run at an open mailbox, where a missing guard would really send.
local function DemoGuard()
  if ns.M and ns.M.MailOpen() then return { passed = true, message = "Skipped: close the mailbox to run it" } end
  local was, wasQuiet, before = ns.demo, ns.demoQuiet, ns.demoRefused or 0
  ns.demo, ns.demoQuiet = true, true
  local details, ok = {}, true
  local calls = {
    { "Mail marked", function() ns.MA:Send(false, "marked") end },
    { "Mail all", function() ns.MA:Send(false, "all") end },
    { "autopilot", function() ns.MA:Send(true, "all") end },
    { "Send PO", function() if ns.PO then ns.PO.Send(nil, false) else ns.DemoBlocked(true) end end },
    { "Send PO autopilot", function() if ns.PO then ns.PO.Send(nil, true) else ns.DemoBlocked(true) end end },
  }
  for _, c in ipairs(calls) do
    local n = ns.demoRefused or 0
    local fine = pcall(c[2])
    local refused = fine and (ns.demoRefused or 0) == n + 1
    ok = ok and refused
    details[#details + 1] = Detail(c[1], refused and "refused" or "NOT refused", refused)
  end
  ns.demo, ns.demoQuiet, ns.demoRefused = was, wasQuiet, before
  return { passed = ok, message = ok and "Every send refused in the demo" or "A send got past the demo guard", details = details }
end

-- Demo tooltips (ns.ItemTip): in the demo the tooltip is built by hand, so GameTooltip holds no item that
-- other addons could add your counts or characters to. Shown and hidden at once, off the mouse.
local function DemoTips()
  if not ns.ItemTip then return { passed = false, message = "No item tooltip helper" } end
  local was = ns.demo
  ns.demo = true
  local fine = pcall(ns.ItemTip, UIParent, 3928)
  local _, link = GameTooltip:GetItem()
  local first = _G.GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText()
  GameTooltip:Hide()
  ns.demo = was
  local ok = fine and link == nil
  return { passed = ok, message = ok and "No real item in demo tooltips" or "A demo tooltip holds a real item",
    details = { Detail("built", fine, fine), Detail("item in tooltip", link or "none", link == nil), Detail("first line", first or "?", true) } }
end

local function Result(id)
  local s = ns.Snapshot and ns.Snapshot() or {}
  if id == "demoguard" then return DemoGuard() end
  if id == "whatsnew" then return WhatsNewTable() end
  if id == "demotips" then return DemoTips() end
  if id == "loaded" then
    local ok = s.loaded and s.me ~= nil and s.button
    return { passed = ok and true or false, message = ok and "Ready" or "Not set up",
      details = { Detail("SavedVariables", s.loaded, s.loaded), Detail("character", s.me, s.me ~= nil),
        Detail("mailbox button", s.button, s.button) } }
  elseif id == "names" then
    local full = s.me and s.me:find(" ", 1, true) ~= nil
    local ok = (not s.surnames) or full
    return { passed = ok, message = s.surnames and (full and "Full name in use" or "Surname missing") or "This client has no surnames",
      details = { Detail("surnames on this client", s.surnames, true), Detail("this character", s.me, ok) } }
  elseif id == "mailapi" then
    local fns = { "SendMail", "ClickSendMailItemButton", "GetSendMailItem", "GetSendMailPrice", "ClearSendMail" }
    local details, ok = {}, true
    for _, name in ipairs(fns) do
      local has = type(_G[name]) == "function"
      ok = ok and has
      details[#details + 1] = Detail(name, has and "present" or "missing", has)
    end
    return { passed = ok, message = ok and "All present" or "Missing functions", details = details }
  elseif id == "custodian" then
    return { passed = true, message = s.custodian and (s.mailLevel and "Custodian with Mail level" or "Custodian without Mail level") or "No Standing Orders: Custodian: only mode 'all' works",
      details = { Detail("Custodian", s.custodian and "loaded" or "not loaded", s.custodian, true),
        Detail("Mail level", s.mailLevel or "none", s.mailLevel ~= nil, true), Detail("mode", s.mode, true) } }
  elseif id == "chatlog" then
    local CL, v, flag = ns.ChatLog, s.version, s.devFlag
    local valid = CL ~= nil and CL.LEVELS[s.chatLog] ~= nil
    local default = CL and CL.Level(nil)
    -- Off without a choice on every build; the one-time upgrade saves basic only for an older dev install, never over a choice.
    local up1, up2, up3 = { chatLog = "verbose" }, {}, {}
    local upgraded = CL and CL.Upgrade(up1, true, false) == false and up1.chatLog == "verbose"
      and CL.Upgrade(up2, true, false) == true and up2.chatLog == "basic" and CL.Upgrade(up2, true, false) == false
      and CL.Upgrade(up3, true, true) == false and up3.chatLog == nil
    local ok = valid and (s.chatLogSaved or s.chatLog == "off") and CL.Level(nil) == "off" and CL.Level("basic") == "basic" and upgraded
      -- Dev builds (wow-mod-dev 1.9.1, 1.9.2): the unfilled token, a bare hash, a candidate, and the X-Dev-Build line.
      and CL.IsDevBuild("@project-version@") == true and CL.IsDevBuild("5dec565") == true
      and CL.IsDevBuild("candidate/v1.2.0") == true and CL.IsDevBuild("1.2.0", "1") == true
    return { passed = ok and true or false, message = ok and ("Chat logging: " .. tostring(s.chatLog)) or "Chat logging level is wrong",
      details = { Detail("level", s.chatLog, valid), Detail("saved choice", s.chatLogSaved, true),
        Detail("build", v and (CL and CL.IsDevBuild(v, flag) and "dev" or "release") or "?", true), Detail("default", default, default == "off") } }
  elseif id == "destination" then
    local ok = s.dest ~= nil and not s.destIsMe
    return { passed = ok, message = s.dest and (s.destIsMe and "This character is the destination" or "Set") or "Not set",
      details = { Detail("destination", s.dest or "none", s.dest ~= nil, true),
        Detail("one of your characters", s.destIsAlt, s.destIsAlt, true),
        Detail("known alts here", s.alts, s.alts > 0, true), Detail("stacks to send", s.stacks, true) } }
  end
  return { passed = false, message = "Unknown test ID" }
end

local function Run(id)
  local start = debugprofilestop and debugprofilestop() or 0
  local ok, result = pcall(Result, id)
  if not ok then result = { passed = false, message = "Error: " .. tostring(result) } end
  result.id = id
  if debugprofilestop then result.duration = (debugprofilestop() - start) / 1000 end
  return result
end


-- Runs every test. Returns allPassed (destination may only warn: it's unset on a fresh install and
-- on the bank character), passed, total, and the results by id.
local function RunAll()
  local passed, results = 0, {}
  for _, t in ipairs(TESTS) do
    local r = Run(t.id)
    results[t.id] = r
    if r.passed then passed = passed + 1 end
  end
  local all = true
  for id, r in pairs(results) do
    if not r.passed and id ~= "destination" then all = false end
  end
  return all, passed, #TESTS, results
end

ns.SelfTest = { TESTS = TESTS, Run = Run, RunAll = RunAll }
