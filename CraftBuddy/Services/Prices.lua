-- Item values (docs/24-FEATURE-PROFESSIONS.md §Değer, ADR-041, ADR-060): the auction price Auctionator knows,
-- else the vendor price. Auctionator is a soft integration (docs/12 §3): only its public API is read, after
-- checking it exists, and the player can switch it off in Settings → Compatibility.
--
--   Prices:Value(itemID, "auction" | "vendor") -> copper, from ("auction" | "vendor"), or nil
--   Prices:ContainerValue(itemID, source)      -> copper, or nil: what a fishing container holds on average
--   Prices:HasAuction()                        -> Auctionator is there and on
--   Prices:Guide(itemID, mode)                 -> copper, estimated: what a reagent costs in the skill-up guides
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local type, tonumber, ipairs, time = type, tonumber, ipairs, time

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

-- What a container caught while fishing holds on average (Data/Containers.lua, user request 2026-11-21: trunks showed
-- no value): its money and every content at its vendor price, the contents worth most at today's price instead
-- (Value with the same source). Pure: c = the container's data row, valueOf(itemID) -> copper | nil. -> copper
function Prices.ContainerEstimate(c, valueOf)
  local total = c[2] or 0
  local top = c[3] or {}
  for i = 1, #top - 2, 3 do
    local item, n, sell = top[i], top[i + 1], top[i + 2]
    local now = valueOf(item)
    if type(now) == "number" and now > 0 then total = total + n * (now - sell) end
  end
  return math.floor(total + 0.5)
end

function Prices:ContainerValue(itemID, source)
  local c = ns.Data.Containers and ns.Data.Containers[itemID]
  if not c then return nil end
  local value = Prices.ContainerEstimate(c, function(id) return (self:Value(id, source)) end)
  return value > 0 and value or nil
end

---------------------------------------------------------------------------
-- What a reagent costs and what a product brings (docs/26 §10.3, §12.3, C2-2)
---------------------------------------------------------------------------

Prices.AH_CUT = 0.05 -- the auction house keeps 5 % of a sale
Prices.GATHER_SUBCLASSES = { [5] = true, [6] = true, [7] = true, [9] = true } -- trade goods: cloth, leather, metal & stone, herb
local OWNER = "Services.Prices"
local users, learning = {}, false

-- The vendor price of an item sold without a stock limit: copper, "seen" (read at a vendor) or "list"
-- (Data/VendorPrices), or nil when no vendor sells it.
function Prices:VendorBuy(itemID)
  local seen = ns.DB:IsReady() and (ns.DB:Get("vendorPrices") or {})[itemID]
  if type(seen) == "table" and type(seen.price) == "number" then return seen.price, "seen" end
  local list = ns.Data.VendorPrices and ns.Data.VendorPrices[itemID]
  if list then return list, "list" end
  return nil
end

-- The cheapest source among the known ones (pure): vendorPrice and auctionPrice in copper or nil.
-- -> copper, "vendor" | "auction" | nil
function Prices.Cheapest(vendorPrice, auctionPrice)
  local v = type(vendorPrice) == "number" and vendorPrice > 0 and vendorPrice or nil
  local a = type(auctionPrice) == "number" and auctionPrice > 0 and auctionPrice or nil
  if v and (not a or v <= a) then return v, "vendor" end
  if a then return a, "auction" end
  return nil
end

-- Whether an item is something players gather (cloth, leather, ore and stone, herbs).
function Prices.IsGathered(itemID)
  local classID, subClassID = Compat.GetItemClass(itemID)
  return classID == 7 and Prices.GATHER_SUBCLASSES[subClassID] == true
end

-- What a reagent costs: mode "cheapest" (vendor or auction, the lower), "gather" (what players gather costs
-- nothing but time, the rest the cheapest). -> copper, source ("vendor", "auction", "gather"), or nil.
function Prices:Cost(itemID, mode)
  if mode == "gather" and Prices.IsGathered(itemID) then return 0, "gather" end
  return Prices.Cheapest((self:VendorBuy(itemID)), self:Auction(itemID))
end

-- What a reagent costs in the skill-up guides (the profession page and the trade window panel, ADR-086): Cost, else
-- an estimate, ESTIMATE times what a vendor pays for it, else FALLBACK (the item is not in the client's cache yet).
-- -> copper, estimated (true when it is a guess).
Prices.ESTIMATE = 4
Prices.FALLBACK = 100
function Prices:Guide(itemID, mode)
  local price = self:Cost(itemID, mode)
  if price then return price, false end
  local sell = Compat.GetItemSellPrice(itemID)
  if type(sell) == "number" and sell > 0 then return sell * Prices.ESTIMATE, true end
  return Prices.FALLBACK, true
end

-- What one product brings back for sure: the vendor's price; with useAuction, the auction price after the cut
-- when that is more. -> copper, "vendor" | "auction", or nil.
function Prices:Sale(itemID, useAuction)
  local vendor = Compat.GetItemSellPrice(itemID)
  vendor = type(vendor) == "number" and vendor > 0 and vendor or nil
  if useAuction then
    local a = self:Auction(itemID)
    if a and a * (1 - Prices.AH_CUT) > (vendor or 0) then return math.floor(a * (1 - Prices.AH_CUT)), "auction" end
  end
  if vendor then return vendor, "vendor" end
  return nil
end

-- Reads an open vendor: what it sells without a stock limit, at the price it asks this character.
function Prices:LearnVendor()
  local seen = ns.DB:Get("vendorPrices")
  if type(seen) ~= "table" then return 0 end
  local n, now = 0, time()
  for _, item in ipairs(Compat.GetMerchantItems()) do
    if item.available == -1 and item.price > 0 then
      seen[item.itemID] = { price = math.floor(item.price / math.max(1, item.stack or 1) + 0.5), seen = now }
      n = n + 1
    end
  end
  return n
end

-- A feature that counts costs asks for vendors to be read while it is on.
function Prices:Use(owner)
  users[owner] = true
  if not learning then
    learning = true
    ns.Events:On("MERCHANT_SHOW", function() Prices:LearnVendor() end, OWNER)
  end
end

function Prices:Release(owner)
  users[owner] = nil
  if learning and next(users) == nil then
    learning = false
    ns.Events:OffAll(OWNER)
  end
end

ns.Integrations:Register({
  id = "auctionator",
  labelKey = "COMPAT_AUCTIONATOR",
  addon = "Auctionator",
  detect = function() return Compat.IsAddOnLoaded("Auctionator") and auctionatorApi() ~= nil end,
  enable = function() auction = true end,
  disable = function() auction = false end,
})
