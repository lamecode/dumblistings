local _, ns = ...

local NUM_VISIBLE_ROWS = 9
local ROW_HEIGHT = 24

DumbListingsTabMixin = {}

function DumbListingsTabMixin:OnLoad()
  ns.Tab = self
  self.elapsedSinceUpdate = 0

  self.rows = {}
  for i = 1, NUM_VISIBLE_ROWS do
    local row = CreateFrame("Frame", nil, self, "DumbListingsRowTemplate")
    row:SetPoint("TOPLEFT", self.ScrollFrame, "TOPLEFT", 2, -((i - 1) * ROW_HEIGHT))
    row:SetPoint("TOPRIGHT", self.ScrollFrame, "TOPRIGHT", -2, -((i - 1) * ROW_HEIGHT))
    if i % 2 == 1 and row.Stripe then
      row.Stripe:Show()
    elseif row.Stripe then
      row.Stripe:Hide()
    end
    row.BuyoutButton:SetScript("OnClick", function(btn)
      local parentRow = btn:GetParent()
      if parentRow and parentRow.deal and ns.Buyer then
        ns.Buyer:OnOpenClick(parentRow.deal)
      end
    end)
    if row.IgnoreButton then
      row.IgnoreButton:SetScript("OnClick", function(btn)
        local parentRow = btn:GetParent()
        if parentRow and parentRow.deal and ns.Scanner then
          ns.Scanner:IgnoreDeal(parentRow.deal)
        end
      end)
      row.IgnoreButton:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        GameTooltip:SetText("Ignore item for 2 hours", 1, 1, 1)
        GameTooltip:Show()
      end)
      row.IgnoreButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
      end)
    end
    row.ItemButton:SetScript("OnEnter", function(btn)
      local parentRow = btn:GetParent()
      if parentRow and parentRow.deal and parentRow.deal.itemLink then
        GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(parentRow.deal.itemLink)
        GameTooltip:Show()
      end
    end)
    row.ItemButton:SetScript("OnLeave", function()
      GameTooltip:Hide()
    end)
    row.ItemButton:SetScript("OnClick", function(btn)
      local parentRow = btn:GetParent()
      if parentRow and parentRow.deal and parentRow.deal.itemLink then
        HandleModifiedItemClick(parentRow.deal.itemLink)
      end
    end)
    row:Hide()
    self.rows[i] = row
  end

  if self.MinProfitBox then
    self.MinProfitBox:SetText(tostring(ns.GetMinProfit()))
  end

  local panel = self.AutoScanPanel
  if panel then
    if panel.DealThresholdLabel then
      panel.DealThresholdLabel:SetText("Deal Warning >= |TInterface\\MoneyFrame\\UI-CopperIcon:12:12:0:0|t:")
    end
    if panel.InsaneThresholdLabel then
      panel.InsaneThresholdLabel:SetText("Insane Deal >= |TInterface\\MoneyFrame\\UI-CopperIcon:12:12:0:0|t:")
    end
    if panel.DealThresholdBox then
      panel.DealThresholdBox:SetText(tostring(ns.GetAlarmThreshold()))
    end
    if panel.InsaneThresholdBox then
      panel.InsaneThresholdBox:SetText(tostring(ns.GetInsaneThreshold()))
    end
    if panel.MuteOtherCheck then
      panel.MuteOtherCheck:SetChecked(ns.IsMuteOtherChannelsEnabled())
    end
    self:InitSoundDropdown(panel.DealSoundDropdown, ns.GetAlarmSound, ns.SetAlarmSound)
    self:InitSoundDropdown(panel.InsaneSoundDropdown, ns.GetInsaneSound, ns.SetInsaneSound)
    self:InitMuteChannelsDropdown(panel.MuteChannelsDropdown)
  end

  self:Refresh()
end

function DumbListingsTabMixin:OnShow()
  if self.MinProfitBox then
    self.MinProfitBox:SetText(tostring(ns.GetMinProfit()))
  end
  local panel = self.AutoScanPanel
  if panel then
    if panel.DealThresholdBox then
      panel.DealThresholdBox:SetText(tostring(ns.GetAlarmThreshold()))
    end
    if panel.InsaneThresholdBox then
      panel.InsaneThresholdBox:SetText(tostring(ns.GetInsaneThreshold()))
    end
    if panel.MuteOtherCheck then
      panel.MuteOtherCheck:SetChecked(ns.IsMuteOtherChannelsEnabled())
    end
    if panel.DealSoundDropdown and UIDropDownMenu_SetText then
      UIDropDownMenu_SetText(panel.DealSoundDropdown, ns.GetAlarmSoundLabel(ns.GetAlarmSound()))
    end
    if panel.InsaneSoundDropdown and UIDropDownMenu_SetText then
      UIDropDownMenu_SetText(panel.InsaneSoundDropdown, ns.GetAlarmSoundLabel(ns.GetInsaneSound()))
    end
  end
  self:Refresh()
end

function DumbListingsTabMixin:OnHide()
  GameTooltip:Hide()
end

function DumbListingsTabMixin:OnUpdate(elapsed)
  self.elapsedSinceUpdate = (self.elapsedSinceUpdate or 0) + elapsed
  if self.elapsedSinceUpdate >= 0.5 then
    self.elapsedSinceUpdate = 0
    self:UpdateLastScanText()
  end
end

function DumbListingsTabMixin:UpdateLastScanText()
  if not self.LastScanText then
    return
  end
  local lastTime = ns.Scanner and ns.Scanner:GetLastScanTime()
  if not lastTime then
    self.LastScanText:SetText("Last scan: --")
    return
  end
  local diff = math.max(0, math.floor(GetTime() - lastTime))
  if diff < 60 then
    self.LastScanText:SetText(string.format("Last scan: %ds ago", diff))
  elseif diff < 3600 then
    local mins = math.floor(diff / 60)
    local secs = diff % 60
    self.LastScanText:SetText(string.format("Last scan: %dm %ds ago", mins, secs))
  else
    local hours = math.floor(diff / 3600)
    local mins = math.floor((diff % 3600) / 60)
    self.LastScanText:SetText(string.format("Last scan: %dh %dm ago", hours, mins))
  end
end

function DumbListingsTabMixin:InitSoundDropdown(dropdown, getter, setter)
  if not dropdown or not UIDropDownMenu_Initialize then
    return
  end
  UIDropDownMenu_SetWidth(dropdown, 108)
  UIDropDownMenu_Initialize(dropdown, function(_, level)
    local current = getter()
    for _, entry in ipairs(ns.GetAvailableSounds()) do
      local info = UIDropDownMenu_CreateInfo()
      if entry.isHeader then
        info.text = entry.label
        info.isTitle = true
        info.notCheckable = true
      else
        info.text = entry.label
        info.value = entry.key
        info.checked = (entry.key == current)
        info.func = function()
          setter(entry.key)
          UIDropDownMenu_SetText(dropdown, entry.label)
          ns.PlayAlarmSound(entry.key)
        end
      end
      UIDropDownMenu_AddButton(info, level)
    end
  end)
  UIDropDownMenu_SetText(dropdown, ns.GetAlarmSoundLabel(getter()))
end

function DumbListingsTabMixin:InitMuteChannelsDropdown(dropdown)
  if not dropdown or not UIDropDownMenu_Initialize then
    return
  end
  UIDropDownMenu_SetWidth(dropdown, 120)
  UIDropDownMenu_Initialize(dropdown, function(_, level)
    for _, ch in ipairs(ns.GetMuteChannelList()) do
      local info = UIDropDownMenu_CreateInfo()
      info.text = ch.label
      info.keepShownOnClick = true
      info.checked = ns.IsChannelMutedInSettings(ch.cvar)
      info.func = function(_, _, _, checked)
        local newState = not ns.IsChannelMutedInSettings(ch.cvar)
        ns.SetChannelMutedInSettings(ch.cvar, newState)
        if ns.IsAutoScanEnabled() and ns.IsMuteOtherChannelsEnabled() then
          ns.ApplyChannelMutes(true)
        end
      end
      UIDropDownMenu_AddButton(info, level)
    end
  end)
  UIDropDownMenu_SetText(dropdown, "Mute Channels")
end

function DumbListingsTabMixin:CommitThresholds()
  local panel = self.AutoScanPanel
  if not panel then
    return
  end
  if panel.DealThresholdBox then
    local val = panel.DealThresholdBox:GetNumber()
    if val and val >= 1 then
      ns.SetAlarmThreshold(val)
    end
    panel.DealThresholdBox:SetText(tostring(ns.GetAlarmThreshold()))
  end
  if panel.InsaneThresholdBox then
    local val = panel.InsaneThresholdBox:GetNumber()
    if val and val >= 1 then
      ns.SetInsaneThreshold(val)
    end
    panel.InsaneThresholdBox:SetText(tostring(ns.GetInsaneThreshold()))
  end
end

function DumbListingsTabMixin:OnStartScanClicked()
  local minProfit = ns.GetMinProfit()
  if self.MinProfitBox then
    minProfit = ns.SetMinProfit(self.MinProfitBox:GetNumber())
    self.MinProfitBox:SetText(tostring(minProfit))
    self.MinProfitBox:ClearFocus()
  end
  if ns.Scanner then
    ns.Scanner:Start(minProfit)
  end
end

function DumbListingsTabMixin:OnStopScanClicked()
  if ns.Scanner then
    ns.Scanner:Stop()
  end
end

function DumbListingsTabMixin:OnClearResultsClicked()
  if ns.Scanner then
    ns.Scanner:ClearResults()
  end
end

function DumbListingsTabMixin:OnRescanResultsClicked()
  local minProfit = ns.GetMinProfit()
  if self.MinProfitBox then
    minProfit = ns.SetMinProfit(self.MinProfitBox:GetNumber())
    self.MinProfitBox:SetText(tostring(minProfit))
    self.MinProfitBox:ClearFocus()
  end
  if ns.Scanner then
    ns.Scanner:RescanResults(minProfit)
  end
end

function DumbListingsTabMixin:OnMinProfitChanged()
  if self.MinProfitBox then
    local val = self.MinProfitBox:GetNumber()
    if val and val >= 1 then
      ns.SetMinProfit(val)
    end
  end
end

function DumbListingsTabMixin:OnDealThresholdCommit()
  self:CommitThresholds()
end

function DumbListingsTabMixin:OnInsaneThresholdCommit()
  self:CommitThresholds()
end

function DumbListingsTabMixin:OnAutoScanToggleClicked()
  self:CommitThresholds()
  if self.MinProfitBox then
    local minProfit = ns.SetMinProfit(self.MinProfitBox:GetNumber())
    self.MinProfitBox:SetText(tostring(minProfit))
    self.MinProfitBox:ClearFocus()
  end
  local newState = not ns.IsAutoScanEnabled()
  if ns.Scanner then
    ns.Scanner:SetAutoScan(newState)
  end
  self:Refresh()
end

function DumbListingsTabMixin:OnMuteOtherClicked(checked)
  ns.SetMuteOtherChannelsEnabled(checked)
  if ns.IsAutoScanEnabled() then
    ns.ApplyChannelMutes(checked)
  end
end

function DumbListingsTabMixin:OnTestDealSoundClicked()
  if ns.PlayAlarmSound then
    ns.PlayAlarmSound(ns.GetAlarmSound())
  end
end

function DumbListingsTabMixin:OnTestInsaneSoundClicked()
  if ns.PlayAlarmSound then
    ns.PlayAlarmSound(ns.GetInsaneSound())
  end
end

function DumbListingsTabMixin:OnAutoScanHelpEnter(anchorFrame)
  GameTooltip:SetOwner(anchorFrame or self, "ANCHOR_TOP")
  GameTooltip:SetText("Autoscan & Deal Warnings", 1, 0.82, 0)
  GameTooltip:AddLine("Clicking Scan in this panel toggles Autoscan (every 2 minutes while the AH is open). Top Start Scan only scans once.", 1, 1, 1, true)
  GameTooltip:AddLine(" ", 1, 1, 1)
  GameTooltip:AddLine("Deal Warning plays when any deal's Total Profit reaches the Deal threshold. Insane Deal Warning plays instead when profit reaches the Insane threshold (must be greater than Deal Warning).", 1, 1, 1, true)
  GameTooltip:AddLine(" ", 1, 1, 1)
  GameTooltip:AddLine("Mute other channels temporarily mutes the checked WoW audio channels (Master stays on) while Autoscan is active.", 1, 1, 1, true)
  GameTooltip:AddLine(" ", 1, 1, 1)
  GameTooltip:AddLine("Copper conversion:", 1, 0.82, 0)
  GameTooltip:AddLine("100 = 1s  |  1000 = 10s  |  10000 = 1g", 0.8, 1, 0.8)
  GameTooltip:Show()
end

function DumbListingsTabMixin:UpdateRows()
  local deals = (ns.Scanner and ns.Scanner:GetDeals()) or {}
  local numDeals = #deals

  FauxScrollFrame_Update(self.ScrollFrame, numDeals, NUM_VISIBLE_ROWS, ROW_HEIGHT)
  local offset = FauxScrollFrame_GetOffset(self.ScrollFrame) or 0

  for i = 1, NUM_VISIBLE_ROWS do
    local row = self.rows[i]
    local dealIndex = offset + i
    local deal = deals[dealIndex]

    if deal then
      row.deal = deal
      row.Icon:SetTexture(deal.icon or 134400)
      row.ItemButton.Text:SetText(deal.itemLink or deal.itemName or ("Item #" .. tostring(deal.itemID)))
      row.QtyText:SetText(tostring(deal.quantity or 1))
      row.UnitBuyoutText:SetText(ns.FormatMoney(deal.unitBuyout))
      row.UnitVendorText:SetText(ns.FormatMoney(deal.unitVendor))
      row.TotalProfitText:SetText("|cff00ff00" .. ns.FormatMoney(deal.totalProfit) .. "|r")
      row.BuyoutButton:SetText("Open")
      row.BuyoutButton:Enable()
      row:Show()
    else
      row.deal = nil
      row:Hide()
    end
  end
end

function DumbListingsTabMixin:Refresh()
  if not self.ScrollFrame then
    return
  end

  local isScanning = ns.Scanner and ns.Scanner:IsScanning()
  if self.StartScanButton then
    self.StartScanButton:SetEnabled(not isScanning)
  end
  if self.StopButton then
    self.StopButton:SetEnabled(isScanning)
  end
  if self.RescanButton and ns.Scanner then
    self.RescanButton:SetEnabled(not isScanning and #ns.Scanner:GetDeals() > 0)
  end

  if self.StatusText and ns.Scanner then
    self.StatusText:SetText(ns.Scanner:GetStatusText())
  end
  self:UpdateLastScanText()

  if self.TotalPotentialProfitText and ns.Scanner then
    self.TotalPotentialProfitText:SetText(
      "Total Potential Profit: |cff00ff00" .. ns.FormatMoney(ns.Scanner:GetTotalPotentialProfit()) .. "|r"
    )
  end

  if self.SessionProfitText then
    self.SessionProfitText:SetText(
      "Session Profit: |cff00ff00" .. ns.FormatMoney(ns.GetSessionProfit()) .. "|r"
    )
  end

  local panel = self.AutoScanPanel
  if panel then
    local autoOn = ns.IsAutoScanEnabled()
    if panel.AutoScanButton then
      if autoOn then
        panel.AutoScanButton:SetText("|cff00ff00Autoscan: ON|r")
      else
        panel.AutoScanButton:SetText("Scan (Auto 2m)")
      end
    end
    if panel.MuteOtherCheck then
      panel.MuteOtherCheck:SetChecked(ns.IsMuteOtherChannelsEnabled())
    end
  end

  self:UpdateRows()
end
