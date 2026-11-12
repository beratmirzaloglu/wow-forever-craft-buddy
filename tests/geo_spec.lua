-- Services/Geo.lua: pure math (docs/07-MINIMAP-WAYPOINT.md §3, docs/09-TESTING.md §1) and the
-- map -> world cache.

local PI = math.pi
local EPS = 1e-9

local function vector(x, y)
  return { GetXY = function() return x, y end }
end

local function load(globals)
  local env = T.WoW.NewEnv({ globals = globals })
  return T.WoW.Load(env, { "Core/Init.lua", "Core/Util.lua", "Core/Compat.lua", "Services/Geo.lua" })
end

local Pure = load().Services.Geo.Pure

-- World axes: +x north, +y west. The player stands at the origin.
local NORTH, WEST, SOUTH, EAST = { 50, 0 }, { 0, 50 }, { -50, 0 }, { 0, -50 }

local function offset(target, rotate, facing)
  -- radius 100 yd on a 140 px minimap: 0.7 px per yard
  return Pure.MinimapOffset(0, 0, target[1], target[2], 100, 70, rotate, facing)
end

describe("Geo.Pure.Distance and Bearing", function()
  it("measures straight-line distance", function()
    expect(Pure.Distance(0, 0, 3, 4)).toBe(5)
    expect(Pure.Distance(-902.05, -4478.08, -902.05, -4478.08)).toBe(0)
  end)

  it("gives bearings from north, counterclockwise, in [0, 2pi)", function()
    expect(Pure.Bearing(0, 0, NORTH[1], NORTH[2])).toBeCloseTo(0, EPS)
    expect(Pure.Bearing(0, 0, WEST[1], WEST[2])).toBeCloseTo(PI / 2, EPS)
    expect(Pure.Bearing(0, 0, SOUTH[1], SOUTH[2])).toBeCloseTo(PI, EPS)
    expect(Pure.Bearing(0, 0, EAST[1], EAST[2])).toBeCloseTo(3 * PI / 2, EPS)
    expect(Pure.Bearing(0, 0, 10, -10)).toBeCloseTo(7 * PI / 4, EPS) -- northeast
  end)

  it("turns a bearing into an arrow angle relative to facing", function()
    expect(Pure.RelativeBearing(PI / 2, PI / 2)).toBeCloseTo(0, EPS) -- facing west, target west
    expect(Pure.RelativeBearing(0, PI / 2)).toBeCloseTo(3 * PI / 2, EPS) -- facing west, north is to the right
    expect(Pure.RelativeBearing(PI, nil)).toBeCloseTo(PI, EPS)
    expect(Pure.NormalizeAngle(-PI / 2)).toBeCloseTo(3 * PI / 2, EPS)
  end)
end)

describe("Geo.Pure.MinimapOffset", function()
  it("puts a northern target straight up and an eastern one to the right", function()
    local x, y = offset(NORTH)
    expect(x).toBeCloseTo(0, EPS)
    expect(y).toBeCloseTo(35, EPS)
    x, y = offset(EAST)
    expect(x).toBeCloseTo(35, EPS)
    expect(y).toBeCloseTo(0, EPS)
    x, y = offset(WEST)
    expect(x).toBeCloseTo(-35, EPS)
  end)

  it("rotates with the player: facing west, a western target is straight up", function()
    local x, y = offset(WEST, true, PI / 2)
    expect(x).toBeCloseTo(0, EPS)
    expect(y).toBeCloseTo(35, EPS)
  end)

  it("rotates with the player: facing east, an eastern target is straight up", function()
    local x, y = offset(EAST, true, 3 * PI / 2)
    expect(x).toBeCloseTo(0, EPS)
    expect(y).toBeCloseTo(35, EPS)
  end)

  it("puts the target behind the player when facing away from it", function()
    local x, y = offset(NORTH, true, PI)
    expect(x).toBeCloseTo(0, EPS)
    expect(y).toBeCloseTo(-35, EPS)
  end)

  it("ignores facing when the minimap does not rotate", function()
    local x, y = offset(WEST, false, PI / 2)
    expect(x).toBeCloseTo(-35, EPS)
    expect(y).toBeCloseTo(0, EPS)
  end)
end)

describe("Geo.Pure.ClampToEdge", function()
  -- 140 px minimap: pins up to 60 px from the centre, edge arrows at 62 px.
  it("keeps targets inside a round minimap", function()
    local x, y, edge = Pure.ClampToEdge(30, 40, 70, "ROUND")
    expect({ x, y, edge }).toEqual({ 30, 40, false })
    x, y, edge = Pure.ClampToEdge(36, 48, 70, nil) -- exactly 60 px away
    expect(edge).toBe(false)
  end)

  it("moves out-of-range targets to the rim of a round minimap", function()
    local x, y, edge = Pure.ClampToEdge(200, 0, 70, "ROUND")
    expect(x).toBeCloseTo(62, EPS)
    expect(y).toBeCloseTo(0, EPS)
    expect(edge).toBe(true)
    x, y, edge = Pure.ClampToEdge(55, 55, 70, "ROUND")
    expect(edge).toBe(true)
    expect(math.sqrt(x * x + y * y)).toBeCloseTo(62, 1e-6)
    expect(x).toBeCloseTo(y, EPS)
  end)

  it("uses the box for square minimaps", function()
    local x, y, edge = Pure.ClampToEdge(55, 55, 70, "SQUARE") -- in the corner, still on the map
    expect({ x, y, edge }).toEqual({ 55, 55, false })
    x, y, edge = Pure.ClampToEdge(200, 100, 70, "CORNER-TOPLEFT")
    expect(x).toBeCloseTo(62, EPS)
    expect(y).toBeCloseTo(31, EPS)
    expect(edge).toBe(true)
  end)

  it("points edge arrows outwards", function()
    expect(Pure.EdgeRotation(0, 10)).toBeCloseTo(0, EPS)
    expect(Pure.EdgeRotation(10, 0)).toBeCloseTo(-PI / 2, EPS)
    expect(Pure.EdgeRotation(-10, 0)).toBeCloseTo(PI / 2, EPS)
  end)
end)

describe("Geo:ToWorld", function()
  local calls
  local function setup()
    calls = 0
    local ns = load({
      C_Map = {
        GetWorldPosFromMapPos = function(mapID, position)
          calls = calls + 1
          if mapID == 1453 then return 0, vector(position.x * 1000, position.y * 1000) end -- continent 0
          return nil
        end,
      },
    })
    return ns.Services.Geo
  end

  it("converts and caches a map position, continent 0 included", function()
    local Geo = setup()
    expect({ Geo:ToWorld(1453, 0.5, 0.25) }).toEqual({ 0, 500, 250 })
    expect({ Geo:ToWorld(1453, 0.5, 0.25) }).toEqual({ 0, 500, 250 })
    expect(calls).toBe(1)
    Geo:ToWorld(1453, 0.5, 0.75)
    expect(calls).toBe(2)
  end)

  it("caches positions without a world position as well", function()
    local Geo = setup()
    expect(Geo:ToWorld(9999, 0.5, 0.5)).toBeNil()
    expect(Geo:ToWorld(9999, 0.5, 0.5)).toBeNil()
    expect(calls).toBe(1)
  end)

  it("does not cache the uncached variant and can be cleared", function()
    local Geo = setup()
    Geo:ToWorldUncached(1453, 0.1, 0.1)
    Geo:ToWorldUncached(1453, 0.1, 0.1)
    expect(calls).toBe(2)
    Geo:ToWorld(1453, 0.1, 0.1)
    Geo:ClearCache()
    Geo:ToWorld(1453, 0.1, 0.1)
    expect(calls).toBe(4)
  end)
end)
