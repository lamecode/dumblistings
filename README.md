# DumbListings

A World of Warcraft addon that adds a **Dumb Listings** tab inside **Auctionator**'s Auction House UI to scan for auctions and commodities priced below their NPC vendor sell value.

Supports both **WoW: Forever (1.60.1 / Interface 16001)** and **WoW Retail (12.1.7 / Interface 120107)** using the modern `C_AuctionHouse` API.

## Features

- **Native Auctionator Tab:** Integrates directly into Auctionator's Auction House tab bar.
- **Two-Phase `C_AuctionHouse` Scanner:**
  - Runs a full browse scan and filters items against their vendor sell price (`C_Item.GetItemInfo`), queuing uncached items for `GET_ITEM_INFO_RECEIVED`.
  - Sequentially sub-searches candidate items (`SendSearchQuery`) for exact listings/commodity buckets, aggregating profitable commodity quantities per item and sorting deals by highest total profit.
- **Rescan Results:** Quickly re-checks only the items currently in your results list without rescanning the entire Auction House.
- **Safe Buy Flow:** Clicking **Open** switches to the Auction House **Buy** tab and searches for the item so you can purchase it directly. Automatically removes the row and tracks **Session Profit** (`DumbListingsDB.sessionProfit`) once purchased.

## Requirements

- [Auctionator](https://www.curseforge.com/wow/addons/auctionator)

## Installation

1. Download or clone this repository into a folder named `DumbListings` inside your WoW `AddOns` directory:
   - **WoW: Forever (1.60.1):** `<WoW>/_forever_/Interface/AddOns/DumbListings/`
   - **WoW Retail (12.1.7):** `<WoW>/_retail_/Interface/AddOns/DumbListings/`
2. Ensure both **Auctionator** and **DumbListings** are enabled on the character select **AddOns** menu.
3. Open the Auction House in-game and select the **Dumb Listings** tab.
