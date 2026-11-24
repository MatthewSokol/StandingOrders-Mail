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

-- The level in use: the player's saved choice, else basic on a dev build and off on a release build.
-- Only an explicit choice is saved, so the default follows the build.
function ChatLog.Level(saved, version, devFlag)
  if ChatLog.LEVELS[saved] then return saved end
  return ChatLog.IsDevBuild(version, devFlag) and "basic" or "off"
end

-- Does a line logged at lineLevel ("basic" or "verbose") show at the current level?
function ChatLog.Shows(current, lineLevel)
  return (ChatLog.LEVELS[current] or 0) >= (ChatLog.LEVELS[lineLevel] or 2)
end

-- The levels offered in the settings dropdown: verbose only on dev builds (it's for developers).
function ChatLog.Offered(version, devFlag)
  return ChatLog.IsDevBuild(version, devFlag) and { "off", "basic", "verbose" } or { "off", "basic" }
end
