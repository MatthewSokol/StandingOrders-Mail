-- Offline specs for Core/Route (Mechanic sandbox.test, or `node tools/run.js specs`).
_G.ns = _G.ns or {}
require("Core.Route")
local Route = _G.ns.Route

local ME, BANK, ROGUE, TAILOR = "Aldren Brightwater", "Bank Keeper", "Sly Fingers", "Needle Worth"

describe("Route.Model", function()
  it("defaults to through the bank", function()
    assert.equals("hub", Route.Model(nil))
    assert.equals("hub", Route.Model("bogus"))
    assert.equals("direct", Route.Model("direct"))
  end)
end)

describe("Route.Category", function()
  it("knows lockboxes and junkboxes by ID", function()
    assert.equals("lockbox", Route.Category(4634, 15, 0))
    assert.equals("lockbox", Route.Category(16885, 15, 0))
  end)
  it("reads Trade Goods subclasses", function()
    assert.equals("cloth", Route.Category(14256, 7, 5)) -- Felcloth
    assert.equals("herb", Route.Category(2447, 7, 9))
    assert.equals("parts", Route.Category(4359, 7, 1))
  end)
  it("knows enchanting materials by ID too", function()
    assert.equals("enchanting", Route.Category(10940, 7, 0))
  end)
  it("leaves everything else alone", function()
    assert.is_nil(Route.Category(25, 2, 7))
    assert.is_nil(Route.Category(9999, 7, 0))
  end)
end)

describe("Route.Owner", function()
  local rules = { items = { [14256] = BANK }, cats = { cloth = TAILOR, lockbox = ROGUE } }
  it("uses the category route", function()
    assert.equals(TAILOR, Route.Owner(rules, 2589, "cloth"))
    assert.equals(ROGUE, Route.Owner(rules, 4634, "lockbox"))
  end)
  it("lets an item route win over its category", function()
    assert.equals(BANK, Route.Owner(rules, 14256, "cloth"))
  end)
  it("has no owner without a route", function()
    assert.is_nil(Route.Owner(rules, 2447, "herb"))
    assert.is_nil(Route.Owner(nil, 2589, "cloth"))
  end)
end)

describe("Route.Dest, through the bank", function()
  it("sends routed and wanted items to the bank", function()
    assert.equals(BANK, Route.Dest("hub", ME, BANK, ROGUE, false, true))
    assert.equals(BANK, Route.Dest("hub", ME, BANK, nil, true, true))
  end)
  it("keeps unwanted, unrouted items", function()
    assert.is_nil(Route.Dest("hub", ME, BANK, nil, false, true))
  end)
  it("has the bank forward routed items only", function()
    assert.equals(ROGUE, Route.Dest("hub", BANK, BANK, ROGUE, true, true))
    assert.is_nil(Route.Dest("hub", BANK, BANK, nil, true, true))
  end)
end)

describe("Route.Dest, direct", function()
  it("sends routed items straight to their character", function()
    assert.equals(ROGUE, Route.Dest("direct", ME, BANK, ROGUE, false, true))
    assert.equals(ROGUE, Route.Dest("direct", ME, nil, ROGUE, false, true))
  end)
  it("sends the rest to the bank", function()
    assert.equals(BANK, Route.Dest("direct", ME, BANK, nil, true, true))
  end)
  it("never has the bank forward anything", function()
    assert.is_nil(Route.Dest("direct", BANK, BANK, ROGUE, true, true))
  end)
end)

describe("Route.Dest, either model", function()
  it("keeps items routed to this character", function()
    assert.is_nil(Route.Dest("hub", ROGUE, BANK, ROGUE, true, true))
    assert.is_nil(Route.Dest("direct", ROGUE, BANK, ROGUE, true, true))
  end)
  it("never sends what can't or mustn't be mailed", function()
    assert.is_nil(Route.Dest("direct", ME, BANK, ROGUE, true, false))
    assert.is_nil(Route.Dest("hub", BANK, BANK, ROGUE, true, false))
  end)
end)

describe("Route.Suggest", function()
  local chars = {
    { name = ROGUE, class = "ROGUE", level = 40, profs = {} },
    { name = TAILOR, class = "MAGE", level = 60, profs = { Tailoring = 300, Enchanting = 300 } },
    { name = "Old Tailor", class = "PRIEST", level = 20, profs = { Tailoring = 300 } },
    { name = "Anvil Smith", class = "WARRIOR", level = 30, profs = { Engineering = 300 } },
    { name = "New Herbalist", class = "DRUID", level = 60, profs = { Alchemy = 150 } },
    { name = "Old Save", class = "DRUID", level = 60, profs = { Cooking = true } },
  }
  it("picks the rogue for lockboxes and the highest-level tailor for cloth", function()
    local s = Route.Suggest(chars, nil)
    assert.equals(ROGUE, s.lockbox)
    assert.equals(TAILOR, s.cloth)
    assert.equals(TAILOR, s.enchanting)
    assert.equals("Anvil Smith", s.metal)
    assert.equals("Anvil Smith", s.parts)
    assert.is_nil(s.herb)
  end)
  it("leaves out categories that already have a route", function()
    local s = Route.Suggest(chars, { cats = { cloth = "Old Tailor" } })
    assert.is_nil(s.cloth)
    assert.equals(ROGUE, s.lockbox)
  end)
end)

describe("Route.Suggest, masters only", function()
  it("never suggests a levelling or unknown-rank character for a category", function()
    local s = Route.Suggest({
      { name = "New Herbalist", class = "DRUID", level = 60, profs = { Alchemy = 150 } },
      { name = "Old Save", class = "DRUID", level = 60, profs = { Cooking = true } },
    }, nil)
    assert.is_nil(s.herb)
    assert.is_nil(s.meat)
  end)
end)

describe("Route.Needs", function()
  local chars = {
    { name = TAILOR, profs = { Tailoring = 120 }, needs = { Tailoring = { [2589] = true, [2592] = true } } },
    { name = "Low Tailor", profs = { Tailoring = 40 }, needs = { Tailoring = { [2589] = true } } },
    { name = "Master Smith", profs = { Blacksmithing = 300 }, needs = { Blacksmithing = { [2840] = true } } },
    { name = "Gone Smith", profs = {}, needs = { Blacksmithing = { [2841] = true } } },
  }
  local needs = Route.Needs(chars)
  it("routes orange and yellow materials to the levelling character", function()
    assert.equals(TAILOR, needs[2592])
  end)
  it("with nothing else known, gives a shared material to the higher rank", function()
    assert.equals(TAILOR, needs[2589])
  end)
  it("ignores masters and professions a character no longer has", function()
    assert.is_nil(needs[2840])
    assert.is_nil(needs[2841])
  end)
end)

describe("Route.Owner with needs", function()
  local rules = { items = { [4306] = BANK }, cats = { cloth = "Master Tailor" } }
  local needs = { [2592] = "Low Tailor", [4306] = "Low Tailor" }
  it("puts a levelling need ahead of the category", function()
    assert.equals("Low Tailor", Route.Owner(rules, 2592, "cloth", needs))
  end)
  it("still lets an item route win", function()
    assert.equals(BANK, Route.Owner(rules, 4306, "cloth", needs))
  end)
  it("falls back to the category (the master) for the rest", function()
    assert.equals("Master Tailor", Route.Owner(rules, 2589, "cloth", needs))
  end)
end)

describe("Route.Activity", function()
  local DAY = Route.DAY
  it("counts /played beyond the level's usual time as idle", function()
    assert.equals(0, Route.Idle(20, nil))
    assert.equals(0, Route.Idle(20, DAY / 2))
    assert.is_true(Route.Idle(20, 100 * DAY) > 99 * DAY)
  end)
  it("rates a level 20 with 3 days played well above one with 100 days", function()
    assert.is_true(Route.Activity(20, 100, 3 * DAY) > 10 * Route.Activity(20, 100, 100 * DAY))
  end)
  it("rates more progress higher at the same pace", function()
    assert.is_true(Route.Activity(40, 150, nil) > Route.Activity(30, 150, nil))
    assert.is_true(Route.Activity(30, 200, nil) > Route.Activity(30, 100, nil))
  end)
end)

describe("Route.Needs, shared materials", function()
  local DAY = Route.DAY
  it("gives a primary profession the material over a secondary one", function()
    local needs = Route.Needs({
      { name = "Bandage Guy", level = 60, played = 5 * DAY, profs = { ["First Aid"] = 250 }, needs = { ["First Aid"] = { [4306] = true } } },
      { name = "Silk Sewer", level = 20, played = 1 * DAY, profs = { Tailoring = 90 }, needs = { Tailoring = { [4306] = true } } },
    })
    assert.equals("Silk Sewer", needs[4306])
  end)
  it("gives it to the more active of two characters, not the parked one", function()
    local needs = Route.Needs({
      { name = "Parked Alt", level = 20, played = 100 * DAY, profs = { Tailoring = 120 }, needs = { Tailoring = { [2592] = true } } },
      { name = "Active Alt", level = 20, played = 3 * DAY, profs = { Tailoring = 80 }, needs = { Tailoring = { [2592] = true } } },
    })
    assert.equals("Active Alt", needs[2592])
  end)
  it("uses level and rank between two characters at the same pace", function()
    local needs = Route.Needs({
      { name = "Young Smith", level = 25, played = 1 * DAY, profs = { Blacksmithing = 100 }, needs = { Blacksmithing = { [2840] = true } } },
      { name = "Older Smith", level = 40, played = 3 * DAY, profs = { Blacksmithing = 150 }, needs = { Blacksmithing = { [2840] = true } } },
    })
    assert.equals("Older Smith", needs[2840])
  end)
end)

describe("Route.Category, consumables", function()
  it("splits consumables by item level: level 60 ones for raiding, the rest for levelling", function()
    assert.equals("consumable60", Route.Category(13446, 0, 1, 55)) -- Major Healing Potion
    assert.equals("consumable60", Route.Category(13452, 0, 2, 56)) -- Elixir of the Mongoose
    assert.equals("consumable", Route.Category(3928, 0, 1, 45))    -- Superior Healing Potion
    assert.equals("consumable", Route.Category(1251, 0, 7, 1))     -- Linen Bandage
  end)
  it("leaves a consumable with no known item level unrouted", function()
    assert.is_nil(Route.Category(13446, 0, 1, nil))
  end)
  it("calls lockboxes and junkboxes Locked items", function()
    assert.equals("Locked items", Route.Get("lockbox").label)
  end)
end)

describe("Route.Suggest, marked Disenchant", function()
  it("suggests the best enchanter at any rank, not only at 300", function()
    local chars = {
      { name = "Low Enchanter", level = 30, profs = { Enchanting = 120 } },
      { name = "Better Enchanter", level = 20, profs = { Enchanting = 225 } },
      { name = "Tailor", level = 60, profs = { Tailoring = 300 } },
    }
    local s = Route.Suggest(chars, {})
    assert.equals("Better Enchanter", s.disenchant)
    assert.is_nil(s.enchanting) -- enchanting materials still need a master
  end)
end)
