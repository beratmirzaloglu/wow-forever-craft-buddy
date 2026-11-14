-- The route as dots, like a GPS (docs/22-FEATURE-ROUTES.md §Noktalı yol, user request 2026-11-13): from the player
-- along every leg still to go (walk, flight, boat, zeppelin) to the goal, on the minimap and on the world map. A plain
-- CraftBuddy waypoint (no route) gets one walking line. Each leg in its kind's colour (route.walk, route.fly, ...);
-- the leg now at full strength, the later ones fainter; a bigger dot where one leg hands over to the next.
--
-- The dots sit still in the world: they are counted back from each leg's end, so walking does not make them crawl.
-- A leg is first cut to the visible box (Pure.Clip), so a 3 000-yard leg costs only the dots that show. A leg between
-- two continents (a boat, a zeppelin) has no line; its docks still get their dots.
--
-- Minimap: an unnamed layer of its own on the Minimap (as MinimapTrail), at most 15 updates a second, only while a
-- route or a waypoint is there. World map: a layer of its own on the map's canvas (WorldMapFrame.ScrollContainer.Child,
-- as MapClick: nothing of the map is changed, no data provider), only while the map is open, 10 updates a second. The
-- map's world box comes from three corners (Geo:ToWorld, cached), so any map of the route's continent works.
-- settings.routes.trail turns it off; so does safe mode.
local ADDON_NAME, ns = ...

local Theme, Compat, Util, Widgets = ns.UI.Theme, ns.Compat, ns.Util, ns.UI.Widgets
local ipairs, type, math_floor, math_ceil, math_max, math_min, math_sqrt =
  ipairs, type, math.floor, math.ceil, math.max, math.min, math.sqrt

local RouteTrail = {}
ns.UI.RouteTrail = RouteTrail

RouteTrail.SPACING = 9 -- pixels between dots on screen
RouteTrail.DOT = 4
RouteTrail.STOP = 8 -- where one leg hands over to the next, and the goal
RouteTrail.LATER_ALPHA = 0.45 -- the legs after the one now
RouteTrail.MAX_DOTS = 600
RouteTrail.MINIMAP_INTERVAL = 1 / 15
RouteTrail.MAP_INTERVAL = 1 / 10
RouteTrail.COLORS = { walk = "route.walk", fly = "route.fly", boat = "route.boat", zeppelin = "route.zeppelin",
  airship = "route.zeppelin", tram = "route.boat", portal = "route.fly" }
local OWNER, MAP_OWNER = "UI.RouteTrail", "UI.RouteTrail.map"
local onOpenMap -- below

---------------------------------------------------------------------------
-- Pure (tests/routetrail_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
RouteTrail.Pure = Pure

-- The points to join, from the player: { { c, wx, wy, kind (the leg that ends here), current, stop, goal } }.
-- route: Routes:Get() or nil; waypoint: Waypoints:GetActive() (c, wx, wy) or nil; pos: a Position snapshot.
function Pure.Path(pos, route, waypoint)
  if not (pos and pos.continentID and pos.wx) then return nil end
  local points = { { c = pos.continentID, wx = pos.wx, wy = pos.wy, m = pos.uiMapID, x = pos.x, y = pos.y, player = true } }
  if route and route.legs and #route.legs > 0 then
    for i, leg in ipairs(route.legs) do
      local to = leg.to
      if not (to and to.c and to.wx) then return nil end
      points[#points + 1] = { c = to.c, wx = to.wx, wy = to.wy, m = to.m, x = to.x, y = to.y, kind = leg.kind,
        current = i == 1, stop = i < #route.legs, goal = i == #route.legs }
    end
    return points
  end
  if waypoint and waypoint.c and waypoint.wx then
    points[2] = { c = waypoint.c, wx = waypoint.wx, wy = waypoint.wy, m = waypoint.m, x = waypoint.x, y = waypoint.y,
      kind = "walk", current = true, goal = true }
    return points
  end
  return nil
end

-- The part (t from 0 at a to 1 at b) of the line a-b inside the box, or nil (Liang-Barsky).
function Pure.Clip(ax, ay, bx, by, x0, y0, x1, y1)
  local dx, dy = bx - ax, by - ay
  local t0, t1 = 0, 1
  local p = { -dx, dx, -dy, dy }
  local q = { ax - x0, x1 - ax, ay - y0, y1 - ay }
  for i = 1, 4 do
    if p[i] == 0 then
      if q[i] < 0 then return nil end
    else
      local r = q[i] / p[i]
      if p[i] < 0 then t0 = math_max(t0, r) else t1 = math_min(t1, r) end
      if t0 > t1 then return nil end
    end
  end
  return t0, t1
end

-- Dots every `spacing` along a-b, counted back from b (they stay put while a, the player, moves), inside the box,
-- at most `cap`; appended to `out` as { x, y }. Returns out.
function Pure.Dots(out, ax, ay, bx, by, spacing, x0, y0, x1, y1, cap)
  local len = math_sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
  if len < 1e-6 or spacing <= 0 then return out end
  -- from b toward a: d = distance from b
  local t0, t1 = Pure.Clip(bx, by, ax, ay, x0, y0, x1, y1)
  if not t0 then return out end
  local first, last = math_ceil(t0 * len / spacing), math_floor(t1 * len / spacing)
  local ux, uy = (ax - bx) / len, (ay - by) / len
  for k = first, last do
    if #out >= cap then return out end
    local d = k * spacing
    out[#out + 1] = { bx + ux * d, by + uy * d }
  end
  return out
end

-- The map position (0-1) of a world point, from the world positions of the map's corners (0,0), (1,0), (0,1), or nil
-- for a flat map. Works whichever world axis runs along the map's x.
function Pure.MapPos(wx, wy, c00, c10, c01)
  local ax, ay = c10[1] - c00[1], c10[2] - c00[2] -- world change along map x
  local bx, by = c01[1] - c00[1], c01[2] - c00[2] -- along map y
  local det = ax * by - ay * bx
  if math.abs(det) < 1e-9 then return nil end
  local px, py = wx - c00[1], wy - c00[2]
  return (px * by - py * bx) / det, (ax * py - ay * px) / det
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function wanted()
  return ns.DB:IsReady() and ns.DB:Get("settings.routes.trail") ~= false and not ns.Integrations:IsSafeMode()
end

local function pathNow()
  local pos = ns.Services.Position:Get()
  if not (pos and pos.live) then return nil end
  return Pure.Path(pos, ns.Services.Routes:Get(), ns.Services.Waypoints:GetActive())
end

-- A texture pool on a layer: draw(i) gives the i-th dot, hideFrom(n) hides the rest.
local function pool(layer)
  local list = {}
  local p = {}
  function p.get(i)
    local t = list[i]
    if not t then
      t = layer:CreateTexture(nil, "OVERLAY")
      t:SetTexture(Theme.texture("pin"))
      list[i] = t
    end
    return t
  end
  function p.hideFrom(n)
    for i = n, #list do list[i]:Hide() end
  end
  function p.count() return #list end
  return p
end

-- Draws a path on a layer through to(point) -> x, y in the layer's pixels (+x right, +y up from its centre for the
-- minimap; set by `place`), inside the box. size: pixels per pixel of screen (the map canvas is scaled).
local function draw(dots, path, project, box, place, scale)
  local n = 0
  local spacing, dot, stop = RouteTrail.SPACING / scale, RouteTrail.DOT / scale, RouteTrail.STOP / scale
  local projected = {}
  for i, p in ipairs(path) do projected[i] = { project(p) } end
  for i = 2, #path do
    local a, b, p = projected[i - 1], projected[i], path[i]
    local token = RouteTrail.COLORS[p.kind] or "route.walk"
    local alpha = p.current and 1 or RouteTrail.LATER_ALPHA
    if a[1] and b[1] and path[i - 1].c == p.c then
      local out = Pure.Dots({}, a[1], a[2], b[1], b[2], spacing, box[1], box[2], box[3], box[4], RouteTrail.MAX_DOTS - n)
      for _, xy in ipairs(out) do
        if not box.inside or box.inside(xy[1], xy[2]) then
          n = n + 1
          local t = dots.get(n)
          t:SetSize(dot, dot)
          place(t, xy[1], xy[2])
          Widgets.Paint(t, token, alpha)
          t:Show()
        end
      end
    end
    if b[1] and (p.stop or p.goal) and b[1] >= box[1] and b[1] <= box[3] and b[2] >= box[2] and b[2] <= box[4]
      and (not box.inside or box.inside(b[1], b[2])) then
      n = n + 1
      local t = dots.get(n)
      t:SetSize(stop, stop)
      place(t, b[1], b[2])
      local next = path[i + 1]
      Widgets.Paint(t, p.goal and "accent" or (RouteTrail.COLORS[next and next.kind] or "route.walk"), alpha)
      t:Show()
    end
  end
  dots.hideFrom(n + 1)
  return n
end

-- Minimap -------------------------------------------------------------------

local mini, miniDots, miniDriver
local miniSince = 0

function RouteTrail:UpdateMinimap()
  local path = pathNow()
  local radius = Compat.GetMinimapRadius()
  local half = Minimap and (Minimap:GetWidth() or 0) / 2 or 0
  if not path or not radius or half <= 0 then return miniDots.hideFrom(1) end
  local Geo = ns.Services.Geo.Pure
  local pos = path[1]
  local rotate = Compat.GetCVar("rotateMinimap") == "1"
  local facing = rotate and Compat.GetPlayerFacing() or nil
  local shape = Compat.GetMinimapShape()
  local box = { -half, -half, half, half, inside = function(x, y)
    local _, _, onEdge = Geo.ClampToEdge(x, y, half, shape)
    return not onEdge
  end }
  return draw(miniDots, path, function(p)
    if p.c ~= pos.c then return nil end
    return Geo.MinimapOffset(pos.wx, pos.wy, p.wx, p.wy, radius, half, rotate, facing)
  end, box, function(t, x, y)
    t:ClearAllPoints()
    t:SetPoint("CENTER", mini, "CENTER", x, y)
  end, 1)
end

-- World map -----------------------------------------------------------------

RouteTrail.MAP_LEVEL, RouteTrail.MAP_LEVEL_MAX = 500, 9000 -- the dots' layer: this far over the map canvas
RouteTrail.SEAMLESS_MARGIN = 4 -- map widths past the map underneath that OpenMap's seamless map may show

-- Whether OpenMap draws the world map seamless now and can place the path's points.
onOpenMap = function(MapClick, path)
  local p = path[1]
  return p and p.m and MapClick.OpenMapHost(p.m, p.x, p.y) ~= nil or false
end

local canvasLayer, mapDots, mapDriver
local mapSince = 0
local mapHooked = false

-- The world positions of a map's corners { wx, wy } and its continent, or nil.
local function corners(mapID)
  local Geo = ns.Services.Geo
  local c, x00, y00 = Geo:ToWorld(mapID, 0, 0)
  local c2, x10, y10 = Geo:ToWorld(mapID, 1, 0)
  local c3, x01, y01 = Geo:ToWorld(mapID, 0, 1)
  if not (c and c == c2 and c == c3) then return nil end
  return c, { x00, y00 }, { x10, y10 }, { x01, y01 }
end

function RouteTrail:UpdateMap()
  local path = pathNow()
  local map = WorldMapFrame
  local child = map and map.ScrollContainer and map.ScrollContainer.Child
  local mapID = map and (type(map.GetMapID) == "function" and map:GetMapID() or map.mapID)
  if not (path and child and mapID) then return mapDots.hideFrom(1) end
  local c, c00, c10, c01 = corners(mapID)
  local w, h = child:GetWidth() or 0, child:GetHeight() or 0
  if not c or w <= 0 or h <= 0 then return mapDots.hideFrom(1) end
  local scale = (type(child.GetScale) == "function" and child:GetScale()) or 1
  if scale <= 0 then scale = 1 end
  -- OpenMap's seamless map shows the neighbours around the map underneath, each where OpenMap puts it: a point goes
  -- there through its API, and the box reaches past the map underneath (user report 2026-11-13: no dots on OpenMap)
  local MapClick = ns.UI.MapClick
  local seamless = MapClick and MapClick.OpenMapHost and onOpenMap(MapClick, path)
  -- The layer sits on the scroll frame, over the canvas (a map addon's art on the canvas does not cover it; user
  -- report 2026-11-13), so a point is in the scroll frame's units: canvas pixels times the canvas scale, from the
  -- canvas's top left.
  local W, H = w * scale, h * scale
  local box = seamless and { -RouteTrail.SEAMLESS_MARGIN * W, -RouteTrail.SEAMLESS_MARGIN * H,
    (1 + RouteTrail.SEAMLESS_MARGIN) * W, (1 + RouteTrail.SEAMLESS_MARGIN) * H } or { 0, 0, W, H }
  return draw(mapDots, path, function(p)
    if seamless then
      if not (p.m and p.x and p.y) then return nil end
      local hx, hy = MapClick.OpenMapHost(p.m, p.x, p.y)
      if not hx then return nil end
      return hx * W, hy * H
    end
    if p.c ~= c then return nil end
    local x, y = Pure.MapPos(p.wx, p.wy, c00, c10, c01)
    if not x then return nil end
    return x * W, y * H -- y down
  end, box, function(t, x, y)
    t:ClearAllPoints()
    t:SetPoint("CENTER", child, "TOPLEFT", x, -y)
  end, 1)
end

---------------------------------------------------------------------------
-- Life: runs only while there is something to draw
---------------------------------------------------------------------------

local active = false

local function hasSomething()
  if ns.Services.Routes:Get() then return true end
  local w = ns.Services.Waypoints:GetActive()
  return w ~= nil and w.c ~= nil
end

local function mapShown()
  return type(WorldMapFrame) == "table" and type(WorldMapFrame.IsShown) == "function" and WorldMapFrame:IsShown()
end

local function startMap()
  if not (active and canvasLayer and mapShown()) then return end
  canvasLayer:Show()
  local child = WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
  local lastScale
  mapDriver:SetScript("OnUpdate", function(_, elapsed)
    mapSince = mapSince + elapsed
    -- while the map zooms the canvas scale changes every frame, and the dots (placed in the scroll frame's units:
    -- canvas pixels times its scale) follow it every frame too, not a moment later (user report 2026-11-13: they
    -- shook for a second on OpenMap's zoom)
    local scale = child and child.GetScale and child:GetScale() or nil
    local zooming = scale ~= lastScale
    lastScale = scale
    if not zooming and mapSince < RouteTrail.MAP_INTERVAL then return end
    mapSince = 0
    Util.SafeCallAs("routetrail:map", RouteTrail.UpdateMap, RouteTrail)
  end)
  mapSince = RouteTrail.MAP_INTERVAL
end

local function stopMap()
  if mapDriver then mapDriver:SetScript("OnUpdate", nil) end
  if mapDots then mapDots.hideFrom(1) end
  if canvasLayer then canvasLayer:Hide() end
end

-- Builds the world map layer once the map exists (Blizzard_WorldMap may load after login).
local function installMap()
  if mapHooked or type(WorldMapFrame) ~= "table" or type(WorldMapFrame.HookScript) ~= "function" then return end
  local child = WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
  if type(child) ~= "table" then return end
  mapHooked = true
  -- on the scroll frame (it clips to the map), well over the canvas and what other addons draw on it
  local container = WorldMapFrame.ScrollContainer
  canvasLayer = CreateFrame("Frame", nil, container)
  canvasLayer:SetAllPoints(container)
  -- the dots never pass the map's edge, whatever map addon draws it (user report 2026-11-13: OpenMap showed them under
  -- the map frame)
  if canvasLayer.SetClipsChildren then canvasLayer:SetClipsChildren(true) end
  canvasLayer:SetFrameLevel(math.min(RouteTrail.MAP_LEVEL_MAX, (child:GetFrameLevel() or 1) + RouteTrail.MAP_LEVEL))
  canvasLayer:Hide()
  mapDots = pool(canvasLayer)
  mapDriver = CreateFrame("Frame", nil, canvasLayer)
  WorldMapFrame:HookScript("OnShow", function() Util.SafeCallAs("routetrail:map", startMap) end)
  WorldMapFrame:HookScript("OnHide", function() Util.SafeCallAs("routetrail:map", stopMap) end)
end

local function stop()
  active = false
  if miniDriver then miniDriver:SetScript("OnUpdate", nil) end
  if miniDots then miniDots.hideFrom(1) end
  if mini then mini:Hide() end
  stopMap()
  ns.Services.Position:Release(OWNER)
end

local function start()
  active = true
  if Minimap then
    if not mini then
      mini = CreateFrame("Frame", nil, Minimap)
      mini:SetAllPoints(Minimap)
      mini:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 4)
      miniDots = pool(mini)
      miniDriver = CreateFrame("Frame", nil, mini)
    end
    mini:Show()
    miniDriver:SetScript("OnUpdate", function(_, elapsed)
      miniSince = miniSince + elapsed
      if miniSince < RouteTrail.MINIMAP_INTERVAL then return end
      miniSince = 0
      Util.SafeCallAs("routetrail:minimap", RouteTrail.UpdateMinimap, RouteTrail)
    end)
    miniSince = RouteTrail.MINIMAP_INTERVAL
  end
  ns.Services.Position:Acquire(OWNER)
  installMap()
  startMap()
end

-- Follows the setting, safe mode, the route and the waypoint.
function RouteTrail:Refresh()
  local want = wanted() and hasSomething()
  if want and not active then start()
  elseif not want and active then stop() end
end

-- Starts at PLAYER_LOGIN (Bootstrap).
function RouteTrail:Init()
  local function refresh() Util.SafeCallAs("routetrail:refresh", self.Refresh, self) end
  ns.Bus:Listen("CRAFTBUDDY_ROUTE_CHANGED", refresh, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_WAYPOINT_CHANGED", refresh, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", refresh, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if path == "*" or path == "settings.routes.trail" then refresh() end
  end, OWNER)
  ns.Events:On("ADDON_LOADED", function(name)
    if name == "Blizzard_WorldMap" and active then Util.SafeCallAs("routetrail:map", function() installMap(); startMap() end) end
  end, OWNER)
  refresh()
end

-- Tests and debug: whether it runs, and how many dots each layer shows.
function RouteTrail:GetState()
  local function shown(p)
    if not p then return 0 end
    local n = 0
    for i = 1, p.count() do if p.get(i):IsShown() then n = n + 1 end end
    return n
  end
  return { active = active, minimap = shown(miniDots), map = shown(mapDots) }
end
