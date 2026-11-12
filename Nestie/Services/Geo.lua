-- Geometry: map -> world conversion (cached) and the pure math behind distances, direction
-- arrows and minimap pins (docs/02-ARCHITECTURE.md "Geo", docs/07-MINIMAP-WAYPOINT.md §3).
--
-- World axes on Forever (V05): +x = north, +y = west, in yards. Angles follow GetPlayerFacing():
-- radians from north, counterclockwise (west = pi/2), so an angle can go straight to
-- Texture:SetRotation, which also turns counterclockwise.
local ADDON_NAME, ns = ...

local math_sqrt, math_atan2, math_cos, math_sin, math_abs, math_max, math_pi =
  math.sqrt, math.atan2, math.cos, math.sin, math.abs, math.max, math.pi
local TWO_PI = 2 * math_pi

local Geo = {}
ns.Services.Geo = Geo

---------------------------------------------------------------------------
-- Pure math (no WoW API; tests/geo_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
Geo.Pure = Pure

-- Pixels kept between a pin and the minimap edge (07 §3).
Pure.EDGE_INSIDE = 10 -- a pin farther out than halfWidth - 10 becomes an edge arrow
Pure.EDGE_ARROW = 8 -- the edge arrow sits at halfWidth - 8

-- Lua's % is floored, so the result is in [0, 2pi) for negative angles too.
local function normalize(angle)
  return angle % TWO_PI
end
Pure.NormalizeAngle = normalize

-- Straight-line distance in yards between two world points (ADR-009).
function Pure.Distance(ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  return math_sqrt(dx * dx + dy * dy)
end

-- Direction from a to b in [0, 2pi): north 0, west pi/2, south pi, east 3pi/2.
function Pure.Bearing(ax, ay, bx, by)
  local dNorth, dWest = bx - ax, by - ay
  return normalize(math_atan2(dWest, dNorth))
end

-- Direction to a target relative to where the player faces, in [0, 2pi).
-- 0 = straight ahead; an arrow texture drawn pointing up takes it as SetRotation.
function Pure.RelativeBearing(bearing, facing)
  return normalize(bearing - (facing or 0))
end

-- Pixel offset of a target from the minimap centre (+x right, +y up).
--   px, py, tx, ty  player and target world positions (same continent)
--   radius          C_Minimap.GetViewRadius() in yards
--   halfWidth       Minimap:GetWidth() / 2 in pixels
--   rotate, facing  rotating minimap (CVar rotateMinimap) and GetPlayerFacing()
function Pure.MinimapOffset(px, py, tx, ty, radius, halfWidth, rotate, facing)
  local scale = halfWidth / radius
  local x = -(ty - py) * scale -- east
  local y = (tx - px) * scale -- north
  if rotate and facing then
    local c, s = math_cos(facing), math_sin(facing)
    x, y = x * c + y * s, -x * s + y * c
  end
  return x, y
end

-- Keeps an offset on the minimap. Returns x, y, onEdge. onEdge = true means the target is out of
-- range and the offset was moved to the rim, where the pin turns into an edge arrow.
-- shape: GetMinimapShape() result; "ROUND" (or nil) is a circle, every other shape a box.
function Pure.ClampToEdge(x, y, halfWidth, shape)
  local inside, rim = halfWidth - Pure.EDGE_INSIDE, halfWidth - Pure.EDGE_ARROW
  local extent
  if shape == nil or shape == "ROUND" then
    extent = math_sqrt(x * x + y * y)
  else
    extent = math_max(math_abs(x), math_abs(y))
  end
  if extent <= inside then return x, y, false end
  local k = rim / extent
  return x * k, y * k, true
end

-- SetRotation angle for an edge arrow drawn pointing up, at offset x, y (07 §3).
function Pure.EdgeRotation(x, y)
  return math_atan2(y, x) - math_pi / 2
end

---------------------------------------------------------------------------
-- Map -> world (cached)
---------------------------------------------------------------------------

-- cache[uiMapID][x][y] = { continentID, wx, wy } or false (no world position, e.g. instances).
-- Meant for static positions such as NPC spawns; the player's own position changes all the
-- time and uses ToWorldUncached.
local cache = {}

function Geo:ToWorldUncached(uiMapID, x, y)
  return ns.Compat.MapToWorld(uiMapID, x, y)
end

-- continentID, wx, wy for a map position (x, y 0–1), or nil.
function Geo:ToWorld(uiMapID, x, y)
  local byX = cache[uiMapID]
  if not byX then
    byX = {}
    cache[uiMapID] = byX
  end
  local byY = byX[x]
  if not byY then
    byY = {}
    byX[x] = byY
  end
  local hit = byY[y]
  if hit == nil then
    local continentID, wx, wy = self:ToWorldUncached(uiMapID, x, y)
    hit = continentID and { continentID, wx, wy } or false
    byY[y] = hit
  end
  if hit then return hit[1], hit[2], hit[3] end
  return nil
end

function Geo:ClearCache()
  cache = {}
end
