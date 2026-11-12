-- "Where to fish" data (P21-3, docs/24-FEATURE-PROFESSIONS.md §Nerede tutulur, ADR-042):
-- tools/build-data/cmangos/fishing.lua (build-cmangos-fishing.lua) + QuestieDB's Forever zone tables (area -> map)
-- + the Forever client's map boxes (tools/build-data/forever/UiMapAssignment.csv: world -> map positions)
-- -> CraftBuddy/Data/Fishing/Generated.lua.
--
--   lua tools/build-data/build-fishing.lua --questiedb <AddOns>/QuestieDB [--out CraftBuddy/Data/Fishing/Generated.lua]
--       [--report tools/out] [--force]
--
-- A plain QuestieDB checkout will do (only support/Forever/Zones is read). Writes tools/out/fishing-report.md every
-- run; Generated.lua only when the acceptance checks pass (or with --force).

local here = (arg and arg[0] or "tools/build-data/build-fishing.lua"):match("^(.*[/\\])") or "./"
local root = here .. "../../"

local CSV = assert(loadfile(here .. "csv.lua"))()
local Travel = assert(loadfile(here .. "travel.lua"))()
local Loader = assert(loadfile(here .. "questie_loader.lua"))(here)
local fishing = assert(loadfile(here .. "cmangos/fishing.lua"))()

local MAX_BYTES = 48 * 1024

local opts = { out = root .. "CraftBuddy/Data/Fishing/Generated.lua", report = root .. "tools/out" }
do
  local i = 1
  while i <= #arg do
    local a = arg[i]
    if a == "--force" then
      opts.force = true
    elseif a:match("^%-%-") then
      opts[a:sub(3)] = assert(arg[i + 1], "missing value for " .. a)
      i = i + 1
    end
    i = i + 1
  end
end
assert(opts.questiedb, "--questiedb <path to a QuestieDB checkout or the installed addon> is required")

local zones = Loader.Zones(opts.questiedb, "Forever")
local assignments = CSV.Read(here .. "forever/UiMapAssignment.csv")
local types, mapNames = {}, {}
for _, m in ipairs(CSV.Read(here .. "forever/UiMap.csv")) do
  types[tonumber(m.ID)] = tonumber(m.Type)
  mapNames[tonumber(m.ID)] = m.Name_lang
end

local report = { "# Fishing data report", "", "Source: " .. fishing.source .. " + QuestieDB Forever zones ("
  .. os.date("%Y-%m-%d") .. ")", "" }
local problems = {}
local function problem(text) problems[#problems + 1] = text end

---------------------------------------------------------------------------
-- Areas: their map and base skill (their own, else their zone's)
---------------------------------------------------------------------------

local function skillOf(area)
  for _ = 1, 8 do
    if area == nil then return nil end
    if fishing.skills[area] then return fishing.skills[area] end
    area = zones.Parent(area)
  end
end

local areaIds = {}
for area in pairs(fishing.areas) do areaIds[#areaIds + 1] = area end
table.sort(areaIds)
local areas, noMap, noSkill = {}, {}, {}
for _, area in ipairs(areaIds) do
  local map = zones.UiMapId(area)
  local skill = skillOf(area)
  if not map then noMap[#noMap + 1] = area end
  if not skill then noSkill[#noSkill + 1] = area end
  if map then areas[area] = { map = map, skill = skill, loot = fishing.areas[area] } end
end

---------------------------------------------------------------------------
-- Fishing holes by name: the best chance of each item, their spots as map positions
---------------------------------------------------------------------------

local holes, holeNames, noSpot = {}, {}, 0
local holeIds = {}
for entry in pairs(fishing.holes) do holeIds[#holeIds + 1] = entry end
table.sort(holeIds)
for _, entry in ipairs(holeIds) do
  local h = fishing.holes[entry]
  local hole = holes[h.name]
  if not hole then
    hole = { name = h.name, chance = {}, spots = {}, seen = {} }
    holes[h.name] = hole
    holeNames[#holeNames + 1] = h.name
  end
  for i = 1, #h.loot, 2 do
    local item, pct = h.loot[i], h.loot[i + 1]
    if pct > (hole.chance[item] or 0) then hole.chance[item] = pct end
  end
  for _, s in ipairs(h.spots) do
    local map, x, y = Travel.MapPos(assignments, types, s[1], s[2], s[3])
    if map then
      local key = ("%d:%.1f:%.1f"):format(map, x, y)
      if not hole.seen[key] then
        hole.seen[key] = true
        hole.spots[map] = hole.spots[map] or {}
        local list = hole.spots[map]
        list[#list + 1] = x
        list[#list + 1] = y
      end
    else
      noSpot = noSpot + 1
    end
  end
end
table.sort(holeNames)

---------------------------------------------------------------------------
-- Acceptance checks (docs/24 §Nerede tutulur)
---------------------------------------------------------------------------

local function hasItem(loot, item)
  for i = 1, #loot, 2 do
    if loot[i] == item then return true end
  end
  return false
end

local checks = {
  { "Elwynn Forest (12) gives Raw Brilliant Smallfish on Elwynn's map", function()
    return areas[12] and areas[12].map == 1429 and hasItem(areas[12].loot, 6291) end },
  { "Stranglethorn Vale (33) asks 130", function() return areas[33] and areas[33].skill == 130 end },
  { "Longshore (2) is on Westfall's map", function() return areas[2] and areas[2].map == 1436 end },
  { "Oily Blackmouth School has spots on both continents", function()
    local h = holes["Oily Blackmouth School"]
    if not h then return false end
    local continents = {}
    for map in pairs(h.spots) do
      for _, a in ipairs(assignments) do
        if tonumber(a.UiMapID) == map then continents[tonumber(a.MapID)] = true end
      end
    end
    return continents[0] and continents[1]
  end },
}
for _, c in ipairs(checks) do
  if not c[2]() then problem("check failed: " .. c[1]) end
end
if #noMap > 0 then problem(#noMap .. " areas without a map: " .. table.concat(noMap, ", ")) end

---------------------------------------------------------------------------
-- Output
---------------------------------------------------------------------------

local function numbers(list)
  local parts = {}
  for i, v in ipairs(list) do parts[i] = tostring(v) end
  return table.concat(parts, ", ")
end

local used = {}
local lines = {}
local function add(s) lines[#lines + 1] = s end
local built = os.date("%Y-%m-%d")
local spotTotal = 0
for _, name in ipairs(holeNames) do
  for _, list in pairs(holes[name].spots) do spotTotal = spotTotal + #list / 2 end
end

add("-- Generated by tools/build-data/build-fishing.lua. Do not edit by hand.")
add(("-- %s + QuestieDB Forever zones, %s: %d areas, %d kinds of fishing hole, %d spots."):format(
  fishing.source, built, #areaIds - #noMap, #holeNames, spotTotal))
add("-- Shape: docs/24-FEATURE-PROFESSIONS.md §Nerede tutulur. Built lazily: ns.Data.LoadFishing() returns fresh tables.")
add("local _, ns = ...")
add("ns.Data = ns.Data or {}")
add("")
add("function ns.Data.LoadFishing()")
add("return {")
add(("meta = { built = %q, source = %q, areas = %d, holes = %d, spots = %d },"):format(built,
  fishing.source .. " + QuestieDB zones", #areaIds - #noMap, #holeNames, spotTotal))
add("-- [areaID] = { uiMapID, base skill (catches from it; no getaways from +95), { itemID, chance %, ... } }")
add("areas = {")
for _, area in ipairs(areaIds) do
  local a = areas[area]
  if a then
    for i = 1, #a.loot, 2 do used[a.loot[i]] = true end
    add(("  [%d] = { %d, %s, { %s } },"):format(area, a.map, a.skill and tostring(a.skill) or "nil", numbers(a.loot)))
  end
end
add("},")
add("-- { name, { itemID, chance %, ... }, { [uiMapID] = { x, y, x, y, ... } } } (map positions 0-100)")
add("holes = {")
for _, name in ipairs(holeNames) do
  local h = holes[name]
  local loot = {}
  for item, pct in pairs(h.chance) do loot[#loot + 1] = { item, pct } end
  table.sort(loot, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
  local flat = {}
  for _, e in ipairs(loot) do
    flat[#flat + 1] = e[1]
    flat[#flat + 1] = e[2]
    used[e[1]] = true
  end
  local maps = {}
  for map in pairs(h.spots) do maps[#maps + 1] = map end
  table.sort(maps)
  local spotText = {}
  for _, map in ipairs(maps) do spotText[#spotText + 1] = ("[%d] = { %s }"):format(map, numbers(h.spots[map])) end
  if #maps > 0 then
    add(("  { %q, { %s }, { %s } },"):format(name, numbers(flat), table.concat(spotText, ", ")))
  end
end
add("},")
add("-- [itemID] = English name (the search; the client's own name shows once it has the item)")
add("items = {")
local itemIds = {}
for item in pairs(used) do itemIds[#itemIds + 1] = item end
table.sort(itemIds)
for _, item in ipairs(itemIds) do add(("  [%d] = %q,"):format(item, fishing.items[item] or "?")) end
add("},")
add("}")
add("end")
add("")
local text = table.concat(lines, "\n")

if #text > MAX_BYTES then problem(("Generated.lua is %d bytes, over %d"):format(#text, MAX_BYTES)) end

report[#report + 1] = ("- Areas: %d with loot, %d on a map; without a map: %s"):format(#areaIds, #areaIds - #noMap,
  #noMap > 0 and table.concat(noMap, ", ") or "none")
report[#report + 1] = ("- Areas without a base skill (here or in a parent): %s"):format(#noSkill > 0 and table.concat(noSkill, ", ") or "none")
report[#report + 1] = ("- Fishing holes: %d kinds, %d spots on a map, %d spots off every map box"):format(#holeNames, spotTotal, noSpot)
report[#report + 1] = ("- Items: %d; Generated.lua %d bytes"):format(#itemIds, #text)
report[#report + 1] = ""
report[#report + 1] = "## Problems"
report[#report + 1] = ""
if #problems == 0 then report[#report + 1] = "None." end
for _, p in ipairs(problems) do report[#report + 1] = "- " .. p end
report[#report + 1] = ""
os.execute(('mkdir -p "%s" 2>/dev/null || mkdir "%s"'):format(opts.report, opts.report))
local rh = io.open(opts.report .. "/fishing-report.md", "wb")
if rh then
  rh:write(table.concat(report, "\n"))
  rh:close()
end

if #problems > 0 and not opts.force then
  for _, p in ipairs(problems) do print("PROBLEM: " .. p) end
  print("Generated.lua not written (see the report; --force writes it anyway)")
  os.exit(1)
end
local fh = assert(io.open(opts.out, "wb"))
fh:write(text)
fh:close()
print(("wrote %s: %d areas, %d kinds of fishing hole, %d spots, %d items, %d bytes"):format(opts.out,
  #areaIds - #noMap, #holeNames, spotTotal, #itemIds, #text))
