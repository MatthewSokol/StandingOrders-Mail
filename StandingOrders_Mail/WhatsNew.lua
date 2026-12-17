-- Welcome and What's new popups. Once after a fresh install (Welcome) or an upgrade with highlights
-- (What's new), after login settles and out of combat; /som whatsnew shows it again. Both offer Take the
-- tour (/som demo, the full tour). The highlights, newest first: a version's lines are added when its
-- candidate is made, from its changelog's Added/Changed bullets. A fix-only patch adds none.

local ADDON, ns = ...

ns.WhatsNew = {
  { v = "0.4.0",
    "Autopilot is a dropdown now: Off, Mail marked or Mail all.",
    "Send PO reads your reagent bag too, and /som po list says why an item isn't going.",
    "Levelling a profession? Standing Orders: Professional's crafting list now decides what Send PO mails you." },
  { v = "0.3.0",
    "New: /som demo, a two-minute tour of every feature with made-up alts and bags.",
    "This popup: what's new after each update, with a button for the tour." },
}

local function Parse(v)
  local a, b, c = tostring(v or ""):match("(%d+)%.(%d+)%.(%d+)")
  if not a then return nil end
  return { tonumber(a), tonumber(b), tonumber(c) }
end
-- Is X.Y.Z a newer than b? (b nil or not a version: yes.)
function ns.VersionNewer(a, b)
  local x, y = Parse(a), Parse(b)
  if not x then return false end
  if not y then return true end
  for i = 1, 3 do if x[i] ~= y[i] then return x[i] > y[i] end end
  return false
end

-- The version the popups go by: the TOC's X.Y.Z part. A dev build (v0.2.0-3-gabc1234) previews the
-- newest highlights once, so they can be tested before the release.
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
function ns.RunningVersion()
  local v = (GetMeta and GetMeta(ADDON, "Version")) or ""
  local xyz = v:match("%d+%.%d+%.%d+")
  local newest = ns.WhatsNew[1] and ns.WhatsNew[1].v
  if ns.IsDevBuild(v) and newest and ns.VersionNewer(newest, xyz) then return newest end
  return xyz or newest
end

-- The highlights after `last` up to `running`, newest first: at most three a version, eight in all.
function ns.WhatsNewSince(last, running)
  local lines, more = {}, false
  for _, e in ipairs(ns.WhatsNew) do
    if ns.VersionNewer(e.v, last) and not ns.VersionNewer(e.v, running) then
      for i = 1, math.min(#e, 3) do
        if #lines < 8 then lines[#lines + 1] = { v = e.v, text = e[i] } else more = true end
      end
      if #e > 3 then more = true end
    end
  end
  return lines, more
end

local popup
local function Build()
  local f = CreateFrame("Frame", "StandingOrdersMailWhatsNew", UIParent, "BasicFrameTemplateWithInset")
  f:SetSize(400, 250)
  f:SetPoint("CENTER", 0, 80)
  f:SetFrameStrata("DIALOG")
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  tinsert(UISpecialFrames, "StandingOrdersMailWhatsNew") -- Esc closes it
  if f.TitleText then f.TitleText:SetText(ns.M.NAME .. " " .. (ns.RunningVersion() or "")) end
  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetSize(32, 32)
  icon:SetPoint("TOPLEFT", 14, -30)
  icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\Icon")
  f.heading = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  f.heading:SetPoint("LEFT", icon, "RIGHT", 10, 0)
  f.body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.body:SetPoint("TOPLEFT", 16, -72)
  f.body:SetWidth(368)
  f.body:SetJustifyH("LEFT")
  if f.body.SetSpacing then f.body:SetSpacing(4) end
  local function Button(text, point, x, onClick)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    b:SetSize(120, 24)
    b:SetPoint(point, x, 16)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
  end
  f.tour = Button("Take the tour", "BOTTOMLEFT", 16, function() f:Hide(); ns.Demo.Tour() end)
  f.close = Button("Close", "BOTTOMRIGHT", -16, function() f:Hide() end)
  f:SetScript("OnHide", function() if f.onClose then f.onClose() end end)
  f:Hide()
  return f
end

-- kind: "welcome" or "whatsnew". onClose runs once when it closes (it saves lastSeenVersion).
function ns.ShowWhatsNew(kind, lines, more, onClose)
  popup = popup or Build()
  if kind == "welcome" then
    popup.heading:SetText("Welcome to Standing Orders: Mail")
    popup.body:SetText("Mails what you picked to your bank alt from any mailbox in one click, 12 items per letter: "
      .. "the items you marked Mail in Standing Orders: Custodian, or everything unbound.\n\nOpen a mailbox and click "
      .. "|cffffd100Mail marked|r or |cffffd100Mail all|r; |cffffd100/som settings|r picks your bank alt. New here? Take the two-minute tour.")
  else
    local out, last = {}, nil
    for _, l in ipairs(lines) do
      if l.v ~= last then out[#out + 1] = "|cffffd100" .. l.v .. "|r"; last = l.v end
      out[#out + 1] = "- " .. l.text
    end
    if more then out[#out + 1] = "|cffbbbbbband more: see the changelog|r" end
    if #out == 0 then out[1] = "Nothing new to show for this version." end
    popup.heading:SetText("What's new")
    popup.body:SetText(table.concat(out, "\n"))
  end
  popup.onClose = function()
    popup.onClose = nil
    if onClose then onClose() end
  end
  popup:Show()
  ns.Journal(kind == "welcome" and "acc-welcome" or "acc-whatsnew", true, kind == "welcome" and "fresh install" or (#lines .. " lines"))
end

function ns.WhatsNewCommand()
  local lines, more = ns.WhatsNewSince("0.0.0", ns.RunningVersion())
  ns.ShowWhatsNew("whatsnew", lines, more)
end

-- At login: Welcome on a fresh install, What's new after an upgrade with highlights, else nothing.
-- The saved data is held now, so a demo started from the popup can't take the write.
local function Maybe()
  local db = ns.DB()
  if not db or ns.demo or (popup and popup:IsShown()) then return end
  local running = ns.RunningVersion()
  if not running then return end
  local last = db.lastSeenVersion
  local function Seen() db.lastSeenVersion = running end
  if ns.freshInstall then return ns.ShowWhatsNew("welcome", {}, false, Seen) end
  if not ns.VersionNewer(running, last) then return end
  local lines, more = ns.WhatsNewSince(last or "0.0.0", running)
  if #lines == 0 then return Seen() end
  ns.ShowWhatsNew("whatsnew", lines, more, Seen)
end
ns.MaybeWhatsNew = Maybe -- for the smoke test

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(self, event)
  if event == "PLAYER_ENTERING_WORLD" then
    self:UnregisterEvent("PLAYER_ENTERING_WORLD")
    C_Timer.After(6, function()
      if InCombatLockdown and InCombatLockdown() then self:RegisterEvent("PLAYER_REGEN_ENABLED") else Maybe() end
    end)
  else
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    Maybe()
  end
end)
