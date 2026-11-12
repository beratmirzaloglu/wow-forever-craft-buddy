-- Upgrade arrows (docs/20-FEATURE-GEAR.md §Oklar, ADR-028): a green arrow in the top left corner of
-- an item that is an upgrade on the active scale (Module:IsUpgrade), in Blizzard's bags, at the
-- merchant and among quest rewards. Each surface is a setting.
--
-- The arrow is Nestie's own small frame on the item button; Blizzard's buttons are only read and
-- parented to (their own UpgradeIcon is left alone). Hooks (hooksecurefunc) go in the first time a
-- surface is on: ContainerFrameMixin.UpdateItems and every bag frame made before it,
-- MerchantFrame_UpdateMerchantInfo (and the buyback page, which hides them), QuestInfo_Display.
-- NESTIE_GEAR_CHANGED repaints what is open; an item the client has not cached yet waits for one
-- GET_ITEM_INFO_RECEIVED. Other bag addons draw their own buttons: no Nestie arrow there; Baganator gets Nestie's
-- answers as its upgrade source and shows its own icon (Baganator.lua).
local ADDON_NAME, ns = ...

local Compat, Util, Theme, Widgets = ns.Compat, ns.Util, ns.UI.Theme, ns.UI.Widgets
local ipairs, pairs, pcall, type, setmetatable = ipairs, pairs, pcall, type, setmetatable

local Gear = ns.Modules.Gear
local M = Gear.Module

local Arrows = {}
Gear.Arrows = Arrows

local OWNER = "Gear.Arrows"
Arrows.CONTAINER_FRAMES = 13 -- ContainerFrame1 … (NUM_CONTAINER_FRAMES)
Arrows.MERCHANT_ITEMS = 10 -- MERCHANT_ITEMS_PER_PAGE

local arrows = setmetatable({}, { __mode = "k" }) -- item button -> Nestie's arrow
local hooked = {} -- surface -> true once its hooks are in
local waiting = false
local listening = false

local function on(surface)
  return M:IsEnabled() and not ns.Integrations:IsSafeMode() and M.db.arrows[surface] ~= false
end

local function arrowOf(button)
  local arrow = arrows[button]
  if arrow then return arrow end
  arrow = CreateFrame("Frame", nil, button)
  arrow:EnableMouse(false)
  arrow:SetFrameLevel((button:GetFrameLevel() or 1) + 3)
  arrow:SetSize(Theme.size.gearArrow, Theme.size.gearArrow)
  arrow:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
  arrow.icon = arrow:CreateTexture(nil, "OVERLAY")
  arrow.icon:SetAllPoints()
  arrow.icon:SetTexture(Theme.texture("upgrade"))
  Widgets.Paint(arrow.icon, "gear.up")
  arrows[button] = arrow
  return arrow
end

local function waitForItems()
  if waiting then return end
  waiting = true
  ns.Events:On("GET_ITEM_INFO_RECEIVED", function()
    ns.Events:Off("GET_ITEM_INFO_RECEIVED", OWNER)
    C_Timer.After(0.2, function()
      waiting = false
      Util.SafeCallAs("gear:arrows", Arrows.RepaintAll, Arrows)
    end)
  end, OWNER)
end

-- Shows or hides the arrow of one button for an item link (nil: an empty slot).
local function mark(button, link, surface)
  if not button then return end
  local show = false
  if link and on(surface) then
    show = M:IsUpgrade(link)
    if not show and not M:Item(link) then
      local info = Compat.GetItemEquipInfo(link)
      if info and Gear.Logic.SLOTS[info.equipLoc] then waitForItems() end -- gear the client has not cached yet
    end
  end
  if show then
    arrowOf(button):Show()
  elseif arrows[button] then
    arrows[button]:Hide()
  end
end

---------------------------------------------------------------------------
-- Surfaces
---------------------------------------------------------------------------

local function paintBag(frame)
  if type(frame) ~= "table" or type(frame.EnumerateValidItems) ~= "function" then return end
  for _, button in frame:EnumerateValidItems() do
    local okBag, bag = pcall(button.GetBagID, button)
    local slot = button:GetID()
    mark(button, okBag and Compat.GetContainerItemLink(bag, slot) or nil, "bags")
  end
end

local function bagFrames()
  local frames = {}
  local combined = Compat.Resolve("ContainerFrameCombinedBags")
  if type(combined) == "table" then frames[#frames + 1] = combined end
  for i = 1, Arrows.CONTAINER_FRAMES do
    local f = Compat.Resolve("ContainerFrame" .. i)
    if type(f) == "table" then frames[#frames + 1] = f end
  end
  return frames
end

local function paintMerchant()
  local frame = Compat.Resolve("MerchantFrame")
  local page = type(frame) == "table" and frame.page or 1
  for i = 1, Arrows.MERCHANT_ITEMS do
    local button = Compat.Resolve("MerchantItem" .. i .. "ItemButton")
    if type(button) == "table" then
      mark(button, Compat.GetMerchantItemLink((page - 1) * Arrows.MERCHANT_ITEMS + i), "merchant")
    end
  end
end

local function clearMerchant()
  for i = 1, Arrows.MERCHANT_ITEMS do
    local button = Compat.Resolve("MerchantItem" .. i .. "ItemButton")
    if arrows[button] then arrows[button]:Hide() end
  end
end

local function paintRewards()
  local info = Compat.Resolve("QuestInfoFrame")
  local rewards = type(info) == "table" and info.rewardsFrame
  local buttons = type(rewards) == "table" and rewards.RewardButtons
  if type(buttons) ~= "table" then return end
  for _, button in ipairs(buttons) do
    local link
    if button:IsShown() and button.objectType == "item" then
      link = Compat.GetQuestRewardLink(button.type, button:GetID(), info.questLog == true)
    end
    mark(button, link, "rewards")
  end
end

local function hookBags()
  local mixin = Compat.Resolve("ContainerFrameMixin")
  if type(mixin) ~= "table" or type(mixin.UpdateItems) ~= "function" then return false end
  local fn = function(frame) Util.SafeCallAs("gear:bags", paintBag, frame) end
  hooksecurefunc(mixin, "UpdateItems", fn)
  -- The mixin hook does not reach bag frames made before it: those get their own.
  for _, frame in ipairs(bagFrames()) do
    if type(frame.UpdateItems) == "function" then hooksecurefunc(frame, "UpdateItems", fn) end
  end
  return true
end

local function hookMerchant()
  if type(MerchantFrame_UpdateMerchantInfo) ~= "function" then return false end
  hooksecurefunc("MerchantFrame_UpdateMerchantInfo", function() Util.SafeCallAs("gear:merchant", paintMerchant) end)
  if type(MerchantFrame_UpdateBuybackInfo) == "function" then
    hooksecurefunc("MerchantFrame_UpdateBuybackInfo", function() Util.SafeCallAs("gear:merchant", clearMerchant) end)
  end
  return true
end

local function hookRewards()
  if type(QuestInfo_Display) ~= "function" then return false end
  hooksecurefunc("QuestInfo_Display", function() Util.SafeCallAs("gear:rewards", paintRewards) end)
  return true
end

local HOOKS = { bags = hookBags, merchant = hookMerchant, rewards = hookRewards }

local function shown(name)
  local frame = Compat.Resolve(name)
  if type(frame) ~= "table" then return false end
  local ok, visible = pcall(frame.IsVisible, frame)
  return ok and visible == true
end

-- Repaints every open surface (gear, scale or settings changed).
function Arrows:RepaintAll()
  for _, frame in ipairs(bagFrames()) do
    local ok, visible = pcall(frame.IsVisible, frame)
    if ok and visible then paintBag(frame) end
  end
  if shown("MerchantFrame") then
    local frame = Compat.Resolve("MerchantFrame")
    if frame.selectedTab == 2 then clearMerchant() else paintMerchant() end
  end
  if shown("QuestFrame") or shown("QuestMapFrame") then paintRewards() end
end

-- Puts the hooks of the surfaces that are on, hides arrows of those that are off, and listens
-- for changes only while some surface is on.
function Arrows:Refresh()
  local any = false
  for surface, hook in pairs(HOOKS) do
    if on(surface) then
      any = true
      if not hooked[surface] then hooked[surface] = hook() end
    end
  end
  if any and not listening then
    listening = true
    ns.Bus:Listen("NESTIE_GEAR_CHANGED", function() Util.SafeCallAs("gear:arrows", Arrows.RepaintAll, Arrows) end, OWNER)
  elseif not any and listening then
    listening = false
    ns.Bus:UnlistenAll(OWNER)
  end
  self:RepaintAll()
  if not any then
    for _, arrow in pairs(arrows) do arrow:Hide() end
  end
end

-- The arrow of a button, nil without one (tests).
function Arrows:ArrowOf(button)
  return arrows[button]
end
