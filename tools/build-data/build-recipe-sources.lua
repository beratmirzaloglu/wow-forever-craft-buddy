-- Where each recipe is got (the Missing Recipes page, docs/24-FEATURE-PROFESSIONS.md §Eksik tarifler, user request
-- 2026-11-13): for every recipe item in CraftBuddy/Data/Recipes/Generated.lua, the vendors who sell it, the creatures
-- that drop it, the objects it is found in and the quests that give it (QuestieDB, Forever flavor, source data),
-- each with one place on the map to go to; and the profession trainers. -> CraftBuddy/Data/Recipes/Sources.lua.
--
--   lua5.1 tools/build-data/build-recipe-sources.lua --questie <QuestieDB checkout> [--out <file>] [--force]
--
-- A place is { uiMapID, x, y } (x, y in percent, one decimal): a creature's or object's first spawn on a zone map;
-- inside a dungeon, the dungeon's entrance in its zone (QuestieDB's dungeons table), with the dungeon's name.
-- A recipe dropped by more than DROP_LIST creatures is a world drop: only how many, no list.
-- profItems: the items that make a profession easier (the Items tab, user request 2026-11-14), from
-- tools/build-data/cmangos/profession_items.lua (cmangos-profession-items.js), and Forever's own gear the dump has not
-- (FOREVER_ITEMS: by name in the client's ItemSparse; the bonus is read from the item's tooltip in game).
-- ranks: what opens a secondary profession's next rank beyond the trainer (user request 2026-11-13: "Cooking at 150,
-- I must buy a 1g book from an NPC"): the Expert books sold by vendors and the Artisan quests (hand-kept, RANKS).
-- specs: the specializations a quest opens (user request 2026-11-24: "Armorsmith opens with a quest in Blacksmithing:
-- send me there"): hand-kept choices (SPECS), their quests and givers from QuestieDB, split by the races they allow.

local here = (arg and arg[0] or "tools/build-data/build-recipe-sources.lua"):match("^(.*[/\\])") or "./"
local root = here .. "../../"
local Loader = assert(loadfile(here .. "questie_loader.lua"))(here)

local DROP_LIST = 8
local MAX_BYTES = 260 * 1024
local MIN_SOURCED = 500 -- recipe items with at least one source

local opts = { out = root .. "CraftBuddy/Data/Recipes/Sources.lua" }
do
  local i = 1
  while i <= #arg do
    local a = arg[i]
    if a == "--force" then opts.force = true
    elseif a:match("^%-%-") then opts[a:sub(3)] = assert(arg[i + 1], "missing value for " .. a); i = i + 1 end
    i = i + 1
  end
end
assert(opts.questie, "usage: lua5.1 tools/build-data/build-recipe-sources.lua --questie <QuestieDB checkout>")

-- With the trace corrections: Forever's own recipe items (Data/Recipes from the client's tables, e.g. Blueprint: Anvil)
-- and the NPCs that drop them are mostly only there.
local db = Loader.Source({ dir = opts.questie, flavor = "Forever", traces = true })

-- The recipes (Data/Recipes/Generated.lua): recipe item -> skill line.
local ns = { Data = {} }
assert(loadfile(root .. "CraftBuddy/Data/Recipes/Generated.lua"))("CraftBuddy", ns)
local recipes = ns.Data.LoadRecipes()
local itemLine = {}
for line, rows in pairs(recipes.lines) do
  for _, row in ipairs(rows) do
    if row[7] == 2 and row[8] and row[8] > 0 then itemLine[row[8]] = line end
  end
end

local function round(v) return math.floor(v * 10 + 0.5) / 10 end

-- Dungeon areas -> { name, uiMapID, x, y } of the (first) entrance.
local entrances = {}
for areaId, d in pairs(db.Dungeons()) do
  local loc = d[4] and d[4][1]
  local map = loc and db.UiMapId(loc[1])
  local e = map and { d[1], map, round(loc[2]), round(loc[3]) } or nil
  if e then
    entrances[areaId] = e
    for _, alt in ipairs(d[2] or {}) do entrances[alt] = e end
  end
end

-- The first place of a spawns table ({ [areaId] = { {x, y}, ... } }): out in the world first, else a dungeon's
-- entrance. -> map, x, y, dungeon name | nil
local function placeOf(spawns)
  if type(spawns) ~= "table" then return nil end
  local areas = {}
  for areaId in pairs(spawns) do areas[#areas + 1] = areaId end
  table.sort(areas)
  for _, areaId in ipairs(areas) do
    local pts = spawns[areaId]
    local map = not entrances[areaId] and db.UiMapId(areaId)
    if map and pts and pts[1] and pts[1][1] and pts[1][1] >= 0 then return map, round(pts[1][1]), round(pts[1][2]) end
  end
  for _, areaId in ipairs(areas) do
    local e = entrances[areaId]
    if e then return e[2], e[3], e[4], e[1] end
  end
  return nil
end

local npcs, objects, quests = {}, {}, {}
local function useNpc(id)
  if npcs[id] ~= nil then return npcs[id] ~= false end
  local n = db.Npc(id)
  local map, x, y, dungeon = placeOf(n and db.NpcSpawns(id))
  if not (n and map) then npcs[id] = false return false end
  npcs[id] = { n.name, map, x, y, n.faction, dungeon }
  return true
end
local function useObject(id)
  if objects[id] ~= nil then return objects[id] ~= false end
  local o = db.Object(id)
  local map, x, y, dungeon = placeOf(o and o.spawns)
  if not (o and map) then objects[id] = false return false end
  objects[id] = { o.name, map, x, y, dungeon }
  return true
end
local function useQuest(id)
  if quests[id] ~= nil then return quests[id] ~= false end
  local q = db.Quest(id)
  local giver
  for _, npc in ipairs(q and q.npcStarts or {}) do
    if useNpc(npc) then giver = npc break end
  end
  if not (q and giver) then quests[id] = false return false end
  quests[id] = { q.name, giver }
  return true
end

local function kept(list, use)
  local out = {}
  for _, id in ipairs(list or {}) do
    if use(id) then out[#out + 1] = id end
  end
  table.sort(out)
  return out
end

-- line -> { { max = the rank's cap, need = skill to learn it, item = book | q = { quests } } }
local RANKS = {
  [185] = { { max = 225, need = 125, item = 16072 }, { max = 300, need = 225, q = { 6610 } } }, -- Expert Cookbook, Clamlette Surprise
  [129] = { { max = 225, need = 125, item = 16084 }, { max = 300, need = 225, q = { 6622, 6624 } } }, -- Under Wraps, Triage
  [356] = { { max = 225, need = 125, item = 16083 }, { max = 300, need = 225, q = { 6607 } } }, -- The Bass and You, Nat Pagle
}
-- line -> { { need = skill, after = spell known first | nil, options = { { key, spell, q = { quests }, after = { quests } } } } }
-- One group's options exclude each other (the game lets a character take one). q: the quests that open it, from
-- several givers; after: the quest the first one leads to (Engineering: The Pledge of Secrecy at a master). The
-- character level is the highest any of the quests asks. Spell IDs: Forever's SpellName (wowf 1.60.1.70753).
local SPECS = {
  [164] = {
    { need = 200, options = {
      { key = "ARMORSMITH", spell = 9788, q = { 5283, 5301 } }, -- The Art of the Armorsmith
      { key = "WEAPONSMITH", spell = 9787, q = { 5284, 5302 } }, -- The Way of the Weaponsmith
    } },
    { need = 250, after = 9787, options = { -- Everlook, Winterspring: only a Weaponsmith
      { key = "HAMMERSMITH", spell = 17040, q = { 5305 } }, -- Sweet Serenity
      { key = "AXESMITH", spell = 17041, q = { 5306 } }, -- Snakestone of the Shadow Huntress
      { key = "SWORDSMITH", spell = 17039, q = { 5307 } }, -- Corruption
    } },
  },
  [165] = {
    { need = 225, options = {
      { key = "DRAGONSCALE", spell = 10656, q = { 5141, 5145 } },
      { key = "ELEMENTAL", spell = 10658, q = { 5144, 5146 } },
      { key = "TRIBAL", spell = 10660, q = { 5143, 5148 } },
    } },
  },
  [202] = {
    { need = 200, options = {
      { key = "GNOMISH", spell = 20219, q = { 3630, 3632, 3634, 3635, 3637 }, after = { 3640, 3642 } },
      { key = "GOBLIN", spell = 20222, q = { 3526, 3629, 3633, 4181 }, after = { 3638 } },
    } },
  },
}
-- Forever's own profession gear (wowf 1.60.1.70753 ItemSparse, by name; their skill spells, "Mining 02".."Mining 04",
-- "Master Forager", have no item in the client tables): line -> { item }. Shown only when the game's tooltip names
-- the profession.
local FOREVER_ITEMS = {
  [186] = { 270007, 270012, 270013, 281304 }, -- Worn Miner's Waistcord, Miner's Workgloves, Miner's Workboots, Prospector's Signet
  [356] = { 244229, 259846, 276203, 276272 }, -- Angler's Mantle, Wide-Brimmed Fishing Hat, Primitive Fishing Pole, Master Angler's Fishing Hat
  [393] = { 269716 }, -- Keen Skinning Knife
}
local profItems = {} -- line -> { { item, bonus | 0, kind, slot, level, quality, name | nil } }
do
  local data = assert(dofile(here .. "cmangos/profession_items.lua"))
  for _, r in ipairs(data.items) do
    local item, line, bonus, kind, slot, level, quality, name = r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8]
    profItems[line] = profItems[line] or {}
    table.insert(profItems[line], { item, bonus, kind, slot, level, quality, kind == "enchant" and name or nil })
    if kind ~= "enchant" then itemLine[item] = itemLine[item] or 0 end
  end
  for line, ids in pairs(FOREVER_ITEMS) do
    profItems[line] = profItems[line] or {}
    for _, id in ipairs(ids) do table.insert(profItems[line], { id, 0, "equip", 0, 0, 2, nil, forever = true }) end
  end
end

local rankItemNames = {}
for _, steps in pairs(RANKS) do
  for _, step in ipairs(steps) do
    if step.item then
      itemLine[step.item] = itemLine[step.item] or 0
      local it = db.Item(step.item)
      rankItemNames[step.item] = it and it.name
    end
  end
end

local items, sourced, worldDrops = {}, 0, 0
local itemIds = {}
for id in pairs(itemLine) do itemIds[#itemIds + 1] = id end
table.sort(itemIds)
for _, id in ipairs(itemIds) do
  local it = db.Item(id)
  if it then
    local e = {}
    local v = kept(it.vendors, useNpc)
    if #v > 0 then e.v = v end
    local drops = it.npcDrops or {}
    if #drops > DROP_LIST then
      e.w = #drops
      worldDrops = worldDrops + 1
    else
      local d = kept(drops, useNpc)
      if #d > 0 then e.d = d end
    end
    local o = kept(it.objectDrops, useObject)
    if #o > 0 then e.o = o end
    local q = kept(it.questRewards, useQuest)
    if #q > 0 then e.q = q end
    if next(e) then
      items[id] = e
      sourced = sourced + 1
    end
  end
end

-- Profession trainers: by their title ("Tailoring Trainer", "Master Tailor"...), with a place.
local TRAINER_WORDS = {
  [171] = { "Alchemy", "Alchemist" }, [164] = { "Blacksmith" }, [333] = { "Enchant" }, [202] = { "Engineer" },
  [182] = { "Herbalis" }, [165] = { "Leatherwork" }, [186] = { "Mining", "Miner" }, [393] = { "Skinn" },
  [197] = { "Tailor" }, [185] = { "Cook", "Chef" }, [129] = { "First Aid", "Physician" }, [356] = { "Fishing", "Fisherman" },
}
local trainers = {}
for _, id in ipairs(db.NpcIds()) do
  local n = db.Npc(id)
  if n and n.subName and db.HasFlag(n.flags, "TRAINER") then
    for line, words in pairs(TRAINER_WORDS) do
      for _, w in ipairs(words) do
        if n.subName:find(w, 1, true) and (n.subName:find("Trainer") or n.subName:find("^Master") or n.subName:find("^Grand Master")
          or n.subName:find("^Journeyman") or n.subName:find("^Expert") or n.subName:find("^Artisan")) then
          if useNpc(id) then
            trainers[line] = trainers[line] or {}
            trainers[line][#trainers[line] + 1] = id
          end
          break
        end
      end
    end
  end
end

-- The trainers who teach a trainer recipe (Generated.lua's trainers, from CMaNGOS) and an Expert or Artisan rank
-- (RankTrainers.lua): with a place and a faction, so a character is shown only its own side's (user report 2026-11-21).
local placedTrainers, unplaced = 0, {}
local function placeTrainer(id)
  if useNpc(id) then placedTrainers = placedTrainers + 1 else unplaced[#unplaced + 1] = id end
end
for _, lists in pairs(recipes.trainers or {}) do
  for _, npcList in ipairs(lists) do
    for _, id in ipairs(npcList) do placeTrainer(id) end
  end
end
assert(loadfile(root .. "CraftBuddy/Data/Recipes/RankTrainers.lua"))("CraftBuddy", ns)
for _, steps in pairs(ns.Data.RankTrainers or {}) do
  for _, step in ipairs(steps) do
    for _, id in ipairs(step.t or {}) do placeTrainer(id) end
  end
end

local ranks = {}
for line, steps in pairs(RANKS) do
  ranks[line] = {}
  for _, step in ipairs(steps) do
    local e = { max = step.max, need = step.need }
    if step.item then
      assert(items[step.item], "no source for rank item " .. step.item)
      e.item, e.name = step.item, assert(rankItemNames[step.item], "no name for rank item " .. step.item)
    else
      e.q = kept(step.q, useQuest)
      assert(#e.q > 0, "no quest giver for the rank of line " .. line)
    end
    ranks[line][#ranks[line] + 1] = e
  end
end

-- The races a quest allows, as a faction: "A", "H" or "AH" (requiredRaces: a race mask, 0 or nil for all; the
-- Human bit stands for the Alliance, the Orc bit for the Horde).
local function questSide(q)
  local races = tonumber(q.requiredRaces) or 0
  if races == 0 then return "AH" end
  local a, h = races % 2 == 1, math.floor(races / 2) % 2 == 1
  return (a and h) and "AH" or (a and "A") or (h and "H") or "AH"
end
local specs = {}
for line, groups in pairs(SPECS) do
  specs[line] = {}
  for _, g in ipairs(groups) do
    local e = { need = g.need, after = g.after, level = 0, options = {} }
    for _, o in ipairs(g.options) do
      local opt = { key = o.key, spell = o.spell }
      for _, field in ipairs({ "q", "after" }) do
        if o[field] then
          local list = {}
          for _, id in ipairs(o[field]) do
            local q = assert(db.Quest(id), "no quest " .. id .. " for the specialization " .. o.key)
            assert(useQuest(id), "no giver for quest " .. id .. " (" .. o.key .. ")")
            list[#list + 1] = { id, questSide(q) }
            e.level = math.max(e.level, tonumber(q.requiredLevel) or 0)
          end
          opt[field] = list
        end
      end
      e.options[#e.options + 1] = opt
    end
    specs[line][#specs[line] + 1] = e
  end
end

-- Write --------------------------------------------------------------------------------------------------------
local function str(s) return string.format("%q", s or ""):gsub("\\\n", "\\n") end
local function list(t) return "{" .. table.concat(t, ",") .. "}" end
local function sortedKeys(t)
  local keys = {}
  for k, v in pairs(t) do if v then keys[#keys + 1] = k end end
  table.sort(keys)
  return keys
end

local out = {}
local function w(s) out[#out + 1] = s end
w("-- Generated by tools/build-data/build-recipe-sources.lua. Do not edit by hand.")
w(("-- %s: %d recipe items with a source (%d world drops), %d creatures, %d objects, %d quests."):format(db.source,
  sourced, worldDrops, #sortedKeys(npcs), #sortedKeys(objects), #sortedKeys(quests)))
w("-- items[recipe item] = { v = vendors, d = droppers, w = world drop (how many drop it), o = objects, q = quests }")
w("-- npcs[id] = { name, uiMapID, x, y, faction (\"A\" | \"H\" | \"AH\" | nil: hostile), dungeon }")
w("-- objects[id] = { name, uiMapID, x, y, dungeon } · quests[id] = { name, giver npc } · trainers[skill line] = { npc }")
w("-- ranks[skill line] = { { max = the rank's cap, need = skill to learn it, item = book, name | q = quests } }")
w("-- specs[skill line] = { { need = skill, level, after = spell | nil, options = { { key, spell, q = { { quest, side } },")
w("--   after = { { quest, side } } | nil } } } } (side: the races the quest allows, \"A\" | \"H\" | \"AH\")")
w("-- profItems[skill line] = { { item (an enchantment's spell), bonus (0: read in game), kind (\"equip\" | \"use\" |")
w("--   \"enchant\"), InventoryType, required level, quality, enchantment's name, Forever's own (no source) } }")
w("local _, ns = ...")
w("ns.Data = ns.Data or {}")
w("")
w("function ns.Data.LoadRecipeSources()")
w("return {")
w(("meta = { items = %d, source = %s },"):format(sourced, str(db.source)))
w("items = {")
for _, id in ipairs(sortedKeys(items)) do
  local e = items[id]
  local parts = {}
  if e.v then parts[#parts + 1] = "v=" .. list(e.v) end
  if e.d then parts[#parts + 1] = "d=" .. list(e.d) end
  if e.w then parts[#parts + 1] = "w=" .. e.w end
  if e.o then parts[#parts + 1] = "o=" .. list(e.o) end
  if e.q then parts[#parts + 1] = "q=" .. list(e.q) end
  w(("[%d]={%s},"):format(id, table.concat(parts, ",")))
end
w("},")
w("npcs = {")
for _, id in ipairs(sortedKeys(npcs)) do
  local n = npcs[id]
  w(("[%d]={%s,%d,%s,%s,%s%s},"):format(id, str(n[1]), n[2], n[3], n[4], n[5] and str(n[5]) or "nil",
    n[6] and ("," .. str(n[6])) or ""))
end
w("},")
w("objects = {")
for _, id in ipairs(sortedKeys(objects)) do
  local o = objects[id]
  w(("[%d]={%s,%d,%s,%s%s},"):format(id, str(o[1]), o[2], o[3], o[4], o[5] and ("," .. str(o[5])) or ""))
end
w("},")
w("quests = {")
for _, id in ipairs(sortedKeys(quests)) do
  local q = quests[id]
  w(("[%d]={%s,%d},"):format(id, str(q[1]), q[2]))
end
w("},")
w("profItems = {")
for _, line in ipairs(sortedKeys(profItems)) do
  local parts = {}
  for _, e in ipairs(profItems[line]) do
    parts[#parts + 1] = ("{%d,%d,%s,%d,%d,%d%s%s}"):format(e[1], e[2], str(e[3]), e[4], e[5], e[6],
      e[7] and ("," .. str(e[7])) or (e.forever and ",nil" or ""), e.forever and ",true" or "")
  end
  w(("[%d]={%s},"):format(line, table.concat(parts, ",")))
end
w("},")
w("ranks = {")
for _, line in ipairs(sortedKeys(ranks)) do
  local parts = {}
  for _, e in ipairs(ranks[line]) do
    parts[#parts + 1] = ("{max=%d,need=%d,%s}"):format(e.max, e.need,
      e.item and ("item=%d,name=%s"):format(e.item, str(e.name)) or ("q=" .. list(e.q)))
  end
  w(("[%d]={%s},"):format(line, table.concat(parts, ",")))
end
w("},")
w("specs = {")
local function sideList(list)
  local parts = {}
  for _, q in ipairs(list) do parts[#parts + 1] = ("{%d,%s}"):format(q[1], str(q[2])) end
  return "{" .. table.concat(parts, ",") .. "}"
end
for _, line in ipairs(sortedKeys(specs)) do
  local groups = {}
  for _, g in ipairs(specs[line]) do
    local opts = {}
    for _, o in ipairs(g.options) do
      opts[#opts + 1] = ("{key=%s,spell=%d,q=%s%s}"):format(str(o.key), o.spell, sideList(o.q),
        o.after and (",after=" .. sideList(o.after)) or "")
    end
    groups[#groups + 1] = ("{need=%d,level=%d,%soptions={%s}}"):format(g.need, g.level,
      g.after and ("after=%d,"):format(g.after) or "", table.concat(opts, ","))
  end
  w(("[%d]={%s},"):format(line, table.concat(groups, ",")))
end
w("},")
w("trainers = {")
for _, line in ipairs(sortedKeys(trainers)) do
  table.sort(trainers[line])
  w(("[%d]=%s,"):format(line, list(trainers[line])))
end
w("},")
w("}")
w("end")
local text = table.concat(out, "\n") .. "\n"

local ok = sourced >= MIN_SOURCED and #text <= MAX_BYTES
print(("recipe items %d sourced (%d world drops), %d bytes"):format(sourced, worldDrops, #text))
table.sort(unplaced)
print(("trainers of recipes and ranks: %d placed, not in QuestieDB or not spawned: %s"):format(placedTrainers,
  #unplaced > 0 and table.concat(unplaced, ", ") or "none"))
if not ok and not opts.force then
  io.stderr:write(("checks failed: sourced %d (min %d), %d bytes (max %d); not written\n"):format(sourced, MIN_SOURCED,
    #text, MAX_BYTES))
  os.exit(1)
end
local fh = assert(io.open(opts.out, "wb"))
fh:write(text)
fh:close()
print("wrote " .. opts.out)
