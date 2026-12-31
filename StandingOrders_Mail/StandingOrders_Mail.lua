-- Standing Orders: Mail: mails items to one character (your bank alt), 12 to a letter. Two modes: only the items
-- Custodian has marked Mail, or everything that isn't soulbound (still skipping what Custodian protects).
-- "Mail marked" and "Mail all" buttons sit under the mailbox (each can be turned off), and the autopilot can
-- send either way when a mailbox opens.
-- The destination is kept per realm and faction. It's normally one of your alts (every character that
-- logs in with Standing Orders: Mail is remembered), but can be a guild member or any name, with a warning when it
-- isn't one of your characters.

-- Layout (Mechanic's layers): Core/*.lua is pure logic tested offline; this file is the WoW side
-- (events, sending, UI); Mechanic.lua hooks into the Mechanic dev hub when it's installed.

local ADDON, ns = ...
-- LagLens helpers (LagLensReports.lua) default to doing nothing: after an update and only a /reload, the game
-- hasn't read the new file yet, and every call below must still work.
local function NoLag() end
ns.LagCount, ns.LagMark, ns.LagProvide = ns.LagCount or NoLag, ns.LagMark or NoLag, ns.LagProvide or NoLag
ns.LagLap, ns.LagSum = ns.LagLap or NoLag, ns.LagSum or NoLag
ns.LagTimed = ns.LagTimed or function(_, fn, ...) return fn(...) end -- this one must still run the work
local Names, Select, Route, Compat, ChatLog = ns.Names, ns.Select, ns.Route, ns.Compat, ns.ChatLog
local MA = {}
_G.StandingOrdersMail = MA
ns.MA = MA

local CUS = _G.StandingOrdersCustodian -- loaded first when installed (## OptionalDeps: StandingOrders_Custodian)
local CUS_URL = "curseforge.com/wow/addons/standing-orders-custodian"
local NAME, CUS_NAME = "Standing Orders: Mail", "Standing Orders: Custodian"

-- Key Bindings (Bindings.xml): Options -> Key Bindings -> AddOns -> Standing Orders: Mail. A third way to send, beside
-- the mailbox buttons and /som marked|all; it works even with a button turned off.
BINDING_HEADER_STANDINGORDERSMAIL = NAME
BINDING_NAME_STANDINGORDERSMAIL_MARKED = "Mail marked"
BINDING_NAME_STANDINGORDERSMAIL_ALL = "Mail all"
BINDING_NAME_STANDINGORDERSMAIL_PO = "Send PO (Standing Orders: Professional's crafting materials)"
local ICON = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Icon" -- the project logo, 128x128 TGA
local ICON_TEXT = "|T" .. ICON .. ":16:16|t " -- the icon inline in tooltips
local C = C_Container
local NUM_BAGS = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 -- every equipped bag, a reagent bag included
local ATTACH_MAX = ATTACHMENTS_MAX_SEND or 12

-- Pacing: wait for attachments to land before sending, and for the server between letters.
local ATTACH_SETTLE, NEXT_LETTER, SERVER_TIMEOUT = 0.3, 0.5, 15

-- realm: the key characters, destinations and routes are saved under: the ruleset on Forever ("PvP",
-- "RP-PvE"...), else the realm name. realmName: what GetRealmName() says (empty or a server name on Forever).
local realm, realmName, me, faction
local db
local mailOpen = false

---------------------------------------------------------------------------------------------------
-- Output

local function Print(msg, ...)
  if select("#", ...) > 0 then msg = msg:format(...) end
  DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99" .. NAME .. "|r: " .. msg)
end

-- Test journal (wow-mod-dev): a short log in StandingOrdersMailDB of self-test results and key events, each with
-- the build's version and the release-checklist step it proves. tools/release-check.js reads it after
-- the game exits. Never store names in `info`: counts and results only.
local JOURNAL_MAX = 200
local VERSION = ((C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata)(ADDON, "Version") or "?"
function ns.Journal(step, ok, info)
  if not db then return end
  db.journal = db.journal or {}
  local j = db.journal
  j[#j + 1] = { t = time(), v = VERSION, step = step, ok = ok and true or false, info = info }
  while #j > JOURNAL_MAX do table.remove(j, 1) end
end
local Journal = ns.Journal

-- An item's tooltip. In the demo it's built by hand (name, quality color, a demo line): SetItemByID and
-- SetHyperlink let other addons add your real data (counts, characters), and demo items are never yours.
function ns.ItemTip(owner, id)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if ns.demo then
    GameTooltip:ClearLines()
    local Info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, quality -- nil until the client has the item cached: then it says "Item <id>"
    if Info then local n, _, q = Info(id); name, quality = n, q end
    local c = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    GameTooltip:SetText(name or ("Item " .. id), c and c.r or 1, c and c.g or 1, c and c.b or 1)
    GameTooltip:AddLine("Demo: a made-up route. Your own routed items show their full tooltip here.", 1, 0.5, 0.25, true)
  elseif GameTooltip.SetItemByID then GameTooltip:SetItemByID(id) else GameTooltip:SetHyperlink("item:" .. id) end
  GameTooltip:Show()
end


-- Demo mode (Demo.lua): made-up data in the real frames. ns.UseDB swaps the saved data for an in-memory copy,
-- so nothing done in the demo is saved. ns.DemoBlocked is the one guard where every send starts (the buttons,
-- keys, /som, Send PO and both autopilots), so nothing is ever mailed while the demo is on.
function ns.DemoBlocked(quiet)
  if not ns.demo then return false end
  ns.demoRefused = (ns.demoRefused or 0) + 1
  if not (quiet or ns.demoQuiet) then Print("Not in the demo: nothing is mailed. /som demo off ends it.") end
  return true
end
function ns.UseDB(t) db = t end
-- The demo shows a made-up name for this character too (Demo.lua), so no screenshot carries a real one; returns the old.
function ns.UseMe(name) local old = me; me = name; return old end
function ns.DB() return db end

-- Chat logging (wow-mod-dev ui.md §5): off, basic or verbose (Core/ChatLog.lua). Off is the default on every build;
-- the player's choice is saved (db.chatLog) and never reset (ChatLog.Upgrade saves basic once for older dev installs). Log("basic", ...) is for routine progress
-- lines, Debug(...) (verbose) for debugging detail. Features, warnings and replies to commands use Print, never Log.
-- Every line also goes to Mechanic's console when it's installed (ns.Log, see Mechanic.lua), whatever the level.
local DEV_FLAG = ((C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata)(ADDON, "X-Dev-Build") -- see Core/ChatLog
function ns.IsDevBuild(v) return ChatLog.IsDevBuild(v or VERSION, DEV_FLAG) end -- WhatsNew.lua
local function ChatLevel() return ChatLog.Level(db and db.chatLog) end
ns.ChatLevel = ChatLevel
local function Log(level, msg, ...)
  if select("#", ...) > 0 then msg = msg:format(...) end
  if ns.Log then ns.Log(msg) end
  if ChatLog.Shows(ChatLevel(), level) then
    Print(level == "verbose" and "|cff888888[verbose]|r %s" or "|cff888888%s|r", msg)
  end
end
local function Debug(msg, ...) Log("verbose", msg, ...) end
local LOG_TEXT = { off = "Off", basic = "Basic", verbose = "Verbose" }

local function Err(msg, ...)
  if select("#", ...) > 0 then msg = msg:format(...) end
  UIErrorsFrame:AddMessage(msg, 1, 0.2, 0.2)
  Print("|cffff4040%s|r", msg)
end

local function Warn(msg, ...)
  if select("#", ...) > 0 then msg = msg:format(...) end
  Print("|cffff8040%s|r", msg)
end

local MAIL_LEVEL = CUS and CUS.LEVELS and CUS.LEVELS.MAIL

-- Two ways to send, each its own mailbox button (turned on or off apart), and the autopilot picks one of
-- them or none: "marked" (items marked Mail in Standing Orders) and "all" (everything that isn't soulbound,
-- except Junk and what Standing Orders protects).
local MODE_TEXT = { marked = "Mail marked", all = "Mail all" }
local MODE_LONG = {
  marked = "items marked Mail in Standing Orders",
  all = "everything that isn't soulbound, except Junk and what Standing Orders protects",
}
-- The mode of the send in progress, or the last one. Collect and the messages read it.
local curMode = "marked"
local function Mode() return curMode end
-- Custodian's marks: its Mail level, unless they're turned off in Mail's Standing Orders window (db.use.custodian).
-- Off, Mail marked and its autopilot are gone; what Custodian guards stays guarded either way.
local function MarksOn() return MAIL_LEVEL ~= nil and not (db and db.use and db.use.custodian == false) end
-- The autopilot dropdown's choices, their labels and what each does. Mail marked needs Custodian's marks (MarksOn).
local AUTO_CHOICES = { "off", "marked", "all" }
local AUTO_TEXT = { off = "Off", marked = "Mail marked", all = "Mail all" }
local function AutoTip(v)
  if v == "off" then return "nothing happens by itself; send with the mailbox buttons." end
  local why = ""
  if v == "marked" and not MAIL_LEVEL then why = " Needs " .. CUS_NAME .. " with a Mail level."
  elseif v == "marked" and not MarksOn() then why = " " .. CUS_NAME .. "'s marks are turned off in the Standing Orders window (/som integrations)." end
  return "a second after you open a mailbox, mails " .. MODE_LONG[v] .. "." .. why
end
-- Is this mailbox button on? "Mail marked" needs Custodian's Mail level.
local function ButtonOn(mode)
  if mode == "marked" and not MarksOn() then return false end
  return not (db and db.buttons and db.buttons[mode] == false)
end
-- The autopilot: "off", "marked" or "all" (marked counts as off without Custodian's Mail level).
local function Autopilot()
  local a = db and db.autopilot
  if a == "marked" and not MarksOn() then return "off" end
  return (a == "marked" or a == "all") and a or "off"
end
-- The mode Send now and a bare /som use: the autopilot's, else the first button that's on, else marked if it can.
local function DefaultMode()
  if Autopilot() ~= "off" then return Autopilot() end
  if ButtonOn("marked") then return "marked" end
  if ButtonOn("all") then return "all" end
  return MarksOn() and "marked" or "all"
end

-- Custodian's wrap-around: one Alt+Left-click takes an Always on me item to Junk, the next to Mail, which the
-- autopilot then sends by itself. Custodian words the warning (WrapWarning, nil when there's nothing to warn
-- about); Mail shows it the moment the autopilot is turned on. Older Custodian builds don't have it.
local function WrapWarning()
  local KS = _G.StandingOrdersCustodian
  if not (KS and KS.WrapWarning) then return end
  local ok, w = pcall(KS.WrapWarning)
  if ok and type(w) == "string" and w ~= "" then Warn("%s", w) end
end

-- Forever has no realms to show, only rulesets (and its realm name can be empty), so it shows "PvP", "PvE",
-- "RP-PvP", "RP-PvE" or "Hardcore" from the client's game rules, as CraftProfit and Accountant_Classic read them.
-- Clients without those rules show the realm name.
local function Ruleset()
  local R, active = Enum and Enum.GameRule, C_GameRules and C_GameRules.IsGameRuleActive
  if not (R and active) or (R.PvPRuleset == nil and R.RPRuleset == nil and R.HardcoreRuleset == nil) then return end
  local function On(rule)
    if rule == nil then return false end
    local ok, v = pcall(active, rule)
    return ok and v and true or false
  end
  if On(R.HardcoreRuleset) then return "Hardcore" end
  local rp, pvp = On(R.RPRuleset), On(R.PvPRuleset)
  return (rp and "RP-" or "") .. (pvp and "PvP" or "PvE")
end
ns.Ruleset = Ruleset

local function PlaceWord() return Ruleset() and "ruleset" or "realm" end

local function Place()
  local r = Ruleset()
  if r then return r end
  return (realm and realm ~= "") and realm or "?"
end

-- What the current mode sends, for messages ("your Mail items" / "your unbound items").
local function WhatText() return Mode() == "all" and "your unbound items" or "your Mail items" end

---------------------------------------------------------------------------------------------------
-- Characters: every character that logs in with Standing Orders: Mail is remembered, per realm.

local Trim, CleanName = Names.Trim, Names.Clean

-- WoW Forever characters have a surname ("Bob Smith"), and mail needs the full name. UnitName returns
-- the surname second (other clients return the realm there), so only trust it when the game says
-- names have surnames.
local SURNAMES = (function()
  if RegionalUniqueNamesEnabled then
    local ok, on = pcall(RegionalUniqueNamesEnabled)
    if ok and on then return true end
  end
  local consts = type(Constants) == "table" and Constants.CharacterNameSeparatorConsts
  return type(consts) == "table" and consts.CHARACTERNAME_SURNAME_SEPARATOR ~= nil
end)()

-- This character's full name ("Bob Smith" on Forever), and its first name.
local function PlayerNames()
  local name, second = (UnitNameUnmodified or UnitName)("player")
  return Names.Full(name, second, SURNAMES)
end

local function IsKnownRealm(r)
  return Names.IsKnownRealm(db and db.chars, realmName or realm, r, GetNormalizedRealmName and GetNormalizedRealmName())
end

-- The character record when `name` is one of yours, plus its realm key and stored name.
local function FindAlt(name)
  if not db then return nil end
  return Names.Find(db.chars, realm, name)
end

local function IsMe(name)
  local rec, key, n = FindAlt(name)
  return rec ~= nil and key == realm and n == me
end

local function ClassColored(name, class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if c and c.colorStr then return "|c" .. c.colorStr .. name .. "|r" end
  return name
end

-- Your other characters on this realm and faction, sorted by name.
local function AltsHere()
  local list = {}
  for name, rec in pairs(db.chars[realm] or {}) do
    if name ~= me and rec.faction == faction then
      -- Saved before Standing Orders: Mail knew about surnames: the name is incomplete until they log in again.
      local partial = SURNAMES and not rec.full
      list[#list + 1] = { name = name, class = rec.class, level = rec.level, partial = partial }
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

local function RememberMe(first)
  local chars = db.chars[realm] or {}
  db.chars[realm] = chars
  -- Entries saved under the first name only move to the full name (see Names.Migrate).
  local old = first ~= me and chars[first] and not chars[first].full
  local dests = Names.Migrate(db.chars, db.dest, realm, first, me)
  if dests > 0 then Print("Destination updated to the full name %s.", me) end
  if old then Journal("upg-migrate", chars[first] == nil, dests .. " destination(s) updated") end
  local _, class = UnitClass("player")
  local old = chars[me]
  chars[me] = { faction = faction, class = class, level = UnitLevel("player"), seen = time(), full = SURNAMES or nil,
    profs = old and old.profs,
    guild = (GetGuildInfo and GetGuildInfo("player")) or (old and old.guild) } -- for Send PO's tiers
end

-- This character's professions (name -> rank), or nil when the client can't say yet.
local PROFESSIONS = { Alchemy = true, Blacksmithing = true, Enchanting = true, Engineering = true, Leatherworking = true,
  Tailoring = true, Mining = true, Cooking = true, ["First Aid"] = true, Jewelcrafting = true, Inscription = true,
  Herbalism = true, Skinning = true, Fishing = true }
local function MyProfessions()
  if GetProfessions and GetProfessionInfo then
    local profs, list = {}, { GetProfessions() }
    for i = 1, 6 do
      if list[i] then
        local name, _, rank = GetProfessionInfo(list[i])
        if name then profs[name] = rank or true end
      end
    end
    return profs
  end
  if GetNumSkillLines and GetSkillLineInfo then
    local profs, any = {}, false
    for i = 1, GetNumSkillLines() do
      local name, isHeader, _, rank = GetSkillLineInfo(i)
      if name and not isHeader then
        any = true
        if PROFESSIONS[name] then profs[name] = rank or true end
      end
    end
    if any then return profs end
  end
end

local function RememberProfessions()
  local rec = realm and db.chars[realm] and db.chars[realm][me]
  local profs = rec and MyProfessions()
  if not profs then return end
  rec.profs = profs
end

---------------------------------------------------------------------------------------------------
-- Guild members (for sending to a guild bank character)

local function RequestGuildRoster()
  if not (IsInGuild and IsInGuild()) then return end
  if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster()
  elseif GuildRoster then GuildRoster() end
end

local function GuildMates()
  local list = {}
  if not (IsInGuild and IsInGuild()) then return list end
  for i = 1, (GetNumGuildMembers() or 0) do
    local full, _, _, level, _, _, _, _, _, _, class = GetGuildRosterInfo(i)
    if full then
      if i <= 3 then Debug("guild roster name %d: %q", i, full) end
      local name = Names.FromRoster(Ambiguate and Ambiguate(full, "mail") or full, SURNAMES, IsKnownRealm)
      if not IsMe(name) then list[#list + 1] = { name = name, class = class, level = level } end
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

-- The roster with ranks, for Send PO's tiers (SendPO.lua): { { name, rank, rankName } }.
function ns.GuildRoster()
  local list = {}
  if not (IsInGuild and IsInGuild()) then return list end
  for i = 1, (GetNumGuildMembers() or 0) do
    local full, rankName, rank = GetGuildRosterInfo(i)
    if full then
      list[#list + 1] = { name = Names.FromRoster(Ambiguate and Ambiguate(full, "mail") or full, SURNAMES, IsKnownRealm), rank = rank, rankName = rankName }
    end
  end
  return list
end

---------------------------------------------------------------------------------------------------
-- Destination (one per realm and faction)

local function DestKey() return realm .. "|" .. (faction or "?") end

-- Routes for this realm and faction: { items = { [itemID] = name }, cats = { [category] = name } }.
local function Routes()
  local k = DestKey()
  db.routes[k] = db.routes[k] or { items = {}, cats = {} }
  return db.routes[k]
end
local function Model() return Route.Model(db and realm and db.model[DestKey()]) end
local MODEL_TEXT = { hub = "Through the bank", direct = "Direct" }
-- Levelling materials (orange and yellow recipes) are Standing Orders: Professional's to plan, as crafting requests
-- that Send PO mails; Mail's own levelling routes were removed (the user's call, 2026-12-16).

function MA:GetDestination()
  local d = db and db.dest[DestKey()]
  return d and d.name or nil
end

-- "Name (60)" in class color for an alt, or the name with a note for anyone else.
local function DestText(name)
  if not name then return "|cff888888Choose a character...|r" end
  local rec = FindAlt(name)
  if rec then return ClassColored(name, rec.class) .. (rec.level and (" (" .. rec.level .. ")") or "") end
  return name .. " |cffff8040(not your character)|r"
end

local RefreshUI -- defined with the UI below
local RefreshRoutes -- the routes window's part of RefreshUI
local RefreshChars -- the characters window's part of RefreshUI

local function StoreDestination(name)
  db.dest[DestKey()] = name and { name = name } or nil
  if name then
    if FindAlt(name) then
      Print("Items will be mailed to %s.", DestText(name))
    else
      Warn("Items will be mailed to %s, who isn't one of your characters.", name)
    end
  else
    Print("No destination set on %s (%s).", Place(), faction or "?")
  end
  RefreshUI()
end

StaticPopupDialogs.SOM_NOT_MINE = {
  text = "|cffff8040%s isn't one of your characters.|r\n\nItems you send to them become theirs: you can't take them back.\n\n" ..
    "If they are your alt, log into them once with Standing Orders: Mail enabled and they'll be recognized.\n\nMail your items to %s?",
  button1 = "Send to them",
  button2 = CANCEL or "Cancel",
  OnAccept = function(_, data)
    StoreDestination(data)
    Journal("acc-not-mine-confirmed", true, "destination set after the warning")
  end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  showAlert = true,
  preferredIndex = 3,
}

-- Sets the destination, asking first when it isn't one of your characters.
function MA:SetDestination(name)
  if name == nil then return StoreDestination(nil) end
  name = CleanName(name)
  if not name then return end
  if IsMe(name) then return Err("%s is this character. Pick the character that should receive the items.", name) end
  if FindAlt(name) then return StoreDestination(name) end
  StaticPopup_Show("SOM_NOT_MINE", name, name, name) -- the last one is passed to OnAccept
end

---------------------------------------------------------------------------------------------------
-- Items to send (never soulbound ones, which can't be mailed)

-- Items VendorFlip bought to post on the AH or to disenchant: "everything" mode leaves them alone.
local function HeldByVendorFlip(id)
  local VF = _G.VendorFlip
  if not (VF and VF.IsHeld and id) then return false end
  local ok, held = pcall(VF.IsHeld, id)
  return ok and held == true
end

local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

-- An item's link for the routes window and chat. An item the client hasn't loaded yet shows as "item #<id>"
-- once, and the routes window redraws when the game has it (Item:ContinueOnItemLoad).
local loading = {}
local function ItemLinkText(id)
  local Info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local link = Info and select(2, Info(id))
  if link then return link end
  if not loading[id] and Item and Item.CreateFromItemID then
    loading[id] = true
    Item:CreateFromItemID(id):ContinueOnItemLoad(function() if RefreshRoutes then RefreshRoutes() end end)
  end
  return "|cff888888item #" .. id .. "|r"
end
local function ItemCategory(id)
  if not GetInstant then return Route.Category(id) end
  local _, _, _, _, _, classID, subclassID = GetInstant(id)
  local itemLevel
  local Info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if classID == 0 and Info then itemLevel = select(4, Info(id)) end -- consumables split by item level
  return Route.Category(id, classID, subclassID, itemLevel)
end

-- The Custodian mark that counts for the copy in this bag slot: with per-copy marks (Custodian 1.2.0), copies
-- with a given enchant can be marked apart from the item (Normal, but Locked when it has that enchant).
-- GetSlotLevel exists only in those builds; before, the item's own mark. Disenchant reads as no mark
-- (Select.Effective).
local function SlotLevel(id, bag, slot)
  if not CUS then return nil end
  if CUS.GetSlotLevel and bag and slot then
    local ok, level = pcall(CUS.GetSlotLevel, bag, slot)
    if ok and level then return Select.Effective(level, CUS.LEVELS) end
  end
  return Select.Effective(CUS.GetLevel(id), CUS.LEVELS)
end

-- Where this character sends an item (a name), or nil to keep it. With Mail all a route also sends what the mode
-- wouldn't pick, but never an item that can't be mailed or is protected (Core/Route, Select.Mailable).
local function ItemDest(info, skip, bank, rules, model, needs, bag, slot)
  local id = info and info.itemID
  if not id or (skip and skip[id]) then return nil end
  local mode, levels = Mode(), CUS and CUS.LEVELS
  local level, held = SlotLevel(id, bag, slot), HeldByVendorFlip(id)
  local wanted = Select.Wants(mode, info, level, levels, mode == "all" and held)
  -- Mail marked sends only marked items: a route says where they go, not that they go. The bank forwards what
  -- arrived for others either way (taking mail clears the marks).
  if mode == "marked" and not wanted and me ~= bank then return nil end
  local owner = Route.Owner(rules, id, ItemCategory(id), needs)
  if owner and not FindAlt(owner) then owner = nil end -- routed to a character that's been forgotten
  return Route.Dest(model, me, bank, owner, wanted, wanted or Select.Mailable(info, level, levels, held))
end

-- The stack size by item ID. Not C_Item.GetItemMaxStackSize: on Forever that takes an ItemLocation and
-- raises an error for an ID, which stopped every refresh (Mail All showed no text, 2026-11-21).
local function MaxStack(id)
  if C_Item and C_Item.GetItemMaxStackSizeByID then
    local ok, n = pcall(C_Item.GetItemMaxStackSizeByID, id)
    if ok and n then return n end
  end
  local Info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  return Info and select(8, Info(id))
end

-- Conjured items (a mage's food and water) aren't soulbound, but the game refuses to mail them. Only the tooltip
-- says so; asked once per item, and only for items that would be sent. A tooltip with just the name isn't loaded yet.
local conjured = {}
local function IsConjured(id, bag, slot)
  if conjured[id] ~= nil then return conjured[id] end
  if not (ITEM_CONJURED and C_TooltipInfo and C_TooltipInfo.GetBagItem) then return false end
  local ok, tip = pcall(C_TooltipInfo.GetBagItem, bag, slot)
  local lines = ok and tip and tip.lines
  if not lines or #lines < 2 then return false end
  conjured[id] = false
  for _, line in ipairs(lines) do
    if line.leftText == ITEM_CONJURED then conjured[id] = true end
  end
  return conjured[id]
end

-- true while a send ignores the minimum stack (the "Send anyway" popup, SOM_IGNORE_MIN).
local ignoreMin = false

-- mode: "marked" or "all" (default: the current one, Mode()). small: an optional table that gets the stacks only
-- the minimum stack holds back.
local function Collect(skip, mode, small)
  if mode and mode ~= curMode then
    local old = curMode
    curMode = mode
    local ok, list = pcall(Collect, skip, nil, small)
    curMode = old
    if not ok then error(list, 0) end
    return list
  end
  if ns.DemoItems then return ns.DemoItems(curMode) end -- the demo's made-up bags (Demo.lua)
  ns.LagCount("bagscan") -- LagLens (LagLensReports.lua): one pass over the bags
  local list, bank, rules, model, needs = {}, MA:GetDestination(), Routes(), Model(), nil
  -- The minimum stack (Select.FullEnough) counts all of an item in your bags, so add them up first.
  local pct, totals = ignoreMin and 0 or Select.MinStack(db and db.minStack), {}
  for bag = 0, NUM_BAGS do
    for slot = 1, (C.GetContainerNumSlots(bag) or 0) do
      local info = C.GetContainerItemInfo(bag, slot)
      if info and info.itemID then totals[info.itemID] = (totals[info.itemID] or 0) + (info.stackCount or 1) end
    end
  end
  local enough = {}
  for id, n in pairs(totals) do enough[id] = Select.FullEnough(n, MaxStack(id), pct) end
  for bag = 0, NUM_BAGS do
    for slot = 1, (C.GetContainerNumSlots(bag) or 0) do
      local info = C.GetContainerItemInfo(bag, slot)
      local to = info and not info.isLocked and (enough[info.itemID] or small) and ItemDest(info, skip, bank, rules, model, needs, bag, slot)
      if to and not IsConjured(info.itemID, bag, slot) then list[#list + 1] = { bag = bag, slot = slot, id = info.itemID, link = info.hyperlink, to = to, count = info.stackCount or 1 } end
    end
  end
  -- A crafter keeps what its own list in Standing Orders: Professional needs, or the bank's Send PO would mail
  -- it straight back; and marked copies Send PO's tiers before Custodian's marks get stay for Send PO
  -- (SendPO.lua, Core/Orders.Held).
  local keep, claims = ns.PO and ns.PO.Keep(), ns.PO and ns.PO.Claims()
  if (keep and next(keep)) or (claims and next(claims)) then
    for _, it in ipairs(list) do it.marked = MAIL_LEVEL ~= nil and SlotLevel(it.id, it.bag, it.slot) == MAIL_LEVEL end
    local held, out = ns.Orders.Held(list, keep, claims), {}
    for i, it in ipairs(list) do if not held[i] then out[#out + 1] = it end end
    list = out
  end
  if small then
    local out = {}
    for _, it in ipairs(list) do
      local into = enough[it.id] and out or small
      into[#into + 1] = it
    end
    list = out
  end
  return list
end

local function CountMailItems(mode) return #Collect(nil, mode) end

-- What the minimum stack holds back, said after a click on Mail marked or Mail all. The third click in a row
-- that ends that way (same button, same mailbox visit) offers to send those stacks anyway, once.
local HELD_CLICKS = 3
local heldClicks, heldMode = 0, nil
local function HeldText(n)
  return ("%d stack%s not sent: %s meet your %d%% minimum stack size."):format(n, n == 1 and "" or "s",
    n == 1 and "it doesn't" or "they don't", Select.MinStack(db and db.minStack))
end
local function TellHeldBack(auto)
  local small, mode = {}, Mode()
  Collect(nil, nil, small)
  if #small > 0 then Print("%s", HeldText(#small)) end
  if auto then return #small end
  if #small == 0 or heldMode ~= mode then heldClicks, heldMode = 0, mode end
  if #small == 0 then return 0 end
  heldClicks = heldClicks + 1
  if heldClicks >= HELD_CLICKS then
    heldClicks = 0
    StaticPopup_Show("SOM_IGNORE_MIN", HeldText(#small), nil, mode)
  end
  return #small
end

StaticPopupDialogs.SOM_IGNORE_MIN = {
  text = "%s\n\nDo you want to ignore minimum stack sizes and send anyway?\n\n|cff888888Just this once: your setting stays as it is.|r",
  button1 = "Send anyway",
  button2 = CANCEL or "Cancel",
  OnAccept = function(_, mode) MA:Send(false, mode, true) end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  preferredIndex = 3,
}

local function SendSlotsUsed()
  local n = 0
  for i = 1, ATTACH_MAX do
    if GetSendMailItem(i) then n = n + 1 end
  end
  return n
end

---------------------------------------------------------------------------------------------------
-- Taking turns with other mail addons. TradeSkillMaster, Bulk Mail Inbox, Kerzo Postal Suite and others
-- wait on C_Mail.IsCommandPending before a mail command, and so does Mail: it never sends while another
-- addon is taking mail or sending. Their items on the Send Mail page never go out in Mail's letters.

local WAIT_TURN, WAIT_MAX = 0.3, 15 -- seconds between checks, and the longest a letter waits for its turn
local NOT_OURS = "Another addon put items on the Send Mail page, so Mail stopped to keep them out of its letters. Send or clear them, then click Mail marked or Mail all again."

local function MailBusy()
  return (C_Mail and C_Mail.IsCommandPending and C_Mail.IsCommandPending()) and true or false
end

-- Something of yours on the cursor (an item, a spell, coins), or a spell waiting for its target. Picking up an item
-- would swap with the first or be the second's target, and ClearCursor would drop what you hold.
local function CursorBusy()
  return (GetCursorInfo and GetCursorInfo() ~= nil) or (SpellIsTargeting and SpellIsTargeting()) or false
end
-- Why a letter has to wait for its turn (WAIT_MAX seconds at most), or nil.
local function WaitReason()
  return MailBusy() and "Another addon kept the mailbox busy" or CursorBusy() and "Something stayed on your cursor" or nil
end

-- true when every item on the Send Mail page is one Mail attached (tried: the bag items it put there).
local function OnlyOurs(tried)
  local ours = {}
  for _, it in ipairs(tried) do ours[it.id] = (ours[it.id] or 0) + 1 end
  for i = 1, ATTACH_MAX do
    local _, id = GetSendMailItem(i)
    if id then
      if not ours[id] or ours[id] == 0 then return false end
      ours[id] = ours[id] - 1
    end
  end
  return true
end

---------------------------------------------------------------------------------------------------
-- Sending: up to 12 items per letter, one letter at a time, waiting for the server in between.

local run = { active = false, id = 0, n = 0 } -- n counts the sends
-- C_Timer.After for one send: once that send has ended the timer does nothing, even when the next one is already
-- running (the mailbox closed, opened again and a click, all within a timer's time). Else both would work on one letter.
local function RunTimers(r)
  return function(delay, fn)
    local n = r.n
    C_Timer.After(delay, function() if r.active and r.n == n then fn() end end)
  end
end
local Later = RunTimers(run)
-- Sendable stacks already seen this mailbox visit: the autopilot runs again only when more arrive (mail taken
-- by an Open All button: Posty's, TradeSkillMaster's, Bulk Mail Inbox's, ForeverMail's, Kerzo's).
local arrivedBase = 0

local function Finish(problem)
  if not run.active then return end
  run.active, run.waiting = false, false
  ns.LagMark("send finished")
  for to, n in pairs(run.byDest) do
    Print("Mailed %d stack%s to %s.", n, n == 1 and "" or "s", DestText(to))
  end
  if problem then Err(problem) end
  if run.sent > 0 then
    local bank, routed = MA:GetDestination(), 0
    for to, n in pairs(run.byDest) do if to ~= bank then routed = routed + n end end
    if run.byDest[bank] then Journal("acc-send-" .. Mode(), not problem, ("%d stacks, %d letters"):format(run.byDest[bank], run.letters)) end
    if routed > 0 then
      Journal(IsMe(bank) and "acc-route-forward" or "acc-route-direct", not problem, routed .. " stacks to routed characters")
    end
    if run.auto then Journal("acc-autopilot", not problem, run.sent .. " stacks") end
  end
  ignoreMin = false
  local left = CountMailItems()
  arrivedBase = left
  if left > 0 and not problem then Print("%d stack%s left to send.", left, left == 1 and "" or "s") end
  if not problem then TellHeldBack(run.auto) end
  RefreshUI()
  if run.auto and ns.AutoNext then C_Timer.After(NEXT_LETTER, ns.AutoNext) end -- the next autopilot step
end

local SendLetter

local function OnSent()
  if not (run.active and run.waiting) then return end
  run.waiting = false
  run.letters = run.letters + 1
  run.sent = run.sent + run.batch
  run.byDest[run.dest] = (run.byDest[run.dest] or 0) + run.batch
  Log("basic", "Letter %d sent (%d items).", run.letters, run.batch)
  Later(NEXT_LETTER, SendLetter)
end

local function OnFailed()
  if not (run.active and run.waiting) then return end
  run.waiting = false
  if ClearSendMail then ClearSendMail() end
  -- Proves the failure path: the attachments went back (none left on the letter).
  C_Timer.After(ATTACH_SETTLE, function() Journal("acc-letter-failed", SendSlotsUsed() == 0, "attachments returned") end)
  Finish(("The letter to %s didn't go through. Check the name in /som config."):format(run.dest))
end

-- true while a bag slot still holds what Collect found there, and it still goes to the same character. A letter
-- fills over several frames, and between two of them you can move, swap, split or mark an item.
local function StillGoes(it)
  local info = C.GetContainerItemInfo(it.bag, it.slot)
  return info and info.itemID == it.id and (info.stackCount or 1) == it.count and not info.isLocked
    and ItemDest(info, run.skip, MA:GetDestination(), Routes(), Model(), nil, it.bag, it.slot) == it.to
end

local function DoLetter()
  if not run.active then return end
  if not mailOpen then return Finish("The mailbox closed, so sending stopped.") end
  local wait = WaitReason()
  if wait then
    run.waited = run.waited + WAIT_TURN
    if run.waited > WAIT_MAX then return Finish(wait .. ", so sending stopped. Click Mail marked or Mail all to try again.") end
    return Later(WAIT_TURN, SendLetter)
  end
  run.waited = 0
  if SendSlotsUsed() > 0 then return Finish(NOT_OURS) end
  ns.LagLap("setup")
  local items = Collect(run.skip)
  ns.LagLap("collect")
  if #items == 0 then return Finish() end

  run.dest = items[1].to
  local queue, tried, spent, waited = {}, {}, {}, 0 -- spent: what the letter's frames took, for LagLens
  for _, it in ipairs(items) do if it.to == run.dest then queue[#queue + 1] = it end end

  -- One item per frame: each one makes the game and every addon that listens work at once, and twelve of them in one
  -- frame were a freeze. Something on your cursor or in the letter's next place ends the letter there: what's on it is
  -- checked and goes, and the rest goes in the next one.
  local Step, Settle
  local function Attach()
    local place, it = #tried + 1, nil
    if not GetSendMailItem(place) and not CursorBusy() then
      repeat it = table.remove(queue, 1) until not it or StillGoes(it)
    end
    if it then
      C.PickupContainerItem(it.bag, it.slot)
      ns.LagLap("pickup")
      ClickSendMailItemButton(place)
      ns.LagLap("attach")
      ClearCursor()
      ns.LagLap("clear")
      tried[place] = it
      if place < ATTACH_MAX and #queue > 0 then return Later(0, Step) end
    end
    Later(ATTACH_SETTLE, Settle)
  end
  function Step() ns.LagTimed(spent, Attach) end

  -- The finished letter: every check runs in the same frame as SendMail, so nothing can change in between.
  function Settle()
    if not mailOpen then return Finish("The mailbox closed, so sending stopped.") end
    if MailBusy() then -- another addon started a mail command while the letter filled
      waited = waited + WAIT_TURN
      if waited > WAIT_MAX then
        if ClearSendMail then ClearSendMail() end
        return Finish("Another addon kept the mailbox busy, so sending stopped. Click Mail marked or Mail all to try again.")
      end
      return Later(WAIT_TURN, Settle)
    end
    ns.LagSum("letter", spent)
    local attached = SendSlotsUsed()
    -- Anything that didn't attach (the game refused it) is skipped for the rest of this run.
    for _, it in ipairs(tried) do
      local info = C.GetContainerItemInfo(it.bag, it.slot)
      if info and info.itemID == it.id and not info.isLocked then
        run.skip[it.id] = true
        Debug("couldn't attach %s, skipping it", it.link or it.id)
      end
    end
    if attached == 0 then
      -- None tried: the bags changed first, or you picked something up. Look again.
      if #tried == 0 or next(run.skip) then return Later(NEXT_LETTER, SendLetter) end
      return Finish("Couldn't attach any items to the letter.")
    end
    if not OnlyOurs(tried) then
      if ClearSendMail then ClearSendMail() end -- everything goes back to the bags, theirs too
      return Finish(NOT_OURS)
    end
    local price = GetSendMailPrice and GetSendMailPrice() or (30 * attached)
    if price > GetMoney() then
      if ClearSendMail then ClearSendMail() end
      return Finish("Not enough money for postage.")
    end
    run.batch, run.waiting = attached, true
    run.id = run.id + 1
    local id = run.id
    Debug("sending letter with %d items to %s", attached, run.dest)
    ns.LagCount("letter")
    SendMail(run.dest, ("Standing Orders: %d item%s"):format(attached, attached == 1 and "" or "s"), "")
    C_Timer.After(SERVER_TIMEOUT, function()
      if run.active and run.waiting and run.id == id then
        run.waiting = false
        if ClearSendMail then ClearSendMail() end
        Finish("No answer from the server, so sending stopped.")
      end
    end)
  end
  Later(0, Step)
end
function SendLetter() return ns.LagTimed("scan", DoLetter) end

-- The autopilot waits its turn: while another addon has a mail command in flight or items on the Send Mail
-- page (Blackthornes Butler fills it, for one), it checks again every second, for up to AUTO_PATIENCE seconds.
local AUTO_PATIENCE = 30
local autoToken, autoUntil = 0, 0
-- Two autopilots, Custodian's marks (Mail marked or Mail all) and Send PO (your own characters only), in the
-- order of Mail's Standing Orders window (Core/Orders.AutoSteps): each step starts when the one before ends.
local autoSteps = {}
local function AnyAutopilot() return Autopilot() ~= "off" or (ns.PO and ns.PO.AutoOn()) or false end
local function AutoNext()
  if run.active or (ns.PO and ns.PO.Sending()) then return end -- a step still running: its end calls this again
  local step = table.remove(autoSteps, 1)
  if not step or not mailOpen then autoSteps = {}; return end
  if step == "marks" then
    arrivedBase = CountMailItems(Autopilot())
    MA:Send(true, Autopilot())
    if not run.active then return AutoNext() end
  elseif ns.PO then
    ns.PO.Send(nil, true)
    if not ns.PO.Sending() then return AutoNext() end
  end
end
ns.AutoNext = AutoNext
local function TryAutopilot(token)
  if ns.DemoBlocked(true) then return end -- automatic sending pauses for the demo
  if token ~= autoToken or not mailOpen or not AnyAutopilot() or run.active or (ns.PO and ns.PO.Sending()) then return end
  if MailBusy() or SendSlotsUsed() > 0 then
    if GetTime() < autoUntil then return C_Timer.After(1, function() TryAutopilot(token) end) end
    return Log("basic", "Autopilot stopped waiting: the mailbox stayed busy, or the Send Mail page kept another addon's items.")
  end
  autoSteps = ns.Orders.AutoSteps(Autopilot() ~= "off", ns.PO and ns.PO.AutoOn(), ns.PO and ns.PO.Slot())
  AutoNext()
end
local function StartAutopilot(delay)
  autoToken = autoToken + 1
  autoUntil = GetTime() + AUTO_PATIENCE
  local token = autoToken
  C_Timer.After(delay or 1, function() TryAutopilot(token) end)
end

-- auto: called by the autopilot (quiet when there's nothing to do or this is the bank character).
-- mode: "marked" or "all" (default: DefaultMode()). anyway: ignore the minimum stack for this send.
local function DoSend(auto, mode, anyway)
  if ns.DemoBlocked(auto) then return end
  if not run.active then curMode = (mode == "marked" or mode == "all") and mode or DefaultMode() end
  local isBank = db and MA:GetDestination() and IsMe(MA:GetDestination())
  if Mode() == "marked" and not MAIL_LEVEL and not isBank then
    if auto then return end
    return MA:ShowSettings(CUS and "This " .. CUS_NAME .. " version has no Mail level: update it, or mail everything that isn't soulbound."
      or (CUS_NAME .. " isn't installed (" .. CUS_URL .. "), so nothing is marked Mail. Choose to mail everything that isn't soulbound, or install it."))
  end
  if Mode() == "marked" and MAIL_LEVEL and not MarksOn() and not isBank then
    if not auto then Err("%s's marks are off in Mail's Standing Orders window (/som integrations).", CUS_NAME) end
    return
  end
  if run.active then return end
  if ns.PO and ns.PO.Sending() then
    if not auto then Err("Send PO is still sending: try again when it's done.") end
    return
  end
  if not mailOpen then
    if not auto then Err("Open a mailbox first.") end
    return
  end
  local dest = MA:GetDestination()
  if not dest then
    if auto and CountMailItems() == 0 then return end
    Journal("acc-no-destination", true, "settings opened")
    return MA:ShowSettings("Pick who should get " .. WhatText() .. ", then click Send now.")
  end
  if IsMe(dest) and Model() ~= "hub" then
    if not auto then
      MA:ShowSettings(("This character (%s) is the bank. With direct routes it never sends: switch to \"Through the bank\" to have it forward routed items."):format(me))
    end
    return
  end
  if SendSlotsUsed() > 0 then
    if not auto then Err("The Send Mail page already has items on it (yours, or another addon's): send or clear them first.") end
    return
  end
  if MailBusy() then
    if not auto then Err("Another addon is busy with the mailbox (opening or sending mail): try again in a moment.") end
    return
  end
  ignoreMin = anyway == true -- until Finish
  ns.LagLap("setup")
  local ready = CountMailItems()
  ns.LagLap("count")
  if ready == 0 then
    ignoreMin = false
    if not auto and TellHeldBack() == 0 then
      Print(IsMe(dest) and "Nothing routed to forward." or Mode() == "all" and "Nothing in your bags to mail."
        or "No items marked Mail in your bags. Mark them in Standing Orders with Alt+Click.")
    end
    return
  end
  if Mode() == "all" and not CUS then Warn(CUS_NAME .. " isn't installed, so nothing is protected: every unbound item goes.") end
  if not FindAlt(dest) and not IsMe(dest) then Warn("Sending to %s, who isn't one of your characters.", dest) end
  run.active, run.waiting, run.n, run.waited = true, false, run.n + 1, 0
  ns.LagMark("send started")
  run.dest, run.sent, run.letters, run.batch, run.skip, run.auto, run.byDest = dest, 0, 0, 0, {}, auto, {}
  RefreshUI()
  if not auto then ClearCursor() end -- once, at your click: from here on Mail waits for your cursor
  SendLetter()
end
-- Timed for LagLens: a click that takes long reports its slowest parts (LagLensReports.lua).
function MA:Send(auto, mode, anyway) return ns.LagTimed("click", DoSend, auto, mode, anyway) end

function MA:IsSending() return run.active end

-- Turns a mailbox button on or off.
function MA:SetButton(mode, on)
  if mode ~= "marked" and mode ~= "all" then return end
  if mode == "marked" and on and not MAIL_LEVEL then
    RefreshUI()
    return Err(CUS and ("This " .. CUS_NAME .. " version has no Mail level. Update it.") or ("Needs " .. CUS_NAME .. " (" .. CUS_URL .. ") to mark items Mail."))
  end
  db.buttons[mode] = on and true or false
  Print("%s button %s.", MODE_TEXT[mode], on and "on" or "off")
  if on and mode == "all" and not CUS then Warn("%s isn't installed, so nothing is protected: Mail all sends every unbound item.", CUS_NAME) end
  if not ButtonOn("marked") and not ButtonOn("all") and Autopilot() == "off" then
    Warn("Both buttons and the autopilot are off, so %s does nothing.", NAME)
  end
  RefreshUI()
end

-- The autopilot: "off", "marked" or "all".
function MA:SetAutopilot(v)
  if v ~= "off" and v ~= "marked" and v ~= "all" then return end
  if v == "marked" and not MAIL_LEVEL then
    RefreshUI()
    return Err(CUS and ("This " .. CUS_NAME .. " version has no Mail level. Update it.") or ("Needs " .. CUS_NAME .. " (" .. CUS_URL .. ") to mark items Mail."))
  end
  db.autopilot = v
  Print(v == "off" and "Autopilot off." or "Autopilot: %s when a mailbox opens (%s).", MODE_TEXT[v], MODE_LONG[v])
  if v ~= "off" then WrapWarning() end
  if v == "off" and not ButtonOn("marked") and not ButtonOn("all") then
    Warn("Both buttons and the autopilot are off, so %s does nothing.", NAME)
  end
  RefreshUI()
end

-- Chat logging: off, basic or verbose, saved as the player's choice.
function MA:SetChatLog(v)
  if not ChatLog.LEVELS[v] then return end
  db.chatLog = v
  Print("Chat logging: %s.", LOG_TEXT[ChatLevel()])
  RefreshUI()
end

---------------------------------------------------------------------------------------------------
-- Routes: send items to their point of use (Core/Route).

function MA:GetModel() return Model() end
function MA:SetModel(model)
  if model ~= "hub" and model ~= "direct" then return end
  db.model[DestKey()] = model
  Print(model == "hub" and "Routed items now go through the bank, which forwards them when it opens a mailbox."
    or "Routed items now go straight to their character; the bank no longer forwards anything.")
  RefreshUI()
end

-- kind "item" (key = itemID) or "cat" (key = category); name nil removes the route.
function MA:SetRoute(kind, key, name)
  local rules = Routes()
  local t = kind == "item" and rules.items or rules.cats
  local what = kind == "item" and ItemLinkText(key) or (Route.Get(key) and Route.Get(key).label or key)
  if not name then
    t[key] = nil
    Print("%s: no route (goes to the bank like everything else).", what)
    return RefreshUI()
  end
  local rec, _, full = FindAlt(name)
  if not rec then return Err("%s isn't one of your characters here. Routes only go to your own characters.", name) end
  t[key] = full
  Print("%s now go%s to %s.", what, kind == "item" and "es" or "", DestText(full))
  RefreshUI()
end

-- Suggested category routes from your characters' classes and professions.
function MA:SuggestRoutes()
  local chars = {}
  for name, rec in pairs(db.chars[realm] or {}) do
    if rec.faction == faction and (rec.full or not SURNAMES) then
      chars[#chars + 1] = { name = name, class = rec.class, level = rec.level, profs = rec.profs }
    end
  end
  return Route.Suggest(chars, Routes())
end

local function ListRoutes()
  local rules = Routes()
  Print("Routes on %s (%s), %s:", Place(), faction or "?", MODEL_TEXT[Model()])
  local any = false
  for _, c in ipairs(Route.CATEGORIES) do
    if rules.cats[c.key] then any = true; print("  " .. c.label .. " -> " .. DestText(rules.cats[c.key])) end
  end
  for id, name in pairs(rules.items) do
    any = true
    print("  " .. ItemLinkText(id) .. " -> " .. DestText(name))
  end
  if not any then print("  none: everything goes to the bank") end
  local sugg = MA:SuggestRoutes()
  for _, c in ipairs(Route.CATEGORIES) do
    if sugg[c.key] then print("  |cff888888suggested: /som route " .. c.key .. " " .. sugg[c.key] .. "|r") end
  end
end

---------------------------------------------------------------------------------------------------
-- The destination picker: a button that opens a menu of alts, guild members and "type a name".

local settings -- the settings window

local function OpenDestMenu(owner)
  RequestGuildRoster()
  if not (MenuUtil and MenuUtil.CreateContextMenu) then
    -- No menu API on this client: clicking steps through your alts.
    local alts, cur, pick = {}, MA:GetDestination(), nil
    for _, a in ipairs(AltsHere()) do
      if not a.partial then alts[#alts + 1] = a end
    end
    for i, a in ipairs(alts) do
      if cur and a.name == cur then pick = alts[i + 1] end
    end
    pick = pick or alts[1]
    if pick then MA:SetDestination(pick.name) else MA:ShowSettings("No other characters known yet: type a name.") end
    return
  end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    local cur = MA:GetDestination()
    root:CreateTitle(("Your characters (%s, %s)"):format(Place(), faction or "?"))
    local alts = AltsHere()
    for _, a in ipairs(alts) do
      local label = ClassColored(a.name, a.class) .. (a.level and (" (" .. a.level .. ")") or "")
      if a.partial then label = label .. " |cff888888- log in once for the surname|r" end
      local radio = root:CreateRadio(label, function() return cur == a.name end, function() MA:SetDestination(a.name) end)
      if a.partial and radio.SetEnabled then radio:SetEnabled(false) end
    end
    if #alts == 0 then
      local none = root:CreateButton("|cff888888None yet: log into each alt once|r", function() end)
      if none.SetEnabled then none:SetEnabled(false) end
    end
    root:CreateDivider()
    local guild = root:CreateButton("Guild member")
    local mates = GuildMates()
    if #mates == 0 then
      local none = guild:CreateButton(IsInGuild() and "|cff888888Loading the roster, try again|r" or "|cff888888Not in a guild|r", function() end)
      if none.SetEnabled then none:SetEnabled(false) end
    else
      if guild.SetScrollMode then pcall(guild.SetScrollMode, guild, 400) end
      for _, m in ipairs(mates) do
        local mine = FindAlt(m.name) and "" or " |cffff8040*|r"
        guild:CreateRadio(ClassColored(m.name, m.class) .. " (" .. (m.level or "?") .. ")" .. mine,
          function() return cur == m.name end, function() MA:SetDestination(m.name) end)
      end
    end
    if #alts > 0 then
      local forget = root:CreateButton("Forget a character")
      for _, a in ipairs(alts) do
        forget:CreateButton(ClassColored(a.name, a.class), function() MA:Forget(a.name) end)
      end
    end
    root:CreateButton("Type a name...", function()
      MA:ShowSettings()
      if settings and settings.edit then settings.edit:SetFocus() end
    end)
    if cur then
      root:CreateDivider()
      root:CreateButton("|cffff4040Clear destination|r", function() MA:SetDestination(nil) end)
    end
  end)
end

---------------------------------------------------------------------------------------------------
-- Settings window (pops up next to the mailbox, or /som config)

-- The supported mail addons (Core/Compat) as text lines, like Custodian's bag list: green with the addon's own
-- icon and a check when it's loaded (Mail is working alongside it now), white with its icon when it's
-- installed but off, gray with a gray dot when it isn't installed.
local MailAddons
do
  local CHECK, NO_ICON, MISSING = "Interface\\RaidFrame\\ReadyCheck-Ready", "Interface\\Icons\\INV_Letter_15", "Interface\\COMMON\\Indicator-Gray"
  local function Tex(path) return "|T" .. path .. ":16:16|t" end
  local function Meta(folder, key)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if not get then return nil end
    local ok, value = pcall(get, folder, key)
    return ok and value or nil
  end
  local function Loaded(folder)
    local is = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return is and is(folder) and true or false
  end
  function MailAddons()
    local list = Compat.Entries(Loaded, function(folder) return Meta(folder, "Title") ~= nil end)
    for _, e in ipairs(list) do
      local icon = Meta(e.folder, "IconTexture") or NO_ICON
      if e.state == "on" then e.text = Tex(icon) .. " |cff33ff99" .. e.label .. "|r " .. Tex(CHECK)
      elseif e.state == "installed" then e.text = Tex(icon) .. " " .. e.label
      else e.text = Tex(MISSING) .. " |cffbbbbbb" .. e.label .. "|r" end
    end
    return list
  end
  ns.MailAddons = MailAddons
end

local function Label(parent, text, template)
  local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontNormal")
  fs:SetJustifyH("LEFT")
  fs:SetText(text)
  return fs
end

local function CreateSettings()
  local f = CreateFrame("Frame", "StandingOrdersMailSettingsFrame", UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(380, 650)
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:Hide()
  tinsert(UISpecialFrames, "StandingOrdersMailSettingsFrame") -- Esc closes it

  local title = f.TitleText or Label(f, "", "GameFontHighlight")
  if not f.TitleText then title:SetPoint("TOP", 0, -5) end
  title:SetText(NAME)
  local logo = f:CreateTexture(nil, "OVERLAY")
  logo:SetTexture(ICON)
  logo:SetSize(16, 16)
  logo:SetPoint("RIGHT", title, "LEFT", -4, 0)

  f.message = Label(f, "", "GameFontNormal")
  f.message:SetPoint("TOPLEFT", 16, -32)
  f.message:SetWidth(348)
  f.message:SetTextColor(1, 0.82, 0)

  f.destLabel = Label(f, "", "GameFontHighlight")
  f.destLabel:SetPoint("TOPLEFT", f.message, "BOTTOMLEFT", 0, -10)
  f.destLabel:SetWidth(348)

  local pick = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  pick:SetSize(260, 24)
  pick:SetPoint("TOPLEFT", f.destLabel, "BOTTOMLEFT", 0, -6)
  local arrow = pick:CreateTexture(nil, "OVERLAY")
  arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  arrow:SetRotation(-math.pi / 2)
  arrow:SetSize(10, 10)
  arrow:SetPoint("RIGHT", -8, 0)
  pick:SetScript("OnClick", function(self) OpenDestMenu(self) end)
  f.pick = pick

  local typeLabel = Label(f, "Or type a name:", "GameFontHighlightSmall")
  typeLabel:SetPoint("TOPLEFT", pick, "BOTTOMLEFT", 0, -10)
  local edit = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  edit:SetSize(170, 20)
  edit:SetAutoFocus(false)
  edit:SetPoint("LEFT", typeLabel, "RIGHT", 10, 0)
  local setBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  setBtn:SetSize(50, 22)
  setBtn:SetText("Set")
  setBtn:SetPoint("LEFT", edit, "RIGHT", 4, 0)
  local function SetTyped()
    local name = Trim(edit:GetText())
    if name == "" then return end
    edit:SetText("")
    edit:ClearFocus()
    MA:SetDestination(name)
  end
  setBtn:SetScript("OnClick", SetTyped)
  edit:SetScript("OnEnterPressed", SetTyped)
  edit:SetScript("OnEscapePressed", edit.ClearFocus)
  f.edit = edit

  f.warning = Label(f, "", "GameFontHighlightSmall")
  f.warning:SetPoint("TOPLEFT", typeLabel, "BOTTOMLEFT", 0, -10)
  f.warning:SetWidth(348)
  f.warning:SetTextColor(1, 0.5, 0.25)

  -- Mailbox buttons: Mail marked and Mail all, each on or off.
  local whatLabel = Label(f, "Mailbox buttons:", "GameFontHighlight")
  whatLabel:SetPoint("TOPLEFT", f.warning, "BOTTOMLEFT", 0, -10)
  f.modes = {}
  local prev = whatLabel
  for _, mode in ipairs({ "marked", "all" }) do
    local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", prev == whatLabel and -4 or 0, prev == whatLabel and -2 or 4)
    cb.Text:SetFontObject("GameFontNormalSmall")
    cb.Text:SetText(MODE_TEXT[mode] .. ": " .. MODE_LONG[mode])
    cb.Text:SetWidth(320)
    cb.Text:SetJustifyH("LEFT")
    cb:SetScript("OnClick", function(self) MA:SetButton(mode, self:GetChecked()) end)
    f.modes[mode] = cb
    prev = cb
  end
  f.modeNote = Label(f, "", "GameFontHighlightSmall")
  f.modeNote:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 26, 0)
  f.modeNote:SetWidth(322)

  -- Minimum stack: a slider from 0 (any amount) to 100 (full stacks only), in steps of 10.
  local minLabel = Label(f, "", "GameFontNormalSmall")
  minLabel:SetPoint("TOPLEFT", f.modeNote, "BOTTOMLEFT", -26, -10)
  f.minLabel = minLabel
  local slider = CreateFrame("Slider", "StandingOrdersMailMinStack", f, "OptionsSliderTemplate")
  slider:SetPoint("TOPLEFT", minLabel, "BOTTOMLEFT", 4, -8)
  slider:SetWidth(200)
  slider:SetMinMaxValues(0, 100)
  slider:SetValueStep(10)
  if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
  local low, high = _G.StandingOrdersMailMinStackLow, _G.StandingOrdersMailMinStackHigh
  if low then low:SetText("Any") end
  if high then high:SetText("Full") end
  local title = _G.StandingOrdersMailMinStackText
  if title then title:SetText("") end
  slider:SetScript("OnValueChanged", function(_, v)
    v = Select.MinStack(v)
    if db and db.minStack ~= v then db.minStack = v; RefreshUI() end
  end)
  slider:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Minimum stack")
    GameTooltip:AddLine("An item is mailed once you hold at least this much of a full stack of it, counting all of it in your bags: 12 Linen Cloth of a 20 stack is 60%. Items that don't stack always go. Any: send every amount.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  slider:SetScript("OnLeave", GameTooltip_Hide)
  f.minStack = slider

  -- The autopilot: off, Mail marked or Mail all, a dropdown like the destination and chat logging (wow-mod-dev ui.md §1).
  local whenLabel = Label(f, "Autopilot, when I open a mailbox:", "GameFontHighlight")
  whenLabel:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", -4, -18)
  local autoPick = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  autoPick:SetSize(140, 22)
  autoPick:SetPoint("TOPLEFT", whenLabel, "BOTTOMLEFT", 0, -6)
  local autoArrow = autoPick:CreateTexture(nil, "OVERLAY")
  autoArrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  autoArrow:SetRotation(-math.pi / 2)
  autoArrow:SetSize(10, 10)
  autoArrow:SetPoint("RIGHT", -8, 0)
  autoPick:SetScript("OnClick", function(self)
    -- Mail marked needs Custodian's marks (MarksOn): without them, only Off and Mail all.
    local choices = {}
    for _, v in ipairs(AUTO_CHOICES) do if v ~= "marked" or MarksOn() then choices[#choices + 1] = v end end
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
      -- No menu API on this client: clicking steps through the choices.
      local cur, nextChoice = Autopilot(), choices[1]
      for i, v in ipairs(choices) do if v == cur then nextChoice = choices[i + 1] or choices[1] end end
      return MA:SetAutopilot(nextChoice)
    end
    MenuUtil.CreateContextMenu(self, function(_, root)
      for _, v in ipairs(AUTO_CHOICES) do
        local radio = root:CreateRadio(AUTO_TEXT[v], function() return Autopilot() == v end, function() MA:SetAutopilot(v) end)
        if radio.SetTooltip then
          radio:SetTooltip(function(tip) GameTooltip_SetTitle(tip, AUTO_TEXT[v]); GameTooltip_AddNormalLine(tip, AutoTip(v)) end)
        end
        if v == "marked" and not MarksOn() and radio.SetEnabled then radio:SetEnabled(false) end
      end
    end)
  end)
  autoPick:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Autopilot")
    for _, v in ipairs(AUTO_CHOICES) do GameTooltip:AddLine(AUTO_TEXT[v] .. ": " .. AutoTip(v), 1, 1, 1, true) end
    GameTooltip:AddLine("Also /som auto off|marked|all.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  autoPick:SetScript("OnLeave", GameTooltip_Hide)
  f.autoPick = autoPick
  -- Everything off: Mail does nothing, so say so.
  f.idle = Label(f, "", "GameFontHighlightSmall")
  f.idle:SetPoint("TOPLEFT", autoPick, "BOTTOMLEFT", 0, -6)
  f.idle:SetWidth(348)
  f.idle:SetTextColor(1, 0.5, 0.25)
  local auto = f.idle

  f.count = Label(f, "", "GameFontHighlightSmall")
  f.count:SetPoint("TOPLEFT", auto, "BOTTOMLEFT", 0, -4)
  f.count:SetWidth(348)

  -- Chat logging: a dropdown of Off, Basic (and Verbose on dev builds), like the destination picker.
  local logLabel = Label(f, "Chat logging:", "GameFontHighlight")
  logLabel:SetPoint("TOPLEFT", f.count, "BOTTOMLEFT", 0, -12)
  local logPick = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  logPick:SetSize(110, 22)
  logPick:SetPoint("LEFT", logLabel, "RIGHT", 8, 0)
  local logArrow = logPick:CreateTexture(nil, "OVERLAY")
  logArrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  logArrow:SetRotation(-math.pi / 2)
  logArrow:SetSize(10, 10)
  logArrow:SetPoint("RIGHT", -8, 0)
  logPick:SetScript("OnClick", function(self)
    local offered = ChatLog.Offered(VERSION, DEV_FLAG, ChatLevel())
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
      -- No menu API on this client: clicking steps through the levels.
      local cur, nextLevel = ChatLevel(), offered[1]
      for i, v in ipairs(offered) do if v == cur then nextLevel = offered[i + 1] or offered[1] end end
      return MA:SetChatLog(nextLevel)
    end
    MenuUtil.CreateContextMenu(self, function(_, root)
      for _, v in ipairs(offered) do
        root:CreateRadio(LOG_TEXT[v], function() return ChatLevel() == v end, function() MA:SetChatLog(v) end)
      end
    end)
  end)
  logPick:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Chat logging")
    GameTooltip:AddLine("What was mailed, warnings and replies to commands always show. Basic adds a line per letter and other routine steps; Verbose (dev builds) adds debugging detail. Also /som log off|basic|verbose.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  logPick:SetScript("OnLeave", GameTooltip_Hide)
  f.logPick = logPick

  -- Works with these mail addons: two columns, like Custodian's bag list; refreshed in RefreshUI.
  local worksLabel = Label(f, "Works with these mail addons", "GameFontNormal")
  worksLabel:SetPoint("TOPLEFT", logLabel, "BOTTOMLEFT", 0, -14)
  local legend = Label(f, "Green with a check: on now, and Mail works alongside it. White: installed but off. Gray: not installed.", "GameFontDisableSmall")
  legend:SetPoint("TOPLEFT", worksLabel, "BOTTOMLEFT", 0, -3)
  legend:SetWidth(348)
  f.works = {}
  for i = 1, #Compat.LIST do
    local fs = Label(f, "", "GameFontHighlightSmall")
    local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
    fs:SetPoint("TOPLEFT", legend, "BOTTOMLEFT", col * 174, -6 - row * 18)
    fs:SetWidth(170)
    f.works[i] = fs
  end

  local send = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  send:SetSize(110, 24)
  send:SetPoint("BOTTOMRIGHT", -14, 12)
  send:SetText("Send now")
  send:SetScript("OnClick", function() MA:Send() end)
  f.send = send

  local routes = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  routes:SetSize(90, 24)
  routes:SetPoint("BOTTOMLEFT", 14, 12)
  routes:SetText("Routes...")
  routes:SetScript("OnClick", function() MA:ShowRoutes() end)
  f.routes = routes

  -- The Standing Orders window (Integrations.lua): which Standing Orders addons mail with Mail, and Send PO.
  local so = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  so:SetSize(120, 24)
  so:SetPoint("LEFT", whatLabel, "LEFT", 220, 0) -- beside "Mailbox buttons:", clear of the bottom row
  so:SetText("Standing Orders...")
  so:SetScript("OnClick", function() MA:ShowIntegrations() end)
  f.so = so

  local chars = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  chars:SetSize(84, 24)
  chars:SetPoint("LEFT", f.pick, "RIGHT", 4, 0)
  chars:SetText("Characters...")
  chars:SetScript("OnClick", function() MA:ShowChars() end)
  f.chars = chars

  local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  close:SetSize(80, 24)
  close:SetPoint("RIGHT", send, "LEFT", -6, 0)
  close:SetText(CLOSE or "Close")
  close:SetScript("OnClick", function() f:Hide() end)

  f:SetScript("OnShow", function() RequestGuildRoster(); RefreshUI() end)
  f:SetScript("OnHide", function() f.message:SetText("") end)
  return f
end

function MA:ShowSettings(message)
  settings = settings or CreateSettings()
  settings.message:SetText(message or "")
  if not settings:IsShown() then
    settings:ClearAllPoints()
    if MailFrame and MailFrame:IsShown() then
      settings:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 8, 0)
    else
      settings:SetPoint("CENTER")
    end
  end
  settings:Show()
  RefreshUI()
end

---------------------------------------------------------------------------------------------------
-- Routes window (the Routes... button in the settings window): the routing model, a row per category,
-- and item routes (drop an item on the slot, then pick its character).

local routesFrame
local ITEM_ROWS = 6

-- A menu of this character and your alts here, plus "No route"; onPick(name or nil).
local function OpenOwnerMenu(owner, current, onPick)
  local mine = db.chars[realm] and db.chars[realm][me]
  local people = { { name = me, class = mine and mine.class, note = " (this character)" } }
  for _, a in ipairs(AltsHere()) do
    if not a.partial then people[#people + 1] = a end
  end
  if not (MenuUtil and MenuUtil.CreateContextMenu) then
    -- No menu API on this client: clicking steps through the characters, then back to "No route".
    local nextOne = people[1]
    for i, p in ipairs(people) do
      if p.name == current then nextOne = people[i + 1] end
    end
    return onPick(nextOne and nextOne.name or nil)
  end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateRadio("|cff888888No route (to the bank)|r", function() return current == nil end, function() onPick(nil) end)
    for _, p in ipairs(people) do
      root:CreateRadio(ClassColored(p.name, p.class) .. (p.level and (" (" .. p.level .. ")") or "") .. (p.note or ""),
        function() return current == p.name end, function() onPick(p.name) end)
    end
  end)
end

local function OwnerText(name)
  if not name then return "|cff888888No route (to the bank)|r" end
  if IsMe(name) then return DestText(name) .. " |cff888888(kept here)|r" end
  return DestText(name)
end

local function CreateRoutes()
  local f = CreateFrame("Frame", "StandingOrdersMailRoutesFrame", UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(400, 650)
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:Hide()
  tinsert(UISpecialFrames, "StandingOrdersMailRoutesFrame")
  local title = f.TitleText or Label(f, "", "GameFontHighlight")
  if not f.TitleText then title:SetPoint("TOP", 0, -5) end
  title:SetText(NAME .. ": routes")
  local logo = f:CreateTexture(nil, "OVERLAY")
  logo:SetTexture(ICON)
  logo:SetSize(16, 16)
  logo:SetPoint("RIGHT", title, "LEFT", -4, 0)

  f.where = Label(f, "", "GameFontHighlight")
  f.where:SetPoint("TOPLEFT", 16, -32)
  f.where:SetWidth(368)

  -- The routing model.
  f.models = {}
  local prev = f.where
  local MODEL_NOTE = {
    hub = "Through the bank: everything goes to the bank first; it forwards routed items when it opens a mailbox.",
    direct = "Direct: routed items go straight to their character; the bank never forwards anything.",
  }
  -- One or the other, so radio buttons (the label is clickable too).
  for _, model in ipairs(Route.MODELS) do
    local rb = CreateFrame("CheckButton", "StandingOrdersMailModel_" .. model, f, "UIRadioButtonTemplate")
    rb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", prev == f.where and 2 or 0, prev == f.where and -8 or -10)
    rb.Text = rawget(rb, "Text") or rawget(rb, "text") or _G["StandingOrdersMailModel_" .. model .. "Text"]
    rb.Text:SetFontObject("GameFontNormalSmall")
    rb.Text:SetText(MODEL_NOTE[model])
    rb.Text:SetWidth(330)
    rb.Text:SetJustifyH("LEFT")
    rb:SetHitRectInsets(0, -330, -4, -4)
    rb:SetScript("OnClick", function(self) self:SetChecked(true); MA:SetModel(model) end)
    f.models[model] = rb
    prev = rb
  end

  -- A row per category: its label and a button naming its character (suggestions pick masters, at 300).
  local catLabel = Label(f, "Categories (the character that holds everything of its kind, marked Mail or not)", "GameFontNormal")
  catLabel:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 4, -12)
  catLabel:SetWidth(360) -- wraps inside the window
  catLabel:SetJustifyH("LEFT")
  f.cats = {}
  prev = catLabel
  for _, c in ipairs(Route.CATEGORIES) do
    local label = Label(f, c.label, "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, prev == catLabel and -8 or -10)
    label:SetWidth(150)
    local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btn:SetSize(200, 20)
    btn:SetPoint("LEFT", label, "LEFT", 160, 0)
    -- A dropdown, like "Send to": the arrow says it opens a list of your characters.
    local arrow = btn:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    arrow:SetRotation(-math.pi / 2)
    arrow:SetSize(10, 10)
    arrow:SetPoint("RIGHT", -8, 0)
    btn:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(c.label)
      GameTooltip:AddLine("Click to pick the character that gets these, or No route to send them to the bank.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    btn:SetScript("OnClick", function(self)
      OpenOwnerMenu(self, Routes().cats[c.key], function(name) MA:SetRoute("cat", c.key, name) end)
    end)
    f.cats[c.key] = btn
    prev = label
  end

  local suggest = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  suggest:SetSize(150, 22)
  suggest:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -10)
  suggest:SetText("Use suggestions")
  suggest:SetScript("OnClick", function()
    local s, n = MA:SuggestRoutes(), 0
    for _, c in ipairs(Route.CATEGORIES) do
      if s[c.key] then MA:SetRoute("cat", c.key, s[c.key]); n = n + 1 end
    end
    if n == 0 then Print("No suggestions: log into each alt once (and open its profession windows) so its class and professions are known.") end
  end)
  suggest:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Use suggestions")
    GameTooltip:AddLine("Fills the categories with no route from your characters' classes and professions: lockboxes to a rogue, cloth to a tailor, and so on.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  suggest:SetScript("OnLeave", GameTooltip_Hide)
  f.suggest = suggest

  -- Item routes: a drop slot, then the list.
  local itemLabel = Label(f, "Items (win over their category)", "GameFontNormal")
  itemLabel:SetPoint("TOPLEFT", suggest, "BOTTOMLEFT", 0, -12)
  local slot = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  slot:SetSize(200, 22)
  slot:SetPoint("TOPLEFT", itemLabel, "BOTTOMLEFT", 0, -6) -- under its label, inside the window
  slot:SetText("Drop an item here")
  local function TakeItem(self)
    local kind, id
    if GetCursorInfo then kind, id = GetCursorInfo() end
    if kind ~= "item" or not id then return Print("Pick up an item from your bags, then click here.") end
    ClearCursor()
    OpenOwnerMenu(self, Routes().items[id], function(name) MA:SetRoute("item", id, name) end)
  end
  slot:SetScript("OnClick", TakeItem)
  slot:SetScript("OnReceiveDrag", TakeItem)
  f.slot = slot
  f.items = {}
  prev = slot
  -- Each row: the item's icon and link (hover for its tooltip), its character, and x to remove it.
  for i = 1, ITEM_ROWS do
    local line = CreateFrame("Button", nil, f)
    line:SetSize(320, 18)
    line:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, i == 1 and -10 or -6)
    local icon = line:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", 0, 0)
    local row = Label(line, "", "GameFontHighlightSmall")
    row:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    row:SetWidth(298)
    line:SetScript("OnEnter", function(self)
      if not self.id then return end
      ns.ItemTip(self, self.id)
    end)
    line:SetScript("OnLeave", GameTooltip_Hide)
    local x = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    x:SetSize(22, 18)
    x:SetText("x")
    x:SetPoint("LEFT", line, "LEFT", 330, 0)
    f.items[i] = { line = line, icon = icon, text = row, remove = x }
    prev = line
  end
  f.more = Label(f, "", "GameFontDisableSmall")
  f.more:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -6)

  local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  close:SetSize(80, 24)
  close:SetPoint("BOTTOMRIGHT", -14, 12)
  close:SetText(CLOSE or "Close")
  close:SetScript("OnClick", function() f:Hide() end)

  f:SetScript("OnShow", function() RefreshUI() end)
  return f
end

function RefreshRoutes()
  local f = routesFrame
  if not (f and f:IsShown()) then return end
  local rules, model = Routes(), Model()
  f.where:SetText(("Routes on %s (%s). Items with no route go to the bank, %s."):format(Place(), faction or "?",
    DestText(MA:GetDestination())))
  for m, rb in pairs(f.models) do rb:SetChecked(model == m) end
  for key, btn in pairs(f.cats) do btn:SetText(OwnerText(rules.cats[key])) end
  local ids = {}
  for id in pairs(rules.items) do ids[#ids + 1] = id end
  table.sort(ids)
  for i, row in ipairs(f.items) do
    local id = ids[i]
    row.line.id = id
    if id then
      row.text:SetText(ItemLinkText(id) .. "  ->  " .. OwnerText(rules.items[id]))
      row.icon:SetTexture((GetInstant and select(5, GetInstant(id))) or "Interface\\Icons\\INV_Misc_QuestionMark")
      row.icon:Show()
      row.remove:Show()
      row.remove:SetScript("OnClick", function() MA:SetRoute("item", id, nil) end)
    else
      row.text:SetText(i == 1 and "|cff888888None yet.|r" or "")
      row.icon:Hide()
      row.remove:Hide()
    end
  end
  f.more:SetText(#ids > ITEM_ROWS and ("and %d more: /som routes lists them all"):format(#ids - ITEM_ROWS) or "")
end

function MA:ShowRoutes()
  routesFrame = routesFrame or CreateRoutes()
  if not routesFrame:IsShown() then
    routesFrame:ClearAllPoints()
    if settings and settings:IsShown() then
      routesFrame:SetPoint("TOPLEFT", settings, "TOPRIGHT", 8, 0)
    else
      routesFrame:SetPoint("CENTER")
    end
  end
  routesFrame:Show()
  RefreshUI()
end

---------------------------------------------------------------------------------------------------
-- Forgetting a character, and the characters window (/som alts, or Characters... in the settings).

-- Removes a character you deleted or renamed; it comes back if it logs in with Mail again.
function MA:Forget(name)
  local rec, key, n = FindAlt(name or "")
  if not rec then return Err("%s isn't a character %s knows.", name or "?", NAME) end
  if key == realm and n == me then return Err("That's this character.") end
  db.chars[key][n] = nil
  Print("Forgot %s (%s). It comes back if it logs in with %s again.", n, key, NAME)
  RefreshUI()
  return true
end

local charsFrame
local CHAR_ROWS = 16

-- This realm's characters, both factions: this one first, then by faction (yours first) and name.
local function CharsHere()
  local list = {}
  for name, rec in pairs(db.chars[realm] or {}) do
    list[#list + 1] = { name = name, rec = rec, mine = name == me }
  end
  table.sort(list, function(a, b)
    if a.mine ~= b.mine then return a.mine end
    local fa, fb = a.rec.faction == faction, b.rec.faction == faction
    if fa ~= fb then return fa end
    return a.name < b.name
  end)
  return list
end

local function CreateChars()
  local f = CreateFrame("Frame", "StandingOrdersMailCharsFrame", UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(340, 120 + CHAR_ROWS * 20)
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:Hide()
  tinsert(UISpecialFrames, "StandingOrdersMailCharsFrame")
  local title = f.TitleText or Label(f, "", "GameFontHighlight")
  if not f.TitleText then title:SetPoint("TOP", 0, -5) end
  title:SetText(NAME .. ": characters")

  f.where = Label(f, "", "GameFontHighlight")
  f.where:SetPoint("TOPLEFT", 16, -32)
  f.where:SetWidth(308)
  local note = Label(f, "A character is known once it logs in with " .. NAME .. ". Forget one you deleted: it comes back if it logs in again.", "GameFontDisableSmall")
  note:SetPoint("TOPLEFT", f.where, "BOTTOMLEFT", 0, -4)
  note:SetWidth(308)

  f.rows = {}
  local prev = note
  for i = 1, CHAR_ROWS do
    local text = Label(f, "", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, i == 1 and -8 or -6)
    text:SetWidth(270)
    text:SetJustifyH("LEFT")
    local x = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    x:SetSize(22, 18)
    x:SetText("x")
    x:SetPoint("LEFT", text, "LEFT", 284, 0)
    x:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine("Forget " .. (self.name or ""))
      GameTooltip:AddLine("For a character you deleted or renamed. It comes back if it logs in again.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    x:SetScript("OnLeave", GameTooltip_Hide)
    f.rows[i] = { text = text, forget = x }
    prev = text
  end
  f.more = Label(f, "", "GameFontDisableSmall")
  f.more:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -6)

  local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  close:SetSize(80, 24)
  close:SetPoint("BOTTOMRIGHT", -14, 12)
  close:SetText(CLOSE or "Close")
  close:SetScript("OnClick", function() f:Hide() end)

  f:SetScript("OnShow", function() RefreshUI() end)
  return f
end

function RefreshChars()
  local f = charsFrame
  if not (f and f:IsShown()) then return end
  f.where:SetText(("Characters on %s:"):format(Place()))
  local list, dest = CharsHere(), MA:GetDestination()
  for i, row in ipairs(f.rows) do
    local c = list[i]
    if c then
      local r = c.rec
      local text = ClassColored(c.name, r.class) .. (" |cff888888(%s, %s)|r"):format(r.level or "?", r.faction or "?")
      if c.mine then text = text .. " |cff888888- this character|r"
      elseif dest and c.name == dest then text = text .. " |cff33ff99- destination|r" end
      row.text:SetText(text)
      row.forget.name = c.name
      if c.mine then row.forget:Hide() else row.forget:Show() end
      row.forget:SetScript("OnClick", function() MA:Forget(c.name) end)
    else
      row.text:SetText("")
      row.forget:Hide()
    end
  end
  f.more:SetText(#list > CHAR_ROWS and ("and %d more: /som alts lists them all"):format(#list - CHAR_ROWS) or "")
end

function MA:ShowChars()
  charsFrame = charsFrame or CreateChars()
  if not charsFrame:IsShown() then
    charsFrame:ClearAllPoints()
    if settings and settings:IsShown() then
      charsFrame:SetPoint("TOPLEFT", settings, "TOPRIGHT", 8, 0)
    else
      charsFrame:SetPoint("CENTER")
    end
  end
  charsFrame:Show()
  RefreshUI()
end

---------------------------------------------------------------------------------------------------
-- Mailbox buttons: [Mail marked (n)] [Mail all (n)] [gear], in a holder of their own. Under the mail window while it's visible;
-- when another addon replaces that window (TradeSkillMaster hides it, ForeverMail and Kerzo Postal Suite make
-- it invisible and unclickable), the holder becomes a small bar you drag by its icon, kept where you leave it.
-- The buttons used to be the mail window's children, so they vanished with it, or stayed clickable unseen.

local mailButtons, holder -- the mailbox buttons ({ marked, all }) and the bar they sit in

local function MailWindowUsable()
  if not (MailFrame and MailFrame:IsShown()) then return false end
  local alpha = (MailFrame.GetEffectiveAlpha and MailFrame:GetEffectiveAlpha()) or (MailFrame.GetAlpha and MailFrame:GetAlpha()) or 1
  return alpha > 0.1
end

-- TradeSkillMaster's windows have no names of their own: each is listed in UISpecialFrames (so Escape closes
-- it) under its table address, "table: ...". The one shown while the mailbox is open is its mail window.
local function TSMWindow()
  if not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("TradeSkillMaster")) then return end
  for _, name in ipairs(UISpecialFrames or {}) do
    local f = type(name) == "string" and name:find("^table: ") and _G[name]
    if f and f.IsShown and f:IsShown() and ((f.GetWidth and f:GetWidth()) or 0) >= 300 then return f end
  end
end
ns.TSMWindow = TSMWindow

local function PlaceHolder()
  if not holder then return end
  if not mailOpen and not ns.demoBar then holder:Hide(); return end -- the demo tour shows it floating
  local docked = MailWindowUsable()
  local tsm = (not docked and TSMWindow()) or nil
  if holder:IsShown() and holder.docked == docked and holder.tsm == tsm then return end
  holder.docked, holder.tsm = docked, tsm
  holder:ClearAllPoints()
  if docked then
    holder:SetPoint("TOPRIGHT", MailFrame, "BOTTOMRIGHT", 0, -2)
    holder.grip:Hide(); holder.bg:Hide()
    holder:EnableMouse(false)
  elseif tsm then
    -- On top of TradeSkillMaster's window, right-aligned like a tab, so it moves with that window.
    holder:SetPoint("BOTTOMRIGHT", tsm, "TOPRIGHT", 0, 2)
    holder.grip:Show(); holder.bg:Show()
    holder:EnableMouse(false)
  else
    local p = db.bar
    if p then holder:SetPoint(p.point, UIParent, p.rel, p.x, p.y) else holder:SetPoint("TOP", UIParent, "TOP", 0, -140) end
    holder.grip:Show(); holder.bg:Show()
    holder:EnableMouse(true)
  end
  holder:Show()
  RefreshUI() -- stacked under the mail window, side by side elsewhere (LayoutMailButtons)
  Debug("mailbox buttons %s", docked and "under the mail window" or tsm and "on top of TradeSkillMaster's mail window" or "on their own bar (the mail window is hidden or replaced)")
end
ns.PlaceHolder = PlaceHolder

local function CreateHolder()
  holder = CreateFrame("Frame", "StandingOrdersMailBar", UIParent)
  holder:SetSize(152, 26)
  holder:SetFrameStrata("HIGH")
  holder:SetClampedToScreen(true)
  holder:SetMovable(true)
  holder:RegisterForDrag("LeftButton")
  holder:SetScript("OnDragStart", function(self) if not (self.docked or self.tsm) then self:StartMoving() end end)
  holder:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint(1)
    if point then db.bar = { point = point, rel = rel, x = x, y = y } end
  end)
  local bg = holder:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0, 0, 0, 0.6)
  holder.bg = bg
  local grip = holder:CreateTexture(nil, "ARTWORK")
  grip:SetTexture(ICON)
  grip:SetSize(20, 20)
  grip:SetPoint("LEFT", 3, 0)
  holder.grip = grip
  holder:SetScript("OnEnter", function(self)
    if self.docked then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(ICON_TEXT .. NAME)
    GameTooltip:AddLine("Another addon replaced the mail window, so its buttons wait here. Drag the icon to move it.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  holder:SetScript("OnLeave", GameTooltip_Hide)
  local tick = 0
  holder:SetScript("OnUpdate", function(_, elapsed)
    tick = tick + (elapsed or 0)
    if tick < 0.5 then return end
    tick = 0
    PlaceHolder()
  end)
  holder:Hide()
end

local function CreateMailButtons()
  if not MailFrame or mailButtons then return end
  CreateHolder()
  local gear = CreateFrame("Button", "StandingOrdersMailSettingsButton", holder, "UIPanelButtonTemplate")
  gear:SetSize(24, 22)
  gear:SetPoint("RIGHT", holder, "RIGHT", -2, 0)
  local icon = gear:CreateTexture(nil, "OVERLAY")
  icon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
  icon:SetSize(14, 14)
  icon:SetPoint("CENTER")
  gear:SetScript("OnClick", function() MA:ShowSettings() end)
  gear:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ICON_TEXT .. NAME .. " settings")
    GameTooltip:Show()
  end)
  gear:SetScript("OnLeave", GameTooltip_Hide)

  holder.gear = gear
  -- [Mail marked (n)] [Mail all (n)] [gear]: each button shows only while it's turned on (LayoutMailButtons).
  mailButtons = {}
  for _, mode in ipairs({ "marked", "all" }) do
    local b = CreateFrame("Button", mode == "marked" and "StandingOrdersMailButton" or "StandingOrdersMailAllButton", holder, "UIPanelButtonTemplate")
    b:SetSize(112, 22)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, mouse)
      if mouse == "RightButton" then return MA:ShowSettings() end
      MA:Send(false, mode)
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(ICON_TEXT .. MODE_TEXT[mode])
      local dest = MA:GetDestination()
      GameTooltip:AddLine("Mails " .. MODE_LONG[mode] .. ", 12 to a letter.", 1, 1, 1, true)
      if mode == "all" and not CUS then
        GameTooltip:AddLine(CUS_NAME .. " isn't installed, so nothing is protected.", 1, 0.5, 0.25, true)
      end
      GameTooltip:AddLine("To: " .. DestText(dest), 1, 1, 1)
      if dest and not FindAlt(dest) then
        GameTooltip:AddLine("Not one of your characters: items sent to them are theirs.", 1, 0.5, 0.25, true)
      end
      if dest then
        local small = {}
        GameTooltip:AddLine(("%d stacks to send"):format(#Collect(nil, mode, small)), 1, 1, 1)
        if #small > 0 then
          GameTooltip:AddLine(("%d more held back by your %d%% minimum stack size"):format(#small, Select.MinStack(db.minStack)), 1, 0.82, 0, true)
        end
      else
        GameTooltip:AddLine(("No bank character set for %s, %s yet, so nothing can be sent. Click to pick one."):format(Place(), faction or "?"), 1, 0.5, 0.25, true)
      end
      GameTooltip:AddLine("Right-click: settings", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    mailButtons[mode] = b
  end
end

-- Shows the buttons that are on, with their counts, and sizes the bar to fit. Under the standard mail window
-- they stack (Mail marked above Mail all, the gear beside the top one), so the bar stays clear of the Inbox and
-- Send Mail tabs; on TradeSkillMaster's window and the floating bar they sit side by side, right to left from the gear.
local function LayoutMailButtons(counts)
  if not (mailButtons and holder) then return end
  local stacked = holder.docked == true
  holder.stacked = stacked
  local gear = holder.gear
  gear:ClearAllPoints()
  if stacked then gear:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -2, -2) else gear:SetPoint("RIGHT", holder, "RIGHT", -2, 0) end
  -- Without a bank character nothing can be sent, and "(0)" would look like nothing is marked.
  local noBank = MA:GetDestination() == nil
  local width = noBank and 144 or 112
  local prev, shown = nil, 0
  for _, mode in ipairs(stacked and { "marked", "all" } or { "all", "marked" }) do
    local b = mailButtons[mode]
    if ButtonOn(mode) then
      b:ClearAllPoints()
      if stacked then
        if prev then b:SetPoint("TOPRIGHT", prev, "BOTTOMRIGHT", 0, -2) else b:SetPoint("TOPRIGHT", gear, "TOPLEFT", -2, 0) end
      else
        b:SetPoint("RIGHT", prev or gear, "LEFT", -2, 0)
      end
      b:SetWidth(width)
      b:SetText(run.active and "Sending..." or noBank and MODE_TEXT[mode] .. " (no bank)" or ("%s (%d)"):format(MODE_TEXT[mode], counts and counts[mode] or 0))
      b:SetEnabled(not run.active)
      b:Show()
      prev, shown = b, shown + 1
    else
      b:Hide()
    end
  end
  if stacked then
    holder:SetSize(28 + width + 2, math.max(1, shown) * 24 + 2)
  else
    holder:SetSize(28 + 26 + (width + 2) * shown, 26) -- the gear, room for the drag icon, and each button
  end
end

function RefreshUI()
  if not db then return end
  ns.LagCount("refresh")
  ns.LagLap("setup")
  RefreshRoutes()
  ns.LagLap("routes")
  RefreshChars()
  ns.LagLap("chars")
  local dest = MA:GetDestination()
  local counts = { marked = CountMailItems("marked"), all = CountMailItems("all") }
  ns.LagLap("counts")
  LayoutMailButtons(counts)
  ns.LagLap("buttons")
  if ns.PO and ns.PO.RefreshPanel then ns.PO.RefreshPanel() end -- Send PO, beside the mail window (SendPOPanel.lua)
  ns.LagLap("panel")
  if ns.DemoMarks then ns.DemoMarks() end -- the DEMO marker on every window (Demo.lua)
  if ns.RefreshIntegrations then ns.RefreshIntegrations() end -- the Standing Orders window (Integrations.lua)
  ns.LagLap("integr")
  if settings and settings:IsShown() then
    settings.destLabel:SetText(("Send to (%s, %s):"):format(Place(), faction or "?"))
    for mode, cb in pairs(settings.modes) do cb:SetChecked(ButtonOn(mode)) end
    settings.autoPick:SetText(AUTO_TEXT[Autopilot()])
    settings.logPick:SetText(LOG_TEXT[ChatLevel()])
    local pct = Select.MinStack(db.minStack)
    settings.minLabel:SetText(pct == 0 and "Mail any amount of an item" or ("Only mail an item once I hold %d%% of a stack"):format(pct))
    if settings.minStack:GetValue() ~= pct then settings.minStack:SetValue(pct) end
    -- Without Custodian's Mail level, Mail marked can't be picked: grey it out (a disabled button keeps its
    -- label's color otherwise).
    for _, w in ipairs({ settings.modes.marked }) do
      w:SetEnabled(MAIL_LEVEL ~= nil)
      if MAIL_LEVEL then w.Text:SetTextColor(1, 0.82, 0) else w.Text:SetTextColor(0.5, 0.5, 0.5) end
    end
    if not MAIL_LEVEL then
      settings.modeNote:SetText("|cffff8040Mail marked needs " .. CUS_NAME .. (CUS and " with a Mail level: update it."
        or (" (" .. CUS_URL .. "). Without it, Mail all sends every unbound item: nothing is protected.")) .. "|r")
    else
      settings.modeNote:SetText("Mark items Mail with Alt+Click in your bags. Mail all skips Junk (for selling here), Confirm, Locked and Always on me items, and VendorFlip's held items.")
    end
    settings.idle:SetText((not ButtonOn("marked") and not ButtonOn("all") and Autopilot() == "off")
      and ("Both buttons and the autopilot are off, so " .. NAME .. " does nothing.") or "")
    settings.pick:SetText(DestText(dest) .. "   ")
    if dest and IsMe(dest) then
      settings.warning:SetText(Model() == "hub" and "This character is the bank: it only forwards routed items to their characters."
        or "This character is the bank, and with direct routes it never sends (the autopilot stays quiet here).")
    elseif dest and SURNAMES and FindAlt(dest) and not FindAlt(dest).full then
      settings.warning:SetText(("%s was saved without a surname, so letters to them won't arrive. Log into them once, or type their full name."):format(dest))
    elseif dest and not FindAlt(dest) then
      settings.warning:SetText(("Warning: %s isn't one of your characters. Items mailed to them are theirs, and you can't take them back."):format(dest))
    elseif #AltsHere() == 0 then
      settings.warning:SetText("No other characters known on this " .. PlaceWord() .. " and faction yet: log into each alt once with Standing Orders: Mail enabled.")
    else
      settings.warning:SetText("")
    end
    settings.count:SetText(("To send: %d stack%s with Mail marked, %d with Mail all (soulbound items can't be mailed). Routing: %s."):format(
      counts.marked, counts.marked == 1 and "" or "s", counts.all, MODEL_TEXT[Model()]))
    settings.send:SetEnabled(mailOpen and not run.active)
    settings.send:SetText(run.active and "Sending..." or "Send now")
    for i, e in ipairs(MailAddons()) do
      if settings.works[i] then settings.works[i]:SetText(e.text) end
    end
  end
end

---------------------------------------------------------------------------------------------------
-- Settings page (Esc > Options > AddOns > Standing Orders: Mail): points to the window.

local category

local function CreatePanel()
  local panel = CreateFrame("Frame")
  panel.name = NAME
  local logo = panel:CreateTexture(nil, "ARTWORK")
  logo:SetTexture(ICON)
  logo:SetSize(32, 32)
  logo:SetPoint("TOPLEFT", 16, -12)
  local title = Label(panel, NAME, "GameFontNormalLarge")
  title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
  local note = Label(panel, "Mails items to a character you choose (per " .. PlaceWord() .. " and faction): either the ones you've marked Mail in Standing Orders, " ..
    "or everything that isn't soulbound. " ..
    "Use the Mail marked and Mail all buttons under the mailbox, or set the autopilot to send when a mailbox opens.", "GameFontHighlight")
  note:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -8)
  note:SetWidth(560)
  local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  open:SetSize(200, 24)
  open:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -12)
  open:SetText("Open " .. NAME .. " settings")
  open:SetScript("OnClick", function()
    if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
    MA:ShowSettings()
  end)
  if Settings and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
    category = panel
  end
end

---------------------------------------------------------------------------------------------------
-- Slash commands

local function Help()
  Journal("sm-help", true, "help shown")
  Print("Commands:")
  print("  /som - send: the autopilot's choice, else the first mailbox button that's on (mailbox must be open)")
  print("  /som marked - mail " .. MODE_LONG.marked .. " (mailbox must be open)")
  print("  /som all - mail " .. MODE_LONG.all)
  print("  /som button marked|all on|off - show or hide that mailbox button (now: Mail marked " .. (ButtonOn("marked") and "on" or "off") .. ", Mail all " .. (ButtonOn("all") and "on" or "off") .. ")")
  for _, line in ipairs(ns.PO and ns.PO.HELP or {}) do print("  " .. line) end
  print("  /som settings - open the settings (also /som config, /som options)")
  print("  /som to <name> - set the destination for this " .. PlaceWord() .. " and faction (/som to clear removes it)")
  print("  /som auto off|marked|all - when a mailbox opens, send nothing, Mail marked or Mail all (now: " .. Autopilot() .. ")")
  print("  /som minstack <0-100> - only mail an item once you hold that % of a stack (now: " .. Select.MinStack(db and db.minStack) .. "%; 0: any amount)")
  print("  /som model hub|direct - routed items go through the bank, or straight to their character (now: " .. Model() .. ")")
  print("  /som route <category|item link|item ID> <character>|clear - send those items to that character")
  print("  /som routes - list routes and suggestions")
  print("  /som alts - list the characters it knows, and open the characters window")
  print("  /som forget <name> - remove a deleted character from the list")
  print("  /som demo - a two-minute tour of every feature with made-up alts and bags (next, back, off, list, or a step's name)")
  print("  /som whatsnew - what's new in this version (with a button for the tour)")
  print("  /som status - show settings")
  print("  /som log off|basic|verbose - how much it logs to chat (now: " .. LOG_TEXT[ChatLevel()] .. ")")
  print("  /som debug - verbose logging on or off")
  print("  /som help (or /som ?) - this list")
  print("  Mark items Mail in " .. CUS_NAME .. ": Alt+Click in your bags, or /soc mail <item>.")
end

local function Status()
  local dest = MA:GetDestination()
  Print("Status:")
  print(("  %s (%s): send to %s"):format(Place(), faction or "?", DestText(dest)))
  print("  autopilot: " .. Autopilot() .. ", mailbox open: " .. tostring(mailOpen) ..
    ", sending: " .. tostring(run.active))
  print(("  buttons: Mail marked %s (%d stacks), Mail all %s (%d stacks)%s"):format(ButtonOn("marked") and "on" or "off", CountMailItems("marked"),
    ButtonOn("all") and "on" or "off", CountMailItems("all"), CUS and "" or (" (|cffff8040nothing protected, no " .. CUS_NAME .. "|r)")))
  local rules, nRoutes = Routes(), 0
  for _ in pairs(rules.cats) do nRoutes = nRoutes + 1 end
  for _ in pairs(rules.items) do nRoutes = nRoutes + 1 end
  print(("  routes: %d, %s (/som routes)"):format(nRoutes, MODEL_TEXT[Model()]))
  print(("  known characters here: %d"):format(#AltsHere()))
  print(("  chat logging: %s (/som log)"):format(LOG_TEXT[ChatLevel()]))
  if not CUS then print("  " .. CUS_NAME .. ": |cffff8040not installed|r (" .. CUS_URL .. ")")
  elseif not MAIL_LEVEL then print("  |cffff4040" .. CUS_NAME .. " has no Mail level: update it.|r") end
  if ns.PO then print("  " .. ns.PO.StatusLine()) end
end

-- What SendPO.lua (Send PO: Standing Orders: Professional's crafting materials) shares with this file.
ns.M = {
  Print = Print, Err = Err, Warn = Warn, Log = Log, Debug = Debug, Journal = Journal, FindAlt = FindAlt, IsMe = IsMe,
  SlotLevel = SlotLevel, HeldByVendorFlip = HeldByVendorFlip, MailBusy = MailBusy, SendSlotsUsed = SendSlotsUsed,
  CursorBusy = CursorBusy, WaitReason = WaitReason, RunTimers = RunTimers,
  Refresh = function() RefreshUI() end, DB = function() return db end, Me = function() return me, realm, faction end,
  MailOpen = function() return mailOpen end, Sending = function() return run.active end,
  NAME = NAME, ICON_TEXT = ICON_TEXT, SURNAMES = SURNAMES, MAIL_LEVEL = MAIL_LEVEL, CUS = CUS,
  ATTACH_SETTLE = ATTACH_SETTLE, NEXT_LETTER = NEXT_LETTER, SERVER_TIMEOUT = SERVER_TIMEOUT,
}

-- Send PO: the button, /som po, a key binding. target: nil (everything), a group, a tier or a crafter (SendPO.lua).
function MA:SendPO(target) if ns.PO then ns.PO.Send(target) end end
function MA:RefreshAll() RefreshUI() end -- after a setting changes in another file's window

-- LagLens (optional, LagLensReports.lua): at each lag snapshot, whether Mail was at work. Only what Mail already
-- keeps, no scanning, and never a name: the destination and recipients stay out.
ns.LagProvide(function()
  return {
    mailOpen = mailOpen, sending = run.active, poSending = ns.PO and ns.PO.Sending() or false,
    autopilot = db and Autopilot() or "off", demo = ns.demo and true or false,
  }
end)

-- A read-only view of the addon's state, for Mechanic's in-game tests (Mechanic.lua).
function ns.Snapshot()
  local dest = db and MA:GetDestination()
  return {
    po = ns.PO and ns.PO.Snapshot(),
    loaded = db ~= nil, realm = realm, me = me, faction = faction, surnames = SURNAMES,
    dest = dest, destIsAlt = dest and FindAlt(dest) ~= nil or false, destIsMe = dest and IsMe(dest) or false,
    mode = Mode(), autopilot = db and Autopilot(), buttons = db and { marked = ButtonOn("marked"), all = ButtonOn("all") }, mailOpen = mailOpen, sending = run.active,
    stacks = db and CountMailItems() or 0, alts = db and realm and #AltsHere() or 0,
    custodian = CUS ~= nil, mailLevel = MAIL_LEVEL, chatLog = db and ChatLevel(), chatLogSaved = db and db.chatLog ~= nil, version = VERSION, devFlag = DEV_FLAG, button = mailButtons ~= nil, model = db and realm and Model(),
  }
end

local function ListAlts()
  Print("Characters %s knows:", NAME)
  local realms = {}
  for r in pairs(db.chars) do realms[#realms + 1] = r end
  table.sort(realms)
  for _, r in ipairs(realms) do
    local names = {}
    for n, rec in pairs(db.chars[r]) do
      names[#names + 1] = ClassColored(n, rec.class) .. " (" .. (rec.level or "?") .. ", " .. (rec.faction or "?") .. ")"
    end
    table.sort(names)
    print("  " .. r .. ": " .. table.concat(names, ", "))
  end
end

SLASH_SOM1 = "/som"
SlashCmdList.SOM = function(msg)
  local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = cmd:lower()
  if cmd == "" or cmd == "send" then
    MA:Send(false, (rest == "marked" or rest == "all") and rest or nil)
  elseif cmd == "marked" or cmd == "all" then
    MA:Send(false, cmd)
  elseif cmd == "button" or cmd == "buttons" then
    local m, v = rest:lower():match("^(%S*)%s*(%S*)$")
    if (m == "marked" or m == "all") and (v == "on" or v == "off") then MA:SetButton(m, v == "on")
    else Err("Use /som button marked|all on|off (now: Mail marked %s, Mail all %s).", ButtonOn("marked") and "on" or "off", ButtonOn("all") and "on" or "off") end
  elseif cmd == "po" and rest:lower():match("^%s*settings%s*$") or cmd == "integrations" or cmd == "standing" then
    MA:ShowIntegrations()
  elseif cmd == "po" then
    if ns.PO then ns.PO.Command(rest) end
  elseif cmd == "config" or cmd == "settings" or cmd == "options" then
    MA:ShowSettings()
  elseif cmd == "to" then
    if rest == "" then return MA:ShowSettings() end
    if rest:lower() == "clear" or rest:lower() == "none" then return MA:SetDestination(nil) end
    MA:SetDestination(rest)
  elseif cmd == "auto" then
    local v = rest:lower()
    if v == "on" then v = MAIL_LEVEL and "marked" or "all" end
    if v == "off" or v == "marked" or v == "all" then MA:SetAutopilot(v)
    elseif v == "" then Print("Autopilot: %s.", Autopilot() == "off" and "off" or MODE_TEXT[Autopilot()])
    else Err("Use /som auto off, marked or all.") end
  elseif cmd == "minstack" then
    local v = tonumber((rest:gsub("%%", "")))
    if v then
      db.minStack = Select.MinStack(v)
      Print(db.minStack == 0 and "Mailing any amount of an item." or "Mailing an item once you hold %d%% of a stack.", db.minStack)
      RefreshUI()
    else Err("Use /som minstack <0-100> (now %d%%; 0 mails any amount).", Select.MinStack(db.minStack)) end
  elseif cmd == "model" then
    local v = rest:lower()
    if v == "hub" or v == "bank" then MA:SetModel("hub")
    elseif v == "direct" then MA:SetModel("direct")
    elseif v == "" then Print("Routing: %s.", MODEL_TEXT[Model()])
    else Err("Use /som model hub or direct.") end
  elseif cmd == "route" then
    local id, who = rest:match("|Hitem:(%d+)"), nil
    local kind, key
    if id then
      kind, key, who = "item", tonumber(id), rest:match("|h|r%s*(.-)%s*$") or ""
    else
      local w, r2 = rest:match("^(%S*)%s*(.-)$")
      if tonumber(w) then kind, key = "item", tonumber(w)
      elseif Route.Get(w:lower()) then kind, key = "cat", w:lower() end
      who = r2
    end
    if not kind then
      local keys = {}
      for _, c in ipairs(Route.CATEGORIES) do keys[#keys + 1] = c.key end
      return Err("Use /som route <category|item link|item ID> <character>, or ... clear. Categories: %s.", table.concat(keys, ", "))
    end
    if who == "" then return Err("Which character? /som route %s <character>, or clear.", rest) end
    MA:SetRoute(kind, key, (who:lower() ~= "clear" and who:lower() ~= "none") and who or nil)
  elseif cmd == "routes" then
    ListRoutes()
    MA:ShowRoutes()
  elseif cmd == "alts" or cmd == "chars" or cmd == "characters" then
    ListAlts()
    MA:ShowChars()
  elseif cmd == "forget" then
    MA:Forget(rest)
  elseif cmd == "status" then
    Status()
  elseif cmd == "log" then
    local v = rest:lower()
    if v == "" then Print("Chat logging: %s.", LOG_TEXT[ChatLevel()])
    elseif ChatLog.LEVELS[v] then MA:SetChatLog(v)
    else Err("Use /som log off|basic|verbose (now: %s).", LOG_TEXT[ChatLevel()]) end
  elseif cmd == "debug" then
    -- The old debug toggle: verbose on, then back to the level you had before (never resets your choice).
    if ChatLevel() ~= "verbose" then db.chatLogBeforeDebug = ChatLevel(); MA:SetChatLog("verbose")
    else MA:SetChatLog(db.chatLogBeforeDebug or "basic"); db.chatLogBeforeDebug = nil end
  elseif cmd == "whatsnew" or cmd == "news" then
    if ns.WhatsNewCommand then ns.WhatsNewCommand() end
  elseif cmd == "demo" or cmd == "tour" then
    if ns.Demo then ns.Demo.Command(rest) end
  elseif cmd == "help" or cmd == "?" then
    Help()
  else
    -- An unknown word: one line, not the whole list (wow-mod-dev ui.md §6).
    Err("Unknown command '%s'. /som help lists the commands.", cmd)
  end
end

---------------------------------------------------------------------------------------------------
-- Events

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:RegisterEvent("MAIL_SHOW")
f:RegisterEvent("MAIL_CLOSED")
f:RegisterEvent("MAIL_FAILED")
pcall(f.RegisterEvent, f, "MAIL_SEND_SUCCESS")
pcall(f.RegisterEvent, f, "MAIL_SUCCESS")
f:RegisterEvent("BAG_UPDATE_DELAYED")
-- Forever's modern client closes the mailbox (walking away, Escape) with this event, not always MAIL_CLOSED;
-- Posty, ForeverMail and Kerzo Postal Suite listen for it too.
pcall(f.RegisterEvent, f, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE")

f:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    -- Settings saved under the old name (MailAll, before the Standing Orders rename) move over once.
    if not StandingOrdersMailDB and type(MailAllDB) == "table" then StandingOrdersMailDB = MailAllDB end
    MailAllDB = nil
    local fresh = StandingOrdersMailDB == nil
    StandingOrdersMailDB = StandingOrdersMailDB or {}
    db = StandingOrdersMailDB
    ns.freshInstall = fresh -- the Welcome popup (WhatsNew.lua)
    db.chars = db.chars or {}  -- [realm][name] = { faction, class, level, seen }
    db.dest = db.dest or {}    -- ["realm|faction"] = { name = "Bank" }
    db.routes = db.routes or {} -- ["realm|faction"] = { items = { [id] = name }, cats = { [category] = name } }
    db.model = db.model or {}   -- ["realm|faction"] = "hub" (the default) or "direct"
    -- Levelling routes moved to Standing Orders: Professional: drop their saved materials, /played and on/off switch.
    db.levelling = nil
    for _, byName in pairs(db.chars) do for _, rec in pairs(byName) do rec.needs, rec.played = nil, nil end end
    -- The autopilot was on/off with one mode for everything (db.mode); now it picks its own mode, and each
    -- mode has its own mailbox button (both on).
    if db.autopilot == true then db.autopilot = Select.Mode(db.mode)
    elseif db.autopilot ~= "marked" and db.autopilot ~= "all" then db.autopilot = "off" end
    db.buttons = db.buttons or { marked = true, all = true }
    if db.debug then db.chatLog = db.chatLog or "verbose" end -- the old /som debug toggle
    db.debug = nil
    ChatLog.Upgrade(db, ChatLog.IsDevBuild(VERSION, DEV_FLAG), fresh) -- an older dev install keeps the basic it had
    db.mode = nil
  elseif event == "PLAYER_LOGIN" then
    local first
    me, first = PlayerNames()
    faction = UnitFactionGroup("player")
    -- Forever has rulesets, not realms (its realm name is empty or a server name that differs between your
    -- characters), so its characters are kept per ruleset and faction, and what earlier versions saved per
    -- realm name moves over as each character logs in (Names.Regroup).
    realmName = (GetRealmName and GetRealmName()) or ""
    local ruleset = Ruleset()
    realm = ruleset or realmName
    if ruleset then
      local moved = Names.Regroup(db, ruleset, realmName, me)
      if moved > 0 then Log("basic", "Moved %d character(s) saved under realm names to %s.", moved, ruleset) end
    end
    RememberMe(first)
    RememberProfessions()
    Debug("this character: %q (surnames %s)", me, SURNAMES and "on" or "off")
    CreateMailButtons()
    CreatePanel()
    -- Self-tests into the journal once the UI has settled (the same tests Mechanic's Tests tab runs).
    C_Timer.After(3, function()
      local all, passed, total, results = ns.SelfTest.RunAll()
      for id, r in pairs(results) do Journal("selftest-" .. id, r.passed, r.message) end
      Journal("smoke-selftest", all, passed .. "/" .. total)
      if results.chatlog then Journal("sm-chatlog", results.chatlog.passed, results.chatlog.message) end
      if results.demoguard then Journal("sm-demo-guard", results.demoguard.passed, results.demoguard.message) end
      if results.demotips then Journal("sm-demo-tips", results.demotips.passed, results.demotips.message) end
      if results.whatsnew then Journal("sm-whatsnew", results.whatsnew.passed, results.whatsnew.message) end
    end)
    if CUS and not MAIL_LEVEL and db.autopilot == "marked" then
      C_Timer.After(5, function() Warn("This %s version has no Mail level, so the Mail marked autopilot has nothing to send. Update it, or /som auto all.", CUS_NAME) end)
    end
  elseif event == "PLAYER_LEVEL_UP" then
    if realm and db.chars[realm] and db.chars[realm][me] then db.chars[realm][me].level = arg1 end
  elseif event == "MAIL_SHOW" then
    -- A mailbox is where you could send: the demo ends first, so what you see and send there is always real.
    if ns.demo and ns.Demo then ns.Demo.Stop(true, "mailbox") end
    mailOpen = true
    RememberProfessions()
    PlaceHolder()
    C_Timer.After(0.2, PlaceHolder) -- replacement windows hide or fade the mail window just after MAIL_SHOW
    local rec = db.chars[realm] and db.chars[realm][me]
    if rec and IsInGuild then rec.guild = IsInGuild() and (GetGuildInfo("player") or rec.guild) or nil end -- Send PO's tiers
    RefreshUI()
    arrivedBase = 0
    if ns.PO then ns.PO.arrived = 0 end
    if AnyAutopilot() then StartAutopilot(1) end
  elseif event == "MAIL_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE"
      and Enum and Enum.PlayerInteractionType and arg1 == Enum.PlayerInteractionType.MailInfo) then
    if not mailOpen then return end -- both events can come for one close
    mailOpen = false
    heldClicks = 0
    if StaticPopup_Hide then StaticPopup_Hide("SOM_IGNORE_MIN") end
    PlaceHolder()
    if run.active and not run.waiting then Finish("The mailbox closed, so sending stopped.") end
    RefreshUI()
  elseif event == "MAIL_SEND_SUCCESS" or event == "MAIL_SUCCESS" then
    OnSent()
  elseif event == "MAIL_FAILED" then
    OnFailed()
  elseif event == "BAG_UPDATE_DELAYED" and mailOpen and not run.active and not (ns.PO and ns.PO.Sending())
      and ((Autopilot() ~= "off" and CountMailItems(Autopilot()) > arrivedBase) or (ns.PO and ns.PO.Arrived())) then
    -- Mail taken from the inbox brought new items to send (or that a crafter needs): go again once things are quiet for 2 s.
    StartAutopilot(2)
    RefreshUI()
  elseif event == "BAG_UPDATE_DELAYED" then
    if mailOpen or (settings and settings:IsShown()) then RefreshUI() end
  end
end)
