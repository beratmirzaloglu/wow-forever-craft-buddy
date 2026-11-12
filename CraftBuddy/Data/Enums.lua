-- Shared keys and codes for the static data and the services (docs/03-DATA.md §2 "Ortak sabitler").
-- Other files take keys from here instead of repeating string literals.
local ADDON_NAME, ns = ...

local Enums = {}
ns.Data.Enums = Enums

-- Class file tokens (second return of UnitClass), in Classic order.
Enums.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

-- Profession keys in the order of 03 §4.
Enums.PROFESSIONS = {
  "ALCHEMY", "BLACKSMITHING", "ENCHANTING", "ENGINEERING", "HERBALISM", "LEATHERWORKING",
  "MINING", "SKINNING", "TAILORING", "COOKING", "FIRST_AID", "FISHING", "LOCKPICKING",
}

Enums.PROFESSION_GROUP = { PRIMARY = "primary", GATHERING = "gathering", SECONDARY = "secondary" }

-- UnitFactionGroup("player") -> faction code. A neutral player (Skyborne before choosing) has none.
Enums.FACTION_CODE = { Alliance = "A", Horde = "H" }
