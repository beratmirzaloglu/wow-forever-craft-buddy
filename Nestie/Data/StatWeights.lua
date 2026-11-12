-- Stat weights of the gear advisor (docs/20-FEATURE-GEAR.md §Ağırlıklar, ADR-028): for every class a
-- leveling scale and one per talent tree, in talent tab order. Nestie's own numbers from Classic's
-- stat rules (1 Strength = 2 attack power for warriors and paladins, crit and hit in whole percent,
-- weapon DPS worth about 14 attack power to melee, mana regeneration and spell power for casters),
-- each scale normalised so its main stat is 1. The player can import other weights as Pawn scale
-- strings (Logic.ParsePawn); a string naming one of these scales is read on top of it.
--
-- Stat keys (Logic.STATS has the client's names for them):
--   STR AGI STA INT SPI ARMOR      AP RAP FERAL (feral attack power)   CRIT HIT (melee/ranged %)
--   SP (spell damage and healing) HEAL (healing only) SCRIT SHIT (spell %) MP5 HP5
--   DEF DODGE PARRY BLOCK BLOCKV   DPS (melee weapon) RDPS (ranged slot: bows, guns, wands)
local ADDON_NAME, ns = ...

local W = {}

W.WARRIOR = {
  specs = { "LEVELING", "ARMS", "FURY", "PROTECTION" },
  LEVELING = { STR = 1, AGI = 0.6, STA = 0.5, AP = 0.5, CRIT = 10, HIT = 8, DPS = 9, ARMOR = 0.02, HP5 = 0.5 },
  ARMS = { STR = 1, AGI = 0.65, STA = 0.3, AP = 0.5, CRIT = 12, HIT = 11, DPS = 8, ARMOR = 0.02 },
  FURY = { STR = 1, AGI = 0.6, STA = 0.25, AP = 0.5, CRIT = 11, HIT = 13, DPS = 7, ARMOR = 0.02 },
  PROTECTION = { STA = 1, ARMOR = 0.08, DEF = 1.4, DODGE = 12, PARRY = 10, BLOCK = 6, BLOCKV = 0.4, STR = 0.4,
    AGI = 0.6, HIT = 6, DPS = 2 },
}

W.PALADIN = {
  specs = { "LEVELING", "HOLY", "PROTECTION", "RETRIBUTION" },
  LEVELING = { STR = 1, AGI = 0.4, STA = 0.5, AP = 0.5, INT = 0.35, SPI = 0.15, CRIT = 9, HIT = 7, DPS = 8,
    ARMOR = 0.02, MP5 = 0.6 },
  HOLY = { HEAL = 1, SP = 1, INT = 0.8, SPI = 0.2, MP5 = 2.2, SCRIT = 12, STA = 0.2, ARMOR = 0.01 },
  PROTECTION = { STA = 1, ARMOR = 0.08, DEF = 1.3, DODGE = 11, PARRY = 9, BLOCK = 6, BLOCKV = 0.5, SP = 0.6,
    INT = 0.4, STR = 0.3, AGI = 0.4, HIT = 4 },
  RETRIBUTION = { STR = 1, AGI = 0.5, STA = 0.3, AP = 0.5, CRIT = 10, HIT = 10, DPS = 7, INT = 0.25, SP = 0.25,
    ARMOR = 0.02 },
}

W.HUNTER = {
  specs = { "LEVELING", "BEAST_MASTERY", "MARKSMANSHIP", "SURVIVAL" },
  LEVELING = { AGI = 1, RAP = 0.45, STA = 0.5, INT = 0.3, CRIT = 8, HIT = 7, RDPS = 5, ARMOR = 0.02, MP5 = 0.5,
    STR = 0.1, AP = 0.1 },
  BEAST_MASTERY = { AGI = 1, RAP = 0.45, STA = 0.35, INT = 0.3, CRIT = 8, HIT = 10, RDPS = 4, MP5 = 0.6,
    ARMOR = 0.015 },
  MARKSMANSHIP = { AGI = 1, RAP = 0.5, STA = 0.3, INT = 0.25, CRIT = 9.5, HIT = 10, RDPS = 4.5, MP5 = 0.5,
    ARMOR = 0.015 },
  SURVIVAL = { AGI = 1.1, RAP = 0.45, STA = 0.35, INT = 0.25, CRIT = 9, HIT = 10, RDPS = 4, MP5 = 0.5,
    ARMOR = 0.015 },
}

W.ROGUE = {
  specs = { "LEVELING", "ASSASSINATION", "COMBAT", "SUBTLETY" },
  LEVELING = { AGI = 1, STR = 0.45, AP = 0.45, STA = 0.45, CRIT = 9, HIT = 8, DPS = 7, ARMOR = 0.02 },
  ASSASSINATION = { AGI = 1, STR = 0.45, AP = 0.45, STA = 0.25, CRIT = 11, HIT = 12, DPS = 5.5, ARMOR = 0.02 },
  COMBAT = { AGI = 1, STR = 0.45, AP = 0.45, STA = 0.25, CRIT = 9.5, HIT = 13, DPS = 7, ARMOR = 0.02 },
  SUBTLETY = { AGI = 1, STR = 0.45, AP = 0.45, STA = 0.3, CRIT = 9, HIT = 11, DPS = 5.5, ARMOR = 0.02 },
}

W.PRIEST = {
  specs = { "LEVELING", "DISCIPLINE", "HOLY", "SHADOW" },
  LEVELING = { SP = 1, INT = 0.6, SPI = 0.75, STA = 0.6, SHIT = 6, SCRIT = 5, MP5 = 1, RDPS = 2.5, ARMOR = 0.015 },
  DISCIPLINE = { HEAL = 1, SP = 1, INT = 0.9, SPI = 0.55, MP5 = 2, SCRIT = 9, STA = 0.2, ARMOR = 0.01 },
  HOLY = { HEAL = 1, SP = 1, INT = 0.85, SPI = 0.65, MP5 = 2.1, SCRIT = 9, STA = 0.2, ARMOR = 0.01 },
  SHADOW = { SP = 1, SHIT = 12, SCRIT = 7, INT = 0.45, SPI = 0.3, MP5 = 1.2, STA = 0.3, ARMOR = 0.01 },
}

W.SHAMAN = {
  specs = { "LEVELING", "ELEMENTAL", "ENHANCEMENT", "RESTORATION" },
  LEVELING = { STR = 1, AGI = 0.6, STA = 0.5, AP = 0.5, INT = 0.4, SPI = 0.2, CRIT = 9, HIT = 7, DPS = 9,
    MP5 = 0.6, ARMOR = 0.02 },
  ELEMENTAL = { SP = 1, SCRIT = 10, SHIT = 11, INT = 0.5, MP5 = 1.6, SPI = 0.15, STA = 0.3, ARMOR = 0.01 },
  ENHANCEMENT = { STR = 1, AGI = 0.75, STA = 0.3, AP = 0.5, CRIT = 10, HIT = 11, DPS = 7, INT = 0.25, SP = 0.2,
    ARMOR = 0.02 },
  RESTORATION = { HEAL = 1, SP = 1, INT = 0.85, MP5 = 2.4, SCRIT = 9, SPI = 0.15, STA = 0.2, ARMOR = 0.01 },
}

W.MAGE = {
  specs = { "LEVELING", "ARCANE", "FIRE", "FROST" },
  LEVELING = { SP = 1, INT = 0.6, SPI = 0.6, STA = 0.55, SCRIT = 5, SHIT = 6, MP5 = 1, RDPS = 2.5, ARMOR = 0.015 },
  ARCANE = { SP = 1, INT = 0.6, SPI = 0.35, MP5 = 1.3, SCRIT = 9, SHIT = 11, STA = 0.25, ARMOR = 0.01 },
  FIRE = { SP = 1, SCRIT = 11, SHIT = 12, INT = 0.45, SPI = 0.15, MP5 = 1, STA = 0.25, ARMOR = 0.01 },
  FROST = { SP = 1, SHIT = 12, SCRIT = 8, INT = 0.45, SPI = 0.15, MP5 = 1, STA = 0.3, ARMOR = 0.01 },
}

W.WARLOCK = {
  specs = { "LEVELING", "AFFLICTION", "DEMONOLOGY", "DESTRUCTION" },
  LEVELING = { SP = 1, STA = 0.75, SPI = 0.5, INT = 0.45, SHIT = 6, SCRIT = 4, RDPS = 2.5, ARMOR = 0.015 },
  AFFLICTION = { SP = 1, SHIT = 12, SCRIT = 4, STA = 0.4, INT = 0.35, SPI = 0.15, MP5 = 0.8, ARMOR = 0.01 },
  DEMONOLOGY = { SP = 1, SHIT = 11, SCRIT = 5, STA = 0.5, INT = 0.35, SPI = 0.15, MP5 = 0.8, ARMOR = 0.01 },
  DESTRUCTION = { SP = 1, SHIT = 12, SCRIT = 10, STA = 0.35, INT = 0.35, MP5 = 0.8, ARMOR = 0.01 },
}

W.DRUID = {
  specs = { "LEVELING", "BALANCE", "FERAL", "RESTORATION" },
  LEVELING = { AGI = 1, STR = 0.8, STA = 0.6, AP = 0.5, FERAL = 0.5, INT = 0.3, SPI = 0.2, CRIT = 9, HIT = 6,
    ARMOR = 0.05 },
  BALANCE = { SP = 1, SCRIT = 9, SHIT = 11, INT = 0.5, SPI = 0.3, MP5 = 1.4, STA = 0.3, ARMOR = 0.01 },
  FERAL = { AGI = 1, STR = 0.9, AP = 0.5, FERAL = 0.5, CRIT = 10, HIT = 10, STA = 0.6, ARMOR = 0.1, DODGE = 6,
    DEF = 0.8 },
  RESTORATION = { HEAL = 1, SP = 1, INT = 0.75, SPI = 0.65, MP5 = 2.2, SCRIT = 8, STA = 0.2, ARMOR = 0.01 },
}

ns.Data.StatWeights = W
