-- Recommended recipes (docs/26 §11.1 C, C2-3): the guide prefers these whenever one gives a point at your skill, the
-- way an experienced player would (easy reagents, products that sell or are needed later); where none does, the way
-- is worked out (Logic.RoutePlan). Forever moved many recipes' skill thresholds, so this is a list, not fixed ranges:
-- the thresholds come from the client's data. Hand kept, CraftBuddy's own choice; every ID is checked against
-- Data/Recipes (tests/craftviews_spec.lua). Made item IDs (a spell ID for a recipe that makes no item).
local ADDON_NAME, ns = ...

ns.Data.Guides = ns.Data.Guides or {}
ns.Data.Guides.Crafting = {
  FIRST_AID = { 1251, 2581, 3530, 3531, 6450, 6451, 8544, 8545, 14529, 14530 },
  TAILORING = { 2996, 4238, 2580, 2997, 2587, 4314, 4305, 7048, 7050, 4334, 4339, 7058, 7062, 9999, 10003, 10024,
    14048, 13856, 14046, 13863 },
  ALCHEMY = { 3385, 8949, 8951, 9154, 9187, 13443 },
  LEATHERWORKING = { 2304, 4231, 4239, 4246, 4233, 4249, 4236, 4265 },
  ENGINEERING = { 4357, 4359, 6219, 4361, 4362, 4364, 4404, 4371, 4374, 10505 },
  -- Blacksmithing to 300 (2026-11-16): the community route on Forever's thresholds. Sharpening and grinding stones,
  -- copper and bronze belts, leggings and bracers; the grinding stones later recipes need (coarse, heavy, solid,
  -- dense); green iron, golden scale, heavy mithril, steel helm, mithril coif and boots. From 245 on the trainer
  -- teaches nothing cheap: the Thorium and Imperial Plate plans count once you know them.
  BLACKSMITHING = { 2862, 3470, 2851, 3478, 2857, 6338, 2865, 3486, 2868, 3842, 3835, 7966, 6040, 7919, 7922, 7931,
    12644, 7933, 12405, 12406, 12408, 12424, 12425, 12410, 12409, 12426, 12427, 12414, 12422 },
}
