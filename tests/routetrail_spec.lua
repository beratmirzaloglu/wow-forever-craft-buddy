-- UI/Pins/RouteTrail (docs/22-FEATURE-ROUTES.md §Noktalı yol): the route as dots on the minimap and the world map.

local _, _, bootNs = T.WoW.Boot()
local Pure = bootNs.UI.RouteTrail.Pure

describe("RouteTrail.Pure", function()
  it("joins the player to every leg's end, the first leg now, docks as stops, the goal last", function()
    local pos = { continentID = 0, wx = 0, wy = 0 }
    local route = { legs = {
      { kind = "walk", to = { c = 0, wx = 100, wy = 0 } },
      { kind = "boat", to = { c = 1, wx = 5, wy = 5 } },
      { kind = "walk", to = { c = 1, wx = 50, wy = 5 } },
    } }
    local path = Pure.Path(pos, route, nil)
    expect(#path).toBe(4)
    expect({ path[1].player, path[2].kind, path[2].current, path[2].stop, path[3].current, path[4].goal })
      .toEqual({ true, "walk", true, true, false, true })
    local plain = Pure.Path(pos, nil, { c = 0, wx = 10, wy = 0 })
    expect({ #plain, plain[2].kind, plain[2].goal }).toEqual({ 2, "walk", true })
    expect(Pure.Path(pos, nil, { m = 1 })).toBeNil() -- a waypoint without a world position
    expect(Pure.Path(nil, route)).toBeNil()
  end)

  it("cuts a line to a box", function()
    expect({ Pure.Clip(-10, 0, 10, 0, -5, -5, 5, 5) }).toEqual({ 0.25, 0.75 })
    expect(Pure.Clip(-10, 20, 10, 20, -5, -5, 5, 5)).toBeNil()
  end)

  it("counts the dots back from a leg's end, so they stay put while the player walks", function()
    local dots = Pure.Dots({}, 0, 0, 30, 0, 10, -100, -100, 100, 100, 50)
    expect(dots).toEqual({ { 30, 0 }, { 20, 0 }, { 10, 0 }, { 0, 0 } })
    local moved = Pure.Dots({}, 4, 0, 30, 0, 10, -100, -100, 100, 100, 50)
    expect(moved).toEqual({ { 30, 0 }, { 20, 0 }, { 10, 0 } }) -- the same dots, one walked past
  end)

  it("draws only the dots inside the box, and no more than asked", function()
    local dots = Pure.Dots({}, -10000, 0, 10000, 0, 10, -20, -20, 20, 20, 600)
    expect(#dots).toBe(5) -- 20, 10, 0, -10, -20: the dots from b at 10000 that fall inside
    expect(#Pure.Dots({}, 0, 0, 1000, 0, 1, -2000, -2000, 2000, 2000, 7)).toBe(7)
  end)

  it("puts a world point on a map from its corners, whichever axis runs along the map", function()
    -- Forever's axes: map x runs along -world y, map y along -world x (V05)
    local c00, c10, c01 = { 1000, 500 }, { 1000, -500 }, { 0, 500 }
    local x, y = Pure.MapPos(500, 0, c00, c10, c01)
    expect(x).toBeCloseTo(0.5, 1e-9)
    expect(y).toBeCloseTo(0.5, 1e-9)
    x, y = Pure.MapPos(250, 250, { 0, 0 }, { 1000, 0 }, { 0, 1000 }) -- the tests' own axes
    expect({ x, y }).toEqual({ 0.25, 0.25 })
  end)
end)

---------------------------------------------------------------------------
-- The layers against stub frames: a fake Stormwind (1453), 1000 x 1000 yd on continent 0 (x * 1000 = world yards),
-- a 140 px minimap showing 100 yd (0.7 px a yard).
---------------------------------------------------------------------------

local function vector(x, y)
  return { x = x, y = y, GetXY = function(self) return self.x, self.y end }
end

local function start(saved, openMap)
  local state = { x = 0.6, y = 0.69 }
  local env, ctl = T.WoW.NewEnv({ globals = {
    -- OpenMap's seamless map, zoomed out: the map underneath fills the middle half of the canvas
    OpenMapAPI = openMap and { major = 1, version = 3, IsStitched = function() return true end,
      WorldFromMap = function(_, x, y) return x, y end,
      MapFromWorld = function(_, u, v) return 0.25 + u * 0.5, 0.25 + v * 0.5 end } or nil,
    UnitFactionGroup = function() return "Alliance" end,
    UnitClass = function() return "Localized", "WARRIOR" end,
    IsInInstance = function() return false, "none" end,
    C_Minimap = { GetViewRadius = function() return 100 end },
    C_Map = {
      GetBestMapForUnit = function() return 1453 end,
      GetPlayerMapPosition = function() return vector(state.x, state.y) end,
      GetWorldPosFromMapPos = function(mapID, p)
        if mapID == 1453 then return 0, vector(p.x * 1000, p.y * 1000) end
      end,
      GetMapInfo = function(mapID) if mapID == 1453 then return { name = "Stormwind City" } end end,
    },
  } })
  env.Minimap = ctl.CreateFrame("Frame", "Minimap")
  env.Minimap.GetWidth = function() return 140 end
  local map = ctl.CreateFrame("Frame", "WorldMapFrame")
  map:Hide()
  map.ScrollContainer = ctl.CreateFrame("Frame")
  map.ScrollContainer.Child = ctl.CreateFrame("Frame")
  map.ScrollContainer.Child.GetWidth = function() return 1000 end
  map.ScrollContainer.Child.GetHeight = function() return 1000 end
  map.ScrollContainer.Child.GetScale = function() return 2 end -- zoomed in: dots half as far apart in the canvas
  map.GetMapID = function() return 1453 end
  if openMap then ctl.loadedAddons.OpenMap = true end
  env.CraftBuddyDB = T.WoW.WithoutModules(saved or { settings = { waypointProvider = "craftbuddy" } })
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  return { env = env, ctl = ctl, ns = ns, Trail = ns.UI.RouteTrail, state = state, map = map }
end

local NORTH = { m = 1453, x = 0.6388, y = 0.69 } -- 38.8 yd away along the map's x

describe("RouteTrail", function()
  it("runs only while there is a waypoint or a route, and stops with it", function()
    local t = start()
    expect(t.Trail:GetState().active).toBe(false)
    local provider = t.ns.Services.Waypoints:Set(NORTH, "Woo Ping")
    expect({ provider, t.ctl.errors }).toEqual({ "CraftBuddy", {} })
    expect(t.Trail:GetState().active).toBe(true)
    t.ns.Services.Waypoints:Clear()
    expect(t.Trail:GetState()).toEqual({ active = false, minimap = 0, map = 0 })
  end)

  it("draws dots from the player to the waypoint on the minimap, and the goal's bigger dot", function()
    local t = start()
    t.ns.Services.Waypoints:Set(NORTH, "Woo Ping")
    t.ns.Services.Position:Update()
    t.Trail:UpdateMinimap()
    -- 38.8 yd = 27.2 px: dots at 0, 9, 18, 27 px from the goal, and the goal's own
    expect(t.Trail:GetState().minimap).toBe(5)
  end)

  it("draws on the world map's canvas only while it is open, at the canvas's scale", function()
    local t = start()
    t.ns.Services.Waypoints:Set(NORTH, "Woo Ping")
    t.ns.Services.Position:Update()
    expect(t.Trail:GetState().map).toBe(0)
    t.map:Show()
    t.Trail:UpdateMap()
    -- 38.8 canvas px at 4.5 px apart (9 / 2): 9 dots, and the goal's
    expect(t.Trail:GetState().map).toBe(10)
    t.map:Hide()
    expect(t.Trail:GetState().map).toBe(0)
  end)

  it("places the dots through OpenMap on its seamless map", function()
    local t = start(nil, true)
    t.ns.Services.Waypoints:Set(NORTH, "Woo Ping")
    t.ns.Services.Position:Update()
    t.map:Show()
    t.Trail:UpdateMap()
    -- the same 38.8 yd is half as long on OpenMap's zoomed-out canvas: 5 dots and the goal's, not 10
    expect(t.Trail:GetState().map).toBe(6)
  end)

  it("draws nothing with the setting off", function()
    local t = start({ settings = { waypointProvider = "craftbuddy", routes = { trail = false } } })
    t.ns.Services.Waypoints:Set(NORTH, "Woo Ping")
    expect(t.Trail:GetState().active).toBe(false)
  end)
end)
