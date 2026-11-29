-- Core/ChatLog: the chat-logging level (off, basic, verbose), with no WoW API calls (Tests/Core/chatlog_spec.lua).
-- Feature output, warnings, errors and replies to typed commands always go to chat; this only limits the logging:
-- routine progress lines show at basic and up, debugging detail only at verbose.

local _, ns = ...
ns = ns or _G.ns -- Mechanic's sandbox loads this file with require(), which passes no addon table
local ChatLog = {}
ns.ChatLog = ChatLog

ChatLog.LEVELS = { off = 0, basic = 1, verbose = 2 }
ChatLog.ORDER = { "off", "basic", "verbose" }

-- A release build's .toc version is a release tag (1.2.0 or v1.2.0). Anything else is a dev build: an install
-- from the repo (git describe: a bare hash, v1.2.0-3-gabc1234, -dirty), a candidate (candidate/v1.2.0), a test
-- build (1.2.3-test), or the unfilled @project-version@. A .toc line "## X-Dev-Build" (devFlag, any value but
-- "0" or "false") makes any version a dev build.
function ChatLog.IsDevBuild(version, devFlag)
  if devFlag ~= nil and devFlag ~= "" and devFlag ~= "0" and tostring(devFlag):lower() ~= "false" then return true end
  version = version or ""
  return not version:match("^v?%d+%.%d+%.%d+$")
end

-- The level in use: the player's saved choice, else off, on every build (wow-mod-dev 1.13.0).
function ChatLog.Level(saved)
  if ChatLog.LEVELS[saved] then return saved end
  return "off"
end

-- One-time upgrade, the first load of a build with off as the default: a dev install that already had saved data
-- and no saved level was logging at basic by default, so it gets basic saved, and keeps it from then on. A fresh
-- install starts at off. Runs once (db.chatLogUpgraded), and never touches a saved level. Returns true if it saved basic.
function ChatLog.Upgrade(db, isDev, fresh)
  if db.chatLogUpgraded then return false end
  db.chatLogUpgraded = true
  if isDev and not fresh and not ChatLog.LEVELS[db.chatLog] then db.chatLog = "basic"; return true end
  return false
end

-- Does a line logged at lineLevel ("basic" or "verbose") show at the current level?
function ChatLog.Shows(current, lineLevel)
  return (ChatLog.LEVELS[current] or 0) >= (ChatLog.LEVELS[lineLevel] or 2)
end

-- The levels offered in the settings dropdown: verbose only on dev builds (it's for developers), or once it's chosen.
function ChatLog.Offered(version, devFlag, current)
  return (ChatLog.IsDevBuild(version, devFlag) or current == "verbose") and { "off", "basic", "verbose" } or { "off", "basic" }
end
