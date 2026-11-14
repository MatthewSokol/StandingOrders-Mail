-- Optional integration with Mechanic (github.com/Falkicon/Mechanic), the addon developer hub. Players
-- don't have it, so nothing here is required: without MechanicLib this file only keeps a small debug
-- buffer. With it, Standing Orders: Mail registers its version, debug buffer and in-game tests, which show in
-- Mechanic's Console and Tests tabs and in `mech addon.output`.

local ADDON, ns = ...

local BUFFER_MAX = 300
local buffer = {}

local function Lib() return LibStub and LibStub("MechanicLib-1.0", true) end

-- Called by StandingOrders_Mail's Debug(): keeps the line for Mechanic's console.
function ns.Log(msg)
  buffer[#buffer + 1] = { msg = msg, time = GetTime() }
  if #buffer > BUFFER_MAX then table.remove(buffer, 1) end
  local ML = Lib()
  if ML and ML.Log then ML:Log(ADDON, msg, ML.Categories and ML.Categories.CORE) end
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
      getAll = function() return ns.SelfTest.TESTS end,
      getCategories = function() return { "Setup", "Names", "Mail" } end,
      run = ns.SelfTest.Run,
      getResult = ns.SelfTest.Run,
    },
  })
end)
