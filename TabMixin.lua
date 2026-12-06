local _, ns = ...

local NUM_VISIBLE_ROWS = 12
local ROW_HEIGHT = 24

DumbListingsTabMixin = {}

function DumbListingsTabMixin:OnLoad()
  ns.Tab = self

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
  if self.AlarmThresholdLabel then
    self.AlarmThresholdLabel:SetText("Alarm >= |TInterface\\MoneyFrame\\UI-CopperIcon:12:12:0:0|t:")
  end
  if self.AlarmThresholdBox then
    self.AlarmThresholdBox:SetText(tostring(ns.GetAlarmThreshold()))
  end
  if self.AutoScanCheck then
    self.AutoScanCheck:SetChecked(ns.IsAutoScanEnabled())
  end
  self.elapsedSinceUpdate = 0
  self:InitAlarmSoundDropdown()

  self:Refresh()
end

function DumbListingsTabMixin:OnShow()
  if self.MinProfitBox then
    self.MinProfitBox:SetText(tostring(ns.GetMinProfit()))
  end
  if self.AlarmThresholdLabel then
    self.AlarmThresholdLabel:SetText("Alarm >= |TInterface\\MoneyFrame\\UI-CopperIcon:12:12:0:0|t:")
  end
  if self.AlarmThresholdBox then
    self.AlarmThresholdBox:SetText(tostring(ns.GetAlarmThreshold()))
  end
  if self.AutoScanCheck then
    self.AutoScanCheck:SetChecked(ns.IsAutoScanEnabled())
  end
  if self.AlarmSoundDropdown and UIDropDownMenu_SetText then
    UIDropDownMenu_SetText(self.AlarmSoundDropdown, ns.GetAlarmSoundLabel())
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

function DumbListingsTabMixin:OnAlarmThresholdChanged()
  if self.AlarmThresholdBox then
    local val = self.AlarmThresholdBox:GetNumber()
    if val and val >= 1 then
      ns.SetAlarmThreshold(val)
    end
  end
end

function DumbListingsTabMixin:InitAlarmSoundDropdown()
  if not self.AlarmSoundDropdown or not UIDropDownMenu_Initialize then
    return
  end
  local dropdown = self.AlarmSoundDropdown
  UIDropDownMenu_SetWidth(dropdown, 130)
  UIDropDownMenu_Initialize(dropdown, function(_, level)
    local current = ns.GetAlarmSound()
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
          ns.SetAlarmSound(entry.key)
          UIDropDownMenu_SetText(dropdown, entry.label)
          ns.PlayAlarmSound(entry.key)
        end
      end
      UIDropDownMenu_AddButton(info, level)
    end
  end)
  UIDropDownMenu_SetText(dropdown, ns.GetAlarmSoundLabel())
end

function DumbListingsTabMixin:OnTestSoundClicked()
  if ns.PlayAlarmSound then
    ns.PlayAlarmSound()
  end
end

function DumbListingsTabMixin:OnAutoScanHelpEnter(anchorFrame)
  GameTooltip:SetOwner(anchorFrame or self, "ANCHOR_TOP")
  GameTooltip:SetText("Autoscan & Alarm", 1, 0.82, 0)
  GameTooltip:AddLine("When Autoscan (2m) is checked, DumbListings automatically scans the Auction House every 2 minutes while the AH window is open.", 1, 1, 1, true)
  GameTooltip:AddLine(" ", 1, 1, 1)
  GameTooltip:AddLine("If any deal has a Total Profit at or above the Alarm threshold (entered in copper), your selected alarm sound plays and the WoW taskbar icon flashes.", 1, 1, 1, true)
  GameTooltip:AddLine(" ", 1, 1, 1)
  GameTooltip:AddLine("Copper conversion:", 1, 0.82, 0)
  GameTooltip:AddLine("100 = 1s  |  1000 = 10s  |  10000 = 1g", 0.8, 1, 0.8)
  GameTooltip:AddLine(" ", 1, 1, 1)
  GameTooltip:AddLine("Tip: Enable 'Sound in Background' in WoW Audio settings to hear the alarm while alt-tabbed.", 0.7, 0.85, 1, true)
  GameTooltip:Show()
end

function DumbListingsTabMixin:OnAutoScanClicked(checked)
  if self.AlarmThresholdBox then
    local threshold = ns.SetAlarmThreshold(self.AlarmThresholdBox:GetNumber())
    self.AlarmThresholdBox:SetText(tostring(threshold))
    self.AlarmThresholdBox:ClearFocus()
  end
  if self.MinProfitBox then
    local minProfit = ns.SetMinProfit(self.MinProfitBox:GetNumber())
    self.MinProfitBox:SetText(tostring(minProfit))
    self.MinProfitBox:ClearFocus()
  end
  if ns.Scanner then
    ns.Scanner:SetAutoScan(checked)
  end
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
  if self.AutoScanCheck then
    self.AutoScanCheck:SetChecked(ns.IsAutoScanEnabled())
  end

  self:UpdateRows()
end
