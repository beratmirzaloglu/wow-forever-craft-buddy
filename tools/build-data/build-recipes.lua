-- The skill-up route planner's data (P21-4b, docs/24-FEATURE-PROFESSIONS.md §Yol planı, ADR-053):
-- the Forever client's recipe tables (tools/build-data/forever/recipes/, forever-tables.js --recipes) and where each
-- recipe is learned (tools/build-data/cmangos/recipes.lua, cmangos-recipes.js) -> CraftBuddy/Data/Recipes/Generated.lua.
-- A recipe CMaNGOS does not know (Forever's own: Cooking's 24xxxx recipes, Camping's blueprints...) takes its recipe
-- item from the client (forever/recipes/TeachItems.csv: the items whose ItemEffect teaches the spell) and the skill
-- that item asks (ItemSparse RequiredSkillRank). CMaNGOS comes first, as long as the client still has its recipe item:
-- where Forever replaced one (Pattern: Warbear Woolies 15754 -> 20254, the Stormcloth patterns 103xx -> 2546xx), the
-- client's item and its skill win.
--
--   lua tools/build-data/build-recipes.lua [--out CraftBuddy/Data/Recipes/Generated.lua] [--report tools/out] [--force]
--
-- Writes tools/out/recipes-report.md every run. Generated.lua is written only when the acceptance checks pass (or
-- with --force).
--
-- A recipe row is positional, to stay small (decoded by Modules/Professions/Logic.DecodeRecipe):
--   { spell, made item (0: an enchant), made count, learn (skill a trainer or recipe asks; 0: unknown),
--     yellow, gray, source (1 trainer, 2 recipe item, 3 learned with the profession, 0 unknown),
--     trainer price in copper | recipe item ID | 0, skill points per craft, { reagent, count, reagent, count, ... }
--     [, trainers (a trainer recipe: its index in the line's trainer lists), recipe item (one it also has, or 0)] }
-- Orange runs from learn to yellow, yellow to green ((yellow + gray) / 2), green to gray (the client's colors).
-- trainers[line] = { { npc, ... }, ... }: who teaches the line's trainer recipes (CMaNGOS's spawned trainers with the
-- recipe on their list), each list once (user report 2026-11-21: Barbecued Buzzard Wing was shown at every Cooking
-- trainer, only Slagg in Hammerfall teaches it). A character whose faction has none of them learns it from the recipe
-- item, when there is one (Logic.ForFaction).

local here = (arg and arg[0] or "tools/build-data/build-recipes.lua"):match("^(.*[/\\])") or "./"
local root = here .. "../../"

local CSV = assert(loadfile(here .. "csv.lua"))()
local learned = assert(loadfile(here .. "cmangos/recipes.lua"))()

local MAX_BYTES = 200 * 1024
local MIN_RECIPES = 1500 -- per the checks: most of the classic recipes
local MIN_SOURCED = 1000

local opts = { out = root .. "CraftBuddy/Data/Recipes/Generated.lua", report = root .. "tools/out" }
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

local function read(name) return CSV.Read(here .. "forever/recipes/" .. name .. ".csv") end
local function n(v) return tonumber(v) or 0 end

-- The profession skill lines (Data/Professions.lua), in its order.
local LINES = { 171, 164, 333, 202, 182, 165, 186, 393, 197, 185, 129, 356 }
local IS_LINE = {}
for _, line in ipairs(LINES) do IS_LINE[line] = true end
local CREATE_ITEM = 24 -- spell effect

local reagents = {}
for _, r in ipairs(read("SpellReagents")) do
  local list = {}
  for k = 0, 7 do
    local item, count = n(r["Reagent_" .. k]), n(r["ReagentCount_" .. k])
    if item > 0 and count > 0 then
      list[#list + 1] = item
      list[#list + 1] = count
    end
  end
  if #list > 0 then reagents[n(r.SpellID)] = list end
end

local made = {}
for _, r in ipairs(read("SpellEffect")) do
  if n(r.Effect) == CREATE_ITEM and n(r.EffectItemType) > 0 and not made[n(r.SpellID)] then
    made[n(r.SpellID)] = { n(r.EffectItemType), math.max(1, math.floor(n(r.EffectBasePointsF) + 0.5)) }
  end
end

local names = {}
for _, r in ipairs(read("SpellName")) do names[n(r.ID)] = r.Name_lang end

-- Recipe spell -> the item that teaches it, from the client: { item, skill line, rank }. Only items the client can
-- show (an ItemSparse row with a name) and not marked unused; among several, the lowest item ID (the classic one).
-- shown[spell][item]: every such item of the spell, to tell whether CMaNGOS's item is still in the client.
local function retired(name) return name == "" or name:find("UNUSED") or name:find("Deprecated") or name:find(" OLD$") end
-- The client's other skill line for First Aid (SkillLine 2942, "First Aid"): its manuals ask that one.
local SKILL_ALIAS = { [2942] = 129 }
local teachItem, shown = {}, {}
for _, r in ipairs(read("TeachItems")) do
  local spell, item = n(r.SpellID), n(r.ItemID)
  if item > 0 and not retired(r.Name or "") then
    shown[spell] = shown[spell] or {}
    shown[spell][item] = true
    if not teachItem[spell] or item < teachItem[spell][1] then
      teachItem[spell] = { item, SKILL_ALIAS[n(r.RequiredSkill)] or n(r.RequiredSkill), n(r.RequiredSkillRank) }
    end
  end
end
local replaced = {} -- "spell: CMaNGOS item -> client item"

local byLine, count, sourced, bySource, problems = {}, 0, 0, { [0] = 0, 0, 0, 0, client = 0 }, {}
local seen = {}
-- line -> { lists = { { npc, ... } }, index = { ["npc,npc"] = n } }
local trainerSets = {}
local function setIndex(line, npcs)
  local sets = trainerSets[line]
  if not sets then
    sets = { lists = {}, index = {} }
    trainerSets[line] = sets
  end
  local key = table.concat(npcs, ",")
  if not sets.index[key] then
    sets.lists[#sets.lists + 1] = npcs
    sets.index[key] = #sets.lists
  end
  return sets.index[key]
end
for _, r in ipairs(read("SkillLineAbility")) do
  local line, spell = n(r.SkillLine), n(r.Spell)
  local yellow, gray = n(r.TrivialSkillLineRankLow), n(r.TrivialSkillLineRankHigh)
  if IS_LINE[line] and gray > 0 and reagents[spell] and not seen[spell] then
    seen[spell] = true
    local source, extra, learn = 0, 0, 0
    local trainers, alt -- a trainer recipe: who teaches it, the recipe item it also has
    local t, it = learned.trainer[spell], learned.items[spell]
    if t and #(t[3] or {}) == 0 then t = nil end -- on no spawned creature's list: no trainer teaches it
    local ti = teachItem[spell]
    -- the client's skill only when the item asks this profession; else unknown (0)
    local tiLearn = ti and ti[2] == line and ti[3] or 0
    if ti and ti[2] ~= line and ti[2] > 0 then
      problems[#problems + 1] = ("recipe item %d of %d asks skill line %d"):format(ti[1], spell, ti[2])
    end
    if t then
      source, learn, extra = 1, t[1], t[2]
      trainers = setIndex(line, t[3])
      if it and shown[spell] and shown[spell][it[1]] then alt = it[1]
      elseif ti then alt = ti[1]
      elseif it and not shown[spell] then alt = it[1] end
    elseif it and ti and not shown[spell][it[1]] then
      source, learn, extra = 2, tiLearn, ti[1]
      replaced[#replaced + 1] = ("%d: %d -> %d"):format(spell, it[1], ti[1])
    elseif it then
      source, learn, extra = 2, it[2], it[1]
    elseif n(r.AcquireMethod) == 1 or n(r.AcquireMethod) == 2 then
      source, learn = 3, 1
    elseif ti then
      source, learn, extra = 2, tiLearn, ti[1]
      bySource.client = bySource.client + 1
    end
    if learn > yellow and yellow > 0 then learn = yellow end -- a trainer's ask past yellow is a data slip
    local item = made[spell] or { 0, 1 }
    local list = byLine[line]
    if not list then
      list = {}
      byLine[line] = list
    end
    list[#list + 1] = { spell, item[1], item[2], learn, yellow, gray, source, extra, math.max(1, n(r.NumSkillUps)),
      reagents[spell], trainers, alt or 0 }
    count = count + 1
    bySource[source] = bySource[source] + 1
    if source > 0 then sourced = sourced + 1 end
  end
end

-- Within a line: by the skill a recipe turns yellow, then by spell.
for _, list in pairs(byLine) do
  table.sort(list, function(a, b)
    if a[5] ~= b[5] then return a[5] < b[5] end
    return a[1] < b[1]
  end)
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------

local function row(r)
  local tail = r[11] and (",%d,%d"):format(r[11], r[12]) or ""
  return ("{%d,%d,%d,%d,%d,%d,%d,%d,%d,{%s}%s}"):format(r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9],
    table.concat(r[10], ","), tail)
end

local out = {
  "-- Generated by tools/build-data/build-recipes.lua. Do not edit by hand.",
  ("-- Forever client recipe tables + %s: %d recipes, %d with a known source (P21-4b, ADR-053)."):format(
    learned.source, count, sourced),
  "-- Row: { spell, made item, made count, learn, yellow, gray, source (1 trainer, 2 recipe item, 3 with the",
  "-- profession, 0 unknown), trainer price | recipe item, skill-ups, { reagent, count, ... }[, trainers, recipe item] }.",
  "-- trainers[line] = { { npc, ... } }: who teaches a trainer recipe (its row's trainers index). Built lazily.",
  "local _, ns = ...",
  "ns.Data = ns.Data or {}",
  "",
  "function ns.Data.LoadRecipes()",
  "return {",
  ("meta = { recipes = %d, sourced = %d, learned = %q },"):format(count, sourced, learned.source),
  "lines = {",
}
for _, line in ipairs(LINES) do
  local list = byLine[line]
  if list then
    out[#out + 1] = ("[%d] = {"):format(line)
    for _, r in ipairs(list) do out[#out + 1] = row(r) .. "," end
    out[#out + 1] = "},"
  end
end
out[#out + 1] = "},"
out[#out + 1] = "trainers = {"
for _, line in ipairs(LINES) do
  local sets = trainerSets[line]
  if sets then
    local lists = {}
    for i, npcs in ipairs(sets.lists) do lists[i] = "{" .. table.concat(npcs, ",") .. "}" end
    out[#out + 1] = ("[%d] = {%s},"):format(line, table.concat(lists, ","))
  end
end
out[#out + 1] = "},"
out[#out + 1] = "}"
out[#out + 1] = "end"
out[#out + 1] = ""
local text = table.concat(out, "\n")

---------------------------------------------------------------------------
-- Checks and report
---------------------------------------------------------------------------

local checks = {}
local function check(ok, what) checks[#checks + 1] = { ok = ok, what = what } end
check(#text <= MAX_BYTES, ("Generated.lua at most %d KB (%.1f KB)"):format(MAX_BYTES / 1024, #text / 1024))
check(count >= MIN_RECIPES, ("at least %d recipes (%d)"):format(MIN_RECIPES, count))
check(sourced >= MIN_SOURCED, ("at least %d with a source (%d)"):format(MIN_SOURCED, sourced))
local function find(line, spell)
  for _, r in ipairs(byLine[line] or {}) do if r[1] == spell then return r end end
end
local tube = find(202, 3938) -- Bronze Tube: a trainer recipe, Engineering 105
check(tube ~= nil and tube[7] == 1 and tube[4] == 105 and tube[2] == 4371, "Bronze Tube: trainer, 105, makes 4371")
local wing = find(185, 4094) -- Barbecued Buzzard Wing: only Slagg (Hammerfall) teaches it, else Recipe 4609
local wingSet = wing and wing[11] and trainerSets[185].lists[wing[11]]
check(wingSet ~= nil and #wingSet == 1 and wingSet[1] == 2818 and wing[12] == 4609,
  "Barbecued Buzzard Wing: only Slagg (2818) teaches it, recipe item 4609")
local bandage = find(129, 3275) -- Linen Bandage
check(bandage ~= nil and bandage[10][1] == 2589, "Linen Bandage: Linen Cloth")
local anvil = find(164, 1263041) -- Camp Anvil: Forever's own, CMaNGOS does not know it; the client names its blueprint
check(anvil ~= nil and anvil[7] == 2 and anvil[8] == 273086 and anvil[4] == 140,
  "Camp Anvil: recipe item 273086 (Blueprint: Anvil), 140")
local woolies = find(165, 19080) -- Warbear Woolies: Forever replaced CMaNGOS's pattern 15754 with 20254
check(woolies ~= nil and woolies[7] == 2 and woolies[8] == 20254, "Warbear Woolies: the client's pattern 20254")
for _, line in ipairs(LINES) do
  if line ~= 182 and line ~= 393 and line ~= 356 then
    check(byLine[line] ~= nil and #byLine[line] > 5, ("skill line %d has recipes"):format(line))
  end
end

local passed = true
local report = { "# Recipes report", "", ("Source: Forever client tables + %s"):format(learned.source), "",
  "| Check | |", "|---|---|" }
for _, c in ipairs(checks) do
  report[#report + 1] = ("| %s | %s |"):format(c.what, c.ok and "ok" or "**FAIL**")
  if not c.ok then passed = false end
end
report[#report + 1] = ""
report[#report + 1] = ("Recipes %d: trainer %d, recipe item %d (%d from the client's tables), with the profession %d, "
  .. "unknown %d."):format(count, bySource[1], bySource[2], bySource.client, bySource[3], bySource[0])
if #replaced > 0 then
  report[#report + 1] = ""
  report[#report + 1] = ("CMaNGOS's recipe item is not in the client, the client's taken: %s."):format(
    table.concat(replaced, ", "))
end
report[#report + 1] = ""
report[#report + 1] = "| Skill line | Recipes | Sourced |"
report[#report + 1] = "|---|---|---|"
for _, line in ipairs(LINES) do
  local list, s = byLine[line] or {}, 0
  for _, r in ipairs(list) do if r[7] > 0 then s = s + 1 end end
  report[#report + 1] = ("| %d | %d | %d |"):format(line, #list, s)
end
for _, p in ipairs(problems) do report[#report + 1] = "- " .. p end

os.execute(('mkdir -p "%s"'):format(opts.report))
local fh = assert(io.open(opts.report .. "/recipes-report.md", "wb"))
fh:write(table.concat(report, "\n") .. "\n")
fh:close()

for _, c in ipairs(checks) do print((c.ok and "ok   " or "FAIL ") .. c.what) end
if passed or opts.force then
  os.execute(('mkdir -p "%s"'):format(opts.out:match("^(.*)[/\\]")))
  fh = assert(io.open(opts.out, "wb"))
  fh:write(text)
  fh:close()
  print(("wrote %s (%.1f KB)"):format(opts.out, #text / 1024))
else
  print("checks failed: Generated.lua not written (--force to write anyway)")
  os.exit(1)
end
