-- Fishing and Cooking together (user request 2026-11-17): the fish to catch at each Cooking range and what to cook
-- from it, so the two skills rise together; every fish caught is a Cooking skill-up. CraftBuddy's own choice of
-- steps, on the Forever client's recipe thresholds (Data/Recipes: tests/fishcook_spec.lua checks that each recipe
-- cooks that fish into that dish and still gives points over the whole range). Where each fish bites comes from the
-- fishing data (Data/Fishing, Where:Rows), nearest and within your Fishing first; names come from the client.
--   { from, to (Cooking), dishes = { { fish (raw item), spell (the Cooking recipe), made (the dish) }, ... } }
local ADDON_NAME, ns = ...

ns.Data.Guides = ns.Data.Guides or {}
ns.Data.Guides.FishCook = {
  -- starting zones: Brilliant Smallfish (Elwynn, Dun Morogh, Teldrassil), Slitherskin Mackerel (Durotar)
  { from = 1, to = 50, dishes = { { fish = 6291, spell = 7751, made = 6290 }, { fish = 6303, spell = 7752, made = 787 } } },
  { from = 50, to = 100, dishes = { { fish = 6289, spell = 7753, made = 4592 }, { fish = 6361, spell = 7827, made = 5095 } } },
  { from = 100, to = 175, dishes = { { fish = 6308, spell = 7755, made = 4593 } } },
  { from = 175, to = 225, dishes = { { fish = 8365, spell = 20916, made = 8364 }, { fish = 6362, spell = 7828, made = 4594 } } },
  { from = 225, to = 250, dishes = { { fish = 4603, spell = 18238, made = 6887 }, { fish = 13758, spell = 18241, made = 13930 } } },
  -- Nightfin Soup also takes Refreshing Spring Water (vendors)
  { from = 250, to = 275, dishes = { { fish = 13760, spell = 18244, made = 13932 }, { fish = 13759, spell = 18243, made = 13931 } } },
  -- Baked Salmon takes Soothing Spices, Lobster Stew Refreshing Spring Water (vendors)
  { from = 275, to = 300, dishes = { { fish = 13889, spell = 18247, made = 13935 }, { fish = 13888, spell = 18245, made = 13933 } } },
}
