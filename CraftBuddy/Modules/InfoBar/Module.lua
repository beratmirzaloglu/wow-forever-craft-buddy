-- Info Bar module (docs/16-FEATURE-INFOBAR.md): a small bar on the screen with the values the player
-- looks at most: coordinates, gold, durability, bag space, latency, FPS and the clock. The bar
-- starts off; which elements show and in what order is the player's. The bar itself is Bar.lua,
-- the settings page Page.lua. Also here: /craftbuddy debug infobar (V51).
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, table_concat = ipairs, table.concat

ns.Modules.InfoBar = ns.Modules.InfoBar or {}
local InfoBar = ns.Modules.InfoBar
local Logic = InfoBar.Logic

local M = ns.ModuleManager:Register("InfoBar", {
  order = 36,
  titleKey = "MODULE_INFOBAR_TITLE",
  navKey = "MODULE_INFOBAR_NAV",
  descKey = "MODULE_INFOBAR_DESC",
  icon = "Interface\\Icons\\INV_Misc_Note_01",
  navIcon = "bars",
  group = "utility",
  defaults = {
    -- the bar itself; the module's own `enabled` keeps the page in the sidebar
    bar = { enabled = true, scale = 1.0, background = 85, hideInCombat = false, dividers = false, dividerWidth = 1,
      textOutline = "auto" }, -- dividerWidth: 1..4 px; textOutline: "auto" (below 40% background) | "on" | "off"
    place = { point = "TOP", relPoint = "TOP", x = 0, y = -4, locked = false }, -- UI.Movable
    -- ready on the first install (ADR-092): clock, FPS, latency, durability, gold, bag space, XP, in that order
    elements = { order = { "clock", "fps", "latency", "durability", "money", "bags", "xp", "coords", "supply", "hearth",
      "profession", "cooldown" },
      shown = { clock = true, fps = true, latency = true, durability = true, money = true, bags = true, xp = true,
        coords = false } },
    durabilityMode = "overall", -- "overall" | "lowest"
    clock24 = true,
    clockShow = "local", -- "local" | "realm" | "both"
    xpMode = "percent", -- "percent" | "level" (time to the next level at this session's pace)
  },
})
InfoBar.Module = M

M.PATH = "modules.InfoBar."

-- Addons with a bar of their own (12 §4). Only their being loaded is read; both bars work side by side.
InfoBar.OTHER_ADDONS = {
  { name = "EllesmereUI Data Bars", folder = "EllesmereUIDataBars" },
  { name = "Titan Panel", folder = "Titan" },
  { name = "ChocolateBar", folder = "ChocolateBar" },
}

-- Names of the loaded addons with a similar bar, in list order.
function M:OtherAddons()
  local names = {}
  for _, addon in ipairs(InfoBar.OTHER_ADDONS) do
    if Compat.IsAddOnLoaded(addon.folder) then names[#names + 1] = addon.name end
  end
  return names
end

-- The order is kept whole here (DB defaults cannot merge a list): elements added later join at the end.
function M:OnInitialize()
  self.db.elements.order = Logic.NormalizeOrder(self.db.elements.order)
end

-- Element ids switched on, in bar order.
function M:ShownElements()
  local out, shown = {}, self.db.elements.shown
  for _, id in ipairs(Logic.NormalizeOrder(self.db.elements.order)) do
    if shown[id] then out[#out + 1] = id end
  end
  return out
end

-- Switches one element on or off.
function M:SetShown(id, shown)
  ns.DB:Set(M.PATH .. "elements.shown." .. id, shown == true)
end

-- Moves one element up (-1) or down (+1) in the bar.
function M:MoveElement(id, delta)
  ns.DB:Set(M.PATH .. "elements.order", Logic.Move(Logic.NormalizeOrder(self.db.elements.order), id, delta))
end

-- Drops one element at a place among the shown ones (Logic.PlaceShown; the page's preview).
function M:PlaceElement(id, index)
  local order = Logic.NormalizeOrder(self.db.elements.order)
  ns.DB:Set(M.PATH .. "elements.order", Logic.PlaceShown(order, self.db.elements.shown, id, index))
end

local function refresh() InfoBar.Bar:Refresh() end

function M:OnEnable()
  ns.Services.Features:RegisterPath({ id = "infobar.bar", owner = self.name, labelKey = "MODULE_INFOBAR_TITLE",
    descKey = "INFOBAR_BAR_DESC", icon = "bars", page = self.name }, M.PATH .. "bar.enabled") -- Overview (P23-13)
  self:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if type(path) == "string" and path:sub(1, #M.PATH) == M.PATH then refresh() end
  end)
  self:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", refresh)
  self:On("PLAYER_REGEN_DISABLED", refresh)
  self:On("PLAYER_REGEN_ENABLED", refresh)
  refresh()
end

function M:OnDisable()
  InfoBar.Bar:Refresh()
end

---------------------------------------------------------------------------
-- /craftbuddy debug infobar (V51, docs/09-TESTING.md §0 9z)
---------------------------------------------------------------------------

InfoBar.DEBUG_APIS = {
  "GetInventoryItemDurability", "GetInventoryItemLink", "GetNetStats", "GetFramerate",
  "C_Container.GetContainerNumFreeSlots", "GetGameTime", "ToggleCharacter", "ToggleAllBags", "GetMoney",
}

ns.Slash:RegisterDebug("infobar", function()
  local d = Logic.Durability(Compat.GetDurabilitySlots())
  local home, world = Compat.GetLatency()
  local free, total = Compat.GetBagSpace()
  local unknown = L.DEBUG_VALUE_UNKNOWN
  Util.Print(L:F("DEBUG_INFOBAR_VALUES", {
    durability = d and d.percent or unknown, lowest = d and d.lowest or unknown,
    home = home or unknown, world = world or unknown, fps = Compat.GetFramerate() or unknown,
    free = free or unknown, total = total or unknown,
  }))
  Util.Print(L:F("DEBUG_INFOBAR_STATE", {
    shown = InfoBar.Bar:IsShown() and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO,
    elements = table_concat(M:ShownElements(), L.LIST_COMMA),
  }))
  local found, missing = {}, {}
  for _, path in ipairs(InfoBar.DEBUG_APIS) do
    local list = Compat.Resolve(path) ~= nil and found or missing
    list[#list + 1] = path
  end
  Util.Print(L:F("DEBUG_COMPAT_AVAILABLE", { list = #found > 0 and table_concat(found, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
  Util.Print(L:F("DEBUG_COMPAT_MISSING", { list = #missing > 0 and table_concat(missing, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
end)
