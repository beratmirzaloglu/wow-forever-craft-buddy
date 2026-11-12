-- Weapons each class can use (docs/03-DATA.md §3.2), read by the Gear module. Classic Era rules;
-- Forever promised class changes, so this is checked per class in game (V32).
--   true  = learnable without conditions
--   table = learnable once requiresSpell is known; otherwise LOCKED with `reason`
-- A weapon missing from a class is NEVER shown for that class.
local ADDON_NAME, ns = ...

local TALENT = ns.Data.Enums.LOCK_REASON.TALENT

-- "Two-Handed Axes and Maces" (Shaman Enhancement talent).
local SHAMAN_2H_TALENT = 16269

local function allow(...)
  local set = {}
  for i = 1, select("#", ...) do set[select(i, ...)] = true end
  return set
end

local shaman = allow("AXE_1H", "MACE_1H", "STAFF", "DAGGER", "FIST")
shaman.AXE_2H = { requiresSpell = SHAMAN_2H_TALENT, reason = TALENT }
shaman.MACE_2H = { requiresSpell = SHAMAN_2H_TALENT, reason = TALENT }

ns.Data.WeaponRules = {
  WARRIOR = allow("AXE_1H", "AXE_2H", "MACE_1H", "MACE_2H", "SWORD_1H", "SWORD_2H", "POLEARM",
    "STAFF", "DAGGER", "FIST", "BOW", "CROSSBOW", "GUN", "THROWN"),
  PALADIN = allow("AXE_1H", "AXE_2H", "MACE_1H", "MACE_2H", "SWORD_1H", "SWORD_2H", "POLEARM"),
  HUNTER = allow("AXE_1H", "AXE_2H", "SWORD_1H", "SWORD_2H", "POLEARM", "STAFF", "DAGGER", "FIST",
    "BOW", "CROSSBOW", "GUN", "THROWN"),
  ROGUE = allow("DAGGER", "SWORD_1H", "MACE_1H", "FIST", "BOW", "CROSSBOW", "GUN", "THROWN"),
  PRIEST = allow("MACE_1H", "STAFF", "DAGGER"),
  SHAMAN = shaman,
  MAGE = allow("STAFF", "DAGGER", "SWORD_1H"),
  WARLOCK = allow("STAFF", "DAGGER", "SWORD_1H"),
  DRUID = allow("STAFF", "MACE_1H", "MACE_2H", "DAGGER", "FIST"),
}
