-- Core/Select: which bag items get mailed, with no WoW API calls (tested in Tests/Core/select_spec.lua).

local _, ns = ...
ns = ns or _G.ns -- Mechanic's sandbox loads this file with require(), which passes no addon table
local Select = {}
ns.Select = Select

-- Modes: "faves" sends only Faves Mail items; "all" sends everything that isn't soulbound.
Select.MODES = { "faves", "all" }

function Select.Mode(saved) return saved == "all" and "all" or "faves" end

-- Should this item be mailed?
--   mode    "faves" or "all"
--   item    { itemID = n, isBound = bool }
--   level   the item's Faves level, or nil without Faves
--   levels  Faves.LEVELS ({ MAIL = 1.5, CONFIRM = 3, ... }), or nil without Faves
--   held    true when VendorFlip is holding the item (to post on the AH or to disenchant)
-- Soulbound items can't be mailed. Nothing Faves protects (Confirm and up) is ever sent.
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
