-- UI/Pins/MinimapPins.lua: pure placement (offsets, edge arrows, rotation, square minimaps), the
-- CraftBuddy waypoint's pin and its tooltip against stub frames (docs/14-FEATURE-NAVIGATION.md).

local PI = math.pi
local EPS = 1e-9

local function vector(x, y)
  return { GetXY = function() return x, y end }
end

local Pure
do
  local env = T.WoW.NewEnv()
  Pure = T.WoW.Load(env, T.WoW.ReadToc()).UI.MinimapPins.Pure
end

-- The player stands at the world origin on continent 0; targets are given as world points.
local HERE = { live = true, continentID = 0, wx = 0, wy = 0 }
local function target(wx, wy, c) return { spawn = { c = c or 0, wx = wx, wy = wy } } end

local function place(targets, opts)
  opts = opts or {}
  local ctx = {
    pos = opts.pos == nil and HERE or opts.pos, radius = opts.radius == nil and 100 or opts.radius, halfWidth = 70,
    shape = opts.shape, rotate = opts.rotate, facing = opts.facing,
    edgeArrows = opts.edgeArrows ~= false,
    world = function(spawn) if spawn.c then return spawn.c, spawn.wx, spawn.wy end end,
  }
  return Pure.Place(targets, ctx)
end

describe("MinimapPins.Pure.Place", function()
  it("puts an in-range pin at its offset from the center (north is up)", function()
    local p = place({ target(50, 0) })[1]
    expect({ p.visible, p.onEdge }).toEqual({ true, false })
    expect(p.x).toBeCloseTo(0, EPS)
    expect(p.y).toBeCloseTo(35, EPS) -- 50 yd at 0.7 px/yd
  end)

  it("turns an out-of-range pin into an edge arrow pointing at it", function()
    local p = place({ target(500, 0) })[1]
    expect(p.onEdge).toBe(true)
    expect(p.y).toBeCloseTo(62, EPS) -- halfWidth - 8
    expect(p.rotation).toBeCloseTo(0, EPS)
    local east = place({ target(0, -500) })[1]
    expect(east.x).toBeCloseTo(62, EPS)
    expect(east.rotation).toBeCloseTo(-PI / 2, EPS)
  end)

  it("hides out-of-range pins when edge arrows are off", function()
    expect(place({ target(500, 0) }, { edgeArrows = false })[1].visible).toBe(false)
  end)

  it("rotates with a rotating minimap", function()
    local p = place({ target(0, 50) }, { rotate = true, facing = PI / 2 })[1] -- facing west, target west
    expect(p.x).toBeCloseTo(0, 1e-6)
    expect(p.y).toBeCloseTo(35, 1e-6)
  end)

  it("clamps to the box on a square minimap", function()
    local square = place({ target(500, -500) }, { shape = "SQUARE" })[1]
    expect(square.x).toBeCloseTo(62, EPS)
    expect(square.y).toBeCloseTo(62, EPS)
    local round = place({ target(500, -500) })[1]
    expect(round.x).toBeCloseTo(62 / math.sqrt(2), 1e-6)
  end)

  it("hides pins on other continents, without a world position or without a live position", function()
    expect(place({ target(10, 0, 1) })[1].visible).toBe(false)
    expect(place({ { spawn = {} } })[1].visible).toBe(false)
    expect(place({ target(10, 0) }, { pos = { live = false, continentID = 0, wx = 0, wy = 0 } })[1].visible).toBe(false)
    expect(place({ target(10, 0) }, { pos = false })[1].visible).toBe(false)
    expect(place({ target(10, 0) }, { radius = false })[1].visible).toBe(false)
  end)
end)

describe("MinimapPins.Pure.DrawsWaypoint", function()
  it("draws CraftBuddy's waypoints, Blizzard's only per V44, never TomTom's or chat", function()
    expect({ Pure.DrawsWaypoint("CraftBuddy"), Pure.DrawsWaypoint("CraftBuddy", true) }).toEqual({ true, true })
    expect({ Pure.DrawsWaypoint("Blizzard", false), Pure.DrawsWaypoint("Blizzard", true) }).toEqual({ false, true })
    expect({ Pure.DrawsWaypoint("TomTom", true), Pure.DrawsWaypoint("None", true), Pure.DrawsWaypoint(nil, true) })
      .toEqual({ false, false, false })
  end)
end)

---------------------------------------------------------------------------
-- The layer against stub frames: a fake Stormwind (1453), 1000 x 1000 yd on continent 0.
---------------------------------------------------------------------------

local function start(opts)
  opts = opts or {}
  local state = { x = 0.6, y = 0.69, instance = false }
  local env, ctl = T.WoW.NewEnv({ globals = {
    UnitFactionGroup = function() return "Alliance" end,
    UnitClass = function() return "Localized", "WARRIOR" end,
    IsInInstance = function() return state.instance, state.instance and "party" or "none" end,
    C_Minimap = { GetViewRadius = function() return 100 end },
    UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = vector(x, y) } end },
    C_Map = {
      GetBestMapForUnit = function() return 1453 end,
      GetPlayerMapPosition = function() return vector(state.x, state.y) end,
      GetWorldPosFromMapPos = function(mapID, p)
        if mapID == 1453 then return 0, vector(p.x * 1000, p.y * 1000) end
      end,
      GetMapInfo = function(mapID) if mapID == 1453 then return { name = "Stormwind City" } end end,
      CanSetUserWaypointOnMap = function() return true end,
      SetUserWaypoint = function(point) state.user = point end,
      HasUserWaypoint = function() return state.user ~= nil end,
      GetUserWaypoint = function() return state.user end,
      ClearUserWaypoint = function() state.user = nil end,
    },
  } })
  env.Minimap = ctl.CreateFrame("Frame", "Minimap")
  env.Minimap.GetWidth = function() return 140 end
  env.CraftBuddyDB = T.WoW.WithoutModules(opts.saved)
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)

  local t = { state = state, env = env, ctl = ctl, ns = ns, Pins = ns.UI.MinimapPins }
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  function t.move(x, y)
    state.x, state.y = x, y
    ns.Services.Position:Update()
    ctl.Advance(0)
  end
  return t
end

describe("MinimapPins waypoint pin", function()
  local WOO_PING = { m = 1453, x = 0.6388, y = 0.6909 } -- 39 yd north of the player

  local function craftbuddy(saved)
    saved = saved or {}
    saved.settings = saved.settings or {}
    saved.settings.waypointProvider = "craftbuddy"
    return start({ saved = saved })
  end

  it("draws the CraftBuddy provider's waypoint until it is cleared", function()
    local t = craftbuddy()
    expect(t.Pins:GetWaypointFrame()).toBeNil()
    expect(t.ns.Services.Waypoints:Set(WOO_PING, "Woo Ping")).toBe("CraftBuddy")
    local f = t.Pins:GetWaypointFrame()
    expect({ f:IsShown(), f.onEdge, f:GetParent():GetParent() }).toEqual({ true, false, t.env.Minimap })
    local _, _, _, x, y = f:GetPoint(1)
    expect(x).toBeCloseTo(-0.63, 1e-6) -- 0.9 yd east, 38.8 yd north at 0.7 px/yd
    expect(y).toBeCloseTo(27.16, 1e-6)
    expect(t.ns.Services.Position:GetUsers()).toEqual({ "MinimapPins", "UI.NavPill", "UI.RouteTrail", "Waypoints" })
    t.ns.Services.Waypoints:Clear()
    expect({ t.Pins:GetWaypointFrame(), f:IsShown() }).toEqual({ nil, false })
    expect(t.ns.Services.Position:GetUsers()).toEqual({})
  end)

  it("is always an edge arrow out of range, and hides in instances", function()
    local t = craftbuddy()
    t.ns.Services.Waypoints:Set(WOO_PING, "Woo Ping")
    local f = t.Pins:GetWaypointFrame()
    local layer = f:GetParent()
    t.move(0.1, 0.1)
    layer:GetScript("OnUpdate")(layer, 1) -- one driver tick
    expect({ f:IsShown(), f.onEdge }).toEqual({ true, true })
    t.state.instance = true
    t.move(0.1, 0.1)
    layer:GetScript("OnUpdate")(layer, 1)
    expect(f:IsShown()).toBe(false)
  end)

  it("is not drawn for the Blizzard waypoint unless V44 asks for it", function()
    local t = start()
    expect(t.ns.Services.Waypoints:Set(WOO_PING, "Woo Ping")).toBe("Blizzard")
    expect(t.Pins:GetWaypointFrame()).toBeNil()
    t.Pins.DRAW_FOR_BLIZZARD_WAYPOINT = true
    t.Pins:Refresh()
    expect(t.Pins:GetWaypointFrame():IsShown()).toBe(true)
    t.Pins.DRAW_FOR_BLIZZARD_WAYPOINT = false
    t.Pins:Refresh()
    expect(t.Pins:GetWaypointFrame()).toBeNil()
  end)

  it("goes away with minimap pins off and in safe mode", function()
    local t = craftbuddy()
    t.ns.Services.Waypoints:Set(WOO_PING, "Woo Ping")
    t.ns.DB:Set("settings.pins.minimap", false)
    expect(t.Pins:GetWaypointFrame()).toBeNil()
    t.ns.DB:Set("settings.pins.minimap", true)
    expect(t.Pins:GetWaypointFrame():IsShown()).toBe(true)
    t.ns.Integrations:SetSafeMode(true)
    expect(t.Pins:GetWaypointFrame()).toBeNil()
  end)

  it("explains itself on hover and removes the waypoint on right-click", function()
    local t = craftbuddy()
    t.ns.Services.Waypoints:Set(WOO_PING, "Woo Ping")
    local f = t.Pins:GetWaypointFrame()
    local texts = {}
    for i, line in ipairs(t.Pins.WaypointTooltipLines(f.waypoint)) do texts[i] = line[1] end
    expect(texts).toEqual({
      "Woo Ping", "CraftBuddy waypoint", "Stormwind City · 63.9, 69.1", "39 yd · north (straight line)",
      "Right-click: remove waypoint",
    })
    t.run("lang tr")
    expect(t.Pins.WaypointTooltipLines(f.waypoint)[5][1]).toBe("Sağ tık: waypoint'i kaldır")
    f:GetScript("OnEnter")(f)
    f:GetScript("OnLeave")(f)
    f:GetScript("OnClick")(f, "RightButton")
    expect({ t.ns.Services.Waypoints:GetActive(), t.Pins:GetWaypointFrame(), #t.ctl.errors }).toEqual({ nil, nil, 0 })
  end)
end)
