-- Travel data for the route planner (docs/22-FEATURE-ROUTES.md §Veri, ADR-033): flight points, direct flights and
-- the boats', zeppelins' and airships' stops, from the Forever client's taxi tables. Pure Lua 5.1: build-travel.lua
-- passes the CSV records in, tests/traveldata_spec.lua small tables.
--
-- World positions as the client keeps them: X north, Y west, per continent (Map.ID). A map position on a uiMap is
-- x = (maxY - Y) / (maxY - minY), y = (maxX - X) / (maxX - minX) of the map's box (UiMapAssignment).

local Travel = {}

Travel.FLIGHT_SPEED = 32 -- yards a second on a flight path (Stormwind -> Sentinel Hill: 2329 yd in ~73 s)
Travel.TRANSPORT_SPEED = 25 -- yards a second on a boat, zeppelin or airship
Travel.LOADING = 30 -- seconds a loading screen adds when a transport changes continents
Travel.MAP_TYPES = { [3] = true, [4] = true, [5] = true, [6] = true } -- zones, dungeons, micro maps, orphans

local function num(v) return tonumber(v) or 0 end

-- The uiMap a world point lies on and its position there: the smallest zone box holding it (continent and world
-- maps left out), or the map `prefer` names. -> uiMapID, x (0-100), y (0-100), or nil.
-- assignments: UiMapAssignment records; types: uiMapID -> UiMap.Type.
function Travel.MapPos(assignments, types, continent, wx, wy, prefer)
  local best, bestArea
  for _, a in ipairs(assignments) do
    local ui = num(a.UiMapID)
    if num(a.MapID) == continent and (prefer == nil and Travel.MAP_TYPES[types[ui] or 0] or ui == prefer) then
      local minX, minY, maxX, maxY = num(a.Region_0), num(a.Region_1), num(a.Region_3), num(a.Region_4)
      local inside = wx >= minX and wx <= maxX and wy >= minY and wy <= maxY
      if inside or ui == prefer then
        local area = (maxX - minX) * (maxY - minY)
        if not bestArea or area < bestArea then
          bestArea = area
          best = { ui, (maxY - wy) / (maxY - minY) * 100, (maxX - wx) / (maxX - minX) * 100 }
        end
      end
    end
  end
  if not best then return nil end
  return best[1], math.floor(best[2] * 10 + 0.5) / 10, math.floor(best[3] * 10 + 0.5) / 10
end

-- The zones' boxes for walking (docs/22 §Yürüme): { [uiMapID] = { continent, minX, minY, maxX, maxY, name } } for
-- zone maps (UiMap.Type 3), and the uiMapID of each zone name. merge: name -> name of the cities walked as a part of
-- their zone (left out of the boxes).
function Travel.Zones(assignments, types, names, merge)
  local zones, byName = {}, {}
  for _, a in ipairs(assignments) do
    local ui = num(a.UiMapID)
    if types[ui] == 3 and names[ui] and not (merge and merge[names[ui]]) then
      zones[ui] = { num(a.MapID), num(a.Region_0), num(a.Region_1), num(a.Region_3), num(a.Region_4), names[ui] }
      byName[names[ui]] = byName[names[ui]] or ui
    end
  end
  return zones, byName
end

-- The zone a world point lies in: of the zone boxes holding it, the one it is nearest the middle of (boxes overlap
-- at their edges: Darkshire is at the edge of Deadwind Pass' box and well inside Duskwood's). -> uiMapID or nil.
-- The same rule as Services/Routing's Pure.ZoneAt.
function Travel.ZoneAt(zones, continent, wx, wy)
  local best, bestOff
  for ui, z in pairs(zones) do
    if z[1] == continent and wx >= z[2] and wx <= z[4] and wy >= z[3] and wy <= z[5] then
      local off = math.max(math.abs((wx - z[2]) / (z[4] - z[2]) - 0.5), math.abs((wy - z[3]) / (z[5] - z[3]) - 0.5))
      if not bestOff or off < bestOff or (off == bestOff and ui < best) then best, bestOff = ui, off end
    end
  end
  return best
end

-- A flight point's zone from its name ("Menethil Harbor, Wetlands" -> Wetlands, "Southshore, Hillsbrad" ->
-- Hillsbrad Foothills, "Moonglade"), else from where it is. byName: Travel.Zones' second result.
function Travel.FlightZone(zones, byName, name, continent, wx, wy)
  local part = name:match(",%s*(.+)$") or name
  local exact = byName[part]
  if exact and zones[exact][1] == continent then return exact end
  local best
  for zname, ui in pairs(byName) do
    if zones[ui][1] == continent and zname:sub(1, #part) == part and (not best or ui < best) then best = ui end
  end
  return best or Travel.ZoneAt(zones, continent, wx, wy)
end

-- A world point from a zone's map position (the inverse of MapPos): continent, X, Y.
function Travel.WorldPos(zone, x, y)
  return zone[1], zone[4] - y / 100 * (zone[4] - zone[2]), zone[5] - x / 100 * (zone[5] - zone[3])
end

-- Whether a world point lies in a zone's box, with `margin` (0-1 of the box) around it.
function Travel.InBox(zone, wx, wy, margin)
  margin = margin or 0
  local mx, my = (zone[4] - zone[2]) * margin, (zone[5] - zone[3]) * margin
  return wx >= zone[2] - mx and wx <= zone[4] + mx and wy >= zone[3] - my and wy <= zone[5] + my
end

-- Which faction can fly from a node: "A", "H", "AH" or nil (no one: a transport's path end, a quest flight).
-- MountCreatureID_0 is the Horde's mount, _1 the Alliance's.
function Travel.Faction(node)
  local h, a = num(node.MountCreatureID_0) ~= 0, num(node.MountCreatureID_1) ~= 0
  if h and a then return "AH" end
  if a then return "A" end
  if h then return "H" end
  return nil
end

-- Flight points: { [id] = { name, continent, wx, wy, f } } for nodes a faction can use; skip[id] and names that are
-- not places (quest paths, transports, old ones) are left out.
function Travel.Flights(nodes, skip)
  local out = {}
  for _, n in ipairs(nodes) do
    local id, name = num(n.ID), n.Name_lang or ""
    local f = Travel.Faction(n)
    if f and not (skip and skip[id]) and not name:find("^Quest Path") and not name:find("^zzOLD")
        and not name:find("^Transport") and not name:find("^Generic") then
      out[id] = { name = name, continent = num(n.ContinentID), wx = num(n.Pos_0), wy = num(n.Pos_1), f = f }
    end
  end
  return out
end

-- The points of every path in order: { [pathID] = { { continent, x, y, delay, teleport }, ... } }; a teleport point
-- (TaxiPathNode.Flags 0x1) jumps to the next one instead of moving there.
function Travel.PathPoints(pathNodes)
  local paths = {}
  for _, p in ipairs(pathNodes) do
    local id = num(p.PathID)
    paths[id] = paths[id] or {}
    table.insert(paths[id], { num(p.NodeIndex), num(p.ContinentID), num(p.Loc_0), num(p.Loc_1), num(p.Delay),
      num(p.Flags) % 2 == 1 })
  end
  for _, list in pairs(paths) do
    table.sort(list, function(a, b) return a[1] < b[1] end)
    for i, pt in ipairs(list) do
      list[i] = { continent = pt[2], x = pt[3], y = pt[4], delay = pt[5], teleport = pt[6] or nil }
    end
  end
  return paths
end

-- Yards from point i forward to point j and the continent changes on the way (a teleport within a continent is
-- neither); around the end when j < i (a transport's path is a loop: after the last point it teleports to the
-- first, as the client's Grom'gol <-> Undercity zeppelin does on its way back).
local function along(points, i, j)
  local yards, jumps, k = 0, 0, i
  while k ~= j do
    local nextK = k == #points and 1 or k + 1
    local a, b = points[k], points[nextK]
    if a.continent ~= b.continent then
      jumps = jumps + 1
    elseif not a.teleport and nextK ~= 1 then
      yards = yards + math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
    end
    k = nextK
  end
  return yards, jumps
end

local function samePlace(a, b)
  return a.continent == b.continent and math.abs(a.x - b.x) + math.abs(a.y - b.y) < 20
end

-- Direct flights: { [from] = { [to] = seconds } } for paths between two flight points.
function Travel.Links(paths, pathPoints, flights)
  local links = {}
  for _, p in ipairs(paths) do
    local from, to = num(p.FromTaxiNode), num(p.ToTaxiNode)
    local points = pathPoints[num(p.ID)]
    if flights[from] and flights[to] and points and #points > 1 then
      local yards = along(points, 1, #points)
      local delay = 0
      for _, pt in ipairs(points) do delay = delay + pt.delay end
      links[from] = links[from] or {}
      links[from][to] = math.floor(yards / Travel.FLIGHT_SPEED + delay + 0.5)
    end
  end
  return links
end

local function transportSeconds(yards, jumps)
  return math.floor(yards / Travel.TRANSPORT_SPEED + jumps * Travel.LOADING + 0.5)
end

-- A transport's stops (the docks it waits at, in order; waits in a row at one dock are one stop, and so are the
-- loop's last and first) and the seconds from leaving each stop to reaching the next, around the loop:
-- { stops = { { continent, wx, wy }, ... }, legs = { seconds, ... }, cycle = seconds once around }.
function Travel.Transport(points)
  local stays = {} -- { first, last } point of a wait at one dock
  for i, pt in ipairs(points) do
    if pt.delay > 0 then
      local s = stays[#stays]
      if s and samePlace(points[s.last], pt) then s.last = i else stays[#stays + 1] = { first = i, last = i } end
    end
  end
  if #stays > 2 and samePlace(points[stays[#stays].first], points[stays[1].first]) then
    stays[1].first = stays[#stays].first
    stays[#stays] = nil
  end
  if #stays < 2 then return nil end
  local stops, legs = {}, {}
  for k, s in ipairs(stays) do
    local pt = points[s.last]
    stops[k] = { continent = pt.continent, wx = pt.x, wy = pt.y }
    legs[k] = transportSeconds(along(points, s.last, stays[k % #stays + 1].first))
  end
  local yards, jumps = along(points, 1, #points)
  local wrapYards, wrapJumps = along(points, #points, 1)
  local delay = 0
  for _, pt in ipairs(points) do delay = delay + pt.delay end
  return { stops = stops, legs = legs, cycle = transportSeconds(yards + wrapYards, jumps + wrapJumps) + delay }
end

return Travel
