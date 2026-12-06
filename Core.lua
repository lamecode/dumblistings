local addonName, ns = ...
DumbListings = ns

ns.addonName = addonName
ns.tabRegistered = false

local DEFAULT_MIN_PROFIT = 1
local DEFAULT_ALARM_THRESHOLD = 100
local DEFAULT_ALARM_SOUND = "RAID_WARNING"

local BUILTIN_SOUND_KEYS = {
  { key = "RAID_WARNING", label = "Raid Warning" },
  { key = "ALARM_CLOCK_WARNING_2", label = "Alarm Clock 2" },
  { key = "MAP_PING", label = "Map Ping" },
  { key = "READY_CHECK", label = "Ready Check" },
  { key = "LEVELUP", label = "Level Up" },
  { key = "LOOT_WINDOW_COIN_SOUND", label = "Coin Sound" },
  { key = "AUCTION_WINDOW_OPEN", label = "Auction Open" },
  { key = "UI_BNET_TOAST", label = "BNet Toast" },
  { key = "UI_EPICLOOT_TOAST", label = "Epic Loot Toast" },
}

local JUKEBOBBER_EXTRA_PATH = "Interface\\AddOns\\Jukebobber\\ExtraSounds\\"
local JUKEBOBBER_SOUNDS = {
  { key = "Jukebobber:Alarm Futuristic",   label = "Alarm Futuristic",   path = JUKEBOBBER_EXTRA_PATH .. "alarm_futuristic.ogg" },
  { key = "Jukebobber:DL High Funk",       label = "DL High Funk",       path = JUKEBOBBER_EXTRA_PATH .. "DL_HighFunk.ogg" },
  { key = "Jukebobber:Error Futuristic",   label = "Error Futuristic",   path = JUKEBOBBER_EXTRA_PATH .. "error_futuristic.ogg" },
  { key = "Jukebobber:FLS Alright 001",    label = "FLS Alright 001",    path = JUKEBOBBER_EXTRA_PATH .. "FLS_Alright001.ogg" },
  { key = "Jukebobber:FLS Tomn 06",        label = "FLS Tomn 06",        path = JUKEBOBBER_EXTRA_PATH .. "FLS_Tomn06.ogg" },
  { key = "Jukebobber:Halt Futuristic",    label = "Halt Futuristic",    path = JUKEBOBBER_EXTRA_PATH .. "halt_futuristic.ogg" },
  { key = "Jukebobber:JHO Breath",         label = "JHO Breath",         path = JUKEBOBBER_EXTRA_PATH .. "JHOBreath.ogg" },
  { key = "Jukebobber:No Futuristic",      label = "No Futuristic",      path = JUKEBOBBER_EXTRA_PATH .. "no_futuristic.ogg" },
  { key = "Jukebobber:Over Lower Tom 002", label = "Over Lower Tom 002", path = JUKEBOBBER_EXTRA_PATH .. "OverLowerTom_002bogg.ogg" },
  { key = "Jukebobber:RD Clap Long",       label = "RD Clap Long",       path = JUKEBOBBER_EXTRA_PATH .. "RD_Clap_long.ogg" },
  { key = "Jukebobber:RD Clap Short",      label = "RD Clap Short",      path = JUKEBOBBER_EXTRA_PATH .. "RD_Clap_short.ogg" },
  { key = "Jukebobber:RD Snare 10",        label = "RD Snare 10",        path = JUKEBOBBER_EXTRA_PATH .. "RD_Snare_10.ogg" },
  { key = "Jukebobber:RD Wood",            label = "RD Wood",            path = JUKEBOBBER_EXTRA_PATH .. "RD_Wood.ogg" },
  { key = "Jukebobber:Rising Futuristic",  label = "Rising Futuristic",  path = JUKEBOBBER_EXTRA_PATH .. "rising_futuristic.ogg" },
  { key = "Jukebobber:VidF Ping 01",       label = "VidF Ping 01",       path = JUKEBOBBER_EXTRA_PATH .. "VidFPing_01.ogg" },
  { key = "Jukebobber:VOC Activate",       label = "VOC Activate",       path = JUKEBOBBER_EXTRA_PATH .. "VOC_Activate.ogg" },
  { key = "Jukebobber:VOC Go",             label = "VOC Go",             path = JUKEBOBBER_EXTRA_PATH .. "VOC_Go.ogg" },
  { key = "Jukebobber:Warning Futuristic", label = "Warning Futuristic", path = JUKEBOBBER_EXTRA_PATH .. "warning_futuristic.ogg" },
}

local function IsAddonLoadedCompat(name)
  if C_AddOns and C_AddOns.IsAddOnLoaded then
    return C_AddOns.IsAddOnLoaded(name)
  elseif IsAddOnLoaded then
    return IsAddOnLoaded(name)
  end
  return false
end

local function GetLSM()
  return LibStub and LibStub("LibSharedMedia-3.0", true) or nil
end

function ns.FormatMoney(copper)
  local amount = math.max(0, math.floor(tonumber(copper) or 0))
  if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
    return C_CurrencyInfo.GetCoinTextureString(amount)
  end
  if GetCoinTextureString then
    return GetCoinTextureString(amount)
  end

  local gold = math.floor(amount / 10000)
  local silver = math.floor((amount % 10000) / 100)
  local copperRem = amount % 100

  local parts = {}
  if gold > 0 then
    table.insert(parts, gold .. "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t")
  end
  if silver > 0 or gold > 0 then
    table.insert(parts, silver .. "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t")
  end
  table.insert(parts, copperRem .. "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t")
  return table.concat(parts, " ")
end

function ns.GetMinProfit()
  if DumbListingsDB and type(DumbListingsDB.minProfit) == "number" then
    return math.max(1, math.floor(DumbListingsDB.minProfit))
  end
  return DEFAULT_MIN_PROFIT
end

function ns.SetMinProfit(value)
  local num = math.floor(tonumber(value) or DEFAULT_MIN_PROFIT)
  if num < 1 then
    num = 1
  end
  if DumbListingsDB then
    DumbListingsDB.minProfit = num
  end
  return num
end

function ns.AddSessionProfit(copper)
  local amount = math.max(0, math.floor(tonumber(copper) or 0))
  if DumbListingsDB then
    DumbListingsDB.sessionProfit = (DumbListingsDB.sessionProfit or 0) + amount
  end
end

function ns.GetSessionProfit()
  if DumbListingsDB and type(DumbListingsDB.sessionProfit) == "number" then
    return DumbListingsDB.sessionProfit
  end
  return 0
end

function ns.GetAlarmThreshold()
  if DumbListingsDB and type(DumbListingsDB.alarmThreshold) == "number" then
    return math.max(1, math.floor(DumbListingsDB.alarmThreshold))
  end
  return DEFAULT_ALARM_THRESHOLD
end

function ns.SetAlarmThreshold(value)
  local num = math.floor(tonumber(value) or DEFAULT_ALARM_THRESHOLD)
  if num < 1 then
    num = 1
  end
  if DumbListingsDB then
    DumbListingsDB.alarmThreshold = num
  end
  return num
end

function ns.IsAutoScanEnabled()
  return DumbListingsDB and DumbListingsDB.autoScanEnabled == true
end

function ns.SetAutoScanEnabled(enabled)
  if DumbListingsDB then
    DumbListingsDB.autoScanEnabled = enabled and true or false
  end
end

function ns.GetAlarmSound()
  if DumbListingsDB and type(DumbListingsDB.alarmSound) == "string" and DumbListingsDB.alarmSound ~= "" then
    return DumbListingsDB.alarmSound
  end
  return DEFAULT_ALARM_SOUND
end

function ns.SetAlarmSound(key)
  if type(key) ~= "string" or key == "" then
    key = DEFAULT_ALARM_SOUND
  end
  if DumbListingsDB then
    DumbListingsDB.alarmSound = key
  end
  return key
end

function ns.GetAvailableSounds()
  local entries = {}
  local seen = {}

  table.insert(entries, { key = "None", label = "None (Mute)" })
  seen["None"] = true

  table.insert(entries, { isHeader = true, label = "Blizzard Sounds" })
  for _, item in ipairs(BUILTIN_SOUND_KEYS) do
    local kitID = SOUNDKIT and SOUNDKIT[item.key]
    if kitID or item.key == "RAID_WARNING" then
      table.insert(entries, {
        key = item.key,
        label = item.label,
        value = kitID or 8959,
      })
      seen[item.key] = true
    end
  end

  if IsAddonLoadedCompat("Jukebobber") or JukebobberDB or JukebobberUserSounds then
    table.insert(entries, { isHeader = true, label = "Jukebobber" })
    for _, item in ipairs(JUKEBOBBER_SOUNDS) do
      table.insert(entries, {
        key = item.key,
        label = item.label,
        value = item.path,
      })
      seen[item.key] = true
    end
    if JukebobberDB and type(JukebobberDB.userSounds) == "table" then
      for name, path in pairs(JukebobberDB.userSounds) do
        local key = "JukebobberUser:" .. tostring(name)
        if type(path) == "string" and not seen[key] then
          table.insert(entries, { key = key, label = tostring(name), value = path })
          seen[key] = true
        end
      end
    end
    if type(JukebobberUserSounds) == "table" then
      for name, path in pairs(JukebobberUserSounds) do
        local key = "JukebobberAddon:" .. tostring(name)
        if type(path) == "string" and not seen[key] then
          table.insert(entries, { key = key, label = tostring(name), value = path })
          seen[key] = true
        end
      end
    end
  end

  local lsm = GetLSM()
  if lsm and lsm.List and lsm.Fetch then
    local lsmList = lsm:List("sound")
    if type(lsmList) == "table" and #lsmList > 0 then
      table.insert(entries, { isHeader = true, label = "SharedMedia (AddOns)" })
      local sorted = {}
      for _, name in ipairs(lsmList) do
        table.insert(sorted, name)
      end
      table.sort(sorted)
      for _, name in ipairs(sorted) do
        local key = "LSM:" .. tostring(name)
        if not seen[key] then
          local path = lsm:Fetch("sound", name, true)
          if path then
            table.insert(entries, { key = key, label = tostring(name), value = path })
            seen[key] = true
          end
        end
      end
    end
  end

  return entries
end

function ns.GetAlarmSoundLabel(key)
  local target = key or ns.GetAlarmSound()
  for _, entry in ipairs(ns.GetAvailableSounds()) do
    if not entry.isHeader and entry.key == target then
      return entry.label
    end
  end
  return target
end

function ns.PlayAlarmSound(keyOverride)
  local target = keyOverride or ns.GetAlarmSound()
  if target == "None" then
    return
  end

  local soundValue = nil
  for _, entry in ipairs(ns.GetAvailableSounds()) do
    if not entry.isHeader and entry.key == target then
      soundValue = entry.value
      break
    end
  end

  -- Fallback if saved sound came from an addon that is no longer loaded
  if not soundValue then
    soundValue = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959
  end

  if type(soundValue) == "number" then
    if PlaySound then
      PlaySound(soundValue, "Master")
    end
  elseif type(soundValue) == "string" then
    if PlaySoundFile then
      PlaySoundFile(soundValue, "Master")
    end
  end
end

local function InitSavedVariables()
  DumbListingsDB = DumbListingsDB or {}
  if type(DumbListingsDB.sessionProfit) ~= "number" then
    DumbListingsDB.sessionProfit = 0
  end
  if type(DumbListingsDB.minProfit) ~= "number" or DumbListingsDB.minProfit < 1 then
    DumbListingsDB.minProfit = DEFAULT_MIN_PROFIT
  end
  if type(DumbListingsDB.alarmThreshold) ~= "number" or DumbListingsDB.alarmThreshold < 1 then
    DumbListingsDB.alarmThreshold = DEFAULT_ALARM_THRESHOLD
  end
  if type(DumbListingsDB.autoScanEnabled) ~= "boolean" then
    DumbListingsDB.autoScanEnabled = false
  end
  if type(DumbListingsDB.alarmSound) ~= "string" or DumbListingsDB.alarmSound == "" then
    DumbListingsDB.alarmSound = DEFAULT_ALARM_SOUND
  end
end

local function RegisterAuctionatorTab()
  if ns.tabRegistered then
    return
  end
  if Auctionator and Auctionator.Tabs and Auctionator.Tabs.Register then
    Auctionator.Tabs.Register({
      name = "DumbListings",
      textLabel = "Dumb Listings",
      tabTemplate = "DumbListingsTabFrameTemplate",
      tabHeader = "Dumb Listings",
      tabFrameName = "DumbListingsTabFrame",
      tabOrder = 5,
    })
    ns.tabRegistered = true
  end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == addonName then
      InitSavedVariables()
      RegisterAuctionatorTab()
    elseif arg1 == "Auctionator" then
      RegisterAuctionatorTab()
    end
  elseif event == "PLAYER_LOGIN" then
    RegisterAuctionatorTab()
  elseif event == "AUCTION_HOUSE_CLOSED" then
    if ns.Scanner and ns.Scanner.OnAuctionHouseClosed then
      ns.Scanner:OnAuctionHouseClosed()
    end
    if ns.Buyer and ns.Buyer.OnAuctionHouseClosed then
      ns.Buyer:OnAuctionHouseClosed()
    end
    if ns.Tab and ns.Tab.Refresh then
      ns.Tab:Refresh()
    end
  end
end)
