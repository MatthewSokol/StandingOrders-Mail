-- Core/Select: which bag items get mailed, with no WoW API calls (tested in Tests/Core/select_spec.lua).

local _, ns = ...
ns = ns or _G.ns -- Mechanic's sandbox loads this file with require(), which passes no addon table
local Select = {}
ns.Select = Select

-- Modes: "marked" sends only Custodian Mail items; "all" sends everything that isn't soulbound.
Select.MODES = { "marked", "all" }

function Select.Mode(saved) return saved == "all" and "all" or "marked" end

-- Should this item be mailed?
--   mode    "marked" or "all"
--   item    { itemID = n, isBound = bool }
--   level   the item's Custodian level, or nil without Custodian
--   levels  StandingOrdersCustodian.LEVELS ({ MAIL = 1.5, CONFIRM = 3, ... }), or nil without Custodian
--   held    true when VendorFlip is holding the item (to post on the AH or to disenchant)
-- Soulbound items can't be mailed. Nothing Custodian protects (Confirm and up) is ever sent.
function Select.Wants(mode, item, level, levels, held)
  if not (item and item.itemID) or item.isBound then return false end
  if mode == "all" then
    if level and levels and levels.CONFIRM and level >= levels.CONFIRM then return false end
    return not held
  end
  return levels ~= nil and levels.MAIL ~= nil and level == levels.MAIL
end

-- Letters needed for `stacks` items, `perLetter` to a letter.
function Select.Letters(stacks, perLetter)
  if stacks <= 0 then return 0 end
  return math.ceil(stacks / (perLetter or 12))
end

-- Can this item be mailed at all, whatever the mode? Routes use this: a routed item is sent even when it
-- isn't marked Mail, but never when it's soulbound, protected (Confirm and up) or held by VendorFlip.
function Select.Mailable(item, level, levels, held)
  if not (item and item.itemID) or item.isBound or held then return false end
  return not (level and levels and levels.CONFIRM and level >= levels.CONFIRM)
end
