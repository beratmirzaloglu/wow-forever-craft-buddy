-- Flight times at the flight master (docs/22-FEATURE-ROUTES.md §Uçuş süreleri, ADR-066, V133): while a flight map is
-- open, each flight point's tooltip says about how long the flight there takes (user request 2026-11-13: in the
-- tooltip, not a window beside the map).
--
--   Darkshire, Duskwood
--   (the game's own lines)
--   CraftBuddy · Flight: ~2 min 40 s · 1 stop          plain when timed before; "~" an estimate
--   Stormwind > Lakeshire > Darkshire                    the game's route, when it stops on the way
--
-- A trip's time: the whole flight as measured before (Services/Routes keeps every flight's time), else the sum of
-- its hops (the client's flight paths at the flight speed, or a hop's own measured time), else a rough one from
-- the straight line. Off by default (settings.routes.flightTimes, ADR-044); only the flight map's opening is heard
-- while it is on. Blizzard's flight map is never changed: the lines are added to the tooltip its point shows (the
-- GameTooltip, owned by the point's pin or TaxiButton<slot>), only while the map is open, through a hooked OnShow.
local ADDON_NAME, ns = ...

local Theme, Util, Compat = ns.UI.Theme, ns.Util, ns.Compat
local L = ns.L
local ipairs, type, tostring, tonumber, math_floor, math_sqrt, table_sort, table_concat =
  ipairs, type, tostring, tonumber, math.floor, math.sqrt, table.sort, table.concat

local FlightTimes = {}
ns.UI.FlightTimes = FlightTimes

local OWNER = "UI.FlightTimes"
local PATH = "settings.routes.flightTimes"
FlightTimes.OTHER_ADDONS = { -- addons that show flight times of their own (only their being loaded is read)
  { name = "ForeverFlightPath", folder = "ForeverFlightPath" },
  { name = "InFlight", folder = "InFlight" },
  { name = "InFlight", folder = "InFlight_Load" },
}

---------------------------------------------------------------------------
-- Pure (no WoW API; tests/flighttimes_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
FlightTimes.Pure = Pure

Pure.FLY_SPEED = 32 -- yards a second, as the travel data's flight times (docs/22 §Süreler)
Pure.CURVE = 1.15 -- a flight path is this much longer than the straight line, for a hop the data lacks
Pure.ROUND = 5 -- an estimate is shown to this many seconds

-- seconds, source of a trip from `from` to `to` (TaxiNodes IDs) over hops { { a, b } } (IDs; {} for a direct
-- flight): "measured" (this whole flight was timed), "path" (the hops' times: flight paths or timed hops) or
-- "rough" (a hop from the straight line); nil when a hop's places are unknown.
function Pure.Trip(from, to, hops, links, flights, measured)
  local whole = measured and measured[from .. ":" .. to]
  if type(whole) == "number" and whole > 0 then return whole, "measured" end
  if #hops == 0 then hops = { { from, to } } end
  local total, source = 0, "path"
  for _, hop in ipairs(hops) do
    local a, b = hop[1], hop[2]
    local s = links and links[a] and links[a][b]
    if type(s) ~= "number" then
      local fa, fb = flights and flights[a], flights and flights[b]
      if not (fa and fb) or fa[2] ~= fb[2] then return nil end
      local dx, dy = fb[3] - fa[3], fb[4] - fa[4]
      s = math_sqrt(dx * dx + dy * dy) * Pure.CURVE / Pure.FLY_SPEED
      source = "rough"
    end
    total = total + s
  end
  return total, source
end

-- minutes, seconds of a time as shown: an estimate rounded to Pure.ROUND seconds.
function Pure.Clock(seconds, estimate)
  local s = math_floor(seconds + 0.5)
  if estimate then s = math_floor(seconds / Pure.ROUND + 0.5) * Pure.ROUND end
  if s < 1 then s = 1 end
  return math_floor(s / 60), s % 60
end

-- The rows: every reachable node with its trip, the fastest first (unknown times last, then by name).
-- map = { here, nodes } (Compat.GetTaxiMap); hopsOf(slot) -> { { fromSlot, toSlot } }; costOf(slot) -> copper.
function Pure.Rows(here, nodes, hopsOf, costOf, links, flights, measured)
  local idOf = {}
  for _, n in ipairs(nodes) do idOf[n.slot] = n.id end
  local rows = {}
  for _, n in ipairs(nodes) do
    if n.state == "reachable" and here and n.id ~= here then
      local hops, ok = {}, true
      for i, h in ipairs(hopsOf(n.slot) or {}) do
        local a, b = idOf[h[1]], idOf[h[2]]
        if not (a and b) then ok = false break end
        hops[i] = { a, b }
      end
      if not ok then hops = {} end
      local seconds, source = Pure.Trip(here, n.id, hops, links, flights, measured)
      rows[#rows + 1] = { id = n.id, slot = n.slot, name = n.name, hops = hops, seconds = seconds, source = source,
        stops = #hops > 1 and #hops - 1 or 0, cost = costOf and costOf(n.slot) or nil }
    end
  end
  table_sort(rows, function(a, b)
    if (a.seconds == nil) ~= (b.seconds == nil) then return a.seconds ~= nil end
    if a.seconds and b.seconds and a.seconds ~= b.seconds then return a.seconds < b.seconds end
    return (a.name or "") < (b.name or "")
  end)
  return rows
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------

-- "4 min 40 s", "~4 min 40 s", "45 s"
function FlightTimes.TimeText(seconds, source)
  if not seconds then return L.FLIGHT_TIME_UNKNOWN end
  local estimate = source ~= "measured"
  local m, s = Pure.Clock(seconds, estimate)
  local text
  if m == 0 then
    text = L:F("FLIGHT_TIME_S", { s = s })
  elseif s == 0 then
    text = L:F("FLIGHT_TIME_M", { m = m })
  else
    text = L:F("FLIGHT_TIME_MS", { m = m, s = s })
  end
  return estimate and L:F("FLIGHT_TIME_ABOUT", { time = text }) or text
end

local function placeName(id, fallback)
  local d = ns.Services.Routing:Data()
  local f = d and d.flights[id]
  return ns.Services.Routing.Pure.PlaceName(fallback or (f and f[1])) or ("#" .. tostring(id))
end
FlightTimes.PlaceName = placeName

-- The tooltip lines of a flight: "CraftBuddy · Flight: ~2 min 40 s · 1 stop", and the stops when there are any.
function FlightTimes.TooltipLines(row, names)
  local time = FlightTimes.TimeText(row.seconds, row.source)
  if row.stops > 0 then time = time .. L:P("FLIGHT_STOPS", row.stops) end
  local lines = { L:F("FLIGHT_TIP_TIME", { time = time }) }
  if #row.hops > 1 then
    local path = { names[row.hops[1][1]] or placeName(row.hops[1][1]) }
    for _, h in ipairs(row.hops) do path[#path + 1] = names[h[2]] or placeName(h[2]) end
    lines[2] = table_concat(path, " > ")
  end
  return lines
end

---------------------------------------------------------------------------
-- The flight points' tooltips
---------------------------------------------------------------------------

local watching, open, hooked, adding = false, false, false, false
local rows, names, bySlot = {}, {}, {} -- rows by node ID; node ID by slot

local function on()
  return ns.DB:IsReady() and ns.DB:Get(PATH) == true and not ns.Integrations:IsSafeMode()
end

-- The flight point a tooltip's owner shows: a flight map pin's node, or an old TaxiButton's slot.
function FlightTimes.NodeOf(owner)
  if type(owner) ~= "table" then return nil end
  local data = owner.taxiNodeData
  if type(data) == "table" and type(data.nodeID) == "number" then return data.nodeID end
  local name = type(owner.GetName) == "function" and owner:GetName()
  local slot = type(name) == "string" and tonumber(name:match("^TaxiButton(%d+)$"))
  return slot and bySlot[slot] or nil
end

local function addLines(tooltip)
  if adding or not open or not on() then return end
  local id = FlightTimes.NodeOf(tooltip:GetOwner())
  local row = id and rows[id]
  if not row then return end
  adding = true
  local r, g, b = Theme.color("accent")
  local mr, mg, mb = Theme.color("text.secondary")
  for i, line in ipairs(FlightTimes.TooltipLines(row, names)) do
    if i == 1 then ns.UI.Tooltip.AddForeignLine(tooltip, line, r, g, b) else ns.UI.Tooltip.AddForeignLine(tooltip, line, mr, mg, mb, true) end
  end
  tooltip:Show() -- resizes to the new lines
  adding = false
end

-- Reads the open flight map: every reachable flight from here and its time.
function FlightTimes:Update()
  if not open then return end
  local here, nodes = Compat.GetTaxiMap()
  rows, names, bySlot = {}, {}, {}
  if not nodes then return end
  for _, n in ipairs(nodes) do
    names[n.id] = ns.Services.Routing.Pure.PlaceName(n.name)
    bySlot[n.slot] = n.id
  end
  local data = ns.Services.Routing:Data()
  for _, r in ipairs(Pure.Rows(here, nodes, Compat.GetTaxiHops, Compat.GetTaxiCost, data and data.links,
    data and data.flights, ns.Services.Routes.Measured())) do
    r.name = names[r.id]
    rows[r.id] = r
  end
end

local function opened()
  open = true
  if not hooked and type(GameTooltip) == "table" and type(GameTooltip.HookScript) == "function" then
    hooked = true
    GameTooltip:HookScript("OnShow", function(self) Util.SafeCallAs("ui:flighttimes", addLines, self) end)
  end
  Util.SafeCallAs("ui:flighttimes", FlightTimes.Update, FlightTimes)
end

local function closed()
  open = false
  rows, names, bySlot = {}, {}, {}
end

-- Follows the setting and safe mode: hears the flight map open and close only while it is on.
function FlightTimes:Refresh()
  if on() and not watching then
    watching = true
    ns.Events:On("TAXIMAP_OPENED", opened, OWNER)
    ns.Events:On("TAXIMAP_CLOSED", closed, OWNER)
  elseif not on() and watching then
    watching = false
    ns.Events:OffAll(OWNER)
    closed()
  end
end

function FlightTimes:Init()
  ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if path == "*" or path == PATH or path == "settings.routes" then FlightTimes:Refresh() end
  end, OWNER .. ".settings")
  ns.Bus:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", function() FlightTimes:Refresh() end, OWNER .. ".settings")
  self:Refresh()
end

-- Names of the loaded addons with flight times of their own, each once (the setting's notice).
function FlightTimes:OtherAddons()
  local found, seen = {}, {}
  for _, addon in ipairs(FlightTimes.OTHER_ADDONS) do
    if not seen[addon.name] and Compat.IsAddOnLoaded(addon.folder) then
      found[#found + 1] = addon.name
      seen[addon.name] = true
    end
  end
  return found
end

-- Tests: the flights of the open map by node ID.
function FlightTimes:GetRows()
  return rows
end
