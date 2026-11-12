-- Weapon skills (docs/03-DATA.md §3.1): what the Gear module reads to tell a usable weapon from one
-- the player has not learned yet.
--   spell:     Classic weapon skill spell; Forever returns the same names (V12) and
--              IsPlayerSpell / C_SpellBook.IsSpellKnown report learned ones (V13).
--   skillLine: C_SkillInfo.GetSkillLineInfoByID(skillLine) gives rank/maxRank (V14). Info only.
--   cost:      copper (10s = 1000, 1g = 10000).
-- The icon comes from Compat.GetSpellIcon(spell) first; iconFallback is used when that fails.
local ADDON_NAME, ns = ...

local ICONS = "Interface\\Icons\\"

ns.Data.WeaponSkills = {
  AXE_1H = { spell = 196, skillLine = 44, cost = 1000, minLevel = 1, nameKey = "WEAPON_AXE_1H",
    iconFallback = ICONS .. "INV_Axe_01" },
  AXE_2H = { spell = 197, skillLine = 172, cost = 1000, minLevel = 1, nameKey = "WEAPON_AXE_2H",
    iconFallback = ICONS .. "INV_Axe_04" },
  MACE_1H = { spell = 198, skillLine = 54, cost = 1000, minLevel = 1, nameKey = "WEAPON_MACE_1H",
    iconFallback = ICONS .. "INV_Mace_01" },
  MACE_2H = { spell = 199, skillLine = 160, cost = 1000, minLevel = 1, nameKey = "WEAPON_MACE_2H",
    iconFallback = ICONS .. "INV_Mace_04" },
  POLEARM = { spell = 200, skillLine = 229, cost = 10000, minLevel = 20, nameKey = "WEAPON_POLEARM",
    iconFallback = ICONS .. "INV_Spear_06" },
  SWORD_1H = { spell = 201, skillLine = 43, cost = 1000, minLevel = 1, nameKey = "WEAPON_SWORD_1H",
    iconFallback = ICONS .. "INV_Sword_04" },
  SWORD_2H = { spell = 202, skillLine = 55, cost = 1000, minLevel = 1, nameKey = "WEAPON_SWORD_2H",
    iconFallback = ICONS .. "INV_Sword_39" },
  STAFF = { spell = 227, skillLine = 136, cost = 1000, minLevel = 1, nameKey = "WEAPON_STAFF",
    iconFallback = ICONS .. "INV_Staff_08" },
  BOW = { spell = 264, skillLine = 45, cost = 1000, minLevel = 1, nameKey = "WEAPON_BOW",
    iconFallback = ICONS .. "INV_Weapon_Bow_05" },
  GUN = { spell = 266, skillLine = 46, cost = 1000, minLevel = 1, nameKey = "WEAPON_GUN",
    iconFallback = ICONS .. "INV_Weapon_Rifle_01" },
  DAGGER = { spell = 1180, skillLine = 173, cost = 1000, minLevel = 1, nameKey = "WEAPON_DAGGER",
    iconFallback = ICONS .. "INV_Weapon_ShortBlade_01" },
  THROWN = { spell = 2567, skillLine = 176, cost = 1000, minLevel = 1, nameKey = "WEAPON_THROWN",
    iconFallback = ICONS .. "INV_ThrowingKnife_02" },
  CROSSBOW = { spell = 5011, skillLine = 226, cost = 1000, minLevel = 1, nameKey = "WEAPON_CROSSBOW",
    iconFallback = ICONS .. "INV_Weapon_Crossbow_01" },
  FIST = { spell = 15590, skillLine = 473, cost = 1000, minLevel = 1, nameKey = "WEAPON_FIST",
    iconFallback = ICONS .. "INV_Gauntlets_04" },
}
