-- Pure rules of the Info Bar (docs/16-FEATURE-INFOBAR.md): the elements and their order, overall
-- durability, how alarming a value is, and the clock. No WoW API: every input is a parameter
-- (tests/infobar_spec.lua).
local ADDON_NAME, ns = ...

local ipairs, type, tonumber = ipairs, type, tonumber
local math_floor, math_max, math_min, table_sort, table_insert = math.floor, math.max, math.min, table.sort, table.insert

ns.Modules.InfoBar = ns.Modules.InfoBar or {}
local Logic = {}
ns.Modules.InfoBar.Logic = Logic

-- Every element in its default order.
Logic.ELEMENTS = { "coords", "money", "durability", "bags", "latency", "fps", "clock", "xp", "supply", "hearth", "profession", "cooldown", "layer" }
local KNOWN = {}
for _, id in ipairs(Logic.ELEMENTS) do KNOWN[id] = true end

-- A saved order made whole: unknown and repeated ids go, ids it lacks (added in a later version)
-- follow in their default order.
function Logic.NormalizeOrder(order)
  local out, seen = {}, {}
  for _, id in ipairs(type(order) == "table" and order or {}) do
    if KNOWN[id] and not seen[id] then
      seen[id] = true
      out[#out + 1] = id
    end
  end
  for _, id in ipairs(Logic.ELEMENTS) do
    if not seen[id] then out[#out + 1] = id end
  end
  return out
end

-- The order with one element moved up (delta -1) or down (+1); unchanged at either end.
function Logic.Move(order, id, delta)
  local out = {}
  for i, v in ipairs(order) do out[i] = v end
  for i, v in ipairs(out) do
    local j = i + delta
    if v == id and out[j] then
      out[i], out[j] = out[j], out[i]
      break
    end
  end
  return out
end

-- The order with one element dropped at a place among the shown ones (the page's preview, P23-16):
-- index counts the other shown elements (1: before the first; past the last: after it). Hidden
-- elements keep their places.
function Logic.PlaceShown(order, shown, id, index)
  local out, others = {}, {}
  for _, v in ipairs(order) do
    if v ~= id then
      out[#out + 1] = v
      if shown[v] then others[#others + 1] = #out end
    end
  end
  local at
  if others[index] then
    at = others[index]
  elseif #others > 0 then
    at = others[#others] + 1
  else
    at = 1
  end
  table_insert(out, at, id)
  return out
end

Logic.WEAK = 50 -- percent: an item below this is listed in the tooltip

-- Durability of the equipped items. slots = { { slot, cur, max } } (items that wear only).
-- -> { percent (all items together, rounded down), lowest (the worst item's percent), lowestSlot,
--      weak = { { slot, percent } } below WEAK, worst first }, or nil without such items.
function Logic.Durability(slots)
  local cur, max, lowest, lowestSlot, weak = 0, 0, nil, nil, {}
  for _, s in ipairs(slots) do
    if s.max and s.max > 0 then
      cur, max = cur + s.cur, max + s.max
      local p = s.cur / s.max * 100
      if not lowest or p < lowest then lowest, lowestSlot = p, s.slot end
      if p < Logic.WEAK then weak[#weak + 1] = { slot = s.slot, percent = math_floor(p) } end
    end
  end
  if max == 0 then return nil end
  table_sort(weak, function(a, b)
    if a.percent ~= b.percent then return a.percent < b.percent end
    return a.slot < b.slot
  end)
  return { percent = math_floor(cur / max * 100), lowest = math_floor(lowest), lowestSlot = lowestSlot, weak = weak }
end

-- "normal" | "warning" | "danger" for a value (16 §Öğeler):
--   durability (the worst item's percent): below 50 warning, below 25 danger
--   latency (ms): from 150 warning, from 400 danger
--   fps: below 30 warning, below 15 danger
Logic.LEVELS = {
  durability = { warning = 50, danger = 25, low = true },
  latency = { warning = 150, danger = 400 },
  fps = { warning = 30, danger = 15, low = true },
}

function Logic.Level(kind, value)
  local t = Logic.LEVELS[kind]
  if not t or type(value) ~= "number" then return "normal" end
  if t.low then
    if value < t.danger then return "danger" end
    if value < t.warning then return "warning" end
  else
    if value >= t.danger then return "danger" end
    if value >= t.warning then return "warning" end
  end
  return "normal"
end

-- Whether the bar shows. s = { module, enabled, safeMode, hideInCombat, inCombat, count } where
-- count is the number of elements switched on.
function Logic.Visible(s)
  return s.module == true and s.enabled == true and not s.safeMode and not (s.hideInCombat and s.inCombat)
    and (s.count or 0) > 0
end

Logic.SCALE_MIN, Logic.SCALE_MAX = 0.7, 1.5

-- Whether the bar's text gets a black outline (user report 2026-11-13: white text on a clear bar is hard to read):
-- mode "on" | "off" | "auto" (below OUTLINE_BELOW percent of background).
Logic.OUTLINE_BELOW = 40
function Logic.TextOutline(mode, background)
  if mode == "on" then return true end
  if mode == "off" then return false end
  return (tonumber(background) or 85) < Logic.OUTLINE_BELOW
end

-- A divider's width in pixels, 1..4.
function Logic.DividerWidth(w)
  w = math.floor(tonumber(w) or 1)
  if w < 1 then return 1 end
  if w > 4 then return 4 end
  return w
end

function Logic.ClampScale(scale)
  return math_max(Logic.SCALE_MIN, math_min(Logic.SCALE_MAX, tonumber(scale) or 1))
end

-- The latency to show: the higher of home and world.
function Logic.Latency(home, world)
  if not home then return world end
  if not world then return home end
  return home > world and home or world
end

-- "21:04", or with use24 false "9:04 PM" (am, pm: the locale's words).
function Logic.FormatClock(h, m, use24, am, pm)
  if not h or not m then return nil end
  if use24 then return ("%02d:%02d"):format(h, m) end
  local suffix = h < 12 and am or pm
  local h12 = h % 12
  if h12 == 0 then h12 = 12 end
  return ("%d:%02d %s"):format(h12, m, suffix)
end

---------------------------------------------------------------------------
-- Experience, supplies and the hearthstone (P14-4)
---------------------------------------------------------------------------

-- Percent of a level, rounded down; rested XP as a percent of the level (it can pass 100).
function Logic.XpPercent(cur, max)
  if not cur or not max or max <= 0 then return nil end
  return math_floor(cur / max * 100)
end

-- XP an hour from what was gained over `seconds`; nil before a minute or without a gain.
function Logic.XpRate(gained, seconds)
  if not gained or gained <= 0 or not seconds or seconds < 60 then return nil end
  return math_floor(gained / seconds * 3600)
end

-- Seconds to the next level at a rate (XP an hour), nil without one.
function Logic.TimeToLevel(cur, max, perHour)
  if not perHour or perHour <= 0 or not cur or not max then return nil end
  return math_floor((max - cur) / perHour * 3600)
end

-- XP gained between two readings; a level-up in between adds the rest of the old level.
--   last = { cur, max } before, cur now (of the new level when it went up).
function Logic.XpGain(last, cur, leveled)
  if not last or not cur then return 0 end
  if leveled then return math_max(0, last.max - last.cur) + cur end
  return math_max(0, cur - last.cur)
end

-- Hours, minutes, seconds of a duration in seconds.
function Logic.SplitDuration(seconds)
  seconds = math_max(0, math_floor(tonumber(seconds) or 0))
  return math_floor(seconds / 3600), math_floor(seconds / 60) % 60, seconds % 60
end

-- What a class keeps count of: arrows and bullets (projectiles), or reagents (items, the first one
-- the player carries is shown). warning / danger: counts below which the value turns yellow / red.
Logic.SUPPLIES = {
  HUNTER = { projectiles = true, warning = 200, danger = 50 },
  WARLOCK = { items = { 6265 }, warning = 3, danger = 1 }, -- Soul Shard
  MAGE = { items = { 17031, 17032, 17020 }, warning = 3, danger = 1 }, -- Runes of Teleportation and Portals, Arcane Powder
  PRIEST = { items = { 17028, 17029 }, warning = 3, danger = 1 }, -- Holy and Sacred Candle
  SHAMAN = { items = { 17030 }, warning = 2, danger = 1 }, -- Ankh
  DRUID = { items = { 17034, 17035, 17036, 17037, 17038, 17021, 17026 }, warning = 2, danger = 1 }, -- seeds, berries, thornroot
  PALADIN = { items = { 17033, 21177 }, warning = 3, danger = 1 }, -- Symbols of Divinity and Kings
  ROGUE = { items = { 5140 }, warning = 3, danger = 1 }, -- Flash Powder
}

-- The item a class's supply value shows: the first in its list the player carries, else the first.
--   counts = { [itemID] = count }
function Logic.SupplyItem(supply, counts)
  if not supply or not supply.items then return nil end
  for _, id in ipairs(supply.items) do
    if (counts[id] or 0) > 0 then return id end
  end
  return supply.items[1]
end

-- "normal" | "warning" | "danger" for a supply count.
function Logic.SupplyLevel(supply, count)
  if not supply or type(count) ~= "number" then return "normal" end
  if count < supply.danger then return "danger" end
  if count < supply.warning then return "warning" end
  return "normal"
end


-- Money as gold with two decimals (user request, 0.2.0-test.4): 3 g 2 s → "3,02", 87 s → "0,87"; copper is dropped.
-- sep: the language's decimal separator.
function Logic.GoldText(copper, sep)
  copper = math.max(0, math.floor(tonumber(copper) or 0))
  local gold = math.floor(copper / 10000)
  local silver = math.floor((copper % 10000) / 100)
  return tostring(gold) .. (sep or ",") .. string.format("%02d", silver)
end

-- The clock's text: "local", "realm" or "both" (local · realm).
function Logic.ClockPick(mode, localText, realmText, separator)
  if mode == "realm" then return realmText or localText end
  if mode == "both" and localText and realmText then return localText .. (separator or " · ") .. realmText end
  return localText or realmText
end
