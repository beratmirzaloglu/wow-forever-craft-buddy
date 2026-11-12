-- Buffs the missing buff reminder knows (docs/17-FEATURE-SKILLS.md §Veri, ADR-023). Kept by hand;
-- tests/buffs_data_spec.lua checks the shape. One entry is a group of spells where any one is
-- enough ("an armor", "a blessing"); every rank's ID is listed, the first gives the name and icon
-- the client shows (spell names are never translated).
--
--   id        stable key (settings, tests)
--   class     the player class that casts it (Enums.CLASSES); none: any class that knows the spell
--             (a profession's or a race's tracking)
--   self      remind when it is missing on the player
--   group     remind when it is missing on group members (with how many)
--   weapon    a temporary weapon enchant (poisons, imbues): hands = "both" | "main"
--   track     a minimap tracking ability (Find Herbs …): remind while it is not on in the tracking
--             menu (C_Minimap.GetTrackingInfo, V11)
--   spells    every rank; knowing any one of them makes the entry count
--   also      spells that count as present too, but are not needed to know the entry (the group
--             version of a buff, a talent that replaces it)
--   manaOnly  group: only members that use mana need it
--   off       starts switched off (situational buffs)
--   icon      for weapon entries, which have no aura of their own
--
-- Forever changes classes (V32): the IDs here are Classic's. A buff whose ID changed still matches
-- by the client's name of the first rank; V52 checks them in game. Tracking abilities match the
-- tracking menu's entry by spell ID or name (V11: Find Herbs is listed with spellID 2383).
local ADDON_NAME, ns = ...

ns.Data.Buffs = {
  -- Mage
  { id = "ARCANE_INTELLECT", class = "MAGE", self = true, group = true, manaOnly = true,
    spells = { 1459, 1460, 1461, 10156, 10157 }, also = { 23028 } }, -- Arcane Brilliance
  { id = "MAGE_ARMOR", class = "MAGE", self = true,
    spells = { 168, 7300, 7301, 7302, 7320, 10219, 10220, 6117, 22782, 22783 } }, -- Frost / Ice / Mage Armor
  { id = "MAGE_AMPLIFY_DAMPEN", class = "MAGE", self = true, off = true,
    spells = { 1008, 8455, 10169, 10170, 604, 8450, 8451, 10173, 10174 } }, -- Amplify / Dampen Magic

  -- Priest
  { id = "POWER_WORD_FORTITUDE", class = "PRIEST", self = true, group = true,
    spells = { 1243, 1244, 1245, 2791, 10937, 10938 }, also = { 21562, 21564 } }, -- Prayer of Fortitude
  { id = "INNER_FIRE", class = "PRIEST", self = true, spells = { 588, 7128, 602, 1006, 10951, 10952 } },
  { id = "SHADOW_PROTECTION", class = "PRIEST", self = true, group = true, off = true,
    spells = { 976, 10957, 10958 }, also = { 27683 } }, -- Prayer of Shadow Protection
  { id = "DIVINE_SPIRIT", class = "PRIEST", self = true, group = true, manaOnly = true, off = true,
    spells = { 14752, 14818, 14819, 27841 }, also = { 27681 } }, -- Prayer of Spirit

  -- Druid
  { id = "MARK_OF_THE_WILD", class = "DRUID", self = true, group = true,
    spells = { 1126, 5232, 6756, 5234, 8907, 9884, 9885 }, also = { 21849, 21850 } }, -- Gift of the Wild
  { id = "THORNS", class = "DRUID", self = true, off = true, spells = { 467, 782, 1075, 8914, 9756, 9910 } },
  { id = "OMEN_OF_CLARITY", class = "DRUID", self = true, off = true, spells = { 16864 } },

  -- Paladin: any aura of his own, any blessing (from anyone) on him and on the group
  { id = "PALADIN_AURA", class = "PALADIN", self = true,
    spells = { 465, 10290, 643, 10291, 1032, 10292, 10293, -- Devotion
      7294, 10298, 10299, 10300, 10301, -- Retribution
      19746, -- Concentration
      19876, 19895, 19896, 19888, 19897, 19898, 19891, 19899, 19900, -- Shadow / Frost / Fire Resistance
      20218 } }, -- Sanctity
  { id = "PALADIN_BLESSING", class = "PALADIN", self = true, group = true,
    spells = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, -- Might
      19742, 19850, 19852, 19853, 19854, 25290, -- Wisdom
      20217, 1038, 19977, 19978, 19979, 20911, 20912, 20913, 20914 }, -- Kings, Salvation, Light, Sanctuary
    also = { 25782, 25916, 25894, 25918, 25898, 25895, 25890, 25899 } }, -- the Greater Blessings
  { id = "RIGHTEOUS_FURY", class = "PALADIN", self = true, off = true, spells = { 25780 } },

  -- Warlock
  { id = "DEMON_ARMOR", class = "WARLOCK", self = true,
    spells = { 687, 696, 706, 1086, 11733, 11734, 11735 } }, -- Demon Skin / Demon Armor

  -- Shaman
  { id = "LIGHTNING_SHIELD", class = "SHAMAN", self = true, spells = { 324, 325, 905, 945, 8134, 10431, 10432 } },
  { id = "SHAMAN_IMBUE", class = "SHAMAN", weapon = true, hands = "main",
    spells = { 8017, 8018, 8019, 10399, 16314, 16315, 16316, -- Rockbiter Weapon
      8024, 8027, 8030, 16339, 16341, 16342, -- Flametongue Weapon
      8033, 8038, 10456, 16355, 16356, -- Frostbrand Weapon
      8232, 8235, 10486, 16362 }, -- Windfury Weapon
    icon = "Interface\\Icons\\Spell_Nature_RockBiter" },

  -- Rogue: the Poisons skill
  { id = "ROGUE_POISON", class = "ROGUE", weapon = true, hands = "both", spells = { 2842 },
    icon = "Interface\\Icons\\Ability_Poisons" },

  -- Hunter
  { id = "HUNTER_ASPECT", class = "HUNTER", self = true,
    spells = { 13165, 14318, 14319, 14320, 14321, 14322, 25296, -- Hawk
      13163, 5118, 13159, 13161, 20043, 20190 } }, -- Monkey, Cheetah, Pack, Beast, Wild
  { id = "TRUESHOT_AURA", class = "HUNTER", self = true, off = true, spells = { 19506, 20905, 20906 } },

  -- Warrior: Battle Shout lasts two minutes and is cast in combat; off until the player wants it
  { id = "BATTLE_SHOUT", class = "WARRIOR", self = true, off = true,
    spells = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 } },

  -- Tracking abilities (P30-6): a profession's or a race's for every class, on by default; the classes' own
  -- start off (a hunter or a paladin picks the one the moment needs).
  { id = "FIND_HERBS", track = true, spells = { 2383 } }, -- Herbalism
  { id = "FIND_MINERALS", track = true, spells = { 2580 } }, -- Mining
  { id = "FIND_TREASURE", track = true, spells = { 2481 } }, -- Dwarf
  { id = "SENSE_UNDEAD", class = "PALADIN", track = true, off = true, spells = { 5502 } },
  { id = "SENSE_DEMONS", class = "WARLOCK", track = true, off = true, spells = { 5500 } },
  { id = "TRACK_HUMANOIDS_DRUID", class = "DRUID", track = true, off = true, spells = { 5225 } }, -- in Cat Form
  { id = "TRACK_BEASTS", class = "HUNTER", track = true, off = true, spells = { 1494 } },
  { id = "TRACK_HUMANOIDS", class = "HUNTER", track = true, off = true, spells = { 19883 } },
  { id = "TRACK_UNDEAD", class = "HUNTER", track = true, off = true, spells = { 19884 } },
  { id = "TRACK_HIDDEN", class = "HUNTER", track = true, off = true, spells = { 19885 } },
  { id = "TRACK_ELEMENTALS", class = "HUNTER", track = true, off = true, spells = { 19880 } },
  { id = "TRACK_DEMONS", class = "HUNTER", track = true, off = true, spells = { 19878 } },
  { id = "TRACK_GIANTS", class = "HUNTER", track = true, off = true, spells = { 19882 } },
  { id = "TRACK_DRAGONKIN", class = "HUNTER", track = true, off = true, spells = { 19879 } },
}
