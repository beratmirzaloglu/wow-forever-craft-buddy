-- In-game checks for the test plan (docs/09-TESTING.md):
--   /craftbuddy debug selftest                one ✓/✗ line per startup check (§2); also runs by
--                                         itself after login and /reload in debug mode
--   /craftbuddy debug perf [seconds | stop]   CraftBuddy's own work per frame over 60 s (§4, P10-2)
--
-- Debug only. Compat flag names and source names ("minimappins:update") are code identifiers and
-- printed as they are.
local ADDON_NAME, ns = ...

local Theme, Util = ns.UI.Theme, ns.Util
local L = ns.L
local ipairs, tonumber, tostring, pcall, select = ipairs, tonumber, tostring, pcall, select
local math_floor, string_format, table_concat = math.floor, string.format, table.concat

local Diagnostics = {}
ns.UI.Diagnostics = Diagnostics

Diagnostics.INTERFACE = 16001 -- CraftBuddy.toc "## Interface" (tests/selftest_spec.lua keeps them equal)
-- Compat flags without which positions and waypoints cannot work; the others only turn a feature off.
Diagnostics.REQUIRED_APIS = { "BestMapForUnit", "PlayerMapPosition", "WorldPosition", "Timer" }
Diagnostics.AUTO_DELAY = 2 -- seconds after login before the debug-mode self-test

-- ✓ / ✗ for chat lines: the chat font has no check mark glyph, so CraftBuddy's own icons, tinted.
local ICON_SIZE = 64 -- check.tga, close.tga
local function mark(ok)
  local r, g, b = Theme.color(ok and "success" or "danger")
  local function byte(v) return math_floor(v * 255 + 0.5) end
  return string_format("|T%s:0:0:0:0:%d:%d:0:%d:0:%d:%d:%d:%d|t", Theme.texture(ok and "check" or "close"),
    ICON_SIZE, ICON_SIZE, ICON_SIZE, ICON_SIZE, byte(r), byte(g), byte(b))
end
Diagnostics.Mark = mark

local function printCheck(ok, text)
  Util.Print("  " .. mark(ok) .. " " .. text)
end

---------------------------------------------------------------------------
-- /craftbuddy debug selftest
-- Each check returns ok, text.
---------------------------------------------------------------------------

local checks = {}

function checks.interface()
  local interface = GetBuildInfo and select(4, GetBuildInfo())
  if interface == Diagnostics.INTERFACE then return true, L:F("SELFTEST_INTERFACE", { interface = interface }) end
  return false, L:F("SELFTEST_INTERFACE_OTHER", { interface = interface or "?", expected = Diagnostics.INTERFACE })
end

function checks.compat()
  local Compat = ns.Compat
  if not Compat.probed then Compat:Probe() end
  local available, total, missing = Compat:Summary()
  local ok = true
  for _, name in ipairs(Diagnostics.REQUIRED_APIS) do
    if not Compat.has[name] then ok = false end
  end
  return ok, L:F(#missing > 0 and "SELFTEST_COMPAT_MISSING" or "SELFTEST_COMPAT", {
    available = available, total = total, list = table_concat(missing, L.LIST_COMMA),
  })
end

local REASON_KEYS = { instance = "LOCATION_REASON_INSTANCE", unknown = "LOCATION_REASON_UNKNOWN" }

function checks.position()
  local Position = ns.Services.Position
  Position:Update()
  local pos = Position:Get()
  if pos and pos.live then
    return true, L:F("SELFTEST_POSITION_LIVE", { mapID = pos.uiMapID, coords = Util.FormatCoords(pos.x, pos.y) })
  end
  local reason = REASON_KEYS[Position:GetUnavailableReason()] or "LOCATION_REASON_UNKNOWN"
  return false, L:F("SELFTEST_POSITION_NOT_LIVE", { reason = L[reason] })
end

-- A waypoint (TomTom, Blizzard or CraftBuddy's own), unless the player chose chat coordinates.
function checks.waypoint()
  local provider = ns.Services.Waypoints:GetProviderName()
  local ok = provider ~= "None" or ns.DB:Get("settings.waypointProvider") == "none"
  return ok, L:F("SELFTEST_WAYPOINT", { provider = L["WAYPOINT_PROVIDER_" .. provider:upper()] })
end

Diagnostics.CHECKS = { "interface", "compat", "position", "waypoint" }

-- Prints the self-test; returns how many checks passed, and how many ran.
function Diagnostics:SelfTest()
  Util.Print(L.SELFTEST_HEADER)
  local passed = 0
  for _, id in ipairs(self.CHECKS) do
    local ran, ok, text = pcall(checks[id])
    if not ran then ok, text = false, L:F("SELFTEST_CHECK_ERROR", { check = id, error = tostring(ok) }) end
    if ok then passed = passed + 1 end
    printCheck(ok, text)
  end
  return passed, #self.CHECKS
end

-- PLAYER_LOGIN (Bootstrap): in debug mode the self-test runs by itself once the world is in.
function Diagnostics:Init()
  if ns.DB:Get("settings.debug") ~= true then return end
  C_Timer.After(self.AUTO_DELAY, function() Util.SafeCallAs("selftest", self.SelfTest, self) end)
end

ns.Slash:RegisterDebug("selftest", function() Diagnostics:SelfTest() end)

---------------------------------------------------------------------------
-- /craftbuddy debug perf
---------------------------------------------------------------------------

local function ms(value)
  return Util.FormatNumber(value, 3)
end

-- What the budget depends on, as it is now.
local function perfContext()
  return L:F("DEBUG_PERF_CONTEXT", {
    window = L[ns.UI.MainFrame:IsShown() and "DEBUG_PERF_WINDOW_OPEN" or "DEBUG_PERF_WINDOW_CLOSED"],
  })
end

local function perfReport(result)
  local Perf = ns.Services.Perf
  if result.frames == 0 then
    Util.Print(L.DEBUG_PERF_NO_FRAMES)
    return
  end
  Util.Print(L:F("DEBUG_PERF_RESULT", {
    seconds = Util.FormatNumber(result.seconds), frames = Util.FormatNumber(result.frames),
    avg = ms(result.avgMs), worst = ms(result.worstMs),
  }))
  Util.Print(perfContext())
  local ok = Perf.Pure.WithinBudget(result)
  printCheck(ok, L:F(ok and "DEBUG_PERF_BUDGET_OK" or "DEBUG_PERF_BUDGET_OVER", { budget = ms(Perf.BUDGET_MS) }))
  if #result.top > 0 then
    local parts = {}
    for i, s in ipairs(result.top) do
      parts[i] = L:F("DEBUG_PERF_SOURCE", {
        name = s.name ~= "" and s.name or L.DEBUG_PERF_UNNAMED, ms = ms(s.perFrame), calls = Util.FormatNumber(s.calls),
      })
    end
    Util.Print(L:F("DEBUG_PERF_TOP", { list = table_concat(parts, L.LIST_COMMA) }))
  end
end

ns.Slash:RegisterDebug("perf", function(arg)
  local Perf = ns.Services.Perf
  arg = (arg or ""):lower()
  if arg == "stop" then
    if not Perf:Stop() then Util.Print(L.DEBUG_PERF_NOT_RUNNING) end
    return
  end
  if Perf:IsRunning() then
    Util.Print(L:F("DEBUG_PERF_RUNNING", { seconds = Util.FormatNumber(Perf:GetRemaining()) }))
    return
  end
  local seconds = tonumber(arg)
  if arg ~= "" and not (seconds and seconds > 0) then
    Util.Print(L.DEBUG_PERF_USAGE)
    return
  end
  Perf:Start(seconds, perfReport)
  Util.Print(L:F("DEBUG_PERF_STARTED", { seconds = Util.FormatNumber(seconds or Perf.DURATION) }))
  Util.Print(perfContext())
end)
