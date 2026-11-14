-- Offline specs for Core/Names (Mechanic sandbox.test, or `node tools/run.js specs`).
_G.ns = _G.ns or {}
require("Core.Names")
local Names = _G.ns.Names

describe("Names.Clean", function()
  it("trims, squeezes spaces and capitalizes the first letter", function()
    assert.equals("Bob smith", Names.Clean("  bob   smith "))
  end)
  it("leaves the rest of the name as typed", function()
    assert.equals("Bob McAllister", Names.Clean("bob McAllister"))
  end)
  it("returns nil for an empty name", function()
    assert.is_nil(Names.Clean("   "))
    assert.is_nil(Names.Clean(nil))
  end)
end)

describe("Names.Full", function()
  it("adds the surname on Forever", function()
    local full, first = Names.Full("Aldren", "Brightwater", true)
    assert.equals("Aldren Brightwater", full)
    assert.equals("Aldren", first)
  end)
  it("ignores the second value (the realm) on other clients", function()
    assert.equals("Aldren", (Names.Full("Aldren", "Stormrage", false)))
  end)
  it("doesn't add the surname twice", function()
    assert.equals("Aldren Brightwater", (Names.Full("Aldren Brightwater", "Brightwater", true)))
  end)
  it("handles a missing surname", function()
    assert.equals("Aldren", (Names.Full("Aldren", "", true)))
    assert.equals("Aldren", (Names.Full("Aldren", nil, true)))
  end)
end)

local function chars()
  return {
    Forever = {
      ["Bank Keeper"] = { faction = "Horde", class = "MAGE", full = true },
      ["Aldren Brightwater"] = { faction = "Horde", class = "MAGE", full = true },
    },
    ["Argent Dawn"] = { ["Alli Ance"] = { faction = "Alliance", full = true } },
  }
end

describe("Names.Find", function()
  it("finds an alt by full name, case-insensitively", function()
    local rec, key, n = Names.Find(chars(), "Forever", "bank keeper")
    assert.is_not_nil(rec)
    assert.equals("Forever", key)
    assert.equals("Bank Keeper", n)
  end)
  it("finds an alt on another realm by Name-Realm, ignoring spaces in the realm", function()
    local rec, key = Names.Find(chars(), "Forever", "Alli Ance-ArgentDawn")
    assert.is_not_nil(rec)
    assert.equals("Argent Dawn", key)
  end)
  it("doesn't match a first name alone", function()
    assert.is_nil(Names.Find(chars(), "Forever", "Bank"))
  end)
  it("doesn't match someone else", function()
    assert.is_nil(Names.Find(chars(), "Forever", "Random Player"))
  end)
end)

describe("Names.FromRoster", function()
  local function isRealm(r) return r == "ArgentDawn" end
  it("turns First-Surname into First Surname on Forever", function()
    assert.equals("Bob Smith", Names.FromRoster("Bob-Smith", true, isRealm))
  end)
  it("keeps a real realm suffix", function()
    assert.equals("Bob-ArgentDawn", Names.FromRoster("Bob-ArgentDawn", true, isRealm))
  end)
  it("leaves names alone without surnames", function()
    assert.equals("Bob-Smith", Names.FromRoster("Bob-Smith", false, isRealm))
  end)
  it("leaves a full name with a space alone", function()
    assert.equals("Bob Smith", Names.FromRoster("Bob Smith", true, isRealm))
  end)
end)

describe("Names.Migrate", function()
  it("moves a first-name-only entry and its destination to the full name", function()
    local c = { Forever = { Bank = { faction = "Horde" } } }
    local dest = { ["Forever|Horde"] = { name = "bank" }, ["Other|Horde"] = { name = "Bank" } }
    assert.equals(1, Names.Migrate(c, dest, "Forever", "Bank", "Bank Keeper"))
    assert.is_nil(c.Forever.Bank)
    assert.equals("Bank Keeper", dest["Forever|Horde"].name)
    assert.equals("Bank", dest["Other|Horde"].name)
  end)
  it("leaves entries already saved with the full name", function()
    local c = { Forever = { Bank = { full = true } } }
    assert.equals(0, Names.Migrate(c, {}, "Forever", "Bank", "Bank Keeper"))
    assert.is_not_nil(c.Forever.Bank)
  end)
  it("does nothing without surnames", function()
    local c = { Forever = { Bank = {} } }
    assert.equals(0, Names.Migrate(c, {}, "Forever", "Bank", "Bank"))
    assert.is_not_nil(c.Forever.Bank)
  end)
end)
