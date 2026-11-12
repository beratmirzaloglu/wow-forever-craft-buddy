-- Best food and drink at a vendor (docs/13-FEATURE-CONVENIENCES.md §Yiyecek, P22-5): when a merchant who
-- sells food or drink opens, a toast names the best of each the player can use at their level, with its
-- price. Drink only for mana users. Read only: CraftBuddy buys nothing. Off until the player switches it on
-- (ADR-044); once per vendor per session; not in combat or safe mode.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, type, table_concat = ipairs, type, table.concat

local Conveniences = ns.Modules.Conveniences
local Logic = Conveniences.Logic

local Food = {}
Conveniences.Food = Food

local OWNER = "Conveniences.Food"
Food.DELAY = 0.3 -- the merchant's items show a moment after MERCHANT_SHOW
Food.RETRY = 1 -- one more look once items not in the cache had time to load
Food.TOAST_KEY = "conveniences.food"

local running = false
local told = {} -- npcID -> true once this session

local function M() return Conveniences.Module end

-- The merchant's Food & Drink items with their kind and levels; second value: some are not loaded yet.
function Food:Read()
  local names = {
    food = Compat.GetSpellName(Logic.FOOD_SPELL) or "Food",
    drink = Compat.GetSpellName(Logic.DRINK_SPELL) or "Drink",
  }
  local items, missing = {}, false
  for _, item in ipairs(Compat.GetMerchantItems()) do
    local classID, subClassID = Compat.GetItemClass(item.itemID)
    if classID == Logic.CONSUMABLE and subClassID == Logic.FOOD_AND_DRINK then
      local _, spellName = Compat.GetItemSpell(item.itemID)
      local itemLevel, minLevel = Compat.GetItemLevels(item.itemID)
      if minLevel == nil then
        missing = true
        Compat.RequestItem(item.itemID)
      end
      item.kind, item.itemLevel, item.minLevel = Logic.FoodKind(spellName, names), itemLevel, minLevel
      if item.kind then items[#items + 1] = item end
    end
  end
  return items, missing
end

local function line(key, item)
  return L:F(key, { name = item.name, price = Compat.CoinText(item.price) or "?" })
end

-- The toast for what the merchant sells, or nil (nothing to eat or drink for this level).
function Food:Toast(items, level, usesMana)
  local best = Logic.BestFood(items, level)
  if not usesMana then best.drink = nil end
  if not best.food and not best.drink then return nil end
  local lines = {}
  if best.food then lines[#lines + 1] = line("FOOD_LINE_FOOD", best.food) end
  if best.drink then lines[#lines + 1] = line("FOOD_LINE_DRINK", best.drink) end
  local _, _, icon = Compat.GetItemDisplay((best.food or best.drink).itemID)
  return { key = Food.TOAST_KEY, reminder = Food.TOAST_KEY, icon = icon or 133971, title = L:F("FOOD_TITLE", { level = level }),
    text = table_concat(lines, "\n") }
end

local function show(retry)
  if Compat.InCombat() or Compat.IsMerchantOpen() == false then return end
  local items, missing = Food:Read()
  if missing and retry then
    C_Timer.After(Food.RETRY, function() Util.SafeCallAs("conveniences:food", show, false) end)
    return
  end
  local spec = Food:Toast(items, ns.Services.Player:GetLevel() or 0, Compat.UnitUsesMana("player"))
  if spec then ns.UI.Toast:Show(spec) end
end

local function onMerchant()
  if Compat.InCombat() then return end
  local npcID = Compat.UnitNpcID("npc")
  if npcID then
    if told[npcID] then return end
    told[npcID] = true
  end
  C_Timer.After(Food.DELAY, function() Util.SafeCallAs("conveniences:food", show, true) end)
end

function Food:Refresh()
  self:Stop()
  local m = M()
  if not (m and m:IsEnabled()) or ns.Integrations:IsSafeMode() or m:Settings().food.enabled ~= true then return end
  ns.Events:On("MERCHANT_SHOW", function() Util.SafeCallAs("conveniences:food", onMerchant) end, OWNER)
  running = true
end

function Food:Stop()
  if not running then return end
  running = false
  ns.Events:OffAll(OWNER)
end

-- Forgets which vendors were told (tests).
function Food:Reset()
  told = {}
end
