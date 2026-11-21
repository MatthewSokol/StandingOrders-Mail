-- Offline specs for Core/Compat (Mechanic sandbox.test, or `node tools/run.js specs`).
_G.ns = _G.ns or {}
require("Core.Compat")
local Compat = _G.ns.Compat

describe("Compat.State", function()
  it("is on when loaded, installed when only present, missing otherwise", function()
    assert.equals("on", Compat.State(true, true))
    assert.equals("installed", Compat.State(false, true))
    assert.equals("missing", Compat.State(false, false))
  end)
end)

describe("Compat.Entries", function()
  it("lists every supported addon in order, by its main folder", function()
    local loaded = { TradeSkillMaster = true }
    local installed = { TradeSkillMaster = true, Posty_Forever = true }
    local list = Compat.Entries(function(f) return loaded[f] end, function(f) return installed[f] end)
    assert.equals(#Compat.LIST, #list)
    assert.equals("TradeSkillMaster", list[1].label)
    assert.equals("on", list[1].state)
    local posty
    for _, e in ipairs(list) do if e.folder == "Posty_Forever" then posty = e end end
    assert.equals("installed", posty.state)
    assert.equals("missing", list[2].state)
  end)
end)
