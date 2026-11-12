-- Threat module (docs/19-FEATURE-THREAT.md): a threat meter that looks like the game's own damage
-- meter, for the mob the player fights (or the one a friendly target fights), with a warning before
-- the player pulls aggro. The meter starts off. The window is Meter.lua, the settings page Page.lua.
-- Also here: /nestie debug threat (V57).
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, pairs, type, table_concat, table_sort, math_floor = ipairs, pairs, type, table.concat, table.sort, math.floor

ns.Modules.Threat = ns.Modules.Threat or {}
local Threat = ns.Modules.Threat
local Logic = Threat.Logic

local M = ns.ModuleManager:Register("Threat", {
  order = 37,
  titleKey = "MODULE_THREAT_TITLE",
  navKey = "MODULE_THREAT_NAV",
  descKey = "MODULE_THREAT_DESC",
  icon = "Interface\\Icons\\Spell_Nature_Reincarnation",
  navIcon = "target",
  group = "utility",
  hub = "Screen", -- a tab of the Screen hub (P23-8)
  defaults = {
    -- the meter itself; the module's own `enabled` keeps the page in the sidebar
    meter = { enabled = false, showWhen = "combat", rows = 5, width = 240, rowHeight = 20, scale = 1.0, background = 70,
      pets = true, value = "percent", mobs = true, mobRows = 3 },
    place = { point = "CENTER", relPoint = "CENTER", x = 320, y = -120, locked = false }, -- UI.Movable
    warn = { enabled = true, at = 90, sound = true },
  },
})
Threat.Module = M

M.PATH = "modules.Threat."

-- Addons with a threat meter of their own (12 §4). Only their being loaded is read.
Threat.OTHER_ADDONS = {
  { name = "EllesmereUI Forever Essentials", folder = "EllesmereUIForeverEssentials" },
  { name = "Omen", folder = "Omen" },
  { name = "ThreatClassic2", folder = "ThreatClassic2" },
}

-- Names of the loaded addons with a threat meter, in list order.
function M:OtherAddons()
  local names = {}
  for _, addon in ipairs(Threat.OTHER_ADDONS) do
    if Compat.IsAddOnLoaded(addon.folder) then names[#names + 1] = addon.name end
  end
  return names
end

local function refresh() Threat.Meter:Refresh() end

function M:OnEnable()
  ns.Services.Features:RegisterPath({ id = "threat.meter", owner = self.name, labelKey = "THREAT_METER_CARD",
    descKey = "THREAT_METER_DESC", icon = "target", page = self.name }, M.PATH .. "meter.enabled") -- Overview (P23-13)
  self:Listen("NESTIE_SETTINGS_CHANGED", function(path)
    if type(path) == "string" and path:sub(1, #M.PATH) == M.PATH then refresh() end
  end)
  self:Listen("NESTIE_SAFE_MODE_CHANGED", refresh)
  self:On("PLAYER_REGEN_DISABLED", refresh)
  self:On("PLAYER_REGEN_ENABLED", refresh)
  refresh()
end

function M:OnDisable()
  Threat.Meter:SetPreview(false)
end

---------------------------------------------------------------------------
-- /nestie debug threat (V57, docs/09-TESTING.md §0 9z4)
---------------------------------------------------------------------------

Threat.DEBUG_APIS = { "UnitDetailedThreatSituation", "UnitCanAttack", "C_Texture.GetAtlasInfo", "CLASS_ICON_TCOORDS" }

ns.Slash:RegisterDebug("threat", function()
  local source = Logic.Source({
    target = Compat.UnitIsAttackable("target"), targetTarget = Compat.UnitIsAttackable("targettarget"),
  })
  local parts = {}
  if source then
    for _, unit in ipairs(Compat.GetThreatUnits(M.db.meter.pets ~= false)) do
      local tanking, scaled = Compat.GetThreat(unit, source)
      if scaled then
        parts[#parts + 1] = L:F(tanking and "DEBUG_THREAT_ENTRY_TANK" or "DEBUG_THREAT_ENTRY",
          { name = Compat.UnitName(unit) or unit, percent = L:F("VALUE_PERCENT", { value = math_floor(scaled + 0.5) }) })
      end
    end
  end
  Util.Print(L:F("DEBUG_THREAT_SOURCE", {
    source = source or L.DEBUG_VALUE_NONE,
    list = #parts > 0 and table_concat(parts, L.LIST_COMMA) or L.DEBUG_VALUE_NONE,
  }))
  local atlases = {}
  for _, name in pairs(Threat.Meter.ATLAS) do
    atlases[#atlases + 1] = L:F(Compat.HasAtlas(name) and "DEBUG_THREAT_ATLAS_YES" or "DEBUG_THREAT_ATLAS_NO", { name = name })
  end
  table_sort(atlases)
  Util.Print(L:F("DEBUG_THREAT_ATLASES", { list = table_concat(atlases, L.LIST_COMMA) }))
  local live = Threat.Meter:IsLive()
  Util.Print(L:F("DEBUG_THREAT_STATE", {
    shown = Threat.Meter:IsShown() and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO,
    live = live and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO,
  }))
  local found, missing = {}, {}
  for _, path in ipairs(Threat.DEBUG_APIS) do
    local list = Compat.Resolve(path) ~= nil and found or missing
    list[#list + 1] = path
  end
  Util.Print(L:F("DEBUG_COMPAT_AVAILABLE", { list = #found > 0 and table_concat(found, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
  Util.Print(L:F("DEBUG_COMPAT_MISSING", { list = #missing > 0 and table_concat(missing, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
end)
