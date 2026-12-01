-- Drives Standing Orders: Mail through login, the mailbox and its commands (node tools/run.js smoke). Runs once per
-- SCENARIO (see wowstub.lua). Lines starting with ERROR or FAIL turn the run red.
local SLASH = SlashCmdList.SOM
local function bag(slot, id, extra)
  local info = { itemID = id, hyperlink = "[Item " .. id .. "]", quality = 2 }
  for k, v in pairs(extra or {}) do info[k] = v end
  BAGS[0][slot] = info
end
local function bagCount() local n = 0 for _ in pairs(BAGS[0]) do n = n + 1 end return n end
local function journaled(step)
  for _, e in ipairs(StandingOrdersMailDB.journal or {}) do if e.step == step and e.ok and e.v == "1.0.0" then return true end end
  return false
end
local function sentItems() local n = 0 for _, l in ipairs(SENT) do n = n + #l.items end return n end

-- Saved data from an earlier version, under the old name (MailAllDB): this character and the bank alt by first name only.
MailAllDB = {
  chars = { Forever = { Aldren = { faction = "Horde", class = "MAGE" }, ["Bank Keeper"] = { faction = "Horde", class = "MAGE", full = true } } },
  dest = { ["Forever|Horde"] = { name = "Bank Keeper" } },
  autopilot = true, mode = "all", -- before the two buttons: one mode, autopilot on or off
}

FIRE("ADDON_LOADED", "StandingOrders_Mail")
FIRE("PLAYER_LOGIN")
CHECK("loaded: slash command", SLASH ~= nil)
CHECK("renamed: settings moved from MailAllDB", StandingOrdersMailDB and StandingOrdersMailDB.dest["Forever|Horde"] and MailAllDB == nil)
CHECK("loaded: /som only, the old command and global are gone", SLASH_SOM1 == "/som" and SLASH_SOM2 == nil and StandingOrdersMail ~= nil and MailAll == nil)
CHECK("loaded: mailbox button", StandingOrdersMailButton ~= nil)
CHECK("names: this character saved by full name", StandingOrdersMailDB.chars.Forever["Aldren Brightwater"] ~= nil)
CHECK("names: first-name-only entry moved", StandingOrdersMailDB.chars.Forever.Aldren == nil)
CHECK("upgrade: both buttons on, the old autopilot keeps its mode", StandingOrdersMailDB.buttons.marked == true and StandingOrdersMailDB.buttons.all == true
  and StandingOrdersMailDB.autopilot == "all" and StandingOrdersMailDB.mode == nil, StandingOrdersMailDB.autopilot)
SLASH("auto off")
CHECK("loaded: the Mail all button", StandingOrdersMailAllButton ~= nil)

-- Bags: 13 Mail items, one Locked, one soulbound Mail item, one Normal item.
for i = 1, 13 do bag(i, 100 + i) end
bag(14, 200); bag(15, 300, { isBound = true }); bag(16, 400)
if StandingOrdersCustodian then
  for i = 1, 13 do CUS_LEVELS[100 + i] = StandingOrdersCustodian.LEVELS.MAIL end
  CUS_LEVELS[200] = StandingOrdersCustodian.LEVELS.LOCK
  CUS_LEVELS[300] = StandingOrdersCustodian.LEVELS.MAIL
end

FIRE("MAIL_SHOW")
CALL("/som", SLASH, "")
RUNTIMERS()

if SCENARIO == "fail" then
  CHECK("fail: one letter tried", #SENT == 1, #SENT)
  CHECK("fail: error shown", CHAT_HAS("didn't go through"))
  CHECK("fail: items stay in bags", bagCount() == 16, bagCount())
  CHECK("fail: not stuck sending", not StandingOrdersMail:IsSending())
  CHECK("journal: acc-letter-failed", journaled("acc-letter-failed"))
  return
end

if StandingOrdersCustodian then
  CHECK("marked mode: 2 letters for 13 items", #SENT == 2, #SENT)
  CHECK("marked mode: 13 items sent", sentItems() == 13, sentItems())
  CHECK("marked mode: sent to the full name", SENT[1] and SENT[1].to == "Bank Keeper", SENT[1] and SENT[1].to)
  CHECK("marked mode: Locked, soulbound and Normal items stay", bagCount() == 3, bagCount())
  CHECK("marked mode: summary in chat", CHAT_HAS("Mailed 13 stacks"))
  -- Chat logging (sm-chatlog): off by default (a fresh install, and the stub's 1.0.0 is a release build): the summary shows, the per-letter lines don't.
  CHECK("chat log: off by default", StandingOrdersMail and _G.StandingOrdersMailDB.chatLog == nil and not CHAT_HAS("Letter 1 sent"))
  CHECK("journal: sm-chatlog", journaled("sm-chatlog"))
  SLASH("log basic")
  CHECK("chat log: /som log basic saved", StandingOrdersMailDB.chatLog == "basic")
  SLASH("log")
  CHECK("chat log: /som log prints the level", CHAT_HAS("Chat logging: Basic%."))
  SLASH("debug")
  CHECK("chat log: /som debug turns verbose on", StandingOrdersMailDB.chatLog == "verbose")
  SLASH("debug")
  CHECK("chat log: /som debug again goes back to your Basic, not the default", StandingOrdersMailDB.chatLog == "basic")
  SLASH("log loud")
  CHECK("chat log: a bad level is refused, your Basic kept", StandingOrdersMailDB.chatLog == "basic" and CHAT_HAS("Use /som log off|basic|verbose"))
  SLASH("log basic")
  CHECK("journal: upg-migrate", journaled("upg-migrate"))
  CHECK("journal: smoke-selftest", journaled("smoke-selftest"))
  CHECK("journal: acc-send-marked", journaled("acc-send-marked"))

  bag(17, 500) -- a Junk item: "mail all" leaves it to be sold here
  CUS_LEVELS[500] = StandingOrdersCustodian.LEVELS.JUNK
  CALL("/som all", SLASH, "all")
  RUNTIMERS()
  CHECK("all mode: Normal item sent, Locked and soulbound kept", sentItems() == 14 and BAGS[0][16] == nil and BAGS[0][14] ~= nil and BAGS[0][15] ~= nil, sentItems())
  CHECK("all mode: a Junk item stays", BAGS[0][17] ~= nil)
  BAGS[0][17] = nil; CUS_LEVELS[500] = nil
else
  CHECK("no Custodian: 2 letters for 14 unbound items", #SENT == 2, #SENT)
  CHECK("no Custodian: only the soulbound item stays", bagCount() == 1 and BAGS[0][15] ~= nil, bagCount())
  CHECK("no Custodian: warns nothing is protected", CHAT_HAS("nothing is protected"))
  CALL("/som auto marked (refused)", SLASH, "auto marked")
  CHECK("no Custodian: the Mail marked autopilot is refused", StandingOrdersMailDB.autopilot == "off")
  CHECK("no Custodian: no Mail marked button", not StandingOrdersMailButton:IsShown())
end

-- No destination: the settings window opens instead of sending.
CALL("/som to clear", SLASH, "to clear")
bag(17, 500)
local before = #SENT
CALL("/som (no destination)", SLASH, "all")
RUNTIMERS()
CHECK("no destination: nothing sent", #SENT == before)
CHECK("journal: acc-no-destination", journaled("acc-no-destination"))
CHECK("no destination: settings window opens", StandingOrdersMailSettingsFrame and StandingOrdersMailSettingsFrame:IsShown())

-- Settings window controls.
local s = StandingOrdersMailSettingsFrame
if s then
  CALL("settings: destination picker (no menu API)", s.pick and rawget(s.pick, "__s_OnClick"), s.pick)
  CHECK("settings: picker chose the bank alt", StandingOrdersMail:GetDestination() == "Bank Keeper", StandingOrdersMail:GetDestination())
  CALL("settings: Mail all box", rawget(s.modes.all, "__s_OnClick"), s.modes.all)
  -- The autopilot dropdown (no menu API here: a click steps to the next choice, skipping Mail marked without Custodian).
  SLASH("auto off")
  CHECK("settings: autopilot dropdown shows Off", s.autoPick:GetText() == "Off", s.autoPick:GetText())
  CALL("settings: autopilot dropdown", rawget(s.autoPick, "__s_OnClick"), s.autoPick)
  local want = StandingOrdersCustodian and "marked" or "all"
  CHECK("settings: autopilot dropdown picked " .. want, StandingOrdersMailDB.autopilot == want and s.autoPick:GetText() == (want == "marked" and "Mail marked" or "Mail all"), StandingOrdersMailDB.autopilot)
  CALL("settings: autopilot dropdown tooltip", rawget(s.autoPick, "__s_OnEnter"), s.autoPick)
  -- Custodian's marks turned off in the Standing Orders window: the dropdown skips Mail marked.
  SLASH("auto off")
  StandingOrdersMailDB.use = StandingOrdersMailDB.use or {}
  local was = StandingOrdersMailDB.use.custodian
  StandingOrdersMailDB.use.custodian = false
  CALL("settings: autopilot dropdown, marks off", rawget(s.autoPick, "__s_OnClick"), s.autoPick)
  CHECK("settings: with marks off, the dropdown skips Mail marked", StandingOrdersMailDB.autopilot == "all", StandingOrdersMailDB.autopilot)
  StandingOrdersMailDB.use.custodian = was
  SLASH("auto off")
  CALL("settings: send button", rawget(s.send, "__s_OnClick"))
  SLASH("button all off")
  CHECK("buttons: Mail all hides when it's off", not StandingOrdersMailAllButton:IsShown())
  SLASH("button marked off")
  CHECK("buttons: both off and the autopilot off: Mail says it does nothing", CHAT_HAS("does nothing") and s.idle:GetText():find("does nothing") ~= nil)
  SLASH("button all on"); SLASH("button marked on")
  CHECK("buttons: Mail all shows again", StandingOrdersMailAllButton:IsShown())
  RUNTIMERS()
  s.edit:SetText("random person")
  CALL("settings: type a name", rawget(s.edit, "__s_OnEnterPressed"))
  CHECK("settings: not-your-character popup", #POPUPS == 1 and POPUPS[1].data == "Random person", POPUPS[1] and POPUPS[1].data)
  CALL("popup: accept", StaticPopupDialogs.SOM_NOT_MINE.OnAccept, nil, POPUPS[1] and POPUPS[1].data)
  CHECK("journal: acc-not-mine-confirmed", journaled("acc-not-mine-confirmed"))
  CHECK("popup: destination set", StandingOrdersMail:GetDestination() == "Random person")
  CALL("settings: close", s.Hide, s)
end

-- Mailbox button and tooltip.
CALL("button tooltip", rawget(StandingOrdersMailButton, "__s_OnEnter"), StandingOrdersMailButton)
CALL("button right-click", rawget(StandingOrdersMailButton, "__s_OnClick"), StandingOrdersMailButton, "RightButton")

-- Commands.
for _, c in ipairs({ "help", "status", "alts", "auto all", "auto off", "auto", "button", "button all on", "debug", "debug", "to Bank Keeper", "forget Nobody", "config" }) do
  CALL("/som " .. c, SLASH, c)
end
CHECK("to: bank alt set back", StandingOrdersMail:GetDestination() == "Bank Keeper")

-- Help (sm-help): /som help and /som ? list the commands, bare /som among them; an unknown word gets one line.
local function count(pattern) local n = 0 for _, m in ipairs(CHAT) do if m:find(pattern) then n = n + 1 end end return n end
local lists, lines = count("Commands:"), #CHAT
SLASH("?")
CHECK("help: /som ? lists the commands, bare /som first", count("Commands:") == lists + 1 and CHAT_HAS("  /som %- send"))
CHECK("journal: sm-help", journaled("sm-help"))
lists, lines = count("Commands:"), #CHAT
SLASH("bogus")
CHECK("help: an unknown word prints one line pointing to help", count("Commands:") == lists and CHAT_HAS("Unknown command 'bogus'%. /som help lists the commands%.") and #CHAT - lines <= 2, #CHAT - lines)

-- Key bindings (Bindings.xml; tools/run.js check reads the XML): named for the Key Bindings window (2.2.21).
CHECK("bindings: header and names", BINDING_HEADER_STANDINGORDERSMAIL == "Standing Orders: Mail"
  and BINDING_NAME_STANDINGORDERSMAIL_MARKED == "Mail marked" and BINDING_NAME_STANDINGORDERSMAIL_ALL == "Mail all")

-- Autopilot: sends after the mailbox opens; quiet when there's nothing to send.
bag(18, 600)
local n = #SENT
SLASH("auto off")
if StandingOrdersCustodian then
  -- Custodian's wrap-around warning shows the moment the autopilot is turned on.
  StandingOrdersCustodian.WrapWarning = function() return "Wrap-around is on: Alt+Click can take an item to Mail.", "mail" end
  SLASH("auto all")
  CHECK("autopilot on: Custodian's wrap-around warning shown", CHAT_HAS("Wrap%-around is on"))
  StandingOrdersCustodian.WrapWarning = nil
else
  SLASH("auto all")
end
FIRE("MAIL_CLOSED")
FIRE("MAIL_SHOW")
RUNTIMERS()
CHECK("autopilot: sends when the mailbox opens", #SENT == n + 1, #SENT - n)
CHECK("journal: acc-send-all and acc-autopilot", journaled("acc-send-all") and journaled("acc-autopilot"))
local names = {}
for _, e in ipairs(StandingOrdersMailDB.journal or {}) do if tostring(e.info):find("Aldren") or tostring(e.info):find("Bank Keeper") then names[#names + 1] = e.step end end
CHECK("journal: no character names stored", #names == 0, table.concat(names, ","))
FIRE("PLAYER_LEVEL_UP", 61)
FIRE("BAG_UPDATE_DELAYED")
FIRE("MAIL_CLOSED")

-- Routing: lockboxes to the rogue, cloth to the tailor, the rest to the bank.
local chars = StandingOrdersMailDB.chars.Forever
chars["Sly Fingers"] = { faction = "Horde", class = "ROGUE", level = 40, full = true }
chars["Needle Worth"] = { faction = "Horde", class = "MAGE", level = 60, full = true, profs = { Tailoring = 300 } }
SLASH("auto off")
SLASH("routes")
CHECK("routes: suggestions offered", CHAT_HAS("suggested: /som route lockbox Sly Fingers") and CHAT_HAS("suggested: /som route cloth Needle Worth"))
SLASH("route lockbox Sly Fingers")
SLASH("route cloth needle worth")
SLASH("route 4632 Nobody Here")
CHECK("routes: set by category, not to strangers", StandingOrdersMailDB.routes["Forever|Horde"].cats.lockbox == "Sly Fingers"
  and StandingOrdersMailDB.routes["Forever|Horde"].cats.cloth == "Needle Worth" and StandingOrdersMailDB.routes["Forever|Horde"].items[4632] == nil)

-- Direct: each routed item straight to its character.
SLASH("model direct")
for i = 1, 20 do BAGS[0][i] = nil end
bag(1, 4634); bag(2, 14256); bag(3, 700)
local function sentTo(name, id)
  for _, l in ipairs(SENT) do if l.to == name then for _, x in ipairs(l.items) do if x == id then return true end end end end
  return false
end
FIRE("MAIL_SHOW")
CALL("/som (direct routes)", SLASH, "all")
RUNTIMERS()
CHECK("direct: lockbox to the rogue", sentTo("Sly Fingers", 4634))
CHECK("direct: cloth to the tailor", sentTo("Needle Worth", 14256))
CHECK("direct: the rest to the bank", sentTo("Bank Keeper", 700))
CHECK("journal: acc-route-direct", journaled("acc-route-direct"))

-- Minimum stack (default 50%): 5 of a 20 stack stays, 15 of a 20 stack goes; at 0 any amount goes.
for i = 1, 20 do BAGS[0][i] = nil end
MAX_STACK[14256], MAX_STACK[2589] = 20, 20
bag(1, 14256, { stackCount = 5 }); bag(2, 2589, { stackCount = 8 }); bag(3, 2589, { stackCount = 7 })
n = #SENT
CALL("/som (minimum stack)", SLASH, "all")
RUNTIMERS()
CHECK("min stack: 25% of a stack stays", BAGS[0][1] ~= nil)
CHECK("min stack: two stacks adding up to 75% go", BAGS[0][2] == nil and BAGS[0][3] == nil)
SLASH("minstack 0")
CHECK("min stack: /som minstack 0 sets any amount", StandingOrdersMailDB.minStack == 0)
CALL("/som (any amount)", SLASH, "all")
RUNTIMERS()
CHECK("min stack: at 0 the small stack goes too", BAGS[0][1] == nil)
SLASH("minstack 50")
MAX_STACK[14256], MAX_STACK[2589] = nil, nil

-- Custodian 1.2.0's Disenchant mark reads as no mark (Normal): marked mode leaves it. A copy's own mark
-- (per-copy marks, GetSlotLevel) counts over the item's.
if StandingOrdersCustodian and StandingOrdersCustodian.LEVELS.DISENCHANT then
  for i = 1, 20 do BAGS[0][i] = nil end
  CUS_LEVELS[9001] = StandingOrdersCustodian.LEVELS.DISENCHANT
  bag(1, 9001)
  StandingOrdersCustodian.GetSlotLevel = function(b, s)
    if b == 0 and s == 2 then return StandingOrdersCustodian.LEVELS.MAIL end -- this copy's enchant is marked Mail
    return StandingOrdersCustodian.GetLevel(BAGS[b][s].itemID)
  end
  bag(2, 9002)
  CALL("/som marked (Disenchant and per-copy marks)", SLASH, "marked")
  RUNTIMERS()
  CHECK("disenchant: marked mode leaves a Disenchant item (no mark to Mail)", BAGS[0][1] ~= nil)
  CHECK("per-copy: a copy marked Mail by its enchant goes", BAGS[0][2] == nil)
  StandingOrdersCustodian.GetSlotLevel = nil
  CUS_LEVELS[9001] = nil
  BAGS[0][1] = nil
end

-- Through the bank: this character is the bank and forwards routed items only.
SLASH("model hub")
StandingOrdersMailDB.dest["Forever|Horde"] = { name = "Aldren Brightwater" }
bag(1, 4632); bag(2, 701)
SLASH("route 4632 Sly Fingers")
n = #SENT
CALL("/som (bank forwards)", SLASH, "all")
RUNTIMERS()
CHECK("hub: the bank forwards the routed lockbox", sentTo("Sly Fingers", 4632) and #SENT == n + 1, #SENT - n)
CHECK("hub: the bank keeps unrouted items", BAGS[0][2] ~= nil)
CHECK("journal: acc-route-forward", journaled("acc-route-forward"))
SLASH("model direct")
bag(3, 4634)
n = #SENT
CALL("/som (bank, direct: never sends)", SLASH, "all")
RUNTIMERS()
CHECK("direct: the bank never forwards", #SENT == n, #SENT - n)
FIRE("MAIL_CLOSED")
StandingOrdersMailDB.dest["Forever|Horde"] = { name = "Bank Keeper" }

-- Levelling: the Tailoring window saves the materials of orange and yellow recipes, not grey ones.
FIRE("TRADE_SKILL_SHOW")
RUNTIMERS()
local mine = StandingOrdersMailDB.chars.Forever["Aldren Brightwater"]
CHECK("levelling: rank saved", mine.profs and mine.profs.Tailoring == 120, mine.profs and mine.profs.Tailoring)
CHECK("levelling: orange and yellow materials saved, grey left out", mine.needs and mine.needs.Tailoring[2592] and mine.needs.Tailoring[2321]
  and not mine.needs.Tailoring[2589])

-- Another character levelling Tailoring gets its material straight away (direct), ahead of the cloth master.
StandingOrdersMailDB.dest["Forever|Horde"] = { name = "Bank Keeper" }
chars["Low Tailor"] = { faction = "Horde", class = "PRIEST", level = 20, full = true, profs = { Tailoring = 60 }, needs = { Tailoring = { [2996] = true } } }
ITEM_CLASS[2996] = { 7, 5 }
SLASH("model direct")
for i = 1, 20 do BAGS[0][i] = nil end
bag(1, 2996); bag(2, 14256); bag(3, 2592)
FIRE("MAIL_SHOW")
n = #SENT
CALL("/som (levelling)", SLASH, "all")
RUNTIMERS()
CHECK("levelling: bolt to the levelling tailor", sentTo("Low Tailor", 2996))
CHECK("levelling: felcloth to the cloth master", sentTo("Needle Worth", 14256))
CHECK("levelling: this character keeps what its own recipes need", BAGS[0][3] ~= nil)
SLASH("routes")
CHECK("levelling: /som routes lists the need", CHAT_HAS("Tailoring %(levelling, 60%)"))
-- Forever has rulesets, not realms: the windows and chat show the ruleset from the game rules.
Enum = Enum or {}
Enum.GameRule = { PvPRuleset = 1, RPRuleset = 2, HardcoreRuleset = 3 }
C_GameRules = { IsGameRuleActive = function(r) return r == 1 or r == 2 end }
SLASH("routes")
CHECK("ruleset: shown instead of the realm", CHAT_HAS("Routes on RP%-PvP %("))
C_GameRules = nil; Enum.GameRule = nil
SLASH("model hub")
bag(1, 2996)
StandingOrdersMail:SetLevelling(false)
n = #SENT
CALL("/som (levelling off)", SLASH, "all")
RUNTIMERS()
CHECK("levelling off: the bolt goes the category's way (to the bank, hub)", sentTo("Bank Keeper", 2996))
StandingOrdersMail:SetLevelling(true)
FIRE("MAIL_CLOSED")

-- /played: asked once after login, without the chat frame printing it, and saved with the character.
CHECK("played: asked once after login", PLAYED_ASKED == 1, PLAYED_ASKED)
CHECK("played: the chat frame didn't get it", CHATFRAME_GOT_PLAYED == false)
CHECK("played: the chat frame listens again afterwards", ChatFrame1:IsEventRegistered("TIME_PLAYED_MSG") == true)
CHECK("played: saved", StandingOrdersMailDB.chars.Forever["Aldren Brightwater"].played == 3 * 86400)

-- Shared materials: Tailoring beats First Aid; between two tailors, the active one beats the parked one.
chars["Bandage Guy"] = { faction = "Horde", class = "PRIEST", level = 60, played = 5 * 86400, full = true, profs = { ["First Aid"] = 250 }, needs = { ["First Aid"] = { [4306] = true } } }
chars["Parked Tailor"] = { faction = "Horde", class = "MAGE", level = 20, played = 100 * 86400, full = true, profs = { Tailoring = 120 }, needs = { Tailoring = { [4306] = true, [2997] = true } } }
chars["Low Tailor"].level, chars["Low Tailor"].played = 20, 2 * 86400
chars["Low Tailor"].needs.Tailoring[2997] = true
SLASH("model direct")
for i = 1, 20 do BAGS[0][i] = nil end
bag(1, 4306); bag(2, 2997)
FIRE("MAIL_SHOW")
CALL("/som (shared materials)", SLASH, "all")
RUNTIMERS()
CHECK("shared: silk to a levelling tailor, not First Aid", sentTo("Parked Tailor", 4306) or sentTo("Low Tailor", 4306))
CHECK("shared: the active tailor beats the parked one", sentTo("Low Tailor", 2997))
SLASH("routes")
CHECK("shared: /som routes shows /played and idle time", CHAT_HAS("100.0 days played, 99.2 idle"))
FIRE("MAIL_CLOSED")
SLASH("model hub")

-- Other mail addons: Mail takes turns, and never sends their items.
SLASH("model hub")
for i = 1, 20 do BAGS[0][i] = nil end
bag(1, 700); bag(2, 701)
FIRE("MAIL_SHOW")
MAIL_BUSY = 3
n = #SENT
CALL("/som (another addon's mail command in flight)", SLASH, "all")
CHECK("turns: refused while another addon is busy", #SENT == n and CHAT_HAS("Another addon is busy with the mailbox"))
MAIL_BUSY = 0
FOREIGN[5] = 999
CALL("/som (another addon's items on the page)", SLASH, "all")
RUNTIMERS()
CHECK("turns: refused while the page holds another addon's items", #SENT == n and CHAT_HAS("already has items on it"))
FOREIGN = {}
FOREIGN_ON_ATTACH = 999
CALL("/som (another addon fills the page mid-letter)", SLASH, "all")
RUNTIMERS()
CHECK("turns: a letter with another addon's item isn't sent", #SENT == n and CHAT_HAS("keep them out of its letters"))
CHECK("turns: our items went back to the bags", BAGS[0][1] and not BAGS[0][1].isLocked)
FOREIGN = {}
CALL("/som (a mail command starts while the items settle)", SLASH, "all")
MAIL_BUSY = 2
RUNTIMERS()
CHECK("turns: waits for the other addon, then sends", #SENT == n + 1 and BAGS[0][1] == nil, #SENT - n)

-- The autopilot waits while another addon (Blackthornes Butler, say) has items on the Send Mail page.
bag(1, 702)
SLASH("auto all")
FIRE("MAIL_CLOSED")
FOREIGN[3] = 998
n = #SENT
FIRE("MAIL_SHOW")
C_Timer.After(3, function() FOREIGN = {} end) -- the other addon's letter goes out after a few seconds
RUNTIMERS()
CHECK("turns: the autopilot waited, then sent once the page was clear", #SENT == n + 1, #SENT - n)
SLASH("auto off")
FIRE("MAIL_CLOSED")

-- Forward after Open All: on the bank (through the bank), items taken from the inbox go on to their characters.
StandingOrdersMailDB.dest["Forever|Horde"] = { name = "Aldren Brightwater" }
SLASH("model hub")
SLASH("auto all")
for i = 1, 20 do BAGS[0][i] = nil end
bag(1, 701) -- unrouted: the bank keeps it
FIRE("MAIL_SHOW")
RUNTIMERS()
n = #SENT
bag(2, 4634) -- a lockbox arrives from the inbox (another addon's Open All)
FIRE("BAG_UPDATE_DELAYED")
MAIL_BUSY = 2 -- that addon is still taking mail
RUNTIMERS()
CHECK("arrivals: the bank forwards the new lockbox to the rogue", sentTo("Sly Fingers", 4634) and #SENT == n + 1, #SENT - n)
CHECK("arrivals: the unrouted item stays", BAGS[0][1] ~= nil)
FIRE("BAG_UPDATE_DELAYED")
RUNTIMERS()
CHECK("arrivals: nothing new, nothing sent", #SENT == n + 1, #SENT - n)
SLASH("auto off")
FIRE("MAIL_CLOSED")
StandingOrdersMailDB.dest["Forever|Horde"] = { name = "Bank Keeper" }

-- Mailbox buttons when another addon replaces the mail window.
local bar = StandingOrdersMailBar
local tick = bar and rawget(bar, "__s_OnUpdate")
MailFrame:Show()
FIRE("MAIL_SHOW")
CHECK("bar: under the mail window by default", bar and bar:IsShown() and bar.docked == true)
CHECK("bar: buttons stacked under the mail window, clear of its tabs", rawget(bar, "stacked") == true)
MailFrame:SetAlpha(0) -- ForeverMail and Kerzo Postal Suite make it invisible
CALL("bar: tick (mail window invisible)", tick, bar, 1)
CHECK("bar: floats when the mail window is invisible", bar.docked == false and bar:IsShown())
CHECK("bar: buttons side by side on the floating bar", rawget(bar, "stacked") == false)
MailFrame:SetAlpha(1); MailFrame:Hide() -- TradeSkillMaster hides it
CALL("bar: tick (mail window hidden)", tick, bar, 1)
CHECK("bar: floats when the mail window is hidden", bar.docked == false and bar:IsShown())
-- TradeSkillMaster's mail window: unnamed, listed in UISpecialFrames as "table: ...".
local tsmWin = STUB("TSMMailWindow")
rawset(tsmWin, "GetWidth", function() return 800 end)
_G["table: 0x0001"] = tsmWin
table.insert(UISpecialFrames, 1, "table: 0x0001")
LOADED.TradeSkillMaster = true
tsmWin:Show()
CALL("bar: tick (TradeSkillMaster window)", tick, bar, 1)
CHECK("bar: sits on TradeSkillMaster's mail window", bar.tsm == tsmWin and bar.docked == false and bar:IsShown())
tsmWin:Hide()
CALL("bar: tick (TradeSkillMaster window closed)", tick, bar, 1)
CHECK("bar: floats again without it", rawget(bar, "tsm") == nil and bar:IsShown())
LOADED.TradeSkillMaster = nil; table.remove(UISpecialFrames, 1); _G["table: 0x0001"] = nil
CALL("bar: drag it", rawget(bar, "__s_OnDragStop"), bar)
CALL("bar: tooltip", rawget(bar, "__s_OnEnter"), bar)
MailFrame:Show()
CALL("bar: tick (mail window back)", tick, bar, 1)
CHECK("bar: back under the mail window", bar.docked == true)
CHECK("bar: stacked again under the mail window", rawget(bar, "stacked") == true)
FIRE("MAIL_CLOSED")
CHECK("bar: hidden when the mailbox closes", not bar:IsShown())
MailFrame:Hide()
-- Walking away on Forever: only PLAYER_INTERACTION_MANAGER_FRAME_HIDE (MailInfo), no MAIL_CLOSED.
Enum = Enum or {}
Enum.PlayerInteractionType = Enum.PlayerInteractionType or { MailInfo = 17, Merchant = 5 }
FIRE("MAIL_SHOW")
MailFrame:Hide()
CALL("bar: tick (walked away)", tick, bar, 1)
FIRE("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Enum.PlayerInteractionType.Merchant)
CHECK("bar: a merchant closing leaves it", bar:IsShown())
FIRE("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", Enum.PlayerInteractionType.MailInfo)
CHECK("bar: hidden when you walk away from the mailbox", not bar:IsShown())
CHECK("bar: stays hidden after closing", not StandingOrdersMailBar:IsShown())
CALL("bar: tick after closing", tick, bar, 1)
CHECK("bar: the tick does not bring it back", not bar:IsShown())

-- The settings window lists the mail addons Mail works with: green with a check when loaded.
INSTALLED.TradeSkillMaster, LOADED.TradeSkillMaster, INSTALLED.Posty_Forever = true, true, true
StandingOrdersMail:ShowSettings()
local works = StandingOrdersMailSettingsFrame.works
CHECK("works with: TradeSkillMaster on, with a check", works[1]:GetText():find("ff33ff99TradeSkillMaster") and works[1]:GetText():find("ReadyCheck%-Ready"))
CHECK("works with: Bulk Mail not installed, gray", works[2]:GetText():find("ffbbbbbbBulk Mail"))
local posty
for _, fs in ipairs(works) do if fs:GetText():find("Posty") then posty = fs:GetText() end end
CHECK("works with: Posty installed but off, no check", posty and not posty:find("ReadyCheck") and not posty:find("ff33ff99"))
StandingOrdersMailSettingsFrame:Hide()

-- The routes window: model radios, a category button, suggestions, the item drop slot.
local rw = StandingOrdersMailRoutesFrame
CHECK("routes window: opened by /som routes", rw and rw:IsShown())
if rw then
  CALL("routes window: hub radio", rawget(rw.models.hub, "__s_OnClick"), rw.models.hub)
  CHECK("routes window: model set", StandingOrdersMail:GetModel() == "hub")
  CALL("routes window: levelling box", rawget(rw.levelling, "__s_OnClick"), rw.levelling)
  local cats = StandingOrdersMailDB.routes["Forever|Horde"].cats
  cats.herb = nil
  CALL("routes window: herb button (no menu API: steps through characters)", rawget(rw.cats.herb, "__s_OnClick"), rw.cats.herb)
  CHECK("routes window: herb routed to this character first", cats.herb == "Aldren Brightwater", cats.herb)
  cats.lockbox = nil
  CALL("routes window: use suggestions", rawget(rw.suggest, "__s_OnClick"), rw.suggest)
  CHECK("routes window: suggestion filled the lockbox route", cats.lockbox == "Sly Fingers", cats.lockbox)
  CURSOR_ITEM = 2589
  CALL("routes window: drop an item", rawget(rw.slot, "__s_OnClick"), rw.slot)
  CHECK("routes window: item route added", StandingOrdersMailDB.routes["Forever|Horde"].items[2589] == "Aldren Brightwater")
  CALL("routes window: remove an item route", rawget(rw.items[1].remove, "__s_OnClick"))
  CALL("routes window: close", rw.Hide, rw)
end

if StandingOrdersCustodian then
  CHECK("chat log: at basic, a line per letter", CHAT_HAS("Letter %d+ sent %(%d+ items%)%."))
end

-- The characters window: lists this realm's characters, forgets one with its x (2.2.20).
StandingOrdersMailDB.chars.Forever["Old Alt"] = { faction = "Horde", class = "WARRIOR", level = 12, full = true }
SLASH("alts")
local cw = StandingOrdersMailCharsFrame
CHECK("characters window: opened by /som alts", cw and cw:IsShown())
if cw then
  CHECK("characters window: this character first, without an x", cw.rows[1].text:GetText():find("Aldren Brightwater") and not cw.rows[1].forget:IsShown())
  local row
  for _, r in ipairs(cw.rows) do if r.forget.name == "Old Alt" then row = r end end
  CHECK("characters window: lists Old Alt with an x", row and row.forget:IsShown())
  if row then CALL("characters window: forget Old Alt", rawget(row.forget, "__s_OnClick")) end
  CHECK("characters window: Old Alt forgotten", StandingOrdersMailDB.chars.Forever["Old Alt"] == nil)
  CALL("characters window: close", cw.Hide, cw)
end
StandingOrdersMailDB.chars.Forever["Old Alt"] = { faction = "Horde", class = "WARRIOR", level = 12, full = true }
SLASH("forget Old Alt")
CHECK("/som forget: Old Alt forgotten", StandingOrdersMailDB.chars.Forever["Old Alt"] == nil)
CHECK("/som forget: refuses this character", (SLASH("forget Aldren Brightwater") or true) and StandingOrdersMailDB.chars.Forever["Aldren Brightwater"] ~= nil)
local sf = StandingOrdersMailSettingsFrame
if sf and rawget(sf, "chars") then
  CALL("settings: Characters... button", rawget(sf.chars, "__s_OnClick"))
  CHECK("settings: Characters... opens the window", StandingOrdersMailCharsFrame:IsShown())
  StandingOrdersMailCharsFrame:Hide()
else
  CHECK("settings: has a Characters... button", false)
end
if sf and rawget(sf, "logPick") then
  StandingOrdersMailDB.chatLog = nil -- off: the default
  CALL("settings: chat logging dropdown (no menu API: steps to the next level)", rawget(sf.logPick, "__s_OnClick"), sf.logPick)
  CHECK("settings: chat logging stepped from Off to Basic", StandingOrdersMailDB.chatLog == "basic", StandingOrdersMailDB.chatLog)
  CALL("settings: chat logging dropdown again", rawget(sf.logPick, "__s_OnClick"), sf.logPick)
  CHECK("settings: no Verbose on a release build, back to Off", StandingOrdersMailDB.chatLog == "off", StandingOrdersMailDB.chatLog)
else
  CHECK("settings: has a chat logging dropdown", false)
end

if SCENARIO == "mechanic" then
  local caps = MECH.registered.StandingOrders_Mail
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

-- Send PO (2.2.22): Standing Orders: Professional's crafting materials. Exact counts with a split stack, the
-- [SOP:] tag and a body that says what it's for, this character's own list kept, Custodian's marks first, the
-- bulk send not stopped for other players, one other player's crafter filled for review, a tier left out.
if StandingOrdersProfessional then
  FIRE("MAIL_CLOSED"); RUNTIMERS()
  local LINEN, THREAD, WOOL = 2589, 2320, 2592
  StandingOrdersMailDB.autopilot = "off"
  StandingOrdersMailDB.routes["Forever|Horde"] = { items = {}, cats = {} }
  StandingOrdersMailDB.levelling["Forever|Horde"] = false
  StandingOrdersMailDB.chars.Forever["Tailor Alt"] = { faction = "Horde", class = "MAGE", full = true }
  CUS_LEVELS[WOOL] = StandingOrdersCustodian.LEVELS.MAIL
  BAGS[0] = {}
  bag(1, LINEN, { stackCount = 20 }); bag(2, LINEN, { stackCount = 6 }); bag(3, THREAD, { stackCount = 10 }); bag(4, WOOL, { stackCount = 10 })
  PROF_NEEDS = { { to = "Tailor Alt", id = LINEN, count = 22 }, { to = "Tailor Alt", id = THREAD, count = 3 }, { to = "Tailor Alt", id = WOOL, count = 5 } }
  PROF_SHARED = { { to = "Guild Friend", id = THREAD, count = 4, shared = true } }
  FRIENDS = { "Guild Friend" }
  PROF_ENTRIES = { { crafter = "Aldren Brightwater", count = 2, reagents = { { id = THREAD, n = 1 } } } } -- keeps 2 Thread
  SENT = {}
  FIRE("MAIL_SHOW"); RUNTIMERS()
  local pb = StandingOrdersMailPOButton
  CHECK("send po panel: Professional handed its mail buttons over", PROF_HANDOFF == "Standing Orders: Mail", PROF_HANDOFF)
  CHECK("send po panel: beside the mail window, two crafters to mail", StandingOrdersMailPOPanel and StandingOrdersMailPOPanel:IsShown()
    and pb:GetText() == "Send PO (2)", pb and pb:GetText())
  StandingOrdersMailDB.po = StandingOrdersMailDB.po or {}
  StandingOrdersMailDB.po.rows = true
  NS.PO.RefreshPanel()
  local r1, r2 = StandingOrdersMailPORow1, StandingOrdersMailPORow2
  CHECK("send po panel: a row per crafter, yours first", r1:IsShown() and r1:GetText():find("Tailor") and r2:GetText():find("Guild"), r1:GetText())
  CALL("send po panel: click your crafter's row", rawget(r1, "__s_OnClick"), r1)
  RUNTIMERS()
  local l = SENT[1]
  CHECK("send po: one letter to your crafter", #SENT == 1 and l.to == "Tailor Alt", #SENT)
  CHECK("send po: exact counts, a stack split", l and l.counts[LINEN] == 22 and l.counts[THREAD] == 3, l and l.counts[LINEN])
  CHECK("send po: the split stack keeps the rest", BAGS[0][2] and BAGS[0][2].stackCount == 4 and not BAGS[0][2].isLocked)
  CHECK("send po: marked Wool waits for Mail marked (Custodian's marks first)", l and l.counts[WOOL] == nil)
  CHECK("send po: Professional's tag in the subject", l and l.subject:find("[SOP:t1]", 1, true) ~= nil, l and l.subject)
  CHECK("send po: the body says what it's for", l and (l.body or ""):find("Standing Orders: Professional", 1, true) ~= nil)
  CHECK("journal: acc-po-send", journaled("acc-po-send"))

  PROF_NEEDS, SENT = {}, {} -- Professional counted the letter
  SLASH("po"); RUNTIMERS()
  CHECK("send po everyone: another player's crafter is mailed, not held for review", #SENT == 1 and SENT[1].to == "Guild Friend"
    and SENT[1].counts[THREAD] == 4, #SENT)
  CHECK("send po: this character's own list kept 2 Thread", BAGS[0][3] and BAGS[0][3].stackCount == 3)

  PROF_SHARED, SENT = { { to = "Guild Friend", id = THREAD, count = 1, shared = true } }, {}
  SLASH("po Guild Friend"); RUNTIMERS()
  CHECK("send po one crafter: another player's letter is filled for you to send", #SENT == 0 and SendMailNameEditBox:GetText() == "Guild Friend", #SENT)
  CHECK("send po: the filled letter has the tag", SendMailSubjectEditBox:GetText():find("[SOP:t1]", 1, true) ~= nil)
  CHECK("journal: acc-po-fill", journaled("acc-po-fill"))
  ClearSendMail()
  SLASH("po skip friend on"); SENT = {}
  SLASH("po"); RUNTIMERS()
  CHECK("send po: a tier left out of the bulk send stays out", #SENT == 0, #SENT)
  SLASH("po skip friend off")

  PROF_SHARED, PROF_NEEDS = {}, { { to = "Tailor Alt", id = WOOL, count = 5 } }
  SLASH("po order 2"); SENT = {}
  SLASH("po own"); RUNTIMERS()
  CHECK("send po: with the marks after your characters, they get marked copies", #SENT == 1 and SENT[1].counts[WOOL] == 5, #SENT)
  SLASH("po order first")

  PROF_NEEDS, PROF_ENTRIES = {}, { { crafter = "Aldren Brightwater", count = 5, reagents = { { id = WOOL, n = 1 } } } }
  SENT = {}
  SLASH("marked"); RUNTIMERS()
  local wool = false
  for _, s in ipairs(SENT) do for _, id in ipairs(s.items) do if id == WOOL then wool = true end end end
  CHECK("mail marked: keeps the marked Wool this character's own list needs", not wool and BAGS[0][4] ~= nil)
  -- The autopilot: Send PO to your own characters only. With Custodian's marks after your characters it runs
  -- first, and Mail marked then leaves nothing your crafter gets (it already went).
  FIRE("MAIL_CLOSED"); RUNTIMERS()
  BAGS[0] = {}
  bag(1, WOOL, { stackCount = 10 }); bag(2, LINEN, { stackCount = 5 })
  PROF_ENTRIES = {}
  PROF_NEEDS = { { to = "Tailor Alt", id = WOOL, count = 4 } }
  PROF_SHARED = { { to = "Guild Friend", id = LINEN, count = 5, shared = true } }
  StandingOrdersMailDB.autopilot = "marked"
  SLASH("po auto on"); SLASH("po order 2")
  SENT = {}
  FIRE("MAIL_SHOW"); RUNTIMERS()
  CHECK("autopilot: Send PO first (a tier before the marks), then Mail marked", #SENT == 2 and SENT[1].to == "Tailor Alt"
    and SENT[1].counts[WOOL] == 4 and SENT[2].to == "Bank Keeper" and SENT[2].counts[WOOL] == 6, #SENT)
  local friend = false
  for _, s in ipairs(SENT) do if s.to == "Guild Friend" then friend = true end end
  CHECK("autopilot: never mails another player's crafter", not friend)
  CHECK("journal: acc-po-auto", journaled("acc-po-auto"))
  FIRE("MAIL_CLOSED"); RUNTIMERS()
  SLASH("po auto off"); SLASH("po order first")
  StandingOrdersMailDB.autopilot = "off"

  -- Marks held for a tier before them: Mail marked leaves the marked copies your crafter gets.
  bag(1, WOOL, { stackCount = 10 })
  PROF_NEEDS = { { to = "Tailor Alt", id = WOOL, count = 4 } }
  SLASH("po order 2"); SENT = {}
  FIRE("MAIL_SHOW"); RUNTIMERS()
  SLASH("marked"); RUNTIMERS()
  CHECK("order: Mail marked leaves the Wool a tier before the marks gets", #SENT == 0 and BAGS[0][1] ~= nil, #SENT)
  SLASH("po order first")

  -- Custodian's marks turned off in Mail: no Mail marked button, and it refuses; protection stays.
  StandingOrdersMailDB.use = { custodian = false }
  SLASH("po review on") -- any /som po setting refreshes the mailbox buttons
  CHECK("custodian's marks off: no Mail marked button", not StandingOrdersMailButton:IsShown())
  SENT = {}
  SLASH("marked"); RUNTIMERS()
  CHECK("custodian's marks off: Mail marked refuses", #SENT == 0 and CHAT_HAS("marks are off"), #SENT)
  StandingOrdersMailDB.use = nil
  CALL("/som po list", SLASH, "po list")
  -- /som po list names why a needed item gets no share: not in the bags; marked Mail with the marks first.
  local savedNeeds = PROF_NEEDS
  PROF_NEEDS = { { to = "Tailor Alt", id = 3577, count = 1 } }
  SLASH("po list")
  CHECK("po list: a needed item not in the bags says so", CHAT_HAS("for Tailor Alt: none in your bags"))
  bag(1, WOOL, { stackCount = 10 })
  PROF_NEEDS = { { to = "Tailor Alt", id = WOOL, count = 4 } }
  SLASH("po order first"); SLASH("po list")
  CHECK("po list: marked copies with the marks first go to the bank, and it says so", CHAT_HAS("marked Mail, so it goes to the bank first"))
  PROF_NEEDS = savedNeeds
  CHECK("/som help: lists /som po", (SLASH("help") or true) and CHAT_HAS("/som po %- Send PO"))
  CHECK("snapshot: Send PO on, Custodian's marks first", NS.Snapshot().po.on and NS.Snapshot().po.slot == 0)

  -- The Standing Orders window: integrations on and off, Send PO's autopilot, the marks' place, advanced options.
  SLASH("integrations")
  local iw = StandingOrdersMailIntegrationsFrame
  CHECK("standing orders window: opened by /som integrations", iw and iw:IsShown())
  if iw then
    local function click(cb, on) cb:SetChecked(on); rawget(cb, "__s_OnClick")(cb) end
    CHECK("standing orders window: Custodian and Professional on", iw.cus:GetChecked() and iw.prof:GetChecked())
    CHECK("standing orders window: advanced options hidden at first", not iw.review:IsShown() and not iw.tiers[1]:IsShown())
    click(iw.adv, true)
    CHECK("standing orders window: advanced shows review and the tiers", iw.review:IsShown() and iw.tiers[6]:IsShown())
    click(iw.tiers[6], false)
    CHECK("standing orders window: a tier left out of the bulk send", StandingOrdersMailDB.po.skip.guild == true)
    click(iw.tiers[6], true)
    CALL("standing orders window: the marks' place (no menu API: steps)", rawget(iw.slot, "__s_OnClick"), iw.slot)
    CHECK("standing orders window: the marks now after your characters in this guild", StandingOrdersMailDB.po.slot == 1, StandingOrdersMailDB.po.slot)
    StandingOrdersMailDB.po.slot = 0
    click(iw.auto, true)
    CHECK("standing orders window: Send PO autopilot on", StandingOrdersMailDB.po.auto == true)
    click(iw.auto, false)
    click(iw.prof, false)
    CHECK("standing orders window: Professional off hides Send PO", not NS.PO.On() and not StandingOrdersMailPOPanel:IsShown())
    click(iw.prof, true)
    CHECK("standing orders window: Professional back on", NS.PO.On() and StandingOrdersMailDB.use.professional == nil)
    click(iw.cus, false)
    CHECK("standing orders window: Custodian's marks off", StandingOrdersMailDB.use.custodian == false and not NS.PO.MarksOn())
    click(iw.cus, true)
    click(iw.adv, false)
    iw:Hide()
  end
  FIRE("MAIL_CLOSED"); RUNTIMERS()
  CHECK("send po panel: hidden once the mailbox closes", not StandingOrdersMailPOPanel:IsShown())
else
  SLASH("po")
  CHECK("send po without Professional: says it isn't installed", CHAT_HAS("Professional isn't installed"))
end

-- Demo groundwork: one guard refuses every send, the saved data is swapped for made-up data and put back,
-- the mailbox buttons count made-up bags, windows show DEMO, and opening a mailbox ends the demo first.
FIRE("MAIL_CLOSED"); RUNTIMERS()
do
  local r = NS.SelfTest.Run("demoguard")
  CHECK("demo: self-test, every send refused", r.passed, r.message)
  local realDB = StandingOrdersMailDB
  local realDest = realDB.dest["Forever|Horde"] and realDB.dest["Forever|Horde"].name
  CHECK("demo: starts", NS.Demo.Start() and NS.demo)
  CHECK("demo: made-up bank, saved data untouched", StandingOrdersMailDB == realDB and NS.DB() ~= realDB
    and NS.DB().dest["Forever|Horde"].name == "Demo Bank" and (realDB.dest["Forever|Horde"] and realDB.dest["Forever|Horde"].name) == realDest)
  SENT = {}
  SLASH("all")
  CHECK("demo: /som all refused, nothing sent", #SENT == 0 and CHAT_HAS("Not in the demo"))
  NS.DB().chatLog = "verbose"
  StandingOrdersMail:ShowSettings()
  CHECK("demo: settings window counts made-up bags", StandingOrdersMailSettingsFrame:IsShown()
    and StandingOrdersMailSettingsFrame.count:GetText():find("5 stacks with Mail marked, 9 with Mail all"), StandingOrdersMailSettingsFrame.count:GetText())
  FIRE("MAIL_SHOW"); RUNTIMERS()
  CHECK("demo: a mailbox ends it, real data back", not NS.demo and NS.DB() == realDB and realDB.chatLog ~= "verbose"
    and CHAT_HAS("you opened a mailbox"))
  FIRE("MAIL_CLOSED"); RUNTIMERS()
end
CHECK("journal: sm-demo-guard", journaled("sm-demo-guard"))

-- The demo tour (/som demo): every step opens its window, the panel and the DEMO marker show, nothing is sent,
-- the bar floats with made-up counts, and End tour puts everything back.
do
  local realDB = StandingOrdersMailDB
  SENT = {}
  SLASH("demo")
  CHECK("tour: starts at step 1 with the panel", NS.demo and NS.Demo.Step() == 1 and StandingOrdersMailTour and StandingOrdersMailTour:IsShown())
  CHECK("tour: the mailbox bar floats with made-up counts", StandingOrdersMailBar:IsShown() and StandingOrdersMailAllButton:GetText() == "Mail all (9)",
    StandingOrdersMailAllButton:GetText())
  CHECK("tour: step text in chat", CHAT_HAS("Tour 1/" .. #NS.Demo.STEPS))
  CALL("tour: click Mail all on the bar", rawget(StandingOrdersMailAllButton, "__s_OnClick"), StandingOrdersMailAllButton, "LeftButton")
  RUNTIMERS()
  CHECK("tour: the bar's button sends nothing", #SENT == 0 and CHAT_HAS("Not in the demo"))
  for i = 2, #NS.Demo.STEPS do
    SLASH("demo next")
    local s = NS.Demo.STEPS[i]
    local f = s.frame and _G[s.frame]
    CHECK("tour: step " .. i .. " (" .. s.key .. ") opens its window", NS.Demo.Step() == i and (not s.frame or (f and f:IsShown())), s.key)
  end
  CHECK("tour: the bar hides after its step", not StandingOrdersMailBar:IsShown())
  SLASH("demo back")
  CHECK("tour: back", NS.Demo.Step() == #NS.Demo.STEPS - 1)
  SLASH("demo routes")
  CHECK("tour: jump to a step", NS.Demo.STEPS[NS.Demo.Step()].key == "routes" and StandingOrdersMailRoutesFrame:IsShown())
  local row = StandingOrdersMailRoutesFrame.items and StandingOrdersMailRoutesFrame.items[1]
  if row and row.line.id then rawget(row.line, "__s_OnEnter")(row.line) end
  CHECK("tour: a routed item's tooltip holds no real item", row and row.line.id and select(2, GameTooltip:GetItem()) == nil)
  SLASH("demo warning")
  CHECK("tour: the warning step names someone who isn't yours", StandingOrdersMailSettingsFrame:IsShown()
    and StandingOrdersMailSettingsFrame.warning:GetText():find("Sample Stranger", 1, true) ~= nil)
  SLASH("demo routes")
  CHECK("tour: other steps send to the demo's bank again", StandingOrdersMailSettingsFrame.warning:GetText() == "")
  SLASH("demo alts")
  local cwd = StandingOrdersMailCharsFrame
  CHECK("tour: this character has a made-up name in the demo", cwd and cwd.rows[1].text:GetText():find("Ellie Thornbury") and not cwd.rows[1].text:GetText():find("Aldren Brightwater"), cwd and cwd.rows[1].text:GetText())
  SLASH("demo bogus")
  CHECK("tour: unknown step", CHAT_HAS("No demo step 'bogus'"))
  SLASH("demo off")
  CHECK("tour: off puts your data back and closes its windows", not NS.demo and NS.DB() == realDB and not StandingOrdersMailTour:IsShown()
    and not StandingOrdersMailRoutesFrame:IsShown() and CHAT_HAS("Demo ended"))
  CHECK("tour: off gives this character its real name back", NS.M.Me() == "Aldren Brightwater", (NS.M.Me()))
  CHECK("tour: nothing mailed", #SENT == 0)
  SLASH("help")
  CHECK("tour: /som help lists demo", CHAT_HAS("/som demo"))
end

-- Screenshot mode (dev builds: DemoShots.lua): hides the DEMO marker and the tour panel, and back.
do
  SLASH("demo shots")
  CHECK("shots: needs the demo first", CHAT_HAS("Start the demo first"))
  SLASH("demo")
  SLASH("demo shots")
  CHECK("shots: panel hidden", NS.demoShots and not StandingOrdersMailTour:IsShown())
  SLASH("demo next")
  CHECK("shots: next keeps the panel hidden", NS.Demo.Step() == 2 and not StandingOrdersMailTour:IsShown())
  SLASH("demo shots")
  CHECK("shots: off brings the panel back", not NS.demoShots and StandingOrdersMailTour:IsShown())
  SLASH("demo off")
end

-- Welcome and What's new (WhatsNew.lua): once per version after an upgrade, Welcome on a fresh install,
-- Take the tour starts the full tour, /som whatsnew shows it again; lastSeenVersion is saved on close.
do
  local db = StandingOrdersMailDB
  db.lastSeenVersion = nil
  NS.freshInstall = false
  NS.MaybeWhatsNew()
  local p = StandingOrdersMailWhatsNew
  CHECK("whats new: shows after an upgrade", p and p:IsShown() and p.heading:GetText() == "What's new" and p.body:GetText():find("/som demo"), p and p.body:GetText())
  CALL("whats new: Close", rawget(p.close, "__s_OnClick"), p.close)
  CHECK("whats new: lastSeenVersion saved on close", db.lastSeenVersion == "1.0.0" and not p:IsShown(), db.lastSeenVersion)
  NS.MaybeWhatsNew()
  CHECK("whats new: once per version", not p:IsShown())
  db.lastSeenVersion, NS.freshInstall = nil, true
  NS.MaybeWhatsNew()
  CHECK("welcome: on a fresh install", p:IsShown() and p.heading:GetText():find("Welcome"))
  CALL("welcome: Take the tour", rawget(p.tour, "__s_OnClick"), p.tour)
  CHECK("welcome: the tour starts at step 1, the saved version kept", NS.demo and NS.Demo.Step() == 1 and db.lastSeenVersion == "1.0.0"
    and NS.DB() ~= db)
  SLASH("demo off")
  NS.freshInstall = false
  SLASH("whatsnew")
  CHECK("whats new: /som whatsnew shows it again", p:IsShown() and p.body:GetText():find("0.3.0"))
  p:Hide()
  SLASH("help")
  CHECK("whats new: /som help lists it", CHAT_HAS("/som whatsnew"))
  local r = NS.SelfTest.Run("whatsnew")
  CHECK("whats new: self-test", r.passed, r.message)
end
CHECK("journal: sm-whatsnew", journaled("sm-whatsnew"))
