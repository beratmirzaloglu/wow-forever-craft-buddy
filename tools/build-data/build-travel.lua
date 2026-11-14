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
      out.flights[id] = { f.name, f.continent, f.wx, f.wy, ui, x, y, f = f.f }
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
        stops[k] = { s.continent, s.wx, s.wy, ui, x, y, name }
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
    if not ui then problem(("fixed ride %d stop %d: on no zone map"):format(id, k)) else stops[k] = { s[1], s[2], s[3], ui, x, y, s[4] } end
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
  "-- [TaxiNodes.ID] = { name, continent, world X, world Y, uiMapID, x, y, f = \"A\" | \"H\" | \"AH\" }",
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
lines[#lines + 1] = "-- stops: { continent, world X, world Y, uiMapID, x, y, name }; legs[i]: seconds from stop i to the next"
lines[#lines + 1] = "transports = {"
for _, t in ipairs(out.transports) do
  lines[#lines + 1] = "  " .. Literal.Of(t, "  ") .. ","
end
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
