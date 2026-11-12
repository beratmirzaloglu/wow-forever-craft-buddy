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
