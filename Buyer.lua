local _, ns = ...

local Buyer = {}
ns.Buyer = Buyer

local activeOpenedDeal = nil
local moneyBeforeOpen = nil

local function NotifyUI()
  if ns.Tab and ns.Tab.Refresh then
    ns.Tab:Refresh()
  end
end

local function SetStatus(text)
  if ns.Scanner and ns.Scanner.SetStatusText then
    ns.Scanner:SetStatusText(text)
  end
  NotifyUI()
end

local function CompleteOpenedDeal(deal)
  if not deal then
    return
  end
  activeOpenedDeal = nil
  moneyBeforeOpen = nil
  ns.AddSessionProfit(deal.totalProfit)
  ns.Scanner:RemoveDeal(deal)
  SetStatus(string.format("Purchased %s!", deal.itemName or "item"))
end

function Buyer:OnOpenClick(deal)
  if not deal then
    return
  end

  if ns.Scanner and ns.Scanner:IsScanning() then
    ns.Scanner:Stop()
  end

  activeOpenedDeal = deal
  moneyBeforeOpen = GetMoney()

  local searchName = deal.itemName
  if not searchName or searchName == "" then
    searchName = tostring(deal.itemID or "")
  end

  -- Switch to Blizzard's Buy tab
  if AuctionHouseFrame then
    if AuctionHouseFrameDisplayMode and AuctionHouseFrameDisplayMode.Buy and AuctionHouseFrame.SetDisplayMode then
      AuctionHouseFrame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
    elseif AuctionHouseFrame.Tabs and AuctionHouseFrame.Tabs[1] then
      AuctionHouseFrame.Tabs[1]:Click()
    end

    -- Populate search box and trigger search for the specific item name
    if AuctionHouseFrame.SearchBar then
      if AuctionHouseFrame.SearchBar.SearchBox then
        AuctionHouseFrame.SearchBar.SearchBox:SetText(searchName)
      end
      if AuctionHouseFrame.SearchBar.StartSearch then
        AuctionHouseFrame.SearchBar:StartSearch()
      elseif AuctionHouseFrame.SearchBar.SearchButton then
        AuctionHouseFrame.SearchBar.SearchButton:Click()
      else
        C_AuctionHouse.SendBrowseQuery({ searchString = searchName, sorts = {}, filters = {} })
      end
    else
      C_AuctionHouse.SendBrowseQuery({ searchString = searchName, sorts = {}, filters = {} })
    end
  end

  SetStatus(string.format("Opened Buy tab for %s.", searchName))
end

-- Keep OnBuyoutClick as an alias for compatibility
function Buyer:OnBuyoutClick(deal)
  self:OnOpenClick(deal)
end

function Buyer:OnAuctionHouseClosed()
  activeOpenedDeal = nil
  moneyBeforeOpen = nil
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("AUCTION_HOUSE_PURCHASE_COMPLETED")
eventFrame:RegisterEvent("COMMODITY_PURCHASE_SUCCEEDED")
eventFrame:RegisterEvent("PLAYER_MONEY")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
  if not activeOpenedDeal then
    return
  end

  if event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
    local auctionID = arg1
    if not activeOpenedDeal.isCommodity and (not auctionID or activeOpenedDeal.auctionID == auctionID) then
      CompleteOpenedDeal(activeOpenedDeal)
    end

  elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
    if activeOpenedDeal.isCommodity then
      CompleteOpenedDeal(activeOpenedDeal)
    end

  elseif event == "PLAYER_MONEY" then
    local currentMoney = GetMoney()
    if moneyBeforeOpen and currentMoney < moneyBeforeOpen then
      local spent = moneyBeforeOpen - currentMoney
      if spent >= (activeOpenedDeal.unitBuyout or 1) then
        CompleteOpenedDeal(activeOpenedDeal)
      else
        moneyBeforeOpen = currentMoney
      end
    end
  end
end)
