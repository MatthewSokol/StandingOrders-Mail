-- Core/Names: character-name logic with no WoW API calls (tested offline in Tests/Core/names_spec.lua).
-- WoW Forever names have a surname ("Bob Smith"), and mail needs the full name.

local _, ns = ...
ns = ns or _G.ns -- Mechanic's sandbox loads this file with require(), which passes no addon table
local Names = {}
ns.Names = Names

function Names.Trim(s) return (s or ""):match("^%s*(.-)%s*$") end

-- Trims, squeezes spaces and capitalizes an ASCII first letter: "bob  smith" -> "Bob smith".
-- Mail recipients aren't case sensitive, so the rest is left as typed. nil for an empty name.
function Names.Clean(s)
  s = Names.Trim(s):gsub("%s+", " ")
  if s == "" then return nil end
  return s:sub(1, 1):upper() .. s:sub(2)
end

-- "Argent Dawn" and "ArgentDawn" are the same realm.
function Names.SquashRealm(r) return ((r or ""):gsub("[%s%-']", "")):lower() end

-- The full name and first name from UnitName's two results. On Forever (surnames) the second result
-- is the surname; elsewhere it's the realm and is ignored. Some clients already include the surname.
function Names.Full(name, second, surnames)
  if surnames and type(second) == "string" and second ~= "" and not name:find(second, 1, true) then
    return name .. " " .. second, name
  end
  return name, name
end

-- chars: { [realm] = { [name] = record } }. True when `r` is the current realm or one we've seen.
function Names.IsKnownRealm(chars, realm, r, normalized)
  local s = Names.SquashRealm(r)
  if s == Names.SquashRealm(realm) or (normalized and s == Names.SquashRealm(normalized)) then return true end
  for known in pairs(chars or {}) do
    if Names.SquashRealm(known) == s then return true end
  end
  return false
end

-- The record when `name` ("Name", "Name Surname", either with "-Realm") is one of your characters,
-- plus its realm key and stored name. Case-insensitive.
function Names.Find(chars, realm, name)
  name = Names.Clean(name)
  if not (name and chars) then return nil end
  local base, other = name:match("^(.-)%-([^%-]+)$")
  base = base or name
  local key = realm
  if other and Names.SquashRealm(other) ~= Names.SquashRealm(realm) then
    key = nil
    for r in pairs(chars) do
      if Names.SquashRealm(r) == Names.SquashRealm(other) then key = r end
    end
  end
  local list = key and chars[key]
  if not list then return nil end
  for n, rec in pairs(list) do
    if n:lower() == base:lower() then return rec, key, n end
  end
end

-- A guild roster name, ready to mail to. `mailName` is what Ambiguate(full, "mail") gave. Some Forever
-- lists put the surname where the realm goes ("Bob-Smith"): that becomes "Bob Smith" unless the part
-- after the dash is a realm we know (isRealm(part) == true).
function Names.FromRoster(mailName, surnames, isRealm)
  local first, rest = mailName:match("^([^%s%-]+)%-([^%-]+)$")
  if surnames and first and not isRealm(rest) then return first .. " " .. rest end
  return mailName
end

-- Earlier versions saved characters and destinations under the first name only. When a character
-- logs in with its full name, move its old entry and any destination pointing at it. Two characters
-- with the same first name shared one entry: the first to log in gets it.
-- dest: { ["realm|faction"] = { name = ... } }. Returns the number of destinations updated.
function Names.Migrate(chars, dest, realm, first, full)
  local list = chars[realm]
  if first == full or not (list and list[first]) or list[first].full then return 0 end
  list[first] = nil
  local updated = 0
  for key, d in pairs(dest or {}) do
    if key:sub(1, #realm + 1) == realm .. "|" and d.name and d.name:lower() == first:lower() then
      d.name = full
      updated = updated + 1
    end
  end
  return updated
end

-- Forever has rulesets, not realms: characters group by ruleset ("PvE", "PvP", "RP-PvE", "RP-PvP",
-- "Hardcore") and faction. Its realm names, when it gives one, are internal server names that end with the
-- ruleset and differ between characters of one ruleset ("CAMWOW EU4 Realm 4 PvP", "CAMWOWEU5Realm4RPPvP").
-- The ruleset such a name ends with, or nil.
Names.RULESETS = { PvE = true, PvP = true, ["RP-PvE"] = true, ["RP-PvP"] = true, Hardcore = true }
function Names.RulesetOf(realmName)
  local s = Names.SquashRealm(realmName)
  if s == "" then return nil end
  if s:find("hardcore", 1, true) then return "Hardcore" end
  if s:sub(-5) == "rppvp" then return "RP-PvP" end
  if s:sub(-3) == "pvp" then return "PvP" end
  if s:sub(-5) == "rppve" or s:sub(-2) == "rp" then return "RP-PvE" end
  if s:sub(-3) == "pve" or s:sub(-6) == "normal" then return "PvE" end
end

-- Moves what earlier versions saved under a realm name to the ruleset `group`, once this character
-- (`me`, on realm name `realmName`) logs in. A realm name that ends with this ruleset, or is this
-- character's own, moves whole. An empty realm name could hold several rulesets' characters: only this
-- character moves, and its destination, routes and settings are copied (each ruleset's first login takes a
-- copy). Never overwrites what the new key already has. db: { chars, dest, routes, model, levelling }.
-- Returns the number of characters moved.
local function Copy(v)
  if type(v) ~= "table" then return v end
  local c = {}
  for k, x in pairs(v) do c[k] = Copy(x) end
  return c
end

function Names.Regroup(db, group, realmName, me)
  local moved = 0
  if not (db and db.chars and group) then return 0 end
  db.chars[group] = db.chars[group] or {}
  local into = db.chars[group]
  local function whole(k)
    return k ~= group and not Names.RULESETS[k] and k ~= ""
      and (Names.RulesetOf(k) == group or Names.SquashRealm(k) == Names.SquashRealm(realmName))
  end
  for k, list in pairs(db.chars) do
    if k ~= group and (whole(k) or k == "") then
      for name, rec in pairs(list) do
        if whole(k) or name == me then
          if not into[name] or (rec.seen or 0) > (into[name].seen or 0) then into[name] = rec end
          list[name] = nil
          moved = moved + 1
        end
      end
      if next(list) == nil then db.chars[k] = nil end
    end
  end
  for _, t in ipairs({ db.dest, db.routes, db.model, db.levelling }) do
    local todo = {} -- new keys can't be added while pairs() walks the table
    for key in pairs(t or {}) do
      local k, f = key:match("^(.-)|([^|]*)$")
      if k and k ~= group and (whole(k) or k == "") then todo[#todo + 1] = { key, group .. "|" .. f, whole(k) } end
    end
    for _, m in ipairs(todo) do
      if t[m[2]] == nil then t[m[2]] = m[3] and t[m[1]] or Copy(t[m[1]]) end
      if m[3] then t[m[1]] = nil end
    end
  end
  return moved
end
