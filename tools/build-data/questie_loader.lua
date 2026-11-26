-- Reads NPC, item and quest data from an installed QuestieDB addon in "baked" mode: entity rows are
-- base64 + CBOR values in the TOC metadata (`## X-Npc-<id>-S: ...`), static corrections already
-- folded in (docs/03-DATA.md §5, ADR-016).
--
-- QuestieDB's own Lua files supply the layout: src/meta/*Meta.lua (field indices),
-- src/config.lua (flavor -> rules), src/corrections/enum/expansions.lua (npcFlags values) and
-- support/<flavor>/Zones/*.lua (areaID -> uiMapID, dungeons). They run in a sandbox with only
-- the stubs they need; nothing is hardcoded here.
--
--   local db = Loader.Load({ dir = "<AddOns>/QuestieDB", flavor = "Forever", here = "tools/build-data/" })

local decode = dofile((... or "tools/build-data/") .. "decode.lua")

local Loader = {}

local function readFile(path)
  local fh = assert(io.open(path, "rb"), "cannot open " .. path)
  local text = fh:read("*a")
  fh:close()
  return text
end

-- Runs a QuestieDB file with a minimal environment and returns its result and environment.
local function runSandboxed(path, globals, ...)
  local chunk = assert(loadfile(path))
  local env = {
    pairs = pairs, ipairs = ipairs, next = next, type = type, select = select,
    tonumber = tonumber, tostring = tostring, setmetatable = setmetatable, getmetatable = getmetatable,
    rawget = rawget, rawset = rawset, error = error, assert = assert, unpack = unpack, pcall = pcall,
    string = string, table = table, math = math,
  }
  for k, v in pairs(globals or {}) do env[k] = v end
  setfenv(chunk, env)
  return chunk(...), env
end

-- Evaluates a `[[return { ... }]]` data string in an empty sandbox.
local function evalData(text)
  local chunk = assert(loadstring(text))
  setfenv(chunk, {})
  return chunk()
end

-- QuestieLoader stand-in: ImportModule returns one table per name, each with a `private` table.
local function newQuestieLoader()
  local modules = {}
  local loader = {}
  function loader:ImportModule(name)
    modules[name] = modules[name] or { private = {} }
    return modules[name]
  end
  loader.CreateModule = loader.ImportModule
  return loader, modules
end

-- Faction of a stored friendlyToFaction value: "A" | "H" | "AH" | nil (hostile to both).
-- Mirrors src/meta/normalize.lua (strings) and its numeric reader (0 A, 1 H, 2 AH, 3 nil).
function Loader.NormalizeFaction(value)
  if value == nil or value == "" or value == 3 then return nil end
  if value == "A" or value == 0 then return "A" end
  if value == "H" or value == 1 then return "H" end
  return "AH"
end

-- QuestieDB's zone tables only (support/<flavor>/Zones/*.lua): areaID -> uiMapID through sub-zone parents, the
-- parent of a sub-zone and the dungeons' areas. Needs no baked TOC, so a plain QuestieDB checkout will do
-- (build-fishing.lua).
--   local zones = Loader.Zones("<AddOns>/QuestieDB/", "Forever")
--   zones.UiMapId(areaId) -> uiMapID or nil      zones.Parent(areaId) -> areaID or nil      zones.dungeonAreas
--   zones.dungeons: the raw table of dungeons.lua (db.Dungeons)
function Loader.Zones(dir, flavorName)
  dir = dir:gsub("[/\\]$", "") .. "/"
  -- A flavor without its own zone files (Vanilla) uses the shared ones.
  local zoneDir = dir .. "support/" .. flavorName .. "/Zones/"
  local probe = io.open(zoneDir .. "dungeons.lua", "rb")
  if probe then probe:close() else zoneDir = dir .. "support/Zones/" end
  local questieLoader, modules = newQuestieLoader()
  local zoneGlobals = {
    QuestieLoader = questieLoader,
    UnitFactionGroup = function() return "Alliance" end,
  }
  modules.Expansions = { private = {}, Current = 0, Era = 0, Tbc = 1, Wotlk = 2, Cata = 3, MoP = 4 }
  runSandboxed(zoneDir .. "areaIdToUiMapId.lua", zoneGlobals)
  runSandboxed(zoneDir .. "subZoneToParentZone.lua", zoneGlobals)
  runSandboxed(zoneDir .. "dungeons.lua", zoneGlobals)
  local zone = modules.ZoneDB.private
  local areaToUi = evalData(zone.areaIdToUiMapId)
  local areaToUiOverride = zone.areaIdToUiMapIdOverride and evalData(zone.areaIdToUiMapIdOverride) or {}
  local subToParent = zone.subZoneToParentZone and evalData(zone.subZoneToParentZone) or {}
  if zone.subZoneToParentZoneOverride then
    for k, v in pairs(evalData(zone.subZoneToParentZoneOverride)) do subToParent[k] = v end
  end
  local dungeonAreas = {}
  for areaId, entry in pairs(zone.dungeons or {}) do
    dungeonAreas[areaId] = entry[1] or true
    for _, alt in ipairs(entry[2] or {}) do dungeonAreas[alt] = entry[1] or true end
  end

  local zones = { dungeonAreas = dungeonAreas, dungeons = zone.dungeons or {} }
  -- areaID -> uiMapID, through sub-zone parents. nil when unknown or suppressed (0).
  function zones.UiMapId(areaId)
    for _ = 1, 8 do
      local mapped = areaToUiOverride[areaId]
      if mapped == nil then mapped = areaToUi[areaId] end
      if mapped ~= nil then return mapped ~= 0 and mapped or nil end
      areaId = subToParent[areaId]
      if not areaId then return nil end
    end
    return nil
  end
  function zones.Parent(areaId) return subToParent[areaId] end
  return zones
end

-- QuestieDB's generated corrections, read as TEXT, never run: the files src/config.lua's correction manifest lists
-- under <flavor>/generated/ (the Forever delta base: Forever's new items, NPCs and their vendors, factions; user
-- report 2026-11-21: Recipe: Plain Ol' Paletusk, sold by Martha Wellsworth, was missing) and <flavor>/traces/ (what
-- players' clients saw: spawns, drops), in the manifest's order, each a module whose Load() returns one literal table
-- keyed `[<kind>Keys.<field>]`. Only that shape is accepted (numbers, strings, booleans, nested tables); anything else
-- stops the build. A later file's field replaces an earlier one's; two <field>_add lists are joined.
--   Loader.Traces(dir, "Forever") -> { Npc = { [id] = { field = value } }, Item = ..., Object = ..., Quest = ... }
-- Adds to a list the values it does not have yet (per sub-list for nested shapes).
local function addValues(list, values)
  for k, v in pairs(values) do
    if type(v) == "table" then
      list[k] = type(list[k]) == "table" and list[k] or {}
      addValues(list[k], v)
    elseif type(k) == "number" then
      local has = false
      for _, x in ipairs(list) do if x == v then has = true break end end
      if not has then list[#list + 1] = v end
    end
  end
end

-- symbols: { zoneIDs = { RIVERGLADES = 16591 }, raceIDs = ..., classIDs = ..., sortKeys = ... }: a value may name one
-- (`zoneIDs.RIVERGLADES`) or add several (`raceIDs.HUMAN + raceIDs.GNOME`), as the delta base writes them.
local function readLiteral(text, pos, file, symbols)
  local function fail(what) error(("%s: %s at byte %d"):format(file, what, pos)) end
  local function skip()
    while true do
      local s, e = text:find("^%s+", pos)
      if s then pos = e + 1 end
      s, e = text:find("^%-%-[^\n]*", pos)
      if not s then return end
      pos = e + 1
    end
  end
  local value
  local function str()
    local q = text:sub(pos, pos)
    local buf, i = {}, pos + 1
    while true do
      local c = text:sub(i, i)
      if c == "" or c == "\n" then fail("unfinished string") end
      if c == q then break end
      if c == "\\" then
        local d = text:sub(i + 1, i + 1)
        local digits = text:match("^%d%d?%d?", i + 1)
        if digits then
          buf[#buf + 1] = string.char(tonumber(digits)); i = i + 1 + #digits
        else
          buf[#buf + 1] = ({ n = "\n", t = "\t", ["\\"] = "\\", ['"'] = '"', ["'"] = "'" })[d] or fail("escape \\" .. d)
          i = i + 2
        end
      else
        buf[#buf + 1] = c; i = i + 1
      end
    end
    pos = i + 1
    return table.concat(buf)
  end
  function value()
    skip()
    local c = text:sub(pos, pos)
    if c == "{" then
      pos = pos + 1
      local t, n = {}, 0
      while true do
        skip()
        if text:sub(pos, pos) == "}" then pos = pos + 1 return t end
        local key
        if text:sub(pos, pos) == "[" then
          pos = pos + 1
          skip()
          local field, e = text:match("^%a%w*Keys%.([%a_][%w_]*)()", pos)
          if field then key, pos = field, e else key = value() end
          skip()
          if text:sub(pos, pos) ~= "]" then fail("] expected") end
          pos = pos + 1
          skip()
          if text:sub(pos, pos) ~= "=" then fail("= expected") end
          pos = pos + 1
          t[key] = value()
        else
          n = n + 1
          t[n] = value()
        end
        skip()
        local sep = text:sub(pos, pos)
        if sep == "," or sep == ";" then pos = pos + 1 elseif sep ~= "}" then fail(", or } expected") end
      end
    elseif c == '"' or c == "'" then
      return str()
    end
    local num, e = text:match("^(%-?%d+%.?%d*)()", pos)
    if num then pos = e return tonumber(num) end
    local set, name, after = text:match("^(%l%a*)%.(%u[%u%d_]*)()", pos)
    if set then
      local function symbol(s, n)
        local v = symbols and symbols[s] and symbols[s][n]
        if type(v) ~= "number" then fail(("unknown %s.%s"):format(s, n)) end
        return v
      end
      local sum = symbol(set, name)
      pos = after
      while true do
        local s2, n2, e2 = text:match("^%s*%+%s*(%l%a*)%.(%u[%u%d_]*)()", pos)
        if not s2 then break end
        sum, pos = sum + symbol(s2, n2), e2
      end
      return sum
    end
    for word, v in pairs({ ["true"] = true, ["false"] = false }) do
      if text:sub(pos, pos + #word - 1) == word then pos = pos + #word return v end
    end
    if text:sub(pos, pos + 2) == "nil" then pos = pos + 3 return nil end -- a hole in a list: {nil, {npc}}
    fail("unexpected " .. text:sub(pos, pos + 10))
  end
  local v = value()
  return v, pos
end

function Loader.Traces(dir, flavorName, symbols)
  dir = dir:gsub("[/\\]$", "") .. "/"
  local out = {}
  local config = readFile(dir .. "src/config.lua")
  for line in config:gmatch("[^\n]+") do
    local owned, file = line:match("owned%s*=%s*'([^']+)'%s*,%s*file%s*=%s*'([^']+%.lua)'")
    local kind = line:match("datatype%s*=%s*'(%a+)'")
    local generated = file and (file:find("/traces/", 1, true) or file:find("/generated/", 1, true))
    if owned == flavorName and kind and generated and not line:match("^%s*%-%-") then
      local path = dir .. "src/corrections/" .. file
      local text = readFile(path)
      local start = text:match("function%s+[%w_]+:Load%s*%(%)%s*.-()return%s*{")
      if not start then error(path .. ": no `return {` in Load()") end
      local _, pos = text:find("^return%s*", start)
      local data = readLiteral(text, pos + 1, path, symbols)
      out[kind] = out[kind] or {}
      for id, fields in pairs(data) do
        local merged = out[kind][id] or {}
        for field, v in pairs(fields) do
          if field:match("_add$") and type(v) == "table" and type(merged[field]) == "table" then
            local joined = {}
            addValues(joined, merged[field])
            addValues(joined, v)
            merged[field] = joined
          else
            merged[field] = v
          end
        end
        out[kind][id] = merged
      end
    end
  end
  return out
end

-- Merges one kind's traces into its rows (keys: field -> index), as QuestieDB applies a correction: <field>_add adds
-- the values a list does not have yet (per sub-list for nested shapes), <field>_remove is ignored, any other known
-- field replaces. An id the rows lack becomes a new row. -> rows touched, rows added
function Loader.ApplyTraces(rows, keys, traces)
  local touched, added = 0, 0
  for id, fields in pairs(traces or {}) do
    local row = rows[id]
    if not row then
      row = {}
      rows[id] = row
      added = added + 1
    end
    touched = touched + 1
    -- what replaces first, then what adds (a delta base's vendors, a trace's vendors_add)
    for field, v in pairs(fields) do
      if not field:match("_add$") and not field:match("_remove$") and keys[field] then row[keys[field]] = v end
    end
    for field, v in pairs(fields) do
      local base = field:match("^(.+)_add$")
      if base and keys[base] and type(v) == "table" then
        row[keys[base]] = type(row[keys[base]]) == "table" and row[keys[base]] or {}
        addValues(row[keys[base]], v)
      end
    end
  end
  return touched, added
end

-- A QuestieDB checkout in source mode (no baked TOC): the raw entity rows of data/<Flavor>/<prefix><Kind>DB.lua,
-- read as data. Each file only assigns QuestieDB.<kind>Keys and QuestieDB.<kind>Data (a `[[return { ... }]]`
-- string): the file runs in the sandbox with a QuestieLoader stand-in, the string in an empty one. Static
-- corrections are NOT applied (they are code the generator runs), so this is for categories the corrections do
-- not touch (build-town.lua: auctioneers, pet trainers, mailboxes); NPC names, titles, flags, factions and
-- spawns come as QuestieDB stores them.
--   local db = Loader.Source({ dir = "<checkout>", flavor = "Forever" })
--   db.NpcIds() db.Npc(id) -> { id, name, subName, flags, faction, minLevel, maxLevel, rank }
--   db.NpcSpawns(id) -> { [areaId] = { {x, y} } }
--   db.ObjectIds() db.Object(id) -> { id, name, spawns }   db.HasFlag(flags, name)   db.UiMapId   db.dungeonAreas
--   db.Item(id), db.Quest(id), db.Dungeons() (below)
-- opts.traces: also merge QuestieDB's generated trace corrections (Loader.Traces): Forever's new NPCs, objects and
-- item drops (build-recipe-sources.lua: Forever's recipe items, e.g. the Camping blueprints).
function Loader.Source(opts)
  local dir = opts.dir:gsub("[/\\]$", "") .. "/"
  local flavorName = opts.flavor or "Forever"
  local config = runSandboxed(dir .. "src/config.lua")
  local flavor = assert(config.flavorByName[flavorName], "unknown QuestieDB flavor " .. flavorName)
  local lib = { Meta = {}, Enum = {} }
  runSandboxed(dir .. "src/corrections/enum/expansions.lua", nil, "QuestieDB", lib)
  local rules = flavor.rules or flavor.expansion
  local npcFlags = assert(lib.Enum.byExpansion[rules] and lib.Enum.byExpansion[rules].npcFlags,
    "no npcFlags for rules " .. tostring(rules))
  local prefix = flavor.dataPrefix or flavorName:lower()

  local function read(kind)
    local questieLoader, modules = newQuestieLoader()
    runSandboxed(dir .. "data/" .. flavorName .. "/" .. prefix .. kind .. "DB.lua", { QuestieLoader = questieLoader })
    local module = modules.QuestieDB
    local lower = kind:lower()
    local keys = assert(module[lower .. "Keys"], "no " .. lower .. "Keys in the " .. kind .. " data")
    local data = assert(module[lower .. "Data"], "no " .. lower .. "Data in the " .. kind .. " data")
    return keys, (type(data) == "string") and evalData(data) or data
  end
  local traces = {}
  if opts.traces then
    -- the delta base's symbols: zones and quest sort keys (src/corrections/enum/zones.lua, quests.lua), races and
    -- classes (the flavor's and its rules')
    local zones = { Enum = {} }
    runSandboxed(dir .. "src/corrections/enum/zones.lua", nil, "QuestieDB", zones)
    runSandboxed(dir .. "src/corrections/enum/quests.lua", nil, "QuestieDB", zones)
    local own, base = lib.Enum.byExpansion[flavor.expansion or flavorName] or {}, lib.Enum.byExpansion[rules] or {}
    local function merged(key)
      local t = {}
      for k, v in pairs(base[key] or {}) do t[k] = v end
      for k, v in pairs(own[key] or {}) do t[k] = v end
      return t
    end
    traces = Loader.Traces(dir, flavorName, { zoneIDs = zones.Enum.zoneIDs or {}, raceIDs = merged("raceKeys"),
      classIDs = merged("classKeys"), sortKeys = zones.Enum.sortKeys or {} })
  end
  local traced = {}
  local function readTraced(kind)
    local keys, rows = read(kind)
    local touched, added = Loader.ApplyTraces(rows, keys, traces[kind])
    traced[#traced + 1] = ("%s %d (%d new)"):format(kind, touched, added)
    return keys, rows
  end
  local NK, npcs = readTraced("Npc")
  local OK, objects = readTraced("Object")

  local version = "?"
  local toc = io.open(dir .. "QuestieDB.toc", "rb")
  if toc then
    version = toc:read("*a"):match("## Version:%s*([^\r\n]+)") or "?"
    toc:close()
  end
  local commit = "?"
  local git = io.popen('git -C "' .. dir .. '" rev-parse --short=7 HEAD 2>/dev/null')
  if git then
    commit = git:read("*l") or "?"
    git:close()
  end

  local zones = Loader.Zones(dir, flavorName)
  local db = {
    flavor = flavorName, rules = rules, npcFlags = npcFlags, dungeonAreas = zones.dungeonAreas,
    UiMapId = zones.UiMapId, ParentArea = zones.Parent,
    source = ("QuestieDB %s (%s, %s, source data%s)"):format(version, flavorName, commit,
      opts.traces and " + traces" or ""),
    traced = traced, -- what the traces touched: { "Npc 1196 (310 new)", ... }
  }
  local function ids(rows)
    local list = {}
    for id in pairs(rows) do list[#list + 1] = id end
    table.sort(list)
    return list
  end
  function db.NpcIds() return ids(npcs) end
  function db.Npc(id)
    local row = npcs[id]
    if not row then return nil end
    return { id = id, name = row[NK.name], subName = row[NK.subName], flags = row[NK.npcFlags] or 0,
      faction = Loader.NormalizeFaction(row[NK.friendlyToFaction]), zoneID = row[NK.zoneID],
      minLevel = row[NK.minLevel], maxLevel = row[NK.maxLevel], rank = row[NK.rank] }
  end
  function db.NpcSpawns(id) return npcs[id] and npcs[id][NK.spawns] or nil end
  function db.ObjectIds() return ids(objects) end
  function db.Object(id)
    local row = objects[id]
    if not row then return nil end
    return { id = id, name = row[OK.name], spawns = row[OK.spawns] }
  end
  function db.HasFlag(flags, name)
    local value = assert(npcFlags[name], "unknown npc flag " .. name)
    return math.floor((flags or 0) / value) % 2 == 1
  end
  -- Items and quests, read on first use (build-recipe-sources.lua): where an item comes from, who gives a quest.
  --   db.Item(id) -> { id, name, npcDrops, objectDrops, questRewards, vendors }
  --   db.Quest(id) -> { id, name, npcStarts, objectStarts, requiredLevel, requiredRaces (0 | nil: every race) }
  local IK, items, QK, quests
  function db.Item(id)
    if not items then IK, items = readTraced("Item") end
    local row = items[id]
    if not row then return nil end
    return { id = id, name = row[IK.name], npcDrops = row[IK.npcDrops], objectDrops = row[IK.objectDrops],
      questRewards = row[IK.questRewards], vendors = row[IK.vendors] }
  end
  function db.Quest(id)
    if not quests then QK, quests = readTraced("Quest") end
    local row = quests[id]
    if not row then return nil end
    local started = row[QK.startedBy] or {}
    return { id = id, name = row[QK.name], npcStarts = started[1], objectStarts = started[2],
      requiredLevel = row[QK.requiredLevel], requiredRaces = row[QK.requiredRaces] }
  end
  function db.Dungeons() return zones.dungeons end
  return db
end

function Loader.Load(opts)
  local dir = opts.dir:gsub("[/\\]$", "") .. "/"
  local flavorName = opts.flavor or "Forever"

  -- Metadata store: only the entity prefixes we read.
  local tocPath = dir .. "QuestieDB_" .. flavorName .. ".toc"
  local store, header = {}, {}
  for line in readFile(tocPath):gmatch("[^\r\n]+") do
    local key, value = line:match("^## ([%w%-_]+):%s*(.*)$")
    if key then
      if key:find("^X%-Npc%-") or key:find("^X%-Item%-") or key:find("^X%-Quest%-") or key:find("^X%-Object%-") then
        store[key] = value
      else
        header[key] = value
      end
    end
  end

  local function getStored(key)
    local value = store[key]
    if not value then return nil end
    local parts = value:match("^~(%d+)~$")
    if not parts then return value end
    local buffer = {}
    for i = 1, tonumber(parts) do
      buffer[i] = assert(store[key .. "-" .. i], "missing chunk " .. i .. " of " .. key)
    end
    return table.concat(buffer)
  end

  -- Layout and constants from QuestieDB itself.
  local lib = { Meta = {}, Enum = {} }
  local npcMeta = runSandboxed(dir .. "src/meta/npcMeta.lua", nil, "QuestieDB", lib)
  local itemMeta = runSandboxed(dir .. "src/meta/itemMeta.lua", nil, "QuestieDB", lib)
  local questMeta = runSandboxed(dir .. "src/meta/questMeta.lua", nil, "QuestieDB", lib)
  local objectMeta = runSandboxed(dir .. "src/meta/objectMeta.lua", nil, "QuestieDB", lib)
  local config = runSandboxed(dir .. "src/config.lua")
  local flavor = assert(config.flavorByName[flavorName], "unknown QuestieDB flavor " .. flavorName)
  runSandboxed(dir .. "src/corrections/enum/expansions.lua", nil, "QuestieDB", lib)
  local rules = flavor.rules or flavor.expansion
  local npcFlags = assert(lib.Enum.byExpansion[rules] and lib.Enum.byExpansion[rules].npcFlags,
    "no npcFlags for rules " .. tostring(rules))

  local zones = Loader.Zones(dir, flavorName)
  local dungeonAreas = zones.dungeonAreas

  local db = {
    flavor = flavorName, rules = rules, npcFlags = npcFlags, dungeonAreas = dungeonAreas,
    source = ("QuestieDB %s (%s, %s)"):format(header.Version or "?", flavorName,
      (header["X-BUILD-COMMIT"] or "?"):sub(1, 7)),
  }

  db.UiMapId = zones.UiMapId

  local function idsOf(prefix)
    local ids = {}
    local pattern = "^" .. prefix:gsub("%-", "%%-") .. "(%d+)%-S$"
    for key in pairs(store) do
      local id = key:match(pattern)
      if id then ids[#ids + 1] = tonumber(id) end
    end
    table.sort(ids)
    return ids
  end

  local function presence(row, fieldIndex)
    local bit = 2 ^ (fieldIndex - 1)
    return row and row.p and math.floor(row.p / bit) % 2 == 1
  end

  local function readTable(prefix, id, fieldIndex)
    local stored = getStored(prefix .. id .. "-" .. fieldIndex)
    return stored and decode.value(stored) or nil
  end

  local N, I, Q = npcMeta.keys, itemMeta.keys, questMeta.keys

  function db.NpcIds() return idsOf("X-Npc-") end

  -- { id, name, subName, flags, faction, zoneID, minLevel, maxLevel } or nil.
  function db.Npc(id)
    local stored = getStored("X-Npc-" .. id .. "-S")
    if not stored then return nil end
    local row = decode.value(stored)
    return {
      id = id, name = row[N.name], subName = row[N.subName], flags = row[N.npcFlags] or 0,
      faction = Loader.NormalizeFaction(row[N.friendlyToFaction]), zoneID = row[N.zoneID],
      minLevel = row[N.minLevel], maxLevel = row[N.maxLevel], rank = row[N.rank], hasSpawns = presence(row, N.spawns),
    }
  end

  -- { [areaId] = { { x, y, phase? }, ... } } or nil.
  function db.NpcSpawns(id)
    return readTable("X-Npc-", id, N.spawns)
  end

  function db.ItemName(itemId)
    local stored = getStored("X-Item-" .. itemId .. "-S")
    return stored and decode.value(stored)[I.name] or nil
  end

  -- npcID -> true for every NPC that sells one of the given items. (Item class/subclass cannot
  -- be used: this Classic-based data stores food as consumable 0/0, like potions.)
  function db.VendorsOfItems(itemIds)
    local vendors = {}
    for _, itemId in ipairs(itemIds) do
      for _, npcId in ipairs(readTable("X-Item-", itemId, I.vendors) or {}) do vendors[npcId] = true end
    end
    return vendors
  end

  -- NPC IDs that drop an item (quest items included), or {}.
  function db.ItemNpcDrops(itemId)
    return readTable("X-Item-", itemId, I.npcDrops) or {}
  end

  function db.QuestIds() return idsOf("X-Quest-") end

  -- A quest's objectives: { creature, object, item, reputation, killCredits, spell } where
  --   creature    = { { npcId, text?, icon }, ... }
  --   item        = { { itemId, text?, icon }, ... }
  --   killCredits = { { { npcId, ... }, baseNpcId, baseText?, icon }, ... }
  -- or nil for a quest without any (a delivery, a talk-to).
  function db.QuestObjectives(id)
    return readTable("X-Quest-", id, Q.objectives)
  end

  function db.QuestName(id)
    local stored = getStored("X-Quest-" .. id .. "-S")
    return stored and decode.value(stored)[Q.name] or nil
  end

  -- Named fields of one entity: { [fieldName] = value } with only the asked fields, or nil when the
  -- entity does not exist. kind: "Npc" | "Item" | "Quest" | "Object". Scalars come from the -S row,
  -- tables from their own key.
  local metas = { Npc = npcMeta, Item = itemMeta, Quest = questMeta, Object = objectMeta }
  function db.Fields(kind, id, names)
    local meta = assert(metas[kind], "unknown kind " .. tostring(kind))
    local prefix = "X-" .. kind .. "-"
    local stored = getStored(prefix .. id .. "-S")
    if not stored then return nil end
    local row = decode.value(stored)
    local out = {}
    for _, name in ipairs(names) do
      local index = assert(meta.keys[name], kind .. " has no field " .. name)
      if meta.types[index] == "table" then
        out[name] = presence(row, index) and readTable(prefix, id, index) or nil
      else
        out[name] = row[index]
      end
    end
    return out
  end

  -- The zone a sub-zone belongs to (Grim Guzzler -> Blackrock Depths), or nil.
  db.ParentArea = zones.Parent

  function db.ItemIds() return idsOf("X-Item-") end
  function db.ObjectIds() return idsOf("X-Object-") end

  -- The raw dungeon table of support/<flavor>/Zones/dungeons.lua:
  -- { [areaID] = { name, { altAreaID, ... } | nil, parentAreaID, { { areaID, x, y }, ... } } }
  function db.Dungeons() return zones.dungeons end

  function db.HasFlag(flags, name)
    local value = assert(npcFlags[name], "unknown npc flag " .. name)
    return math.floor(flags / value) % 2 == 1
  end

  return db
end

return Loader
