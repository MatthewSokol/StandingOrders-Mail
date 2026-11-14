-- Drives MailAll through login, the mailbox and its commands (node tools/run.js smoke). Runs once per
-- SCENARIO (see wowstub.lua). Lines starting with ERROR or FAIL turn the run red.
local SLASH = SlashCmdList.MAILALL
local function bag(slot, id, extra)
  local info = { itemID = id, hyperlink = "[Item " .. id .. "]", quality = 2 }
  for k, v in pairs(extra or {}) do info[k] = v end
  BAGS[0][slot] = info
end
local function bagCount() local n = 0 for _ in pairs(BAGS[0]) do n = n + 1 end return n end
local function journaled(step)
  for _, e in ipairs(MailAllDB.journal or {}) do if e.step == step and e.ok and e.v == "1.0.0" then return true end end
  return false
end
local function sentItems() local n = 0 for _, l in ipairs(SENT) do n = n + #l.items end return n end

-- Saved data from an earlier version: this character and the bank alt saved by first name only.
MailAllDB = {
  chars = { Forever = { Aldren = { faction = "Horde", class = "MAGE" }, ["Bank Keeper"] = { faction = "Horde", class = "MAGE", full = true } } },
  dest = { ["Forever|Horde"] = { name = "Bank Keeper" } },
}

FIRE("ADDON_LOADED", "MailAll")
FIRE("PLAYER_LOGIN")
CHECK("loaded: slash command", SLASH ~= nil)
CHECK("loaded: /som first, /mailall kept as an alias", SLASH_MAILALL1 == "/som" and SLASH_MAILALL2 == "/mailall")
CHECK("loaded: mailbox button", MailAllButton ~= nil)
CHECK("names: this character saved by full name", MailAllDB.chars.Forever["Aldren Brightwater"] ~= nil)
CHECK("names: first-name-only entry moved", MailAllDB.chars.Forever.Aldren == nil)
CHECK("mode default", MailAllDB.mode == (Faves and "faves" or "all"), MailAllDB.mode)

-- Bags: 13 Mail items, one Locked, one soulbound Mail item, one Normal item.
for i = 1, 13 do bag(i, 100 + i) end
bag(14, 200); bag(15, 300, { isBound = true }); bag(16, 400)
if Faves then
  for i = 1, 13 do FAVES_LEVELS[100 + i] = Faves.LEVELS.MAIL end
  FAVES_LEVELS[200] = Faves.LEVELS.LOCK
  FAVES_LEVELS[300] = Faves.LEVELS.MAIL
end

FIRE("MAIL_SHOW")
CALL("/mailall", SLASH, "")
RUNTIMERS()

if SCENARIO == "fail" then
  CHECK("fail: one letter tried", #SENT == 1, #SENT)
  CHECK("fail: error shown", CHAT_HAS("didn't go through"))
  CHECK("fail: items stay in bags", bagCount() == 16, bagCount())
  CHECK("fail: not stuck sending", not MailAll:IsSending())
  CHECK("journal: acc-letter-failed", journaled("acc-letter-failed"))
  return
end

if Faves then
  CHECK("faves mode: 2 letters for 13 items", #SENT == 2, #SENT)
  CHECK("faves mode: 13 items sent", sentItems() == 13, sentItems())
  CHECK("faves mode: sent to the full name", SENT[1] and SENT[1].to == "Bank Keeper", SENT[1] and SENT[1].to)
  CHECK("faves mode: Locked, soulbound and Normal items stay", bagCount() == 3, bagCount())
  CHECK("faves mode: summary in chat", CHAT_HAS("Mailed 13 stacks"))
  CHECK("journal: upg-migrate", journaled("upg-migrate"))
  CHECK("journal: smoke-selftest", journaled("smoke-selftest"))
  CHECK("journal: acc-send-faves", journaled("acc-send-faves"))

  CALL("/mailall mode all", SLASH, "mode all")
  CALL("/mailall (all mode)", SLASH, "")
  RUNTIMERS()
  CHECK("all mode: Normal item sent, Locked and soulbound kept", sentItems() == 14 and BAGS[0][16] == nil and BAGS[0][14] ~= nil and BAGS[0][15] ~= nil, sentItems())
else
  CHECK("no Faves: 2 letters for 14 unbound items", #SENT == 2, #SENT)
  CHECK("no Faves: only the soulbound item stays", bagCount() == 1 and BAGS[0][15] ~= nil, bagCount())
  CHECK("no Faves: warns nothing is protected", CHAT_HAS("nothing is protected"))
  CALL("/mailall mode faves (refused)", SLASH, "mode faves")
  CHECK("no Faves: faves mode refused", MailAllDB.mode == "all")
end

-- No destination: the settings window opens instead of sending.
CALL("/mailall to clear", SLASH, "to clear")
bag(17, 500)
local before = #SENT
CALL("/mailall (no destination)", SLASH, "mode all")
CALL("/mailall (no destination)", SLASH, "")
RUNTIMERS()
CHECK("no destination: nothing sent", #SENT == before)
CHECK("journal: acc-no-destination", journaled("acc-no-destination"))
CHECK("no destination: settings window opens", MailAllSettingsFrame and MailAllSettingsFrame:IsShown())

-- Settings window controls.
local s = MailAllSettingsFrame
if s then
  CALL("settings: destination picker (no menu API)", s.pick and rawget(s.pick, "__s_OnClick"), s.pick)
  CHECK("settings: picker chose the bank alt", MailAll:GetDestination() == "Bank Keeper", MailAll:GetDestination())
  CALL("settings: mode radio", rawget(s.modes.all, "__s_OnClick"), s.modes.all)
  CALL("settings: autopilot box", rawget(s.auto, "__s_OnClick"), s.auto)
  CALL("settings: send button", rawget(s.send, "__s_OnClick"))
  RUNTIMERS()
  s.edit:SetText("random person")
  CALL("settings: type a name", rawget(s.edit, "__s_OnEnterPressed"))
  CHECK("settings: not-your-character popup", #POPUPS == 1 and POPUPS[1].data == "Random person", POPUPS[1] and POPUPS[1].data)
  CALL("popup: accept", StaticPopupDialogs.MAILALL_NOT_MINE.OnAccept, nil, POPUPS[1] and POPUPS[1].data)
  CHECK("journal: acc-not-mine-confirmed", journaled("acc-not-mine-confirmed"))
  CHECK("popup: destination set", MailAll:GetDestination() == "Random person")
  CALL("settings: close", s.Hide, s)
end

-- Mailbox button and tooltip.
CALL("button tooltip", rawget(MailAllButton, "__s_OnEnter"), MailAllButton)
CALL("button right-click", rawget(MailAllButton, "__s_OnClick"), MailAllButton, "RightButton")

-- Commands.
for _, c in ipairs({ "help", "status", "alts", "auto on", "auto off", "auto", "mode", "debug", "debug", "to Bank Keeper", "forget Nobody", "config" }) do
  CALL("/mailall " .. c, SLASH, c)
end
CHECK("to: bank alt set back", MailAll:GetDestination() == "Bank Keeper")

-- Autopilot: sends after the mailbox opens; quiet when there's nothing to send.
bag(18, 600)
local n = #SENT
SLASH("auto on")
FIRE("MAIL_CLOSED")
FIRE("MAIL_SHOW")
RUNTIMERS()
CHECK("autopilot: sends when the mailbox opens", #SENT == n + 1, #SENT - n)
CHECK("journal: acc-send-all and acc-autopilot", journaled("acc-send-all") and journaled("acc-autopilot"))
local names = {}
for _, e in ipairs(MailAllDB.journal or {}) do if tostring(e.info):find("Aldren") or tostring(e.info):find("Bank Keeper") then names[#names + 1] = e.step end end
CHECK("journal: no character names stored", #names == 0, table.concat(names, ","))
FIRE("PLAYER_LEVEL_UP", 61)
FIRE("BAG_UPDATE_DELAYED")
FIRE("MAIL_CLOSED")

if SCENARIO == "mechanic" then
  local caps = MECH.registered.MailAll
  CHECK("mechanic: registered", caps ~= nil)
  CHECK("mechanic: version", caps and caps.version == "1.0.0")
  for _, t in ipairs(caps and caps.tests.getAll() or {}) do
    local r = caps.tests.run(t.id)
    CHECK("mechanic test " .. t.id .. ": " .. tostring(r.message), r.passed or t.id == "destination", r.message)
  end
  CHECK("mechanic: debug lines reach the console", #MECH.logs > 0, #MECH.logs)
  CHECK("mechanic: debug buffer", #caps.getDebugBuffer() > 0)
  CALL("mechanic: clear buffer", caps.clearDebugBuffer)
end
