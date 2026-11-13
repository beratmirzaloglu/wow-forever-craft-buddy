-- Flight times at the flight master (docs/22-FEATURE-ROUTES.md §Uçuş süreleri, ADR-066, V133): while a flight map is
-- open, a small CraftBuddy window beside it lists where the player can fly from here and about how long each flight
-- takes, the fastest first.
--
--   ┌ CraftBuddy · Flight times ─────────────┐
--   │ From Stormwind                      │
--   │ Sentinel Hill               1 min 13 s │   a time the game was seen to take (measured): plain
--   │ Lakeshire                  ~2 min 05 s │   from the flight path's length: "~"
--   │ Darkshire · 1 stop         ~4 min 40 s │   the game's own route (its stops, as its map draws them)
--   │ ~ estimate · CraftBuddy times every flight │
--   └─────────────────────────────────────┘
--
-- A trip's time: the whole flight as measured before (Services/Routes keeps every flight's time), else the sum of
-- its hops (the client's flight paths at the flight speed, or a hop's own measured time), else a rough one from
-- the straight line. The row's tooltip names the stops, each hop's time, the cost and where the time comes from.
-- Off by default (settings.routes.flightTimes, ADR-044); only the flight map's opening is heard while it is on.
-- Blizzard's flight map is never touched: the window is only placed next to it.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, type, tostring, math_floor, math_min, math_sqrt, table_sort, table_concat =
  ipairs, type, tostring, math.floor, math.min, math.sqrt, table.sort, table.concat

local FlightTimes = {}
ns.UI.FlightTimes = FlightTimes

local NAME = "CraftBuddyFlightTimes"
local OWNER, OPEN_OWNER = "UI.FlightTimes", "UI.FlightTimes.open"
local PATH = "settings.routes.flightTimes"
FlightTimes.WINDOWS = { "FlightMapFrame", "TaxiFrame" } -- the client's flight map, whichever it opens
FlightTimes.DEFAULT_PLACE = { point = "CENTER", relPoint = "CENTER", x = 380, y = 60 }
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

local SOURCE_LINE = {
  measured = { "FLIGHT_SOURCE_MEASURED", "success" },
  path = { "FLIGHT_SOURCE_PATH", "text.muted" },
  rough = { "FLIGHT_SOURCE_ROUGH", "warning" },
}

-- The row's tooltip lines.
function FlightTimes.TipLines(row, names)
  local lines = { { row.name or placeName(row.id), "text.primary" } }
  local links = (ns.Services.Routing:Data() or {}).links or {}
  if #row.hops > 1 then
    local path = { names[row.hops[1][1]] or placeName(row.hops[1][1]) }
    for _, h in ipairs(row.hops) do path[#path + 1] = names[h[2]] or placeName(h[2]) end
    lines[#lines + 1] = { table_concat(path, " > "), "text.secondary", wrap = true }
    for _, h in ipairs(row.hops) do
      local s = links[h[1]] and links[h[1]][h[2]]
      lines[#lines + 1] = { L:F("FLIGHT_TIP_HOP", { from = names[h[1]] or placeName(h[1]), to = names[h[2]] or placeName(h[2]) }),
        "text.muted", right = s and FlightTimes.TimeText(s, "path") or L.FLIGHT_TIME_UNKNOWN, rightToken = "text.secondary" }
    end
  end
  if row.cost and row.cost > 0 then
    lines[#lines + 1] = { L:F("FLIGHT_TIP_COST", { cost = Compat.CoinText(row.cost) }), "text.secondary" }
  end
  local source = SOURCE_LINE[row.source]
  if source then lines[#lines + 1] = { L[source[1]], source[2], wrap = true } end
  return lines
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local frame
local watching, open = false, false
local rows, names = {}, {}

local function on()
  return ns.DB:IsReady() and ns.DB:Get(PATH) == true and not ns.Integrations:IsSafeMode()
end

local function fontString(parent, token, color, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  Widgets.TextColor(fs, color)
  return fs
end

local function newRow(i)
  local row = CreateFrame("Frame", nil, frame)
  row:SetHeight(Theme.size.rowCompact)
  row.time = fontString(row, "numeric", "text.secondary", "RIGHT")
  row.time:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  row.name = fontString(row, "body", "text.primary")
  row.name:SetPoint("LEFT", row, "LEFT", 0, 0)
  row.name:SetPoint("RIGHT", row.time, "LEFT", -Theme.space[2], 0)
  row:EnableMouse(true)
  UI.Tooltip:Attach(row, function()
    if not row.entry then return nil end
    return FlightTimes.TipLines(row.entry, names)
  end, "ANCHOR_RIGHT")
  frame.rows[i] = row
  return row
end

local function build()
  local space = Theme.space
  frame = UI.Panel:Create(UIParent, { variant = "window", name = NAME })
  frame:Hide()
  frame:SetFrameStrata("HIGH")
  frame:SetClampedToScreen(true)
  frame:SetWidth(Theme.size.flightWidth)
  frame.title = fontString(frame, "strong", "text.primary")
  frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -space[3])
  frame.title:SetPoint("RIGHT", frame, "RIGHT", -space[3], 0)
  UI.Text.Set(frame.title, "FLIGHT_TITLE")
  frame.from = fontString(frame, "caption", "text.secondary")
  frame.note = fontString(frame, "caption", "text.muted")
  frame.note:SetWordWrap(true)
  frame.rows = {}
end

-- Beside the flight map the client opened, else in the middle right.
local function place()
  frame:ClearAllPoints()
  local window
  for _, name in ipairs(FlightTimes.WINDOWS) do
    local w = Compat.GetUIFrame({ name })
    if w and w.IsShown and w:IsShown() then
      window = w
      break
    end
  end
  if window then
    frame:SetPoint("TOPLEFT", window, "TOPRIGHT", Theme.space[2], 0)
  else
    local p = FlightTimes.DEFAULT_PLACE
    frame:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
  end
end

local function paint(here)
  local space = Theme.space
  local y = space[3] + Widgets.TextHeight(frame.title) + space[1]
  frame.from:SetText(here and L:F("FLIGHT_FROM", { place = names[here] or placeName(here) }) or "")
  frame.from:ClearAllPoints()
  frame.from:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -y)
  frame.from:SetPoint("RIGHT", frame, "RIGHT", -space[3], 0)
  y = y + Widgets.TextHeight(frame.from) + space[2]
  local shown = math_min(#rows, Theme.size.flightRows)
  for i = 1, shown do
    local e = rows[i]
    local row = frame.rows[i] or newRow(i)
    row.entry = e
    local name = e.name or placeName(e.id)
    if e.stops > 0 then name = name .. Theme.wrap("text.muted", L:P("FLIGHT_STOPS", e.stops)) end
    row.name:SetText(name)
    row.time:SetText(FlightTimes.TimeText(e.seconds, e.source))
    Widgets.TextColor(row.time, e.source == "measured" and "text.primary" or "text.secondary")
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -y)
    row:SetPoint("RIGHT", frame, "RIGHT", -space[3], 0)
    row:Show()
    y = y + Theme.size.rowCompact
  end
  for i = shown + 1, #frame.rows do
    frame.rows[i].entry = nil
    frame.rows[i]:Hide()
  end
  local note
  if #rows == 0 then
    note = L.FLIGHT_NONE
  elseif #rows > shown then
    note = L:P("FLIGHT_MORE", #rows - shown) .. " · " .. L.FLIGHT_LEGEND
  else
    note = L.FLIGHT_LEGEND
  end
  frame.note:SetText(note)
  frame.note:ClearAllPoints()
  frame.note:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -(y + space[1]))
  frame.note:SetPoint("RIGHT", frame, "RIGHT", -space[3], 0)
  y = y + space[1] + Widgets.TextHeight(frame.note)
  frame:SetHeight(y + space[3])
end

-- Reads the open flight map and shows the window; nothing when the client gives no map.
function FlightTimes:Update()
  if not open then return end
  local here, nodes = Compat.GetTaxiMap()
  if not nodes then
    if frame then frame:Hide() end
    return
  end
  names = {}
  for _, n in ipairs(nodes) do names[n.id] = ns.Services.Routing.Pure.PlaceName(n.name) end
  local data = ns.Services.Routing:Data()
  rows = Pure.Rows(here, nodes, Compat.GetTaxiHops, Compat.GetTaxiCost, data and data.links, data and data.flights,
    ns.Services.Routes.Measured())
  for _, r in ipairs(rows) do r.name = names[r.id] end
  if not frame then build() end
  paint(here)
  place()
  frame:Show()
end

local function update()
  Util.SafeCallAs("ui:flighttimes", FlightTimes.Update, FlightTimes)
end

local function opened()
  open = true
  ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", update, OPEN_OWNER)
  C_Timer.After(0, update) -- after the client has shown its flight map, to sit beside it
end

local function closed()
  open = false
  ns.Bus:UnlistenAll(OPEN_OWNER)
  if frame then
    if UI.Tooltip:IsOwnedBy(frame) then UI.Tooltip:Hide() end
    frame:Hide()
  end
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

-- Tests: the window and its rows.
function FlightTimes:GetFrame()
  return frame
end

function FlightTimes:GetRows()
  return rows
end
