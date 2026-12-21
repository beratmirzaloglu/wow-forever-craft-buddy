-- Recommended recipes (docs/26 §11.1 C, C2-3, ADR-086: the guide's "Recommended" mode): the guide prefers these whenever one gives a point at your skill, the
-- way an experienced player would (easy reagents, products that sell or are needed later); where none does, the way
-- is worked out (Logic.RoutePlan). Forever moved many recipes' skill thresholds, so this is a list, not fixed ranges:
-- the thresholds come from the client's data. Hand kept, CraftBuddy's own choice; every ID is checked against
-- Data/Recipes (tests/craftviews_spec.lua). Made item IDs (a spell ID for a recipe that makes no item).
local ADDON_NAME, ns = ...

ns.Data.Guides = ns.Data.Guides or {}
ns.Data.Guides.Crafting = {
  -- Every list runs to 300 (2026-11-16), on Forever's thresholds; a recipe from a vendor, a drop or a quest counts once
  -- it is known. Enchanting names spells (its recipes make no item).
  FIRST_AID = { 1251, 2581, 3530, 3531, 6450, 6451, 8544, 8545, 14529, 14530 },
  -- linen, wool, silk, mageweave and runecloth bolts and the simple pieces of each; the runecloth patterns at the top
  TAILORING = { 2996, 7026, 4238, 2580, 2997, 2584, 4310, 2587, 4314, 4305, 7048, 7050, 4334, 7055, 4339, 7058, 7062,
    9999, 10003, 10024, 10026, 10027, 14048, 13856, 14046, 13863, 13864, 13865, 13866, 13867 },
  -- Forever moved the healing potions to "Discolored" ones (their source is not known: they count once known); the
  -- mana potions and the elixirs that sell
  ALCHEMY = { 5997, 4596, 2455, 2458, 247239, 3383, 3385, 247240, 3827, 247241, 8949, 8951, 6149, 9154, 247242, 9179,
    9187, 13443, 241650, 13444 },
  -- armor kits, cured hides and belts; Nightscape and Guardian; the Wicked Leather patterns (rugged leather and black
  -- dye only) from 255
  LEATHERWORKING = { 2304, 4231, 4239, 4246, 4233, 7282, 2316, 4249, 4236, 4265, 5964, 4259, 5966, 8173, 8176, 15407,
    15564, 8193, 8197, 15083, 15084, 15086, 15087 },
  -- powders, bolts, tubes and casings later recipes need, and the bombs
  ENGINEERING = { 4357, 4359, 6219, 4361, 4362, 4364, 4404, 4371, 4374, 4382, 4380, 4387, 10505, 4390, 4394, 10559,
    10560, 10512, 10561, 10514, 10562, 10513, 15992, 15994, 15993, 16000 },
  -- the rods, then the cheapest dust and essence enchants of each range (spell IDs)
  ENCHANTING = { 6218, 7418, 7420, 7426, 7457, 7771, 6339, 7863, 13501, 11130, 13640, 13644, 13648, 13642, 11145, 13746,
    13836, 13858, 13917, 13935, 13939, 13948 },
  -- the meats and fish guides use, most from vendors' recipes (they count once known)
  COOKING = { 2679, 2681, 2680, 6890, 2684, 5525, 2683, 2687, 5527, 3665, 12209, 3727, 3728, 8364, 4457, 10841, 12210,
    12213, 12214, 17222, 12215, 12217, 12218, 18045, 6887, 13930, 13927, 13928, 13931, 13932 },
  -- Blacksmithing to 300 (2026-11-16): the community route on Forever's thresholds. Sharpening and grinding stones,
  -- copper and bronze belts, leggings and bracers; the grinding stones later recipes need (coarse, heavy, solid,
  -- dense); green iron, golden scale, heavy mithril, steel helm, mithril coif and boots. From 245 on the trainer
  -- teaches nothing cheap: the Thorium and Imperial Plate plans count once you know them.
  BLACKSMITHING = { 2862, 3470, 2851, 3478, 2857, 6338, 2865, 3486, 2868, 3842, 3835, 7966, 6040, 7919, 7922, 7931,
    12644, 7933, 12405, 12406, 12408, 12424, 12425, 12410, 12409, 12426, 12427, 12414, 12422 },
}

-- What First Aid's "Only bandages" keeps (user request 2026-12-21): every bandage the profession makes, linen to
-- runecloth, then Crystal Infused and Dense Runecloth. Not its potions, antidotes and tourniquets.
ns.Data.Guides.Bandages = { 1251, 2581, 3530, 3531, 6450, 6451, 8544, 8545, 14529, 14530, 23684, 232433 }
