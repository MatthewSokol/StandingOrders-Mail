-- The Send PO panel, beside the mail window where Standing Orders: Professional's own buttons were (Mail takes
-- them over with HandOffMail at login). Simple: [Send PO (n)] mails everyone, and [Send to...] picks a group, a
-- tier or one crafter from a menu. Advanced (db.po.rows): a row per crafter, each its own Send (Fill for another
-- player's crafter, which you then check and send). When another addon replaces the mail window, the panel sits
-- under Mail's bar instead. Also /som po, a key binding, or /click StandingOrdersMailPOButton in a macro.

local _, ns = ...
local PO, Orders, M = ns.PO, ns.Orders, ns.M
local ROWS, W = 8, 176
local panel, bulk, who, rows

local function Settings() local db = M.DB(); return db and db.po or {} end
local function Items(g) local n = 0; for _, c in pairs(g.items) do n = n + c end return n end
local function Short(name) return (name or ""):match("^(%S+)") or name end
local function Fills(g) return not Orders.OWN[g.tier] and Settings().review ~= false end

local function Tip(self, lines)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine(M.ICON_TEXT .. "Send PO")
  GameTooltip:AddLine("Crafting materials for Standing Orders: Professional's lists, sent by " .. M.NAME .. ".", 0.6, 0.6, 0.6, true)
  for _, l in ipairs(lines) do GameTooltip:AddLine(l[1], l[2] or 1, l[3] or 1, l[4] or 1, true) end
  GameTooltip:Show()
end

-- The menu behind [Send to...]: explicit picks ignore the tiers left out of the bulk send.
local function OpenWho(owner)
  local all = PO.Shares(nil, {})
  if not (MenuUtil and MenuUtil.CreateContextMenu) then -- no menu API: show the rows instead
    Settings().rows = true
    return PO.RefreshPanel()
  end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle("Send PO to")
    root:CreateButton(("Everyone (%d)"):format(#PO.Shares()), function() PO.Send(nil) end)
    for _, g in ipairs({ { "own", "Your characters" }, { "guild", "Guild members" }, { "friends", "Friends" } }) do
      local n = 0
      for _, s in ipairs(all) do if PO.GROUPS[g[1]][s.tier] then n = n + 1 end end
      if n > 0 then root:CreateButton(("%s (%d)"):format(g[2], n), function() PO.Send(g[1]) end) end
    end
    root:CreateDivider()
    for _, t in ipairs(Orders.TIERS) do
      local n = 0
      for _, s in ipairs(all) do if s.tier == t.id then n = n + 1 end end
      if n > 0 then root:CreateButton(("%s (%d)"):format(t.label, n), function() PO.Send(t.id) end) end
    end
    root:CreateDivider()
    for _, s in ipairs(all) do
      root:CreateButton(("%s: %s%s"):format(s.to, PO.Summary(s.items), Fills(s) and " |cffffd200(fill)|r" or ""), function() PO.Send(s.to) end)
    end
    root:CreateDivider()
    root:CreateButton(Settings().rows and "Hide the crafter rows" or "Show a row per crafter", function()
      Settings().rows = not Settings().rows or nil
      PO.RefreshPanel()
    end)
    root:CreateButton("Send PO settings...", function() ns.MA:ShowIntegrations() end)
  end)
end

local function Create()
  panel = CreateFrame("Frame", "StandingOrdersMailPOPanel", UIParent)
  panel:SetFrameStrata("HIGH")
  panel:SetSize(W + 8, 76)
  local bg = panel:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0, 0, 0, 0.6)
  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  title:SetPoint("TOPLEFT", 6, -6)
  title:SetText(M.ICON_TEXT .. "Send PO")
  bulk = CreateFrame("Button", "StandingOrdersMailPOButton", panel, "UIPanelButtonTemplate")
  bulk:SetSize(W, 22)
  bulk:SetPoint("TOP", 0, -24)
  bulk:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  bulk:SetScript("OnClick", function(self, mouse) if mouse == "RightButton" then OpenWho(self) else PO.Send(nil) end end)
  bulk:SetScript("OnEnter", function(self)
    local lines = { { "Mails every crafter what their list still needs from your bags, in Professional's order, one letter after another. Other players' crafters are included: leave a tier out in the settings.", 1, 1, 1 } }
    for _, s in ipairs(PO.Shares()) do lines[#lines + 1] = { ("  %s: %s"):format(s.to, PO.Summary(s.items)), 0.2, 1, 0.6 } end
    lines[#lines + 1] = { "Custodian's marks: " .. PO.SlotText() .. ". This character keeps what its own list needs.", 0.6, 0.6, 0.6 }
    lines[#lines + 1] = { "Right-click or Send to...: pick who. Also /som po or a key binding.", 0.6, 0.6, 0.6 }
    Tip(self, lines)
  end)
  bulk:SetScript("OnLeave", GameTooltip_Hide)
  who = CreateFrame("Button", "StandingOrdersMailPOWhoButton", panel, "UIPanelButtonTemplate")
  who:SetSize(W, 22)
  who:SetPoint("TOP", bulk, "BOTTOM", 0, -2)
  who:SetText("Send to...")
  who:SetScript("OnClick", function(self) OpenWho(self) end)
  who:SetScript("OnEnter", function(self)
    Tip(self, { { "Your characters, guild members, friends, one tier or one crafter. Another player's crafter gets a filled letter: check it and click Send.", 1, 1, 1 } })
  end)
  who:SetScript("OnLeave", GameTooltip_Hide)
  rows = {}
  for i = 1, ROWS do
    local r = CreateFrame("Button", "StandingOrdersMailPORow" .. i, panel, "UIPanelButtonTemplate")
    r:SetSize(W, 20)
    r:SetPoint("TOP", i == 1 and who or rows[i - 1], "BOTTOM", 0, -2)
    r:SetScript("OnClick", function(self) if self.to then PO.Send(self.to) end end)
    r:SetScript("OnEnter", function(self)
      if not self.share then return end
      Tip(self, { { ("%s (%s):"):format(self.share.to, PO.TierLabel(self.share.tier)), 1, 1, 1 }, { "  " .. PO.Summary(self.share.items), 0.2, 1, 0.6 },
        { Fills(self.share) and "Fills the letter: check it and click Send." or "Sends their letters.", 0.6, 0.6, 0.6 } })
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    r:Hide()
    rows[i] = r
  end
  panel:Hide()
end

local function Place()
  panel:ClearAllPoints()
  local mail = MailFrame and MailFrame:IsShown() and ((MailFrame.GetEffectiveAlpha and MailFrame:GetEffectiveAlpha()) or 1) > 0.1
  local bar = _G.StandingOrdersMailBar
  if mail then panel:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 4, -60)
  elseif bar and bar:IsShown() then panel:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -2)
  else panel:SetPoint("TOP", UIParent, "TOP", 0, -200) end
end

-- Shown while a mailbox is open, Send PO is on and some crafter needs something from this character.
function PO.RefreshPanel()
  if not panel then return end
  local needs = (M.MailOpen() and PO.On() and Settings().panel ~= false) and PO.Needs() or {}
  if #needs == 0 then panel:Hide(); return end
  local shares = PO.Shares(needs)
  Place()
  bulk:SetText(PO.Sending() and "Sending..." or ("Send PO (%d)"):format(#shares))
  bulk:SetEnabled(#shares > 0 and not PO.Sending() and not M.Sending())
  local shown = 0
  local list = Settings().rows and PO.Shares(needs, {}) or {}
  for i, r in ipairs(rows) do
    local s = list[i]
    if s then
      r.to, r.share = s.to, s
      r:SetText(("%s%s: %d"):format(Fills(s) and "|cffffd200" or "", Short(s.to), Items(s)))
      r:SetEnabled(not PO.Sending() and not M.Sending())
      r:Show()
      shown = i
    else
      r.to, r.share = nil, nil
      r:Hide()
    end
  end
  panel:SetHeight(76 + shown * 22)
  panel:Show()
end

-- At login: Mail shows these buttons, so Professional hides its own two (it keeps /sop mail and its bindings).
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
  Create()
  local P = _G.StandingOrdersProfessional
  if PO.On() and P and P.HandOffMail then
    local ok = pcall(P.HandOffMail, P, M.NAME)
    M.Debug("Send PO: %s", ok and "Professional's mail buttons handed over" or "Professional's HandOffMail failed")
  end
end)
