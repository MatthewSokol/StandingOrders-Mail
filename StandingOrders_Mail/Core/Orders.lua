-- Core/Orders: "Send PO", the crafting materials Standing Orders: Professional says this character should mail,
-- with no WoW API calls (tested offline in Tests/Core/orders_spec.lua). Professional says what each crafter still
-- needs from these bags; Orders walks them in Mail's order (Professional's tiers, with Custodian's marks slotted
-- in among them), keeps what this character's own crafting list needs, and plans the next letter with exact
-- counts, splitting a stack when it holds more.

local _, ns = ...
ns = ns or _G.ns -- Mechanic's sandbox loads this file with require(), which passes no addon table
local Orders = {}
ns.Orders = Orders

-- Professional's request groups Mail can tell apart (the ids of Professional's Core/Requests.GROUPS), in its order.
Orders.TIERS = {
  { id = "self_guild", label = "Your characters in this guild", own = true },
  { id = "self_other", label = "Your other characters", own = true },
  { id = "guild_friend", label = "Friends in your guild" },
  { id = "friend", label = "Friends outside your guild" },
  { id = "guild_crafter", label = "Guild leader and guild crafters" },
  { id = "guild", label = "Others in your guild" },
}
Orders.RANK, Orders.OWN = {}, {}
for i, t in ipairs(Orders.TIERS) do Orders.RANK[t.id], Orders.OWN[t.id] = i, t.own or nil end

-- The tier for what we know of a crafter: { own, sameGuild, friend, guildmate, guildCrafter }. "other" is never sent.
function Orders.Classify(info)
  if info.own then return info.sameGuild and "self_guild" or "self_other" end
  if info.friend and info.guildmate then return "guild_friend" end
  if info.friend then return "friend" end
  if info.guildCrafter then return "guild_crafter" end
  if info.guildmate then return "guild" end
  return "other"
end

-- Where Custodian's marks go: 0 before every tier (the default: you picked those items), n after tier n.
function Orders.Slot(saved)
  local n = tonumber(saved)
  if not n then return 0 end
  return math.max(0, math.min(#Orders.TIERS, math.floor(n)))
end

-- The send order: tier ids, with "marks" at the slot (no marks when slot is nil: Custodian's marks are off).
function Orders.Sequence(slot)
  local out = {}
  if slot == 0 then out[1] = "marks" end
  for i, t in ipairs(Orders.TIERS) do
    out[#out + 1] = t.id
    if slot == i then out[#out + 1] = "marks" end
  end
  return out
end

-- Shares the bags out down the order.
--   needs  { { to, id, count, tier } }, each tier's in the order Professional gave them
--   stacks { { id, count, marked } }: the stacks that may go (the caller leaves out what can't be mailed)
--   opts   keep = { [id] = n } this character's own list keeps (plain copies first); slot = Orders.Slot or nil;
--          skip = { [tier] = true } tiers left out; sent = { [to] = { [id] = n } } already mailed this run
-- Returns { { to, tier, items = { [id] = n }, from = { [id] = { marked = n, plain = n } } } }, one per crafter, in order.
function Orders.Allocate(needs, stacks, opts)
  opts = opts or {}
  local pool = {}
  for _, s in ipairs(stacks or {}) do
    local p = pool[s.id] or { marked = 0, plain = 0 }
    pool[s.id] = p
    if s.marked then p.marked = p.marked + s.count else p.plain = p.plain + s.count end
  end
  for id, n in pairs(opts.keep or {}) do
    local p = pool[id]
    if p then
      local a = math.min(p.plain, n)
      p.plain, p.marked = p.plain - a, math.max(0, p.marked - (n - a))
    end
  end
  local out, byTo, sent, skip = {}, {}, opts.sent or {}, opts.skip or {}
  for _, stage in ipairs(Orders.Sequence(opts.slot)) do
    if stage == "marks" then
      for _, p in pairs(pool) do p.marked = 0 end -- Mail marked sends these to the bank
    elseif not skip[stage] then
      for _, need in ipairs(needs or {}) do
        local p = need.tier == stage and pool[need.id]
        local want = p and (need.count - ((sent[need.to] or {})[need.id] or 0)) or 0
        if want > 0 then
          local m = math.min(p.marked, want) -- the marked copies first: later tiers may not get them
          local q = math.min(p.plain, want - m)
          if m + q > 0 then
            p.marked, p.plain = p.marked - m, p.plain - q
            local g = byTo[need.to]
            if not g then g = { to = need.to, tier = stage, items = {}, from = {} }; byTo[need.to], out[#out + 1] = g, g end
            g.items[need.id] = (g.items[need.id] or 0) + m + q
            local f = g.from[need.id] or { marked = 0, plain = 0 }
            g.from[need.id], f.marked, f.plain = f, f.marked + m, f.plain + q
          end
        end
      end
    end
  end
  return out
end

-- The attachments for one crafter's share: { { bag, slot, id, take, split, count, marked } }, at most `max` (12),
-- largest stacks first, marked and plain copies as allocated. count and marked are the stack's, to see later whether
-- it changed. stacks: { { bag, slot, id, count, marked } }. Returns plan, counts.
function Orders.Plan(give, stacks, max)
  local plan, counts, ids = {}, {}, {}
  for id in pairs(give.from) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    for _, kind in ipairs({ "marked", "plain" }) do
      local left, list = give.from[id][kind], {}
      for _, s in ipairs(stacks) do if s.id == id and (s.marked and true or false) == (kind == "marked") then list[#list + 1] = s end end
      table.sort(list, function(a, b) return a.count > b.count end)
      for _, s in ipairs(list) do
        if left <= 0 or #plan >= (max or 12) then break end
        local take = math.min(s.count, left)
        plan[#plan + 1] = { bag = s.bag, slot = s.slot, id = id, take = take, split = take < s.count, count = s.count, marked = s.marked }
        left, counts[id] = left - take, (counts[id] or 0) + take
      end
    end
  end
  return plan, counts
end

-- The bag stacks Mail marked, Mail all and routes leave, so this character keeps what its own crafting list needs
-- (otherwise the bank's Send PO mails them straight back). stacks: { { id, count, marked } } in bag order;
-- keep: { [id] = n }. Plain copies are kept first (Mail marked never sends them anyway), then whole stacks.
-- marked: { [id] = n } marked copies Send PO's tiers before Custodian's marks get (Orders.Claims), held first.
-- Returns { [index] = true }.
function Orders.Held(stacks, keep, marked)
  local held, left = {}, {}
  for id, n in pairs(marked or {}) do
    for i, s in ipairs(stacks or {}) do
      if s.id == id and s.marked and n > 0 then held[i], n = true, n - s.count end
    end
  end
  for id, n in pairs(keep or {}) do left[id] = n end
  for _, kind in ipairs({ false, true }) do
    for i, s in ipairs(stacks or {}) do
      local n = left[s.id]
      if n and n > 0 and not held[i] and (s.marked and true or false) == kind then held[i], left[s.id] = true, n - s.count end
    end
  end
  return held
end

-- The marked copies the tiers before Custodian's marks get (shares from Orders.Allocate), which Mail marked
-- leaves for Send PO: { [id] = n }.
function Orders.Claims(shares, slot)
  local out = {}
  for _, g in ipairs(shares or {}) do
    if slot and (Orders.RANK[g.tier] or 99) <= slot then
      for id, f in pairs(g.from) do if f.marked > 0 then out[id] = (out[id] or 0) + f.marked end end
    end
  end
  return out
end

-- The autopilot's order: Custodian's marks first unless a tier comes before them (slot > 0).
function Orders.AutoSteps(marks, po, slot)
  local steps = {}
  if po and slot and slot > 0 then steps[#steps + 1] = "po" end
  if marks then steps[#steps + 1] = "marks" end
  if po and not (slot and slot > 0) then steps[#steps + 1] = "po" end
  return steps
end

-- What a letter is for, so the crafter sees it and Professional counts it ([SOP:token] in the subject).
-- items: { [id] = n }; name(id) gives an item's name. Subject at most 64 characters, the body at most 500.
local SUBJECT_MAX, BODY_MAX = 64, 500
local function Lines(items, name)
  local ids, out = {}, {}
  for id in pairs(items) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do out[#out + 1] = ("%d %s"):format(items[id], name(id) or ("item " .. id)) end
  return out
end
function Orders.Subject(items, token, name)
  local tag, lines = (" [SOP:%s]"):format(token or "?"), Lines(items, name)
  local text = "PO: " .. (lines[1] or "crafting materials")
  if #lines > 1 then text = text .. (" +%d more"):format(#lines - 1) end
  local room = SUBJECT_MAX - #tag
  if #text > room then text = text:sub(1, room - 3) .. "..." end
  return text .. tag
end
function Orders.Body(items, name)
  local text = "Crafting materials for your list in Standing Orders: Professional:\n" .. table.concat(Lines(items, name), "\n")
    .. "\nSent with Standing Orders: Mail."
  if #text > BODY_MAX then text = text:sub(1, BODY_MAX - 3) .. "..." end
  return text
end

return Orders
