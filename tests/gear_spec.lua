-- Gear advisor (P15, docs/20-FEATURE-GEAR.md, ADR-028): Data/StatWeights and Gear.Logic (stats,
-- score, what an item replaces, who can use it, the scale that counts, Pawn strings), then the
-- module against a fake client: tooltip lines per scale, the cache, upgrade arrows on Blizzard's
-- bags, the merchant and quest rewards, settings, safe mode and /nestie debug gear.

local Logic, Weights, Rules
do
  local env = T.WoW.NewEnv()
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  Logic, Weights, Rules = ns.Modules.Gear.Logic, ns.Data.StatWeights, ns.Data.WeaponRules
end

describe("Data/StatWeights", function()
  it("has a leveling scale and three specs for every class, each with its main stat at 1", function()
    local known = {}
    for _, key in ipairs(Logic.ORDER) do known[key] = true end
    for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
      local w = Weights[class]
      expect(#w.specs).toBe(4)
      expect(w.specs[1]).toBe("LEVELING")
      for _, id in ipairs(w.specs) do
        local scale = w[id]
        expect(type(scale)).toBe("table")
        local top = 0
        for key, value in pairs(scale) do
          if not known[key] then error(class .. "." .. id .. " has an unknown stat " .. key) end
          if key ~= "CRIT" and key ~= "HIT" and key ~= "SCRIT" and key ~= "SHIT" and key ~= "DODGE" and key ~= "PARRY"
            and key ~= "BLOCK" and key ~= "DPS" and key ~= "RDPS" and key ~= "MP5" and key ~= "DEF" and value > top then
            top = value
          end
        end
        if top < 1 or top > 1.1 then error(class .. "." .. id .. " main stat is " .. top) end
        if id ~= "LEVELING" and not Logic.SPEC_EN[id] then error("no English name for " .. id) end
      end
    end
  end)
end)

describe("Data/StatWeights armor", function()
  it("gives armor a weight on every scale, so an item with nothing but armor still counts", function()
    for class, w in pairs(Weights) do
      for _, id in ipairs(w.specs) do
        if not (type(w[id].ARMOR) == "number" and w[id].ARMOR > 0) then error(class .. "." .. id .. " has no armor weight") end
      end
    end
  end)
end)

describe("Gear.Logic stats and score", function()
  it("reads the client's stat names, a weapon's DPS into the melee or ranged slot", function()
    local stats = Logic.Normalize({ ITEM_MOD_STRENGTH_SHORT = 7, ITEM_MOD_CRIT_MELEE_RATING_SHORT = 1,
      ITEM_MOD_CRIT_RATING_SHORT = 1, RESISTANCE0_NAME = 40, ITEM_MOD_UNKNOWN = 3 }, 12.5, false)
    expect(stats).toEqual({ STR = 7, CRIT = 2, ARMOR = 40, DPS = 12.5 })
    expect(Logic.Normalize({}, 20, true)).toEqual({ RDPS = 20 })
    -- The tooltip's armor line counts only when the client's stats leave armor out.
    expect({ Logic.Normalize({}, nil, false, 5), Logic.Normalize({ RESISTANCE0_NAME = 40 }, nil, false, 5) })
      .toEqual({ { ARMOR = 5 }, { ARMOR = 40 } })
    expect(Logic.Score({ STR = 7, CRIT = 1, DPS = 10 }, { STR = 1, CRIT = 10, DPS = 7 })).toBe(87)
  end)

  it("compares with what the item would replace", function()
    local eq = { [1] = { score = 50, equipLoc = "INVTYPE_HEAD" }, [11] = { score = 30 }, [12] = { score = 20 },
      [16] = { score = 100, equipLoc = "INVTYPE_WEAPON" }, [17] = { score = 40, equipLoc = "INVTYPE_SHIELD" } }
    expect(Logic.Base("INVTYPE_HEAD", eq)).toBe(50)
    expect(Logic.Base("INVTYPE_FINGER", eq)).toBe(20) -- the weaker ring
    expect(Logic.Base("INVTYPE_TRINKET", eq)).toBe(0) -- an empty slot
    expect(Logic.Base("INVTYPE_2HWEAPON", eq)).toBe(140) -- both hands
    expect(Logic.Base("INVTYPE_WEAPON", eq, false)).toBe(100) -- main hand only without dual wield
    expect(Logic.Base("INVTYPE_WEAPON", eq, true)).toBe(40) -- the weaker hand
    expect(Logic.Base("INVTYPE_SHIELD", eq)).toBe(40)
    local twoHand = { [16] = { score = 150, equipLoc = "INVTYPE_2HWEAPON" } }
    expect({ Logic.Base("INVTYPE_SHIELD", twoHand), Logic.Base("INVTYPE_WEAPON", twoHand, true) }).toEqual({ nil, 150 })
    expect({ Logic.Base("INVTYPE_BODY", eq), Logic.Base("INVTYPE_TABARD", eq) }).toEqual({ nil, nil })
  end)

  it("gives a percent with one decimal, or new for an empty slot", function()
    expect({ Logic.Percent(55, 50), Logic.Percent(40, 50), Logic.Percent(10, 0), Logic.Percent(0, 0), Logic.Percent(5, nil) })
      .toEqual({ 10, -20, "new", 0, nil })
    expect(Logic.Percent(52.345, 50)).toBe(4.7)
  end)
end)

describe("Gear.Logic who can use it", function()
  local function who(class, level, known)
    return { class = class, level = level, rules = Rules[class], knows = function(key) return known[key] == true end }
  end

  it("follows armor types and the level 40 step", function()
    local mail = { classID = 4, subclassID = 3, minLevel = 20 }
    expect({ Logic.Usable(mail, who("HUNTER", 30, {})) }).toEqual({ false, "armor", 40 })
    expect(Logic.Usable(mail, who("HUNTER", 40, {}))).toBe(true)
    expect({ Logic.Usable(mail, who("MAGE", 60, {})) }).toEqual({ false, "armor" })
    expect(Logic.Usable({ classID = 4, subclassID = 0 }, who("MAGE", 1, {}))).toBe(true) -- a ring
    expect({ Logic.Usable({ classID = 4, subclassID = 6 }, who("ROGUE", 60, {})) }).toEqual({ false, "armor" }) -- shield
  end)

  it("keeps an item for other classes (Classes: Priest) from everyone else", function()
    local robe = { classID = 4, subclassID = 1, minLevel = 20, classes = { PRIEST = true } }
    expect({ Logic.Usable(robe, who("MAGE", 30, {})) }).toEqual({ false, "class" })
    expect(Logic.Usable(robe, who("PRIEST", 30, {}))).toBe(true)
    expect(Logic.Usable({ classID = 4, subclassID = 1, classes = {} }, who("MAGE", 30, {}))).toBe(true)
  end)

  it("follows the weapon rules, the skill and the item's level", function()
    local sword = { classID = 2, subclassID = 7, minLevel = 25 }
    expect({ Logic.Usable(sword, who("WARRIOR", 20, { SWORD_1H = true })) }).toEqual({ false, "level", 25 })
    expect({ Logic.Usable(sword, who("WARRIOR", 30, {})) }).toEqual({ false, "skill" })
    expect(Logic.Usable(sword, who("WARRIOR", 30, { SWORD_1H = true }))).toBe(true)
    expect({ Logic.Usable(sword, who("PRIEST", 30, {})) }).toEqual({ false, "weapon" })
    local wand = { classID = 2, subclassID = 19 }
    expect({ Logic.Usable(wand, who("MAGE", 10, {})), (Logic.Usable(wand, who("ROGUE", 10, {}))) }).toEqual({ true, false })
    expect({ Logic.Usable({ classID = 0 }, who("MAGE", 10, {})) }).toEqual({ false, "weapon" })
  end)
end)

describe("Gear.Logic scales and Pawn strings", function()
  local specs = Weights.WARRIOR.specs

  it("picks Leveling below the cap and the deepest talent tree at it, unless the player chose", function()
    expect(Logic.ActiveScale("auto", specs, 30, 60, { 21, 0, 0 })).toBe("LEVELING")
    expect(Logic.ActiveScale("auto", specs, 60, 60, { 5, 31, 15 })).toBe("FURY")
    expect(Logic.ActiveScale("auto", specs, 60, 60, { 0, 0, 0 })).toBe("LEVELING")
    expect(Logic.ActiveScale("PROTECTION", specs, 30, 60, { 21, 0, 0 })).toBe("PROTECTION")
  end)

  it("reads a Pawn string: name, class, spec, values; leaves X and item flags out", function()
    local scale, unknown = Logic.ParsePawn('( Pawn: v1: "My Fury": Class=Warrior, Spec=Fury, Strength=1.5, Agility=1, '
      .. 'Ap=0.6, CritRating=12, Dps=7.25, IsSword=X, Speed=2, MetaSocket=30 )')
    expect({ scale.name, scale.class, scale.spec }).toEqual({ "My Fury", "WARRIOR", "FURY" })
    expect(scale.values).toEqual({ STR = 1.5, AGI = 1, AP = 0.6, CRIT = 12, DPS = 7.25 })
    expect(unknown).toEqual({ "MetaSocket" })
    local hunter = Logic.ParsePawn('( Pawn: v1: "Bow": Class=Hunter, Spec=Beast Mastery, Agility=1, Dps=4 )')
    expect({ hunter.spec, hunter.values }).toEqual({ "BEAST_MASTERY", { AGI = 1, RDPS = 4 } })
    expect(Logic.ParsePawn('( Pawn: v1: "Mine": Stamina=1 )', "PRIEST").class).toBe("PRIEST")
    expect({ Logic.ParsePawn("Strength=1") }).toEqual({ nil, "format" })
  end)

  it("writes every value out, and reads its own string back", function()
    local text = Logic.ToPawn("Fury", "WARRIOR", Weights.WARRIOR.FURY)
    expect(text).toBe('( Pawn: v1: "Fury": Class=Warrior, Strength=1, Agility=0.6, Stamina=0.25, Armor=0.02, Ap=0.5, '
      .. 'CritRating=11, HitRating=13, Dps=7 )')
    local back = Logic.ParsePawn(text)
    expect(back.values).toEqual(Weights.WARRIOR.FURY)
    local mage = Logic.ParsePawn(Logic.ToPawn("Leveling", "MAGE", Weights.MAGE.LEVELING))
    expect(mage.values).toEqual(Weights.MAGE.LEVELING)
    expect(Logic.Merge({ STR = 1, AGI = 0.6 }, { AGI = 0.9, HIT = 10 })).toEqual({ STR = 1, AGI = 0.9, HIT = 10 })
  end)
end)
