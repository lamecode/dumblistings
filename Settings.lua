local _, ns = ...

local panel = CreateFrame("Frame", "DumbListingsSettingsPanel", UIParent)
panel.name = "DumbListings"

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("DumbListings Settings")

local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
subtitle:SetText("Configure Deal Warning, Insane Deal Warning, and Autoscan AFK Alert sounds.")

local function CreateSoundPickerRow(parent, anchorFrame, yOffset, labelText, getter, setter)
  local label = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  label:SetPoint("TOPLEFT", anchorFrame, "BOTTOMLEFT", 0, yOffset)
  label:SetText(labelText)

  local dropdown = CreateFrame("Frame", "DumbListingsSettings_" .. labelText:gsub("%W", "") .. "_DD", parent, "UIDropDownMenuTemplate")
  dropdown:SetPoint("TOPLEFT", label, "BOTTOMLEFT", -16, -4)
  UIDropDownMenu_SetWidth(dropdown, 210)

  local function InitDropdown()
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

  local testBtn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  testBtn:SetSize(60, 22)
  testBtn:SetPoint("LEFT", dropdown, "RIGHT", -8, 2)
  testBtn:SetText("Test")
  testBtn:SetScript("OnClick", function()
    if ns.PlayAlarmSound then
      ns.PlayAlarmSound(getter())
    end
  end)

  return dropdown, InitDropdown
end

local dealDD, initDealDD = CreateSoundPickerRow(
  panel,
  subtitle,
  -20,
  "Deal Warning Sound",
  function() return ns.GetAlarmSound() end,
  function(k) return ns.SetAlarmSound(k) end
)

local insaneDD, initInsaneDD = CreateSoundPickerRow(
  panel,
  dealDD,
  -18,
  "Insane Deal Warning Sound",
  function() return ns.GetInsaneSound() end,
  function(k) return ns.SetInsaneSound(k) end
)
-- Re-anchor insaneDD label cleanly under dealDD (offset x +16 to align with deal label)
for _, region in ipairs({ panel:GetRegions() }) do
  if region:GetObjectType() == "FontString" and region:GetText() == "Insane Deal Warning Sound" then
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", dealDD, "BOTTOMLEFT", 16, -12)
    break
  end
end

-- AFK Alert Section
local afkHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
afkHeader:SetPoint("TOPLEFT", insaneDD, "BOTTOMLEFT", 16, -24)
afkHeader:SetText("Autoscan AFK Alert")

local afkCheck = CreateFrame("CheckButton", "DumbListingsSettings_AfkCheck", panel, "UICheckButtonTemplate")
afkCheck:SetSize(24, 24)
afkCheck:SetPoint("TOPLEFT", afkHeader, "BOTTOMLEFT", -2, -8)
if afkCheck.Text then
  afkCheck.Text:SetText("Enable AFK alert popup & alarm while Autoscan is active")
  afkCheck.Text:SetFontObject(GameFontHighlight)
end
afkCheck:SetScript("OnClick", function(self)
  ns.SetAfkAlertEnabled(self:GetChecked())
  if ns.Scanner and ns.Scanner.OnAfkSettingsChanged then
    ns.Scanner:OnAfkSettingsChanged()
  end
end)

local afkMinLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
afkMinLabel:SetPoint("TOPLEFT", afkCheck, "BOTTOMLEFT", 2, -12)
afkMinLabel:SetText("Alert after (minutes):")

local afkMinBox = CreateFrame("EditBox", "DumbListingsSettings_AfkMinutes", panel, "InputBoxTemplate")
afkMinBox:SetSize(60, 22)
afkMinBox:SetAutoFocus(false)
afkMinBox:SetNumeric(true)
afkMinBox:SetMaxLetters(4)
afkMinBox:SetPoint("LEFT", afkMinLabel, "RIGHT", 12, 0)

local function CommitAfkMinutes()
  local val = afkMinBox:GetNumber()
  local saved = ns.SetAfkAlertMinutes(val)
  afkMinBox:SetText(tostring(saved))
  if ns.Scanner and ns.Scanner.OnAfkSettingsChanged then
    ns.Scanner:OnAfkSettingsChanged()
  end
end

afkMinBox:SetScript("OnEnterPressed", function(self)
  CommitAfkMinutes()
  self:ClearFocus()
end)
afkMinBox:SetScript("OnEditFocusLost", function()
  CommitAfkMinutes()
end)
afkMinBox:SetScript("OnEscapePressed", function(self)
  self:SetText(tostring(ns.GetAfkAlertMinutes()))
  self:ClearFocus()
end)

local afkDD, initAfkDD = CreateSoundPickerRow(
  panel,
  afkMinLabel,
  -18,
  "AFK Alert Sound",
  function() return ns.GetAfkAlertSound() end,
  function(k) return ns.SetAfkAlertSound(k) end
)

panel:SetScript("OnShow", function()
  initDealDD()
  initInsaneDD()
  initAfkDD()
  afkCheck:SetChecked(ns.IsAfkAlertEnabled())
  afkMinBox:SetText(tostring(ns.GetAfkAlertMinutes()))
end)

local registered = false
function ns.RegisterSettingsPanel()
  if registered then
    return
  end
  if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
    ns.settingsCategory = category
    registered = true
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(panel)
    registered = true
  end
end

function ns.OpenSettings()
  ns.RegisterSettingsPanel()
  if Settings and Settings.OpenToCategory and ns.settingsCategory then
    Settings.OpenToCategory(ns.settingsCategory:GetID())
  elseif InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(panel)
    InterfaceOptionsFrame_OpenToCategory(panel)
  end
end

local regFrame = CreateFrame("Frame")
regFrame:RegisterEvent("PLAYER_LOGIN")
regFrame:SetScript("OnEvent", function()
  ns.RegisterSettingsPanel()
end)
