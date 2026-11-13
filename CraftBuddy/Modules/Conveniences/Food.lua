-- Best food and drink at a vendor (docs/13-FEATURE-CONVENIENCES.md §Yiyecek, P22-5; user decision 2026-11-13,
-- ADR-078): while a merchant who sells food or drink is open, the best of each the player can use at their level
-- glows in the merchant window, on its own item button. Drink only for mana users. Read only: CraftBuddy buys
-- nothing. Off until the player switches it on (ADR-044); not in combat or safe mode.
--
-- The glow is a frame of CraftBuddy's own on the merchant's item button (MerchantItem<n>ItemButton, only found,
-- never changed). The window shows ten items a page: the glow follows its pages through hooksecurefunc on
-- MerchantFrame_Update (the supported hook), put on once, the first time the switch is on, and quiet while off.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local ipairs, pairs, type = ipairs, pairs, type

local Conveniences = ns.Modules.Conveniences
local Logic = Conveniences.Logic

local Food = {}
Conveniences.Food = Food

local OWNER = "Conveniences.Food"
Food.DELAY = 0.3 -- the merchant's items show a moment after MERCHANT_SHOW
Food.RETRY = 1 -- one more look once items not in the cache had time to load
Food.GLOW = 58 -- the glow's size over a 37 px item button

local running, hooked = false, false
local best = {} -- the items to glow now: { item, ... } (Compat.GetMerchantItems tables)
local glows = {} -- slot (1..10) -> glow frame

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

-- The items to glow (pure but for nothing): the best food, and the best drink for a mana user; one item that is the
-- best of both glows once.
function Food.Pick(items, level, usesMana)
  local b = Logic.BestFood(items, level)
  local out = {}
  if b.food then out[#out + 1] = b.food end
  if usesMana and b.drink and b.drink ~= b.food then out[#out + 1] = b.drink end
  return out
end

local function glowFor(slot, button)
  local g = glows[slot]
  if g and g:GetParent() == button then return g end
  g = CreateFrame("Frame", nil, button)
  g:SetSize(Food.GLOW, Food.GLOW)
  g:SetPoint("CENTER", button, "CENTER", 0, 0)
  g:EnableMouse(false)
  g:SetFrameLevel((button:GetFrameLevel() or 1) + 2)
  g.light = g:CreateTexture(nil, "OVERLAY")
  g.light:SetTexture(ns.UI.Theme.texture("glow"))
  g.light:SetAllPoints(g)
  g.light:SetBlendMode("ADD")
  ns.UI.Widgets.Paint(g.light, "accent")
  local group = g.light.CreateAnimationGroup and g.light:CreateAnimationGroup()
  if group then
    local a = group:CreateAnimation("Alpha")
    a:SetFromAlpha(0.45)
    a:SetToAlpha(1)
    a:SetDuration(ns.UI.Theme.motion.beaconPulse / 2)
    a:SetSmoothing("IN_OUT")
    group:SetLooping("BOUNCE")
    g.pulse = group
  end
  glows[slot] = g
  return g
end

local function hideAll()
  for _, g in pairs(glows) do
    if g.pulse then g.pulse:Stop() end
    g:Hide()
  end
end

-- Puts the glows on the page the merchant window shows now.
function Food:Paint()
  hideAll()
  if not running then return end
  for _, item in ipairs(best) do
    local button, slot = Compat.GetMerchantItemButton(item.index)
    if button then
      local g = glowFor(slot, button)
      g:Show()
      if g.pulse and ns.UI.Theme.motion.enabled then g.pulse:Play() end
    end
  end
end

local function look(retry)
  if not running or Compat.InCombat() or Compat.IsMerchantOpen() == false then return end
  local items, missing = Food:Read()
  if missing and retry then
    C_Timer.After(Food.RETRY, function() Util.SafeCallAs("conveniences:food", look, false) end)
  end
  best = Food.Pick(items, ns.Services.Player:GetLevel() or 0, Compat.UnitUsesMana("player"))
  Food:Paint()
end

local function closed()
  best = {}
  hideAll()
end

function Food:Refresh()
  self:Stop()
  local m = M()
  if not (m and m:IsEnabled()) or ns.Integrations:IsSafeMode() or m:Settings().food.enabled ~= true then return end
  running = true
  ns.Events:On("MERCHANT_SHOW", function()
    C_Timer.After(Food.DELAY, function() Util.SafeCallAs("conveniences:food", look, true) end)
  end, OWNER)
  ns.Events:On("MERCHANT_UPDATE", function() Util.SafeCallAs("conveniences:food", look, false) end, OWNER)
  ns.Events:On("MERCHANT_CLOSED", closed, OWNER)
  if not hooked and type(MerchantFrame_Update) == "function" and type(hooksecurefunc) == "function" then
    hooked = true -- the window's pages: put once, quiet while off
    hooksecurefunc("MerchantFrame_Update", function()
      if running then Util.SafeCallAs("conveniences:food", Food.Paint, Food) end
    end)
  end
end

function Food:Stop()
  if not running then return end
  running = false
  ns.Events:OffAll(OWNER)
  closed()
end

-- Tests: the items that glow now, and the glow frame of a merchant window slot.
function Food:GetBest() return best end
function Food:GetGlow(slot) return glows[slot] end
