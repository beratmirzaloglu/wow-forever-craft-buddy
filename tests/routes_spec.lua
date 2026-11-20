-- Services/Routes.lua (P17-4, docs/22-FEATURE-ROUTES.md §Oyunda, ADR-033): taking Waypoints:Set over, one leg at a
-- time, the events that end a leg (arrival, the end of a flight, a new continent), waiting while flying and for a
-- transport, known flight points from the flight map, the settings and the chat summary.

local function vector(x, y)
  return { GetXY = function() return x, y end }
end

---------------------------------------------------------------------------
-- Pure rules
---------------------------------------------------------------------------

local Pure
do
  local env = T.WoW.NewEnv()
  Pure = T.WoW.Load(env, T.WoW.ReadToc()).Services.Routes.Pure
end

describe("Routes.Pure", function()
  local dock = { kind = "dock", c = 0, wx = 100, wy = 0, t = { kind = "zeppelin" }, m = 1, x = 0.5, y = 0.25 }
  local function pos(wx, c) return { continentID = c or 0, wx = wx, wy = 0, live = true } end

  it("knows a leg's end by the yards its kind allows", function()
    expect(Pure.Reached({ kind = "walk", to = dock }, pos(130))).toBe(true)
    expect(Pure.Reached({ kind = "walk", to = dock }, pos(150))).toBe(false)
    expect(Pure.Reached({ kind = "zeppelin", to = dock }, pos(290))).toBe(true)
    expect(Pure.Reached({ kind = "zeppelin", to = dock }, pos(100, 1))).toBe(false)
    expect(Pure.Reached({ kind = "walk", to = dock }, { continentID = 0, wx = 100, wy = 0, live = false })).toBe(false)
  end)

  it("ends the last walk only on the waypoint's own arrival", function()
    expect(Pure.Reached({ kind = "walk", to = dock }, pos(100), true)).toBe(false)
    expect(Pure.Reached({ kind = "walk", to = dock }, pos(100), true, true)).toBe(true)
  end)

  it("names a step by what finishes it", function()
    expect(Pure.StepKey({ kind = "walk", to = dock })).toBe("ROUTE_GO_ZEPPELIN")
    expect(Pure.StepKey({ kind = "walk", to = { kind = "flight" } })).toBe("ROUTE_GO_FLIGHT")
    expect(Pure.StepKey({ kind = "walk", to = dock }, true)).toBe("ROUTE_WALK")
    expect(Pure.StepKey({ kind = "fly", to = {} })).toBe("ROUTE_FLY")
    expect(Pure.StepKey({ kind = "boat", to = {} })).toBe("ROUTE_BOAT")
    expect(Pure.Arrival({ kind = "walk", to = dock })).toBe(40)
    expect(Pure.Arrival({ kind = "walk", to = dock }, true)).toBeNil()
    expect(Pure.Arrival({ kind = "fly", to = dock })).toBeNil()
  end)

  it("works out the transport's next call at a stop from where it was seen", function()
    local P = Pure
    local t = { cycle = 200, legs = { 80, 120 } }
    expect({ P.StopOffset(t, 1), P.StopOffset(t, 2) }).toEqual({ 0, 80 })
    local seen = { stop = 2, at = 1000 }
    expect(P.NextArrival(t, seen, 2, 1050)).toBe(150) -- back at stop 2 at 1200
    expect(P.NextArrival(t, seen, 1, 1010)).toBe(110) -- at stop 1 at 920, 1120, ...
    expect(P.NextArrival(t, seen, 2, 1000 + P.DOCKED_FRESH + 1)).toBeNil()
    expect(P.NextArrival(t, nil, 2, 1000)).toBeNil()
  end)

  it("walks through the gates between zones as one walk, a gate reached a little farther off", function()
    local gate1 = { kind = "gate", c = 0, wx = 500, wy = 0, name = "Thandol Span", m = 1, x = 0.1, y = 0.1 }
    local gate2 = { kind = "gate", c = 0, wx = 900, wy = 0, name = "Thoradin's Wall", m = 1, x = 0.2, y = 0.2 }
    local goal = { kind = "goal", c = 0, wx = 1000, wy = 300 }
    local legs = {
      { kind = "walk", from = { kind = "start", c = 0, wx = 0, wy = 0 }, to = gate1, seconds = 90 },
      { kind = "walk", from = gate1, to = gate2, seconds = 70 },
      { kind = "walk", from = gate2, to = dock, seconds = 60 },
      { kind = "zeppelin", from = dock, to = goal, seconds = 300, t = dock.t },
    }
    local steps, current = Pure.Steps({ legs = legs, done = {} })
    expect({ #steps, current, steps[1].kind, #steps[1].legs, steps[1].seconds }).toEqual({ 1, 1, "zeppelin", 4, 520 })
    -- the last walk through a gate is one step too
    steps = Pure.Steps({ done = { legs[1] }, legs = { legs[2], { kind = "walk", from = gate2, to = goal, seconds = 60 } } })
    expect({ #steps, steps[1].kind, steps[1].current, steps[1].done, #steps[1].legs }).toEqual({ 1, "walk", true, false, 3 })
    expect({ Pure.Reached(legs[1], pos(570)), Pure.Reached(legs[1], pos(590)) }).toEqual({ true, false })
    expect({ Pure.StepKey(legs[1]), Pure.Arrival(legs[1]) }).toEqual({ "ROUTE_WALK", 60 })
  end)

  it("rounds to whole minutes, at least one", function()
    expect(Pure.Minutes(20)).toBe(1)
    expect(Pure.Minutes(150)).toBe(3)
    expect(Pure.Minutes(nil)).toBe(1)
    expect(Pure.SameTarget({ m = 1, x = 0.5, y = 0.25 }, dock)).toBe(true)
    expect(Pure.SameTarget({ m = 2, x = 0.5, y = 0.25 }, dock)).toBe(false)
  end)
end)

---------------------------------------------------------------------------
-- Service against a fake client: map 100 on continent 0 and map 200 on continent 1, 10 000 yards each
-- (x * 10 000 = world yards). Alliance flight points Alpha and Beta on 100, the Horde's Gamma, and an Alliance
-- boat from West Dock (100) to East Dock (200). The goal stands in the middle of 200.
---------------------------------------------------------------------------

local GOAL = { m = 200, x = 0.5, y = 0.5 }
local NEAR = { m = 100, x = 0.12, y = 0.13 }

local function travel()
  return {
    flights = {
      [1] = { "Alpha, Zone", 0, 1000, 1000, 100, 10, 10, f = "A" },
      [2] = { "Beta, Zone", 0, 9000, 1000, 100, 90, 10, f = "A" },
      [3] = { "Gamma, Zone", 0, 1000, 9000, 100, 10, 90, f = "H" },
    },
    links = { [1] = { [2] = 60 }, [2] = { [1] = 60 } },
    transports = {
      { id = 9, kind = "boat", f = "A", cycle = 200, legs = { 80, 80 },
        stops = { { 0, 9000, 2000, 100, 90, 20, "West Dock" }, { 1, 1000, 1000, 200, 10, 10, "East Dock" } } },
    },
  }
end

-- state: faction, saved (CraftBuddyDB), savedChar (CraftBuddyCharDB); the player on state.map at state.x, state.y.
local function start(state)
  state.map, state.x, state.y = state.map or 100, state.x or 0.1, state.y or 0.12
  state.routes = {}
  -- the flight paths to learn on the way have tests of their own (state.learn); the others plan without them
  if not state.learn then
    state.saved = state.saved or {}
    state.saved.settings = state.saved.settings or {}
    state.saved.settings.routes = state.saved.settings.routes or {}
    if state.saved.settings.routes.learnFlights == nil then state.saved.settings.routes.learnFlights = false end
  end
  local env, ctl = T.WoW.NewEnv({ globals = {
    UnitFactionGroup = function() return state.faction or "Alliance" end,
    UnitClass = function() return "Localized", "WARRIOR" end,
    UnitLevel = function() return 20 end,
    UnitOnTaxi = function() return state.taxi == true end,
    GetServerTime = function() return state.server or 1000000 end,
    GetTaxiMapID = function() return 1415 end,
    TakeTaxiNode = function(slot) state.took = slot end,
    C_TaxiMap = { GetAllTaxiNodes = function() return state.taxiNodes end },
    C_Map = {
      GetBestMapForUnit = function() return state.map end,
      GetPlayerMapPosition = function() return vector(state.x, state.y) end,
      GetWorldPosFromMapPos = function(mapID, p)
        if mapID == 100 then return 0, vector(p.x * 10000, p.y * 10000) end
        if mapID == 200 then return 1, vector(p.x * 10000, p.y * 10000) end
      end,
      GetMapInfo = function(mapID) return ({ [100] = { name = "West", mapType = 3 }, [200] = { name = "East", mapType = 3 } })[mapID] end,
    },
  } })
  env.CraftBuddyDB = state.saved
  env.CraftBuddyCharDB = state.savedChar
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ns.Data.LoadTravel = function()
    local d = travel()
    d.walk = state.walk
    return d
  end
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
  ns.Bus:Listen("CRAFTBUDDY_ROUTE_CHANGED", function(route, reason) state.routes[#state.routes + 1] = reason end, "test")
  local t = { state = state, env = env, ctl = ctl, ns = ns, Routes = ns.Services.Routes, Waypoints = ns.Services.Waypoints }
  function t.move(map, x, y)
    state.map, state.x, state.y = map, x, y
    ns.Services.Position:Update()
  end
  function t.kinds()
    local out = {}
    for i, leg in ipairs(t.Routes:Get().legs) do out[i] = leg.kind end
    return out
  end
  function t.title()
    local w = t.Waypoints:GetActive()
    return w and w.title
  end
  function t.learn(ids)
    state.taxiNodes = {}
    for _, id in ipairs(ids) do state.taxiNodes[#state.taxiNodes + 1] = { nodeID = id, state = 1 } end
    state.taxiNodes[#state.taxiNodes + 1] = { nodeID = 99, state = 2 } -- on the map, not known
    ctl.Fire("TAXIMAP_OPENED", 1)
  end
  return t
end

describe("Routes", function()
  it("turns a waypoint on another continent into a route, without flights before a flight map was open", function()
    local t = start({})
    expect(t.Waypoints:Set(GOAL, "Thrall")).toBe("CraftBuddy")
    local route = t.Routes:Get()
    expect(t.kinds()).toEqual({ "walk", "boat", "walk" })
    expect(route.noFlights).toBe(true)
    expect(route.goal.title).toBe("Thrall")
    expect(t.Waypoints:GetActive().leg).toBe(true)
    expect(t.title()).toBe("Go to the boat · West Dock")
    expect(t.Waypoints:GetActive().arrival).toBe(40)
    expect(t.state.routes).toEqual({ "start" })
  end)

  it("learns the known flight points from the flight map and plans with them", function()
    local t = start({})
    t.Waypoints:Set(GOAL, "Thrall")
    t.learn({ 1, 2 })
    expect(t.env.CraftBuddyCharDB.routes.known).toEqual({ [1] = true, [2] = true })
    expect(t.kinds()).toEqual({ "walk", "fly", "walk", "boat", "walk" })
    expect(t.title()).toBe("Go to the flight master · Alpha")
    expect(t.Routes:Get().noFlights).toBe(false)
    expect(t.state.routes).toEqual({ "start", "replan" })
  end)

  it("moves on after a flight when the client still says on taxi as control comes back", function()
    -- user report 2026-11-15: landed at Sentinel Hill, the step stayed "Fly" until Plan again
    local t = start({ savedChar = { routes = { known = { [1] = true, [2] = true } } } })
    t.Waypoints:Set(GOAL, "Thrall")
    t.move(100, 0.1, 0.1)
    expect(t.kinds()).toEqual({ "fly", "walk", "boat", "walk" })
    t.state.taxi = true
    t.move(100, 0.9, 0.1)
    t.ctl.Fire("PLAYER_CONTROL_GAINED") -- control back, the taxi flag not cleared yet
    expect(t.kinds()).toEqual({ "fly", "walk", "boat", "walk" })
    t.state.taxi = false
    t.ctl.Advance(t.Routes.Pure.LANDED_RETRY)
    expect(t.kinds()).toEqual({ "walk", "boat", "walk" })
  end)

  it("moves on after a flight on the next position once off the taxi", function()
    local t = start({ savedChar = { routes = { known = { [1] = true, [2] = true } } } })
    t.Waypoints:Set(GOAL, "Thrall")
    t.move(100, 0.1, 0.1)
    t.state.taxi = true
    t.move(100, 0.9, 0.1)
    t.state.taxi = false -- no landing event at all
    t.move(100, 0.9, 0.101)
    expect(t.kinds()).toEqual({ "walk", "boat", "walk" })
  end)

  it("uses every flight point of the faction when asked", function()
    local t = start({ saved = { settings = { routes = { flights = "all" } } } })
    t.Waypoints:Set(GOAL, "Thrall")
    expect(t.kinds()).toEqual({ "walk", "fly", "walk", "boat", "walk" })
  end)

  it("shows the legs one by one as the events end them, waiting while flying and for the boat", function()
    local t = start({ savedChar = { routes = { known = { [1] = true, [2] = true } } } })
    t.Waypoints:Set(GOAL, "Thrall")
    t.move(100, 0.1, 0.1) -- at Alpha's flight master
    expect(t.kinds()).toEqual({ "fly", "walk", "boat", "walk" })
    expect(#t.Routes:Get().done).toBe(1)
    expect(t.title()).toBe("Fly · Beta")

    t.state.taxi = true
    t.move(100, 0.9, 0.1) -- landing at Beta, still on the flight
    t.ctl.Fire("ZONE_CHANGED_NEW_AREA")
    expect(t.kinds()).toEqual({ "fly", "walk", "boat", "walk" })
    t.state.taxi = false
    t.ctl.Fire("PLAYER_CONTROL_GAINED")
    expect(t.kinds()).toEqual({ "walk", "boat", "walk" })
    expect(t.title()).toBe("Go to the boat · West Dock")

    t.move(100, 0.9, 0.2) -- on the pier
    expect(t.kinds()).toEqual({ "boat", "walk" })
    expect(t.title()).toBe("Take the boat · East Dock")
    local before = #t.state.routes
    t.ctl.Fire("ZONE_CHANGED_NEW_AREA") -- waiting for the boat: no new plan
    expect(#t.state.routes).toBe(before)

    t.move(200, 0.1, 0.1) -- the boat docks on the other continent
    expect(t.kinds()).toEqual({ "walk" })
    expect(t.title()).toBe("Thrall")
    expect(#t.Routes:Get().done).toBe(4)

    t.move(200, 0.5, 0.5)
    expect(t.Routes:Get()).toBeNil()
    expect(t.state.routes[#t.state.routes]).toBe("arrived")
    expect(t.Waypoints:GetActive()).toBeNil()
  end)

  it("waits a few yards off the pier without walking there again and again (55/57 walks: 2026-11-13)", function()
    local t = start({})
    t.Waypoints:Set(GOAL, "Thrall")
    t.move(100, 0.9, 0.2025) -- 25 yd from the dock: the walk there is done
    for _ = 1, 5 do
      t.move(100, 0.9, 0.2025 + 0.0001) -- standing about, waiting for the boat
      t.move(100, 0.9, 0.2025)
      t.ctl.Fire("ZONE_CHANGED_NEW_AREA")
    end
    expect(t.kinds()).toEqual({ "boat", "walk" })
    expect(#t.Routes:Get().done).toBe(1)
    expect(t.title()).toBe("Take the boat · East Dock")
  end)

  it("plans again from where the player is on a new zone", function()
    local t = start({ savedChar = { routes = { known = { [1] = true, [2] = true } } } })
    t.Waypoints:Set(GOAL, "Thrall")
    t.move(100, 0.9, 0.12) -- walked to Beta instead of Alpha
    t.ctl.Fire("ZONE_CHANGED_NEW_AREA")
    expect(t.kinds()).toEqual({ "walk", "boat", "walk" })
    expect(t.state.routes[#t.state.routes]).toBe("replan")
  end)

  it("keeps a short walk a plain waypoint", function()
    local t = start({})
    t.Waypoints:Set(NEAR, "Near")
    expect(t.Routes:Get()).toBeNil()
    expect(t.Waypoints:GetActive().leg).toBeNil()
    expect(t.title()).toBe("Near")
  end)

  it("ends the route on ✕ and gives way to a new waypoint", function()
    local t = start({})
    t.Waypoints:Set(GOAL, "Thrall")
    t.Waypoints:Clear()
    expect(t.Routes:Get()).toBeNil()
    expect(t.state.routes[#t.state.routes]).toBe("cleared")
    t.Waypoints:Set(GOAL, "Thrall")
    t.Waypoints:Set(NEAR, "Near")
    expect(t.Routes:Get()).toBeNil()
    expect(t.title()).toBe("Near")
    expect(t.state.routes[#t.state.routes]).toBe("replaced")
  end)

  it("keeps the Horde off the Alliance boat", function()
    local t = start({ faction = "Horde" })
    t.Waypoints:Set(GOAL, "Thrall")
    expect(t.Routes:Get()).toBeNil()
    expect(t.title()).toBe("Thrall")
  end)

  it("places plain waypoints with routes off, and turns a route back into one", function()
    local t = start({})
    t.Waypoints:Set(GOAL, "Thrall")
    t.ns.DB:Set("settings.routes.auto", false)
    expect(t.Routes:Get()).toBeNil()
    expect(t.state.routes[#t.state.routes]).toBe("off")
    expect({ t.title(), t.Waypoints:GetActive().leg }).toEqual({ "Thrall", nil })
    t.Waypoints:Set(GOAL, "Thrall")
    expect(t.Routes:Get()).toBeNil()
    t.ns.DB:Set("settings.routes.auto", true)
    t.Waypoints:Set(GOAL, "Thrall")
    expect(t.Routes:Get() ~= nil).toBe(true)
  end)

  it("writes the steps to chat when asked, in both languages", function()
    local t = start({ saved = { settings = { language = "enUS", routes = { chat = true } } } })
    t.Waypoints:Set(GOAL, "Thrall")
    expect(t.ctl.ChatText()).toContain("Route, about 45 min: Walk > Boat > Walk")
    t.ns.Locale:Set("trTR")
    t.Waypoints:Set(GOAL, "Thrall")
    expect(t.ctl.ChatText()).toContain("Rota, yaklaşık 45 dk: Yürü > Gemi > Yürü")
    expect(t.title()).toBe("Gemiye git · West Dock")
  end)
end)

describe("Flight paths to learn on the way", function()
  it("stops at an unknown flight master a short way off a walk, and not at one far off", function()
    local P = Pure
    local a, b = { c = 0, wx = 0, wy = 0 }, { c = 0, wx = 1000, wy = 0 }
    local walk = { kind = "walk", from = a, to = b, seconds = 1000 * 1.3 / 7 }
    local near = { kind = "flight", id = 5, c = 0, wx = 500, wy = 60, name = "Near" } -- ~7 yd more walking
    local far = { kind = "flight", id = 6, c = 0, wx = 500, wy = 900, name = "Far" }
    local legs, added = P.LearnStops({ walk }, { far, near }, 7)
    expect({ #legs, legs[1].learn, legs[1].to.name, legs[2].to == b, legs[2].learn }).toEqual({ 2, true, "Near", true, nil })
    expect(added > 0 and added < P.LEARN_DETOUR).toBe(true)
    expect(P.StepKey(legs[1], false)).toBe("ROUTE_LEARN")
    local same = P.LearnStops({ walk }, {}, 7)
    expect(same[1]).toBe(walk)
    local boat = { kind = "boat", from = a, to = b, seconds = 100 }
    expect(P.LearnStops({ boat }, { near }, 7)[1]).toBe(boat) -- only walks
  end)

  it("puts the unknown flight master on the way into the route, and drops it once learned", function()
    local t = start({ learn = true })
    t.Waypoints:Set(GOAL, "Thrall")
    expect(t.kinds()).toEqual({ "walk", "walk", "boat", "walk" })
    expect(t.title()).toBe("Learn the flight path · Alpha")
    expect(t.ns.UI.NavPill:GetFrame().name:GetText()).toBe("1/3 · Learn the flight path: Alpha")
    t.learn({ 1 }) -- talked to Alpha's flight master: the flight map opened
    expect(t.kinds()).toEqual({ "walk", "boat", "walk" })
    expect(t.title()).toBe("Go to the boat · West Dock")
  end)

  it("adds none with every flight point counted or the setting off", function()
    local all = start({ learn = true, saved = { settings = { routes = { flights = "all" } } } })
    all.Waypoints:Set(GOAL, "Thrall")
    expect(all.title()).toBe("Go to the flight master · Alpha")
    local off = start({ learn = true, saved = { settings = { routes = { learnFlights = false } } } })
    off.Waypoints:Set(GOAL, "Thrall")
    expect(off.kinds()).toEqual({ "walk", "boat", "walk" })
  end)
end)

describe("The route's flight on the flight map", function()
  it("picks the flight now, or the one after the walk to its flight master, and nothing else", function()
    local _, _, ns = T.WoW.Boot()
    local P = ns.UI.TaxiHighlight.Pure
    local beta = { kind = "flight", id = 2 }
    expect(P.Target({ legs = { { kind = "fly", to = beta } } })).toBe(beta)
    expect(P.Target({ legs = { { kind = "walk", to = {} }, { kind = "fly", to = beta } } })).toBe(beta)
    expect(P.Target({ legs = { { kind = "walk", to = {} }, { kind = "boat", to = {} } } })).toBeNil()
    expect(P.Target({ legs = { { kind = "boat", to = {} }, { kind = "fly", to = beta } } })).toBeNil()
    expect(P.Target(nil)).toBeNil()
  end)

  it("glows on the flight point to fly to while the flight map is open", function()
    local t = start({ savedChar = { routes = { known = { [1] = true, [2] = true } } } })
    local H = t.ns.UI.TaxiHighlight
    expect(H:GetState().listening).toBe(false) -- no route: the flight map is not heard
    t.Waypoints:Set(GOAL, "Thrall")
    expect(H:GetState().listening).toBe(true)
    t.ctl.CreateFrame("Frame", "TaxiFrame")
    t.ctl.CreateFrame("Button", "TaxiButton1")
    local beta = t.ctl.CreateFrame("Button", "TaxiButton2")
    t.state.taxiNodes = { { nodeID = 1, slotIndex = 1, state = 0 }, { nodeID = 2, slotIndex = 2, state = 1 } }
    t.move(100, 0.1, 0.1) -- at Alpha's flight master
    t.ctl.Fire("TAXIMAP_OPENED", 1)
    t.ctl.Advance(0)
    expect(t.ctl.errors).toEqual({})
    expect({ H:GetState().shown, H:GetState().on == beta }).toEqual({ true, true })
    t.ctl.Fire("TAXIMAP_CLOSED")
    expect(H:GetState().shown).toBe(false)
    t.Waypoints:Clear()
    expect(H:GetState().listening).toBe(false)
  end)

  it("glows on another addon's flight map pin when the game's map is not drawn (OpenMap Flightmap)", function()
    local t = start({ savedChar = { routes = { known = { [1] = true, [2] = true } } } })
    local H = t.ns.UI.TaxiHighlight
    t.Waypoints:Set(GOAL, "Thrall")
    -- the addon's own map: pins that carry the node (OpenMap: pin.node), the game's buttons hidden under it
    local map = t.ctl.CreateFrame("Frame", "SomeFlightMap", t.env.UIParent)
    local alpha = t.ctl.CreateFrame("Button", nil, map)
    alpha.node = 1
    local beta = t.ctl.CreateFrame("Button", nil, map)
    beta.node = 2
    local hiddenButton = t.ctl.CreateFrame("Button", "TaxiButton2")
    hiddenButton:Hide()
    t.state.taxiNodes = { { nodeID = 1, slotIndex = 1, state = 0 }, { nodeID = 2, slotIndex = 2, state = 1 } }
    t.move(100, 0.1, 0.1)
    t.ctl.Fire("TAXIMAP_OPENED", 1)
    t.ctl.Advance(0)
    expect({ H:GetState().shown, H:GetState().on == beta, H:GetState().card }).toEqual({ true, true, false })
    t.ctl.Fire("TAXIMAP_CLOSED")
    t.Waypoints:Clear()
    expect(t.ctl.errors).toEqual({})
  end)

  it("glows on OpenMap Flightmap's pin (pin.node = { slot, omID, isTaxiSlot }) and follows its pool", function()
    local t = start({ savedChar = { routes = { known = { [1] = true, [2] = true } } } })
    local H = t.ns.UI.TaxiHighlight
    t.Waypoints:Set(GOAL, "Thrall")
    -- STBU_OpenMapFlightmap's TaxiMap.lua: pins from a pool, pin.node = the flight map node's table (omID may be nil)
    local view = t.ctl.CreateFrame("Frame", "STBU_OpenMapFlightViewport", t.env.UIParent)
    local p1 = t.ctl.CreateFrame("Button", nil, view)
    local p2 = t.ctl.CreateFrame("Button", nil, view)
    p1.node = { slot = 1, name = "Alpha", state = "CURRENT", isTaxiSlot = true }
    p2.node = { slot = 2, name = "Beta", state = "REACHABLE", isTaxiSlot = true }
    t.state.taxiNodes = { { nodeID = 1, slotIndex = 1, state = 0 }, { nodeID = 2, slotIndex = 2, state = 1 } }
    t.move(100, 0.1, 0.1)
    t.ctl.Fire("TAXIMAP_OPENED", 1)
    t.ctl.Advance(0)
    expect({ H:GetState().shown, H:GetState().on == p2 }).toEqual({ true, true })
    -- the map redraws: its pins are handed out again, Beta's is now p1
    p1.node, p2.node = p2.node, p1.node
    t.ctl.Advance(0.5)
    expect({ H:GetState().shown, H:GetState().on == p1 }).toEqual({ true, true })
    -- Beta goes out of the map's view: the card comes; it comes back into view: the glow again
    p1:Hide()
    t.ctl.Advance(0.5)
    expect({ H:GetState().shown, H:GetState().card }).toEqual({ false, true })
    p1:Show()
    t.ctl.Advance(2)
    expect({ H:GetState().shown, H:GetState().on == p1, H:GetState().card }).toEqual({ true, true, false })
    t.ctl.Fire("TAXIMAP_CLOSED")
    expect(H:GetState().shown).toBe(false)
    t.Waypoints:Clear()
    expect(t.ctl.errors).toEqual({})
  end)

  it("says where to fly with a button that flies there when no pin on the screen shows the point", function()
    local t = start({ savedChar = { routes = { known = { [1] = true, [2] = true } } } })
    local H = t.ns.UI.TaxiHighlight
    t.Waypoints:Set(GOAL, "Thrall")
    t.state.taxiNodes = { { nodeID = 1, slotIndex = 1, state = 0, name = "Alpha" },
      { nodeID = 2, slotIndex = 2, state = 1, name = "Beta" } }
    t.move(100, 0.1, 0.1)
    t.ctl.Fire("TAXIMAP_OPENED", 1)
    t.ctl.Advance(0.2)
    expect(H:GetState().card).toBe(false) -- a moment for the map to lay its points out
    t.ctl.Advance(0.6)
    expect({ H:GetState().card, H:GetState().cardText }).toEqual({ true, "Flight: Beta" })
    local fly = H:GetState().cardButton
    fly:GetScript("OnClick")(fly, "LeftButton")
    expect(t.state.took).toBe(2)
    t.ctl.Fire("TAXIMAP_CLOSED")
    expect(H:GetState().card).toBe(false)
    t.Waypoints:Clear()
    expect(t.ctl.errors).toEqual({})
  end)
end)

describe("Routes on the Nav Pill and the route card", function()
  local function pill(t) return t.ns.UI.NavPill:GetFrame() end
  local function texts(t)
    local f = pill(t)
    return { f.name:GetText(), f.detail:GetText() }
  end
  local function click(frame, button)
    frame:GetScript("OnMouseDown")(frame, button)
    frame:GetScript("OnMouseUp")(frame, button)
  end
  local function known() return { savedChar = { routes = { known = { [1] = true, [2] = true } } } } end

  it("shows the step, its glyph and what to do now, and goes on without \"You've arrived\"", function()
    local t = start(known())
    t.Waypoints:Set(GOAL, "Thrall")
    local f = pill(t)
    expect(texts(t)[1]).toBe("1/3 · Flight: Beta")
    expect(texts(t)[2]).toContain("Flight master: Alpha · ")
    expect({ f.kind:IsShown(), f.glyph, f.mini:IsShown(), f.arrow:IsShown() })
      .toEqual({ true, "flight", true, false })

    t.move(100, 0.1, 0.1)
    expect(t.ns.UI.NavPill:IsArriving()).toBe(false)
    expect(texts(t)).toEqual({ "1/3 · Flight: Beta", "Talk to the flight master" })
    expect(f.mini:IsShown()).toBe(false)
    t.state.taxi = true
    t.move(100, 0.5, 0.1)
    expect(texts(t)[2]).toBe("In flight · ~1 min")

    t.move(100, 0.9, 0.1)
    t.state.taxi = false
    t.ctl.Fire("PLAYER_CONTROL_GAINED")
    expect(texts(t)[1]).toBe("2/3 · Boat: East Dock")
    expect(texts(t)[2]).toContain("Dock: West Dock · ")
    expect(f.glyph).toBe("boat")
    t.move(100, 0.9, 0.2)
    expect(texts(t)[2]).toBe("Board when the boat docks · one every ~3 min") -- not seen yet: its round
    t.move(100, 0.5, 0.2) -- sailing away from the dock
    expect(texts(t)[2]).toBe("On board · ~1 min")

    t.move(200, 0.1, 0.1)
    expect(texts(t)[1]).toBe("3/3 · Thrall")
    expect(texts(t)[2]).toContain(" · East")
    expect(f.glyph).toBe("walk")
    t.move(200, 0.5, 0.5)
    expect(t.ns.UI.NavPill:IsArriving()).toBe(true)
    expect(texts(t)[1]).toBe("You've arrived")
  end)

  it("learns the boat's timetable from a ride and says when it comes back", function()
    local t = start({})
    t.state.server = 1000
    t.Waypoints:Set(GOAL, "Thrall")
    t.move(100, 0.9, 0.2) -- West Dock
    t.move(200, 0.1, 0.1) -- off the boat at East Dock (stop 2) at 1000
    expect(t.env.CraftBuddyDB.routes.docked[9]).toEqual({ stop = 2, at = 1000 })
    t.Waypoints:Set({ m = 100, x = 0.5, y = 0.5 }, "Home") -- and back: the boat leaves East Dock again at 1200, 1400 ...
    t.state.server = 1170
    t.move(200, 0.1, 0.1)
    t.ctl.Advance(1) -- the pill's own tick
    expect(texts(t)[2]).toBe("Board when the boat docks · Boat in ~30 s")
    t.state.server = 1000 + 24 * 3600 + 1 -- a day later: not trusted any more
    t.move(200, 0.1, 0.1001)
    t.ctl.Advance(1)
    expect(texts(t)[2]).toBe("Board when the boat docks · one every ~3 min")
  end)

  it("opens the route card on a click: every step with its time, and plans again", function()
    local t = start(known())
    t.Waypoints:Set(GOAL, "Thrall")
    click(pill(t), "LeftButton")
    local Card = t.ns.UI.RouteCard
    expect(Card:IsShown()).toBe(true)
    local card = Card:GetFrame()
    local rows = {}
    for i, r in ipairs(card.rows) do
      if r:IsShown() then rows[i] = { r.title:GetText(), r.sub:GetText(), r.time:GetText(), r.bg:IsShown() } end
    end
    expect(rows).toEqual({
      { "Fly", "Alpha > Beta", "2 min", true },
      { "Take the boat", "West Dock > East Dock", "~6 min", false },
      { "Walk", "East Dock > Thrall", "18 min", false },
    })
    local minutes = t.Routes.Pure.Minutes(t.Routes:Get().seconds)
    expect(card.header:GetText()).toBe("ROUTE · ~" .. minutes .. " MIN")
    expect(card.note:IsShown()).toBe(false)
    expect(card:GetParent()).toBe(pill(t))
    local tip = card.rows[2].craftbuddyTooltip()
    expect({ tip[1][1], tip[2][1], tip[3][1] }).toEqual({ "Take the boat", "West Dock > East Dock", "~6 min" }) -- in full

    t.move(100, 0.1, 0.1) -- the first walk is behind: the step stays current until the flight ends
    expect(card.rows[1].bg:IsShown()).toBe(true)
    card.again:GetScript("OnClick")(card.again, "LeftButton")
    expect(Card:IsShown()).toBe(true)
    click(pill(t), "LeftButton")
    expect(Card:IsShown()).toBe(false)
  end)

  it("says how to learn flight points, in both languages, and closes with the route", function()
    local t = start({})
    t.Waypoints:Set(GOAL, "Thrall")
    local f = pill(t)
    click(f, "LeftButton")
    local card = t.ns.UI.RouteCard:GetFrame()
    expect(card.note:IsShown()).toBe(true)
    expect(card.note:GetText()).toContain("flight master")
    t.ns.Locale:Set("trTR")
    expect(card.rows[1].title:GetText()).toBe("Gemiye bin")
    expect(texts(t)[1]).toBe("1/2 · Gemi: East Dock")
    expect(card.header:GetText()).toContain("ROTA · ~")
    t.Waypoints:Clear()
    expect(t.ns.UI.RouteCard:IsShown()).toBe(false)
  end)

  it("does not open a card for a plain waypoint, nor after a drag", function()
    local t = start(known())
    t.Waypoints:Set(NEAR, "Near")
    click(pill(t), "LeftButton")
    expect(t.ns.UI.RouteCard:IsShown()).toBe(false)
    t.Waypoints:Set(GOAL, "Thrall")
    local f = pill(t)
    f:GetScript("OnMouseDown")(f, "LeftButton")
    f:GetScript("OnDragStart")(f)
    f:GetScript("OnDragStop")(f)
    f:GetScript("OnMouseUp")(f, "LeftButton")
    expect(t.ns.UI.RouteCard:IsShown()).toBe(false)
  end)
end)

describe("Measured flight times (P25-4)", function()
  local Pure
  do
    local env = T.WoW.NewEnv()
    Pure = T.WoW.Load(env, T.WoW.ReadToc()).Services.Routes.Pure
  end

  it("keeps a mean of the flights taken and drops what cannot be a flight", function()
    expect(Pure.Measure(nil, 70.4)).toBe(70)
    expect(Pure.Measure(70, 90)).toBe(80)
    expect(Pure.Measure(80, 3)).toBe(80)
    expect(Pure.Measure(80, 5000)).toBe(80)
  end)

  it("times a flight from the click to the landing and routes with it", function()
    local s = { taxi = false, now = 100 }
    local env, ctl, ns = T.WoW.Boot({ globals = {
      GetTime = function() return s.now end,
      UnitOnTaxi = function() return s.taxi end,
      GetTaxiMapID = function() return 1415 end,
      TakeTaxiNode = function() end,
      C_TaxiMap = { GetAllTaxiNodes = function()
        return { { nodeID = 2, state = 0, slotIndex = 1 }, { nodeID = 4, state = 1, slotIndex = 2 } }
      end },
    } })
    env.TakeTaxiNode(2) -- the hook sees Stormwind -> Sentinel Hill
    s.taxi, s.now = true, 110
    ctl.Fire("PLAYER_CONTROL_LOST")
    s.taxi, s.now = false, 160
    ctl.Fire("PLAYER_CONTROL_GAINED")
    expect(env.CraftBuddyDB.routes.measured["2:4"]).toBe(60)
    expect(ns.Services.Routing:Data().links[2][4]).toBe(60) -- the client said 72
  end)
end)

describe("Walking between zones on the way (user report 2026-11-15)", function()
  -- map 100 split into two zones by a wall: west (1) and east (2) of world X 5000, one pass at its far end
  local WALK = {
    zones = { [1] = { 0, 0, 0, 5000, 10000, "West" }, [2] = { 0, 5000, 0, 10000, 10000, "East" } },
    gates = { { 1, 2, 0, 5000, 9000, 100, 50, 90, "The Pass" } },
  }
  local function texts(t)
    local f = t.ns.UI.NavPill:GetFrame()
    return { f.name:GetText(), f.detail:GetText() }
  end

  it("leads a walk round the wall through its pass, then on to the goal", function()
    local t = start({ walk = WALK })
    t.Waypoints:Set({ m = 100, x = 0.9, y = 0.12 }, "Far Side") -- straight over the wall it would be 8000 yards
    expect(t.kinds()).toEqual({ "walk", "walk" })
    expect(t.title()).toBe("Walk · The Pass")
    expect(texts(t)[1]).toBe("1/1 · Far Side")
    expect(texts(t)[2]).toContain("On the way: The Pass")
    expect(t.Routes:Get().seconds > 8000 * 1.3 / 7 * 2).toBe(true)
    t.move(100, 0.505, 0.9) -- at the pass
    expect(t.ctl.errors).toEqual({})
    expect(t.kinds()).toEqual({ "walk" })
    expect(t.title()).toBe("Far Side")
    expect(texts(t)[1]).toBe("1/1 · Far Side")
  end)

  it("stays a plain waypoint for a short way into the next zone", function()
    local t = start({ walk = WALK })
    t.move(100, 0.49, 0.92) -- by the pass, the goal just through it
    t.Waypoints:Set({ m = 100, x = 0.52, y = 0.9 }, "Over There")
    expect(t.Routes:Get()).toBeNil()
    expect(t.title()).toBe("Over There")
  end)
end)

describe("Route card rows", function()
  it("names the start Here, not ?, and a tram ride by its kind", function()
    local _, _, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
    local Row = ns.UI.RouteCard.Pure.Row
    local row = Row({ kind = "walk", seconds = 600, main = { learn = true, kind = "walk", from = { kind = "start" },
      to = { name = "Thorium Point" } } }, { goal = { title = "Map" } }, false)
    expect({ row.title, row.sub }).toEqual({ "Learn the flight path", "Here > Thorium Point" }) -- user report 2026-11-14
    row = Row({ kind = "tram", seconds = 160, main = { kind = "tram", from = { name = "Stormwind City" },
      to = { name = "Ironforge" } } }, { goal = { title = "Map" } }, false)
    expect({ row.title, row.sub, row.glyph, row.time }).toEqual({ "Take the Deeprun Tram", "Stormwind City > Ironforge", "tram", "~3 min" })
    -- the last walk through gates: from where it starts, not from its last gate
    local gate = { kind = "gate", name = "Thoradin's Wall" }
    row = Row({ kind = "walk", seconds = 900, legs = { { kind = "walk", from = { name = "Menethil Harbor" }, to = gate },
      { kind = "walk", from = gate, to = { kind = "goal" } } }, main = { kind = "walk", from = gate, to = { kind = "goal" } } },
      { goal = { title = "Shadowfang Keep" } }, true)
    expect({ row.title, row.sub }).toEqual({ "Walk", "Menethil Harbor > Shadowfang Keep" })
  end)
end)
