-- "Where to fish" from a CMaNGOS classic-db database (P21-3, docs/24-FEATURE-PROFESSIONS.md §Nerede tutulur, ADR-042):
-- tools/build-data/cmangos/fishing.lua, which build-fishing.lua turns into CraftBuddy/Data/Fishing/Generated.lua.
--
--   lua tools/build-data/build-cmangos-fishing.lua [--db classicmangos] [--mysql "mysql -uroot"]
--       [--source "CMaNGOS classic-db <commit>"] [--out tools/build-data/cmangos/fishing.lua]
--
-- The database is installed as for build-cmangos-loot.lua (ADR-037): Full_DB, then every Updates/*.sql, then
-- Updates/Instances/*.sql. Read here:
--   fishing_loot_template + reference_loot_template  what an area gives (its own loot, else its zone's)
--   skill_fishing_base_level                          the skill an area asks (its own, else its zone's)
--   gameobject_template type 25 + gameobject_loot_template  fishing holes (schools, wreckage) and their loot
--   gameobject, gameobject_spawn_entry, spawn_group_*  where the holes can appear (world positions)
--   item_template                                     the English names of the items, for the search

local here = (arg and arg[0] or "tools/build-data/build-cmangos-fishing.lua"):match("^(.*[/\\])") or "./"

local Cmangos = assert(loadfile(here .. "cmangos.lua"))()

local opts = { db = "classicmangos", mysql = "mysql", out = here .. "cmangos/fishing.lua" }
do
  local i = 1
  while i <= #arg do
    local a = arg[i]
    if a:match("^%-%-") then
      opts[a:sub(3)] = assert(arg[i + 1], "missing value for " .. a)
      i = i + 1
    end
    i = i + 1
  end
end

-- Rows of a query as lists of strings (tab-separated batch output). The SQL has no double quotes.
local function query(sql)
  local cmd = ('%s --batch --skip-column-names --raw %s -e "%s"'):format(opts.mysql, opts.db, sql)
  local p = assert(io.popen(cmd, "r"))
  local rows = {}
  for line in p:lines() do
    local row = {}
    for field in (line:gsub("\r$", "") .. "\t"):gmatch("([^\t]*)\t") do row[#row + 1] = field end
    rows[#rows + 1] = row
  end
  p:close()
  assert(#rows > 0, "no rows (is the database there?): " .. sql)
  return rows
end

local function lootRows(tableName, where)
  local rows = {}
  local sql = "SELECT entry, item, mincountOrRef, ChanceOrQuestChance, groupid, maxcount FROM " .. tableName
    .. (where and (" WHERE " .. where) or "") .. " ORDER BY entry, groupid, item"
  for _, r in ipairs(query(sql)) do
    rows[#rows + 1] = Cmangos.Row(tonumber(r[1]), tonumber(r[2]), tonumber(r[3]), tonumber(r[4]), tonumber(r[5]),
      tonumber(r[6]))
  end
  return Cmangos.Index(rows)
end

local version = query("SELECT version FROM db_version")[1][1]
local source = opts.source or ("CMaNGOS classic-db (" .. (version:match('"([^"]+)"') or version) .. ")")

local references = lootRows("reference_loot_template")
local fishing = lootRows("fishing_loot_template", "entry > 0") -- entry 0: junk on a failed cast (a server option)

-- Chances in percent, two decimals; items under 0.01% are left out.
local cache = {}
local function percentList(entry, loot)
  local chances = Cmangos.Chances(entry, loot, references, cache)
  local list = {}
  for item, p in pairs(chances) do
    local pct = math.floor(p * 10000 + 0.5) / 100
    if pct >= 0.01 then list[#list + 1] = { item = item, pct = pct } end
  end
  table.sort(list, function(a, b)
    if a.pct ~= b.pct then return a.pct > b.pct end
    return a.item < b.item
  end)
  return list
end

local used = {} -- item -> true: every item named in the output

-- areaID -> its loot
local areas = {}
local areaIds = {}
for entry in pairs(fishing) do areaIds[#areaIds + 1] = entry end
table.sort(areaIds)
for _, area in ipairs(areaIds) do
  areas[area] = percentList(area, fishing)
  for _, e in ipairs(areas[area]) do used[e.item] = true end
end

-- areaID -> base skill
local skills = {}
for _, r in ipairs(query("SELECT entry, skill FROM skill_fishing_base_level ORDER BY entry")) do
  skills[tonumber(r[1])] = tonumber(r[2])
end

-- Fishing holes: entry -> { name, loot }
local holes, holeIds = {}, {}
local holeLoot = lootRows("gameobject_loot_template",
  "entry IN (SELECT data1 FROM gameobject_template WHERE type = 25 AND data1 > 0)")
for _, r in ipairs(query("SELECT entry, name, data1 FROM gameobject_template WHERE type = 25 AND data1 > 0 ORDER BY entry")) do
  local entry, lootId = tonumber(r[1]), tonumber(r[3])
  local list = percentList(lootId, holeLoot)
  if #list > 0 then
    holes[entry] = { name = r[2], loot = list, spots = {} }
    holeIds[#holeIds + 1] = entry
    for _, e in ipairs(list) do used[e.item] = true end
  end
end

-- Where each hole can appear: direct spawns, spawns with several entries, spawn groups.
local spotCount = 0
local seen = {}
local function spot(entry, map, x, y, guid)
  local hole = holes[tonumber(entry)]
  local key = entry .. ":" .. guid
  if not hole or seen[key] then return end
  seen[key] = true
  hole.spots[#hole.spots + 1] = { map = tonumber(map), x = tonumber(x), y = tonumber(y) }
  spotCount = spotCount + 1
end
for _, r in ipairs(query("SELECT g.id, g.map, g.position_x, g.position_y, g.guid FROM gameobject g"
  .. " JOIN gameobject_template t ON t.entry = g.id WHERE t.type = 25 ORDER BY g.guid")) do
  spot(r[1], r[2], r[3], r[4], r[5])
end
for _, r in ipairs(query("SELECT e.entry, g.map, g.position_x, g.position_y, g.guid FROM gameobject_spawn_entry e"
  .. " JOIN gameobject g ON g.guid = e.guid JOIN gameobject_template t ON t.entry = e.entry WHERE t.type = 25"
  .. " ORDER BY g.guid")) do
  spot(r[1], r[2], r[3], r[4], r[5])
end
for _, r in ipairs(query("SELECT e.Entry, g.map, g.position_x, g.position_y, g.guid FROM spawn_group_entry e"
  .. " JOIN gameobject_template t ON t.entry = e.Entry AND t.type = 25 JOIN spawn_group_spawn s ON s.Id = e.Id"
  .. " JOIN gameobject g ON g.guid = s.Guid ORDER BY g.guid")) do
  spot(r[1], r[2], r[3], r[4], r[5])
end

-- Names of the items named above.
local ids = {}
for item in pairs(used) do ids[#ids + 1] = tostring(item) end
table.sort(ids, function(a, b) return tonumber(a) < tonumber(b) end)
local names = {}
for _, r in ipairs(query("SELECT entry, name FROM item_template WHERE entry IN (" .. table.concat(ids, ",") .. ")")) do
  names[tonumber(r[1])] = r[2]
end

---------------------------------------------------------------------------
-- Output
---------------------------------------------------------------------------

local function lootText(list)
  local parts = {}
  for _, e in ipairs(list) do parts[#parts + 1] = ("%d, %s"):format(e.item, tostring(e.pct)) end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local out = {
  "-- Generated by tools/build-data/build-cmangos-fishing.lua. Do not edit by hand.",
  ("-- %s: fishing loot of %d areas, %d fishing holes with %d spots, %d items (docs/24-FEATURE-PROFESSIONS.md,"):format(
    source, #areaIds, #holeIds, spotCount, #ids),
  "-- ADR-042). loot: item, chance in percent, ...; skill: the area's base skill (catches from it, no getaways from",
  "-- +95); spots: { map, x, y } world positions (X north, Y west) of the hole's possible spawns.",
  "return {",
  ("  source = %q,"):format(source),
  "  areas = {",
}
for _, area in ipairs(areaIds) do out[#out + 1] = ("    [%d] = %s,"):format(area, lootText(areas[area])) end
out[#out + 1] = "  },"
out[#out + 1] = "  skills = {"
local skillIds = {}
for area in pairs(skills) do skillIds[#skillIds + 1] = area end
table.sort(skillIds)
for _, area in ipairs(skillIds) do out[#out + 1] = ("    [%d] = %d,"):format(area, skills[area]) end
out[#out + 1] = "  },"
out[#out + 1] = "  holes = {"
for _, entry in ipairs(holeIds) do
  local h = holes[entry]
  local spots = {}
  for _, s in ipairs(h.spots) do spots[#spots + 1] = ("{ %d, %.1f, %.1f }"):format(s.map, s.x, s.y) end
  out[#out + 1] = ("    [%d] = { name = %q, loot = %s, spots = { %s } },"):format(entry, h.name, lootText(h.loot),
    table.concat(spots, ", "))
end
out[#out + 1] = "  },"
out[#out + 1] = "  items = {"
for _, id in ipairs(ids) do
  local n = tonumber(id)
  out[#out + 1] = ("    [%d] = %q,"):format(n, names[n] or "?")
end
out[#out + 1] = "  },"
out[#out + 1] = "}"
out[#out + 1] = ""

local fh = assert(io.open(opts.out, "wb"))
fh:write(table.concat(out, "\n"))
fh:close()
print(("wrote %s: %d areas, %d holes, %d spots, %d items (%s)"):format(opts.out, #areaIds, #holeIds, spotCount, #ids, source))
