-- Camping (docs/26 §12.1, user request 2026-11-17: "a camping guide"): Forever's camps. Cooking makes the campfire
-- kits; every profession makes camp objects that stand beside the fire and give the camp a buff. Taken from the
-- Forever client's recipe tables (Data/Recipes: the made item and the skill its recipe turns yellow at, which is when
-- it can be made); tests/camping_spec.lua checks every row against them. Names and buffs come from the client (the
-- item and its tooltip), never from here.
--   kits    = { { spell, item, skill (Cooking), slots (camp objects the fire holds) } }
--   objects = { [profession key] = { { spell, item, skill }, ... } }
local ADDON_NAME, ns = ...

ns.Data.Guides = ns.Data.Guides or {}
ns.Data.Guides.Camping = {
  wood = 4470, -- Simple Wood, sold by trade goods vendors: the first kit takes one
  kits = {
    { spell = 1229737, item = 279981, skill = 1, slots = 3 }, -- with Cooking itself
    { spell = 1283400, item = 279961, skill = 95, slots = 5 }, -- from a blueprint
    { spell = 1291341, item = 279974, skill = 205, slots = 10 }, -- from a blueprint
  },
  objects = {
    ALCHEMY = { { spell = 1230564, item = 279956, skill = 20 }, { spell = 1263005, item = 279970, skill = 140 },
      { spell = 1263078, item = 279990, skill = 300 } },
    BLACKSMITHING = { { spell = 1230171, item = 279944, skill = 20 }, { spell = 1263041, item = 279988, skill = 140 },
      { spell = 1263073, item = 279955, skill = 300 } },
    COOKING = { { spell = 1262978, item = 279957, skill = 145 }, { spell = 1263067, item = 279982, skill = 300 } },
    ENCHANTING = { { spell = 1230643, item = 279976, skill = 20 }, { spell = 1263056, item = 279985, skill = 140 },
      { spell = 1263082, item = 279987, skill = 300 } },
    ENGINEERING = { { spell = 1230656, item = 279950, skill = 20 }, { spell = 1263034, item = 279949, skill = 140 },
      { spell = 1263083, item = 279989, skill = 300 } },
    FIRST_AID = { { spell = 1230117, item = 279968, skill = 20 }, { spell = 1262996, item = 279940, skill = 140 },
      { spell = 1263001, item = 279951, skill = 300 } },
    FISHING = { { spell = 1229745, item = 279967, skill = 20 }, { spell = 1262990, item = 279965, skill = 140 },
      { spell = 1262998, item = 279966, skill = 300 } },
    HERBALISM = { { spell = 1229705, item = 279962, skill = 20 }, { spell = 1262980, item = 279964, skill = 140 },
      { spell = 1263070, item = 279947, skill = 300 } },
    LEATHERWORKING = { { spell = 1229432, item = 279978, skill = 20 }, { spell = 1263031, item = 279941, skill = 140 },
      { spell = 1263079, item = 279945, skill = 300 } },
    MINING = { { spell = 1230161, item = 279960, skill = 20 }, { spell = 1262975, item = 279948, skill = 140 },
      { spell = 1263071, item = 279952, skill = 300 } },
    SKINNING = { { spell = 1229517, item = 279979, skill = 20 }, { spell = 1262985, item = 279969, skill = 140 },
      { spell = 1262982, item = 279938, skill = 300 } },
    -- two at 20: the client has two banners
    TAILORING = { { spell = 1229504, item = 279972, skill = 20 }, { spell = 1263425, item = 279973, skill = 20 },
      { spell = 1263032, item = 279943, skill = 140 }, { spell = 1263080, item = 279959, skill = 300 } },
  },
}
