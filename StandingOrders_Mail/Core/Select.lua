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
  return levels ~= nil and ((levels.MAIL ~= nil and level == levels.MAIL) or Select.IsDisenchant(level, levels))
end

-- Marked Disenchant in Custodian (1.2.0 and later; nil before): gear to disenchant. It mails like Mail, to
-- the enchanter's route or the bank, except from a character that has Enchanting, which keeps it to disenchant
-- itself (it can still mail it by hand).
function Select.IsDisenchant(level, levels)
  return levels ~= nil and levels.DISENCHANT ~= nil and level == levels.DISENCHANT
end
function Select.KeepToDisenchant(level, levels, isEnchanter)
  return isEnchanter and Select.IsDisenchant(level, levels) or false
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

-- The minimum stack: an item goes only when you hold at least `pct` percent of a full stack of it, counting
-- every stack of it in your bags (12 Linen Cloth of a 20 stack is 60%). Items that don't stack always go;
-- so does everything when `pct` is 0 or the stack size isn't known. The default is 50.
Select.MIN_STACK_DEFAULT = 50
function Select.MinStack(saved)
  local n = tonumber(saved)
  if not n then return Select.MIN_STACK_DEFAULT end
  return math.max(0, math.min(100, math.floor(n + 0.5)))
end
function Select.FullEnough(total, maxStack, pct)
  if not (maxStack and maxStack > 1) or not pct or pct <= 0 then return true end
  return (total or 0) * 100 >= pct * maxStack
end
