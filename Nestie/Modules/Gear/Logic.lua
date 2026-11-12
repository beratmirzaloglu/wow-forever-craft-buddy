-- Pure rules of the gear advisor (docs/20-FEATURE-GEAR.md): the client's stat names in Nestie's keys,
-- an item's score on a scale, what it would replace, whether the class can use it, the scale that
-- counts now, and Pawn scale strings both ways. No WoW API: every input is a parameter
-- (tests/gear_spec.lua).
local ADDON_NAME, ns = ...

local ipairs, pairs, next, type, tonumber, tostring = ipairs, pairs, next, type, tonumber, tostring
local math_floor, math_huge, math_max, table_concat, string_format = math.floor, math.huge, math.max, table.concat, string.format

ns.Modules.Gear = ns.Modules.Gear or {}
local Logic = {}
ns.Modules.Gear.Logic = Logic

---------------------------------------------------------------------------
-- Stats
---------------------------------------------------------------------------

-- The client's stat keys (C_Item.GetItemStats) -> Nestie's (Data/StatWeights.lua). Rating and
-- percent variants of one stat land on one key: Classic items give whole percents.
Logic.STATS = {
  ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
  ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI", RESISTANCE0_NAME = "ARMOR",
  ITEM_MOD_ATTACK_POWER_SHORT = "AP", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RAP",
  ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "FERAL",
  ITEM_MOD_CRIT_RATING_SHORT = "CRIT", ITEM_MOD_CRIT_RATING = "CRIT", ITEM_MOD_CRIT_MELEE_RATING_SHORT = "CRIT",
  ITEM_MOD_CRIT_MELEE_RATING = "CRIT", ITEM_MOD_CRIT_RANGED_RATING_SHORT = "CRIT", ITEM_MOD_CRIT_RANGED_RATING = "CRIT",
  ITEM_MOD_HIT_RATING_SHORT = "HIT", ITEM_MOD_HIT_RATING = "HIT", ITEM_MOD_HIT_MELEE_RATING_SHORT = "HIT",
  ITEM_MOD_HIT_MELEE_RATING = "HIT", ITEM_MOD_HIT_RANGED_RATING_SHORT = "HIT", ITEM_MOD_HIT_RANGED_RATING = "HIT",
  ITEM_MOD_SPELL_POWER_SHORT = "SP", ITEM_MOD_SPELLPOWER_SHORT = "SP", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SP",
  ITEM_MOD_SPELL_HEALING_DONE_SHORT = "HEAL",
  ITEM_MOD_CRIT_SPELL_RATING_SHORT = "SCRIT", ITEM_MOD_CRIT_SPELL_RATING = "SCRIT",
  ITEM_MOD_HIT_SPELL_RATING_SHORT = "SHIT", ITEM_MOD_HIT_SPELL_RATING = "SHIT",
  ITEM_MOD_MANA_REGENERATION_SHORT = "MP5", ITEM_MOD_POWER_REGEN0_SHORT = "MP5",
  ITEM_MOD_HEALTH_REGEN_SHORT = "HP5", ITEM_MOD_HEALTH_REGENERATION_SHORT = "HP5",
  ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEF", ITEM_MOD_DODGE_RATING_SHORT = "DODGE",
  ITEM_MOD_PARRY_RATING_SHORT = "PARRY", ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK", ITEM_MOD_BLOCK_VALUE_SHORT = "BLOCKV",
}

-- Nestie keys in the order Pawn strings are written.
Logic.ORDER = { "STR", "AGI", "STA", "INT", "SPI", "ARMOR", "AP", "RAP", "FERAL", "CRIT", "HIT", "SP", "HEAL",
  "SCRIT", "SHIT", "MP5", "HP5", "DEF", "DODGE", "PARRY", "BLOCK", "BLOCKV", "DPS", "RDPS" }

-- An item's stats in Nestie's keys. dps: the weapon's damage per second, counted as DPS, or as RDPS
-- for the ranged slot (bows, guns, crossbows, thrown, wands). armor: the tooltip's armor line,
-- counted when the client's stats leave armor out.
function Logic.Normalize(raw, dps, ranged, armor)
  local stats = {}
  for key, value in pairs(type(raw) == "table" and raw or {}) do
    local mine = Logic.STATS[key]
    if mine and type(value) == "number" then stats[mine] = (stats[mine] or 0) + value end
  end
  if type(dps) == "number" and dps > 0 then stats[ranged and "RDPS" or "DPS"] = dps end
  if not stats.ARMOR and type(armor) == "number" and armor > 0 then stats.ARMOR = armor end
  return stats
end

function Logic.Score(stats, weights)
  local score = 0
  for key, value in pairs(stats or {}) do
    local w = weights[key]
    if w then score = score + w * value end
  end
  return score
end

---------------------------------------------------------------------------
-- Slots: what an item would replace
---------------------------------------------------------------------------

Logic.MAIN_HAND, Logic.OFF_HAND = 16, 17

-- equipLoc -> inventory slots it can go into. Shirts, tabards, bags and ammunition are not compared.
Logic.SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16, 17 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 },
  INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
Logic.RANGED = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true }

-- The score an item is measured against, or nil when it cannot simply take a slot.
--   equipped = { [slot] = { score, equipLoc } } on the same scale; dualWield: the player can.
--   A two-hander replaces both hands; an off-hand item is not compared while a two-hander is on;
--   a one-hander (dual wield) and rings and trinkets replace the weaker of their two.
function Logic.Base(equipLoc, equipped, dualWield)
  local slots = Logic.SLOTS[equipLoc]
  if not slots then return nil end
  local function scoreOf(slot) return equipped[slot] and equipped[slot].score or 0 end
  local mh = equipped[Logic.MAIN_HAND]
  local twoHander = mh ~= nil and mh.equipLoc == "INVTYPE_2HWEAPON"
  if equipLoc == "INVTYPE_2HWEAPON" then return scoreOf(Logic.MAIN_HAND) + scoreOf(Logic.OFF_HAND) end
  if slots[1] == Logic.OFF_HAND then
    if twoHander then return nil end
    return scoreOf(Logic.OFF_HAND)
  end
  if equipLoc == "INVTYPE_WEAPON" and (twoHander or not dualWield) then return scoreOf(Logic.MAIN_HAND) end
  local base = math_huge
  for _, slot in ipairs(slots) do
    local s = scoreOf(slot)
    if s < base then base = s end
  end
  return base
end

-- How much better an item is: percent (one decimal), "new" for an empty slot, nil without a base.
function Logic.Percent(score, base)
  if base == nil then return nil end
  if base <= 0 then return score > 0 and "new" or 0 end
  return math_floor((score - base) / base * 1000 + 0.5) / 10
end

---------------------------------------------------------------------------
-- Who can use it
---------------------------------------------------------------------------

-- Armor subclasses -> { class = level from which it can be worn }. Cloth and miscellaneous
-- (rings, necks, trinkets, off-hand frills) fit everyone.
local ALL = { WARRIOR = 1, PALADIN = 1, HUNTER = 1, ROGUE = 1, PRIEST = 1, SHAMAN = 1, MAGE = 1, WARLOCK = 1, DRUID = 1 }
Logic.ARMOR = {
  [0] = ALL, [1] = ALL,
  [2] = { WARRIOR = 1, PALADIN = 1, HUNTER = 1, ROGUE = 1, SHAMAN = 1, DRUID = 1 }, -- leather
  [3] = { WARRIOR = 1, PALADIN = 1, HUNTER = 40, SHAMAN = 40 }, -- mail
  [4] = { WARRIOR = 40, PALADIN = 40 }, -- plate
  [6] = { WARRIOR = 1, PALADIN = 1, SHAMAN = 1 }, -- shield
  [7] = { PALADIN = 1 }, [8] = { DRUID = 1 }, [9] = { SHAMAN = 1 }, -- libram, idol, totem
}

-- Weapon subclasses -> Data/WeaponSkills keys; wands are their own (no weapon master teaches them).
Logic.WEAPONS = {
  [0] = "AXE_1H", [1] = "AXE_2H", [2] = "BOW", [3] = "GUN", [4] = "MACE_1H", [5] = "MACE_2H", [6] = "POLEARM",
  [7] = "SWORD_1H", [8] = "SWORD_2H", [10] = "STAFF", [13] = "FIST", [15] = "DAGGER", [16] = "THROWN",
  [18] = "CROSSBOW", [19] = "WAND",
}
Logic.WAND_CLASSES = { MAGE = true, PRIEST = true, WARLOCK = true }
Logic.ITEM_CLASS = { WEAPON = 2, ARMOR = 4 }

-- Whether the player can use an item now: true, or false with why ("class" | "armor" | "weapon" |
-- "skill" | "level") and the level that lifts it ("armor" at a level, "level").
--   item = { classID, subclassID, minLevel, classes = { PRIEST = true } | nil }
--   who = { class, level, rules = Data.WeaponRules[class], knows(weaponKey) -> bool }
function Logic.Usable(item, who)
  -- "Classes: Priest" on the tooltip: cloth a mage could wear, but never this one.
  if type(item.classes) == "table" and next(item.classes) and not item.classes[who.class] then
    return false, "class"
  end
  if item.classID == Logic.ITEM_CLASS.ARMOR then
    local allowed = Logic.ARMOR[item.subclassID]
    local from = allowed and allowed[who.class]
    if not from then return false, "armor" end
    if who.level < from then return false, "armor", from end
  elseif item.classID == Logic.ITEM_CLASS.WEAPON then
    local key = Logic.WEAPONS[item.subclassID]
    if not key then return false, "weapon" end
    if key == "WAND" then
      if not Logic.WAND_CLASSES[who.class] then return false, "weapon" end
    else
      if not (who.rules and who.rules[key]) then return false, "weapon" end
      if not who.knows(key) then return false, "skill" end
    end
  else
    return false, "weapon"
  end
  if (item.minLevel or 0) > who.level then return false, "level", item.minLevel end
  return true
end

---------------------------------------------------------------------------
-- Scales
---------------------------------------------------------------------------

-- The scale that counts now: the player's choice, else Leveling below the level cap, else the
-- talent tree with the most points. points = { tree1, tree2, tree3 }; specs = Data.StatWeights[class].specs.
function Logic.ActiveScale(setting, specs, level, maxLevel, points)
  if setting and setting ~= "auto" then return setting end
  if (level or 0) < (maxLevel or 60) then return "LEVELING" end
  local best, bestPoints = nil, 0
  for i = 1, 3 do
    local p = points and points[i] or 0
    if p > bestPoints then best, bestPoints = i, p end
  end
  return best and specs[best + 1] or "LEVELING"
end

-- A scale's weights with another's laid over it (a Pawn string on top of a built-in scale).
function Logic.Merge(base, over)
  local out = {}
  for k, v in pairs(base or {}) do out[k] = v end
  for k, v in pairs(over or {}) do out[k] = v end
  return out
end

---------------------------------------------------------------------------
-- Pawn scale strings: ( Pawn: v1: "Name": Class=Warrior, Spec=Fury, Strength=1.5, Agility=1 )
---------------------------------------------------------------------------

Logic.PAWN = {
  Strength = "STR", Agility = "AGI", Stamina = "STA", Intellect = "INT", Spirit = "SPI", Armor = "ARMOR",
  Ap = "AP", Rap = "RAP", FeralAp = "FERAL", CritRating = "CRIT", HitRating = "HIT", SpellPower = "SP",
  SpellDamage = "SP", Healing = "HEAL", SpellCritRating = "SCRIT", SpellHitRating = "SHIT", Mp5 = "MP5",
  Hp5 = "HP5", DefenseRating = "DEF", DodgeRating = "DODGE", ParryRating = "PARRY", BlockRating = "BLOCK",
  BlockValue = "BLOCKV", Dps = "DPS",
}
local TO_PAWN = {}
for pawn, mine in pairs(Logic.PAWN) do
  if not TO_PAWN[mine] or pawn == "SpellDamage" then TO_PAWN[mine] = pawn end -- Classic scales say SpellDamage
end
TO_PAWN.RDPS = "Dps"

-- Classes whose weapon DPS is the ranged slot's (a hunter's bow, a caster's wand).
local RANGED_DPS = { HUNTER = true, MAGE = true, PRIEST = true, WARLOCK = true }

Logic.CLASS_EN = {
  WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid",
}
Logic.SPEC_EN = {
  ARMS = "Arms", FURY = "Fury", PROTECTION = "Protection", HOLY = "Holy", RETRIBUTION = "Retribution",
  BEAST_MASTERY = "Beast Mastery", MARKSMANSHIP = "Marksmanship", SURVIVAL = "Survival",
  ASSASSINATION = "Assassination", COMBAT = "Combat", SUBTLETY = "Subtlety", DISCIPLINE = "Discipline",
  SHADOW = "Shadow", ELEMENTAL = "Elemental", ENHANCEMENT = "Enhancement", RESTORATION = "Restoration",
  ARCANE = "Arcane", FIRE = "Fire", FROST = "Frost", AFFLICTION = "Affliction", DEMONOLOGY = "Demonology",
  DESTRUCTION = "Destruction", BALANCE = "Balance", FERAL = "Feral Combat",
}

local function squash(s) return (tostring(s):lower():gsub("[^%a]", "")) end

local CLASS_BY_EN, SPEC_BY_EN = {}, {}
for token, en in pairs(Logic.CLASS_EN) do CLASS_BY_EN[squash(en)] = token end
for id, en in pairs(Logic.SPEC_EN) do SPEC_BY_EN[squash(en)] = id end
SPEC_BY_EN.feral = "FERAL"
SPEC_BY_EN.beastmastery = "BEAST_MASTERY"

-- A Pawn scale string read: { name, class, spec, values }, unknown stat names; nil, "format" when
-- the text is no Pawn string. "X" (Pawn's "never") and item type flags (IsSword=X) are left out:
-- Nestie knows what the class can use. Dps goes to the ranged slot for hunters and casters.
function Logic.ParsePawn(text, fallbackClass)
  if type(text) ~= "string" then return nil, "format" end
  local name, body = text:match("%(%s*Pawn%s*:%s*v%d+%s*:%s*\"([^\"]*)\"%s*:%s*(.-)%s*%)")
  if not name then return nil, "format" end
  local scale = { name = name, values = {} }
  local unknown = {}
  for pair in (body .. ","):gmatch("([^,]*),") do
    local key, value = pair:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
    if key == "Class" then
      scale.class = CLASS_BY_EN[squash(value)]
    elseif key == "Spec" then
      scale.spec = SPEC_BY_EN[squash(value)]
    elseif key and not key:match("^Is") and value ~= "X" then
      local mine, number = Logic.PAWN[key], tonumber(value)
      if mine and number then
        scale.values[mine] = number
      elseif key ~= "Speed" then
        unknown[#unknown + 1] = key
      end
    end
  end
  scale.class = scale.class or fallbackClass
  if scale.values.DPS and RANGED_DPS[scale.class] then
    scale.values.RDPS, scale.values.DPS = scale.values.DPS, nil
  end
  return scale, unknown
end

local function number(v)
  local s = string_format("%.3f", v):gsub("0+$", ""):gsub("%.$", "")
  return s
end

-- A scale as a Pawn string, every non-zero value written out (no Pawn template needed).
function Logic.ToPawn(name, class, weights)
  local parts = {}
  if class and Logic.CLASS_EN[class] then parts[1] = "Class=" .. Logic.CLASS_EN[class] end
  local dps = math_max(weights.DPS or 0, weights.RDPS or 0)
  for _, key in ipairs(Logic.ORDER) do
    local v = weights[key]
    if key == "DPS" then v = dps > 0 and dps or nil end
    if key ~= "RDPS" and v and v ~= 0 then parts[#parts + 1] = TO_PAWN[key] .. "=" .. number(v) end
  end
  return ("( Pawn: v1: \"%s\": %s )"):format(name, table_concat(parts, ", "))
end
