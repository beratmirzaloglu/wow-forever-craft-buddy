-- Shared keys and codes for the static data and the services (docs/03-DATA.md §2 "Ortak sabitler").
-- Other files take keys from here instead of repeating string literals.
local ADDON_NAME, ns = ...

local Enums = {}
ns.Data.Enums = Enums

-- Class file tokens (second return of UnitClass), in Classic order.
Enums.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

-- Weapon skills (Data/WeaponSkills.lua), in the order of 03 §3.1. Wands are not trainable.
Enums.WEAPONS = {
  "AXE_1H", "AXE_2H", "MACE_1H", "MACE_2H", "POLEARM", "SWORD_1H", "SWORD_2H",
  "STAFF", "BOW", "GUN", "DAGGER", "THROWN", "CROSSBOW", "FIST",
}

-- Profession keys in the order of 03 §4.
Enums.PROFESSIONS = {
  "ALCHEMY", "BLACKSMITHING", "ENCHANTING", "ENGINEERING", "HERBALISM", "LEATHERWORKING",
  "MINING", "SKINNING", "TAILORING", "COOKING", "FIRST_AID", "FISHING",
}

Enums.PROFESSION_GROUP = { PRIMARY = "primary", GATHERING = "gathering", SECONDARY = "secondary" }

-- UnitFactionGroup("player") -> faction code. A neutral player (Skyborne before choosing) has none.
Enums.FACTION_CODE = { Alliance = "A", Horde = "H" }

-- Why a weapon a class may use is not usable yet (Data/WeaponRules.lua, the Gear module).
Enums.LOCK_REASON = { LEVEL = "LEVEL", TALENT = "TALENT" }
