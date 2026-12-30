-- LagLens reports (optional): what Mail does, so a lag snapshot can show whether Mail was busy.
-- LagLens (its API.md) records hitches; with it installed, Mail counts its bag scans, window refreshes and
-- letters, marks when a send starts and ends, and says at each snapshot whether the mailbox is open and a
-- send is running. A click or letter that takes SLOW ms or more marks its slowest parts. Without LagLens (or with an older one) every helper does nothing. Never a name, a
-- recipient or a letter's text: keys are Mail's own constant words, values are numbers, booleans and modes.

local ADDON, ns = ...

local function LL() return LagLens end -- read at call time: LagLens may load after Mail

-- Work that can cost time, counted where it happens.
function ns.LagCount(key, n)
  local L = LL()
  if L and L.Count then L.Count(ADDON, key, n) end
end
-- Rare moments: a send started or finished.
function ns.LagMark(text)
  local L = LL()
  if L and L.Mark then L.Mark(ADDON, text) end
end
-- State at each snapshot: fn returns a small plain table of what Mail already keeps (no scanning).
function ns.LagProvide(fn)
  local L = LL()
  if L and L.Provide then L.Provide(ADDON, fn) end
end

-- Where a slow click goes: ns.LagTimed(what, fn, ...) runs fn, and each ns.LagLap(part) inside it charges the time
-- since the lap before to that part. Under SLOW ms nothing is reported; from there, one mark with the slowest parts:
-- "slow click 148ms: pickup 90, attach 30". A timed call inside another in the same frame counts as part of it.
local SLOW, MARK_MAX = 20, 60 -- ms; LagLens cuts a mark's text at 60 characters
local lap -- { frame, last, parts } while something is being timed

-- Another addon can restart the profiling clock, so the precise one comes first.
local function Now()
  if GetTimePreciseSec then return GetTimePreciseSec() * 1000 end
  return debugprofilestop and debugprofilestop() or 0
end

function ns.LagLap(part)
  if not lap or lap.frame ~= GetTime() then return end -- a refresh nobody is timing
  local now = Now()
  lap.parts[part] = (lap.parts[part] or 0) + now - lap.last
  lap.last = now
end

local function Report(what, total, parts)
  local list = {}
  for part, ms in pairs(parts) do list[#list + 1] = { part = part, ms = ms } end
  table.sort(list, function(a, b) return a.ms > b.ms end)
  local text = ("slow %s %.0fms"):format(what, total)
  for i, p in ipairs(list) do
    local more = ("%s %s %.0f"):format(i == 1 and ":" or ",", p.part, p.ms)
    if p.ms < 1 or #text + #more > MARK_MAX then break end
    text = text .. more
  end
  ns.LagMark(text)
end

function ns.LagTimed(what, fn, ...)
  -- An error in fn leaves lap behind: it's from another frame by the next click, so it's replaced.
  if not LL() or (lap and lap.frame == GetTime()) then return fn(...) end
  local start = Now()
  lap = { frame = GetTime(), last = start, parts = {} }
  fn(...)
  ns.LagLap("rest")
  local total, parts = Now() - start, lap.parts
  lap = nil
  if total >= SLOW then Report(what, total, parts) end
end
