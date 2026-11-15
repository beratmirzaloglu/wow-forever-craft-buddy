-- Loaded LAST (see CraftBuddy.toc): wires the startup sequence once every file is defined.
-- Order: docs/02-ARCHITECTURE.md "Başlatma sırası". Each step runs protected on its own, so
-- one failing step cannot keep the others (or other addons) from starting.
local ADDON_NAME, ns = ...

local Events = ns.Events
local SafeCallAs = ns.Util.SafeCallAs
local OWNER = "Bootstrap"

local function step(name, fn)
  SafeCallAs("startup:" .. name, fn)
end

-- SavedVariables are available from here on.
Events:On("ADDON_LOADED", function(name)
  if name ~= ADDON_NAME then return end
  Events:Off("ADDON_LOADED", OWNER)
  step("db", function() ns.DB:Init() end)
  step("locale", function() ns.Locale:Init() end)
  step("theme", function() ns.UI.Theme.Init() end) -- after the language: classic fonts follow it
  step("modules.init", function() ns.ModuleManager:InitializeAll() end)
end, OWNER)

-- Every addon is loaded and game data (class, spells, position) is reliable.
Events:On("PLAYER_LOGIN", function()
  Events:Off("PLAYER_LOGIN", OWNER)
  step("compat", function() ns.Compat:Probe() end)
  step("cvarguard", function() ns.Services.CVarGuard:Init() end) -- puts back what a crash left held (ADR-041)
  step("player", function() ns.Services.Player:Init() end)
  step("position", function() ns.Services.Position:Init() end)
  step("routes", function() ns.Services.Routes:Init() end)
  step("slash", function() ns.Slash:Init() end)
  step("integrations", function() ns.Integrations:Init() end)
  step("minimapbutton", function() ns.UI.MinimapButton:Init() end)
  step("buttonbin", function() ns.UI.ButtonBin:Init() end)
  step("pins", function() ns.UI.MinimapPins:Init() end)
  step("mapclick", function() ns.UI.MapClick:Init() end)
  step("routetrail", function() ns.UI.RouteTrail:Init() end)
  step("taxihighlight", function() ns.UI.TaxiHighlight:Init() end)
  step("navpill", function() ns.UI.NavPill:Init() end)
  step("flighttimes", function() ns.UI.FlightTimes:Init() end)
  step("modules.enable", function() ns.ModuleManager:EnableAll() end)
  ns.Util.Print(ns.L:F("LOADED", { version = ns.version }))
  step("welcome", function() ns.UI.WelcomeDialog:Init() end) -- after the loaded line: its hint follows it
  step("selftest", function() ns.UI.Diagnostics:Init() end) -- debug mode only, a moment later
end, OWNER)
