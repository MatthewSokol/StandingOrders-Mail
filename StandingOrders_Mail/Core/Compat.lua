-- Core/Compat: the mail addons Standing Orders: Mail is known to work alongside, with no WoW API calls
-- (tested in Tests/Core/compat_spec.lua). The settings window lists them the way Custodian lists bag addons.

local _, ns = ...
ns = ns or _G.ns -- Mechanic's sandbox loads this file with require(), which passes no addon table
local Compat = {}
ns.Compat = Compat

-- { label, addon folders }: the first folder is the one that has to be loaded. Each was checked in its own
-- code: Mail takes turns with it (C_Mail.IsCommandPending), keeps its items out of Mail's letters, and keeps
-- Mail All clickable when it replaces the mail window.
Compat.LIST = {
  { "TradeSkillMaster", { "TradeSkillMaster" } },
  { "Bulk Mail", { "BulkMail2" } },
  { "Bulk Mail Inbox", { "BulkMail2Inbox" } },
  { "Blackthornes Butler", { "Blackthornes_Butler", "Blackthornes_TS" } },
  { "Posty", { "Posty_Forever" } },
  { "ForeverMail", { "ForeverMail" } },
  { "Kerzo Postal Suite", { "KerzoPostalEnhacer" } },
}

-- "on" (loaded now: Mail works alongside it), "installed" (there, but not loaded) or "missing".
function Compat.State(loaded, installed)
  if loaded then return "on" end
  if installed then return "installed" end
  return "missing"
end

-- The entries in list order, each { label, folder, state }; loaded(folder) and installed(folder) answer for
-- one folder.
function Compat.Entries(loaded, installed)
  local out = {}
  for _, e in ipairs(Compat.LIST) do
    local folder = e[2][1]
    out[#out + 1] = { label = e[1], folder = folder, state = Compat.State(loaded(folder), installed(folder)) }
  end
  return out
end
