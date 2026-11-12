-- Reagents trade-goods vendors sell without a stock limit (docs/26 §10.3, C2-2), with their usual price in
-- copper. These are starting values: a vendor the player opens teaches the real price (reputation discounts
-- included) and that one wins (Services/Prices, CraftBuddyDB.vendorPrices). A price from this list shows "≈".
local ADDON_NAME, ns = ...

ns.Data.VendorPrices = {
  -- thread
  [2320] = 10, [2321] = 100, [4291] = 500, [8343] = 2000, [14341] = 5000,
  -- dyes and bleach
  [2324] = 25, [2604] = 50, [6260] = 50, [2605] = 100, [4340] = 350, [4341] = 500, [6261] = 1000,
  [2325] = 1000, [4342] = 2500, [10290] = 2500,
  -- alchemy vials
  [3371] = 4, [3372] = 40, [8925] = 500, [18256] = 20000,
  -- cooking
  [2678] = 10, [2692] = 40, [3713] = 160, [159] = 25, [1179] = 125, [2596] = 120,
  -- blacksmithing, engineering, leatherworking
  [2880] = 100, [3466] = 2000, [3857] = 500, [4289] = 50, [4399] = 200, [4400] = 2000, [4470] = 38,
  -- poisons and enchanting
  [2928] = 20, [8923] = 200, [8924] = 100, [5173] = 100, [2930] = 50, [6217] = 124,
}
