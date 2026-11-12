-- CMaNGOS classic-db loot chances for "where to fish" (docs/24-FEATURE-PROFESSIONS.md §Nerede tutulur, ADR-042):
-- what one catch from a fishing loot entry can hold, through the reference tables. Pure Lua 5.1:
-- build-cmangos-fishing.lua passes the rows its database queries return.
--
-- A loot row is { entry = n, item = n } or { entry = n, ref = n }: ref is the reference_loot_template entry a
-- row with a negative mincountOrRef points to (its item column is then not an item). For drop chances a row also
-- has chance (ChanceOrQuestChance, percent; negative: only while on the quest), group (groupid) and count
-- (maxcount: how many times a reference is rolled).

local Cmangos = {}

-- A *_loot_template row from its columns (entry, item, mincountOrRef, then for chances ChanceOrQuestChance,
-- groupid, maxcount).
function Cmangos.Row(entry, item, mincountOrRef, chance, group, maxcount)
  local row = { entry = entry, chance = chance, group = group, count = maxcount }
  if mincountOrRef < 0 then row.ref = -mincountOrRef else row.item = item end
  return row
end

-- rows -> entry -> its rows
function Cmangos.Index(rows)
  local by = {}
  for _, r in ipairs(rows) do
    local list = by[r.entry]
    if not list then
      list = {}
      by[r.entry] = list
    end
    list[#list + 1] = r
  end
  return by
end

-- Chances that one loot of entry `entry` holds each item (item -> 0..1), the way CMaNGOS rolls it: a row outside
-- groups rolls on its own; a group gives at most one of its rows: one with a chance by that chance, else one of
-- the rows without a chance, evenly; a reference rolls its chance once, then its table `count` times. An item
-- from several rows: 1 - (1 - p1)(1 - p2)…. A quest-only chance counts as it is. cache: shared between calls.
local function chancesOf(rows, references, cache, path)
  local out = {}
  local function add(item, p)
    if p > 1 then p = 1 end
    out[item] = 1 - (1 - (out[item] or 0)) * (1 - p)
  end
  local function addRow(r, p)
    if r.ref then
      local ref = r.ref
      local inner = cache[ref]
      if not inner then
        if path[ref] then return end
        path[ref] = true
        inner = chancesOf(references[ref] or {}, references, cache, path)
        path[ref] = nil
        cache[ref] = inner
      end
      local n = r.count and r.count > 1 and r.count or 1
      for item, q in pairs(inner) do add(item, p * (1 - (1 - q) ^ n)) end
    else
      add(r.item, p)
    end
  end
  local groups = {}
  for _, r in ipairs(rows) do
    local c = math.abs(r.chance or 100) / 100
    if (r.group or 0) == 0 then
      addRow(r, c)
    else
      local g = groups[r.group]
      if not g then
        g = { explicit = {}, equal = {} }
        groups[r.group] = g
      end
      local list = (r.chance or 0) ~= 0 and g.explicit or g.equal
      list[#list + 1] = r
    end
  end
  for _, g in pairs(groups) do
    local used = 0
    for _, r in ipairs(g.explicit) do
      local c = math.min(math.abs(r.chance) / 100, math.max(0, 1 - used))
      used = used + c
      addRow(r, c)
    end
    if #g.equal > 0 then
      local each = math.max(0, 1 - used) / #g.equal
      for _, r in ipairs(g.equal) do addRow(r, each) end
    end
  end
  return out
end

function Cmangos.Chances(entry, loot, references, cache)
  return chancesOf(loot[entry] or {}, references, cache or {}, {})
end

return Cmangos
