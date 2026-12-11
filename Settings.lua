local _, ns = ...

local panel = CreateFrame("Frame", "DumbListingsSettingsPanel", UIParent)
panel.name = "DumbListings"

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("DumbListings Settings")

local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
subtitle:SetText("Configure Deal Warning and Insane Deal Warning sounds.")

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

panel:SetScript("OnShow", function()
  initDealDD()
  initInsaneDD()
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

function DumbListings_OnAddonCompartmentClick()
  ns.OpenSettings()
end

function DumbListings_OnAddonCompartmentEnter(_, menuButtonFrame)
  GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_LEFT")
  GameTooltip:SetText("DumbListings")
  GameTooltip:AddLine("Click: Open settings", 1, 1, 1)
  GameTooltip:Show()
end

function DumbListings_OnAddonCompartmentLeave()
  GameTooltip:Hide()
end
