-- In-game self-tests: what only a live client can show (Forever's names, the mail API, Quartermaster). Run at
-- login into the test journal (StandingOrders_Mail.lua) and, when it's installed, from Mechanic's Tests tab.

local _, ns = ...
-- In-game tests: things only a live client can show (Forever's names, the mail API, Quartermaster).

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
  { id = "quartermaster", name = "Standing Orders: Quartermaster integration", category = "Setup", type = "auto",
    description = "Standing Orders: Quartermaster is loaded and has the Mail level (needed to send marked items)." },
  { id = "destination", name = "Destination", category = "Mail", type = "auto",
    description = "A destination is set for this realm and faction, and it isn't this character." },
}

local function Result(id)
  local s = ns.Snapshot and ns.Snapshot() or {}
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
  elseif id == "quartermaster" then
    return { passed = true, message = s.qm and (s.mailLevel and "Quartermaster with Mail level" or "Quartermaster without Mail level") or "No Standing Orders: Quartermaster: only mode 'all' works",
      details = { Detail("Quartermaster", s.qm and "loaded" or "not loaded", s.qm, true),
        Detail("Mail level", s.mailLevel or "none", s.mailLevel ~= nil, true), Detail("mode", s.mode, true) } }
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
