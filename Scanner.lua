local _, ns = ...

local Scanner = {}
ns.Scanner = Scanner

local GetItemInfoCompat = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemIconByIDCompat = (C_Item and C_Item.GetItemIconByID) or GetItemIconByID
local RequestLoadItemDataByIDCompat = C_Item and C_Item.RequestLoadItemDataByID

local SUBSEARCH_THROTTLE_SECONDS = 0.2
local BROWSE_THROTTLE_SECONDS = 0.1
local RETRY_THROTTLE_SECONDS = 0.5
local SUBSEARCH_TIMEOUT_SECONDS = 3.0
local MAX_ITEM_KEY_RETRIES = 10
local AUTOSCAN_INTERVAL_SECONDS = 120

local state = {
  isScanning = false,
  browseComplete = false,
  minProfit = 1,
  browseProcessedCount = 0,
  browseTotalSeen = 0,
  pendingItemInfo = {},       -- [itemID] = { { itemKey, minPrice, totalQuantity }, ... }
  pendingItemInfoCount = 0,
  subSearchQueue = {},        -- array of itemKey
  subSearchQueuedKeys = {},   -- [serializedKey] = true
  itemKeyRetries = {},        -- [serializedKey] = count
  activeSubSearchKey = nil,
  subSearchTimer = nil,
  subSearchTimeoutTimer = nil,
  browseMoreTimer = nil,
  autoScanTimer = nil,
  afkTimer = nil,
  afkRingTicker = nil,
  lastScanTime = nil,
  deals = {},
  statusText = "Ready. Click Start Scan to search for deals.",
}

local function SerializeItemKey(itemKey)
  if not itemKey then
    return ""
  end
  return string.format(
    "%d:%d:%d:%d",
    itemKey.itemID or 0,
    itemKey.itemLevel or 0,
    itemKey.itemSuffix or 0,
    itemKey.battlePetSpeciesID or 0
  )
end

local function CancelTimers()
  if state.subSearchTimer then
    state.subSearchTimer:Cancel()
    state.subSearchTimer = nil
  end
  if state.subSearchTimeoutTimer then
    state.subSearchTimeoutTimer:Cancel()
    state.subSearchTimeoutTimer = nil
  end
  if state.browseMoreTimer then
    state.browseMoreTimer:Cancel()
    state.browseMoreTimer = nil
  end
end

local function CancelSubSearchTimeout()
  if state.subSearchTimeoutTimer then
    state.subSearchTimeoutTimer:Cancel()
    state.subSearchTimeoutTimer = nil
  end
end

local function NotifyUI()
  if ns.Tab and ns.Tab.Refresh then
    ns.Tab:Refresh()
  end
end

local function UpdateStatus(text)
  state.statusText = text
  NotifyUI()
end

local function CancelAutoScanTimer()
  if state.autoScanTimer then
    state.autoScanTimer:Cancel()
    state.autoScanTimer = nil
  end
end

local function StopAfkRing()
  if state.afkRingTicker then
    state.afkRingTicker:Cancel()
    state.afkRingTicker = nil
  end
end

local function StopAfkAlert()
  if state.afkTimer then
    state.afkTimer:Cancel()
    state.afkTimer = nil
  end
  StopAfkRing()
  if StaticPopup_Hide then
    StaticPopup_Hide("DUMBLISTINGS_AFK_ALERT")
  end
end

local function PlayAfkRingOnce()
  if ns.PlayAlarmSound and ns.GetAfkAlertSound then
    ns.PlayAlarmSound(ns.GetAfkAlertSound())
  else
    local soundID = (SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_2) or 8959
    if PlaySound then
      PlaySound(soundID, "Master")
    end
  end
  if FlashClientIcon then
    FlashClientIcon()
  end
end

local function StartAfkTimer()
  if state.afkTimer then
    state.afkTimer:Cancel()
    state.afkTimer = nil
  end
  if not ns.IsAutoScanEnabled or not ns.IsAutoScanEnabled() then
    return
  end
  if not ns.IsAfkAlertEnabled or not ns.IsAfkAlertEnabled() then
    return
  end
  if not AuctionHouseFrame or not AuctionHouseFrame:IsShown() then
    return
  end
  local delaySeconds = (ns.GetAfkAlertMinutes and ns.GetAfkAlertMinutes() or 27) * 60
  state.afkTimer = C_Timer.NewTimer(delaySeconds, function()
    state.afkTimer = nil
    if not ns.IsAutoScanEnabled or not ns.IsAutoScanEnabled() then
      return
    end
    if not ns.IsAfkAlertEnabled or not ns.IsAfkAlertEnabled() then
      return
    end
    if not StaticPopupDialogs["DUMBLISTINGS_AFK_ALERT"] then
      StaticPopupDialogs["DUMBLISTINGS_AFK_ALERT"] = {
        text = "DumbListings Autoscan is still running.\nClick \"I'm here\" to silence this alert.",
        button1 = "I'm here",
        OnAccept = function()
          Scanner:AcknowledgeAfkAlert()
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = false,
        preferredIndex = 3,
      }
    end
    StaticPopup_Show("DUMBLISTINGS_AFK_ALERT")
    PlayAfkRingOnce()
    StopAfkRing()
    state.afkRingTicker = C_Timer.NewTicker(4, function()
      if not ns.IsAutoScanEnabled or not ns.IsAutoScanEnabled() then
        StopAfkAlert()
        return
      end
      PlayAfkRingOnce()
    end)
  end)
end

function Scanner:AcknowledgeAfkAlert()
  StopAfkRing()
  StartAfkTimer()
end

function Scanner:OnAfkSettingsChanged()
  if not ns.IsAutoScanEnabled or not ns.IsAutoScanEnabled() then
    return
  end
  if ns.IsAfkAlertEnabled and ns.IsAfkAlertEnabled() then
    StartAfkTimer()
  else
    StopAfkAlert()
  end
end

local function CheckAndPlayAlarm()
  if not ns.IsAutoScanEnabled or not ns.IsAutoScanEnabled() then
    return
  end
  local dealThreshold = ns.GetAlarmThreshold and ns.GetAlarmThreshold() or 100
  local insaneThreshold = ns.GetInsaneThreshold and ns.GetInsaneThreshold() or 1000
  local maxProfit = 0
  for _, deal in ipairs(state.deals) do
    local p = deal.totalProfit or 0
    if p > maxProfit then
      maxProfit = p
    end
  end

  local soundToPlay = nil
  if maxProfit >= insaneThreshold then
    soundToPlay = ns.GetInsaneSound and ns.GetInsaneSound() or nil
  elseif maxProfit >= dealThreshold then
    soundToPlay = ns.GetAlarmSound and ns.GetAlarmSound() or nil
  end

  if soundToPlay then
    if ns.PlayAlarmSound then
      ns.PlayAlarmSound(soundToPlay)
    else
      local soundID = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959
      if PlaySound then
        PlaySound(soundID, "Master")
      end
    end
    if FlashClientIcon then
      FlashClientIcon()
    end
  end
end

local function ScheduleAutoScan()
  CancelAutoScanTimer()
  if not ns.IsAutoScanEnabled or not ns.IsAutoScanEnabled() then
    return
  end
  if not AuctionHouseFrame or not AuctionHouseFrame:IsShown() then
    return
  end
  state.autoScanTimer = C_Timer.NewTimer(AUTOSCAN_INTERVAL_SECONDS, function()
    state.autoScanTimer = nil
    if ns.IsAutoScanEnabled and ns.IsAutoScanEnabled() and AuctionHouseFrame and AuctionHouseFrame:IsShown() and not state.isScanning then
      Scanner:Start(ns.GetMinProfit())
    end
  end)
end

local function FinishScan()
  state.isScanning = false
  state.lastScanTime = GetTime()
  CheckAndPlayAlarm()
  ScheduleAutoScan()
  local suffix = (ns.IsAutoScanEnabled and ns.IsAutoScanEnabled()) and " [Autoscan: 2m]" or ""
  UpdateStatus(string.format("Scan complete. (%d deals found)%s", #state.deals, suffix))
end

local function SortDeals()
  table.sort(state.deals, function(a, b)
    if a.totalProfit ~= b.totalProfit then
      return a.totalProfit > b.totalProfit
    end
    return (a.itemID or 0) < (b.itemID or 0)
  end)
end

local function EnqueueSubSearch(itemKey)
  if not state.isScanning or not itemKey or not itemKey.itemID then
    return
  end
  local keyStr = SerializeItemKey(itemKey)
  if state.subSearchQueuedKeys[keyStr] then
    return
  end
  state.subSearchQueuedKeys[keyStr] = true
  table.insert(state.subSearchQueue, itemKey)
end

local function EvaluateBrowseEntry(itemKey, minPrice, totalQuantity)
  if not itemKey or not itemKey.itemID then
    return
  end
  if ns.IsItemIgnored and ns.IsItemIgnored(itemKey.itemID) then
    return
  end
  if not minPrice or minPrice <= 0 then
    return
  end

  local itemID = itemKey.itemID
  local itemName, _, _, _, _, _, _, _, _, _, sellPrice = GetItemInfoCompat(itemID)

  if not itemName then
    if not state.pendingItemInfo[itemID] then
      state.pendingItemInfo[itemID] = {}
    end
    table.insert(state.pendingItemInfo[itemID], {
      itemKey = itemKey,
      minPrice = minPrice,
      totalQuantity = totalQuantity,
    })
    state.pendingItemInfoCount = state.pendingItemInfoCount + 1
    if RequestLoadItemDataByIDCompat then
      RequestLoadItemDataByIDCompat(itemID)
    end
    return
  end

  if sellPrice and sellPrice > 0 and (sellPrice - minPrice) >= state.minProfit then
    EnqueueSubSearch(itemKey)
  end
end

local function ScheduleNextSubSearch(delay, force)
  if not state.isScanning then
    return
  end
  if state.subSearchTimer then
    if not force then
      return
    end
    state.subSearchTimer:Cancel()
    state.subSearchTimer = nil
  end
  state.subSearchTimer = C_Timer.NewTimer(delay or SUBSEARCH_THROTTLE_SECONDS, function()
    state.subSearchTimer = nil
    Scanner:ProcessNextSubSearch()
  end)
end

function Scanner:ProcessNextSubSearch()
  if not state.isScanning then
    return
  end
  if state.activeSubSearchKey then
    return
  end

  local nextKey = table.remove(state.subSearchQueue, 1)
  if not nextKey then
    if state.browseComplete and state.pendingItemInfoCount <= 0 then
      FinishScan()
    else
      UpdateStatus(string.format(
        "Scanning browse results... (%d queued, %d deals found)",
        #state.subSearchQueue,
        #state.deals
      ))
    end
    return
  end

  -- Blizzard's SendSearchQuery silently ignores requests if GetItemKeyInfo isn't cached yet
  if C_AuctionHouse.GetItemKeyInfo and not C_AuctionHouse.GetItemKeyInfo(nextKey) then
    local keyStr = SerializeItemKey(nextKey)
    local retries = (state.itemKeyRetries[keyStr] or 0) + 1
    state.itemKeyRetries[keyStr] = retries
    if retries <= MAX_ITEM_KEY_RETRIES then
      table.insert(state.subSearchQueue, nextKey)
      ScheduleNextSubSearch(0.15, true)
    else
      ScheduleNextSubSearch(0.05, true)
    end
    return
  end

  -- Respect AH throttle if currently throttled
  if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
    table.insert(state.subSearchQueue, 1, nextKey)
    ScheduleNextSubSearch(RETRY_THROTTLE_SECONDS, true)
    return
  end

  state.activeSubSearchKey = nextKey
  UpdateStatus(string.format(
    "Checking item %d... (%d remaining, %d deals found)",
    nextKey.itemID,
    #state.subSearchQueue,
    #state.deals
  ))

  CancelSubSearchTimeout()
  state.subSearchTimeoutTimer = C_Timer.NewTimer(SUBSEARCH_TIMEOUT_SECONDS, function()
    state.subSearchTimeoutTimer = nil
    if state.isScanning and state.activeSubSearchKey == nextKey then
      state.activeSubSearchKey = nil
      ScheduleNextSubSearch(SUBSEARCH_THROTTLE_SECONDS, true)
    end
  end)

  ns.lastQueriedItemID = nextKey.itemID
  C_AuctionHouse.SendSearchQuery(nextKey, {}, false)
end

local function RequestMoreBrowseIfNeeded()
  if not state.isScanning then
    return
  end

  if C_AuctionHouse.HasFullBrowseResults() then
    state.browseComplete = true
    if #state.subSearchQueue > 0 then
      UpdateStatus(string.format(
        "Browse complete. Checking %d candidate items... (%d deals found)",
        #state.subSearchQueue,
        #state.deals
      ))
      ScheduleNextSubSearch(SUBSEARCH_THROTTLE_SECONDS, false)
    elseif state.pendingItemInfoCount > 0 then
      UpdateStatus(string.format(
        "Waiting for %d uncached items... (%d deals found)",
        state.pendingItemInfoCount,
        #state.deals
      ))
    else
      FinishScan()
    end
    return
  end

  UpdateStatus(string.format(
    "Scanning browse results... (%d items checked, %d queued, %d deals found)",
    state.browseTotalSeen,
    #state.subSearchQueue,
    #state.deals
  ))

  if state.browseMoreTimer then
    return
  end
  state.browseMoreTimer = C_Timer.NewTimer(BROWSE_THROTTLE_SECONDS, function()
    state.browseMoreTimer = nil
    if state.isScanning and not C_AuctionHouse.HasFullBrowseResults() then
      C_AuctionHouse.RequestMoreBrowseResults()
    end
  end)
end

local function ProcessBrowseResultsList(results, startIndex)
  if not state.isScanning or type(results) ~= "table" then
    return
  end
  for i = startIndex, #results do
    local entry = results[i]
    if entry and entry.itemKey then
      state.browseTotalSeen = state.browseTotalSeen + 1
      EvaluateBrowseEntry(entry.itemKey, entry.minPrice, entry.totalQuantity)
    end
  end
  state.browseProcessedCount = #results
end

local function HandleItemSearchResults(updatedItemKey)
  if not state.isScanning or not updatedItemKey then
    return
  end
  if state.activeSubSearchKey and updatedItemKey.itemID ~= state.activeSubSearchKey.itemID then
    return
  end

  if C_AuctionHouse.HasSearchResults and not C_AuctionHouse.HasSearchResults(updatedItemKey) then
    return
  end

  CancelSubSearchTimeout()

  local numResults = C_AuctionHouse.GetNumItemSearchResults(updatedItemKey) or 0
  local addedAny = false
  local grouped = {}
  local groupOrder = {}

  local targetKeyStr = SerializeItemKey(updatedItemKey)
  for i = #state.deals, 1, -1 do
    local d = state.deals[i]
    if not d.isCommodity and SerializeItemKey(d.itemKey) == targetKeyStr then
      table.remove(state.deals, i)
    end
  end

  for i = 1, numResults do
    local info = C_AuctionHouse.GetItemSearchResultInfo(updatedItemKey, i)
    if info and not info.containsOwnerItem and info.buyoutAmount and info.buyoutAmount > 0 then
      local quantity = info.quantity or 1
      if quantity < 1 then
        quantity = 1
      end
      local unitBuyout = info.buyoutAmount
      local lookupTarget = info.itemLink or updatedItemKey.itemID
      local itemName, itemLink, _, _, _, _, _, _, _, itemTexture, sellPrice = GetItemInfoCompat(lookupTarget)

      if not sellPrice or sellPrice <= 0 then
        local baseName, baseLink, _, _, _, _, _, _, _, baseTexture, baseSell = GetItemInfoCompat(updatedItemKey.itemID)
        itemName = itemName or baseName
        itemLink = itemLink or baseLink
        itemTexture = itemTexture or baseTexture
        sellPrice = baseSell
      end

      if sellPrice and sellPrice > 0 and unitBuyout < sellPrice then
        local resolvedLink = info.itemLink or itemLink
        local resolvedName = itemName or ("Item #" .. tostring(updatedItemKey.itemID))
        local groupKey = tostring(resolvedLink or resolvedName) .. ":" .. tostring(unitBuyout) .. ":" .. tostring(sellPrice)
        local existing = grouped[groupKey]
        if existing then
          existing.quantity = existing.quantity + quantity
          existing.totalBuyout = existing.totalBuyout + (unitBuyout * quantity)
          existing.totalProfit = existing.totalProfit + ((sellPrice - unitBuyout) * quantity)
        else
          local entry = {
            isCommodity = false,
            auctionID = info.auctionID,
            itemID = updatedItemKey.itemID,
            itemKey = updatedItemKey,
            itemLink = resolvedLink,
            itemName = resolvedName,
            icon = itemTexture or (GetItemIconByIDCompat and GetItemIconByIDCompat(updatedItemKey.itemID)),
            quantity = quantity,
            unitBuyout = unitBuyout,
            totalBuyout = unitBuyout * quantity,
            unitVendor = sellPrice,
            totalProfit = (sellPrice - unitBuyout) * quantity,
          }
          grouped[groupKey] = entry
          table.insert(groupOrder, entry)
        end
      end
    end
  end

  for _, entry in ipairs(groupOrder) do
    if entry.totalProfit >= state.minProfit then
      table.insert(state.deals, entry)
      addedAny = true
    end
  end

  if addedAny then
    SortDeals()
  end

  state.activeSubSearchKey = nil
  NotifyUI()
  ScheduleNextSubSearch(SUBSEARCH_THROTTLE_SECONDS, true)
end

local function HandleCommoditySearchResults(itemID)
  if not state.isScanning or not itemID then
    return
  end
  if state.activeSubSearchKey and itemID ~= state.activeSubSearchKey.itemID then
    return
  end

  if C_AuctionHouse.HasFullCommoditySearchResults and not C_AuctionHouse.HasFullCommoditySearchResults(itemID) then
    local qty = C_AuctionHouse.GetCommoditySearchResultsQuantity and C_AuctionHouse.GetCommoditySearchResultsQuantity(itemID) or 0
    if qty == 0 then
      return
    end
  end

  CancelSubSearchTimeout()

  local numResults = C_AuctionHouse.GetNumCommoditySearchResults(itemID) or 0
  local itemName, itemLink, _, _, _, _, _, _, _, itemTexture, sellPrice = GetItemInfoCompat(itemID)
  local addedAny = false

  if sellPrice and sellPrice > 0 then
    local totalQty = 0
    local totalBuyout = 0

    for i = 1, numResults do
      local info = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
      if info and info.unitPrice and info.unitPrice > 0 then
        local availableQty = (info.quantity or 0) - (info.numOwnerItems or 0)
        if availableQty > 0 and info.unitPrice < sellPrice then
          totalQty = totalQty + availableQty
          totalBuyout = totalBuyout + (info.unitPrice * availableQty)
        end
      end
    end

    if totalQty > 0 then
      local totalProfit = (sellPrice * totalQty) - totalBuyout
      if totalProfit >= state.minProfit then
        -- Remove any previous row for this commodity itemID to avoid duplicates
        for i = #state.deals, 1, -1 do
          if state.deals[i].isCommodity and state.deals[i].itemID == itemID then
            table.remove(state.deals, i)
          end
        end

        table.insert(state.deals, {
          isCommodity = true,
          itemID = itemID,
          itemKey = state.activeSubSearchKey,
          itemLink = itemLink,
          itemName = itemName or ("Item #" .. tostring(itemID)),
          icon = itemTexture or (GetItemIconByIDCompat and GetItemIconByIDCompat(itemID)),
          quantity = totalQty,
          unitBuyout = math.floor(totalBuyout / totalQty),
          totalBuyout = totalBuyout,
          unitVendor = sellPrice,
          totalProfit = totalProfit,
        })
        addedAny = true
      end
    end
  end

  if addedAny then
    SortDeals()
  end

  state.activeSubSearchKey = nil
  NotifyUI()
  ScheduleNextSubSearch(SUBSEARCH_THROTTLE_SECONDS, true)
end

function Scanner:Start(minProfit)
  if not AuctionHouseFrame or not AuctionHouseFrame:IsShown() then
    UpdateStatus("Open the Auction House before scanning.")
    return
  end

  CancelTimers()
  CancelAutoScanTimer()

  state.isScanning = true
  state.browseComplete = false
  state.minProfit = math.max(1, math.floor(tonumber(minProfit) or 1))
  state.browseProcessedCount = 0
  state.browseTotalSeen = 0
  state.pendingItemInfo = {}
  state.pendingItemInfoCount = 0
  state.subSearchQueue = {}
  state.subSearchQueuedKeys = {}
  state.itemKeyRetries = {}
  state.activeSubSearchKey = nil
  state.deals = {}

  UpdateStatus("Scanning browse results... (0 deals found)")
  C_AuctionHouse.SendBrowseQuery({
    searchString = "",
    sorts = {},
    filters = {},
  })
end

function Scanner:RescanResults(minProfit)
  if not AuctionHouseFrame or not AuctionHouseFrame:IsShown() then
    UpdateStatus("Open the Auction House before scanning.")
    return
  end

  if #state.deals == 0 then
    UpdateStatus("No results to rescan.")
    return
  end

  CancelTimers()

  local uniqueKeys = {}
  local seenKeys = {}
  for _, deal in ipairs(state.deals) do
    local key = deal.itemKey
    if not key and deal.itemID then
      key = C_AuctionHouse.MakeItemKey(deal.itemID)
    end
    if key and key.itemID and not (ns.IsItemIgnored and ns.IsItemIgnored(key.itemID)) then
      local keyStr = SerializeItemKey(key)
      if not seenKeys[keyStr] then
        seenKeys[keyStr] = true
        table.insert(uniqueKeys, key)
      end
    end
  end

  if #uniqueKeys == 0 then
    UpdateStatus("No results to rescan.")
    return
  end

  state.isScanning = true
  state.browseComplete = true
  state.minProfit = math.max(1, math.floor(tonumber(minProfit) or 1))
  state.browseProcessedCount = 0
  state.browseTotalSeen = 0
  state.pendingItemInfo = {}
  state.pendingItemInfoCount = 0
  state.subSearchQueue = uniqueKeys
  state.subSearchQueuedKeys = seenKeys
  state.itemKeyRetries = {}
  state.activeSubSearchKey = nil
  state.deals = {}

  UpdateStatus(string.format("Rescanning %d items... (0 deals found)", #state.subSearchQueue))
  ScheduleNextSubSearch(0.05, true)
end

function Scanner:SetAutoScan(enabled)
  if ns.SetAutoScanEnabled then
    ns.SetAutoScanEnabled(enabled)
  end
  if ns.ApplyChannelMutes then
    ns.ApplyChannelMutes(enabled and ns.IsMuteOtherChannelsEnabled and ns.IsMuteOtherChannelsEnabled())
  end
  if enabled then
    StartAfkTimer()
    if AuctionHouseFrame and AuctionHouseFrame:IsShown() then
      if not state.isScanning then
        self:Start(ns.GetMinProfit())
      else
        NotifyUI()
      end
    end
  else
    CancelAutoScanTimer()
    StopAfkAlert()
    if not state.isScanning then
      UpdateStatus("Autoscan disabled.")
    else
      NotifyUI()
    end
  end
end

function Scanner:Stop()
  CancelTimers()
  CancelAutoScanTimer()
  StopAfkAlert()
  if ns.SetAutoScanEnabled then
    ns.SetAutoScanEnabled(false)
  end
  if ns.RestoreChannelMutes then
    ns.RestoreChannelMutes()
  end
  if not state.isScanning then
    NotifyUI()
    return
  end
  state.isScanning = false
  state.activeSubSearchKey = nil
  UpdateStatus(string.format("Scan stopped. (%d deals found)", #state.deals))
end

function Scanner:ClearResults()
  if state.isScanning then
    self:Stop()
  end
  state.deals = {}
  UpdateStatus("Results cleared.")
end

function Scanner:OnAuctionHouseClosed()
  CancelTimers()
  CancelAutoScanTimer()
  StopAfkAlert()
  if ns.RestoreChannelMutes then
    ns.RestoreChannelMutes()
  end
  state.isScanning = false
  state.browseComplete = false
  state.activeSubSearchKey = nil
  state.subSearchQueue = {}
  state.subSearchQueuedKeys = {}
  state.itemKeyRetries = {}
  state.pendingItemInfo = {}
  state.pendingItemInfoCount = 0
  state.statusText = "Auction House closed."
end

function Scanner:IsScanning()
  return state.isScanning
end

function Scanner:GetDeals()
  return state.deals
end

function Scanner:GetStatusText()
  return state.statusText
end

function Scanner:GetLastScanTime()
  return state.lastScanTime
end

function Scanner:SetStatusText(text)
  state.statusText = text
end

function Scanner:GetTotalPotentialProfit()
  local total = 0
  for _, deal in ipairs(state.deals) do
    total = total + (deal.totalProfit or 0)
  end
  return total
end

function Scanner:RemoveDeal(targetDeal)
  for i, deal in ipairs(state.deals) do
    if deal == targetDeal then
      table.remove(state.deals, i)
      return true
    end
  end
  return false
end

function Scanner:IgnoreDeal(targetDeal)
  if not targetDeal or not targetDeal.itemID then
    return
  end
  if ns.IgnoreItemForTwoHours then
    ns.IgnoreItemForTwoHours(targetDeal.itemID)
  end
  for i = #state.deals, 1, -1 do
    if state.deals[i].itemID == targetDeal.itemID then
      table.remove(state.deals, i)
    end
  end
  UpdateStatus(string.format("Ignored %s for 2 hours.", targetDeal.itemName or ("Item #" .. tostring(targetDeal.itemID))))
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
eventFrame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
eventFrame:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED")
eventFrame:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
eventFrame:RegisterEvent("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
eventFrame:RegisterEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
    if not state.isScanning then
      return
    end
    state.browseProcessedCount = 0
    local results = C_AuctionHouse.GetBrowseResults()
    ProcessBrowseResultsList(results, 1)
    RequestMoreBrowseIfNeeded()

  elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
    if not state.isScanning then
      return
    end
    if type(arg1) == "table" then
      for _, entry in ipairs(arg1) do
        if entry and entry.itemKey then
          state.browseTotalSeen = state.browseTotalSeen + 1
          EvaluateBrowseEntry(entry.itemKey, entry.minPrice, entry.totalQuantity)
        end
      end
      state.browseProcessedCount = state.browseProcessedCount + #arg1
    else
      local results = C_AuctionHouse.GetBrowseResults()
      ProcessBrowseResultsList(results, state.browseProcessedCount + 1)
    end
    RequestMoreBrowseIfNeeded()

  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if not state.isScanning then
      return
    end
    local itemID, success = arg1, arg2
    local pendingList = state.pendingItemInfo[itemID]
    if not pendingList then
      return
    end

    state.pendingItemInfoCount = math.max(0, state.pendingItemInfoCount - #pendingList)
    state.pendingItemInfo[itemID] = nil

    if success then
      local _, _, _, _, _, _, _, _, _, _, sellPrice = GetItemInfoCompat(itemID)
      if sellPrice and sellPrice > 0 then
        for _, pending in ipairs(pendingList) do
          if (sellPrice - pending.minPrice) >= state.minProfit then
            EnqueueSubSearch(pending.itemKey)
          end
        end
      end
    end

    if state.browseComplete and not state.activeSubSearchKey then
      if #state.subSearchQueue > 0 then
        ScheduleNextSubSearch(SUBSEARCH_THROTTLE_SECONDS, false)
      elseif state.pendingItemInfoCount <= 0 then
        FinishScan()
      end
    end

  elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
    HandleItemSearchResults(arg1)

  elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    HandleCommoditySearchResults(arg1)

  elseif event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
    if state.isScanning and state.activeSubSearchKey then
      CancelSubSearchTimeout()
      table.insert(state.subSearchQueue, 1, state.activeSubSearchKey)
      state.activeSubSearchKey = nil
      ScheduleNextSubSearch(RETRY_THROTTLE_SECONDS, true)
    end

  elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
    if state.isScanning and state.browseComplete and not state.activeSubSearchKey and #state.subSearchQueue > 0 then
      ScheduleNextSubSearch(0.05, false)
    end
  end
end)
