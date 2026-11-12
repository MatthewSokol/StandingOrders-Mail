-- Optional integration with Mechanic (github.com/Falkicon/Mechanic), the addon developer hub. Players
-- don't have it, so nothing here is required: without MechanicLib this file only keeps a small debug
-- buffer. With it, MailAll registers its version, debug buffer and in-game tests, which show in
-- Mechanic's Console and Tests tabs and in `mech addon.output`.

local ADDON, ns = ...

local BUFFER_MAX = 300
local buffer = {}

local function Lib() return LibStub and LibStub("MechanicLib-1.0", true) end

-- Called by MailAll's Debug(): keeps the line for Mechanic's console.
function ns.Log(msg)
  buffer[#buffer + 1] = { msg = msg, time = GetTime() }
  if #buffer > BUFFER_MAX then table.remove(buffer, 1) end
  local ML = Lib()
  if ML and ML.Log then ML:Log(ADDON, msg, ML.Categories and ML.Categories.CORE) end
end

---------------------------------------------------------------------------------------------------
-- In-game tests: things only a live client can show (Forever's names, the mail API, Faves).

local function Detail(label, value, ok, warn)
  return { label = label, value = tostring(value), status = ok and "pass" or (warn and "warn" or "fail") }
end

local TESTS = {
  { id = "loaded", name = "Loaded and set up", category = "Setup", type = "auto",
    description = "SavedVariables loaded, this character remembered, mailbox button built." },
  { id = "names", name = "Forever full names", category = "Names", type = "auto",
    description = "This character's name includes its surname, so alts get mailed by full name." },
  { id = "mailapi", name = "Mail API present", category = "Mail", type = "auto",
    description = "The functions MailAll sends with exist on this client." },
  { id = "faves", name = "Faves integration", category = "Setup", type = "auto",
    description = "Faves is loaded and has the Mail level (needed for Faves mode)." },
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
  elseif id == "faves" then
    return { passed = true, message = s.faves and (s.mailLevel and "Faves with Mail level" or "Faves without Mail level") or "No Faves: only mode 'all' works",
      details = { Detail("Faves", s.faves and "loaded" or "not loaded", s.faves, true),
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

---------------------------------------------------------------------------------------------------

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
  local ML = Lib()
  if not (ML and ML.Register) then return end
  local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  ML:Register(ADDON, {
    version = getMeta and getMeta(ADDON, "Version") or "?",
    getDebugBuffer = function() return buffer end,
    clearDebugBuffer = function() wipe(buffer) end,
    tests = {
      getAll = function() return TESTS end,
      getCategories = function() return { "Setup", "Names", "Mail" } end,
      run = Run,
      getResult = Run,
    },
  })
end)
