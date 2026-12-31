-- Send PO: the crafting materials Standing Orders: Professional says this character should mail (its purchase
-- orders, like a crafting guild's), sent by Mail. Professional is optional: without it nothing here shows.
--   Everyone (the bulk send): one click mails every letter, to your characters and other players alike, in
--     Professional's order; tiers you leave out (db.po.skip) stay out of it and of the autopilot.
--   A group (your characters, guild, friends) or one tier: every letter for it.
--   One crafter: their letters. Another player's crafter gets a filled letter you check and send (db.po.review).
-- Letters carry exact counts (Core/Orders) and Professional's [SOP:token] tag, which is how Professional counts
-- them; they never take what this character's own list needs. Custodian's marks have a place in the same order
-- (db.po.slot, first by default): tiers after them never get marked copies, which Mail marked sends to the bank.

local _, ns = ...
local Orders, Select = ns.Orders, ns.Select
local M = ns.M
local C = C_Container
local ATTACH_MAX = ATTACHMENTS_MAX_SEND or 12
-- Every equipped bag, a reagent bag included where the client has one (bags 0..4 otherwise).
local NUM_BAGS = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
local WAIT_TURN, WAIT_MAX = 0.3, 15
local PROF_NAME = "Standing Orders: Professional"
local PO = {}
ns.PO = PO

local function SOP()
  local p = _G.StandingOrdersProfessional
  if type(p) == "table" and p.GetMailNeeds and p.LetterSubject then return p end
end
local function Settings()
  local db = M.DB()
  if not db then return { skip = {} } end
  db.po = db.po or {}
  db.po.skip = db.po.skip or {}
  return db.po
end
local function Use(which) local db = M.DB(); return not (db and db.use and db.use[which] == false) end
function PO.Installed() return SOP() ~= nil end
function PO.On() return SOP() ~= nil and Use("professional") end
function PO.MarksOn() return M.MAIL_LEVEL ~= nil and Use("custodian") end
local function Slot() return PO.MarksOn() and Orders.Slot(Settings().slot) or nil end
PO.Slot = Slot
-- The autopilot: Send PO to your own characters when a mailbox opens (never other players). Off by default.
function PO.AutoOn() return PO.On() and Settings().auto == true end

local function ItemName(id)
  local Info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  return (Info and Info(id)) or ("item " .. id)
end
local function Summary(items) -- "6 Bolt of Linen Cloth, 2 Coarse Thread"
  local parts = {}
  for id, n in pairs(items) do parts[#parts + 1] = n .. " " .. ItemName(id) end
  table.sort(parts)
  return table.concat(parts, ", ")
end
PO.Summary = Summary

-- Names from Professional, the roster and the friends list: "Bob Smith", "Bob-Smith" or "Bob" alike.
local function Norm(name)
  name = name or ""
  name = M.SURNAMES and name:gsub("%-", " ") or name:gsub("%-.*$", "")
  return (name:lower():gsub("%s+", " "):match("^%s*(.-)%s*$"))
end
local function Lookup(t, name)
  local n = Norm(name)
  if t[n] then return t[n] end
  -- One side without a surname (an older list, another client): the first names match.
  local first, bare = n:match("^(%S+)"), not n:find(" ")
  for k, v in pairs(t) do
    if (not k:find(" ") and k == first) or (bare and k:match("^(%S+)") == n) then return v end
  end
end
local function SameName(a, b) local t = { [Norm(a)] = true }; return Lookup(t, b) ~= nil end

-- Each crafter's tier (Core/Orders.Classify): your characters (in this guild or not), friends, the guild.
local function TierOf(ctx, to, shared)
  if not shared then
    local rec = M.FindAlt(to)
    return Orders.Classify({ own = true, sameGuild = ctx.guildName ~= nil and rec ~= nil and rec.guild == ctx.guildName })
  end
  local g = Lookup(ctx.guild, to)
  local crafter = g ~= nil and (g.rank == 0 or (g.rankName or ""):lower():find("craft", 1, true) ~= nil)
  return Orders.Classify({ friend = Lookup(ctx.friends, to) ~= nil, guildmate = g ~= nil, guildCrafter = crafter })
end
local function Context()
  local ctx = { guildName = GetGuildInfo and GetGuildInfo("player"), guild = {}, friends = {} }
  for _, r in ipairs(ns.GuildRoster()) do ctx.guild[Norm(r.name)] = r end
  if C_FriendList and C_FriendList.GetNumFriends then
    for i = 1, (C_FriendList.GetNumFriends() or 0) do
      local f = C_FriendList.GetFriendInfoByIndex(i)
      if f and f.name then ctx.friends[Norm(f.name)] = true end
    end
  end
  return ctx
end

-- What Professional says to mail: { { to, id, count, tier, shared } }, in tier order.
function PO.Needs()
  local P, out = SOP(), {}
  if not P then return out end
  local ctx = Context()
  local function add(ok, list, shared)
    if not ok or type(list) ~= "table" then return end
    for _, n in ipairs(list) do
      if n.to and n.id and (tonumber(n.count) or 0) > 0 then
        local s = shared or n.shared or nil
        out[#out + 1] = { to = n.to, id = n.id, count = tonumber(n.count), shared = s, tier = TierOf(ctx, n.to, s), i = #out + 1 }
      end
    end
  end
  add(pcall(P.GetMailNeeds, P))
  if P.GetSharedMailNeeds then
    local ok, list = pcall(P.GetSharedMailNeeds, P)
    add(ok, list, true)
  end
  table.sort(out, function(a, b)
    local ra, rb = Orders.RANK[a.tier] or 99, Orders.RANK[b.tier] or 99
    if ra ~= rb then return ra < rb end
    if a.to ~= b.to then return a.to < b.to end
    return a.i < b.i
  end)
  return out
end

-- What this character's own list needs (kept back from every send): Professional's GetKeep when it has one,
-- else its list's reagents for this crafter (and the reagents of the sub-recipes it crafts itself).
function PO.Keep()
  local P = SOP()
  if not (P and PO.On()) then return nil end
  if P.GetKeep then
    local ok, k = pcall(P.GetKeep, P)
    if ok and type(k) == "table" then return k end
  end
  local ok, entries = pcall(P.GetEntries or function() return {} end, P)
  if not ok or type(entries) ~= "table" then return nil end
  local keep, me = {}, M.Me()
  for _, e in ipairs(entries) do
    if (tonumber(e.count) or 0) > 0 and e.crafter and SameName(e.crafter, me) then
      for _, r in ipairs(e.reagents or {}) do
        local n = (r.n or 1) * e.count
        keep[r.id] = (keep[r.id] or 0) + n
        local sub = e.subs and e.subs[r.id]
        for _, s in ipairs(sub and sub.reagents or {}) do keep[s.id] = (keep[s.id] or 0) + (s.n or 1) * n end
      end
    end
  end
  return keep
end

-- Bag stacks that may go: unbound, unlocked, mailable (Select.Mailable: no Junk, nothing Custodian guards,
-- nothing VendorFlip holds). want: { [id] = true } limits the scan to the items needed.
local function Stack(bag, slot, want) -- the one in this slot, or nil
  local info = C.GetContainerItemInfo(bag, slot)
  if not (info and info.itemID and want[info.itemID]) or info.isLocked then return nil end
  local level = M.SlotLevel(info.itemID, bag, slot)
  if not Select.Mailable(info, level, M.CUS and M.CUS.LEVELS, M.HeldByVendorFlip(info.itemID)) then return nil end
  return { bag = bag, slot = slot, id = info.itemID, count = info.stackCount or 1, marked = (PO.MarksOn() and level == M.MAIL_LEVEL) or nil }
end
local function Stacks(want)
  local out = {}
  for bag = 0, NUM_BAGS do
    for slot = 1, (C.GetContainerNumSlots(bag) or 0) do out[#out + 1] = Stack(bag, slot, want) end
  end
  return out
end
-- true while a planned stack (Orders.Plan) is still what the plan was made from: a letter fills over several frames.
local function AsPlanned(p)
  local s = Stack(p.bag, p.slot, { [p.id] = true })
  return s ~= nil and s.count == p.count and s.marked == p.marked
end
local function Wanted(needs) local w = {}; for _, n in ipairs(needs) do w[n.id] = true end return w end
function PO.Shares(needs, skip)
  needs = needs or PO.Needs()
  ns.LagCount("poshares")
  return Orders.Allocate(needs, Stacks(Wanted(needs)), { keep = PO.Keep(), slot = Slot(), skip = skip or Settings().skip })
end
-- Why a needed item gets no share, one line per item (for /som po list): none in the bags Mail reads, in a bag it
-- doesn't read, not mailable, marked Mail with Custodian's marks first (those go to the bank), or kept for this
-- character's own list.
function PO.Why(needs, shares)
  local given, seen, out = {}, {}, {}
  for _, g in ipairs(shares or {}) do for id in pairs(g.items or {}) do given[id] = true end end
  local keep, slot, marks, levels = PO.Keep() or {}, Slot(), PO.MarksOn(), M.CUS and M.CUS.LEVELS
  for _, n in ipairs(needs or {}) do
    local id = n.id
    if not given[id] and not seen[id] then
      seen[id] = true
      local total, mailable, marked = 0, 0, 0
      for bag = 0, NUM_BAGS do
        for s = 1, (C.GetContainerNumSlots(bag) or 0) do
          local info = C.GetContainerItemInfo(bag, s)
          if info and info.itemID == id then
            local c, level = info.stackCount or 1, M.SlotLevel(id, bag, s)
            total = total + c
            if not info.isLocked and Select.Mailable(info, level, levels, M.HeldByVendorFlip(id)) then
              mailable = mailable + c
              if marks and level == M.MAIL_LEVEL then marked = marked + c end
            end
          end
        end
      end
      local Count = (C_Item and C_Item.GetItemCount) or GetItemCount
      local held = Count and Count(id) or total
      local why
      if total == 0 then
        why = (held or 0) > 0 and "in a bag Send PO doesn't read" or "none in your bags"
      elseif mailable == 0 then
        why = "protected in Standing Orders, Junk, soulbound or locked, so it can't go"
      elseif slot == 0 and marked >= mailable then
        why = "marked Mail, so it goes to the bank first (/som po order 2 sends marked copies to crafters)"
      elseif (keep[id] or 0) >= mailable then
        why = ("kept: this character's own list needs %d"):format(keep[id])
      else
        why = "held back for a tier Send PO skips, or another crafter's share"
      end
      out[#out + 1] = ("%s for %s: %s"):format(ItemName(id), n.to, why)
    end
  end
  return out
end
-- Marked copies the tiers before Custodian's marks get, which Mail marked leaves (only with the marks slotted in).
function PO.Claims()
  local slot = Slot()
  if not (PO.On() and slot and slot > 0) then return nil end
  return Orders.Claims(PO.Shares(), slot)
end
-- For the autopilot after mail is taken: true when your own crafters' shares grew since the last look.
PO.arrived = 0
function PO.Arrived()
  if not PO.AutoOn() then return false end
  local n = 0
  for _, g in ipairs(PO.Shares()) do if Orders.OWN[g.tier] then for _, c in pairs(g.items) do n = n + c end end end
  local more = n > PO.arrived
  PO.arrived = n
  return more
end

-- Who a send is for: nil or "all" is everyone; a group; a tier id; else a crafter's name.
PO.GROUPS = {
  own = { self_guild = true, self_other = true },
  guild = { guild_friend = true, guild_crafter = true, guild = true },
  friends = { guild_friend = true, friend = true },
}
local ALIASES = { mine = "own", self = "own", alts = "own", characters = "own", friend = "friends", everyone = "all" }
local function Target(target, needs)
  local t = ((target or ""):lower():match("^%s*(.-)%s*$"))
  t = ALIASES[t] or t
  if t == "" or t == "all" then return { kind = "all" } end
  if PO.GROUPS[t] then return { kind = "group", tiers = PO.GROUPS[t] } end
  if Orders.RANK[t] then return { kind = "tier", tiers = { [t] = true } } end
  for _, n in ipairs(needs) do if SameName(n.to, target) then return { kind = "crafter", to = n.to, tier = n.tier } end end
end

---------------------------------------------------------------------------------------------------
-- Sending: one letter at a time, waiting for the server in between (like Mail marked).

local run = { active = false, id = 0, n = 0 } -- n counts the sends
local Later = M.RunTimers(run) -- C_Timer.After that ends with its send
function PO.Sending() return run.active end

local function Attached()
  local items, n = {}, 0
  for i = 1, ATTACH_MAX do
    local _, id, _, count = GetSendMailItem(i)
    if id then items[id], n = (items[id] or 0) + (count or 1), n + 1 end
  end
  return items, n
end
local function Fill(to, subject, body)
  if SendMailNameEditBox then SendMailNameEditBox:SetText(to) end
  if SendMailSubjectEditBox then SendMailSubjectEditBox:SetText(subject) end
  if SendMailBodyEditBox then SendMailBodyEditBox:SetText(body) end
end

local function Finish(problem)
  if not run.active then return end
  run.active, run.waiting = false, false
  ns.LagMark("Send PO finished")
  local crafters = 0
  for to, n in pairs(run.byTo) do
    crafters = crafters + 1
    M.Print("Send PO: mailed %d item%s to %s.", n, n == 1 and "" or "s", to)
  end
  if problem then M.Err(problem) end
  if run.letters > 0 then M.Journal(run.auto and "acc-po-auto" or "acc-po-send", not problem, ("%d letters, %d crafters"):format(run.letters, crafters)) end
  M.Refresh()
  if run.auto and ns.AutoNext then C_Timer.After(M.NEXT_LETTER, ns.AutoNext) end -- the next autopilot step
end

-- counts: what this letter was given. Every check runs in the same frame as SendMail, so nothing can change in between.
local Next
local function Letter(give, counts)
  if not M.MailOpen() then return Finish("The mailbox closed, so Send PO stopped.") end
  if M.MailBusy() and not run.fill then -- another addon started a mail command while the letter filled
    run.waited = run.waited + WAIT_TURN
    if run.waited > WAIT_MAX then
      if ClearSendMail then ClearSendMail() end
      return Finish("Another addon kept the mailbox busy, so Send PO stopped.")
    end
    return Later(WAIT_TURN, function() Letter(give, counts) end)
  end
  local items = Attached()
  for id, n in pairs(items) do
    if n > (counts[id] or 0) then -- another addon's items: never in our letters
      if ClearSendMail then ClearSendMail() end
      return Finish("Another addon put items on the Send Mail page, so Send PO stopped. Clear them and try again.")
    end
  end
  local okTag, _, token = pcall(SOP().LetterSubject, SOP())
  local subject, body = Orders.Subject(items, okTag and token or nil, ItemName), Orders.Body(items, ItemName)
  local whole = true
  for id, n in pairs(counts) do if items[id] ~= n then whole = false end end
  if run.fill or not whole then
    -- A letter you check and send (another player's crafter), or one the game didn't fully take (split stacks lag).
    Fill(give.to, subject, body)
    M.Journal(run.fill and "acc-po-fill" or "acc-po-manual", true, run.fill and "letter filled" or "attachments differ from the plan")
    M.Print("Send PO: %s a letter to %s (%s). Check it and click Send.", run.fill and "filled" or "attached what the game took to", give.to, Summary(items))
    return Finish()
  end
  if (GetSendMailPrice and GetSendMailPrice() or 0) > (GetMoney() or 0) then
    if ClearSendMail then ClearSendMail() end
    return Finish("Not enough money for postage.")
  end
  run.waiting, run.waited, run.to, run.items, run.id = true, 0, give.to, items, run.id + 1
  local id = run.id
  M.Debug("Send PO: letter to %s, %s", give.to, Summary(items))
  ns.LagCount("poletter")
  SendMail(give.to, subject, body)
  C_Timer.After(M.SERVER_TIMEOUT, function()
    if run.active and run.waiting and run.id == id then
      run.waiting = false
      if ClearSendMail then ClearSendMail() end
      Finish("No answer from the server, so Send PO stopped.")
    end
  end)
end

function Next()
  if not run.active then return end
  if not M.MailOpen() then return Finish("The mailbox closed, so Send PO stopped.") end
  local wait = M.WaitReason()
  if wait then
    run.waited = run.waited + WAIT_TURN
    if run.waited > WAIT_MAX then return Finish(wait .. ", so Send PO stopped.") end
    return Later(WAIT_TURN, Next)
  end
  run.waited = 0
  if M.SendSlotsUsed() > 0 then return Finish("The Send Mail page has items on it: send or clear them, then try Send PO again.") end
  local stacks = Stacks(run.want)
  local give = Orders.Allocate(run.needs, stacks, { keep = PO.Keep(), slot = Slot(), skip = run.skip, sent = run.sent })[1]
  local plan = give and Orders.Plan(give, stacks, ATTACH_MAX) or {}
  if #plan == 0 then return Finish() end
  if SendMailFrame and not SendMailFrame:IsShown() and MailFrameTab_OnClick then MailFrameTab_OnClick(nil, 2) end

  -- One stack per frame, like Mail's other letters. A stack that changed, or something on your cursor or in the
  -- letter's next place, ends the letter there: what's on it is checked and goes, and the next one is planned from the
  -- bags as they are then, so a crafter's counts stay exact.
  local given, place, spent = {}, 0, {}
  local Step
  local function Attach()
    local p = plan[place + 1]
    if AsPlanned(p) and not GetSendMailItem(place + 1) and not M.CursorBusy() then
      place = place + 1
      if p.split then C.SplitContainerItem(p.bag, p.slot, p.take) else C.PickupContainerItem(p.bag, p.slot) end
      ns.LagLap("pickup")
      ClickSendMailItemButton(place)
      ns.LagLap("attach")
      ClearCursor()
      ns.LagLap("clear")
      given[p.id] = (given[p.id] or 0) + p.take
      if plan[place + 1] then return Later(0, Step) end
    end
    if place == 0 then return Later(M.NEXT_LETTER, Next) end -- nothing on it yet: plan again
    Later(M.ATTACH_SETTLE, function() ns.LagSum("po", spent); Letter(give, given) end)
  end
  function Step() ns.LagTimed(spent, Attach) end
  Later(0, Step)
end

local function OnSent()
  if not (run.active and run.waiting) then return end
  run.waiting, run.letters = false, run.letters + 1
  local s, n = run.sent[run.to] or {}, 0
  run.sent[run.to] = s
  for id, c in pairs(run.items) do s[id], n = (s[id] or 0) + c, n + c end
  run.byTo[run.to] = (run.byTo[run.to] or 0) + n
  M.Log("basic", "Send PO: letter %d sent (%d items).", run.letters, n)
  Later(M.NEXT_LETTER, Next)
end
local function OnFailed()
  if not (run.active and run.waiting) then return end
  run.waiting = false
  if ClearSendMail then ClearSendMail() end
  Finish(("The letter to %s didn't go through, so Send PO stopped."):format(run.to or "?"))
end

-- target: see Target. auto: the autopilot (your own characters only, quiet when there's nothing).
function PO.Send(target, auto)
  if ns.DemoBlocked(auto) then return end
  local function Say(msg, ...) if not auto then M.Err(msg, ...) end end
  if not PO.On() then return Say(SOP() and "Send PO is off in Mail's settings." or (PROF_NAME .. " isn't installed, so Send PO has nothing to send.")) end
  if run.active or M.Sending() then return Say("Mail is already sending: try again when it's done.") end
  if not M.MailOpen() then return Say("Open a mailbox first.") end
  if M.SendSlotsUsed() > 0 then return Say("The Send Mail page already has items on it: send or clear them first.") end
  if M.MailBusy() then return Say("Another addon is busy with the mailbox: try again in a moment.") end
  local needs = PO.Needs()
  local t = Target(target, needs)
  if not t then return Say("No crafter called %s needs anything from this character (/som po list).", target) end
  local skip, list = {}, {}
  if t.kind == "all" or auto then for id, v in pairs(Settings().skip) do skip[id] = v or nil end end
  for _, n in ipairs(needs) do
    local take = t.kind == "all" or (t.tiers and t.tiers[n.tier]) or (t.kind == "crafter" and n.to == t.to)
    if take and not (auto and not Orders.OWN[n.tier]) then list[#list + 1] = n end -- the autopilot never mails other players
  end
  if #PO.Shares(list, skip) == 0 then
    if not auto then
      M.Print(#list == 0 and "Send PO: no crafter needs anything from this character right now."
        or "Send PO: nothing in your bags those crafters still need (or it's kept for this character's own list, or marked for the bank first).")
    end
    return
  end
  run.active, run.waiting, run.n, run.waited = true, false, run.n + 1, 0
  ns.LagMark("Send PO started")
  run.needs, run.want, run.skip, run.sent, run.byTo, run.letters, run.auto = list, Wanted(list), skip, {}, {}, 0, auto
  run.fill = t.kind == "crafter" and not Orders.OWN[t.tier] and Settings().review ~= false
  M.Refresh()
  if not auto then ClearCursor() end -- once, at your click: from here on Send PO waits for your cursor
  Next()
end

---------------------------------------------------------------------------------------------------
-- Commands, status and the snapshot

local function TierLabel(id)
  for _, t in ipairs(Orders.TIERS) do if t.id == id then return t.label end end
  return id
end
PO.TierLabel = TierLabel
function PO.SlotText()
  local s = Slot()
  if not s then return "off" end
  return s == 0 and "first" or ("after " .. TierLabel(Orders.TIERS[s].id))
end

local function List()
  local needs = PO.Needs()
  if #needs == 0 then return M.Print("Send PO: no crafter needs anything from this character right now.") end
  local shares = PO.Shares(needs)
  M.Print("Send PO would mail, in order (%s's marks: %s):", "Standing Orders: Custodian", PO.SlotText())
  for _, g in ipairs(shares) do print(("  %s: %s - %s"):format(TierLabel(g.tier), g.to, Summary(g.items))) end
  -- Each needed item that gets no share, with its reason.
  local why = PO.Why(needs, shares)
  if #shares == 0 then print("  nothing from this character's bags:")
  elseif #why > 0 then print("  not sending:") end
  for _, w in ipairs(why) do print("    " .. w) end
  for id in pairs(Settings().skip) do print("  left out of the bulk send: " .. TierLabel(id)) end
end

PO.HELP = {
  "/som po - Send PO: mail every crafter what Standing Orders: Professional says they need (mailbox must be open)",
  "/som po own|guild|friends|<crafter> - only your characters, guild members, friends, or one crafter",
  "/som po list - what Send PO would mail, in order",
  "/som po auto on|off - when a mailbox opens, Send PO to your own characters (never other players)",
  "/som po review on|off - a letter to another player's crafter is filled for you to send (on), or sent",
  "/som integrations - which Standing Orders addons mail with Mail, Send PO's order and options",
  "/som po skip <tier> on|off - leave a tier out of the bulk send (tiers: /som po tiers)",
  "/som po order first|last|<0-6> - where Custodian's marks go among Professional's tiers",
}

function PO.Command(rest)
  local verb, a, b = (rest or ""):match("^(%S*)%s*(%S*)%s*(.-)$")
  verb = verb:lower()
  local s = Settings()
  if verb == "list" then return List()
  elseif verb == "tiers" then
    M.Print("Send PO's tiers, in Professional's order:")
    for i, t in ipairs(Orders.TIERS) do print(("  %d. %s - %s%s"):format(i, t.id, t.label, s.skip[t.id] and " (left out of the bulk send)" or "")) end
  elseif verb == "auto" and (a == "on" or a == "off") then
    s.auto = a == "on" or nil
    M.Print("Send PO autopilot %s.", s.auto and "on: your own characters' crafting materials go when a mailbox opens (never other players')" or "off")
  elseif verb == "review" and (a == "on" or a == "off") then
    s.review = a == "on"
    M.Print("Send PO: a letter to another player's crafter is %s.", s.review and "filled for you to check and send" or "sent on the click")
  elseif verb == "skip" and Orders.RANK[a:lower()] and (b == "on" or b == "off") then
    s.skip[a:lower()] = b == "on" or nil
    M.Print("Send PO: %s %s the bulk send.", TierLabel(a:lower()), b == "on" and "left out of" or "back in")
  elseif verb == "order" and (a == "first" or a == "last" or tonumber(a)) then
    s.slot = Orders.Slot(a == "first" and 0 or a == "last" and #Orders.TIERS or tonumber(a))
    M.Print("Send PO: Custodian's marks go %s.", PO.SlotText())
  elseif verb == "" or verb == "send" or verb == "all" then PO.Send(a ~= "" and a or nil)
  else PO.Send(rest) end
  M.Refresh()
end

function PO.StatusLine()
  if not PO.Installed() then return "Send PO: " .. PROF_NAME .. " not installed" end
  if not PO.On() then return "Send PO: off" end
  local n = #PO.Shares()
  return ("Send PO: on, %d crafter%s to mail now, Custodian's marks %s, review %s (/som po list)"):format(n, n == 1 and "" or "s",
    PO.SlotText(), Settings().review ~= false and "on" or "off")
end

function PO.Snapshot()
  return { installed = PO.Installed(), on = PO.On(), sending = run.active, slot = Slot(), review = Settings().review ~= false }
end

local f = CreateFrame("Frame")
f:RegisterEvent("MAIL_FAILED")
f:RegisterEvent("MAIL_CLOSED")
pcall(f.RegisterEvent, f, "MAIL_SEND_SUCCESS")
pcall(f.RegisterEvent, f, "PLAYER_INTERACTION_MANAGER_FRAME_HIDE")
f:SetScript("OnEvent", function(_, event, arg1)
  if event == "MAIL_SEND_SUCCESS" then OnSent()
  elseif event == "MAIL_FAILED" then OnFailed()
  elseif (event == "MAIL_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and Enum and Enum.PlayerInteractionType
      and arg1 == Enum.PlayerInteractionType.MailInfo)) and run.active and not run.waiting then
    Finish("The mailbox closed, so Send PO stopped.")
  end
end)
