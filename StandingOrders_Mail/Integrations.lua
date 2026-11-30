-- The Standing Orders window (/som integrations, or Standing Orders... in the settings): which Standing Orders
-- addons mail with Mail, and Send PO's options. Simple: Custodian's marks and Professional's Send PO on or off,
-- Send PO's autopilot, and whether Custodian's marks go first or last. Advanced (db.po.advanced): the marks
-- between two of Professional's tiers, review for one other player's crafter, a row per crafter, and which
-- tiers Send PO to everyone includes.

local _, ns = ...
local PO, Orders, M = ns.PO, ns.Orders, ns.M
local win
local W = 348

local function DB() return M.DB() end
local function S() local db = DB(); db.po = db.po or {}; db.po.skip = db.po.skip or {}; return db.po end
local function Use(which) local db = DB(); return not (db.use and db.use[which] == false) end
local function SetUse(which, on)
  local db = DB()
  db.use = db.use or {}
  if on then db.use[which] = nil else db.use[which] = false end -- off is saved, on is the default
end

local function Label(parent, text, font)
  local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
  fs:SetJustifyH("LEFT")
  fs:SetWidth(W)
  fs:SetText(text)
  return fs
end
local function Check(parent, anchor, text, tip, onClick, dx, dy)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", dx or 0, dy or 2)
  cb.Text:SetFontObject("GameFontNormalSmall")
  cb.Text:SetText(text)
  cb.Text:SetWidth(W - 30)
  cb.Text:SetJustifyH("LEFT")
  cb:SetScript("OnClick", function(self) onClick(self:GetChecked()); ns.MA:RefreshAll() end)
  cb:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(text, 1, 0.82, 0, true)
    GameTooltip:AddLine(tip, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  cb:SetScript("OnLeave", GameTooltip_Hide)
  return cb
end

-- Where Custodian's marks go: first, after a tier (advanced), or last.
local function SlotChoices()
  local out = { { 0, "First: before Professional's tiers" } }
  if S().advanced then
    for i = 1, #Orders.TIERS - 1 do out[#out + 1] = { i, "After " .. Orders.TIERS[i].label:lower() } end
  end
  out[#out + 1] = { #Orders.TIERS, "Last: after every tier" }
  return out
end
local function SlotText()
  local s = Orders.Slot(S().slot)
  for _, c in ipairs(SlotChoices()) do if c[1] == s then return c[2] end end
  return "After " .. Orders.TIERS[s].label:lower()
end
local function OpenSlotMenu(owner)
  local choices = SlotChoices()
  if not (MenuUtil and MenuUtil.CreateContextMenu) then -- no menu API: step to the next choice
    local cur, pick = Orders.Slot(S().slot), choices[1][1]
    for i, c in ipairs(choices) do if c[1] == cur then pick = (choices[i + 1] or choices[1])[1] end end
    S().slot = pick
    return ns.MA:RefreshAll()
  end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    for _, c in ipairs(choices) do
      root:CreateRadio(c[2], function() return Orders.Slot(S().slot) == c[1] end, function() S().slot = c[1]; ns.MA:RefreshAll() end)
    end
  end)
end

local function Create()
  win = CreateFrame("Frame", "StandingOrdersMailIntegrationsFrame", UIParent, "BasicFrameTemplateWithInset")
  win:SetSize(380, 520)
  win:SetFrameStrata("DIALOG")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  win:Hide()
  tinsert(UISpecialFrames, "StandingOrdersMailIntegrationsFrame")
  if win.TitleText then win.TitleText:SetText(M.NAME .. ": Standing Orders") end

  local head = Label(win, "Standing Orders addons that mail with Mail")
  head:SetPoint("TOPLEFT", 16, -32)
  win.cus = Check(win, head, "Standing Orders: Custodian: the items you mark Mail (the Mail marked button and its autopilot)",
    "Off: Mail marked and its autopilot are gone, and Send PO may take marked items. What Custodian guards (Confirm, Locked, Always on me) is never mailed either way.",
    function(on) SetUse("custodian", on) end, -4, -2)
  win.prof = Check(win, win.cus, "Standing Orders: Professional: crafting materials for its lists (Send PO, beside the mailbox)",
    "Off: Send PO is gone. Professional shows its own mail buttons again after a /reload.",
    function(on)
      SetUse("professional", on)
      local P = _G.StandingOrdersProfessional
      if on and P and P.HandOffMail then pcall(P.HandOffMail, P, M.NAME) end
      if not on then M.Print("Send PO off. Standing Orders: Professional shows its own mail buttons again after a /reload.") end
    end)
  local vendor = Label(win, "Standing Orders: Vendor sells and mails nothing: Junk never goes by mail.", "GameFontDisableSmall")
  vendor:SetPoint("TOPLEFT", win.prof, "BOTTOMLEFT", 26, 0)

  local po = Label(win, "Send PO")
  po:SetPoint("TOPLEFT", vendor, "BOTTOMLEFT", -22, -12)
  win.auto = Check(win, po, "Autopilot: when I open a mailbox, Send PO to my own characters",
    "Never to other players: their crafters only get letters when you click. Runs before or after Mail marked's autopilot, by where Custodian's marks go below. Also /som po auto on|off.",
    function(on) S().auto = on or nil end, -4, -2)
  local slotLabel = Label(win, "Custodian's marks go:", "GameFontHighlightSmall")
  slotLabel:SetPoint("TOPLEFT", win.auto, "BOTTOMLEFT", 4, -6)
  slotLabel:SetWidth(120)
  local slot = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  slot:SetSize(220, 22)
  slot:SetPoint("LEFT", slotLabel, "RIGHT", 4, 0)
  slot:SetScript("OnClick", function(self) OpenSlotMenu(self) end)
  slot:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Custodian's marks in Send PO's order")
    GameTooltip:AddLine("First (the default): items you mark Mail go to the bank; Send PO never takes them. After a tier: Send PO's tiers above it get marked items first, and Mail marked leaves those. Professional's own order decides the rest. Also /som po order.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  slot:SetScript("OnLeave", GameTooltip_Hide)
  win.slot = slot
  win.adv = Check(win, slotLabel, "Show advanced options", "Custodian's marks between two tiers, review, a row per crafter, and which tiers Send PO to everyone includes.",
    function(on) S().advanced = on or nil end, -4, -8)

  win.review = Check(win, win.adv, "Fill a letter to one other player's crafter for me to check and send",
    "When you pick one guild member's or friend's crafter (Send to... or their row). Off: that click sends it. Send PO to everyone never stops to ask. Also /som po review on|off.",
    function(on) S().review = on end)
  win.rows = Check(win, win.review, "Show a row per crafter beside the mailbox", "Each row sends that crafter's letters (fills them, for another player's crafter).",
    function(on) S().rows = on or nil end)
  win.bulkLabel = Label(win, "Send PO to everyone (and the autopilot) includes:", "GameFontHighlightSmall")
  win.bulkLabel:SetPoint("TOPLEFT", win.rows, "BOTTOMLEFT", 4, -6)
  win.tiers = {}
  for i, t in ipairs(Orders.TIERS) do -- two columns, in Professional's order
    local cb = Check(win, i <= 2 and win.bulkLabel or win.tiers[i - 2], t.label, "Off: left out of Send PO to everyone and the autopilot. Picking it from Send to... still sends to it.",
      function(on) S().skip[t.id] = (not on) or nil end, i == 1 and -4 or 0, i <= 2 and -2 or 2)
    if i % 2 == 0 then
      cb:ClearAllPoints()
      cb:SetPoint("TOPLEFT", win.tiers[i - 1], "TOPLEFT", 174, 0)
    end
    cb.Text:SetWidth(140)
    win.tiers[i] = cb
  end

  local close = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  close:SetSize(80, 24)
  close:SetPoint("BOTTOMRIGHT", -14, 12)
  close:SetText(CLOSE or "Close")
  close:SetScript("OnClick", function() win:Hide() end)
  win:SetScript("OnShow", function() ns.RefreshIntegrations() end)
end

function ns.RefreshIntegrations()
  if not (win and win:IsShown() and DB()) then return end
  local s = S()
  local hasCus, hasProf = M.MAIL_LEVEL ~= nil, PO.Installed()
  win.cus:SetChecked(hasCus and Use("custodian"))
  win.cus:SetEnabled(hasCus)
  win.cus.Text:SetText("Standing Orders: Custodian: the items you mark Mail (the Mail marked button and its autopilot)" .. (hasCus and "" or " |cff888888(not installed)|r"))
  win.prof:SetChecked(hasProf and Use("professional"))
  win.prof:SetEnabled(hasProf)
  win.prof.Text:SetText("Standing Orders: Professional: crafting materials for its lists (Send PO, beside the mailbox)" .. (hasProf and "" or " |cff888888(not installed)|r"))
  win.auto:SetChecked(s.auto == true)
  win.slot:SetText(PO.MarksOn() and SlotText() or "Custodian's marks are off")
  win.slot:SetEnabled(PO.MarksOn())
  win.adv:SetChecked(s.advanced == true)
  for _, w in ipairs({ win.review, win.rows, win.bulkLabel }) do if s.advanced then w:Show() else w:Hide() end end
  win.review:SetChecked(s.review ~= false)
  win.rows:SetChecked(s.rows == true)
  for i, t in ipairs(Orders.TIERS) do
    win.tiers[i]:SetChecked(not s.skip[t.id])
    if s.advanced then win.tiers[i]:Show() else win.tiers[i]:Hide() end
  end
end

function ns.MA:ShowIntegrations()
  if not win then Create() end
  if not win:IsShown() then
    win:ClearAllPoints()
    local settings = _G.StandingOrdersMailSettingsFrame
    if settings and settings:IsShown() then win:SetPoint("TOPLEFT", settings, "TOPRIGHT", 4, 0)
    elseif MailFrame and MailFrame:IsShown() then win:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 8, 0)
    else win:SetPoint("CENTER") end
  end
  win:Show()
  ns.RefreshIntegrations()
end
