-- Recipe vendors seen in game (the Missing Recipes page, docs/24 §Eksik tarifler; user request 2026-11-13): Forever's
-- own recipe vendors, the ones that take Merchant's Favor among them, are in no data CraftBuddy ships (QuestieDB has
-- no such vendor, and the client does not say who sells what). So when a merchant window opens, the recipes it sells
-- are remembered for the account: the vendor's name, where the player stood, the price in gold and what else it
-- asks (a currency such as Merchant's Favor). The Missing Recipes page lists them with directions there.
-- Switch professions.recipeVendors, off by default (ADR-044); nothing listens while off, nor in safe mode.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local ipairs, type = ipairs, type

local Professions = ns.Modules.Professions
local RecipeVendors = {}
Professions.RecipeVendors = RecipeVendors

local OWNER = "Professions.RecipeVendors"
RecipeVendors.DELAY = 0.3 -- the merchant's items show a moment after MERCHANT_SHOW
local listening = false

local function M() return Professions.Module end

local function on()
  local m = M()
  return m.enabled and m.db.recipeVendors and m.db.recipeVendors.enabled == true and not ns.Integrations:IsSafeMode()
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
      y = math.floor(where.y * 1000 + 0.5) / 10, price = o.price, costs = #o.costs > 0 and o.costs or nil, at = now }
    n = n + 1
  end
  return n
end

local function look()
  if not listening or Compat.IsMerchantOpen() == false then return end
  local pos = ns.Services.Position:Get()
  local where = pos and pos.uiMapID and pos.x and { n = Compat.GetUnitName("npc"), m = pos.uiMapID, x = pos.x, y = pos.y }
  local n = RecipeVendors.Remember(RecipeVendors:Store(), Compat.GetMerchantRecipeOffers(), where, Compat.GetServerTime())
  if n > 0 then ns.Bus:Send("CRAFTBUDDY_RECIPE_VENDORS_CHANGED") end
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
