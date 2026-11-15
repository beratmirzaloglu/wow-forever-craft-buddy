-- The route planner's data (docs/22-FEATURE-ROUTES.md §Veri, ADR-033):
-- the Forever client's taxi tables (tools/build-data/forever/) -> CraftBuddy/Data/Travel/Generated.lua.
--
--   lua tools/build-data/build-travel.lua [--out CraftBuddy/Data/Travel/Generated.lua] [--report tools/out] [--force]
--
-- Refresh the client tables first when the client changed: node tools/build-data/forever-tables.js.
-- Writes tools/out/travel-report.md every run. Generated.lua is written only when the acceptance checks pass
-- (or with --force).

local here = (arg and arg[0] or "tools/build-data/build-travel.lua"):match("^(.*[/\\])") or "./"
local root = here .. "../../"

local CSV = assert(loadfile(here .. "csv.lua"))()
local Travel = assert(loadfile(here .. "travel.lua"))()
local Literal = assert(loadfile(here .. "literal.lua"))()
local manual = assert(loadfile(here .. "travel_manual.lua"))()
local art = assert(loadfile(here .. "forever/build.lua"))() -- the client build the tables come from

local MAX_BYTES = 40 * 1024 -- docs/22 §Performans: ~20 KB
local NAME_RADIUS = 600 -- yards: a dock this close to a flight point takes its place name

local opts = { out = root .. "CraftBuddy/Data/Travel/Generated.lua", report = root .. "tools/out" }
do
  local i = 1
  while i <= #arg do
    local a = arg[i]
    if a == "--force" then
      opts.force = true
    elseif a:match("^%-%-") then
      opts[a:sub(3)] = assert(arg[i + 1], "missing value for " .. a)
      i = i + 1
    end
    i = i + 1
  end
end

local function readCsv(name) return CSV.Read(here .. "forever/" .. name .. ".csv") end

local nodes = readCsv("TaxiNodes")
local paths = readCsv("TaxiPath")
local pathPoints = Travel.PathPoints(readCsv("TaxiPathNode"))
local assignments = readCsv("UiMapAssignment")
local types, mapNames = {}, {}
for _, m in ipairs(readCsv("UiMap")) do
  types[tonumber(m.ID)] = tonumber(m.Type)
  mapNames[tonumber(m.ID)] = m.Name_lang
end

-- Zones for walking (travel_manual.lua walk): boxes, the cities merged into their zone, the gates between zones
local zones, zoneByName = Travel.Zones(assignments, types, mapNames, manual.walk.merge)
local function zoneOf(ui) -- a map's walking zone: itself, or the zone its city is a part of
  local name = mapNames[ui]
  local merged = name and manual.walk.merge[name]
  if merged then return zoneByName[merged] end
  return zones[ui] and ui or nil
end

local report = { "# Travel data report", "", "Source: Forever client " .. art.build .. " (" .. os.date("%Y-%m-%d") .. ")", "" }
local problems = {}
local function problem(text) problems[#problems + 1] = text end

---------------------------------------------------------------------------
-- Flight points and flights
---------------------------------------------------------------------------

local flights = Travel.Flights(nodes, manual.skipFlights)
local links = Travel.Links(paths, pathPoints, flights)

local linked = {}
for from, to in pairs(links) do
  linked[from] = true
  for id in pairs(to) do linked[id] = true end
end

local out = { flights = {}, links = links, transports = {} }
local flightCount, linkCount = 0, 0
for id, f in pairs(flights) do
  if not linked[id] then
    problem(("flight point %d %s: no flight from or to it, left out"):format(id, f.name))
  else
    local ui, x, y = Travel.MapPos(assignments, types, f.continent, f.wx, f.wy)
    if not ui then
      problem(("flight point %d %s: on no zone map"):format(id, f.name))
    else
      out.flights[id] = { f.name, f.continent, f.wx, f.wy, ui, x, y, f = f.f,
        z = Travel.FlightZone(zones, zoneByName, f.name, f.continent, f.wx, f.wy) }
      if not out.flights[id].z then problem(("flight point %d %s: in no zone"):format(id, f.name)) end
      flightCount = flightCount + 1
    end
  end
end
for from, to in pairs(links) do
  for id in pairs(to) do
    if out.flights[from] and out.flights[id] then linkCount = linkCount + 1 else to[id] = nil end
  end
  if next(to) == nil then links[from] = nil end
end

---------------------------------------------------------------------------
-- Boats, zeppelins, airships
---------------------------------------------------------------------------

-- A dock's name: the nearest flight point's place ("Menethil Harbor, Wetlands" -> "Menethil Harbor"), else the map's.
local function placeName(continent, wx, wy, ui)
  local best, bestD
  for _, f in pairs(out.flights) do
    if f[2] == continent then
      local d = math.sqrt((f[3] - wx) ^ 2 + (f[4] - wy) ^ 2)
      if d <= NAME_RADIUS and (not bestD or d < bestD) then best, bestD = f[1], d end
    end
  end
  return best and (best:match("^(.-),") or best) or mapNames[ui]
end

local transportIds = {}
for id in pairs(manual.transports) do transportIds[#transportIds + 1] = id end
table.sort(transportIds)

for _, id in ipairs(transportIds) do
  local m = manual.transports[id]
  local points = pathPoints[id]
  local t = points and Travel.Transport(points)
  if not t then
    problem(("transport %d: %s"):format(id, points and "fewer than two stops" or "no such path"))
  else
    local stops = {}
    for k, s in ipairs(t.stops) do
      local prefer = m.maps and m.maps[k]
      local ui, x, y = Travel.MapPos(assignments, types, s.continent, s.wx, s.wy, prefer)
      if not ui then
        problem(("transport %d stop %d: on no zone map"):format(id, k))
      else
        if prefer == nil and (x < 0 or x > 100 or y < 0 or y > 100) then
          problem(("transport %d stop %d: %.1f, %.1f off map %d"):format(id, k, x, y, ui))
        end
        local name = (m.names and m.names[k]) or placeName(s.continent, s.wx, s.wy, ui)
        local z = zoneOf(ui) or Travel.ZoneAt(zones, s.continent, s.wx, s.wy)
        if not z then problem(("transport %d stop %d: in no zone"):format(id, k)) end
        stops[k] = { s.continent, s.wx, s.wy, ui, x, y, name, z }
      end
    end
    if #stops == #t.stops then
      out.transports[#out.transports + 1] = { id = id, kind = m.kind, f = m.f, cycle = t.cycle, stops = stops,
        legs = t.legs }
      local names = {}
      for k, s in ipairs(stops) do names[k] = ("%s (%s %.1f, %.1f)"):format(s[7], mapNames[s[4]] or s[4], s[5], s[6]) end
      report[#report + 1] = ("- **%d** %s%s, %d s around: %s; legs %s"):format(id, m.kind, m.f and (" " .. m.f) or "",
        t.cycle, table.concat(names, " → "), table.concat(t.legs, ", "))
    end
  end
end

-- Rides by hand (travel_manual.lua fixed): the Deeprun Tram.
local fixedIds = {}
for id in pairs(manual.fixed or {}) do fixedIds[#fixedIds + 1] = id end
table.sort(fixedIds)
for _, id in ipairs(fixedIds) do
  local m = manual.fixed[id]
  local stops = {}
  for k, s in ipairs(m.stops) do
    local ui, x, y = Travel.MapPos(assignments, types, s[1], s[2], s[3])
    if not ui then
      problem(("fixed ride %d stop %d: on no zone map"):format(id, k))
    else
      stops[k] = { s[1], s[2], s[3], ui, x, y, s[4], zoneOf(ui) or Travel.ZoneAt(zones, s[1], s[2], s[3]) }
    end
  end
  if #stops == #m.stops then
    out.transports[#out.transports + 1] = { id = id, kind = m.kind, f = m.f, cycle = m.cycle, stops = stops, legs = m.legs }
    report[#report + 1] = ("- **%d** %s (by hand): %s"):format(id, m.kind, table.concat((function()
      local names = {}
      for k, s in ipairs(stops) do names[k] = ("%s (%s %.1f, %.1f)"):format(s[7], mapNames[s[4]] or s[4], s[5], s[6]) end
      return names
    end)(), " → "))
  end
end

---------------------------------------------------------------------------
-- Walking: zones and the gates between them
---------------------------------------------------------------------------

local walk = { zones = {}, merge = {}, islands = {}, gates = {} }
local gated = {}
for i, g in ipairs(manual.walk.gates) do
  local a, b = zoneByName[g[1]], zoneByName[g[2]]
  local c, wx, wy
  if g[3] == "world" then
    c = a and zones[a][1]
    wx, wy = g[4], g[5]
  else
    local at = zoneByName[g[3]]
    if at then c, wx, wy = Travel.WorldPos(zones[at], g[4], g[5]) end
  end
  if not (a and b and c) then
    problem(("walk gate %d (%s / %s): unknown zone"):format(i, tostring(g[1]), tostring(g[2])))
  elseif zones[a][1] ~= c or zones[b][1] ~= c then
    problem(("walk gate %d (%s / %s): zones on two continents"):format(i, g[1], g[2]))
  else
    -- the gate lies on the border: in (or just off) both zones' boxes
    for _, z in ipairs({ a, b }) do
      if not Travel.InBox(zones[z], wx, wy, 0.02) then
        problem(("walk gate %d (%s / %s): off %s's box"):format(i, g[1], g[2], zones[z][6]))
      end
    end
    local at = g[3] == "world" and a or zoneByName[g[3]]
    local ui, x, y = Travel.MapPos(assignments, types, c, wx, wy, at)
    wx, wy = math.floor(wx * 10 + 0.5) / 10, math.floor(wy * 10 + 0.5) / 10
    walk.gates[#walk.gates + 1] = { a, b, c, wx, wy, ui, x, y, g[6] }
    gated[a], gated[b] = true, true
    report[#report + 1] = ("- gate %s / %s%s: %s %.1f, %.1f"):format(g[1], g[2], g[6] and (" (" .. g[6] .. ")") or "",
      mapNames[ui] or ui, x, y)
  end
end
for city, zone in pairs(manual.walk.merge) do
  local cityUi, zoneUi
  for ui, name in pairs(mapNames) do if name == city and types[ui] == 3 then cityUi = ui end end
  zoneUi = zoneByName[zone]
  if cityUi and zoneUi then walk.merge[cityUi] = zoneUi else problem("walk merge " .. city .. ": unknown map") end
end
for _, name in ipairs(manual.walk.islands) do
  local ui = zoneByName[name]
  if ui then walk.islands[ui] = true else problem("walk island " .. name .. ": unknown zone") end
end
for ui, z in pairs(zones) do
  if gated[ui] or walk.islands[ui] then
    walk.zones[ui] = { z[1], math.floor(z[2] + 0.5), math.floor(z[3] + 0.5), math.floor(z[4] + 0.5),
      math.floor(z[5] + 0.5), z[6] }
  end
end
for ui, z in pairs(zones) do
  if not walk.zones[ui] and (z[1] == 0 or z[1] == 1) then
    problem(("zone %s (%d): no walk gate, walking there stays straight"):format(z[6], ui))
  end
end
out.walk = walk

out.meta = { client = art.build, built = os.date("%Y-%m-%d"), flights = flightCount, links = linkCount,
  transports = #out.transports }

---------------------------------------------------------------------------
-- Generated.lua
---------------------------------------------------------------------------

local function sortedKeys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys)
  return keys
end

local lines = {
  "-- Generated by tools/build-data/build-travel.lua. Do not edit by hand.",
  ("-- Forever client %s, %s: %d flight points, %d flights, %d boats, zeppelins and airships"):format(
    art.build, out.meta.built, flightCount, linkCount, #out.transports),
  "-- Shape: docs/22-FEATURE-ROUTES.md §Veri. Built lazily: ns.Data.LoadTravel() returns fresh tables.",
  "local _, ns = ...",
  "ns.Data = ns.Data or {}",
  "",
  "function ns.Data.LoadTravel()",
  "return {",
  "meta = " .. Literal.Of(out.meta) .. ",",
  "-- [TaxiNodes.ID] = { name, continent, world X, world Y, uiMapID, x, y, f = \"A\" | \"H\" | \"AH\", z = zone }",
  "flights = {",
}
for _, id in ipairs(sortedKeys(out.flights)) do
  lines[#lines + 1] = ("  [%d] = %s,"):format(id, Literal.Of(out.flights[id]))
end
lines[#lines + 1] = "},"
lines[#lines + 1] = "-- [from] = { [to] = seconds }: direct flights"
lines[#lines + 1] = "links = {"
for _, from in ipairs(sortedKeys(links)) do
  lines[#lines + 1] = ("  [%d] = %s,"):format(from, Literal.Of(links[from]))
end
lines[#lines + 1] = "},"
lines[#lines + 1] = "-- stops: { continent, world X, world Y, uiMapID, x, y, name, zone }; legs[i]: seconds from stop i to the next"
lines[#lines + 1] = "transports = {"
for _, t in ipairs(out.transports) do
  lines[#lines + 1] = "  " .. Literal.Of(t, "  ") .. ","
end
lines[#lines + 1] = "},"
lines[#lines + 1] = "-- walking between zones (docs/22 §Yürüme): zones [uiMapID] = { continent, min X, min Y, max X, max Y, name },"
lines[#lines + 1] = "-- merge [city] = zone, islands, gates { zone, zone, continent, world X, world Y, uiMapID, x, y, place name or nil }"
lines[#lines + 1] = "walk = {"
lines[#lines + 1] = "  zones = {"
for _, ui in ipairs(sortedKeys(walk.zones)) do
  lines[#lines + 1] = ("    [%d] = %s,"):format(ui, Literal.Of(walk.zones[ui]))
end
lines[#lines + 1] = "  },"
lines[#lines + 1] = "  merge = " .. Literal.Of(walk.merge) .. ","
lines[#lines + 1] = "  islands = " .. Literal.Of(walk.islands) .. ","
lines[#lines + 1] = "  gates = {"
for _, g in ipairs(walk.gates) do
  lines[#lines + 1] = "    " .. Literal.Of(g) .. ","
end
lines[#lines + 1] = "  },"
lines[#lines + 1] = "},"
lines[#lines + 1] = "}"
lines[#lines + 1] = "end"
lines[#lines + 1] = ""
local text = table.concat(lines, "\n")

---------------------------------------------------------------------------
-- Checks, report, write
---------------------------------------------------------------------------

local checks = {}
local function check(ok, text) checks[#checks + 1] = { ok = ok and true or false, text = text } end
local function flightNamed(prefix)
  for id, f in pairs(out.flights) do
    if f[1]:sub(1, #prefix) == prefix then return id, f end
  end
end
local westfall = select(2, flightNamed("Sentinel Hill"))
check(westfall and westfall[5] == 1436 and math.abs(westfall[6] - 56.6) <= 0.2 and math.abs(westfall[7] - 52.7) <= 0.2,
  ("Sentinel Hill is at Westfall 56.6, 52.7 (%s)"):format(westfall and ("%d %.1f, %.1f"):format(westfall[5], westfall[6], westfall[7]) or "missing"))
local ironforge, menethil = flightNamed("Ironforge"), flightNamed("Menethil Harbor")
check(ironforge and menethil and links[ironforge] and links[ironforge][menethil],
  "a direct flight from Ironforge to Menethil Harbor")
local theramoreBoat
for _, t in ipairs(out.transports) do if t.id == 292 then theramoreBoat = t end end
check(theramoreBoat and #theramoreBoat.stops == 2 and theramoreBoat.stops[1][4] == 1437 and theramoreBoat.stops[2][4] == 1445,
  "the Menethil Harbor <-> Theramore boat stops in Wetlands and Dustwallow Marsh")
check(flightCount >= 60, ("at least 60 flight points (%d)"):format(flightCount))
check(#out.transports == #transportIds + #fixedIds, ("every transport in travel_manual.lua (%d of %d)"):format(#out.transports,
  #transportIds + #fixedIds))
check(#text <= MAX_BYTES, ("Generated.lua at most %d KB (%.1f KB)"):format(MAX_BYTES / 1024, #text / 1024))

report[#report + 1] = ""
report[#report + 1] = ("Totals: %d flight points, %d flights, %d transports, %.1f KB"):format(flightCount, linkCount,
  #out.transports, #text / 1024)
report[#report + 1] = ""
report[#report + 1] = "## Checks"
local passed = true
for _, c in ipairs(checks) do
  report[#report + 1] = ("- [%s] %s"):format(c.ok and "x" or " ", c.text)
  passed = passed and c.ok
end
report[#report + 1] = ""
report[#report + 1] = "## To look at"
for _, p in ipairs(problems) do report[#report + 1] = "- " .. p end
if #problems == 0 then report[#report + 1] = "- nothing" end

local fh = assert(io.open(opts.report .. "/travel-report.md", "wb"))
fh:write(table.concat(report, "\n"), "\n")
fh:close()

for _, c in ipairs(checks) do print((c.ok and "ok   " or "FAIL ") .. c.text) end
print(#problems .. " things to look at, see " .. opts.report .. "/travel-report.md")
if passed or opts.force then
  fh = assert(io.open(opts.out, "wb"))
  fh:write(text)
  fh:close()
  print("wrote " .. opts.out .. (passed and "" or " (forced)"))
else
  print("not written: checks failed")
  os.exit(1)
end
