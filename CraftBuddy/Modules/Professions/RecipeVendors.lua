-- Recipe vendors seen in game (the Missing Recipes page, docs/24 §Eksik tarifler; user request 2026-11-13): when this
-- was written, Forever's own recipe vendors (the Merchant's Favor camps among them) were in no data CraftBuddy ships.
-- Since QuestieDB's Forever delta base (03 §5) the camps' recipes and vendors are in Data/Recipes/Sources.lua; what
-- only a visit tells is the price (gold, Merchant's Favor) and a recipe the data still lacks. So when a merchant window opens, the recipes it sells
-- are remembered for the account: the vendor's name, where the player stood, the price in gold and what else it
-- asks (a currency such as Merchant's Favor). The Missing Recipes page lists them with directions there.
-- Always on while the Professions module is (user decision 2026-11-13: not an option; it only reads the merchant window
-- the player opened and writes nothing to the game, ADR-080); nothing listens with the module off, nor in safe mode.
-- Where: the player's own position read when the window opens (not a cached one; user report 2026-11-13: nothing was
-- remembered). A recipe CraftBuddy's data does not have is kept with its name and its profession (the recipe's item
-- subclass), so the page lists it too. The chat says how many recipes a vendor had, once per vendor and session.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local ipairs, type = ipairs, type

local Professions = ns.Modules.Professions
local RecipeVendors = {}
Professions.RecipeVendors = RecipeVendors

local OWNER = "Professions.RecipeVendors"
-- recipe item subclass -> profession skill line
RecipeVendors.SUBCLASS_LINE = { [1] = 165, [2] = 197, [3] = 202, [4] = 164, [5] = 185, [6] = 171, [7] = 129, [8] = 333,
  [9] = 356 }
local told = {} -- vendor names said in the chat this session
RecipeVendors.DELAY = 0.3 -- the merchant's items show a moment after MERCHANT_SHOW
local listening = false

local function M() return Professions.Module end

local function on()
  local m = M()
  return m.enabled and not ns.Integrations:IsSafeMode()
end

-- The account's memory: { [recipe item] = { n = vendor, m, x, y (percent), price, costs, at } }.
function RecipeVendors:Store()
  if not ns.DB:IsReady() then return {} end
  local g = ns.DB.global
  if type(g.recipeVendors) ~= "table" then g.recipeVendors = {} end
  return g.recipeVendors
end

-- What one merchant sells is remembered (pure but for the store): offers = Compat.GetMerchantRecipeOffers(),
-- where = { n, m, x, y } (x, y 0-1). -> how many recipes were written.
function RecipeVendors.Remember(store, offers, where, now)
  if not (where and where.n and where.m and where.x) then return 0 end
  local n = 0
  for _, o in ipairs(offers or {}) do
    store[o.itemID] = { n = where.n, m = where.m, x = math.floor(where.x * 1000 + 0.5) / 10,
      y = math.floor(where.y * 1000 + 0.5) / 10, price = o.price, costs = #o.costs > 0 and o.costs or nil, at = now,
      name = o.name, line = o.subclass and RecipeVendors.SUBCLASS_LINE[o.subclass] or nil }
    n = n + 1
  end
  return n
end

local function look()
  if not listening or Compat.IsMerchantOpen() == false then return end
  local m, x, y = Compat.GetPlayerMapPosition()
  local who = Compat.GetUnitName("npc")
  local where = m and x and who and { n = who, m = m, x = x, y = y }
  local n = RecipeVendors.Remember(RecipeVendors:Store(), Compat.GetMerchantRecipeOffers(), where, Compat.GetServerTime())
  if n > 0 then
    ns.Bus:Send("CRAFTBUDDY_RECIPE_VENDORS_CHANGED")
    if not told[who] then
      told[who] = true
      Util.Print(ns.L:F("MISSING_VENDOR_SEEN", { vendor = who, n = n }))
    end
  end
end

function RecipeVendors:Refresh()
  if on() and not listening then
    listening = true
    ns.Events:On("MERCHANT_SHOW", function()
      C_Timer.After(RecipeVendors.DELAY, function() Util.SafeCallAs("professions:recipevendors", look) end)
    end, OWNER)
  elseif not on() and listening then
    listening = false
    ns.Events:OffAll(OWNER)
  end
end

function RecipeVendors:IsListening() return listening end
