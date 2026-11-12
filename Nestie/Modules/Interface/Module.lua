-- Interface module (docs/18-FEATURE-INTERFACE.md): tidies the client's own interface: the bag bar,
-- the micro menu, the XP bar, the quest tracker and the minimap's zoom, clock and calendar buttons,
-- each shown, shown under the mouse, hidden in combat, or hidden. Every piece starts shown, and
-- while every piece is shown Nestie touches nothing (ADR-025). The frames are handled in Bars.lua,
-- the settings page is Page.lua. Also here: /nestie debug interface (V56).
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, type, table_concat = ipairs, type, table.concat

ns.Modules.Interface = ns.Modules.Interface or {}
local Interface = ns.Modules.Interface
local Logic = Interface.Logic

local M = ns.ModuleManager:Register("Interface", {
  order = 38,
  titleKey = "MODULE_INTERFACE_TITLE",
  navKey = "MODULE_INTERFACE_NAV",
  descKey = "MODULE_INTERFACE_DESC",
  icon = "Interface\\Icons\\INV_Misc_Bag_08",
  navIcon = "layout",
  group = "utility",
  hub = "Screen", -- a tab of the Screen hub (P23-8)
  defaults = {
    bags = "shown", -- Logic.MODES; every piece of Logic.PIECES
    micro = "shown", xpbar = "shown", tracker = "shown", zoom = "shown", clock = "shown", calendar = "shown",
  },
})
Interface.Module = M

M.PATH = "modules.Interface."

-- Addons that can hide or fade these bars too (12 §4). Only their being loaded is read: two of
-- them on the same bar fight over its alpha, so the page says so.
Interface.OTHER_ADDONS = {
  { name = "ForeverPlus", folder = "ForeverPlus" },
  { name = "EllesmereUI Action Bars", folder = "EllesmereUIActionBars" },
  { name = "Bartender4", folder = "Bartender4" },
  { name = "Dominos", folder = "Dominos" },
  { name = "ElvUI", folder = "ElvUI" },
}

-- Names of the loaded addons that can do this too, in list order.
function M:OtherAddons()
  local names = {}
  for _, addon in ipairs(Interface.OTHER_ADDONS) do
    if Compat.IsAddOnLoaded(addon.folder) then names[#names + 1] = addon.name end
  end
  return names
end

-- A piece's mode ("shown" | "mouseover" | "hidden").
function M:ModeOf(piece)
  return Logic.NormalizeMode(self.db[piece])
end

local function refresh() Interface.Bars:Refresh() end

function M:OnEnable()
  self:Listen("NESTIE_SETTINGS_CHANGED", function(path)
    if type(path) == "string" and path:sub(1, #M.PATH) == M.PATH then refresh() end
  end)
  self:Listen("NESTIE_SAFE_MODE_CHANGED", refresh)
  refresh()
end

function M:OnDisable()
  Interface.Bars:Refresh()
end

---------------------------------------------------------------------------
-- /nestie debug interface (V56, docs/09-TESTING.md §0 9z3)
---------------------------------------------------------------------------

ns.Slash:RegisterDebug("interface", function()
  for _, piece in ipairs(Logic.PIECES) do
    local frame, name = Interface.Bars:FrameOf(piece)
    Util.Print(L:F("DEBUG_INTERFACE_PIECE", {
      piece = L["INTERFACE_PIECE_" .. piece:upper()],
      frame = name or L.DEBUG_VALUE_NONE,
      mode = L["INTERFACE_MODE_" .. M:ModeOf(piece):upper()],
      muted = Interface.Bars:MutedCount(piece),
    }))
    if not frame then Util.Print(L:F("DEBUG_INTERFACE_TRIED", { list = table_concat(Interface.Bars:NamesOf(piece), L.LIST_COMMA) })) end
  end
  local active, watching, editing = Interface.Bars:State()
  local function yesNo(v) return v and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO end
  Util.Print(L:F("DEBUG_INTERFACE_STATE", { active = yesNo(active), watching = yesNo(watching), editing = yesNo(editing) }))
end)
