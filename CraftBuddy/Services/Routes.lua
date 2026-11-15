-- Step-by-step routes (docs/22-FEATURE-ROUTES.md §Oyunda, ADR-033). Every CraftBuddy waypoint becomes a route of legs
-- (walk, fly, boat, zeppelin, airship) when walking straight there is not clearly the fastest way: Routes takes
-- Waypoints:Set over (Waypoints:SetRouter) and places one leg at a time as a waypoint of its own
-- (Set(..., { leg = true })). It plans again from where the player is only on the events that end a leg: arriving
-- at a leg's end, a new zone, the end of a flight (PLAYER_CONTROL_GAINED) and a new continent. No ticker; while
-- flying, and while waiting for or riding a transport, it waits for the landing or the other dock.
--
-- Known flight points are learned when a flight map opens (TAXIMAP_OPENED) and kept per character in
-- CraftBuddyCharDB.routes.known; settings.routes.flights = "all" uses every flight point of the faction instead.
--
-- Messages: CRAFTBUDDY_ROUTE_CHANGED(route | nil, reason)
--   "start"    a route was placed            "step"  a leg ended, the next one is shown
--   "replan"   the legs changed from here    "arrived" | "cleared" | "replaced" | "off" | "failed"  it ended
-- route = { goal, legs (still to go, legs[1] shown), done (behind), seconds (still to go), noFlights } (read only)
local ADDON_NAME, ns = ...

local Compat, Util, Bus, Events = ns.Compat, ns.Util, ns.Bus, ns.Events
local L = ns.L
local ipairs, next, type, math_abs, math_floor, math_max, table_insert, table_remove, table_concat =
  ipairs, next, type, math.abs, math.floor, math.max, table.insert, table.remove, table.concat

local Routes = {}
ns.Services.Routes = Routes

local OWNER = "Routes"

---------------------------------------------------------------------------
-- Pure rules (no WoW API; tests/routes_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
Routes.Pure = Pure

-- yards from a leg's end that count as there: a flight lands on its own; a transport docks off the pier
Pure.REACH = { walk = 40, fly = 300, boat = 200, zeppelin = 200, airship = 200, tram = 40, portal = 40, -- the tram and the portal: their door
  gate = 80 } -- a walk to a gate between zones (a pass, a bridge): its spot is approximate
-- arrival yards for the waypoint of a walk to a dock, a flight master or a gate (the default 10 for the goal)
Pure.ARRIVAL = { dock = 40, flight = 20, gate = 60 }

function Pure.IsRide(leg)
  return leg ~= nil and leg.kind ~= "walk" and leg.kind ~= "fly"
end

-- Whether the player (a Position snapshot) is at the end of a leg. The last leg ends only on the waypoint's own
-- arrival (byArrival), as every other waypoint does.
function Pure.Reached(leg, pos, last, byArrival)
  if not (leg and pos and pos.live and pos.wx) or pos.continentID ~= leg.to.c then return false end
  if last and leg.kind == "walk" then return byArrival == true end
  local dx, dy = pos.wx - leg.to.wx, pos.wy - leg.to.wy
  local reach = leg.kind == "walk" and leg.to.kind == "gate" and Pure.REACH.gate or Pure.REACH[leg.kind]
  return dx * dx + dy * dy <= reach ^ 2
end

-- The locale key of a leg's step: what to do to finish it.
function Pure.StepKey(leg, last)
  if leg.learn then return "ROUTE_LEARN" end
  if leg.kind == "walk" then
    if not last and leg.to.kind == "flight" then return "ROUTE_GO_FLIGHT" end
    if not last and leg.to.kind == "dock" then return "ROUTE_GO_" .. leg.to.t.kind:upper() end
    return "ROUTE_WALK"
  end
  return "ROUTE_" .. leg.kind:upper() -- ROUTE_FLY, ROUTE_BOAT, ROUTE_ZEPPELIN, ROUTE_AIRSHIP
end

function Pure.Arrival(leg, last)
  if leg.kind ~= "walk" or last then return nil end
  return Pure.ARRIVAL[leg.to.kind]
end

-- Whether a waypoint (m, x, y) is already at a place.
function Pure.SameTarget(w, place)
  return w ~= nil and w.m == place.m and math_abs(w.x - place.x) < 1e-4 and math_abs(w.y - place.y) < 1e-4
end

-- Whole minutes for a time in seconds, at least 1.
function Pure.Minutes(seconds)
  return math_max(1, math_floor((seconds or 0) / 60 + 0.5))
end

function Pure.SamePlace(a, b)
  return a ~= nil and b ~= nil and a.c == b.c and math_abs(a.wx - b.wx) < 1 and math_abs(a.wy - b.wy) < 1
end

-- A fresh plan without the walks the player has already done: planned from a few yards off a pier (or a flight
-- master), it starts with a walk there that would end at once, be planned again, and so on at every position update
-- (the route card filled with "Walk ? > Stormwind City", 2026-11-13). The last leg is always kept.
function Pure.TrimReached(legs, pos)
  while #legs > 1 and legs[1].kind == "walk" and Pure.Reached(legs[1], pos, false) do table_remove(legs, 1) end
  return legs
end

-- Whether a walk goes on through a gate between zones into the next walk (one walk, gate by gate).
local function throughGate(a, b)
  return a ~= nil and b ~= nil and a.leg.kind == "walk" and not a.leg.learn and a.leg.to.kind == "gate"
    and b.leg.kind == "walk" and not b.leg.learn
end

-- The route as the steps a player follows (the Nav Pill, the route card): a walk to a flight master or a dock and
-- the flight or ride from there are one step, the last walk is one of its own; a walk through gates between zones
-- (Thandol Span) is one walk.
-- -> { { kind, main (the step's flight, ride or walk), legs, seconds, done, current } }, index of the current one
function Pure.Steps(route)
  local all = {}
  for _, leg in ipairs(route.done) do all[#all + 1] = { leg = leg, done = true } end
  for i, leg in ipairs(route.legs) do all[#all + 1] = { leg = leg, current = i == 1 } end
  local steps, current, i = {}, nil, 1
  while i <= #all do
    local parts = { all[i] }
    local j = i
    while throughGate(all[j], all[j + 1]) do
      j = j + 1
      parts[#parts + 1] = all[j]
    end
    local a, b = all[j], all[j + 1]
    if a.leg.kind == "walk" and b and b.leg.kind ~= "walk" and Pure.SamePlace(a.leg.to, b.leg.from) then
      parts[#parts + 1] = b
    end
    local last = parts[#parts]
    local step = { kind = last.leg.kind, main = last.leg, legs = {}, seconds = 0, done = last.done == true }
    for k, p in ipairs(parts) do
      step.legs[k] = p.leg
      step.seconds = step.seconds + p.leg.seconds
      if p.current then step.current = true end
    end
    steps[#steps + 1] = step
    if step.current then current = #steps end
    i = i + #parts
  end
  return steps, current
end

-- When a transport comes (user request 2026-11-13): the data knows each transport's legs and its whole round
-- (cycle), not where it is now. Getting off at a dock tells that: the transport was at that stop then (server time,
-- CraftBuddyDB.routes.docked[id] = { stop, at }). From it the next call at any of its stops follows. A sighting older
-- than DOCKED_FRESH is not used (a realm restart may move the timetable); the next ride learns it again.
Pure.DOCKED_FRESH = 24 * 3600

-- Seconds from the transport's call at stop 1 to its call at stop k (the legs between).
function Pure.StopOffset(t, k)
  local s = 0
  for i = 1, (k or 1) - 1 do s = s + (t.legs[i] or 0) end
  return s
end

-- Seconds until transport t next calls at `stop`, from a sighting { stop, at } and the time now; nil without a
-- fresh sighting.
function Pure.NextArrival(t, seen, stop, now)
  if not (t and seen and seen.at and seen.stop and now and t.cycle and t.cycle > 0) then return nil end
  if now < seen.at or now - seen.at > Pure.DOCKED_FRESH then return nil end
  local at = seen.at + Pure.StopOffset(t, stop) - Pure.StopOffset(t, seen.stop)
  return (at - now) % t.cycle
end

-- Flight paths to learn on the way (user request 2026-11-13): a flight master of the player's faction they do not
-- know yet, close to a walk of the route, becomes a stop of its own: "Learn the flight path · Sentinel Hill". Only
-- unknown ones; only when stopping by adds at most LEARN_DETOUR seconds of walking; each at most once. The walk
-- A -> B becomes A -> P (learn = true) -> B. Talking to the flight master opens the flight map, which teaches it
-- (TAXIMAP_OPENED), and the route is planned again without it.
Pure.LEARN_DETOUR = 60

local function straightTime(a, b, speed)
  local Routing = ns.Services.Routing.Pure
  return math.sqrt((b.wx - a.wx) ^ 2 + (b.wy - a.wy) ^ 2) * Routing.WALK_FACTOR / speed
end

local function near(a, b)
  return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) <= Pure.REACH.walk
end

-- legs with the learn stops put in (a new list; the legs it keeps are the same tables), and the seconds they add.
-- unknown: flight places ({ kind = "flight", id, c, wx, wy, z, name }) the player does not know; speed: yards a
-- second; walkTime(a, b): seconds walking (Routing's, through the gates between zones; straight when nil).
function Pure.LearnStops(legs, unknown, speed, walkTime)
  if not (unknown and #unknown > 0) then return legs, 0 end
  walkTime = walkTime or function(a, b) return straightTime(a, b, speed) end
  local out, used, added = {}, {}, 0
  local goal = legs[#legs] and legs[#legs].to
  for _, leg in ipairs(legs) do
    if leg.kind ~= "walk" or leg.learn then
      out[#out + 1] = leg
    else
      local a, b = leg.from, leg.to
      local stops = {}
      for _, p in ipairs(unknown) do
        -- not one already there or at the walk's end or the goal (a gate on the border, the goal itself)
        if not used[p.id] and p.c == a.c and p.c == b.c and not near(p, a) and not near(p, b)
            and not (goal and goal.c == p.c and near(p, goal)) then
          local toP, fromP = walkTime(a, p), walkTime(p, b)
          if toP + fromP - leg.seconds <= Pure.LEARN_DETOUR then stops[#stops + 1] = { p = p, at = toP } end
        end
      end
      table.sort(stops, function(x, y) return x.at < y.at end)
      local here = a
      for _, s in ipairs(stops) do
        local seconds = walkTime(here, s.p)
        out[#out + 1] = { kind = "walk", from = here, to = s.p, seconds = seconds, learn = true, z = s.p.z }
        used[s.p.id] = true
        added = added + seconds
        here = s.p
      end
      if here == a then
        out[#out + 1] = leg
      else
        local seconds = walkTime(here, b)
        out[#out + 1] = { kind = "walk", from = here, to = b, seconds = seconds, z = leg.z }
        added = added + seconds - leg.seconds
      end
    end
  end
  return out, added
end

---------------------------------------------------------------------------
-- Service
---------------------------------------------------------------------------

local route -- the route being shown, or nil
local knownRevision = 0 -- grows when a flight point is learned: the cached places are built again

local function setting(key)
  if not ns.DB:IsReady() then return nil end
  return ns.DB:Get("settings.routes." .. key)
end

local function knownSet()
  local known = ns.DB:IsReady() and ns.DB:GetChar("routes.known")
  if type(known) ~= "table" then
    known = {}
    if ns.DB:IsReady() then ns.DB:SetChar("routes.known", known) end
  end
  return known
end

local function findOpts()
  local Player = ns.Services.Player
  local faction = Player:GetFactionCode()
  local all = setting("flights") == "all"
  return {
    faction = faction,
    known = not all and knownSet() or nil,
    key = (faction or "-") .. ":" .. (all and "all" or knownRevision),
    speed = ns.Services.Routing.Pure.WalkSpeed(Player:GetLevel()),
  }, all
end

-- The faction's flight points the character does not know, as route places (built once per known set).
local unknownKey, unknownList
local function unknownFlights(opts)
  if unknownKey == opts.key then return unknownList end
  unknownKey, unknownList = opts.key, {}
  local data = ns.Services.Routing:Data()
  if not data then return unknownList end
  for _, p in ipairs(ns.Services.Routing.Pure.Places(data, opts.faction, nil, ns.Services.Routing:Walker())) do
    if p.kind == "flight" and not opts.known[p.id] then unknownList[#unknownList + 1] = p end
  end
  return unknownList
end

local function plan(pos, goal)
  local opts, all = findOpts()
  local Routing = ns.Services.Routing
  local found = Routing:Find({ c = pos.continentID, wx = pos.wx, wy = pos.wy, m = pos.uiMapID, kind = "start" }, goal, opts)
  if found and not all and setting("learnFlights") ~= false then
    local walker = Routing:Walker()
    local legs, added = Pure.LearnStops(found.legs, unknownFlights(opts), opts.speed, function(a, b)
      return Routing.Pure.WalkSeconds(a, b, opts.speed, walker)
    end)
    if added > 0 then found = { legs = legs, seconds = found.seconds + added } end -- a plan with a stop is no plain walk
  end
  return found, not all and next(opts.known) == nil
end

local function send(reason)
  Bus:Send("CRAFTBUDDY_ROUTE_CHANGED", route, reason)
end

local function unwatch()
  Bus:Unlisten("CRAFTBUDDY_POSITION_CHANGED", OWNER)
  Events:Off("ZONE_CHANGED_NEW_AREA", OWNER)
  Events:Off("PLAYER_CONTROL_GAINED", OWNER)
end

-- Ends the route; its last leg waypoint stays (Waypoints removes it on arrival, ✕ or a new waypoint).
local function finish(reason)
  if not route then return end
  route = nil
  unwatch()
  send(reason)
end

-- Places the waypoint of legs[1] unless it is already there (a new route always places it: a fresh title, a ping).
-- -> the provider, or nil when it could not.
local function show(reason)
  local leg = route.legs[1]
  local last = #route.legs == 1
  local target = leg.to
  local active = ns.Services.Waypoints:GetActive()
  if reason ~= "start" and active and active.leg and Pure.SameTarget(active, target) then
    route.provider = active.provider
  else
    local title = last and route.goal.title
      or L:F("ROUTE_STEP_TITLE", { step = L[Pure.StepKey(leg, last)], place = target.name or "?" })
    local provider = ns.Services.Waypoints:Set(target, title, { leg = true, arrival = Pure.Arrival(leg, last) })
    if not provider then
      finish("failed")
      return nil
    end
    route.provider = provider
  end
  send(reason)
  return route.provider
end

local function replan(pos, reason)
  local found, noFlights = plan(pos, route.goal)
  if found then
    route.legs, route.seconds, route.noFlights = Pure.TrimReached(found.legs, pos), found.seconds, noFlights
  end
  route.continent = pos.continentID
  show(reason)
end

-- A leg may have ended: move it behind and plan the rest from here. "recalculate" plans even while waiting.
local function progress(reason)
  if not route or Compat.IsOnTaxi() then return end -- flying: the landing tells
  local pos = ns.Services.Position:Get()
  if not (pos and pos.live and pos.continentID and pos.wx) then return end
  local leg = route.legs[1]
  if Pure.Reached(leg, pos, #route.legs == 1, reason == "arrived") then
    if Pure.IsRide(leg) then Routes:Docked(leg.t, leg.to.stop) end -- the transport is at this stop now
    local ended = table_remove(route.legs, 1)
    local before = route.done[#route.done]
    if not (before and before.kind == ended.kind and Pure.SamePlace(before.to, ended.to)) then -- once behind
      table_insert(route.done, ended)
    end
    if #route.legs == 0 then return finish("arrived") end
    return replan(pos, "step")
  end
  if Pure.IsRide(leg) and reason ~= "recalculate" then return end -- waiting for or on board a transport
  replan(pos, "replan")
end

local function onPosition(pos)
  if not (route and pos and pos.live and pos.continentID) then return end
  if pos.continentID ~= route.continent then -- a loading screen: a transport, a portal, a hearthstone
    route.continent = pos.continentID
    return progress("continent")
  end
  local leg = route.legs[1]
  if Pure.IsRide(leg) and Pure.Reached(leg, pos) then return progress("docked") end
  -- off the taxi at the flight's end: the landing's own event may have come while the client still said "on taxi"
  if leg and leg.kind == "fly" and not Compat.IsOnTaxi() and Pure.Reached(leg, pos) then progress("landed") end
end

-- The flight ended (PLAYER_CONTROL_GAINED). The client can still say "on taxi" at that moment (user report
-- 2026-11-15: landed at Sentinel Hill, the step stayed "Fly"): looked at again a few times, LANDED_RETRY apart.
Pure.LANDED_RETRY, Pure.LANDED_TRIES = 0.5, 6
local function onLanded(try)
  if not route then return end
  if Compat.IsOnTaxi() then
    if (try or 0) < Pure.LANDED_TRIES then
      C_Timer.After(Pure.LANDED_RETRY, function() Util.SafeCallAs("routes:landed", onLanded, (try or 0) + 1) end)
    end
    return
  end
  progress("landed")
end

local function watch()
  Bus:Listen("CRAFTBUDDY_POSITION_CHANGED", onPosition, OWNER)
  Events:On("ZONE_CHANGED_NEW_AREA", function() progress("zone") end, OWNER)
  Events:On("PLAYER_CONTROL_GAINED", function() onLanded(0) end, OWNER)
end

local function minutesText(seconds)
  return L:F("ROUTE_MINUTES", { n = Pure.Minutes(seconds) })
end

local function printSummary()
  local steps = {}
  for i, leg in ipairs(route.legs) do steps[i] = L["ROUTE_KIND_" .. leg.kind:upper()] end
  Util.Print(L:F("ROUTE_SUMMARY", { time = minutesText(route.seconds), steps = table_concat(steps, " > ") }))
end

-- The router (Waypoints:SetRouter): a route to the spawn, or nil to let Waypoints place a plain waypoint.
function Routes:Start(spawn, title)
  local c, wx, wy = ns.Services.Geo:ToWorld(spawn.m, spawn.x, spawn.y)
  local pos = ns.Services.Position:Get()
  if not (c and pos and pos.continentID and pos.wx) then
    finish("replaced")
    return nil
  end
  local goal = { kind = "goal", c = c, wx = wx, wy = wy, m = spawn.m, x = spawn.x, y = spawn.y, name = title,
    title = title }
  local found, noFlights = plan(pos, goal)
  if not found or found.walk then
    finish("replaced")
    return nil
  end
  local fresh = route == nil
  route = { goal = goal, legs = Pure.TrimReached(found.legs, pos), done = {}, seconds = found.seconds, noFlights = noFlights,
    continent = pos.continentID }
  if fresh then watch() end
  local provider = show("start")
  if provider and setting("chat") then printSummary() end
  if provider and setting("mapClick") ~= false and ns.DB:Get("hints.routes") ~= true then
    ns.DB:Set("hints.routes", true) -- the map shortcut, once
    Util.Print(L.ROUTE_HINT_MAP_CLICK)
  end
  return provider
end

-- The route being shown (read only), or nil.
function Routes:Get()
  return route
end

-- Plans the rest of the route again from where the player is (the route card's button).
function Routes:Recalculate()
  progress("recalculate")
end

-- Learns the flight points of the open flight map.
local function learn()
  local ids = Compat.GetKnownTaxiNodes()
  if not ids then return end
  local known, added = knownSet(), false
  for _, id in ipairs(ids) do
    if not known[id] then
      known[id] = true
      added = true
    end
  end
  if added then
    knownRevision = knownRevision + 1
    if route and setting("flights") ~= "all" then progress("recalculate") end
  end
end

local function onWaypoint(active, reason, previous)
  if not route then return end
  if reason == "set" then
    if not (active and active.leg) then finish("replaced") end
  elseif previous and previous.leg then
    if reason == "arrived" then
      progress("arrived")
    else
      finish(reason) -- "cleared" (✕) or "replaced" (the user's own waypoint)
    end
  end
end

local function applyRouter()
  local on = setting("auto") ~= false
  ns.Services.Waypoints:SetRouter(on and function(spawn, title) return Routes:Start(spawn, title) end or nil)
  return on
end

local function onSetting(path)
  if path == "settings.routes.auto" then
    if not applyRouter() and route then
      local goal = route.goal
      finish("off")
      ns.Services.Waypoints:Set(goal, goal.title) -- straight there, as before
    end
  elseif path == "settings.routes.flights" then
    knownRevision = knownRevision + 1
    if route then progress("recalculate") end
  end
end

---------------------------------------------------------------------------
-- Flight times measured in game (P25-4): from the flight map's click (TakeTaxiNode, hooked) to the landing
-- (PLAYER_CONTROL_GAINED off the taxi), kept per direct flight in CraftBuddyDB.routes.measured (the mean of the
-- last ones) and used over the client's own times.
---------------------------------------------------------------------------

Pure.MEASURE_MIN, Pure.MEASURE_MAX = 10, 1800 -- seconds a measured flight may take; anything else is dropped
Pure.MEASURE_WEIGHT = 0.5 -- a new measure's share of the kept mean

-- The kept time after one more flight of `seconds`.
function Pure.Measure(old, seconds)
  if type(seconds) ~= "number" or seconds < Pure.MEASURE_MIN or seconds > Pure.MEASURE_MAX then return old end
  if type(old) ~= "number" then return math_floor(seconds + 0.5) end
  return math_floor(old + (seconds - old) * Pure.MEASURE_WEIGHT + 0.5)
end

local flight -- { from, to, at }: the flight under way

local function measured()
  local m = ns.DB:IsReady() and ns.DB:Get("routes.measured")
  if type(m) ~= "table" then
    m = {}
    if ns.DB:IsReady() then ns.DB.global.routes = ns.DB.global.routes or {}; ns.DB.global.routes.measured = m end
  end
  return m
end
Routes.Measured = measured

local function docked()
  if not ns.DB:IsReady() then return {} end
  ns.DB.global.routes = ns.DB.global.routes or {}
  local d = ns.DB.global.routes.docked
  if type(d) ~= "table" then
    d = {}
    ns.DB.global.routes.docked = d
  end
  return d
end

-- The transport t is at its stop k now (the player got off there).
function Routes:Docked(t, k)
  local now = Compat.GetServerTime()
  if not (t and t.id and k and now) then return end
  docked()[t.id] = { stop = k, at = now }
end

Pure.NO_TIMETABLE = { tram = true, portal = true }

-- For a ride leg: seconds until its transport calls at the dock it leaves from (nil while not known), and its round.
function Routes:NextCall(leg)
  local t = leg and leg.t
  if not (t and leg.from and leg.from.stop) then return nil end
  if Pure.NO_TIMETABLE[t.kind] then return nil end -- the tram comes every minute or so, the portal is always there
  return Pure.NextArrival(t, docked()[t.id], leg.from.stop, Compat.GetServerTime()), t.cycle
end

local function onTakeTaxi(slot)
  local here, slots = Compat.TaxiNodeSlots()
  local to = slots and slots[slot]
  if here and to and here ~= to then flight = { from = here, to = to, at = GetTime() } end
end

local function onLanded()
  if not flight or Compat.IsOnTaxi() then return end
  local f = flight
  flight = nil
  local key = f.from .. ":" .. f.to
  local m = measured()
  m[key] = Pure.Measure(m[key], GetTime() - f.at)
  ns.Services.Routing:ApplyMeasured({ [key] = m[key] })
end

function Routes:Init()
  Bus:Listen("CRAFTBUDDY_WAYPOINT_CHANGED", onWaypoint, OWNER)
  Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", onSetting, OWNER)
  Events:On("TAXIMAP_OPENED", learn, OWNER)
  -- (an owner of its own: the route's legs switch their PLAYER_CONTROL_GAINED on and off under OWNER)
  Events:On("PLAYER_CONTROL_GAINED", function() Util.SafeCallAs("routes:landed", onLanded) end, "Routes.flights")
  if type(TakeTaxiNode) == "function" and type(hooksecurefunc) == "function" then
    hooksecurefunc("TakeTaxiNode", function(slot) Util.SafeCallAs("routes:taxi", onTakeTaxi, slot) end)
  end
  ns.Services.Routing:ApplyMeasured(measured())
  applyRouter()
end
