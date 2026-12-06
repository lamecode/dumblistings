local addonName, ns = ...
DumbListings = ns

ns.addonName = addonName
ns.tabRegistered = false

local DEFAULT_MIN_PROFIT = 1
local DEFAULT_ALARM_THRESHOLD = 100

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
