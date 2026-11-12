-- Display texts: distances, directions and places in the active language (docs/11-LOCALIZATION.md §7;
-- docs/04-UI-UX.md §6). Names of zones and continents come from the client and are never translated.
local ADDON_NAME, ns = ...

local Util, Compat = ns.Util, ns.Compat
local L = ns.L
local math_floor, math_pi = math.floor, math.pi

local Display = {}
ns.Services.Display = Display

---------------------------------------------------------------------------
-- Distance, direction, place
---------------------------------------------------------------------------

-- "412 yd", "1.2k yd" / "1,2k yd", or nil without a distance (another continent).
function Display.Distance(yards)
  if yards == nil then return nil end
  local rounded = math_floor(yards + 0.5)
  if rounded < 1000 then
    return L:F("DISTANCE_YARDS", { yards = Util.FormatNumber(rounded) })
  end
  local k = math_floor(yards / 100 + 0.5) / 10
  return L:F("DISTANCE_KYARDS", { yards = Util.FormatNumber(k, k == math_floor(k) and 0 or 1) })
end

-- Compass points counterclockwise from north, the way bearings turn (Geo).
local DIRECTIONS = { "N", "NW", "W", "SW", "S", "SE", "E", "NE" }

-- "northeast" / "kuzeydoğu" for a bearing (radians from north, counterclockwise), or nil.
function Display.Direction(bearing)
  if bearing == nil then return nil end
  local i = math_floor((bearing % (2 * math_pi)) / (math_pi / 4) + 0.5) % 8
  return L["DIR_" .. DIRECTIONS[i + 1]]
end

-- "Stormwind City · 57.2, 57.6" for a spawn ({ m, x, y }); only the coordinates when the client
-- has no name for the map.
function Display.Place(spawn)
  local coords = Util.FormatCoords(spawn.x, spawn.y)
  local map = Compat.GetMapName(spawn.m)
  if not map then return coords end
  return L:F("PLACE", { map = map, coords = coords })
end
