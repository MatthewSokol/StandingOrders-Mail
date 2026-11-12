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
