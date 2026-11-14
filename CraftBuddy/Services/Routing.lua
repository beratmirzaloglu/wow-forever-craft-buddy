-- Route finding (docs/22-FEATURE-ROUTES.md §Rota arama, ADR-033): the fastest way from one world point to another
-- by walking, flights, boats, zeppelins, airships, the Deeprun Tram and the Teldrassil portal, over the travel data (ns.Data.LoadTravel()). Pure: the
-- player's facts (faction, known flight points, speed) come in as arguments; tests/routing_spec.lua.
--
-- The graph: the start, the goal, the flight points the player may use and the transports' docks. Walking joins
-- any two of them on one continent; a flight joins two flight points (a flight master is boarded once, then the
-- flight goes on through more points as one leg, as the game flies it); a transport joins its docks. Dijkstra
-- with a heap over the places "on the ground" and the flight points "in the air".
local ADDON_NAME, ns = ...

local ipairs, pairs, math_floor, math_sqrt, table_sort = ipairs, pairs, math.floor, math.sqrt, table.sort

local Routing = {}
ns.Services.Routing = Routing

---------------------------------------------------------------------------
-- Pure (no WoW API; tests/routing_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
Routing.Pure = Pure

Pure.WALK_FACTOR = 1.3 -- roads are longer than the straight line
Pure.WALK_SPEED = 7 -- yards a second on foot
Pure.MOUNT_SPEED = 11.2 -- with a riding mount
Pure.MOUNT_LEVEL = 40
Pure.BOARDING = 10 -- seconds to talk to the flight master and take off
Pure.MIN_GAIN = 0.15 -- a route has to beat walking straight there by this much
Pure.NEAR = 15 -- yards: a walk this short is no step of its own

function Pure.WalkSpeed(level)
  return (level or 1) >= Pure.MOUNT_LEVEL and Pure.MOUNT_SPEED or Pure.WALK_SPEED
end

-- "Menethil Harbor, Wetlands" -> "Menethil Harbor" (the client's flight point names carry the zone).
function Pure.PlaceName(name)
  return name and (name:match("^(.-),") or name)
end

-- faction: "A" | "H" | nil (neutral: no faction chosen yet). A flight point's f: "A" | "H" | "AH" (both: a neutral
-- town's); a transport's f: "A" | "H" | nil (everyone).
function Pure.CanFly(f, faction)
  if not faction then return f == "AH" end
  return f ~= nil and f:find(faction, 1, true) ~= nil
end

function Pure.CanBoard(f, faction)
  return f == nil or f == faction
end

-- The places a player may use, joined by their flights and rides:
-- { { kind = "flight" | "dock", c, wx, wy, m, x, y (0-1), name, id | t + stop, fly = { { i, s } }, ride = { { i, s } } } }
-- known: set of TaxiNodes IDs, or nil for every flight point of the faction.
function Pure.Places(data, faction, known)
  local list, byFlight = {}, {}
  local ids = {}
  for id in pairs(data.flights) do ids[#ids + 1] = id end
  table_sort(ids)
  for _, id in ipairs(ids) do
    local f = data.flights[id]
    if Pure.CanFly(f.f, faction) and (not known or known[id]) then
      list[#list + 1] = { kind = "flight", id = id, c = f[2], wx = f[3], wy = f[4], m = f[5], x = f[6] / 100,
        y = f[7] / 100, name = Pure.PlaceName(f[1]), fly = {} }
      byFlight[id] = #list
    end
  end
  for _, id in ipairs(ids) do
    local i = byFlight[id]
    if i then
      for to, s in pairs(data.links[id] or {}) do
        local j = byFlight[to]
        if j then list[i].fly[#list[i].fly + 1] = { j, s } end
      end
    end
  end
  for _, t in ipairs(data.transports) do
    if Pure.CanBoard(t.f, faction) then
      local first, n = #list + 1, #t.stops
      for k, s in ipairs(t.stops) do
        list[#list + 1] = { kind = "dock", t = t, stop = k, c = s[1], wx = s[2], wy = s[3], m = s[4], x = s[5] / 100,
          y = s[6] / 100, name = s[7], ride = {} }
      end
      -- from each dock to every other one, staying on board through the docks between
      for a = 1, n do
        local k, s = a, 0
        for _ = 1, n - 1 do
          s = s + t.legs[k]
          k = k % n + 1
          local ride = list[first + a - 1].ride
          ride[#ride + 1] = { first + k - 1, s }
        end
      end
    end
  end
  return list
end

local function walkSeconds(a, b, speed)
  local dx, dy = b.wx - a.wx, b.wy - a.wy
  return math_sqrt(dx * dx + dy * dy) * Pure.WALK_FACTOR / speed
end

local function yards(a, b)
  local dx, dy = b.wx - a.wx, b.wy - a.wy
  return math_sqrt(dx * dx + dy * dy)
end

-- binary heap of { cost, state }
local function push(heap, cost, state)
  local n = #heap + 1
  heap[n] = { cost, state }
  while n > 1 do
    local p = math_floor(n / 2)
    if heap[p][1] <= heap[n][1] then break end
    heap[p], heap[n] = heap[n], heap[p]
    n = p
  end
end

local function pop(heap)
  local top, n = heap[1], #heap
  heap[1] = heap[n]
  heap[n] = nil
  n = n - 1
  local i = 1
  while true do
    local l, r, m = i * 2, i * 2 + 1, i
    if l <= n and heap[l][1] < heap[m][1] then m = l end
    if r <= n and heap[r][1] < heap[m][1] then m = r end
    if m == i then break end
    heap[i], heap[m] = heap[m], heap[i]
    i = m
  end
  return top[1], top[2]
end

local function walkLeg(from, to, seconds)
  return { kind = "walk", from = from, to = to, seconds = seconds }
end

-- The fastest route from `from` to `to` ({ c, wx, wy } world points; any more fields ride along on the legs).
-- -> { seconds, legs = { { kind = "walk" | "fly" | "boat" | "zeppelin" | "airship" | "tram" | "portal", from, to, seconds, wait,
-- hops, t } }, walk = true when walking straight there is the route }, or nil when there is no way.
-- places: Pure.Places(...); speed: yards a second on the ground.
function Pure.Route(places, from, to, speed)
  if not (from and to and from.c and to.c) then return nil end
  speed = speed or Pure.WALK_SPEED
  local direct = from.c == to.c and walkSeconds(from, to, speed) or nil

  -- states: 1 the start, 2 the goal, 2 + i place i on the ground, AIR + i flight point i in the air
  local n = #places
  local AIR = 2 + n
  local function node(state)
    if state == 1 then return from elseif state == 2 then return to end
    return places[state > AIR and state - AIR or state - 2]
  end
  local onContinent = {}
  for i, p in ipairs(places) do
    local list = onContinent[p.c] or {}
    onContinent[p.c] = list
    list[#list + 1] = 2 + i
  end

  local dist, prev, done, heap = { [1] = 0 }, {}, {}, {}
  local function relax(state, cost, via, edge, seconds, extra)
    if dist[state] == nil or cost < dist[state] then
      dist[state] = cost
      prev[state] = { via, edge, seconds, extra }
      push(heap, cost, state)
    end
  end
  push(heap, 0, 1)
  while heap[1] do
    local cost, u = pop(heap)
    if not done[u] and cost == dist[u] then
      done[u] = true
      if u == 2 then break end
      local here = node(u)
      if u > AIR then -- in the air: fly on, or land
        local i = u - AIR
        relax(2 + i, cost, u, "land", 0)
        for _, f in ipairs(here.fly) do relax(AIR + f[1], cost + f[2], u, "fly", f[2]) end
      else
        -- walk: to the goal and to every place on this continent
        if here.c == to.c then
          local s = walkSeconds(here, to, speed)
          relax(2, cost + s, u, "walk", s)
        end
        for _, v in ipairs(onContinent[here.c] or {}) do
          if v ~= u then
            local s = walkSeconds(here, node(v), speed)
            relax(v, cost + s, u, "walk", s)
          end
        end
        if here.fly then -- take off: the flight master once, then the first flight
          for _, f in ipairs(here.fly) do
            relax(AIR + f[1], cost + Pure.BOARDING + f[2], u, "fly", Pure.BOARDING + f[2])
          end
        end
        if here.ride then -- board: half a loop's wait on average, then the ride
          local wait = here.t.cycle / 2
          for _, r in ipairs(here.ride) do relax(2 + r[1], cost + wait + r[2], u, "ride", wait + r[2], wait) end
        end
      end
    end
  end

  if dist[2] == nil then
    return direct and { seconds = direct, legs = { walkLeg(from, to, direct) }, walk = true } or nil
  end
  if direct and dist[2] > direct * (1 - Pure.MIN_GAIN) then
    return { seconds = direct, legs = { walkLeg(from, to, direct) }, walk = true }
  end

  local edges = {}
  local state = 2
  while state ~= 1 do
    local p = prev[state]
    table.insert(edges, 1, { from = p[1], to = state, edge = p[2], seconds = p[3], wait = p[4] })
    state = p[1]
  end
  local legs = {}
  local last
  for _, e in ipairs(edges) do
    local a, b = node(e.from), node(e.to)
    if e.edge == "walk" then
      if yards(a, b) >= Pure.NEAR then
        last = walkLeg(a, b, e.seconds)
        legs[#legs + 1] = last
      end
    elseif e.edge == "fly" then
      if e.from > AIR and last and last.kind == "fly" then -- flying on: the same leg
        last.to = b
        last.seconds = last.seconds + e.seconds
        last.hops = last.hops + 1
      else
        last = { kind = "fly", from = a, to = b, seconds = e.seconds, hops = 1 }
        legs[#legs + 1] = last
      end
    elseif e.edge == "ride" then
      last = { kind = a.t.kind, from = a, to = b, seconds = e.seconds, wait = e.wait, t = a.t }
      legs[#legs + 1] = last
    end
  end
  if #legs == 0 then legs[1] = walkLeg(from, to, dist[2]) end
  return { seconds = dist[2], legs = legs }
end

---------------------------------------------------------------------------
-- Data (lazy) and places (cached per faction and known flight points)
---------------------------------------------------------------------------

local data -- the travel data, false when the client has none
local cachedKey, cachedPlaces

function Routing:Data()
  if data == nil then
    data = type(ns.Data.LoadTravel) == "function" and ns.Data.LoadTravel() or false
  end
  return data or nil
end

-- Flight times measured in game (P25-4, 22 §Kapsam's "later"): { ["from:to"] = seconds } over the client's own
-- for the direct flights it knows; the places are built again.
function Routing:ApplyMeasured(measured)
  local d = self:Data()
  if not d or type(measured) ~= "table" then return 0 end
  local n = 0
  for key, seconds in pairs(measured) do
    local from, to = key:match("^(%d+):(%d+)$")
    from, to = tonumber(from), tonumber(to)
    local links = from and d.links[from]
    if links and links[to] and type(seconds) == "number" and seconds > 0 then
      links[to] = seconds
      n = n + 1
    end
  end
  cachedKey, cachedPlaces = nil, nil
  return n
end

-- key: a string that changes whenever faction or known do (Routes builds it).
function Routing:Places(faction, known, key)
  local d = self:Data()
  if not d then return nil end
  if key ~= cachedKey or not cachedPlaces then
    cachedPlaces = Pure.Places(d, faction, known)
    cachedKey = key
  end
  return cachedPlaces
end

-- opts = { faction, known, key, speed }; see Pure.Route.
function Routing:Find(from, to, opts)
  local places = self:Places(opts.faction, opts.known, opts.key)
  if not places then return nil end
  return Pure.Route(places, from, to, opts.speed)
end
