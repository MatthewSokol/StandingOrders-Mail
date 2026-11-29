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
    for _, v in ipairs({ "81683aa", "81683aa-dirty", "v1.2.0-3-gabc1234", "candidate/v1.2.0", "1.2.3-test", "@project-version@", "dev", "", nil }) do
      assert.is_true(ChatLog.IsDevBuild(v))
    end
  end)
end)

describe("ChatLog.IsDevBuild, the X-Dev-Build .toc line", function()
  it("makes a release version a dev build, unless it's 0 or false", function()
    assert.is_true(ChatLog.IsDevBuild("1.2.0", "1"))
    assert.is_true(ChatLog.IsDevBuild("1.2.0", "true"))
    assert.is_false(ChatLog.IsDevBuild("1.2.0", "0"))
    assert.is_false(ChatLog.IsDevBuild("1.2.0", "false"))
    assert.is_false(ChatLog.IsDevBuild("1.2.0", nil))
  end)
end)

describe("ChatLog.Level", function()
  it("defaults to off on every build", function()
    assert.equals("off", ChatLog.Level(nil))
    assert.equals("off", ChatLog.Level("loud"))
  end)
  it("keeps the player's choice", function()
    assert.equals("verbose", ChatLog.Level("verbose"))
    assert.equals("basic", ChatLog.Level("basic"))
    assert.equals("off", ChatLog.Level("off"))
  end)
end)

describe("ChatLog.Upgrade", function()
  it("saves basic once for a dev install that had data and no level", function()
    local db = {}
    assert.is_true(ChatLog.Upgrade(db, true, false))
    assert.equals("basic", db.chatLog)
    db.chatLog = "off" -- the player turns it off later: the upgrade never runs again
    assert.is_false(ChatLog.Upgrade(db, true, false))
    assert.equals("off", db.chatLog)
  end)
  it("never overwrites a saved level", function()
    local db = { chatLog = "verbose" }
    assert.is_false(ChatLog.Upgrade(db, true, false))
    assert.equals("verbose", db.chatLog)
  end)
  it("leaves a fresh install and a release build at off", function()
    local fresh, release = {}, {}
    assert.is_false(ChatLog.Upgrade(fresh, true, true))
    assert.is_nil(fresh.chatLog)
    assert.is_false(ChatLog.Upgrade(release, false, false))
    assert.is_nil(release.chatLog)
    assert.is_true(release.chatLogUpgraded)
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
  it("offers verbose only on dev builds, or once it's chosen", function()
    assert.equals(3, #ChatLog.Offered("81683aa"))
    assert.equals(2, #ChatLog.Offered("1.2.0"))
    assert.equals(3, #ChatLog.Offered("1.2.0", nil, "verbose"))
  end)
end)
