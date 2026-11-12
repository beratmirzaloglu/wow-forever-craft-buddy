-- Item values (docs/24-FEATURE-PROFESSIONS.md §Değer, ADR-041, ADR-060): the auction price Auctionator knows,
-- else the vendor price. Auctionator is a soft integration (docs/12 §3): only its public API is read, after
-- checking it exists, and the player can switch it off in Settings → Compatibility.
--
--   Prices:Value(itemID, "auction" | "vendor") -> copper, from ("auction" | "vendor"), or nil
--   Prices:HasAuction()                        -> Auctionator is there and on
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local type, tonumber = type, tonumber

local Prices = {}
ns.Services.Prices = Prices

Prices.CALLER = "CraftBuddy" -- the callerID Auctionator's API asks for

local auction = false -- the integration is active

local function auctionatorApi()
  local api = type(Auctionator) == "table" and type(Auctionator.API) == "table" and Auctionator.API.v1
  if type(api) == "table" and type(api.GetAuctionPriceByItemID) == "function" then return api end
  return nil
end

-- Which price to use, from the setting and what is known (pure; tests/prices_spec.lua):
-- "auction" takes the auction price when there is one, else the vendor price; "vendor" always the
-- vendor price. -> copper, from; nil when neither is known.
function Prices.Pick(source, auctionPrice, vendorPrice)
  if source ~= "vendor" and type(auctionPrice) == "number" and auctionPrice > 0 then return auctionPrice, "auction" end
  if type(vendorPrice) == "number" and vendorPrice > 0 then return vendorPrice, "vendor" end
  return nil
end

local function auctionatorOn()
  return auction and auctionatorApi() ~= nil
end

function Prices:HasAuction()
  return auctionatorOn()
end

-- The auction price Auctionator last scanned, or nil.
function Prices:Auction(itemID)
  if not auctionatorOn() then return nil end
  local ok, price = Util.SafeCallAs("integration:auctionator:price", auctionatorApi().GetAuctionPriceByItemID, Prices.CALLER, itemID)
  price = ok and tonumber(price) or nil
  if price and Compat.IsSecret(price) then return nil end
  return price
end

function Prices:Value(itemID, source)
  local auctionPrice = source ~= "vendor" and self:Auction(itemID) or nil
  return Prices.Pick(source, auctionPrice, Compat.GetItemSellPrice(itemID))
end

ns.Integrations:Register({
  id = "auctionator",
  labelKey = "COMPAT_AUCTIONATOR",
  addon = "Auctionator",
  detect = function() return Compat.IsAddOnLoaded("Auctionator") and auctionatorApi() ~= nil end,
  enable = function() auction = true end,
  disable = function() auction = false end,
})
