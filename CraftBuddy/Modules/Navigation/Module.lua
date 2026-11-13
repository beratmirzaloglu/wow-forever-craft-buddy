-- Navigation page (user request 2026-11-13): one place in the sidebar for everything about getting somewhere: the
-- waypoint and who shows it, the direction pill, the step-by-step routes, the dots on the maps, the map shortcut and
-- the flight times at the flight master. It was Settings → "Map and route" (docs/14, docs/22).
--
--   Navigation
--   Directions, routes and the maps
--   [Direction|Routes|Maps|Flight master]
--   DIRECTION · ROUTES · MAPS · FLIGHT MASTER    one card each (UI/Shell/CardPage.lua)
--
-- The page only reads and writes settings.*: the work is the services' (Waypoints, Routes, the pins), which keep
-- running with the page switched off. Search finds its rows (M:GetSearchGroups).
local ADDON_NAME, ns = ...

local UI = ns.UI

ns.Modules.Navigation = ns.Modules.Navigation or {}
local Navigation = ns.Modules.Navigation

local M = ns.ModuleManager:Register("Navigation", {
  order = 33,
  titleKey = "MODULE_NAVIGATION_TITLE",
  navKey = "MODULE_NAVIGATION_NAV",
  descKey = "MODULE_NAVIGATION_DESC",
  icon = "Interface\\Icons\\INV_Misc_Map_01",
  navIcon = "compass",
  group = "utility",
  defaults = {},
})
Navigation.Module = M

local frame -- the built page

local function get(path, default)
  return function()
    local v = ns.DB:Get(path)
    if v == nil then return default end
    return v
  end
end

local function on(path) return function() return ns.DB:Get(path) ~= false end end
local function is(path) return function() return ns.DB:Get(path) == true end end
local function write(path) return function(value) ns.DB:Set(path, value) end end

local DIRECTION, ROUTES, MAPS, FLIGHT = "NAV_SECTION_DIRECTION", "NAV_SECTION_ROUTES", "NAV_SECTION_MAPS", "NAV_SECTION_FLIGHT"

-- The page's cards (the search reads them too).
function Navigation.Groups()
  return {
    -- Five providers do not fit a segmented control (2–4 choices, 04 §3), so the provider is a dropdown.
    { id = "waypoint", titleKey = "SETTINGS_WAYPOINT", icon = "target", section = DIRECTION, rows = {
      { type = "select", labelKey = "SETTING_PROVIDER", descKey = "SETTING_PROVIDER_DESC",
        options = {
          { value = "auto", textKey = "SETTING_PROVIDER_AUTO" }, { value = "tomtom", text = "TomTom" },
          { value = "blizzard", text = "Blizzard" }, { value = "craftbuddy", textKey = "SETTING_PROVIDER_CRAFTBUDDY" },
          { value = "none", textKey = "SETTING_PROVIDER_OFF" },
        },
        get = get("settings.waypointProvider", "auto"), set = write("settings.waypointProvider"),
        optionEnabled = function(value)
          if value ~= "tomtom" then return true end
          return ns.Integrations:GetState("tomtom") == "active", "SETTING_TOMTOM_MISSING"
        end },
      { type = "toggle", labelKey = "SETTING_PINS_MINIMAP", descKey = "SETTING_PINS_MINIMAP_DESC",
        get = on("settings.pins.minimap"), set = write("settings.pins.minimap") },
    } },
    { id = "pill", titleKey = "NAV_PILL_CARD", icon = "compass", section = DIRECTION, rows = {
      { type = "segmented", labelKey = "SETTING_NAV_PILL", descKey = "SETTING_NAV_PILL_DESC",
        options = {
          { value = "auto", textKey = "SETTING_NAV_PILL_AUTO" }, { value = "always", textKey = "SETTING_NAV_PILL_ALWAYS" },
          { value = "off", textKey = "SETTING_NAV_PILL_OFF" },
        },
        get = get("settings.navPill", "auto"), set = write("settings.navPill") },
      { type = "toggle", labelKey = "SETTING_NAV_ETA", descKey = "SETTING_NAV_ETA_DESC",
        get = is("settings.navEta"), set = write("settings.navEta") },
    } },
    -- step-by-step routes (docs/22-FEATURE-ROUTES.md §Ayarlar)
    { id = "routes", titleKey = "SETTING_ROUTES", descKey = "SETTING_ROUTES_DESC", icon = "flight", section = ROUTES,
      switch = { get = on("settings.routes.auto"), set = write("settings.routes.auto") }, rows = {
      { type = "segmented", labelKey = "SETTING_ROUTE_FLIGHTS", descKey = "SETTING_ROUTE_FLIGHTS_DESC",
        options = {
          { value = "known", textKey = "SETTING_ROUTE_FLIGHTS_KNOWN" }, { value = "all", textKey = "SETTING_ROUTE_FLIGHTS_ALL" },
        },
        get = get("settings.routes.flights", "known"), set = write("settings.routes.flights") },
      { type = "toggle", labelKey = "SETTING_ROUTE_LEARN", descKey = "SETTING_ROUTE_LEARN_DESC",
        get = on("settings.routes.learnFlights"), set = write("settings.routes.learnFlights") },
      { type = "toggle", labelKey = "SETTING_ROUTE_CHAT", descKey = "SETTING_ROUTE_CHAT_DESC",
        get = is("settings.routes.chat"), set = write("settings.routes.chat") },
    } },
    { id = "maps", titleKey = "NAV_MAPS_CARD", icon = "map", section = MAPS, rows = {
      { type = "toggle", labelKey = "SETTING_ROUTE_TRAIL", descKey = "SETTING_ROUTE_TRAIL_DESC",
        get = on("settings.routes.trail"), set = write("settings.routes.trail") },
      { type = "toggle", labelKey = "SETTING_MAP_CLICK", descKey = "SETTING_MAP_CLICK_DESC",
        get = on("settings.routes.mapClick"), set = write("settings.routes.mapClick") },
    } },
    -- flight times beside the flight map (docs/22-FEATURE-ROUTES.md §Uçuş süreleri)
    { id = "flightTimes", titleKey = "SETTING_FLIGHT_TIMES", descKey = "SETTING_FLIGHT_TIMES_DESC", icon = "clock",
      section = FLIGHT,
      switch = { get = is("settings.routes.flightTimes"), set = write("settings.routes.flightTimes") }, rows = {
      UI.SettingRows.OtherAddons(function() return UI.FlightTimes:OtherAddons() end, "FLIGHT_OTHER",
        function() ns.DB:Set("settings.routes.flightTimes", false) end),
    } },
  }
end

-- The cards the window's search looks through.
function M:GetSearchGroups()
  return Navigation.Groups()
end

function M:CreatePage(parent)
  frame = UI.CardPage:Create(parent, { titleKey = "MODULE_NAVIGATION_TITLE", subtitleKey = "NAV_SUBTITLE",
    groups = Navigation.Groups() })
  return frame
end

-- While shown: the settings (another window may change them) and TomTom coming or going.
function M:OnPageShow()
  if frame then frame:Listen("Navigation.page", { "ADDON_LOADED" }) end
end

function M:OnPageHide()
  if frame then frame:Unlisten("Navigation.page") end
end

function Navigation:GetFrame()
  return frame
end
