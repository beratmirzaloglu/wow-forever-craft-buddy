-- Shift + right-click on the world map (docs/22-FEATURE-ROUTES.md §Haritada kısayol, ADR-033): a CraftBuddy waypoint to
-- the clicked spot, which Routes turns into a route when walking is not the fastest way.
--
-- Nothing of the world map is changed: no click handler in its tables (a taint risk; TomTom on Forever dropped its
-- one for the same reason) and no method replaced. A click catcher of CraftBuddy's own lies over the map's scroll
-- container and is shown only while the map is open and Shift alone is held (MODIFIER_STATE_CHANGED, registered
-- only while the map is shown); every button but the right one passes through it (set once, out of combat), and the
-- mouse still reaches the pins beneath for their tooltips. settings.routes.mapClick turns it off; so does safe mode.
-- No OnUpdate. While OpenMap draws the world map seamless (OpenMapAPI.IsStitched()), the map underneath is not what
-- the cursor is over: the spot is read through OpenMap's public API instead (the "openmap" soft integration, as in
-- 2.x, ADR-064); with that off or another API version, a click on the seamless map sets nothing.
local ADDON_NAME, ns = ...

local Compat, Util, Bus, Events = ns.Compat, ns.Util, ns.Bus, ns.Events
local L = ns.L
local UI = ns.UI
local type, pcall, tostring, tonumber = type, pcall, tostring, tonumber

local MapClick = {}
UI.MapClick = MapClick

local OWNER = "UI.MapClick"
local LIVE_OWNER = "UI.MapClick.live" -- the modifier listener while the map is open
MapClick.LEVEL = 1000 -- frame levels over the scroll container: above the map's pins

-- The catcher sits one strata over the world map: a pin with a higher frame level (Blizzard's or another addon's,
-- which may also take a strata of its own) would get the right click first and hand it to the map, which zooms out
-- (user report 2026-11-13: Shift + right-click on an icon zoomed out, on an empty spot it gave directions).
MapClick.STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG" }

---------------------------------------------------------------------------
-- Pure (tests/mapclick_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
MapClick.Pure = Pure
-- The strata one above a frame's (at most FULLSCREEN_DIALOG: never over tooltips).
function Pure.StrataAbove(strata)
  local list = MapClick.STRATA
  for i, s in ipairs(list) do
    if s == strata then return list[math.min(i + 1, #list)] end
  end
  return "DIALOG"
end

-- Whether the catcher shows: Shift alone, the setting on, not in safe mode.
function Pure.Wanted(shift, ctrl, alt, enabled)
  return enabled == true and shift == true and not ctrl and not alt
end

-- The waypoint spot for a click (x, y 0-1 on uiMapID), or nil off the map.
function Pure.Spot(uiMapID, x, y)
  if type(uiMapID) ~= "number" or uiMapID == 0 or type(x) ~= "number" or type(y) ~= "number" then return nil end
  if x < 0 or x > 1 or y < 0 or y > 1 then return nil end
  return { m = uiMapID, x = x, y = y }
end

---------------------------------------------------------------------------
-- Catcher
---------------------------------------------------------------------------

local catcher -- built when the map first opens
local hooked = false

local function keyDown(fn)
  return type(fn) == "function" and fn() == true
end

local function enabled()
  return ns.DB:IsReady() and ns.DB:Get("settings.routes.mapClick") ~= false and not ns.Integrations:IsSafeMode()
end

local function canInstall()
  return type(WorldMapFrame) == "table" and type(WorldMapFrame.HookScript) == "function"
    and type(WorldMapFrame.ScrollContainer) == "table" and type(WorldMapFrame.GetNormalizedCursorPosition) == "function"
end

-- Every button but the right one goes on to the map; the client allows the call only out of combat.
local function passThrough()
  if catcher.passing or type(catcher.SetPassThroughButtons) ~= "function" then
    catcher.passing = true
    return
  end
  if type(InCombatLockdown) == "function" and InCombatLockdown() then return end
  catcher.passing = pcall(catcher.SetPassThroughButtons, catcher, "LeftButton", "MiddleButton", "Button4", "Button5")
end

-- Whether another addon shows the world map seamless right now (OpenMap's public API, read protected).
function MapClick.StitchedByOther()
  local OM = OpenMapAPI
  if type(OM) ~= "table" or type(OM.IsStitched) ~= "function" then return false end
  local ok, on = pcall(OM.IsStitched)
  return ok and on == true
end

-- OpenMap's API when it is a version CraftBuddy speaks (major 1, from version 3: CursorPosition), else nil.
MapClick.OPENMAP_MAJOR, MapClick.OPENMAP_MIN_VERSION = 1, 3
local openMapOn = false -- the "openmap" integration is active

function MapClick.OpenMapAPI()
  local OM = OpenMapAPI
  if type(OM) ~= "table" or OM.major ~= MapClick.OPENMAP_MAJOR then return nil end
  if (tonumber(OM.version) or 0) < MapClick.OPENMAP_MIN_VERSION then return nil end
  return OM
end

-- Where (x, y) on uiMapID lies on OpenMap's seamless map, as a point on the map underneath (it may lie past 0..1, on a
-- neighbour the seamless map shows around it): OM.WorldFromMap, then OM.MapFromWorld onto the map underneath, as
-- Nestie 2.x placed its pins (the route's dots, UI/Pins/RouteTrail). nil while OpenMap is not seamless, the
-- integration is off, the API is another version or a call fails.
function MapClick.OpenMapHost(uiMapID, x, y)
  if not (openMapOn and MapClick.StitchedByOther()) then return nil end
  local OM = MapClick.OpenMapAPI()
  local host = type(WorldMapFrame) == "table" and type(WorldMapFrame.GetMapID) == "function" and WorldMapFrame:GetMapID()
  if not (OM and host and uiMapID and type(OM.WorldFromMap) == "function" and type(OM.MapFromWorld) == "function") then
    return nil
  end
  local ok, u, v = pcall(OM.WorldFromMap, uiMapID, x, y)
  if not (ok and type(u) == "number" and type(v) == "number") then return nil end
  local ok2, hx, hy = pcall(OM.MapFromWorld, host, u, v)
  if not (ok2 and type(hx) == "number" and type(hy) == "number" and hx == hx and hy == hy) then return nil end
  return hx, hy
end

local function openMapSpot(OM)
  local u, v = OM.CursorPosition()
  if not u then return nil end
  local mapID = OM.MapAt(u, v)
  if not mapID then return nil end
  local x, y = OM.MapFromWorld(mapID, u, v)
  return mapID, x, y
end

-- The deepest map under the cursor on OpenMap's seamless map and the point on it (0..1), or nil (the sea, the
-- integration off, an API CraftBuddy does not speak, an error in it).
function MapClick.OpenMapCursor()
  local OM = MapClick.OpenMapAPI()
  if not (openMapOn and OM) then return nil end
  local ok, mapID, x, y = pcall(openMapSpot, OM)
  if not ok or type(mapID) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then return nil end
  return mapID, x, y
end

-- The map and point under the cursor: through OpenMap while it draws the map seamless, else the map underneath.
local function cursorSpot()
  if MapClick.StitchedByOther() then return MapClick.OpenMapCursor() end
  local mapID = type(WorldMapFrame.GetMapID) == "function" and WorldMapFrame:GetMapID() or WorldMapFrame.mapID
  local x, y = WorldMapFrame:GetNormalizedCursorPosition()
  return mapID, x, y
end

local function onClick(_, button)
  if button ~= "RightButton" then return end
  local mapID, x, y = cursorSpot()
  local spot = Pure.Spot(mapID, x, y)
  if not spot then return end
  ns.Services.Waypoints:Set(spot, L:F("ROUTE_MAP_TITLE", {
    map = Compat.GetMapName(mapID) or tostring(mapID), coords = Util.FormatCoords(x, y),
  }))
end

local function build()
  local container = WorldMapFrame.ScrollContainer
  catcher = CreateFrame("Frame", nil, container)
  catcher:SetAllPoints(container)
  catcher:SetFrameLevel(container:GetFrameLevel() + MapClick.LEVEL)
  catcher:EnableMouse(true)
  if type(catcher.SetMouseMotionEnabled) == "function" then catcher:SetMouseMotionEnabled(false) end
  catcher:SetScript("OnMouseUp", function(self, button) Util.SafeCallAs("mapclick:click", onClick, self, button) end)
  catcher:Hide()
end

-- Shows the catcher while it is wanted.
local function update()
  if not catcher then
    if not enabled() then return end
    build()
  end
  passThrough()
  local want = catcher.passing and WorldMapFrame:IsShown()
    and Pure.Wanted(keyDown(IsShiftKeyDown), keyDown(IsControlKeyDown), keyDown(IsAltKeyDown), enabled())
  if want and type(WorldMapFrame.GetFrameStrata) == "function" then
    catcher:SetFrameStrata(Pure.StrataAbove(WorldMapFrame:GetFrameStrata())) -- the map may change its strata
  end
  catcher:SetShown(want == true)
end

local function onShow()
  Events:On("MODIFIER_STATE_CHANGED", function() Util.SafeCallAs("mapclick:modifier", update) end, LIVE_OWNER)
  update()
end

local function onHide()
  Events:OffAll(LIVE_OWNER)
  if catcher then catcher:Hide() end
end

-- Hooks the map once it exists (Blizzard_WorldMap may load after login).
function MapClick:Install()
  if hooked or not canInstall() then return end
  hooked = true
  WorldMapFrame:HookScript("OnShow", function() Util.SafeCallAs("mapclick:show", onShow) end)
  WorldMapFrame:HookScript("OnHide", function() Util.SafeCallAs("mapclick:hide", onHide) end)
  if WorldMapFrame:IsShown() then onShow() end
end

-- Starts at PLAYER_LOGIN (Bootstrap).
function MapClick:Init()
  local function install() Util.SafeCallAs("mapclick:install", self.Install, self) end
  local function refresh()
    if hooked and WorldMapFrame:IsShown() then Util.SafeCallAs("mapclick:update", update) end
  end
  Events:On("ADDON_LOADED", function(name)
    if name == "Blizzard_WorldMap" then install() end
  end, OWNER)
  Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if path == "settings.routes.mapClick" then refresh() end
  end, OWNER)
  Bus:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", refresh, OWNER)
  install()
end

-- The catcher frame, nil before the map first opened with the shortcut on (tests).
function MapClick:GetCatcher()
  return catcher
end

ns.Integrations:Register({
  id = "openmap",
  labelKey = "COMPAT_OPENMAP",
  addon = "OpenMap",
  detect = function() return Compat.IsAddOnLoaded("OpenMap") and MapClick.OpenMapAPI() ~= nil end,
  enable = function() openMapOn = true end,
  disable = function() openMapOn = false end,
  detail = function()
    local OM = OpenMapAPI
    return type(OM) == "table" and ("API %s.%s"):format(tostring(OM.major), tostring(OM.version)) or nil
  end,
})
