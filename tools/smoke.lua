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
do -- conjured items aren't bound, but can't be mailed
  CONJURED[777] = true
  bag(18, 777)
  local before = #SENT
  CALL("/som all (conjured)", SLASH, "all")
  RUNTIMERS()
  CHECK("conjured: never sent", BAGS[0][18] ~= nil and #SENT == before)
  CHECK("conjured: not counted on the button", StandingOrdersMailAllButton:GetText() == "Mail all (0)", StandingOrdersMailAllButton:GetText())
  bag(18, 778)
  StandingOrdersMail:RefreshAll()
  CHECK("conjured: an ordinary item in its place counts", StandingOrdersMailAllButton:GetText() == "Mail all (1)", StandingOrdersMailAllButton:GetText())
  BAGS[0][18] = nil
  StandingOrdersMail:RefreshAll()
end
CHECK("bank set: the button shows a count", StandingOrdersMailAllButton:GetText():find("%(%d+%)") ~= nil, StandingOrdersMailAllButton:GetText())
CALL("/som to clear", SLASH, "to clear")
CHECK("no destination: the button says no bank, not (0)", StandingOrdersMailAllButton:GetText() == "Mail all (no bank)", StandingOrdersMailAllButton:GetText())
do
  local lines, add = {}, rawget(GameTooltip, "AddLine")
  rawset(GameTooltip, "AddLine", function(_, t) lines[#lines + 1] = t end)
  CALL("no destination: tooltip", rawget(StandingOrdersMailAllButton, "__s_OnEnter"), StandingOrdersMailAllButton)
  rawset(GameTooltip, "AddLine", add)
  local text = table.concat(lines, "|")
  CHECK("no destination: the tooltip says to pick a bank", text:find("No bank character set for", 1, true) and not text:find("stacks to send", 1, true), text)
end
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
if StandingOrdersCustodian then -- Mail marked: a route says where a marked item goes, not that an unmarked one goes
  for i = 1, 20 do BAGS[0][i] = nil end
  bag(1, 4634); bag(2, 14256)
  CUS_LEVELS[14256] = StandingOrdersCustodian.LEVELS.MAIL
  local n = #SENT
  SLASH("marked"); RUNTIMERS()
  CHECK("marked, direct: an unmarked item with a route stays", BAGS[0][1] ~= nil)
  CHECK("marked, direct: a marked one goes to its route's character", BAGS[0][2] == nil and #SENT == n + 1 and SENT[#SENT].to == "Needle Worth")
  CUS_LEVELS[14256] = nil
end

-- Minimum stack (default 50%): 5 of a 20 stack stays, 15 of a 20 stack goes; at 0 any amount goes.
for i = 1, 20 do BAGS[0][i] = nil end
MAX_STACK[14256], MAX_STACK[2589] = 20, 20
bag(1, 14256, { stackCount = 5 }); bag(2, 2589, { stackCount = 8 }); bag(3, 2589, { stackCount = 7 })
n = #SENT
CALL("/som (minimum stack)", SLASH, "all")
RUNTIMERS()
CHECK("min stack: 25% of a stack stays", BAGS[0][1] ~= nil)
CHECK("min stack: two stacks adding up to 75% go", BAGS[0][2] == nil and BAGS[0][3] == nil)
-- Held back: said after each click, and the third in a row offers to send anyway (that click counted as the first).
do
  local function prompts() local k = 0 for _, p in ipairs(POPUPS) do if p.which == "SOM_IGNORE_MIN" then k = k + 1 end end return k end
  CHECK("held back: said after a send", CHAT_HAS("1 stack not sent: it doesn't meet your 50%% minimum stack size"))
  local sent, start = #SENT, prompts()
  SLASH("all"); RUNTIMERS()
  CHECK("held back: no prompt on the second click", prompts() == start)
  SLASH("all"); RUNTIMERS()
  CHECK("held back: the third click asks", prompts() == start + 1 and #SENT == sent, prompts() - start)
  SLASH("all"); RUNTIMERS()
  CHECK("held back: asked once, then three more clicks", prompts() == start + 1)
  FIRE("MAIL_CLOSED"); FIRE("MAIL_SHOW")
  SLASH("all"); SLASH("all"); RUNTIMERS()
  CHECK("held back: a new mailbox visit starts over", prompts() == start + 1)
  SLASH("all"); RUNTIMERS()
  CHECK("held back: and asks on its third click", prompts() == start + 2)
  CALL("held back: Send anyway", StaticPopupDialogs.SOM_IGNORE_MIN.OnAccept, nil, POPUPS[#POPUPS].data)
  RUNTIMERS()
  CHECK("held back: Send anyway sends it, the setting stays", BAGS[0][1] == nil and #SENT == sent + 1 and StandingOrdersMailDB.minStack ~= 0)
  bag(1, 14256, { stackCount = 5 })
  SLASH("all"); RUNTIMERS()
  CHECK("held back: the next send keeps the minimum again", BAGS[0][1] ~= nil and #SENT == sent + 1)
end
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
if StandingOrdersCustodian then
  bag(1, 4632)
  SLASH("marked"); RUNTIMERS()
  CHECK("hub: the bank forwards with Mail marked too (mail taken has no mark)", BAGS[0][1] == nil and BAGS[0][2] ~= nil)
end
SLASH("model direct")
bag(3, 4634)
n = #SENT
CALL("/som (bank, direct: never sends)", SLASH, "all")
RUNTIMERS()
CHECK("direct: the bank never forwards", #SENT == n, #SENT - n)
FIRE("MAIL_CLOSED")
StandingOrdersMailDB.dest["Forever|Horde"] = { name = "Bank Keeper" }

-- Levelling routes moved to Standing Orders: Professional: the profession window saves nothing, old levelling
-- needs route nothing (the bolt goes the category's way), and /played is never asked.
FIRE("TRADE_SKILL_SHOW")
RUNTIMERS()
local mine = StandingOrdersMailDB.chars.Forever["Aldren Brightwater"]
CHECK("no levelling: the profession window saves no materials", mine.needs == nil)
chars["Low Tailor"] = { faction = "Horde", class = "PRIEST", level = 20, full = true, profs = { Tailoring = 60 }, needs = { Tailoring = { [2996] = true } } }
ITEM_CLASS[2996] = { 7, 5 }
SLASH("model direct")
for i = 1, 20 do BAGS[0][i] = nil end
bag(1, 2996); bag(2, 14256)
FIRE("MAIL_SHOW")
CALL("/som (no levelling routes)", SLASH, "all")
RUNTIMERS()
CHECK("no levelling: the bolt doesn't go to the levelling tailor", not sentTo("Low Tailor", 2996))
CHECK("no levelling: felcloth still goes to the cloth master", sentTo("Needle Worth", 14256))
-- Forever has rulesets, not realms: the windows and chat show the ruleset from the game rules.
Enum = Enum or {}
Enum.GameRule = { PvPRuleset = 1, RPRuleset = 2, HardcoreRuleset = 3 }
C_GameRules = { IsGameRuleActive = function(r) return r == 1 or r == 2 end }
SLASH("routes")
CHECK("ruleset: shown instead of the realm", CHAT_HAS("Routes on RP%-PvP %("))
C_GameRules = nil; Enum.GameRule = nil
CHECK("no levelling: /som routes lists no levelling characters", not CHAT_HAS("levelling, 60"))
CHECK("no levelling: /played is never asked", (PLAYED_ASKED or 0) == 0, PLAYED_ASKED)
FIRE("MAIL_CLOSED")
SLASH("model hub")

local rw = StandingOrdersMailRoutesFrame
CHECK("routes window: opened by /som routes", rw and rw:IsShown())
if rw then
  CALL("routes window: hub radio", rawget(rw.models.hub, "__s_OnClick"), rw.models.hub)
  CHECK("routes window: model set", StandingOrdersMail:GetModel() == "hub")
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

-- LagLens (LagLensReports.lua): with it, Mail counts its scans, refreshes and letters, marks sends, and reports
-- only booleans and modes; without it, nothing calls it and nothing breaks.
if SCENARIO == "mechanic" then
  local c = LAGLENS.counts
  CHECK("laglens: bag scans and refreshes counted", (c["StandingOrders_Mail:bagscan"] or 0) > 0 and (c["StandingOrders_Mail:refresh"] or 0) > 0)
  CHECK("laglens: letters counted, sends marked", (c["StandingOrders_Mail:letter"] or 0) > 0 and table.concat(LAGLENS.marks, "|"):find("StandingOrders_Mail:send started", 1, true) ~= nil,
    table.concat(LAGLENS.marks, "|"))
  -- The first send: the click picks nothing up. Its letter takes 12 items of 10.4 ms, one per frame, and is marked once,
  -- with the sum and the longest frame; the 13th in the next letter isn't.
  local marks = table.concat(LAGLENS.marks, "|")
  CHECK("laglens: a letter says how it was spread, and no frame was slow", marks:find("StandingOrders_Mail:letter 125ms in 12 frames, worst 10: pickup 120, attach 5", 1, true)
    and not marks:find(":slow ", 1, true), marks)
  CHECK("laglens: a quick letter isn't marked", not marks:find("letter 10ms", 1, true))
  local before, sum = #LAGLENS.marks, {}
  for _, s in ipairs({ 0.012, 0.024, 0.061, 0.005 }) do NS.LagTimed(sum, function() PRECISE = PRECISE + s; NS.LagLap("pickup") end) end
  NS.LagSum("letter", sum)
  sum = {} -- and a letter with one item
  NS.LagTimed(sum, function() PRECISE = PRECISE + 0.03; NS.LagLap("attach") end)
  NS.LagSum("letter", sum)
  marks = table.concat(LAGLENS.marks, "|", before + 1)
  CHECK("laglens: only a letter's first slow step is marked at once", marks == "StandingOrders_Mail:slow item 24ms: pickup 24|"
    .. "StandingOrders_Mail:letter 102ms in 4 frames, worst 61: pickup 102|"
    .. "StandingOrders_Mail:slow item 30ms: attach 30|StandingOrders_Mail:letter 30ms in 1 frame, worst 30: attach 30", marks)
  before = #LAGLENS.marks
  NS.LagTimed("click", function()
    for i = 1, 12 do PRECISE = PRECISE + 0.1 + i / 1000; NS.LagLap("part" .. i) end
  end)
  local text = LAGLENS.marks[#LAGLENS.marks] or ""
  CHECK("laglens: one mark, slowest first, within 60 characters", #LAGLENS.marks == before + 1 and text:find(": part12 112, part11 111", 1, true)
    and #text - #"StandingOrders_Mail:" <= 60, text)
  pcall(NS.LagTimed, "click", function() error("x") end)
  CLOCK = CLOCK + 1
  NS.LagTimed("click", function() PRECISE = PRECISE + 0.05 end)
  text = LAGLENS.marks[#LAGLENS.marks]
  CHECK("laglens: an error in one click doesn't stop the next one's report", text == "StandingOrders_Mail:slow click 50ms: rest 50", text)
  local fn = LAGLENS.providers["StandingOrders_Mail"]
  local t = fn and fn("snapshot")
  local clean = type(t) == "table"
  for k, v in pairs(t or {}) do
    if not (k == "mailOpen" or k == "sending" or k == "poSending" or k == "autopilot" or k == "demo") then clean = false end
    if type(v) == "string" and not (v == "off" or v == "marked" or v == "all") then clean = false end
    if type(v) ~= "string" and type(v) ~= "boolean" then clean = false end
  end
  CHECK("laglens: state is booleans and modes only (no names)", clean)
else
  CHECK("laglens: absent, nothing registered", LagLens == nil and next(LAGLENS.providers) == nil)
end

-- Letters take time to fill, to settle and to go (FRAMES). Whatever happens meanwhile, every item ends in exactly one
-- letter to the right character or stays in the bags.
do
  SLASH("auto off"); SLASH("model hub")
  StandingOrdersMailDB.routes["Forever|Horde"] = { items = {}, cats = {} }
  if StandingOrdersProfessional then PROF_NEEDS, PROF_SHARED, PROF_ENTRIES = {}, {}, {} end
  local function open() FIRE("MAIL_SHOW"); SLASH("all") end
  local function close() FIRE("MAIL_CLOSED"); ClearSendMail() end -- the game puts the attachments back
  local function send(n, id) -- items 1001, 1002, ... (or n stacks of one) in slots 1 to n, and a click on Mail all
    close(); RUNTIMERS()
    BAGS[0], SENT, CHAT, ATTACHES = {}, {}, {}, {}
    for i = 1, n do bag(i, id or 1000 + i) end
    open()
  end
  -- Each of the n items is there once: `sent` of them in letters to the bank, the rest in the bags and not locked. No
  -- frame put two on a letter, and the send is over.
  local function tidy(n, sent)
    local seen, gone, ok = {}, 0, not StandingOrdersMail:IsSending()
    for _, l in ipairs(SENT) do
      ok = ok and l.to == "Bank Keeper" and #l.items > 0
      for _, id in ipairs(l.items) do seen[id], gone = (seen[id] or 0) + 1, gone + 1 end
    end
    for _, info in pairs(BAGS[0]) do seen[info.itemID] = (seen[info.itemID] or 0) + 1; ok = ok and not info.isLocked end
    for i = 1, n do ok = ok and seen[1000 + i] == 1 end
    for _, k in pairs(ATTACHES) do ok = ok and k == 1 end
    return ok and gone == sent, gone .. " sent in " .. #SENT .. " letters"
  end

  for _, n in ipairs({ 1, 7, 12, 13 }) do
    InCombatLockdown = function() return n == 7 end -- a fight changes nothing
    send(n)
    local click = CLOCK
    FRAMES(300)
    CHECK("letter of " .. n .. ": one item per frame, each sent once", tidy(n, n) and SENT[1].subject == ("Standing Orders: %d item%s"):format(math.min(n, 12), n == 1 and "" or "s"))
    CHECK("letter of " .. n .. ": goes 0.3 s after its last item", math.abs(SENT[1].at - click - 0.3 - math.min(n, 12) / 60) < 0.02, SENT[1].at - click)
  end
  InCombatLockdown = nil
  if SCENARIO == "mechanic" then -- slow bag scans: the click itself says where its time went, and so does the next letter's scan
    local slots, before = C_Container.GetContainerNumSlots, #LAGLENS.marks
    C_Container.GetContainerNumSlots = function(bag) PRECISE = PRECISE + 0.003; return slots(bag) end
    send(13); FRAMES(100)
    C_Container.GetContainerNumSlots = slots
    local marks = table.concat(LAGLENS.marks, "|", before + 1)
    CHECK("laglens: a slow click marks its slowest part", marks:find("^StandingOrders_Mail:send started|StandingOrders_Mail:slow click %d+ms: %a+ %d+"), marks)
    CHECK("laglens: a slow scan before a later letter marks its slowest part, too", marks:find("StandingOrders_Mail:slow scan %d+ms: collect %d+"), marks)
  end

  -- The bags change while a letter fills: the item in 5 moves, 6 and 7 swap, 8 is locked for a moment, the stack in 9
  -- grows, 10 is a soulbound copy now and 11 gets marked Locked. Those slots are left alone, and what may still go is in
  -- the next letter.
  send(12); FRAMES(3)
  local b, kept = BAGS[0], StandingOrdersCustodian and 2 or 1
  b[20], b[5], b[6], b[7] = b[5], nil, b[7], b[6]
  b[8].isLocked, b[9].stackCount, b[10].isBound = true, 3, true
  if StandingOrdersCustodian then CUS_LEVELS[1011] = StandingOrdersCustodian.LEVELS.LOCK end
  FRAMES(15); b[8].isLocked = nil; FRAMES(300)
  CHECK("bags change meanwhile: every item sent once, or kept", tidy(12, 12 - kept))
  CHECK("bags change meanwhile: a changed slot isn't touched, its item goes in the next letter", #SENT == 2 and #SENT[1].items == 7 - kept
    and #SENT[2].items == 5 and b[10] ~= nil, #SENT[1].items)
  if StandingOrdersCustodian then CUS_LEVELS[1011] = nil end

  send(12); FRAMES(4)
  SLASH("all"); SLASH("marked"); SLASH("po own") -- more clicks, on Send PO too
  SendMailNameEditBox:SetText("Somebody Else"); SendMailSubjectEditBox:SetText("Re: hello") -- you answer a letter
  SLASH("demo"); FRAMES(300)
  CHECK("more clicks, a typed recipient and the demo meanwhile: one letter, to the bank", tidy(12, 12) and #SENT == 1
    and SENT[1].subject == "Standing Orders: 12 items" and not NS.demo
    and not CHAT_HAS("already has items"), #SENT)
  send(7); FRAMES(3); StandingOrdersMailDB.dest["Forever|Horde"] = { name = "Tailor Alt" }; FRAMES(300)
  CHECK("another bank character meanwhile: what isn't on the letter yet goes to the new one", #SENT == 2 and SENT[1].to == "Bank Keeper" and #SENT[1].items == 3
    and SENT[2].to == "Tailor Alt" and #SENT[2].items == 4, #SENT)
  StandingOrdersMailDB.dest["Forever|Horde"] = { name = "Bank Keeper" }
  send(5); FRAMES(8); SendMail("Somebody Else", "Hello", ""); FRAMES(300) -- you type a name and click the game's own Send
  CHECK("you send the letter yourself meanwhile: Mail doesn't count it, and stops", #SENT == 1 and next(BAGS[0]) == nil and not StandingOrdersMail:IsSending()
    and CHAT_HAS("Couldn't attach any items") and not CHAT_HAS("Mailed"), #SENT)

  -- The mailbox closes before the letter goes (away 20 s: a loading screen), opens again and gets a click at once: the
  -- first send's timers do nothing in the second.
  for _, case in ipairs({ { n = 5, at = 0, away = 0 }, { n = 5, at = 8, away = 0 }, { n = 5, at = 8, away = 20 }, { n = 12, at = 5, away = 0 }, { n = 12, at = 5, away = 20 } }) do
    local label = ("closed at frame %d of a letter of %d, back after %d s: "):format(case.at, case.n, case.away)
    send(case.n); FRAMES(case.at); close()
    CHECK(label .. "nothing sent, nothing lost, and a red line says so", tidy(case.n, 0) and CHAT_HAS("UIERROR The mailbox closed"))
    CLOCK, CHAT = CLOCK + case.away, {}
    if case.away > 0 then FIRE("PLAYER_ENTERING_WORLD"); FRAMES(60) end
    open(); FRAMES(300)
    CHECK(label .. "one letter with everything, and no error", tidy(case.n, case.n) and #SENT == 1 and not CHAT_HAS("UIERROR")
      and not table.concat(LAGLENS.marks, "|"):find("in 17 frames", 1, true), CHAT[#CHAT]) -- 5 of the first letter and 12
  end

  -- The same in the half second between two letters, and while the server has the first one.
  send(13); FRAMES(45); close(); CHAT = {}; open(); FRAMES(300)
  CHECK("closed between two letters, back at once: the rest goes in one letter, and no error", tidy(13, 13) and #SENT == 2 and not CHAT_HAS("UIERROR"), CHAT[#CHAT])
  -- And while a letter waits: the next one or an empty one for your cursor, or a finished one for another addon's mail command.
  for _, case in ipairs({ { "TARGETING", at = 45 }, { "TARGETING", at = 0 }, { "MAIL_BUSY", at = 3 } }) do
    send(13); FRAMES(case.at); _G[case[1]] = 1000; FRAMES(45); close()
    TARGETING, MAIL_BUSY, CHAT = nil, 0, {}
    open(); FRAMES(300)
    CHECK(("closed while a letter waits (%s at frame %d), back at once: everything goes once, and no error"):format(case[1], case.at),
      tidy(13, 13) and #SENT == 2 and not CHAT_HAS("UIERROR"), CHAT[#CHAT])
  end
  send(13)
  for _ = 1, 60 do if #SENT == 0 then FRAMES(1) end end
  close(); FRAMES(300)
  CHECK("closed while the server has a letter: it counts, the rest stays, and a red line says so", tidy(13, 12) and CHAT_HAS("Mailed 12 stacks")
    and CHAT_HAS("UIERROR The mailbox closed"), #SENT)
  send(7); FRAMES(3); MAIL_BUSY = 2; FIRE("MAIL_FAILED"); FIRE("MAIL_SEND_SUCCESS"); FIRE("MAIL_SUCCESS"); FRAMES(300)
  CHECK("another addon's mail command meanwhile: the letter waits, and the server's answers to it aren't taken for its own", tidy(7, 7) and #SENT == 1 and not CHAT_HAS("UIERROR"), CHAT[#CHAT])

  -- Something put on the page by hand while the letter fills, in its next place or a later one (one more stack of what's
  -- on it, too), or while it waits for another addon's mail command: it never goes along. The page is cleared and the
  -- send stops.
  for _, case in ipairs({ { at = 3, place = 4 }, { at = 5, place = 12 }, { at = 5, place = 11, id = 1003 }, { at = 30, place = 12, busy = 1 } }) do
    send(7); FRAMES(1); MAIL_BUSY = case.busy or 0
    FRAMES(case.at - 1); FOREIGN[case.place] = case.id or 9999; FRAMES(300)
    CHECK(("by hand at frame %d in place %d: refused"):format(case.at, case.place), tidy(7, 0) and CHAT_HAS("Another addon put items") and next(FOREIGN) == nil, #SENT)
  end
  send(13); FRAMES(45); FOREIGN[1] = 9999; FRAMES(300)
  CHECK("by hand between two letters: stays on the page, and the send stops", tidy(13, 12) and CHAT_HAS("Another addon put items") and FOREIGN[1] == 9999, #SENT)
  local real, guarded = ClickSendMailItemButton, { [1003] = true }
  function ClickSendMailItemButton(i, clear) -- a guard (Custodian's) takes some off in the same call, or the game refuses one: it stays on the cursor
    real(i, clear)
    local id = select(2, GetSendMailItem(i))
    if not clear and guarded[id] then real(i, true); if guarded[id] == "refused" then CURSOR_ITEM = id end end
  end
  send(7); FRAMES(300)
  CHECK("an item a guard takes off stays and isn't tried again, the others go", tidy(7, 6) and #SENT == 1 and CHAT_HAS("Mailed 6 stacks"), #SENT)
  guarded[1003] = "refused"
  send(7); FRAMES(300)
  CHECK("an item the game refuses goes back to the bags, the others go", tidy(7, 6) and #SENT == 1 and CURSOR_ITEM == nil, #SENT)
  for i = 1, 12 do guarded[1000 + i] = true end
  send(13); FRAMES(300)
  CHECK("a guard takes off a whole letter: its items stay, the rest goes", tidy(13, 1), #SENT)
  send(13); FRAMES(40); close(); ClickSendMailItemButton, CHAT = real, {}
  open(); FRAMES(300)
  CHECK("closed after a letter that a guard emptied, back at once: everything goes once, and no error", tidy(13, 13) and #SENT == 2 and not CHAT_HAS("UIERROR"), CHAT[#CHAT])

  -- Something on your cursor stays there: the letter goes with what it has, and the next one waits until the cursor is
  -- free.
  for _, case in ipairs({ { at = 20, on = 12 }, { at = 4, on = 4 }, { at = 0, on = 0 } }) do
    for _, what in ipairs({ "CURSOR_ITEM", "TARGETING" }) do
      send(13); FRAMES(case.at); _G[what] = 9999; FRAMES(300)
      local label = ("%s at frame %d: "):format(what, case.at)
      CHECK(label .. "left alone, the letter goes with its " .. case.on, _G[what] == 9999 and (SENT[1] and #SENT[1].items or 0) == case.on and #SENT < 2
        and StandingOrdersMail:IsSending(), #SENT)
      _G[what] = nil; FRAMES(300)
      CHECK(label .. "once it's gone, the rest goes", tidy(13, 13) and #SENT == 2, #SENT)
    end
  end
  TARGETING = true; send(3); FRAMES(1100)
  CHECK("held for 15 s: the send stops and says why", tidy(3, 0) and CHAT_HAS("Something stayed on your cursor"))
  SLASH("all"); FRAMES(300)
  CHECK("held for 15 s: the next click waits as long again", StandingOrdersMail:IsSending())
  TARGETING = nil; FRAMES(300)
  CHECK("held for 15 s: and then sends", tidy(3, 3))
  TARGETING = true; send(13); FRAMES(600); TARGETING = nil; FRAMES(45); TARGETING = true; FRAMES(600); TARGETING = nil; FRAMES(300)
  CHECK("held for 10 s before each of two letters: both go", tidy(13, 13) and #SENT == 2, #SENT)
  CURSOR_ITEM = 9999; send(2)
  CHECK("a click puts back what you hold, as before", CURSOR_ITEM == nil)
  SLASH("auto all"); FRAMES(300); close(); SENT, BAGS[0] = {}, {}; bag(1, 1001)
  CURSOR_ITEM = 9999; FIRE("MAIL_SHOW"); FRAMES(300)
  CHECK("autopilot: never drops what you hold", CURSOR_ITEM == 9999 and #SENT == 0 and StandingOrdersMail:IsSending())
  CURSOR_ITEM = nil; FRAMES(300)
  CHECK("autopilot: sends once your cursor is free", tidy(1, 1))
  close(); bag(1, 1001); MAIL_REFUSED = "no answer"; FIRE("MAIL_SHOW"); FRAMES(1100); MAIL_REFUSED = nil
  FIRE("BAG_UPDATE_DELAYED"); FRAMES(300)
  CHECK("autopilot: no answer from the server: the item is back, and it doesn't try again by itself", #SENT == 2 and not BAGS[0][1].isLocked, #SENT)
  SLASH("auto off")

  send(13); FRAMES(45); MAIL_BUSY = 1000; FRAMES(60)
  local early = GetSendMailItem(1)
  FRAMES(1000); MAIL_BUSY = 0
  CHECK("another addon's mail command for 15 s between two letters: the next one isn't started, and the send stops", not early and tidy(13, 12)
    and CHAT_HAS("kept the mailbox busy"), #SENT)
  send(7); FRAMES(2); MAIL_BUSY = 1000; FRAMES(1100); MAIL_BUSY = 0
  CHECK("another addon's mail command for 15 s: the send stops, every item is back", tidy(7, 0) and CHAT_HAS("kept the mailbox busy"))
  local money = GetMoney
  GetMoney = function() return 100 end
  send(7); FRAMES(300)
  GetMoney = money
  CHECK("not enough money for postage: nothing sent, every item is back", tidy(7, 0) and CHAT_HAS("Not enough money"))
  send(13, 1001); FRAMES(300)
  CHECK("13 stacks of one item: all go", next(BAGS[0]) == nil and #SENT == 2 and #SENT[1].items == 12, #SENT)
  send(12); MAIL_REFUSED = true; FRAMES(300); MAIL_REFUSED = nil
  local tries = #SENT
  SENT = {}
  CHECK("the server refuses the letter (a full mailbox): every item is back", tries == 1 and tidy(12, 0) and CHAT_HAS("didn't go through"), tries)
  send(12); MAIL_REFUSED = "no answer"; FRAMES(1100); MAIL_REFUSED = nil
  tries, SENT = #SENT, {}
  CHECK("the server never answers: after 15 s every item is back", tries == 1 and tidy(12, 0) and CHAT_HAS("No answer from the server"), tries)
  send(13); FRAMES(45); MAIL_REFUSED, TARGETING = "no answer", true; FRAMES(800); TARGETING = nil; FRAMES(200); MAIL_REFUSED = nil
  CHECK("the server never answers the second letter: the first one's 15 s don't end it", #SENT == 2 and StandingOrdersMail:IsSending(), #SENT)
  close()
end

-- Send PO's letters the same way: one stack per frame, and whatever happens meanwhile your crafter gets the exact count.
if StandingOrdersProfessional then
  local LINEN, b = 2589, nil
  StandingOrdersMailDB.chars.Forever["Tailor Alt"] = { faction = "Horde", class = "MAGE", full = true }
  FRIENDS = { "Guild Friend" }
  local function open(target) FIRE("MAIL_SHOW"); SLASH("po " .. (target or "own")) end
  local function close() FIRE("MAIL_CLOSED"); ClearSendMail() end
  -- Stacks of 40, 39, 38, ... in slots 1 to n (a plan takes the largest first), `count` of them needed, and a click on
  -- Send PO. friend: another player's crafter, whose letter is filled for you to send.
  local function po(n, count, friend)
    close(); RUNTIMERS()
    BAGS[0], SENT, CHAT, ATTACHES = {}, {}, {}, {}
    b = BAGS[0]
    for i = 1, n do bag(i, LINEN, { stackCount = 41 - i }) end
    PROF_NEEDS = friend and {} or { { to = "Tailor Alt", id = LINEN, count = count } }
    PROF_SHARED = friend and { { to = friend, id = LINEN, count = count, shared = true } } or {}
    open(friend)
  end
  -- `sent` went to your crafter and `left` stayed, not locked. No frame put two on a letter, and the send is over.
  local function exact(sent, left)
    local gone, kept, ok = 0, 0, not NS.PO.Sending()
    for _, l in ipairs(SENT) do gone, ok = gone + l.counts[LINEN], ok and l.to == "Tailor Alt" end
    for _, info in pairs(BAGS[0]) do kept, ok = kept + (info.itemID == LINEN and info.stackCount or 0), ok and not info.isLocked end
    for _, k in pairs(ATTACHES) do ok = ok and k == 1 end
    return ok and gone == sent and kept == left, gone .. " sent in " .. #SENT .. " letters, " .. kept .. " left"
  end
  -- For a letter left to you: how much is on it, and whether it filled one stack per frame.
  local function onLetter()
    local n, spread = 0, true
    for i = 1, 12 do n = n + (select(4, GetSendMailItem(i)) or 0) end
    for _, k in pairs(ATTACHES) do spread = spread and k == 1 end
    return n, spread and #SENT == 0 and not NS.PO.Sending()
  end

  InCombatLockdown = function() return true end -- a fight changes nothing
  po(13, 440)
  local click = CLOCK
  FRAMES(300)
  InCombatLockdown = nil
  CHECK("po letter: one stack per frame, the exact count, the last stack split", exact(440, 2))
  CHECK("po letter: 12 stacks, 0.3 s after the last one, then the rest", #SENT == 2 and #SENT[1].items == 12 and SENT[2].counts[LINEN] == 26
    and math.abs(SENT[1].at - click - 0.5) < 0.02, SENT[1].at - click)
  if SCENARIO == "mechanic" then
    local marks = table.concat(LAGLENS.marks, "|")
    CHECK("laglens: a po letter says how it was spread", marks:find("StandingOrders_Mail:po 125ms in 12 frames, worst 10: pickup 120, attach 5", 1, true), marks)
  end

  -- A stack of the plan changes while the letter fills: 200 are needed, slots 1 to 5 whole and 10 split from slot 6. The
  -- changed one isn't taken: the letter goes with those before it, and the next is planned from the bags as they are.
  -- Slot 9 has another item, as many as slot 5.
  local LEVELS = StandingOrdersCustodian.LEVELS
  for _, case in ipairs({
    { "moved", 154, 92, function() b[20], b[5] = b[5], nil end },
    { "another item in its slot", 154, 92, function() b[5], b[9] = b[9], b[5] end },
    { "grown", 154, 93, function() b[5].stackCount = 37 end },
    { "smaller", 154, 86, function() b[5].stackCount = 30 end },
    { "locked", 154, 92, function() b[5].isLocked = true end, function() b[5].isLocked = nil end },
    { "soulbound", 154, 92, function() b[5].isBound = true end },
    { "marked Locked", 154, 92, function() StandingOrdersCustodian.GetSlotLevel = function(_, s) return s == 5 and LEVELS.LOCK or 2 end end },
    { "marked Mail (the bank's)", 154, 92, function() StandingOrdersCustodian.GetSlotLevel = function(_, s) return s == 5 and LEVELS.MAIL or 2 end end },
    { "the one to split, smaller", 190, 62, function() b[6].stackCount = 5 end },
  }) do
    po(8, 200); bag(9, 1009, { stackCount = 36 })
    FRAMES(3); case[4](); FRAMES(15)
    if case[5] then case[5]() end
    FRAMES(300)
    StandingOrdersCustodian.GetSlotLevel = nil
    local ok, detail = exact(200, case[3])
    CHECK("a po stack changes meanwhile: " .. case[1], ok and #SENT == 2 and SENT[1].counts[LINEN] == case[2], detail)
  end
  StandingOrdersMailDB.use = { custodian = false }
  po(8, 200); FRAMES(3); StandingOrdersCustodian.GetSlotLevel = function() return LEVELS.MAIL end; FRAMES(300)
  StandingOrdersCustodian.GetSlotLevel, StandingOrdersMailDB.use = nil, nil
  CHECK("a po stack marked Mail meanwhile with Custodian's marks turned off: goes along", exact(200, 92) and #SENT == 1, #SENT)
  local cus, mail = NS.M.CUS, NS.M.MAIL_LEVEL
  NS.M.CUS, NS.M.MAIL_LEVEL = nil, nil; po(5, 180); FRAMES(300); NS.M.CUS, NS.M.MAIL_LEVEL = cus, mail
  CHECK("po letter with Professional but without Custodian: the same", exact(180, 10) and #SENT == 1, #SENT)

  for _, case in ipairs({ { at = 3, away = 0 }, { at = 10, away = 0 }, { at = 3, away = 20 } }) do
    local label = ("po letter closed at frame %d, back after %d s: "):format(case.at, case.away)
    po(5, 180); FRAMES(case.at); close()
    CHECK(label .. "nothing sent, nothing lost, and a red line says so", exact(0, 190) and CHAT_HAS("UIERROR The mailbox closed"))
    CLOCK, CHAT = CLOCK + case.away, {}
    if case.away > 0 then FIRE("PLAYER_ENTERING_WORLD"); FRAMES(60) end
    open(); FRAMES(300)
    CHECK(label .. "one letter with the exact count, none left to you, and no error", exact(180, 10) and #SENT == 1 and not CHAT_HAS("UIERROR")
      and not CHAT_HAS("Check it and click Send"), CHAT[#CHAT])
  end
  po(13, 440); FRAMES(50); close(); CHAT = {}; open(); FRAMES(300)
  CHECK("po letter, closed between two letters, back at once: the exact count, and no error", exact(440, 2) and #SENT == 2 and not CHAT_HAS("UIERROR"), CHAT[#CHAT])
  -- And while a letter waits: the next one for your cursor, an empty one for a new plan, or a finished one for another addon.
  for _, case in ipairs({ { "TARGETING", at = 50, wait = 45 }, { "TARGETING", at = 0, wait = 20 }, { "MAIL_BUSY", at = 2, wait = 45 } }) do
    po(13, 440); FRAMES(case.at); _G[case[1]] = 1000; FRAMES(case.wait); close()
    TARGETING, MAIL_BUSY, CHAT = nil, 0, {}
    open(); FRAMES(300)
    CHECK(("po letter, closed while it waits (%s at frame %d), back at once: the exact count, and no error"):format(case[1], case.at),
      exact(440, 2) and #SENT == 2 and not CHAT_HAS("UIERROR") and not CHAT_HAS("Check it and click Send"), CHAT[#CHAT])
  end
  po(13, 440)
  for _ = 1, 60 do if #SENT == 0 then FRAMES(1) end end
  close(); FRAMES(300)
  CHECK("po letter, closed while the server has it: it counts, the rest stays, and a red line says so", exact(414, 28) and CHAT_HAS("mailed 414 items")
    and CHAT_HAS("UIERROR The mailbox closed"), #SENT)
  po(5, 180); FRAMES(3); MAIL_BUSY = 2; FIRE("MAIL_FAILED"); FIRE("MAIL_SEND_SUCCESS"); FIRE("MAIL_SUCCESS"); FRAMES(300)
  CHECK("po letter, another addon's mail command meanwhile: it waits, and the server's answers to it aren't taken for its own", exact(180, 10) and #SENT == 1 and CHAT_HAS("mailed 180 items")
    and not CHAT_HAS("UIERROR"), CHAT[#CHAT])

  po(5, 180); FRAMES(3)
  SLASH("po own"); SLASH("all"); SLASH("demo") -- more clicks, on either sender
  SendMailNameEditBox:SetText("Somebody Else"); FRAMES(300)
  CHECK("po letter, more clicks (refused), a typed recipient and the demo meanwhile: one letter, to your crafter", exact(180, 10) and #SENT == 1 and not NS.demo
    and CHAT_HAS("Mail is already sending") and CHAT_HAS("Send PO is still sending"), #SENT)

  -- By hand, the same item too: refused, also while the finished letter waits for another addon's mail command.
  for _, case in ipairs({ { at = 3, place = 4, id = 9999 }, { at = 3, place = 5, id = LINEN }, { at = 30, place = 12, id = 9999, busy = 1 } }) do
    po(5, 180); FRAMES(1); MAIL_BUSY = case.busy or 0
    FRAMES(case.at - 1); FOREIGN[case.place] = case.id; FRAMES(300)
    CHECK(("po letter, by hand at frame %d in place %d: refused"):format(case.at, case.place), exact(0, 190) and CHAT_HAS("Another addon put items") and next(FOREIGN) == nil, #SENT)
  end
  po(13, 440); FRAMES(50); FOREIGN[1] = 9999; FRAMES(300)
  CHECK("po letter, by hand between two letters: stays on the page, and the send stops", exact(414, 28) and CHAT_HAS("page has items on it") and FOREIGN[1] == 9999, #SENT)
  po(5, 180); FRAMES(2); MAIL_BUSY = 1000; FRAMES(1100); MAIL_BUSY = 0
  CHECK("po letter: 15 s at most, then every stack is back", exact(0, 190) and CHAT_HAS("kept the mailbox busy"))

  for _, at in ipairs({ 3, 0 }) do
    for _, what in ipairs({ "CURSOR_ITEM", "TARGETING" }) do
      po(5, 180); FRAMES(at); _G[what] = 9999; FRAMES(300)
      local label = ("po letter, %s at frame %d: "):format(what, at)
      CHECK(label .. "left alone, the letter goes with its " .. at, _G[what] == 9999 and (SENT[1] and SENT[1].counts[LINEN] or 0) == (at == 3 and 117 or 0)
        and #SENT < 2 and NS.PO.Sending(), #SENT)
      _G[what] = nil; FRAMES(300)
      CHECK(label .. "once it's gone, the rest goes", exact(180, 10))
    end
  end
  TARGETING = true; po(5, 180); FRAMES(1100)
  CHECK("po letter, held for 15 s: the send stops and says why", exact(0, 190) and CHAT_HAS("Something stayed on your cursor"))
  SLASH("po own"); FRAMES(300)
  CHECK("po letter, held for 15 s: the next click waits as long again", NS.PO.Sending())
  TARGETING = nil; FRAMES(300)
  TARGETING = true; po(13, 440); FRAMES(600); TARGETING = nil; FRAMES(25); MAIL_BUSY = 34 -- asked every 0.3 s: 10 s
  for _ = 1, 1200 do if #SENT == 0 then FRAMES(1) end end
  TARGETING = true; FRAMES(600); TARGETING = nil; FRAMES(300)
  CHECK("po letter, waits of 10 s before it, once it's filled and before the next: both go", exact(440, 2) and #SENT == 2, #SENT)
  CURSOR_ITEM = 9999; po(5, 180)
  CHECK("a Send PO click puts back what you hold, as before", CURSOR_ITEM == nil)
  SLASH("po auto on"); po(5, 180); close(); RUNTIMERS()
  CURSOR_ITEM = 9999; FIRE("MAIL_SHOW"); FRAMES(300)
  CHECK("Send PO's autopilot: never drops what you hold", CURSOR_ITEM == 9999 and #SENT == 0 and NS.PO.Sending(), #SENT)
  CURSOR_ITEM = nil; FRAMES(300)
  CHECK("Send PO's autopilot: sends once your cursor is free", exact(180, 10))
  SLASH("po auto off")

  -- Another player's crafter: filled for you, whatever you typed meanwhile and whoever keeps the mailbox busy.
  po(5, 180, "Guild Friend"); FRAMES(2); MAIL_BUSY = 1000; SendMailNameEditBox:SetText("Somebody Else"); FRAMES(300); MAIL_BUSY = 0
  local n, fine = onLetter()
  CHECK("po letter for another player's crafter: filled, exact and not sent", fine and n == 180 and SendMailNameEditBox:GetText() == "Guild Friend", n)
  po(5, 180, "Guild Friend"); FRAMES(3); CURSOR_ITEM = 9999; FRAMES(300); CURSOR_ITEM = nil; FRAMES(300)
  n, fine = onLetter()
  CHECK("po letter for another player's crafter, something picked up: stays with what it has for you to check", fine and n == 117 and CHAT_HAS("Check it and click Send"), n)
  local real, money = ClickSendMailItemButton, GetMoney
  function ClickSendMailItemButton(i, clear) real(i, clear); if i == 3 and not clear then real(i, true); CURSOR_ITEM = LINEN end end -- the game doesn't take it
  po(5, 180); FRAMES(300)
  ClickSendMailItemButton = real
  n, fine = onLetter()
  CHECK("po letter the game didn't fully take: left for you to check, as before", fine and n == 142 and CHAT_HAS("attached what the game took") and CURSOR_ITEM == nil, n)
  CURSOR_ITEM = nil
  GetMoney = function() return 100 end
  po(5, 180); FRAMES(300)
  GetMoney = money
  CHECK("po letter, not enough money for postage: every stack is back", exact(0, 190) and CHAT_HAS("Not enough money"))
  po(5, 180); MAIL_REFUSED = true; FRAMES(300); MAIL_REFUSED = nil
  local tries = #SENT
  SENT = {}
  CHECK("po letter, the server refuses it (a full mailbox): every stack is back", tries == 1 and exact(0, 190) and CHAT_HAS("didn't go through"), tries)
  po(5, 180); MAIL_REFUSED = "no answer"; FRAMES(1100); MAIL_REFUSED = nil
  tries, SENT = #SENT, {}
  CHECK("po letter, the server never answers: after 15 s every stack is back", tries == 1 and exact(0, 190) and CHAT_HAS("No answer from the server"), tries)
  po(13, 440); FRAMES(45); MAIL_REFUSED, TARGETING = "no answer", true; FRAMES(800); TARGETING = nil; FRAMES(200); MAIL_REFUSED = nil
  CHECK("po letter, the server never answers the second one: the first one's 15 s don't end it", #SENT == 2 and NS.PO.Sending(), #SENT)
  close()
end
