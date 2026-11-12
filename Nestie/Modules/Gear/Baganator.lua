-- Upgrade arrows in Baganator (docs/20-FEATURE-GEAR.md §Oklar, docs/12-COMPATIBILITY.md §3, ADR-063).
-- Baganator draws its own bag buttons, so Nestie's arrow (Arrows.lua) has nowhere to sit there. Nestie is
-- offered as Baganator's upgrade source instead (Baganator.API.RegisterUpgradePlugin): Baganator puts its own
-- upgrade icon on what Nestie calls an upgrade. None of Baganator's frames or settings is touched; Baganator
-- picks a newly registered source by itself only while none of its sources is chosen.
--
-- Baganator has no way to take a source back, so the source is registered once and answers false while the
-- integration is off, safe mode is on, the Gear module is off or the bags' arrows are off. An item the client
-- has not cached yet answers nil (not known yet); once it arrives Baganator is asked to look again.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local type, pcall = type, pcall

local Gear = ns.Modules.Gear
local M = Gear.Module

local Bags = {}
Gear.Baganator = Bags

local OWNER = "Gear.Baganator"
Bags.ID = "nestie" -- the source's id in Baganator's settings

local active, registered, waiting = false, false, false

local function api()
  local b = type(Baganator) == "table" and Baganator.API
  if type(b) == "table" and type(b.RegisterUpgradePlugin) == "function" then return b end
  return nil
end

-- Asks Baganator to look at its item buttons again (an answer changed).
function Bags.Refresh()
  local b = api()
  if registered and b and type(b.RequestItemButtonsRefresh) == "function" then pcall(b.RequestItemButtonsRefresh) end
end

local function waitForItems()
  if waiting then return end
  waiting = true
  ns.Events:On("GET_ITEM_INFO_RECEIVED", function()
    ns.Events:Off("GET_ITEM_INFO_RECEIVED", OWNER)
    C_Timer.After(0.2, function()
      waiting = false
      Bags.Refresh()
    end)
  end, OWNER)
end

-- What Baganator is told for an item link: true (an upgrade on the active scale), false, or nil while the client
-- has not cached the item yet.
function Bags.IsUpgrade(link)
  if not active or not M:IsEnabled() or ns.Integrations:IsSafeMode() or M.db.arrows.bags == false then return false end
  if type(link) ~= "string" or Compat.IsSecret(link) then return false end
  if M:IsUpgrade(link) then return true end
  if not M:Item(link) then
    local info = Compat.GetItemEquipInfo(link)
    if info and Gear.Logic.SLOTS[info.equipLoc] then
      waitForItems()
      return nil
    end
  end
  return false
end

-- Whether Baganator shows Nestie's answers now (its chosen upgrade source).
function Bags.IsChosen()
  local b = api()
  if not (registered and b and type(b.IsUpgradePluginActive) == "function") then return false end
  local ok, chosen = pcall(b.IsUpgradePluginActive, Bags.ID)
  return ok and chosen == true
end

local function answer(link)
  local ok, result = Util.SafeCallAs("gear:baganator", Bags.IsUpgrade, link)
  if ok then return result end
  return false
end

local listening = false
local function listen()
  if listening then return end
  listening = true
  ns.Bus:Listen("NESTIE_GEAR_CHANGED", Bags.Refresh, OWNER)
  ns.Bus:Listen("NESTIE_SAFE_MODE_CHANGED", Bags.Refresh, OWNER)
  ns.Bus:Listen("NESTIE_MODULE_CHANGED", Bags.Refresh, OWNER)
  ns.Bus:Listen("NESTIE_SETTINGS_CHANGED", function(path)
    if type(path) == "string" and path:find(M.PATH .. "arrows", 1, true) == 1 then Bags.Refresh() end
  end, OWNER)
end

ns.Integrations:Register({
  id = "baganator",
  labelKey = "COMPAT_BAGANATOR",
  addon = "Baganator",
  detect = function() return Compat.IsAddOnLoaded("Baganator") and api() ~= nil end,
  enable = function()
    active = true
    if not registered then
      registered = (pcall(api().RegisterUpgradePlugin, "Nestie", Bags.ID, answer))
    end
    listen()
    Bags.Refresh()
  end,
  disable = function()
    active = false
    Bags.Refresh()
  end,
  detail = function() return Bags.IsChosen() and L.COMPAT_BAGANATOR_CHOSEN or L.COMPAT_BAGANATOR_OTHER end,
})
