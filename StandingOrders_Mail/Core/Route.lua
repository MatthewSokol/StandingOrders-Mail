-- Core/Route: which character an item goes to, with no WoW API calls (tested in Tests/Core/route_spec.lua).
--
-- Routes send items to their point of use: lockboxes to a rogue, cloth to a tailor. A route is set per
-- item (wins) or per category, and points at one of your characters. Items with no route go to the bank
-- character (the destination) as before.
--
-- Professions have two roles here (a third, the main who only gets what they ask for, is in BACKLOG.md):
--   levelling  below Route.MASTER: gets the materials of its orange and yellow recipes (the ones that still
--              give skill), read from its profession window. Grey and unlearned recipes' materials stay
--              with the bank or the category's character.
--   master     at Route.MASTER: the one category routes are suggested for; it holds everything of its kind.
--
-- Two models, per realm and faction:
--   "hub"     Through the bank: every character mails everything to the bank, routed items too. When the
--             bank opens a mailbox, it forwards the routed items to their characters.
--   "direct"  Each character mails routed items straight to their character, the rest to the bank. The bank
--             never forwards anything.

local _, ns = ...
ns = ns or _G.ns -- Mechanic's sandbox loads this file with require(), which passes no addon table
local Route = {}
ns.Route = Route

Route.MODELS = { "hub", "direct" }
function Route.Model(saved) return saved == "direct" and "direct" or "hub" end

Route.MASTER = 300 -- the top rank: no more skill to gain, so no levelling materials

-- A saved profession: a rank (number), or true from before ranks were saved (unknown, so not a master).
local function Rank(p) return type(p) == "number" and p or 0 end
Route.Rank = Rank
function Route.IsMaster(p) return Rank(p) >= Route.MASTER end

local TRADEGOODS, CONSUMABLE = 7, 0
Route.ENDGAME_ITEM_LEVEL = 50 -- Major Healing Potion 55, Elixir of the Mongoose 56, flasks 60; Superior Healing Potion 45
local LOCKBOXES = {}
for _, id in ipairs({
  4632, 4633, 4634, 4636, 4637, 4638, 5758, 5759, 5760,   -- Bronze, Iron, Steel, Mithril, Thorium, Eternium lockboxes
  6354, 6355, 13875, 13918,                               -- locked chests
  16882, 16883, 16884, 16885,                             -- junkboxes (pick pocketed)
}) do LOCKBOXES[id] = true end
local ENCHANT_MATS = {}
for _, id in ipairs({
  10940, 11083, 11137, 11176, 16204,                                     -- dusts
  10938, 10939, 10998, 11082, 11134, 11135, 11174, 11175, 16202, 16203,  -- essences
  10978, 11084, 11138, 11139, 11177, 11178, 14343, 14344, 20725,         -- shards, Nexus Crystal
}) do ENCHANT_MATS[id] = true end

-- Categories, in the order the routes window lists them. `subs` are Trade Goods subclasses; `ids` are
-- items matched by ID; `class` and `profs` say who a suggestion picks (the first that a character has).
Route.CATEGORIES = {
  { key = "lockbox", label = "Locked items", ids = LOCKBOXES, class = "ROGUE" },
  -- Items marked Disenchant in Standing Orders: Custodian (gear to disenchant), by their mark rather than their
  -- kind; suggested to your best enchanter at any rank, since any enchanter can disenchant low gear.
  { key = "disenchant", label = "Marked Disenchant", profs = { "Enchanting" }, anyRank = true },
  { key = "cloth", label = "Cloth", subs = { [5] = true }, profs = { "Tailoring" } },
  { key = "leather", label = "Leather and hides", subs = { [6] = true }, profs = { "Leatherworking" } },
  { key = "metal", label = "Metal and stone", subs = { [7] = true }, profs = { "Blacksmithing", "Engineering", "Mining" } },
  { key = "herb", label = "Herbs", subs = { [9] = true }, profs = { "Alchemy" } },
  { key = "meat", label = "Meat and fish", subs = { [8] = true }, profs = { "Cooking" } },
  { key = "enchanting", label = "Enchanting materials", subs = { [12] = true }, ids = ENCHANT_MATS, profs = { "Enchanting" } },
  { key = "parts", label = "Engineering parts", subs = { [1] = true, [2] = true, [3] = true }, profs = { "Engineering" } },
  -- Consumables (potions, elixirs, flasks, food, bandages, scrolls), split by item level: the level 60 ones
  -- (flasks, Major potions, Heavy Runecloth Bandages) are for raiding, the rest for levelling characters.
  { key = "consumable60", label = "Consumables, level 60", consumable = "endgame" },
  { key = "consumable", label = "Consumables, levelling", consumable = "levelling" },
}
local BY_KEY = {}
for _, c in ipairs(Route.CATEGORIES) do BY_KEY[c.key] = c end
function Route.Get(key) return BY_KEY[key] end

-- The category of an item, or nil. classID and subclassID come from GetItemInfoInstant, itemLevel from
-- GetItemInfo (a consumable whose item level isn't known yet has no category, so it goes to the bank).
function Route.Category(id, classID, subclassID, itemLevel)
  for _, c in ipairs(Route.CATEGORIES) do
    if c.ids and c.ids[id] then return c.key end
  end
  if classID == CONSUMABLE then
    if not itemLevel then return nil end
    return itemLevel >= Route.ENDGAME_ITEM_LEVEL and "consumable60" or "consumable"
  end
  if classID == TRADEGOODS and subclassID then
    for _, c in ipairs(Route.CATEGORIES) do
      if c.subs and c.subs[subclassID] then return c.key end
    end
  end
end

-- The character an item is routed to, or nil. rules = { items = { [id] = name }, cats = { [key] = name } }.
-- needs: Route.Needs's index. An item route wins, then a levelling character's need, then the category.
function Route.Owner(rules, id, cat, needs)
  local item = rules and rules.items and rules.items[id]
  if item then return item end
  if needs and needs[id] then return needs[id] end
  return (cat and rules and rules.cats and rules.cats[cat]) or nil
end

-- Secondary professions lose a shared material to a primary one (Tailoring beats First Aid for cloth).
Route.SECONDARY = { Cooking = true, ["First Aid"] = true, Fishing = true }
Route.MAX_LEVEL = 60
local DAY, WEEK = 86400, 7 * 86400

-- The /played a character usually needs to reach a level (seconds): about level squared times 170 seconds,
-- so 19 hours at 20, 2.4 days at 35 and 7 days at 60.
function Route.Expected(level) return (level or 1) ^ 2 * 170 end

-- /played beyond what the level needs (seconds): time spent parked rather than played. 0 when unknown.
function Route.Idle(level, played)
  if not played then return 0 end
  return math.max(0, played - Route.Expected(level))
end

-- How active a character is in a profession (higher is more active): its progress, the character's level
-- out of 60 plus its rank out of 300, divided by 1 + its idle weeks. A level 20 with 100 days played has
-- 99 idle days, so it scores far below a level 20 with 3 days, whatever its rank: lots of /played at a low
-- level means a parked character (a bank or auction alt), not an active one.
function Route.Activity(level, rank, played)
  local progress = (level or 0) / Route.MAX_LEVEL + Rank(rank) / Route.MASTER
  return progress / (1 + Route.Idle(level, played) / WEEK)
end

-- Which levelling character gets each item: { [itemID] = name }. chars = list of { name, level, played
-- (seconds), profs = { [prof] = rank }, needs = { [prof] = { [itemID] = true } } }. Professions at
-- Route.MASTER need nothing. When several need the same item: a primary profession beats a secondary one,
-- then the more active character (Route.Activity) wins, then the higher rank, then the name.
function Route.Needs(chars)
  local out, best = {}, {}
  local function beats(a, b)
    if a.primary ~= b.primary then return a.primary end
    if a.activity ~= b.activity then return a.activity > b.activity end
    if a.rank ~= b.rank then return a.rank > b.rank end
    return a.name < b.name
  end
  for _, ch in ipairs(chars) do
    for prof, ids in pairs(ch.needs or {}) do
      local rank = Rank(ch.profs and ch.profs[prof])
      if ch.profs and ch.profs[prof] and rank < Route.MASTER then
        local cand = { name = ch.name, primary = not Route.SECONDARY[prof], rank = rank,
          activity = Route.Activity(ch.level, rank, ch.played) }
        for id in pairs(ids) do
          if not best[id] or beats(cand, best[id]) then out[id], best[id] = ch.name, cand end
        end
      end
    end
  end
  return out
end
Route.DAY = DAY

-- Where this character sends an item, or nil to keep it.
--   model   "hub" or "direct"
--   me      this character; bank: the destination (may be nil)
--   owner   Route.Owner's answer; wanted: the mode picks it (marked Mail, or "everything")
--   ok      it can be mailed at all (not soulbound, not protected, not held by VendorFlip)
function Route.Dest(model, me, bank, owner, wanted, ok)
  if not ok then return nil end
  if owner == me then return nil end
  if me == bank then
    return model == "hub" and owner or nil       -- the bank forwards routed items, only in the hub model
  end
  if model == "direct" and owner then return owner end
  if owner or wanted then return bank end        -- hub: routed items go to the bank too
  return nil
end

-- Suggested category routes from your characters: chars = list of { name, class, level, profs = { [name] = rank } }.
-- Returns { [key] = name } for each category that some character fits: the highest-level rogue for lockboxes,
-- and for the rest only a master of the profession (a levelling character gets its recipes' materials instead).
-- Categories already routed in `rules` are left out.
function Route.Suggest(chars, rules)
  local out = {}
  local function better(a, b) return not b or (a.level or 0) > (b.level or 0) or ((a.level or 0) == (b.level or 0) and a.name < b.name) end
  for _, c in ipairs(Route.CATEGORIES) do
    if not (rules and rules.cats and rules.cats[c.key]) then
      local best
      if c.class then
        for _, ch in ipairs(chars) do
          if ch.class == c.class and better(ch, best) then best = ch end
        end
      end
      for _, prof in ipairs(c.profs or {}) do
        if best then break end
        for _, ch in ipairs(chars) do
          local r = ch.profs and ch.profs[prof]
          local fits = c.anyRank and r ~= nil and r ~= false or Route.IsMaster(r)
          if fits and (not best or Route.Rank(r) > Route.Rank(best.profs and best.profs[prof]) or (Route.Rank(r) == Route.Rank(best.profs and best.profs[prof]) and better(ch, best))) then best = ch end
        end
      end
      if best then out[c.key] = best.name end
    end
  end
  return out
end
