-- Offline specs for Core/ChatLog (Mechanic sandbox.test, or `node tools/run.js specs`).
_G.ns = _G.ns or {}
require("Core.ChatLog")
local ChatLog = _G.ns.ChatLog

describe("ChatLog.IsDevBuild", function()
  it("reads release tags as release builds", function()
    assert.is_false(ChatLog.IsDevBuild("1.2.0"))
    assert.is_false(ChatLog.IsDevBuild("v1.2.0"))
  end)
  it("reads repo installs, test builds and the unfilled token as dev builds", function()
    for _, v in ipairs({ "81683aa", "81683aa-dirty", "v1.2.0-3-gabc1234", "1.2.3-test", "@project-version@", "dev", "", nil }) do
      assert.is_true(ChatLog.IsDevBuild(v))
    end
  end)
end)

describe("ChatLog.Level", function()
  it("defaults to basic on a dev build and off on a release build", function()
    assert.equals("basic", ChatLog.Level(nil, "81683aa"))
    assert.equals("off", ChatLog.Level(nil, "1.2.0"))
  end)
  it("keeps the player's choice, and ignores a bad saved value", function()
    assert.equals("verbose", ChatLog.Level("verbose", "1.2.0"))
    assert.equals("off", ChatLog.Level("off", "81683aa"))
    assert.equals("basic", ChatLog.Level("loud", "81683aa"))
  end)
end)

describe("ChatLog.Shows", function()
  it("shows routine lines from basic and debugging detail only at verbose", function()
    assert.is_false(ChatLog.Shows("off", "basic"))
    assert.is_true(ChatLog.Shows("basic", "basic"))
    assert.is_false(ChatLog.Shows("basic", "verbose"))
    assert.is_true(ChatLog.Shows("verbose", "verbose"))
  end)
end)

describe("ChatLog.Offered", function()
  it("offers verbose only on dev builds", function()
    assert.equals(3, #ChatLog.Offered("81683aa"))
    assert.equals(2, #ChatLog.Offered("1.2.0"))
  end)
end)
