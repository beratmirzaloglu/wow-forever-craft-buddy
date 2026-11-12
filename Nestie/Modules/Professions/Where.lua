-- Where to fish (P21-3, docs/24-FEATURE-PROFESSIONS.md §Nerede tutulur, ADR-042): the fishing data
-- (ns.Data.LoadFishing, loaded on first use) read for the page: the areas of the map the player is on, the
-- items a search finds, where an item is caught with the distance to it, and a waypoint there (an area's
-- waypoint aims at the nearest fishing hole spot on its map: those are in the water; else the map's middle).
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs = ipairs

local Professions = ns.Modules.Professions
local Logic = Professions.Logic

local Where = {}
Professions.Where = Where

Where.FISHING_SKILL_LINE = 356

local data -- the fishing data, false when the build has none

function Where:Data()
  if data == nil then
    data = type(ns.Data.LoadFishing) == "function" and ns.Data.LoadFishing() or false
  end
  return data or nil
end

-- The player's Fishing rank, or nil.
function Where:Skill()
  return (ns.Services.Player:GetSkillRank(Where.FISHING_SKILL_LINE))
end

-- The client's name of an item, else the data's English one.
function Where:ItemName(itemID)
  local name = Compat.GetItemDisplay(itemID)
  if name then return name end
  local d = self:Data()
  return d and d.items[itemID] or L:F("ITEM_ID", { id = itemID })
end

function Where:Search(query)
  local d = self:Data()
  if not d then return {} end
  return Logic.FishSearch(d.items, query, function(id) return self:ItemName(id) end, Util.Lower, Logic.SEARCH_MAX)
end

-- "Longshore · Westfall", or the map's name alone when the area is the zone itself.
function Where:PlaceName(area, map)
  local mapName = Compat.GetMapName(map)
  local areaName = area and Compat.GetAreaName(area)
  if areaName and mapName and areaName ~= mapName then
    return L:F("WHERE_PLACE", { area = areaName, map = mapName })
  end
  return areaName or mapName or L:F("WHERE_MAP_ID", { id = map })
end

-- Yards from the player to a map position (x, y 0-100), or nil (another continent, no position).
local function yardsTo(pos, map, x, y)
  if not (pos and pos.wx) then return nil end
  local continent, wx, wy = ns.Services.Geo:ToWorld(map, x / 100, y / 100)
  if not continent or continent ~= pos.continentID then return nil end
  return ns.Services.Geo.Pure.Distance(pos.wx, pos.wy, wx, wy)
end

-- Where an item is caught, nearest and within the player's reach first, at most Logic.WHERE_MAX; each row has
-- `target` = { m, x, y } (0-1) and `yards`.
function Where:Rows(itemID)
  local d = self:Data()
  if not d then return {} end
  local pos = ns.Services.Position:Get()
  local rows = Logic.WhereRows(d, itemID)
  for _, r in ipairs(rows) do
    local spots = r.spots or Logic.MapSpots(d, r.map)
    local px, py
    if pos and pos.uiMapID == r.map then px, py = pos.x * 100, pos.y * 100 end
    local x, y = Logic.NearestSpot(spots, px, py)
    if not x then x, y = 50, 50 end
    r.target = { m = r.map, x = x / 100, y = y / 100 }
    r.yards = yardsTo(pos, r.map, x, y)
  end
  Logic.SortWhere(rows, self:Skill())
  local out = {}
  for i = 1, math.min(#rows, Logic.WHERE_MAX) do out[i] = rows[i] end
  return out
end

-- The map the player is on and its areas with their likeliest fish (Logic.HereRows), or nil.
function Where:Here()
  local d = self:Data()
  local pos = ns.Services.Position:Get()
  if not (d and pos and pos.uiMapID) then return nil end
  return pos.uiMapID, Logic.HereRows(d, pos.uiMapID)
end

function Where:Go(row, title)
  if row and row.target then ns.Services.Waypoints:Set(row.target, title) end
end
