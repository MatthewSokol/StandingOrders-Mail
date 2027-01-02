-- LagLens reports (optional): what Mail does, so a lag snapshot can show whether Mail was busy.
-- LagLens (its API.md) records hitches; with it installed, Mail counts its bag scans, window refreshes and
-- letters, marks when a send starts and ends, and says at each snapshot whether the mailbox is open and a
-- send is running. Without LagLens (or with an older one) every helper does nothing. Never a name, a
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
