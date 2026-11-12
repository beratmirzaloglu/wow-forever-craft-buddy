-- Gathering guides (docs/26 §10.2, §12.1): where to gather at each skill, for Mining, Herbalism and Skinning. Hand
-- kept from the classic world's levels (CraftBuddy's own choice of places); Forever's own zones are added once seen
-- in game. Zones are uiMapIDs: their names come from the client.
--   { from, to, items = { itemID, ... } (what you gather there), zones = { A = { uiMapID, ... }, H = { ... } } }
local ADDON_NAME, ns = ...

local Z = {
  ELWYNN = 1429, DUN_MOROGH = 1426, TELDRASSIL = 1438, DUROTAR = 1411, MULGORE = 1412, TIRISFAL = 1420,
  WESTFALL = 1436, LOCH_MODAN = 1432, DARKSHORE = 1439, BARRENS = 1413, SILVERPINE = 1421, REDRIDGE = 1433,
  WETLANDS = 1437, ASHENVALE = 1440, HILLSBRAD = 1424, STONETALON = 1442, DUSKWOOD = 1431, NEEDLES = 1441,
  ARATHI = 1417, DESOLACE = 1443, STRANGLETHORN = 1434, DUSTWALLOW = 1445, BADLANDS = 1418, SORROWS = 1435,
  TANARIS = 1446, FERALAS = 1444, HINTERLANDS = 1425, SEARING = 1427, AZSHARA = 1447, UNGORO = 1449, FELWOOD = 1448,
  BURNING = 1428, WPL = 1422, EPL = 1423, WINTERSPRING = 1452, SILITHUS = 1451,
}

ns.Data.Guides = ns.Data.Guides or {}
ns.Data.Guides.Gathering = {
  MINING = {
    { from = 1, to = 65, items = { 2770 }, zones = { A = { Z.ELWYNN, Z.DUN_MOROGH, Z.WESTFALL, Z.DARKSHORE }, H = { Z.DUROTAR, Z.MULGORE, Z.TIRISFAL, Z.BARRENS } } },
    { from = 65, to = 125, items = { 2771, 2775 }, zones = { A = { Z.REDRIDGE, Z.WETLANDS, Z.DUSKWOOD, Z.ASHENVALE }, H = { Z.BARRENS, Z.HILLSBRAD, Z.STONETALON, Z.ASHENVALE } } },
    { from = 125, to = 175, items = { 2772, 2776 }, zones = { A = { Z.ARATHI, Z.DESOLACE, Z.STRANGLETHORN, Z.NEEDLES }, H = { Z.ARATHI, Z.DESOLACE, Z.STRANGLETHORN, Z.NEEDLES } } },
    { from = 175, to = 245, items = { 3858, 7911 }, zones = { A = { Z.BADLANDS, Z.TANARIS, Z.SEARING, Z.HINTERLANDS }, H = { Z.BADLANDS, Z.TANARIS, Z.SEARING, Z.HINTERLANDS } } },
    { from = 245, to = 300, items = { 10620 }, zones = { A = { Z.UNGORO, Z.BURNING, Z.WINTERSPRING, Z.EPL }, H = { Z.UNGORO, Z.BURNING, Z.WINTERSPRING, Z.EPL } } },
  },
  HERBALISM = {
    { from = 1, to = 50, items = { 2447, 765, 2449 }, zones = { A = { Z.ELWYNN, Z.DUN_MOROGH, Z.TELDRASSIL }, H = { Z.DUROTAR, Z.MULGORE, Z.TIRISFAL } } },
    { from = 50, to = 100, items = { 785, 2450, 2453 }, zones = { A = { Z.WESTFALL, Z.DARKSHORE, Z.REDRIDGE, Z.LOCH_MODAN }, H = { Z.BARRENS, Z.SILVERPINE } } },
    { from = 100, to = 150, items = { 3355, 3356, 3357 }, zones = { A = { Z.WETLANDS, Z.ASHENVALE, Z.ARATHI }, H = { Z.HILLSBRAD, Z.STONETALON, Z.ASHENVALE } } },
    { from = 150, to = 205, items = { 3818, 3821, 3358 }, zones = { A = { Z.STRANGLETHORN, Z.SORROWS, Z.DUSTWALLOW, Z.ARATHI }, H = { Z.STRANGLETHORN, Z.SORROWS, Z.DUSTWALLOW, Z.ARATHI } } },
    { from = 205, to = 230, items = { 4625, 8838 }, zones = { A = { Z.TANARIS, Z.SEARING, Z.BADLANDS, Z.FERALAS }, H = { Z.TANARIS, Z.SEARING, Z.BADLANDS, Z.FERALAS } } },
    { from = 230, to = 270, items = { 8831, 8846, 8838 }, zones = { A = { Z.FERALAS, Z.HINTERLANDS, Z.AZSHARA, Z.FELWOOD }, H = { Z.FERALAS, Z.HINTERLANDS, Z.AZSHARA, Z.FELWOOD } } },
    { from = 270, to = 300, items = { 13464, 13463, 13465 }, zones = { A = { Z.UNGORO, Z.FELWOOD, Z.WINTERSPRING, Z.WPL }, H = { Z.UNGORO, Z.FELWOOD, Z.WINTERSPRING, Z.WPL } } },
  },
  SKINNING = {
    { from = 1, to = 75, items = { 2318, 783 }, zones = { A = { Z.ELWYNN, Z.DUN_MOROGH, Z.WESTFALL, Z.DARKSHORE }, H = { Z.DUROTAR, Z.MULGORE, Z.BARRENS } } },
    { from = 75, to = 150, items = { 2319, 4232 }, zones = { A = { Z.WETLANDS, Z.REDRIDGE, Z.ASHENVALE }, H = { Z.BARRENS, Z.HILLSBRAD, Z.STONETALON } } },
    { from = 150, to = 225, items = { 4234, 4235 }, zones = { A = { Z.STRANGLETHORN, Z.ARATHI, Z.BADLANDS, Z.DUSTWALLOW }, H = { Z.STRANGLETHORN, Z.ARATHI, Z.BADLANDS, Z.DUSTWALLOW } } },
    { from = 225, to = 300, items = { 4304, 8170 }, zones = { A = { Z.FERALAS, Z.UNGORO, Z.WINTERSPRING, Z.BURNING }, H = { Z.FERALAS, Z.UNGORO, Z.WINTERSPRING, Z.BURNING } } },
  },
}

-- Lockpicking (rogues, docs/26 §12.1): the cap is five times the level; the lockboxes and the skill each needs.
ns.Data.Guides.Lockboxes = {
  { itemID = 4632, skill = 1 }, { itemID = 4633, skill = 25 }, { itemID = 4634, skill = 70 }, { itemID = 4636, skill = 125 },
  { itemID = 4637, skill = 175 }, { itemID = 4638, skill = 225 }, { itemID = 5758, skill = 225 }, { itemID = 5759, skill = 225 },
  { itemID = 5760, skill = 225 },
}
ns.Data.Guides.LOCKPICK_PER_LEVEL = 5
ns.Data.Guides.SIMPLE_WOOD = 4470 -- the campfire kit's wood (Camping, docs/26 §12.1)
