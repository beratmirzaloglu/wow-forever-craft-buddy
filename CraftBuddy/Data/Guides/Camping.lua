-- Camping (docs/26 §12.1, user request 2026-11-17: "a camping guide"; "how do I learn this?"): Forever's camps.
-- Cooking makes the campfire kits; every profession makes camp objects that stand beside the fire and give the camp a
-- buff. Taken from the Forever client's tables (Data/Recipes: the made item and the skill its recipe turns yellow at,
-- which is when it can be made); tests/camping_spec.lua checks every row against them. Names and buffs come from the
-- client (the item and its tooltip), never from here.
--   kits    = { { spell, item, skill (Cooking), slots (camp objects the fire holds), blueprint?, by? } }
--   objects = { [profession key] = { { spell, item, skill, blueprint?, by? }, ... } }
--
-- How each is learned: the first kit comes with Cooking; the first camp object of each profession (skill 20) from its
-- trainer (the client's TeachSpells); every other one from a blueprint, an item ("Blueprint: Anvil", the client's
-- ItemSparse) whose use teaches the recipe (ItemEffect trigger 6 -> the recipe spell, client build 1.60.1.70753).
-- Who drops a blueprint: QuestieDB's Forever item traces (npcDrops, QuestieDB e1652ce, 2026-11-16): the creature,
-- the area it is in (an AreaTable ID: the client names it) and, for a dungeon, its entrance as Data/Recipes/Sources
-- gives it (uiMapID, x, y). Eight blueprints have no known source yet. The creature's name is the game's English one
-- (the client cannot name a creature by its ID).
local ADDON_NAME, ns = ...

-- dungeon entrances, as Data/Recipes/Sources.lua has them (tests/camping_spec.lua)
local DEADMINES = { 1436, 42.5, 71.7 }
local SHADOWFANG = { 1421, 44.8, 67.8 }
local RAZORFEN_KRAUL = { 1413, 42.9, 90.2 }
local SCARLET_MONASTERY = { 1420, 82.6, 33.8 }
local BLACKROCK = { 1427, 34.8, 85.3 } -- Blackrock Spire and Blackrock Depths
local SUNKEN_TEMPLE = { 1435, 69.9, 53.5 }
local WAILING_CAVERNS = { 1413, 46, 36.5 }
local BLACKFATHOM = { 1440, 14.5, 14.2 }

ns.Data.Guides = ns.Data.Guides or {}
ns.Data.Guides.Camping = {
  wood = 4470, -- Simple Wood, sold by trade goods vendors: the first kit takes one
  kits = {
    { spell = 1229737, item = 279981, skill = 1, slots = 3 }, -- with Cooking itself
    { spell = 1283400, item = 279961, skill = 95, slots = 5, blueprint = 273087,
      by = { { npc = 3673, name = "Lord Serpentis", area = 718, at = WAILING_CAVERNS } } },
    { spell = 1291341, item = 279974, skill = 205, slots = 10, blueprint = 273101,
      by = { { npc = 258966, name = "Slavecrusher Grox" } } },
  },
  objects = {
    ALCHEMY = {
      { spell = 1230564, item = 279956, skill = 20 },
      { spell = 1263005, item = 279970, skill = 140, blueprint = 273085,
        by = { { npc = 250657, name = "Rath'mael", area = 16611 } } }, -- Ruins of Lordaeron
      { spell = 1263078, item = 279990, skill = 300, blueprint = 273112 },
    },
    BLACKSMITHING = {
      { spell = 1230171, item = 279944, skill = 20 },
      { spell = 1263041, item = 279988, skill = 140, blueprint = 273086,
        by = { { npc = 1763, name = "Gilnid", area = 1581, at = DEADMINES } } },
      { spell = 1263073, item = 279955, skill = 300, blueprint = 273113 },
    },
    COOKING = {
      { spell = 1262978, item = 279957, skill = 145, blueprint = 273102,
        by = { { npc = 645, name = "Cookie", area = 1581, at = DEADMINES } } },
      { spell = 1263067, item = 279982, skill = 300, blueprint = 273115,
        by = { { npc = 9736, name = "Quartermaster Zigris", area = 1583, at = BLACKROCK } } },
    },
    ENCHANTING = {
      { spell = 1230643, item = 279976, skill = 20 },
      { spell = 1263056, item = 279985, skill = 140, blueprint = 273103,
        by = { { npc = 4421, name = "Charlga Razorflank", area = 491, at = RAZORFEN_KRAUL },
          { npc = 246020, name = "Shade of the Archmage", area = 36 }, -- Alterac Mountains
          { npc = 250657, name = "Rath'mael", area = 16611 } } },
      { spell = 1263082, item = 279987, skill = 300, blueprint = 273116 },
    },
    ENGINEERING = {
      { spell = 1230656, item = 279950, skill = 20 },
      { spell = 1263034, item = 279949, skill = 140, blueprint = 273092,
        by = { { npc = 643, name = "Sneed", area = 1581, at = DEADMINES } } },
      { spell = 1263083, item = 279989, skill = 300, blueprint = 273117 },
    },
    FIRST_AID = {
      { spell = 1230117, item = 279968, skill = 20 },
      { spell = 1262996, item = 279940, skill = 140, blueprint = 273105,
        by = { { npc = 4278, name = "Commander Springvale", area = 209, at = SHADOWFANG } } },
      { spell = 1263001, item = 279951, skill = 300, blueprint = 273118 },
    },
    FISHING = {
      { spell = 1229745, item = 279967, skill = 20 },
      { spell = 1262990, item = 279965, skill = 140, blueprint = 273141,
        by = { { npc = 6243, name = "Gelihast", area = 719, at = BLACKFATHOM } } },
      { spell = 1262998, item = 279966, skill = 300, blueprint = 273119,
        by = { { npc = 5710, name = "Jammal'an the Prophet", area = 1477, at = SUNKEN_TEMPLE } } },
    },
    HERBALISM = {
      { spell = 1229705, item = 279962, skill = 20 },
      { spell = 1262980, item = 279964, skill = 140, blueprint = 273106,
        by = { { npc = 260325, name = "Shadetooth", area = 16732 } } }, -- Excavation Site: Wetlands
      { spell = 1263070, item = 279947, skill = 300, blueprint = 273120 },
    },
    LEATHERWORKING = {
      { spell = 1229432, item = 279978, skill = 20 },
      { spell = 1263031, item = 279941, skill = 140, blueprint = 273096,
        by = { { npc = 3886, name = "Razorclaw the Butcher", area = 209, at = SHADOWFANG } } },
      { spell = 1263079, item = 279945, skill = 300, blueprint = 273121 },
    },
    MINING = {
      { spell = 1230161, item = 279960, skill = 20 },
      { spell = 1262975, item = 279948, skill = 140, blueprint = 273097,
        by = { { npc = 260326, name = "Relic Guardian" } } },
      { spell = 1263071, item = 279952, skill = 300, blueprint = 273122,
        by = { { npc = 9156, name = "Ambassador Flamelash", area = 1585, at = BLACKROCK } } },
    },
    SKINNING = {
      { spell = 1229517, item = 279979, skill = 20 },
      { spell = 1262985, item = 279969, skill = 140, blueprint = 273098,
        by = { { npc = 3671, name = "Lady Anacondra", area = 718, at = WAILING_CAVERNS } } },
      { spell = 1262982, item = 279938, skill = 300, blueprint = 273109,
        by = { { npc = 3974, name = "Houndmaster Loksey", area = 796, at = SCARLET_MONASTERY } } },
    },
    -- two at 20: the client has two banners
    TAILORING = {
      { spell = 1229504, item = 279972, skill = 20 },
      { spell = 1263425, item = 279973, skill = 20 },
      { spell = 1263032, item = 279943, skill = 140, blueprint = 273099,
        by = { { npc = 246017, name = "Unstable Sentinel" } } },
      { spell = 1263080, item = 279959, skill = 300, blueprint = 273124 },
    },
  },
}
