-- Route finding (docs/22-FEATURE-ROUTES.md §Rota arama, ADR-033): the fastest way from one world point to another
-- by walking, flights, boats, zeppelins, airships, the Deeprun Tram and the Teldrassil portal, over the travel data (ns.Data.LoadTravel()). Pure: the
-- player's facts (faction, known flight points, speed) come in as arguments; tests/routing_spec.lua.
--
-- The graph: the start, the goal, the flight points the player may use and the transports' docks. Walking joins
-- any two of them on one continent; a flight joins two flight points (a flight master is boarded once, then the
-- flight goes on through more points as one leg, as the game flies it); a transport joins its docks. Dijkstra
-- with a heap over the places "on the ground" and the flight points "in the air".
--
-- Walking (docs/22 §Yürüme): within a zone straight; from one zone to another through the gates between zones (a
-- road, a pass, a bridge, a tunnel: data.walk), never over a sea or a mountain range (user report 2026-11-15: from
-- Stormwind to Shadowfang Keep the route walked from Menethil Harbor straight over the sea to Silverpine).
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
Pure.DETOUR = 1.25 -- a walk through gates this much longer than the straight line is shown gate by gate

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
-- known: set of TaxiNodes IDs, or nil for every flight point of the faction. walker: Pure.Walker(data.walk), for
-- each place's zone (z).
-- A flight point of the faction not known yet is a place too (unknown = true; user report 2026-11-21: a flight master
-- 184 yards off, not known, and the route walked to a known one 5 minutes away): walking to it teaches it, so a flight
-- may start there; none lands there or flies over it (the game flies only between known points).
function Pure.Places(data, faction, known, walker)
  local list, byFlight = {}, {}
  local ids = {}
  for id in pairs(data.flights) do ids[#ids + 1] = id end
  table_sort(ids)
  for _, id in ipairs(ids) do
    local f = data.flights[id]
    if Pure.CanFly(f.f, faction) then
      list[#list + 1] = { kind = "flight", id = id, c = f[2], wx = f[3], wy = f[4], m = f[5], x = f[6] / 100,
        y = f[7] / 100, name = Pure.PlaceName(f[1]), fly = {}, unknown = (known and not known[id]) or nil,
        z = walker and (walker:Zone(f.z) or walker:ZoneFor(f[5], f[2], f[3], f[4])) }
      byFlight[id] = #list
    end
  end
  for _, id in ipairs(ids) do
    local i = byFlight[id]
    if i then
      for to, s in pairs(data.links[id] or {}) do
        local j = byFlight[to]
        if j and not list[j].unknown then list[i].fly[#list[i].fly + 1] = { j, s } end
      end
    end
  end
  for _, t in ipairs(data.transports) do
    if Pure.CanBoard(t.f, faction) then
      local first, n = #list + 1, #t.stops
      for k, s in ipairs(t.stops) do
        list[#list + 1] = { kind = "dock", t = t, stop = k, c = s[1], wx = s[2], wy = s[3], m = s[4], x = s[5] / 100,
          y = s[6] / 100, name = s[7], ride = {}, z = walker and (walker:Zone(s[8]) or walker:ZoneFor(s[4], s[1], s[2], s[3])) }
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

---------------------------------------------------------------------------
-- Walking between zones
---------------------------------------------------------------------------

local function yards(a, b)
  local dx, dy = b.wx - a.wx, b.wy - a.wy
  return math_sqrt(dx * dx + dy * dy)
end

local INF = math.huge

-- The zone a world point lies in: of the zone boxes holding it, the one it is nearest the middle of (boxes overlap
-- at their edges). The same rule as tools/build-data/travel.lua's Travel.ZoneAt. -> uiMapID or nil.
function Pure.ZoneAt(walk, c, wx, wy)
  if not (walk and walk.zones and c and wx) then return nil end
  local best, bestOff
  for ui, z in pairs(walk.zones) do
    if z[1] == c and wx >= z[2] and wx <= z[4] and wy >= z[3] and wy <= z[5] then
      local off = math.max(math.abs((wx - z[2]) / (z[4] - z[2]) - 0.5), math.abs((wy - z[3]) / (z[5] - z[3]) - 0.5))
      if not bestOff or off < bestOff or (off == bestOff and ui < best) then best, bestOff = ui, off end
    end
  end
  return best
end

local Walker = {}
Walker.__index = Walker

-- The walking graph over data.walk (nil without it: every walk is straight).
-- -> { zones, merge, gates = { { kind = "gate", a, b, c, wx, wy, m, x, y, name } }, byZone = { [zone] = { gate } },
-- D[i][j] yards from gate i to gate j, hop[i][j] the gate after i on that way }
function Pure.Walker(walk)
  if type(walk) ~= "table" or type(walk.gates) ~= "table" then return nil end
  local w = setmetatable({ zones = walk.zones or {}, merge = walk.merge or {}, islands = walk.islands or {}, gates = {},
    byZone = {}, D = {}, hop = {} }, Walker)
  for i, g in ipairs(walk.gates) do
    local gate = { kind = "gate", i = i, a = g[1], b = g[2], c = g[3], wx = g[4], wy = g[5], m = g[6], x = (g[7] or 0) / 100,
      y = (g[8] or 0) / 100, name = g[9] }
    w.gates[i] = gate
    for _, z in ipairs({ gate.a, gate.b }) do
      w.byZone[z] = w.byZone[z] or {}
      table.insert(w.byZone[z], i)
    end
  end
  local n = #w.gates
  for i = 1, n do
    w.D[i], w.hop[i] = {}, {}
    for j = 1, n do
      local a, b = w.gates[i], w.gates[j]
      local shared = i == j or a.a == b.a or a.a == b.b or a.b == b.a or a.b == b.b
      w.D[i][j] = i == j and 0 or (shared and a.c == b.c and yards(a, b) or INF)
      w.hop[i][j] = j
    end
  end
  for k = 1, n do -- Floyd-Warshall: ~40 gates, once
    local Dk = w.D[k]
    for i = 1, n do
      local Di, Hi = w.D[i], w.hop[i]
      local dik = Di[k]
      if dik < INF then
        for j = 1, n do
          local d = dik + Dk[j]
          if d < Di[j] then
            Di[j] = d
            Hi[j] = Hi[k]
          end
        end
      end
    end
  end
  return w
end

-- A map's walking zone (a city is a part of its zone), or nil.
function Walker:Zone(ui)
  ui = ui and (self.merge[ui] or ui)
  return ui and self.zones[ui] and ui or nil
end

-- The zone of a place: its map's, else the known zone whose box holds it, else the known zone nearest it (a zone
-- the data has no gates for, Riverglades, Mount Hyjal, is walked as a part of its neighbor: no way round the gates
-- through it). nil off the continents the data knows.
function Walker:ZoneFor(m, c, wx, wy)
  local z = self:Zone(m) or Pure.ZoneAt(self, c, wx, wy)
  if z or not (c and wx) then return z end
  local best, bestD
  for ui, box in pairs(self.zones) do
    if box[1] == c then
      local dx = math.max(box[2] - wx, 0, wx - box[4])
      local dy = math.max(box[3] - wy, 0, wy - box[5])
      local d = dx * dx + dy * dy
      if not bestD or d < bestD or (d == bestD and ui < best) then best, bestD = ui, d end
    end
  end
  return best
end

-- Whether walks to and from zone z go through gates; a zone the data does not know (nil: another continent) is
-- walked straight.
function Walker:Known(z)
  return z ~= nil and (self.byZone[z] ~= nil or self.islands[z] == true)
end

-- p.toGate[j]: yards from p to gate j through its zone's gates, and p.firstGate[j] the gate it leaves its zone by.
local function prepare(w, p)
  if p.toGate then return end
  local to, first = {}, {}
  for j in ipairs(w.gates) do to[j] = INF end
  for _, g in ipairs(w.byZone[p.z] or {}) do
    local gate = w.gates[g]
    if gate.c == p.c then
      local d0 = yards(p, gate)
      for j, d in ipairs(w.D[g]) do
        if d0 + d < to[j] then
          to[j] = d0 + d
          first[j] = g
        end
      end
    end
  end
  p.toGate, p.firstGate = to, first
end

-- Yards walking from p to q ({ c, wx, wy, z }), and the gate q's zone is entered by (nil when straight); INF when
-- there is no way on foot, nil on two continents.
function Walker:Yards(p, q)
  if p.c ~= q.c then return nil end
  local zp, zq = p.z, q.z
  if zp == zq then return yards(p, q) end
  if self.islands[zp] or self.islands[zq] then return INF end -- no gate leads on or off an island
  if not (self:Known(zp) and self:Known(zq)) then return yards(p, q) end
  prepare(self, p)
  local best, last = INF, nil
  for _, h in ipairs(self.byZone[zq] or {}) do
    local d = p.toGate[h] + yards(self.gates[h], q)
    if d < best then best, last = d, h end
  end
  return best, last
end

-- The gates a walk from p to q goes through, in order (empty when straight).
function Walker:Via(p, q)
  local d, last = self:Yards(p, q)
  if not (last and d and d < INF) then return {} end
  local first = p.firstGate[last]
  local list, g = { first }, first
  while g ~= last do
    g = self.hop[g][last]
    list[#list + 1] = g
  end
  return list
end

-- The walk from p to q as legs, gate by gate: { { from, to (a copy of the gate named after the zone it leads into
-- when it has no name of its own), yards, z (the zone walked in) } }. zoneName(z) -> a zone's name.
function Walker:Split(p, q)
  local via = self:Via(p, q)
  local parts, here, zone = {}, p, p.z
  for k, g in ipairs(via) do
    local gate = self.gates[g]
    local nextGate = via[k + 1] and self.gates[via[k + 1]]
    local into -- the zone past this gate: the one shared with the next gate, else the goal's
    if nextGate then
      for _, z in ipairs({ gate.a, gate.b }) do
        if z ~= zone and (z == nextGate.a or z == nextGate.b) then into = z end
      end
    end
    into = into or (gate.a == zone and gate.b or gate.a)
    if not nextGate then into = q.z end
    local zinfo = self.zones[into]
    local to = { kind = "gate", c = gate.c, wx = gate.wx, wy = gate.wy, m = gate.m, x = gate.x, y = gate.y,
      name = gate.name or (zinfo and zinfo[6]), z = into }
    parts[#parts + 1] = { from = here, to = to, yards = yards(here, to), z = zone }
    here, zone = to, into
  end
  parts[#parts + 1] = { from = here, to = q, yards = yards(here, q), z = zone }
  return parts
end

-- Seconds walking from a to b (INF when there is no way on foot), straight without a walker.
local function walkSeconds(a, b, speed, walker)
  local d = walker and walker:Yards(a, b) or yards(a, b)
  return d * Pure.WALK_FACTOR / speed
end
Pure.WalkSeconds = walkSeconds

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
-- places: Pure.Places(...); speed: yards a second on the ground; walker: Pure.Walker (nil: every walk straight),
-- from.z and to.z their zones (Walker:ZoneFor). A walk through gates that is clearly longer than the straight
-- line (DETOUR) is legs of its own, gate to gate: { kind = "walk", to = { kind = "gate", name, ... }, z }.
function Pure.Route(places, from, to, speed, walker)
  if not (from and to and from.c and to.c) then return nil end
  speed = speed or Pure.WALK_SPEED
  local direct = from.c == to.c and walkSeconds(from, to, speed, walker) or nil
  if direct == INF then direct = nil end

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
          local s = walkSeconds(here, to, speed, walker)
          if s < INF then relax(2, cost + s, u, "walk", s) end
        end
        for _, v in ipairs(onContinent[here.c] or {}) do
          if v ~= u then
            local s = walkSeconds(here, node(v), speed, walker)
            if s < INF then relax(v, cost + s, u, "walk", s) end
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

  -- a walk as its legs: gate by gate on a long way round, else one straight leg
  local function walkLegs(a, b, seconds)
    if walker and seconds > 0 then
      local parts = walker:Split(a, b)
      local around = 0
      for _, part in ipairs(parts) do around = around + part.yards end
      if #parts > 1 and around > yards(a, b) * Pure.DETOUR then
        local list, carry, here = {}, 0, a
        for k, part in ipairs(parts) do -- a part shorter than NEAR is walked as a part of the next (or the last) one
          local s = part.yards * Pure.WALK_FACTOR / speed
          if part.yards >= Pure.NEAR or (k == #parts and #list == 0) then
            local leg = walkLeg(here, part.to, s + carry)
            leg.z = part.z
            list[#list + 1] = leg
            here, carry = part.to, 0
          elseif k == #parts then
            local prev = list[#list]
            prev.to, prev.seconds = b, prev.seconds + s + carry
          else
            carry = carry + s
          end
        end
        return list
      end
    end
    return { walkLeg(a, b, seconds) }
  end
  local function straightThere()
    local legs = walkLegs(from, to, direct)
    return { seconds = direct, legs = legs, walk = #legs == 1 or nil }
  end

  if dist[2] == nil then
    return direct and straightThere() or nil
  end
  if direct and dist[2] > direct * (1 - Pure.MIN_GAIN) then
    return straightThere()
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
        for _, leg in ipairs(walkLegs(a, b, e.seconds)) do
          last = leg
          legs[#legs + 1] = leg
        end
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
local walker -- Pure.Walker over data.walk, false without it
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

-- The walking graph (nil without walking data).
function Routing:Walker()
  if walker == nil then
    local d = self:Data()
    walker = d and Pure.Walker(d.walk) or false
  end
  return walker or nil
end

-- key: a string that changes whenever faction or known do (Routes builds it).
function Routing:Places(faction, known, key)
  local d = self:Data()
  if not d then return nil end
  if key ~= cachedKey or not cachedPlaces then
    cachedPlaces = Pure.Places(d, faction, known, self:Walker())
    cachedKey = key
  end
  return cachedPlaces
end

-- opts = { faction, known, key, speed }; see Pure.Route. from and to: world points with their map (m) when known;
-- their zones (z) are filled in.
function Routing:Find(from, to, opts)
  local places = self:Places(opts.faction, opts.known, opts.key)
  if not places then return nil end
  local w = self:Walker()
  if w then
    for _, p in ipairs({ from, to }) do
      if p.z == nil then p.z = w:ZoneFor(p.m, p.c, p.wx, p.wy) end
    end
  end
  return Pure.Route(places, from, to, opts.speed, w)
end
