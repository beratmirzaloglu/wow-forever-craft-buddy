-- Texture shapes and a TGA writer for CraftBuddy's own textures (docs/04-UI-UX.md §4.2). Pure Lua 5.1,
-- no dependencies, so it runs on the dev machine and in tests/textures_spec.lua.
--
-- Every texture is white with the shape in the alpha channel; the game tints it with
-- SetVertexColor (category colors, Theme tokens). Shapes are described in texture units
-- (u, v in 0–1, v pointing down) and anti-aliased by 4×4 supersampling. A shape returns true
-- inside, or a coverage 0–1 for a soft one (glow).
--
-- P4-3 made the pin set (disc, ring, chevron); P6-1 added the 9-slice panel and the icons; P6-4 the
-- direction arrow, waypoint, compass and the icon mask.

local Textures = {}

local math_floor, string_char, table_concat = math.floor, string.char, table.concat

---------------------------------------------------------------------------
-- Geometry
---------------------------------------------------------------------------

-- Distance from point (px, py) to the segment a-b.
local function segmentDistance(px, py, ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  local t = ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  local cx, cy = ax + t * dx - px, ay + t * dy - py
  return math.sqrt(cx * cx + cy * cy)
end

---------------------------------------------------------------------------
-- Shapes: inside(u, v) -> bool
---------------------------------------------------------------------------

-- A pin is shown at 18 px (04 §4.2); the 64 px texture keeps one texel free at the border so
-- filtering never bleeds the edge.
local SIZE = 64
local EDGE = 1 / SIZE
local OUTER = 0.5 - EDGE
-- 1.5 px ring on an 18 px pin, as a share of the disc's diameter.
local RING = 1.5 / 18 * (2 * OUTER)

-- Chevron for the edge arrow, pointing up; centered so SetRotation turns it in place.
local APEX_U, APEX_V = 0.5, 0.275
local ARM_U, ARM_V = 0.335, 0.45 -- arm ends at (0.5 ± ARM_U, APEX_V + ARM_V)
local HALF_STROKE = 0.085

Textures.shapes = {
  -- Pin background disc.
  ["pin"] = function(u, v)
    local du, dv = u - 0.5, v - 0.5
    return du * du + dv * dv <= OUTER * OUTER
  end,
  -- Category ring around the pin.
  ["pin-ring"] = function(u, v)
    local du, dv = u - 0.5, v - 0.5
    local d2 = du * du + dv * dv
    local inner = OUTER - RING
    return d2 <= OUTER * OUTER and d2 >= inner * inner
  end,
  -- Edge arrow: a chevron with round ends.
  ["edge-arrow"] = function(u, v)
    local endV = APEX_V + ARM_V
    return segmentDistance(u, v, APEX_U, APEX_V, APEX_U - ARM_U, endV) <= HALF_STROKE
      or segmentDistance(u, v, APEX_U, APEX_V, APEX_U + ARM_U, endV) <= HALF_STROKE
  end,
}

---------------------------------------------------------------------------
-- Icons: the mockup's SVG symbols (docs/ui-mockup.html), on their 24 × 24 grid, strokes with round
-- caps. icon(fn) turns fn(x, y) in grid units into a shape.
---------------------------------------------------------------------------

local GRID = 24
local math_sqrt, math_abs, math_min, math_max, math_cos, math_sin, math_pi =
  math.sqrt, math.abs, math.min, math.max, math.cos, math.sin, math.pi

local function icon(fn)
  return function(u, v) return fn(u * GRID, v * GRID) end
end

-- A polyline { x1, y1, x2, y2, ... } drawn `width` wide.
local function stroke(x, y, points, width)
  local half = width / 2
  for i = 1, #points - 3, 2 do
    if segmentDistance(x, y, points[i], points[i + 1], points[i + 2], points[i + 3]) <= half then return true end
  end
  return false
end

local function disc(x, y, cx, cy, r)
  local dx, dy = x - cx, y - cy
  return dx * dx + dy * dy <= r * r
end

local function circleStroke(x, y, cx, cy, r, width)
  local dx, dy = x - cx, y - cy
  return math_abs(math_sqrt(dx * dx + dy * dy) - r) <= width / 2
end

-- Filled rectangle (left, top, width, height) with corner radius r.
local function roundedRect(x, y, left, top, w, h, r)
  if x < left or x > left + w or y < top or y > top + h then return false end
  local cx = math_max(left + r, math_min(x, left + w - r))
  local cy = math_max(top + r, math_min(y, top + h - r))
  return disc(x, y, cx, cy, r)
end

-- Points of an elliptic arc (y pointing down) from angle a0 to a1, appended to `points`.
local function arc(points, cx, cy, rx, ry, a0, a1, steps)
  for i = 0, steps do
    local a = a0 + (a1 - a0) * i / steps
    points[#points + 1] = cx + rx * math_cos(a)
    points[#points + 1] = cy + ry * math_sin(a)
  end
  return points
end

-- Logo: CraftBuddy's anvil (the app icon's shape, without its face): the face with its horn, the waist, the foot.
Textures.shapes["logo"] = icon(function(x, y)
  return roundedRect(x, y, 2.5, 7, 15.5, 3.6, 1.2) or stroke(x, y, { 17, 8.4, 21.4, 9.4 }, 2.4)
    or roundedRect(x, y, 7.5, 10, 8, 5.5, 0.8) or roundedRect(x, y, 5, 15, 13, 3.6, 1.2)
end)

-- Settings: a hub and eight spokes.
local GEAR_SPOKES = {
  { 12, 3, 12, 6 }, { 12, 18, 12, 21 }, { 3, 12, 6, 12 }, { 18, 12, 21, 12 },
  { 5.6, 5.6, 7.7, 7.7 }, { 16.3, 16.3, 18.4, 18.4 }, { 5.6, 18.4, 7.7, 16.3 }, { 16.3, 7.7, 18.4, 5.6 },
}
Textures.shapes["gear"] = icon(function(x, y)
  if circleStroke(x, y, 12, 12, 3, 1.8) then return true end
  for _, spoke in ipairs(GEAR_SPOKES) do
    if stroke(x, y, spoke, 1.8) then return true end
  end
  return false
end)

Textures.shapes["close"] = icon(function(x, y)
  return stroke(x, y, { 6, 6, 18, 18 }, 2) or stroke(x, y, { 18, 6, 6, 18 }, 2)
end)

Textures.shapes["check"] = icon(function(x, y)
  return stroke(x, y, { 5, 12.5, 10, 17.5, 19, 7 }, 2.2)
end)

-- Lock: body and shackle.
local LOCK_SHACKLE = arc({ 8, 11 }, 12, 8, 4, 4, math_pi, 2 * math_pi, 16)
LOCK_SHACKLE[#LOCK_SHACKLE + 1], LOCK_SHACKLE[#LOCK_SHACKLE + 2] = 16, 11
Textures.shapes["lock"] = icon(function(x, y)
  return roundedRect(x, y, 5, 11, 14, 10, 2) or stroke(x, y, LOCK_SHACKLE, 2)
end)

-- Filled polygon { x1, y1, x2, y2, ... } (even-odd rule).
local function polygon(x, y, points)
  local inside = false
  local n = #points
  local jx, jy = points[n - 1], points[n]
  for i = 1, n - 1, 2 do
    local ix, iy = points[i], points[i + 1]
    if (iy > y) ~= (jy > y) and x < (jx - ix) * (y - iy) / (jy - iy) + ix then inside = not inside end
    jx, jy = ix, iy
  end
  return inside
end

-- Conveniences: a lightning bolt (CraftBuddy does it for you).
local BOLT = { 12, 2, 5, 13.5, 11, 13.5, 9, 22, 19, 9.5, 13, 9.5, 16, 2 }
Textures.shapes["bolt"] = icon(function(x, y)
  return polygon(x, y, BOLT)
end)

-- Points of a cubic Bézier curve p0 -> p3, appended to `points`.
local function bezier(points, x0, y0, x1, y1, x2, y2, x3, y3, steps)
  for i = 0, steps do
    local t = i / steps
    local s = 1 - t
    local a, b, c, d = s * s * s, 3 * s * s * t, 3 * s * t * t, t * t * t
    points[#points + 1] = a * x0 + b * x1 + c * x2 + d * x3
    points[#points + 1] = a * y0 + b * y1 + c * y2 + d * y3
  end
  return points
end

-- Direction arrow (rows, cards): an arrowhead pointing up, turned with SetRotation (P6-4).
local ARROW = { 12, 3, 19, 20, 12, 16, 5, 20 }
Textures.shapes["arrow"] = icon(function(x, y)
  return polygon(x, y, ARROW)
end)

-- Waypoint: a map pin outline with a dot.
local WAYPOINT = bezier({}, 12, 21, 12, 21, 6, 15.5, 6, 10, 16)
arc(WAYPOINT, 12, 10, 6, 6, math_pi, 2 * math_pi, 24)
bezier(WAYPOINT, 18, 10, 18, 15.5, 12, 21, 12, 21, 16)
Textures.shapes["waypoint"] = icon(function(x, y)
  return stroke(x, y, WAYPOINT, 1.8) or disc(x, y, 12, 10, 2.2)
end)

-- Compass: a ring and a diamond needle (location states).
local NEEDLE = { 15.5, 8.5, 13.5, 13.5, 8.5, 15.5, 10.5, 10.5 }
Textures.shapes["compass"] = icon(function(x, y)
  return circleStroke(x, y, 12, 12, 8.5, 1.8) or polygon(x, y, NEEDLE)
end)

-- Sword: the Weapon Trainers glyph in the sidebar (P7-2).
local SWORD_BLADE = { 14.5, 4.5, 20, 4, 19.5, 9.5, 9, 20, 6, 17, 14.5, 4.5 }
Textures.shapes["sword"] = icon(function(x, y)
  return stroke(x, y, SWORD_BLADE, 1.8) or stroke(x, y, { 5, 13, 11, 19 }, 1.8)
    or stroke(x, y, { 3.5, 20.5, 6.5, 17.5 }, 1.8)
end)

-- Quests: an exclamation mark in a ring, the quest giver's sign (P12-5).
Textures.shapes["quest"] = icon(function(x, y)
  return circleStroke(x, y, 12, 12, 8.5, 1.8) or stroke(x, y, { 12, 7.5, 12, 13 }, 2.2) or disc(x, y, 12, 16.4, 1.4)
end)

-- Skills: a four-pointed spark, a buff's shine (P12-11).
local SPARK = { 12, 2, 15, 9, 22, 12, 15, 15, 12, 22, 9, 15, 2, 12, 9, 9 }
Textures.shapes["spark"] = icon(function(x, y)
  return polygon(x, y, SPARK)
end)

-- Interface page (P13-4): a window with a title strip and a side panel.
Textures.shapes["layout"] = icon(function(x, y)
  return stroke(x, y, { 3, 4.5, 21, 4.5, 21, 19.5, 3, 19.5, 3, 4.5 }, 1.8)
    or stroke(x, y, { 3, 9.5, 21, 9.5 }, 1.6) or stroke(x, y, { 9.5, 9.5, 9.5, 19.5 }, 1.6)
end)

-- Threat page (P14-1): a crosshair, the mob everyone's threat is on.
Textures.shapes["target"] = icon(function(x, y)
  return circleStroke(x, y, 12, 12, 7, 1.8) or disc(x, y, 12, 12, 1.8)
    or stroke(x, y, { 12, 2, 12, 6 }, 1.8) or stroke(x, y, { 12, 18, 12, 22 }, 1.8)
    or stroke(x, y, { 2, 12, 6, 12 }, 1.8) or stroke(x, y, { 18, 12, 22, 12 }, 1.8)
end)

-- Info Bar (P14-4): experience (a five-pointed star), supplies (a flask), the hearthstone (a house).
local STAR = {}
for i = 0, 9 do
  local r = i % 2 == 0 and 9.5 or 4
  local a = -math_pi / 2 + i * math_pi / 5
  STAR[#STAR + 1], STAR[#STAR + 2] = 12 + r * math_cos(a), 12.5 + r * math_sin(a)
end
Textures.shapes["star"] = icon(function(x, y)
  return polygon(x, y, STAR)
end)

Textures.shapes["flask"] = icon(function(x, y)
  return stroke(x, y, { 10, 3.5, 10, 9, 5, 19, 6, 20.5, 18, 20.5, 19, 19, 14, 9, 14, 3.5 }, 1.8)
    or stroke(x, y, { 8.5, 3.5, 15.5, 3.5 }, 1.8) or stroke(x, y, { 7.5, 15, 16.5, 15 }, 1.6)
end)

Textures.shapes["home"] = icon(function(x, y)
  return stroke(x, y, { 3, 11.5, 12, 3.5, 21, 11.5 }, 1.8)
    or stroke(x, y, { 6, 9.5, 6, 20.5, 18, 20.5, 18, 9.5 }, 1.8) or stroke(x, y, { 10, 20.5, 10, 14.5, 14, 14.5, 14, 20.5 }, 1.6)
end)

-- Gear advisor (P15): an arrow pointing up, the upgrade mark on items and the page's glyph.
local UPGRADE = { 12, 2.5, 21, 12, 15.5, 12, 15.5, 21, 8.5, 21, 8.5, 12, 3, 12 }
Textures.shapes["upgrade"] = icon(function(x, y)
  return polygon(x, y, UPGRADE)
end)

-- Combat Text (P19-2): a jagged burst, the pop of a hit; long and short spikes take turns.
local BURST = {}
for i = 0, 15 do
  local r = (i % 2 == 1 and 4.4) or (i % 4 == 0 and 10.5) or 8
  local a = -math_pi / 2 + i * math_pi / 8
  BURST[#BURST + 1], BURST[#BURST + 2] = 12 + r * math_cos(a), 12 + r * math_sin(a)
end
Textures.shapes["burst"] = icon(function(x, y)
  return polygon(x, y, BURST)
end)

-- Search, back, the map (the header's search box, routes, where to fish), turn (the layout mode).
Textures.shapes["search"] = icon(function(x, y)
  return circleStroke(x, y, 10.5, 10.5, 6, 2) or stroke(x, y, { 15, 15, 20, 20 }, 2.2)
end)

Textures.shapes["back"] = icon(function(x, y)
  return stroke(x, y, { 15, 5, 8, 12, 15, 19 }, 2.2)
end)

Textures.shapes["map"] = icon(function(x, y)
  return stroke(x, y, { 3, 6.5, 9, 4, 15, 6.5, 21, 4, 21, 17.5, 15, 20, 9, 17.5, 3, 20, 3, 6.5 }, 1.8)
    or stroke(x, y, { 9, 4, 9, 17.5 }, 1.6) or stroke(x, y, { 15, 6.5, 15, 20 }, 1.6)
end)

-- Routes (P17-5): one glyph per kind of leg; an airship uses the zeppelin's.
local function ellipse(x, y, cx, cy, rx, ry)
  local dx, dy = (x - cx) / rx, (y - cy) / ry
  return dx * dx + dy * dy <= 1
end

Textures.shapes["walk"] = icon(function(x, y)
  return ellipse(x, y, 8.5, 8, 2.6, 4) or ellipse(x, y, 15.5, 15, 2.6, 4) or disc(x, y, 8.5, 14, 1.4)
    or disc(x, y, 15.5, 21, 1.4)
end)

local FLIGHT = bezier({}, 2, 13.5, 5.5, 13.3, 8.5, 11.9, 11, 8.9, 12)
FLIGHT[#FLIGHT + 1], FLIGHT[#FLIGHT + 2], FLIGHT[#FLIGHT + 3], FLIGHT[#FLIGHT + 4] = 12.2, 12.2, 22, 6.5
bezier(FLIGHT, 22, 6.5, 19.8, 11.5, 16, 15.1, 10.8, 16.7, 12)
FLIGHT[#FLIGHT + 1], FLIGHT[#FLIGHT + 2] = 10.2, 13.5
bezier(FLIGHT, 10.2, 13.5, 7.7, 14.4, 5, 14.5, 2, 13.5, 12)
Textures.shapes["flight"] = icon(function(x, y)
  return polygon(x, y, FLIGHT)
end)

Textures.shapes["boat"] = icon(function(x, y)
  return polygon(x, y, { 3, 15, 21, 15, 17.5, 20, 6.5, 20 }) or stroke(x, y, { 12, 3, 12, 15 }, 1.8)
    or polygon(x, y, { 12.8, 4.5, 19, 13, 12.8, 13 })
end)

local ENVELOPE = arc({}, 12, 9, 9.5, 4.5, 0, 2 * math_pi, 48)
Textures.shapes["zeppelin"] = icon(function(x, y)
  return stroke(x, y, ENVELOPE, 1.8) or stroke(x, y, { 8.5, 13.2, 9.5, 16, 14.5, 16, 15.5, 13.2 }, 1.6)
    or roundedRect(x, y, 9, 16, 6, 3.5, 1)
end)

-- The Deeprun Tram (user report 2026-11-14): a car with its windows on two wheels over the rail.
Textures.shapes["tram"] = icon(function(x, y)
  return stroke(x, y, { 6, 4, 18, 4, 18, 16, 6, 16, 6, 4 }, 1.8) or roundedRect(x, y, 8.5, 6.5, 7, 4, 1)
    or disc(x, y, 9, 18.8, 1.6) or disc(x, y, 15, 18.8, 1.6) or stroke(x, y, { 4, 21.5, 20, 21.5 }, 1.4)
end)

-- The Teldrassil portal: a swirl, a ring with a smaller one inside.
local PORTAL_OUT = arc({}, 12, 12, 8.5, 9.5, 0, 2 * math_pi, 48)
local PORTAL_IN = arc({}, 12, 12, 4, 4.8, 0.6, 2 * math_pi - 0.6, 32)
Textures.shapes["portal"] = icon(function(x, y)
  return stroke(x, y, PORTAL_OUT, 1.8) or stroke(x, y, PORTAL_IN, 1.6)
end)

-- Support page (ADR-035): a heart, the classic parametric curve (16 sin³t, 13 cos t − 5 cos 2t − …)
-- fitted to the grid and drawn as an outline like the other sidebar glyphs.
local HEART = {}
for i = 0, 48 do
  local t = 2 * math_pi * i / 48
  local s = math_sin(t)
  HEART[#HEART + 1], HEART[#HEART + 2] = 12 + 0.55 * 16 * s * s * s,
    12 - 0.55 * (13 * math_cos(t) - 5 * math_cos(2 * t) - 2 * math_cos(3 * t) - math_cos(4 * t) + 2.7)
end
Textures.shapes["heart"] = icon(function(x, y)
  return stroke(x, y, HEART, 1.8)
end)

-- Professions (P20): the sidebar's fish (a body open at the tail, a forked tail, an eye), and the
-- session window's play, pause and stop.
local FISH = arc({}, 10.5, 12, 7.5, 5, 0.45, 2 * math_pi - 0.45, 40)
Textures.shapes["fish"] = icon(function(x, y)
  return stroke(x, y, FISH, 1.8) or stroke(x, y, { 17.25, 9.83, 21, 7, 21, 17, 17.25, 14.17 }, 1.8)
    or disc(x, y, 7, 10.6, 1.2)
end)

Textures.shapes["play"] = icon(function(x, y)
  return polygon(x, y, { 8, 5, 19, 12, 8, 19 })
end)

Textures.shapes["pause"] = icon(function(x, y)
  return roundedRect(x, y, 7, 5, 3.5, 14, 1) or roundedRect(x, y, 13.5, 5, 3.5, 14, 1)
end)

Textures.shapes["stop"] = icon(function(x, y)
  return roundedRect(x, y, 6, 6, 12, 12, 2)
end)

-- Info Bar: the page's glyph in the sidebar, a bar in three parts (P12-8).
Textures.shapes["bars"] = icon(function(x, y)
  return stroke(x, y, { 3, 8.5, 21, 8.5, 21, 15.5, 3, 15.5, 3, 8.5 }, 1.8)
    or stroke(x, y, { 9, 8.5, 9, 15.5 }, 1.6) or stroke(x, y, { 15, 8.5, 15, 15.5 }, 1.6)
end)

-- Info Bar (P12-6): one glyph per element; the coordinates use the compass.
Textures.shapes["coin"] = icon(function(x, y)
  return circleStroke(x, y, 12, 12, 8, 1.8) or circleStroke(x, y, 12, 12, 4, 1.6)
end)

local ARMOR = { 12, 3, 5, 6, 5, 12 }
bezier(ARMOR, 5, 12, 5, 16.5, 8, 19.5, 12, 21, 16)
bezier(ARMOR, 12, 21, 16, 19.5, 19, 16.5, 19, 12, 16)
ARMOR[#ARMOR + 1], ARMOR[#ARMOR + 2], ARMOR[#ARMOR + 3], ARMOR[#ARMOR + 4] = 19, 6, 12, 3
Textures.shapes["armor"] = icon(function(x, y)
  return stroke(x, y, ARMOR, 1.8)
end)

-- A sack tied at the neck: bag space, and the loot mark on nameplates.
local BAG = bezier({}, 9.5, 8, 5, 10.5, 3.5, 20, 8, 20, 16)
BAG[#BAG + 1], BAG[#BAG + 2] = 16, 20
bezier(BAG, 16, 20, 20.5, 20, 19, 10.5, 14.5, 8, 16)
Textures.shapes["bag"] = icon(function(x, y)
  return stroke(x, y, BAG, 1.8) or stroke(x, y, { 9, 8, 15, 8 }, 1.8)
    or stroke(x, y, { 9.5, 7.5, 8, 3.5, 12, 5, 16, 3.5, 14.5, 7.5 }, 1.6)
end)

Textures.shapes["signal"] = icon(function(x, y)
  return roundedRect(x, y, 4, 15, 3.5, 5, 1) or roundedRect(x, y, 10.25, 10, 3.5, 10, 1)
    or roundedRect(x, y, 16.5, 5, 3.5, 15, 1)
end)

local GAUGE = arc({}, 12, 15, 8, 8, math_pi, 2 * math_pi, 24)
Textures.shapes["gauge"] = icon(function(x, y)
  return stroke(x, y, GAUGE, 1.8) or stroke(x, y, { 12, 15, 16, 9.5 }, 2) or disc(x, y, 12, 15, 1.8)
end)

Textures.shapes["clock"] = icon(function(x, y)
  return circleStroke(x, y, 12, 12, 8.5, 1.8) or stroke(x, y, { 12, 7, 12, 12, 15.5, 14 }, 1.8)
end)

-- Interface redesign (P23, 25-UI-REDESIGN.md): Reminders (a bell), Screen (a monitor), feature cards (a hammer, a
-- bowl of food, a speech bubble, a speaker), the layout mode (four arrows), the notice band (a warning
-- triangle) and the reminder link (an arrow to the right).
local BELL = bezier({}, 6, 16, 6, 11, 6, 7.7, 8.7, 5, 12)
bezier(BELL, 8.7, 5, 12, 5, 12, 5, 12, 5, 4)
bezier(BELL, 12, 5, 15.3, 5, 18, 7.7, 18, 11, 12)
BELL[#BELL + 1], BELL[#BELL + 2], BELL[#BELL + 3], BELL[#BELL + 4] = 18, 16, 19.6, 18
BELL[#BELL + 1], BELL[#BELL + 2], BELL[#BELL + 3], BELL[#BELL + 4] = 4.4, 18, 6, 16
local BELL_CLAPPER = arc({}, 12, 20.5, 2, 1.6, 0, math_pi, 12)
Textures.shapes["bell"] = icon(function(x, y)
  return stroke(x, y, BELL, 1.8) or stroke(x, y, BELL_CLAPPER, 1.8)
end)

Textures.shapes["monitor"] = icon(function(x, y)
  if roundedRect(x, y, 3, 4.5, 18, 12, 2) and not roundedRect(x, y, 4.8, 6.3, 14.4, 8.4, 0.6) then return true end
  return stroke(x, y, { 9, 20, 15, 20 }, 1.8) or stroke(x, y, { 12, 16.5, 12, 20 }, 1.8)
end)

Textures.shapes["hammer"] = icon(function(x, y)
  return roundedRect(x, y, 14, 4, 5, 6, 0.6) or stroke(x, y, { 14, 7, 9, 7 }, 1.9)
    or stroke(x, y, { 12, 9.5, 4.5, 19.5 }, 1.9)
end)

local BOWL = arc({ 5, 12 }, 12, 12, 7, 7, 0, math_pi, 24)
Textures.shapes["food"] = icon(function(x, y)
  return polygon(x, y, BOWL) or stroke(x, y, { 9, 8, 9.6, 6.4, 10.4, 5.6, 11, 4 }, 1.6)
    or stroke(x, y, { 13, 8, 13.6, 6.4, 14.4, 5.6, 15, 4 }, 1.6)
end)

Textures.shapes["chat"] = icon(function(x, y)
  return stroke(x, y, { 4, 5, 20, 5, 20, 16, 9, 16, 4, 20, 4, 5 }, 1.8)
end)

local SOUND_NEAR = arc({}, 14, 12, 2.4, 3.2, -0.9, 0.9, 12)
local SOUND_FAR = arc({}, 14, 12, 5, 6, -0.95, 0.95, 16)
Textures.shapes["sound"] = icon(function(x, y)
  return polygon(x, y, { 4, 9, 8, 9, 13, 5, 13, 19, 8, 15, 4, 15 })
    or stroke(x, y, SOUND_NEAR, 1.8) or stroke(x, y, SOUND_FAR, 1.8)
end)

Textures.shapes["move"] = icon(function(x, y)
  return stroke(x, y, { 12, 3, 12, 21 }, 1.7) or stroke(x, y, { 3, 12, 21, 12 }, 1.7)
    or stroke(x, y, { 9.5, 5.5, 12, 3, 14.5, 5.5 }, 1.7) or stroke(x, y, { 9.5, 18.5, 12, 21, 14.5, 18.5 }, 1.7)
    or stroke(x, y, { 5.5, 9.5, 3, 12, 5.5, 14.5 }, 1.7) or stroke(x, y, { 18.5, 9.5, 21, 12, 18.5, 14.5 }, 1.7)
end)

Textures.shapes["alert"] = icon(function(x, y)
  return stroke(x, y, { 12, 4, 21, 19, 3, 19, 12, 4 }, 1.8) or stroke(x, y, { 12, 10, 12, 14 }, 2)
    or disc(x, y, 12, 16.6, 1.2)
end)

Textures.shapes["next"] = icon(function(x, y)
  return stroke(x, y, { 4, 12, 19, 12 }, 1.8) or stroke(x, y, { 13, 6, 19, 12, 13, 18 }, 1.8)
end)

-- Skinning mark (P31, docs/24 §Deri yüzülebilir ceset): a stretched hide, four legs and a tail.
local PELT = { 10.3, 4.2, 12, 3.4, 13.7, 4.2, 15.5, 6.2, 19.5, 5, 20.2, 6.6, 17.3, 9.2, 17, 12.5, 20.2, 16.8, 19.3, 18.4,
  15.8, 16.8, 13, 19, 12, 21, 11, 19, 8.2, 16.8, 4.7, 18.4, 3.8, 16.8, 7, 12.5, 6.7, 9.2, 3.8, 6.6, 4.5, 5, 8.5, 6.2,
  10.3, 4.2 }
Textures.shapes["pelt"] = icon(function(x, y)
  return stroke(x, y, PELT, 1.8)
end)

-- Layers (docs/27-FEATURE-LAYERS.md): a diamond with two layers under it.
Textures.shapes["layers"] = icon(function(x, y)
  return stroke(x, y, { 12, 3.5, 20.5, 8, 12, 12.5, 3.5, 8, 12, 3.5 }, 1.7)
    or stroke(x, y, { 3.5, 12, 12, 16.5, 20.5, 12 }, 1.7) or stroke(x, y, { 3.5, 16, 12, 20.5, 20.5, 16 }, 1.7)
end)

-- A soft round glow for additive blending (the skinning mark's shine, P31): not a hard shape but a
-- coverage that falls off like a Gaussian from the middle to nothing at the rim.
local GLOW_FALLOFF = 4
local GLOW_FLOOR = math.exp(-GLOW_FALLOFF)
Textures.shapes["glow"] = function(u, v)
  local du, dv = (u - 0.5) / OUTER, (v - 0.5) / OUTER
  local d2 = du * du + dv * dv
  if d2 >= 1 then return false end
  return (math.exp(-GLOW_FALLOFF * d2) - GLOW_FLOOR) / (1 - GLOW_FLOOR)
end

-- The mouse circle (Conveniences/Cursor.lua): a ring 1/16 of its width thick, so 3 px at 48 px, on a 128 px
-- texture to stay smooth from 24 to 96 px.
local CURSOR_RING = 1 / 16
Textures.shapes["cursor-ring"] = function(u, v)
  local outer = 0.5 - 1 / 128
  local du, dv = u - 0.5, v - 0.5
  local d = math.sqrt(du * du + dv * dv)
  return d <= outer and d >= outer - CURSOR_RING
end

-- Resize grip (main window, bottom-right corner): three diagonal strokes (P7-1).
Textures.shapes["grip"] = icon(function(x, y)
  return stroke(x, y, { 20, 8, 8, 20 }, 1.8) or stroke(x, y, { 20, 13.5, 13.5, 20 }, 1.8)
    or stroke(x, y, { 20, 19, 19, 20 }, 1.8)
end)

-- Mask that rounds the corners of game icons (rows: 26 px inside a 1 px rim, cards: 34 px).
local MASK_RADIUS = 12 -- texels of 64: about 5 px at 26 px
Textures.shapes["icon-mask"] = function(u, v)
  return roundedRect(u * 64, v * 64, 0, 0, 64, 64, MASK_RADIUS)
end

-- 9-slice panels, one per radius token (04 §2.3: badge 4, control 6, card 8, window 10), used with
-- SetTextureSliceMargins(r, r, r, r); filled to the edge so the stretched middle has no seam.
local PANEL = 32
for _, r in ipairs({ 4, 6, 8, 10, 12, 14 }) do
  Textures.shapes["rounded-" .. r] = function(u, v)
    return roundedRect(u * PANEL, v * PANEL, 0, 0, PANEL, PANEL, r)
  end
end

-- name -> size in pixels (power of two), in the order gen.lua writes them.
Textures.list = {
  { name = "pin", size = SIZE },
  { name = "pin-ring", size = SIZE },
  { name = "edge-arrow", size = SIZE },
  { name = "rounded-4", size = PANEL },
  { name = "rounded-6", size = PANEL },
  { name = "rounded-8", size = PANEL },
  { name = "rounded-10", size = PANEL },
  { name = "rounded-12", size = PANEL },
  { name = "rounded-14", size = PANEL },
  { name = "logo", size = SIZE },
  { name = "gear", size = SIZE },
  { name = "close", size = SIZE },
  { name = "check", size = SIZE },
  { name = "lock", size = SIZE },
  { name = "arrow", size = SIZE },
  { name = "waypoint", size = SIZE },
  { name = "compass", size = SIZE },
  { name = "icon-mask", size = SIZE },
  { name = "grip", size = SIZE },
  { name = "sword", size = SIZE },
  { name = "bolt", size = SIZE },
  { name = "quest", size = SIZE },
  { name = "coin", size = SIZE },
  { name = "armor", size = SIZE },
  { name = "bag", size = SIZE },
  { name = "signal", size = SIZE },
  { name = "gauge", size = SIZE },
  { name = "clock", size = SIZE },
  { name = "bars", size = SIZE },
  { name = "spark", size = SIZE },
  { name = "layout", size = SIZE },
  { name = "target", size = SIZE },
  { name = "star", size = SIZE },
  { name = "flask", size = SIZE },
  { name = "home", size = SIZE },
  { name = "upgrade", size = SIZE },
  { name = "search", size = SIZE },
  { name = "back", size = SIZE },
  { name = "map", size = SIZE },
  { name = "walk", size = SIZE },
  { name = "flight", size = SIZE },
  { name = "boat", size = SIZE },
  { name = "zeppelin", size = SIZE },
  { name = "tram", size = SIZE },
  { name = "portal", size = SIZE },
  { name = "heart", size = SIZE },
  { name = "burst", size = SIZE },
  { name = "fish", size = SIZE },
  { name = "play", size = SIZE },
  { name = "pause", size = SIZE },
  { name = "stop", size = SIZE },
  { name = "bell", size = SIZE },
  { name = "monitor", size = SIZE },
  { name = "hammer", size = SIZE },
  { name = "food", size = SIZE },
  { name = "chat", size = SIZE },
  { name = "sound", size = SIZE },
  { name = "move", size = SIZE },
  { name = "alert", size = SIZE },
  { name = "next", size = SIZE },
  { name = "pelt", size = SIZE },
  { name = "glow", size = SIZE },
  { name = "layers", size = SIZE },
  { name = "cursor-ring", size = 128 },
  -- The anvil drawn in the accent (#F2B45C), for places that show a texture untinted.
  { name = "logo-icon", size = SIZE, shape = "logo", color = { 242, 180, 92 } },
}

---------------------------------------------------------------------------
-- Rendering
---------------------------------------------------------------------------

local SAMPLES = 4

-- Alpha values 0–255, row-major from the top-left pixel.
function Textures.Render(inside, width, height)
  local alpha = {}
  local n = SAMPLES * SAMPLES
  for y = 0, height - 1 do
    for x = 0, width - 1 do
      local hits = 0
      for sy = 0, SAMPLES - 1 do
        local v = (y + (sy + 0.5) / SAMPLES) / height
        for sx = 0, SAMPLES - 1 do
          local u = (x + (sx + 0.5) / SAMPLES) / width
          local cover = inside(u, v)
          if cover == true then
            hits = hits + 1
          elseif type(cover) == "number" then -- a soft shape's coverage, 0–1 (glow)
            hits = hits + cover
          end
        end
      end
      alpha[#alpha + 1] = math_floor(hits * 255 / n + 0.5)
    end
  end
  return alpha
end

local function le16(n)
  return string_char(n % 256, math_floor(n / 256) % 256)
end

-- Uncompressed 32-bit TGA (type 2, 8 alpha bits, bottom-left origin) of one color (default white)
-- with the given alpha (row-major from the top-left, as Render returns it). color = { r, g, b }.
function Textures.EncodeTGA(alpha, width, height, color)
  local r, g, b = 255, 255, 255
  if color then r, g, b = color[1], color[2], color[3] end
  local parts = {
    string_char(0, 0, 2), -- no id, no color map, uncompressed true color
    string_char(0, 0, 0, 0, 0), -- color map spec
    le16(0), le16(0), le16(width), le16(height),
    string_char(32, 8), -- bits per pixel, descriptor: 8 alpha bits, origin bottom-left
  }
  for y = height - 1, 0, -1 do -- bottom row first
    local row = {}
    for x = 0, width - 1 do
      row[#row + 1] = string_char(b, g, r, alpha[y * width + x + 1]) -- B, G, R, A
    end
    parts[#parts + 1] = table_concat(row)
  end
  return table_concat(parts)
end

-- The bytes of one texture from Textures.list.
function Textures.Build(name)
  for _, t in ipairs(Textures.list) do
    if t.name == name then
      local shape = Textures.shapes[t.shape or name]
      return Textures.EncodeTGA(Textures.Render(shape, t.size, t.size), t.size, t.size, t.color)
    end
  end
  error("unknown texture: " .. tostring(name))
end

return Textures
