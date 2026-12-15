-- Professions module (P20, docs/24-FEATURE-PROFESSIONS.md, ADR-041, ADR-067): Logic (key mode, fishing
-- casts, key strings, mouse buttons, the lure on the key, sound options, session counting, values, rates,
-- clock, history), one-key fishing against a fake client (overrides, the line out, combat, safe mode,
-- choosing the key with the keyboard or the mouse, putting a lure on with the key), the
-- sound enhancer (held options, linger, the player's change), gathering sessions (fishing, mining,
-- all; pause, stop, history, /reload, start on the first cast), the session window, /craftbuddy session,
-- /craftbuddy debug fishing and the page.

local Logic
do
  local env = T.WoW.NewEnv()
  Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.Professions.Logic
end

describe("Professions.Logic", function()
  it("casts out of the water, reels while the line is out, and stays off otherwise", function()
    local base = { enabled = true, keys = 1, spell = "Fishing", pole = true }
    local function with(t) local s = {} for k, v in pairs(base) do s[k] = v end for k, v in pairs(t) do s[k] = v end return s end
    expect({ Logic.KeyMode(base), Logic.KeyMode(with({ channeling = true })), Logic.KeyMode(with({ inCombat = true, channeling = true })),
      Logic.KeyMode(with({ keys = 0 })), Logic.KeyMode(with({ spell = false })), Logic.KeyMode(with({ enabled = false })),
      Logic.KeyMode(with({ safeMode = true })), Logic.KeyMode(with({ pole = false })),
      Logic.KeyMode(with({ pole = false, channeling = true })), Logic.KeyMode(with({ pole = false, lure = 6530 })) })
      .toEqual({ "cast", "reel", "off", "off", "off", "off", "off", "off", "reel", "off" })
    -- the keys that fish: CraftBuddy's own first, then the game's Key Bindings for it, each once (ADR-070)
    expect({ Logic.FishingKeys("F", { "G", "F" }), Logic.FishingKeys(nil, { "G" }), Logic.FishingKeys("", {}) })
      .toEqual({ { "F", "G" }, { "G" }, {} })
    expect({ Logic.KeyMode(with({ lure = 6530 })), Logic.KeyMode(with({ lure = 6530, channeling = true })),
      Logic.KeyMode(with({ lure = 6530, inCombat = true })), Logic.KeyMode(with({ lure = 6530, keys = 0 })) })
      .toEqual({ "lure", "reel", "off", "off" })
  end)

  it("knows Fishing by its ID or by the client's name for it", function()
    local ids, names = Logic.SpellSet(Logic.FISHING_SPELLS), { Fishing = true, ["Pêche"] = true }
    expect({ Logic.IsFishingCast(7620, nil, ids, names), Logic.IsFishingCast(99999, "Pêche", ids, names),
      Logic.IsFishingCast(2575, "Mining", ids, names), Logic.IsFishingCast(nil, nil, ids, names) })
      .toEqual({ true, true, false, false })
  end)

  it("writes keys with modifiers in the client's order and waits past a bare modifier", function()
    expect({ Logic.KeyString("F"), Logic.KeyString("F", true, true, true), Logic.KeyString("G", false, false, true),
      Logic.KeyString("LSHIFT", false, false, true), Logic.KeyString("") })
      .toEqual({ "F", "ALT-CTRL-SHIFT-F", "SHIFT-G", nil, nil })
  end)

  it("names mouse buttons as key bindings and leaves the left and right ones alone", function()
    expect({ Logic.MouseKey("MiddleButton"), Logic.MouseKey("Button4"), Logic.MouseKey("Button5"), Logic.MouseKey("Button31"),
      Logic.MouseKey("LeftButton"), Logic.MouseKey("RightButton"), Logic.MouseKey("Button32"), Logic.MouseKey(nil) })
      .toEqual({ "BUTTON3", "BUTTON4", "BUTTON5", "BUTTON31", nil, nil, nil, nil })
    expect(Logic.KeyString(Logic.MouseKey("Button4"), false, false, true)).toBe("SHIFT-BUTTON4")
  end)

  it("picks the lure the key puts on and judges what became of it", function()
    local bags = { [6533] = 1, [6530] = 2, [6529] = 5 }
    local base = { enabled = true, pole = true, lured = false, now = 100, countOf = function(id) return bags[id] end,
      usable = function(id) return id ~= 6533 end, skipped = {} }
    local function with(t) local r = {} for k, v in pairs(base) do r[k] = v end for k, v in pairs(t) do r[k] = v end return r end
    local unknown = with({})
    unknown.lured = nil -- the client does not say (hidden in combat)
    expect({ Logic.LureToApply(base), Logic.LureToApply(with({ usable = function() return nil end })),
      Logic.LureToApply(with({ skipped = { [6530] = true } })), Logic.LureToApply(with({ skipped = { [6530] = true, [6529] = true } })),
      Logic.LureToApply(with({ lured = true })), Logic.LureToApply(unknown), Logic.LureToApply(with({ pole = false })),
      Logic.LureToApply(with({ enabled = false })), Logic.LureToApply(with({ pending = 95 })), Logic.LureToApply(with({ pending = 90 })) })
      .toEqual({ 6530, 6533, 6529, nil, nil, nil, nil, nil, nil, 6530 })
    expect({ Logic.LureOutcome(true, 1), Logic.LureOutcome(false, 1), Logic.LureOutcome(false, 2), Logic.LureOutcome(nil, 2) })
      .toEqual({ "landed", "retry", "skip", nil })
  end)

  it("names the best lure in the bags and when to remind", function()
    local bags = { [6529] = 3, [6530] = 2 }
    expect({ Logic.BestLure(function(id) return bags[id] end) }).toEqual({ 6530, 2 })
    expect(Logic.BestLure(function() return 0 end)).toBeNil()
    local base = { enabled = true, pole = true, lured = false, best = 6530, now = 100 }
    local function with(t) local r = {} for k, v in pairs(base) do r[k] = v end for k, v in pairs(t) do r[k] = v end return r end
    expect({ Logic.LureReminder(base), Logic.LureReminder(with({ last = 50 })), Logic.LureReminder(with({ last = -20 })),
      Logic.LureReminder(with({ lured = true })), Logic.LureReminder(with({ pole = false })),
      Logic.LureReminder(with({ enabled = false })), Logic.LureReminder(with({ best = false })),
      Logic.LureReminder(with({ best = false, told = true })) })
      .toEqual({ "lure", nil, "lure", nil, nil, nil, "empty", nil })
  end)

  it("counts the skill gained and knows when the trainer has the next rank", function()
    local tiers = { { max = 75, at = 50, level = 10, next = "JOURNEYMAN" }, { max = 150, at = 125, level = 20, next = "EXPERT" } }
    expect({ Logic.SkillGain(120, 131), Logic.SkillGain(nil, 131), Logic.SkillGain(140, 131) }).toEqual({ 11, 0, 0 })
    expect({ Logic.NextRank(125, 150, 20, tiers), Logic.NextRank(124, 150, 20, tiers), Logic.NextRank(125, 150, 19, tiers),
      Logic.NextRank(60, 75, 12, tiers), Logic.NextRank(nil, 75, 60, tiers) })
      .toEqual({ "EXPERT", nil, nil, "JOURNEYMAN", nil })
  end)

  it("finds fish by name, the ones starting with it first", function()
    local items = { [1] = "Raw Brilliant Smallfish", [2] = "Oily Blackmouth", [3] = "Raw Longjaw Mud Snapper", [4] = "Blackmouth Oil" }
    local function nameOf(id) return items[id] end
    expect({ Logic.FishSearch(items, "black", nameOf, string.lower, 6), Logic.FishSearch(items, "RAW", nameOf, string.lower, 1),
      Logic.FishSearch(items, "", nameOf, string.lower, 6) })
      .toEqual({ { 4, 2 }, { 1 }, {} })
  end)

  it("tells where an item is caught: within reach, nearer, likelier first", function()
    local data = {
      areas = { [12] = { 1429, -70, { 6291, 58.8, 6358, 1 } }, [33] = { 1434, 130, { 6358, 10 } }, [40] = { 1436, -20, { 6358, 15 } } },
      holes = { { "Oily Blackmouth School", { 6358, 85 }, { [1436] = { 30, 40, 60, 70 } } } },
    }
    local rows = Logic.WhereRows(data, 6358)
    local yards = { [12] = 500, [40] = 2000 }
    for _, r in ipairs(rows) do r.yards = r.kind == "hole" and 2100 or yards[r.area] end
    Logic.SortWhere(rows, 100)
    local out = {}
    for i, r in ipairs(rows) do out[i] = (r.area or r.name) .. ":" .. tostring(r.reachable) end
    expect(out).toEqual({ "12:true", "40:true", "Oily Blackmouth School:true", "33:false" })
    expect({ rows[3].base, rows[3].chance }).toEqual({ -20, 85 })
    Logic.SortWhere(rows, nil)
    expect(rows[4].area).toBe(33) -- another continent goes last
    expect({ Logic.SkillRange(-70) }).toEqual({ 1, 25 })
    expect({ Logic.SkillRange(130) }).toEqual({ 130, 225 })
    expect({ { Logic.NearestSpot({ 30, 40, 60, 70 }, 58, 69) }, { Logic.NearestSpot({ 30, 40, 60, 70 }) }, Logic.MapSpots(data, 1436) })
      .toEqual({ { 60, 70 }, { 30, 40 }, { 30, 40, 60, 70 } })
    expect(Logic.HereRows(data, 1429)).toEqual({ { area = 12, base = -70, fish = { { itemID = 6291, chance = 58.8 }, { itemID = 6358, chance = 1 } } } })
  end)

  it("ranks the recipes by the gold a skill point costs now", function()
    local prices = { [2840] = 10, [2589] = 13, [774] = nil, [2880] = 100 }
    local bags = { [2840] = 7, [2589] = 1 }
    local recipes = {
      { name = "Copper Bar", difficulty = "trivial", reagents = { { itemID = 2770, count = 1 } } },
      { name = "Bronze Tube", difficulty = "medium", reagents = { { itemID = 2840, count = 2 } } }, -- 20 / 0.75
      { name = "Rough Blasting Powder", difficulty = "optimal", reagents = { { itemID = 2589, count = 1 } } }, -- 13 / 1
      { name = "Handful of Bolts", difficulty = "easy", reagents = { { itemID = 2840, count = 1 } } }, -- 10 / 0.25
      { name = "Gem Thing", difficulty = "optimal", reagents = { { itemID = 774, count = 1 }, { itemID = 2880, count = 1 } } },
      { name = "No Reagents", difficulty = "optimal", reagents = {} },
    }
    local plan = Logic.SkillUpPlan(recipes, function(id) return prices[id] end, function(id) return bags[id] or 0 end, 6)
    local out = {}
    for i, e in ipairs(plan) do out[i] = e.recipe.name .. ":" .. math.floor(e.perPoint + 0.5) .. ":" .. e.canMake .. ":" .. tostring(e.unknown) end
    expect(out).toEqual({ "Rough Blasting Powder:13:1:false", "Bronze Tube:27:3:false", "Handful of Bolts:40:7:false",
      "Gem Thing:100:0:true" })
    expect(#Logic.SkillUpPlan(recipes, function(id) return prices[id] end, function() return 0 end, 2)).toBe(2)
    -- one colour (the guide's tabs, P35), and how many of each colour are worth a craft
    local orange = Logic.SkillUpPlan(recipes, function(id) return prices[id] end, function() return 0 end, 6, "optimal")
    expect({ #orange, orange[1].recipe.name, orange[2].recipe.name }).toEqual({ 2, "Rough Blasting Powder", "Gem Thing" })
    expect(#Logic.SkillUpPlan(recipes, function(id) return prices[id] end, function() return 0 end, 6, "medium")).toBe(1)
    expect(Logic.ColorCounts(recipes)).toEqual({ optimal = 2, medium = 1, easy = 1 })
  end)

  it("finds what the profession makes that is an upgrade: known recipes first, then the trainer's, cheaper first", function()
    local prices = { [2589] = 10, [2592] = 30 }
    local gear = { [2568] = true, [2570] = true, [2580] = true, [4343] = true, [4312] = true }
    local window = {
      { name = "Linen Cloak", difficulty = "medium", item = 2570, reagents = { { itemID = 2589, count = 2 } } },
      { name = "Brown Linen Vest", difficulty = "optimal", item = 2568, reagents = { { itemID = 2589, count = 1 } } },
      { name = "Bolt of Linen Cloth", difficulty = "easy", item = 2996, reagents = { { itemID = 2589, count = 2 } } },
    }
    local data = {
      { spell = 1, item = 2570, source = "trainer", learn = 1, yellow = 25, gray = 55, price = 10, reagents = {} }, -- known
      { spell = 2, item = 2580, source = "trainer", learn = 50, yellow = 80, gray = 110, price = 200,
        reagents = { { itemID = 2592, count = 1 } } },
      { spell = 3, item = 4343, source = "trainer", learn = 70, yellow = 95, gray = 125, price = 300, reagents = {} }, -- later
      { spell = 4, item = 4312, source = "item", recipeItem = 99, learn = 40, yellow = 60, gray = 90, reagents = {} }, -- a drop
      { spell = 5, item = 2996, source = "trainer", learn = 1, yellow = 25, gray = 55, price = 10, reagents = {} }, -- cloth
    }
    local candidates = Logic.UpgradeCandidates({ recipes = window, data = data, rank = 60,
      known = function(r) return r.spell == 1 end, priceOf = function(id) return prices[id] end,
      gear = function(id) return gear[id] == true end })
    local out = {}
    for i, c in ipairs(candidates) do out[i] = c.item .. ":" .. tostring(c.known) .. ":" .. c.color .. ":" .. tostring(c.cost) end
    expect(out).toEqual({ "2570:true:medium:20", "2568:true:optimal:10", "2580:false:optimal:30" })
    expect(candidates[3].learnCost).toBe(200)
    local answers = { [2570] = true, [2568] = true, [2580] = true }
    local plan, total, pending, hidden = Logic.UpgradePlan(candidates, function(id) return answers[id] end, 8)
    out = {}
    for i, c in ipairs(plan) do out[i] = c.item end
    expect({ out, total, pending }).toEqual({ { 2568, 2570, 2580 }, 3, 0 })
    answers = { [2570] = true, [2568] = nil, [2580] = false } -- the vest not known yet
    plan, total, pending = Logic.UpgradePlan(candidates, function(id) return answers[id] end, 8)
    expect({ #plan, plan[1].item, total, pending }).toEqual({ 1, 2570, 1, 1 })
    answers = { [2570] = true, [2568] = true, [2580] = true }
    plan, total = Logic.UpgradePlan(candidates, function(id) return answers[id] end, 2)
    expect({ #plan, total }).toEqual({ 2, 3 })
    -- the biggest upgrade first, those without a percentage after them in the old order
    local pct = { [2570] = 4.5, [2580] = 12 }
    local byPct = { pct = function(id) return pct[id] end }
    plan = Logic.UpgradePlan(candidates, function(id) return answers[id] end, 8, byPct)
    out = {}
    for i, c in ipairs(plan) do out[i] = c.item end
    expect(out).toEqual({ 2580, 2570, 2568 })
    plan, total = Logic.UpgradePlan(candidates, function(id) return answers[id] end, 1, byPct)
    expect({ plan[1].item, total }).toEqual({ 2580, 3 })
    -- what needs a higher level: marked, or left out and counted with "only my level"
    local needs = { [2580] = 20, [2570] = 5 }
    local opts = { pct = byPct.pct, level = 10, needs = function(id) return needs[id] end }
    plan, total, pending, hidden = Logic.UpgradePlan(candidates, function(id) return answers[id] end, 8, opts)
    expect({ plan[1].item, plan[1].needs, plan[2].needs == nil, total, hidden }).toEqual({ 2580, 20, true, 3, 0 })
    opts.onlyLevel = true
    plan, total, pending, hidden = Logic.UpgradePlan(candidates, function(id) return answers[id] end, 8, opts)
    out = {}
    for i, c in ipairs(plan) do out[i] = c.item end
    expect({ out, total, hidden }).toEqual({ { 2570, 2568 }, 2, 1 })
  end)

  it("raises effects and quiets the rest while fishing", function()
    expect(Logic.SoundCVars({ volume = 80, quiet = true, background = true })).toEqual({
      Sound_EnableAllSound = "1", Sound_EnableSFX = "1", Sound_SFXVolume = "1", Sound_MasterVolume = "0.80",
      Sound_MusicVolume = "0", Sound_AmbienceVolume = "0", Sound_DialogVolume = "0", Sound_EnableSoundWhenGameIsInBG = "1",
      Sound_EnablePetSounds = "0", Sound_EnableEmoteSounds = "0", Sound_EnableErrorSpeech = "0",
    })
    expect(Logic.SoundCVars({ volume = 250, quiet = false, background = false })).toEqual({
      Sound_EnableAllSound = "1", Sound_EnableSFX = "1", Sound_SFXVolume = "1", Sound_MasterVolume = "1.00",
    })
  end)

  it("times a session without its pauses", function()
    local s = Logic.NewSession("fishing", 1000)
    expect({ Logic.Elapsed(s, 1100), Logic.IsPaused(s) }).toEqual({ 100, false })
    Logic.Pause(s, 1100)
    expect({ Logic.Elapsed(s, 5000), Logic.IsPaused(s) }).toEqual({ 100, true })
    Logic.Resume(s, 5000)
    expect(Logic.Elapsed(s, 5060)).toBe(160)
  end)

  it("tells where loot comes from and what a session counts", function()
    expect({ Logic.SourceOf({ fishing = true }), Logic.SourceOf({ gather = { kind = "mining", at = 10 }, now = 12 }),
      Logic.SourceOf({ gather = { kind = "mining", at = 10 }, now = 20 }), Logic.SourceOf({}) })
      .toEqual({ "fishing", "mining", "other", "other" })
    expect({ Logic.Counts("fishing", "fishing"), Logic.Counts("mining", "fishing"), Logic.Counts("all", "other"),
      Logic.Counts("herbalism", "herbalism"), Logic.CountsCasts("fishing"), Logic.CountsCasts("mining") })
      .toEqual({ true, false, true, true, true, false })
  end)

  it("values items, most valuable first, with the money", function()
    local prices = { [1] = { 100, "auction" }, [2] = { 30, "vendor" } }
    local list, total = Logic.Valued({ [1] = 2, [2] = 10, [3] = 4 }, 50, function(id)
      local p = prices[id]
      if p then return p[1], p[2] end
    end)
    expect(total).toBe(2 * 100 + 10 * 30 + 50)
    expect({ list[1].itemID, list[2].itemID, list[3].itemID, list[1].from, list[3].total }).toEqual({ 2, 1, 3, "vendor", 0 })
    expect(Logic.ItemCount({ [1] = 2, [2] = 10 })).toBe(12)
  end)

  it("gives rates, the hook rate and the clock", function()
    expect({ Logic.PerHour(10, 59), Logic.PerHour(10, 600), Logic.HitRate(8, 9), Logic.HitRate(1, 0), Logic.HitRate(5, 4) })
      .toEqual({ nil, 60, 89, nil, 100 })
    expect({ Logic.Clock(0), Logic.Clock(2530), Logic.Clock(3725) }).toEqual({ "0:00", "42:10", "1:02:05" })
  end)

  it("keeps a session with loot or time, and the newest history first", function()
    local s = Logic.NewSession("mining", 0)
    expect({ Logic.ShouldKeep(s, 30), Logic.ShouldKeep(s, 60) }).toEqual({ false, true })
    Logic.AddItem(s, 2770, 3)
    Logic.AddItem(s, 2770, 0)
    expect(Logic.ShouldKeep(s, 1)).toBe(true)
    local r = Logic.Record(s, 90, 1500)
    expect(r).toEqual({ kind = "mining", started = 0, duration = 90, items = { [2770] = 3 }, catches = 0, casts = 0, money = 0, value = 1500 })
    local history = { { kind = "a" }, { kind = "b" } }
    Logic.PushHistory(history, { kind = "c" }, 2)
    expect({ #history, history[1].kind, history[2].kind }).toEqual({ 2, "c", "a" })
  end)
end)

---------------------------------------------------------------------------
-- A fake client: Fishing known (7620), key bindings with overrides, CVars, a loot window, money.
---------------------------------------------------------------------------

local NAMES = { [7620] = "Fishing", [7731] = "Fishing", [131474] = "Fishing", [2575] = "Mining", [2366] = "Herb Gathering",
  [8613] = "Skinning", [133] = "Fireball" }
local ITEMS = { -- name, quality, icon, vendor price, class, subclass, equip slot
  [6303] = { "Raw Slitherskin Mackerel", 1, 133918, 1 }, [6358] = { "Oily Blackmouth", 1, 134300, 4 },
  [2770] = { "Copper Ore", 1, 134566, 5 }, [2589] = { "Linen Cloth", 1, 132889, 13 },
  [6256] = { "Fishing Pole", 1, 132932, 5, 2, 20 }, [2132] = { "Short Staff", 1, 135145, 3, 2, 10 },
  [6529] = { "Shiny Bauble", 1, 134335, 1 }, [6530] = { "Nightcrawlers", 1, 134324, 2 },
  -- what a tailor makes: two pieces of gear, cloth, a bag (worn in a bag slot, not gear)
  [2568] = { "Brown Linen Vest", 1, 132719, 10, 4, 1, "INVTYPE_CHEST" }, [2570] = { "Linen Cloak", 1, 133753, 5, 4, 1, "INVTYPE_CLOAK" },
  [2996] = { "Bolt of Linen Cloth", 1, 132889, 25 }, [4238] = { "Linen Bag", 1, 133622, 30, 1, 0, "INVTYPE_BAG" },
  [6351] = { "Dented Crate", 1, 132594, 2 }, -- a container with a token price of its own (user report 2026-11-21)
  [280001] = { "Forever's Own Trunk", 1, 132594, 0 }, -- not in Data/Containers: its tooltip says it opens
}

local function start(opts)
  opts = opts or {}
  local s = {
    known = { [7620] = opts.knowsFishing ~= false }, bindings = { F = "JUMP", SPACE = "JUMP" }, overrides = {},
    cvars = { SoftTargetInteract = "1", SoftTargetInteractArc = "0", SoftTargetInteractRange = "10",
      SoftTargetInteractRangeIsHard = "1", SoftTargetIconInteract = "0", Sound_EnableAllSound = "1", Sound_EnableSFX = "1",
      Sound_MasterVolume = "0.5", Sound_SFXVolume = "0.6", Sound_MusicVolume = "0.4", Sound_AmbienceVolume = "0.6",
      Sound_DialogVolume = "1.0", Sound_EnableSoundWhenGameIsInBG = "0", Sound_EnablePetSounds = "1", Sound_EnableEmoteSounds = "1",
      ActionButtonUseKeyDown = "1" },
    unusable = {},
    loot = nil, money = 1000, lockdown = false, channel = nil, epoch = 1800000000,
    mainHand = opts.mainHand, lured = false, bags = opts.bags or {}, skills = opts.skills or {}, skillMax = {}, level = 30,
    mapNames = { [1429] = "Elwynn Forest", [1436] = "Westfall", [1437] = "Wetlands", [1411] = "Durotar" },
    areaNames = { [12] = "Elwynn Forest", [2] = "Longshore", [40] = "Westfall" },
  }
  for k, v in pairs(opts.bindings or {}) do s.bindings[k] = v end
  local ctl
  local function keysOf(action)
    local keys = {}
    for key, a in pairs(s.bindings) do if a == action then keys[#keys + 1] = key end end
    table.sort(keys)
    return unpack(keys)
  end
  local globals = {
    UISpecialFrames = {},
    time = function() return s.epoch end,
    InCombatLockdown = function() return s.lockdown end,
    IsPlayerSpell = function(id) return s.known[id] == true end,
    C_Spell = { GetSpellName = function(id) return NAMES[id] end, GetSpellTexture = function() return 136245 end },
    GetBindingKey = keysOf,
    GetBindingAction = function(key, override)
      if override and s.overrides[key] then return s.overrides[key] end
      return s.bindings[key] or ""
    end,
    GetBindingText = function(key) return key end,
    SetBinding = function(key, action)
      s.bindings[key] = action
      if ctl and s.bindingEvents ~= false then ctl.Fire("UPDATE_BINDINGS") end
      return true
    end,
    GetCurrentBindingSet = function() return 1 end,
    SaveBindings = function() s.saved = (s.saved or 0) + 1 end,
    SetOverrideBindingSpell = function(_, _, key, spell) s.overrides[key] = "SPELL " .. spell end,
    SetOverrideBinding = function(_, _, key, action) s.overrides[key] = action end,
    SetOverrideBindingClick = function(_, _, key, name, button) s.overrides[key] = "CLICK " .. name .. ":" .. button end,
    ClearOverrideBindings = function() s.overrides = {} end,
    BINDING_NAME_JUMP = "Jump",
    IsAltKeyDown = function() return false end,
    IsControlKeyDown = function() return false end,
    IsShiftKeyDown = function() return s.shift == true end,
    C_CVar = {
      GetCVar = function(name) return s.cvars[name] end,
      SetCVar = function(name, value)
        s.cvars[name] = tostring(value)
        if ctl then ctl.Fire("CVAR_UPDATE", name, tostring(value)) end
        return true
      end,
    },
    UnitChannelInfo = function()
      if s.channel then return NAMES[s.channel], "", 136245, 0, 1, false, false, s.channel end
    end,
    IsFishingLoot = function() return s.loot ~= nil and s.loot.fishing == true end,
    GetNumLootItems = function() return s.loot and #s.loot.slots or 0 end,
    GetLootSlotType = function(i) return s.loot.slots[i].money and 2 or 1 end,
    GetLootSlotLink = function(i)
      local slot = s.loot.slots[i]
      if slot.id then return "|cffffffff|Hitem:" .. slot.id .. "::::::::1:::::|h[x]|h|r" end
    end,
    GetLootSlotInfo = function(i) local slot = s.loot.slots[i] return 134400, "x", slot.count or 1 end,
    GetMoney = function() return s.money end,
    C_Item = {
      GetItemInfo = function(id)
        local i = ITEMS[id]
        if i then return i[1], "|Hitem:" .. id .. "|h", i[2], 1, 1, "", "", 20, "", i[3], i[4] end
      end,
      GetItemInfoInstant = function(id)
        local i = ITEMS[id]
        return id, "", "", i and i[7] or "", i and i[3] or 134400, i and i[5] or 7, i and i[6] or 0
      end,
      GetItemCount = function(id) return s.bags[id] or 0 end,
      IsUsableItem = function(id) return s.unusable[id] ~= true end,
    },
    GetInventoryItemID = function(_, slot) if slot == 16 then return s.mainHand end end,
    GetWeaponEnchantInfo = function() return s.lured == true, s.lured and (s.lureLeft or 300000) or nil, 0, 0, false, nil, 0, 0 end,
    C_SkillInfo = { GetSkillLineInfoByID = function(line)
      local rank = s.skills[line]
      if rank then return { name = "x", rank = rank, maxRank = s.skillMax[line] or 150 } end
    end },
    UnitLevel = function() return s.level end,
    GetNumTradeSkills = function() return s.trade and #s.trade or 0 end,
    GetTradeSkillInfo = function(i) local r = s.trade[i] return r[1], r[2], 0 end,
    GetTradeSkillIcon = function() return 136243 end,
    GetTradeSkillItemLink = function(i) return "|Hitem:" .. (s.trade[i].made or 0) .. "|h" end,
    GetTradeSkillNumMade = function() return 1 end,
    GetTradeSkillNumReagents = function(i) return #(s.trade[i].reagents or {}) end,
    GetTradeSkillReagentInfo = function(i, n) local g = s.trade[i].reagents[n] return "x", 134400, g[2], 0 end,
    GetTradeSkillReagentItemLink = function(i, n) return "|Hitem:" .. s.trade[i].reagents[n][1] .. "|h" end,
    GetTradeSkillLine = function() return s.tradeLine or "Engineering", 60, 75 end,
    C_Map = {
      GetMapInfo = function(id) local n = s.mapNames[id] if n then return { name = n } end end,
      GetAreaInfo = function(id) return s.areaNames[id] end,
    },
    MenuUtil = { CreateContextMenu = function() end },
  }
  if opts.auctionator then
    globals.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return opts.auctionator[id] end } } }
  end
  if opts.pawn then -- Pawn's contract (Pawn.lua): true, false, or nil while it is not sure yet
    s.pawnAsked = 0
    globals.PawnIsReady = function() return true end
    globals.PawnShouldItemLinkHaveUpgradeArrow = function(l)
      s.pawnAsked = s.pawnAsked + 1
      return opts.pawn[tonumber(tostring(l):match("item:(%d+)"))]
    end
  end
  local env
  env, ctl = T.WoW.NewEnv({ globals = globals })
  ctl.unknownEvents.TRADE_SKILL_UPDATE = true -- gone from the Mainline client Forever runs on (3.4.2 user report)
  if opts.auctionator then ctl.loadedAddons.Auctionator = true end
  if opts.pawn then ctl.loadedAddons.Pawn = true end
  for _, name in ipairs(opts.addons or {}) do ctl.loadedAddons[name] = true end
  -- the Auctions module hears profession windows too (its cost strip, docs/27): off here, so these tests see
  -- only the Professions module's listeners
  env.CraftBuddyDB = { modules = { Professions = opts.saved, Auction = { enabled = false }, Gear = opts.gear } }
  env.CraftBuddyCharDB = opts.charSaved
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
  ctl.Advance(0)
  local P = ns.Modules.Professions
  local t = { s = s, ns = ns, ctl = ctl, env = env, P = P, M = P.Module, Fishing = P.Fishing, Sessions = P.Sessions, Hud = P.Hud }
  function t.set(path, value) ns.DB:Set("modules.Professions." .. path, value) end
  function t.cast(id)
    s.channel = id or 7620
    ctl.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-1", s.channel)
  end
  function t.reel()
    local id = s.channel
    s.channel = nil
    ctl.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-1", id)
  end
  function t.fight(on)
    if on then
      ctl.Fire("PLAYER_REGEN_DISABLED") -- the lockdown starts after this event
      s.lockdown = true
    else
      s.lockdown = false -- and ends before this one
      ctl.Fire("PLAYER_REGEN_ENABLED")
    end
  end
  -- A loot window: slots = { { id, count } | { money = copper } }; take() clears every slot.
  function t.loot(slots, fishing, moneyGained)
    s.loot = { slots = slots, fishing = fishing }
    ctl.Fire("LOOT_READY", true)
    ctl.Fire("LOOT_OPENED", true)
    for i in ipairs(slots) do ctl.Fire("LOOT_SLOT_CLEARED", i) end
    s.money = s.money + (moneyGained or 0)
    s.loot = nil
    ctl.Fire("LOOT_CLOSED")
  end
  -- the wall clock and the timers move on together
  function t.wait(seconds)
    s.epoch = s.epoch + seconds
    ctl.Advance(seconds)
  end
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  function t.lastChat() return ctl.chat[#ctl.chat] end
  -- The fishing key on the lure button: the client clicks it on the key's press and on its release.
  function t.press()
    local button = env[P.Fishing.LURE_BUTTON]
    button:GetScript("PostClick")(button, "LeftButton", true)
    button:GetScript("PostClick")(button, "LeftButton", false)
  end
  -- The pole's lure changed (or the bags, or the main hand): the client tells.
  function t.pole(lured)
    if lured ~= nil then s.lured = lured end
    ctl.Fire("UNIT_INVENTORY_CHANGED", "player")
  end
  return t
end

describe("One-key fishing", function()
  local POLE, STAFF = 6256, 2132
  local function hand(t, itemID, slot)
    if (slot or 16) == 16 then t.s.mainHand = itemID end
    t.ctl.Fire("PLAYER_EQUIPMENT_CHANGED", slot or 16, itemID ~= nil)
  end

  it("does nothing and hears only key binding changes until the player sets a key", function()
    local t = start({ mainHand = POLE, saved = { sound = { enabled = false }, lure = { enabled = false } } }) -- they hear the line too
    expect({ t.Fishing:GetMode(), next(t.s.overrides), t.ns.Events:Has("UNIT_SPELLCAST_CHANNEL_START"),
      t.ns.Events:Has("UPDATE_BINDINGS") }).toEqual({ "off", nil, false, true })
    t.Fishing:SetKey("F")
    t.cast()
    expect({ t.ns.Events:Has("UNIT_SPELLCAST_CHANNEL_START"), t.s.overrides.F }).toEqual({ true, "INTERACTTARGET" })
  end)

  it("keeps the key's own binding and fishes with it only while a fishing pole is in the main hand (ADR-070)", function()
    local t = start({ mainHand = POLE })
    expect(t.Fishing:SetKey("F")).toBe(true)
    expect(t.lastChat()).toContain("F casts and hooks while a fishing pole is in your main hand. Without the pole it stays Jump")
    expect({ t.s.bindings.F, t.s.saved, t.M.db.oneKey.key, t.s.overrides.F, t.Fishing:GetMode() })
      .toEqual({ "JUMP", nil, "F", "SPELL Fishing", "cast" })
    hand(t, STAFF) -- a weapon: the key is the player's own again
    expect({ t.s.overrides.F, t.Fishing:GetMode(), t.s.bindings.F }).toEqual({ nil, "off", "JUMP" })
    hand(t, STAFF, 17) -- the off hand changes nothing
    hand(t, POLE)
    expect(t.s.overrides.F).toBe("SPELL Fishing")
    hand(t, nil) -- the pole off, the hand empty
    expect({ t.s.overrides.F, t.Fishing:GetMode() }).toEqual({ nil, "off" })
    t.env.SetBinding("F", "ACTIONBUTTON1") -- the player binds a skill to F: CraftBuddy's key stays
    hand(t, POLE)
    expect({ t.s.overrides.F, t.s.bindings.F, t.Fishing:GetKeys() }).toEqual({ "SPELL Fishing", "ACTIONBUTTON1", { "F" } })
    expect(t.s.saved).toBeNil() -- the player's key bindings were never written
  end)

  it("keeps the key an older CraftBuddy bound, says once how to get the skill back, and never writes the bindings", function()
    local t = start({ mainHand = POLE, bindings = { F = "CRAFTBUDDY_FISHING" } })
    expect({ t.M.db.oneKey.key, t.M.db.oneKey.adopted, t.s.overrides.F }).toEqual({ "F", true, "SPELL Fishing" })
    expect(table.concat(t.ctl.chat, "\n")).toContain("An older CraftBuddy put fishing on F in your key bindings")
    local said = #t.ctl.chat
    t.env.SetBinding("F", "ACTIONBUTTON1") -- the skill goes back on F
    t.set("oneKey.enabled", false)
    t.set("oneKey.enabled", true)
    expect({ t.s.overrides.F, t.Fishing:GetKeys(), #t.ctl.chat, t.s.saved }).toEqual({ "SPELL Fishing", { "F" }, said, nil })
    hand(t, STAFF)
    expect(t.s.overrides.F).toBeNil() -- F is the skill again
  end)

  it("says to put a pole on when CraftBuddy's own key binding is pressed without one", function()
    local t = start({ bindings = { G = "CRAFTBUDDY_FISHING" } })
    expect({ t.Fishing:GetMode(), next(t.s.overrides) }).toEqual({ "off", nil })
    t.env.CraftBuddy:FishingKey()
    expect(t.lastChat()).toContain("Put a fishing pole in your main hand")
  end)

  it("turns the key into the interact key while the line is out, with the bobber in reach", function()
    local t = start({ mainHand = POLE, bindings = { F = "CRAFTBUDDY_FISHING" } })
    expect(t.s.overrides.F).toBe("SPELL Fishing")
    t.cast()
    expect({ t.s.overrides.F, t.Fishing:GetMode() }).toEqual({ "INTERACTTARGET", "reel" })
    expect({ t.s.cvars.SoftTargetInteract, t.s.cvars.SoftTargetInteractRange, t.s.cvars.SoftTargetIconInteract })
      .toEqual({ "3", "50", "1" })
    t.reel()
    expect({ t.s.overrides.F, t.s.cvars.SoftTargetInteract, t.s.cvars.SoftTargetInteractRange }).toEqual({ "SPELL Fishing", "1", "10" })
    t.cast(133) -- another channel is not fishing
    expect(t.s.overrides.F).toBe("SPELL Fishing")
  end)

  it("lets the key go in combat and puts it back after, even when the lockdown came first", function()
    local t = start({ mainHand = POLE, bindings = { F = "CRAFTBUDDY_FISHING" } })
    t.fight(true)
    expect({ next(t.s.overrides), t.Fishing:GetMode() }).toEqual({ nil, "off" })
    t.fight(false)
    expect(t.s.overrides.F).toBe("SPELL Fishing")
    t.s.lockdown = true -- the lockdown already on: the change waits for the end of combat
    t.cast()
    expect(t.s.overrides.F).toBe("SPELL Fishing")
    t.fight(false)
    expect(t.s.overrides.F).toBe("INTERACTTARGET")
  end)

  it("takes the key back after combat when the module goes off in a fight", function()
    local t = start({ mainHand = POLE, bindings = { F = "CRAFTBUDDY_FISHING" } })
    t.s.lockdown = true
    t.ns.ModuleManager:SetEnabled("Professions", false)
    expect(t.s.overrides.F).toBe("SPELL Fishing") -- the client allows no change now
    t.fight(false)
    expect({ next(t.s.overrides), t.Fishing:GetMode() }).toEqual({ nil, "off" })
  end)

  it("follows key binding changes, the switch and safe mode", function()
    local t = start({ mainHand = POLE, bindings = { F = "CRAFTBUDDY_FISHING" } })
    t.env.SetBinding("G", "CRAFTBUDDY_FISHING")
    expect({ t.s.overrides.F, t.s.overrides.G }).toEqual({ "SPELL Fishing", "SPELL Fishing" })
    t.set("oneKey.enabled", false)
    expect({ next(t.s.overrides), t.ns.Events:Has("UPDATE_BINDINGS") }).toEqual({ nil, false })
    t.set("oneKey.enabled", true)
    expect(t.s.overrides.F).toBe("SPELL Fishing")
    t.Fishing:ClearKeys() -- CraftBuddy lets its key go; the game's Key Bindings still give F and G to fishing
    expect({ t.M.db.oneKey.key, t.s.overrides.G, t.s.bindings.F, t.s.bindings.G }).toEqual({ nil, "SPELL Fishing", "CRAFTBUDDY_FISHING", "CRAFTBUDDY_FISHING" })
    expect(t.lastChat()).toContain("Still bound to one-key fishing in the game's Key Bindings: F, G.")
    t.ns.Integrations:SetSafeMode(true)
    expect(next(t.s.overrides)).toBeNil()
    t.env.CraftBuddy:FishingKey()
    expect(t.lastChat()).toContain("Safe mode is on")
  end)

  it("says to learn Fishing first when the character does not know it", function()
    local t = start({ mainHand = POLE, knowsFishing = false, bindings = { F = "CRAFTBUDDY_FISHING" } })
    expect(next(t.s.overrides)).toBeNil()
    t.env.CraftBuddy:FishingKey()
    expect(t.lastChat()).toContain("Learn Fishing first")
    t.s.known[7620] = true
    t.ctl.Fire("SPELLS_CHANGED")
    t.ctl.Fire("SPELLS_CHANGED")
    expect(next(t.s.overrides)).toBeNil() -- a moment later
    t.ctl.Advance(1)
    expect(t.s.overrides.F).toBe("SPELL Fishing")
  end)

  it("takes one key press for the key, past a bare modifier, and Esc cancels", function()
    local t = start({ mainHand = POLE })
    local got = "unset"
    t.Fishing:CaptureKey(function(key) got = key end)
    expect(t.Fishing:IsCapturing()).toBe(true)
    local capture
    for _, f in ipairs(t.ctl.frames) do if f:GetScript("OnKeyDown") then capture = f end end
    capture:GetScript("OnKeyDown")(capture, "LSHIFT")
    expect(t.Fishing:IsCapturing()).toBe(true)
    capture:GetScript("OnKeyDown")(capture, "G")
    expect({ got, t.Fishing:IsCapturing(), t.M.db.oneKey.key, t.s.bindings.G, t.s.overrides.G })
      .toEqual({ "G", false, "G", nil, "SPELL Fishing" })
    t.Fishing:CaptureKey(function(key) got = key end)
    capture:GetScript("OnKeyDown")(capture, "ESCAPE")
    expect({ got, t.M.db.oneKey.key, t.lastChat() }).toEqual({ nil, "G", "|cffe8a84aCraftBuddy|r: No key set; the old one stays." })
    t.Fishing:ClearKeys()
    expect({ t.M.db.oneKey.key, next(t.s.overrides), t.lastChat() })
      .toEqual({ nil, nil, "|cffe8a84aCraftBuddy|r: One-key fishing has no key now." })
  end)

  it("takes a mouse button for the key, with its modifiers, and a left or right click cancels", function()
    local t = start({ mainHand = POLE })
    local got = "unset"
    t.Fishing:CaptureKey(function(key) got = key end)
    local capture
    for _, f in ipairs(t.ctl.frames) do if f:GetScript("OnKeyDown") and f:GetScript("OnMouseDown") then capture = f end end
    expect(capture:IsMouseEnabled()).toBe(true)
    capture:GetScript("OnMouseDown")(capture, "Button4")
    expect({ got, t.Fishing:IsCapturing(), t.M.db.oneKey.key, t.s.bindings.BUTTON4, t.s.overrides.BUTTON4 })
      .toEqual({ "BUTTON4", false, "BUTTON4", nil, "SPELL Fishing" })
    expect(t.lastChat()).toContain("BUTTON4 casts and hooks while a fishing pole is in your main hand.")
    t.s.shift = true
    t.Fishing:CaptureKey(function(key) got = key end)
    capture:GetScript("OnMouseDown")(capture, "MiddleButton")
    expect({ got, t.M.db.oneKey.key, t.s.overrides["SHIFT-BUTTON3"], t.s.overrides.BUTTON4 })
      .toEqual({ "SHIFT-BUTTON3", "SHIFT-BUTTON3", "SPELL Fishing", nil })
    t.s.shift = false
    for _, button in ipairs({ "LeftButton", "RightButton" }) do
      t.Fishing:CaptureKey(function(key) got = key end)
      capture:GetScript("OnMouseDown")(capture, button)
      expect({ got, t.Fishing:IsCapturing(), t.M.db.oneKey.key, t.s.bindings.BUTTON1, t.s.bindings.BUTTON2 })
        .toEqual({ nil, false, "SHIFT-BUTTON3", nil, nil })
    end
    expect(t.lastChat()).toBe("|cffe8a84aCraftBuddy|r: No key set; the old one stays.")
  end)

  it("takes no key press in combat; a key set then fishes after the fight", function()
    local t = start({ mainHand = POLE })
    t.s.lockdown = true
    expect({ t.Fishing:CaptureKey(), t.Fishing:SetKey("F"), t.s.bindings.F, t.s.overrides.F }).toEqual({ false, true, "JUMP", nil })
    t.fight(false)
    expect(t.s.overrides.F).toBe("SPELL Fishing")
  end)
end)

describe("Lure reminder", function()
  -- the game's warning line at the top of the screen (UIErrorsFrame): CraftBuddy has no toasts (ADR-078)
  local function screen(t)
    t.said = {}
    t.env.UIErrorsFrame = { AddMessage = function(_, text) t.said[#t.said + 1] = (text:gsub("^|T.-|t ", "")) end }
    return t
  end

  it("names the best lure in the bags on a cast without one, with a small sound, then waits a while", function()
    local t = screen(start({ mainHand = 6256, bags = { [6529] = 4, [6530] = 1 }, saved = { lure = { enabled = true } } }))
    t.sounds = {}
    t.env.SOUNDKIT = { TELL_MESSAGE = 3081 }
    t.env.PlaySound = function(id) t.sounds[#t.sounds + 1] = id end
    t.cast()
    expect({ t.said, t.sounds }).toEqual({ { "No lure on your pole: In your bags: Nightcrawlers ×1" }, { 3081 } })
    t.reel()
    t.ctl.Advance(60)
    t.cast()
    expect(#t.said).toBe(1) -- not again so soon
    t.reel()
    t.ctl.Advance(61)
    t.cast()
    expect({ #t.said, #t.sounds }).toEqual({ 2, 2 })
    -- the card's "Play a sound" off: the note alone
    t.set("lure.sound", false)
    t.reel()
    t.ctl.Advance(121)
    t.cast()
    expect({ #t.said, #t.sounds }).toEqual({ 3, 2 })
  end)

  it("says once that the bags have none, and nothing with a lure on, without a pole or switched off", function()
    local t = screen(start({ mainHand = 6256 }))
    t.cast()
    expect(#t.said).toBe(0) -- off by default
    t.reel()
    t.set("lure.enabled", true)
    t.cast()
    expect(t.said).toEqual({ "No lure on your pole: No lure in your bags either. Fishing trainers and supply vendors sell them." })
    t.reel()
    t.ctl.Advance(300)
    t.cast()
    expect(#t.said).toBe(1)
    t.reel()
    t.s.lured = true
    t.s.bags[6529] = 2
    t.cast()
    expect(#t.said).toBe(1)
    t.reel()
    t.s.lured, t.s.mainHand = false, 2132 -- a staff: no pole
    t.cast()
    expect(#t.said).toBe(1)
    t.reel()
    t.s.mainHand = 6256
    t.set("lure.enabled", false)
    t.cast()
    expect(#t.said).toBe(1)
  end)
end)

describe("Lure ran out", function()
  local function screen(t)
    t.said, t.sounds = {}, {}
    t.env.UIErrorsFrame = { AddMessage = function(_, text) t.said[#t.said + 1] = (text:gsub("^|T.-|t ", "")) end }
    t.env.SOUNDKIT = { TELL_MESSAGE = 3081 }
    t.env.PlaySound = function(id) t.sounds[#t.sounds + 1] = id end
    return t
  end

  it("plays a small sound and says so when the lure's time is up while fishing, with the next lure in the bags", function()
    local t = screen(start({ mainHand = 6256, bags = { [6530] = 3 }, saved = { lure = { enabled = true } } }))
    t.s.lured, t.s.lureLeft = true, 60000 -- a minute left
    t.cast()
    expect(#t.said).toBe(0)
    t.reel()
    t.ctl.Advance(30)
    t.s.lureLeft = 30000
    t.cast() -- a cast reads the time left again
    t.reel()
    t.ctl.Advance(29)
    expect(#t.said).toBe(0)
    t.s.lured = false -- it runs out
    t.ctl.Advance(3)
    expect({ t.said, t.sounds }).toEqual({ { "Your lure ran out: In your bags: Nightcrawlers ×3" }, { 3081 } })
    t.cast() -- the cast right after does not say it again
    expect(#t.said).toBe(1)
  end)

  it("waits for a renewed lure, and stays quiet after fishing stopped, without a pole or switched off", function()
    local t = screen(start({ mainHand = 6256, saved = { lure = { enabled = true } } }))
    t.s.lured = true
    t.cast()
    t.reel()
    t.ctl.Advance(302) -- still lured: a new one went on, its own time is waited for
    expect(#t.said).toBe(0)
    t.s.lured = false
    t.ctl.Advance(302) -- ran out, but the last cast was over two minutes ago
    expect(#t.said).toBe(0)
    t.s.lured = true
    t.cast()
    t.reel()
    t.s.lured, t.s.mainHand = false, 2132 -- a staff: no pole
    t.ctl.Advance(302)
    expect(#t.said).toBe(0)
    t.s.mainHand, t.s.lured = 6256, true
    t.cast()
    t.reel()
    t.set("lure.enabled", false)
    t.s.lured = false
    t.ctl.Advance(302)
    expect(#t.sounds).toBe(0)
  end)
end)

describe("Lure on the key", function()
  local function lureStart(opts)
    opts = opts or {}
    return start({ bindings = { F = "CRAFTBUDDY_FISHING" }, mainHand = opts.mainHand or 6256, bags = opts.bags,
      saved = { oneKey = { lure = opts.lure ~= false } } })
  end

  it("puts the strongest lure the character can use on with the key, then casts", function()
    local t = lureStart({ bags = { [6533] = 1, [6530] = 2 } })
    expect({ t.Fishing:GetMode(), t.s.overrides.F }).toEqual({ "lure", "CLICK CraftBuddyLureButton:LeftButton" })
    local button = t.env.CraftBuddyLureButton
    expect({ button:GetAttribute("type"), button:GetAttribute("item"), button:GetAttribute("target-slot") })
      .toEqual({ "item", "item:6533", 16 })
    t.s.unusable[6533] = true -- the skill is too low for it
    t.ctl.Fire("BAG_UPDATE_DELAYED")
    expect(button:GetAttribute("item")).toBe("item:6530")
    t.press()
    expect({ t.Fishing:GetMode(), t.s.overrides.F }).toEqual({ "cast", "SPELL Fishing" }) -- the next press casts
    t.pole(true)
    t.ctl.Advance(30)
    expect({ t.Fishing:GetMode(), t.Fishing:GetLureState().pending, t.ns.Events:Has("UNIT_INVENTORY_CHANGED") })
      .toEqual({ "cast", nil, true })
    t.cast()
    t.pole(false) -- it wore off while the line was out
    expect(t.s.overrides.F).toBe("INTERACTTARGET")
    t.reel()
    expect({ t.Fishing:GetMode(), button:GetAttribute("item") }).toEqual({ "lure", "item:6530" })
    t.fight(true)
    expect(next(t.s.overrides)).toBeNil()
    t.fight(false)
    expect(t.s.overrides.F).toBe("CLICK CraftBuddyLureButton:LeftButton")
  end)

  it("tries a lure that did not go on once more, then passes it over and keeps fishing", function()
    local t = lureStart({ bags = { [6530] = 2, [6529] = 3 } })
    t.press()
    t.ctl.Advance(9)
    expect(t.Fishing:GetMode()).toBe("cast") -- still on its way
    t.ctl.Advance(1)
    expect({ t.Fishing:GetMode(), t.env.CraftBuddyLureButton:GetAttribute("item") }).toEqual({ "lure", "item:6530" })
    t.press()
    t.ctl.Advance(10)
    expect(t.lastChat()).toContain("Nightcrawlers did not go on your pole")
    expect({ t.Fishing:GetMode(), t.env.CraftBuddyLureButton:GetAttribute("item") }).toEqual({ "lure", "item:6529" })
    t.press()
    t.ctl.Advance(10)
    t.press()
    t.ctl.Advance(10)
    expect({ t.Fishing:GetMode(), t.s.overrides.F, t.Fishing:GetLureState().skipped }).toEqual({ "cast", "SPELL Fishing", { 6530, 6529 } })
    t.set("oneKey.lure", false)
    t.set("oneKey.lure", true) -- switched on again: every lure gets its tries back
    expect({ t.Fishing:GetMode(), t.env.CraftBuddyLureButton:GetAttribute("item") }).toEqual({ "lure", "item:6530" })
  end)

  it("counts the press on the edge the client acts on", function()
    local t = lureStart({ bags = { [6530] = 2 } })
    t.s.cvars.ActionButtonUseKeyDown = "0"
    local button = t.env.CraftBuddyLureButton
    button:GetScript("PostClick")(button, "LeftButton", true)
    expect(t.Fishing:GetMode()).toBe("lure") -- the press: the client acts on the release
    button:GetScript("PostClick")(button, "LeftButton", false)
    expect(t.Fishing:GetMode()).toBe("cast")
  end)

  it("only casts while off, with a lure on or none in the bags; lets the key go without a pole or in safe mode", function()
    local t = lureStart({ bags = { [6530] = 2 }, lure = false })
    expect({ t.Fishing:GetMode(), t.env.CraftBuddyLureButton, t.ns.Events:Has("BAG_UPDATE_DELAYED") }).toEqual({ "cast", nil, false })
    t.set("oneKey.lure", true)
    expect(t.Fishing:GetMode()).toBe("lure")
    t.s.mainHand = 2132 -- a staff: the key is the player's own again (ADR-070)
    t.ctl.Fire("PLAYER_EQUIPMENT_CHANGED", 16)
    expect({ t.Fishing:GetMode(), t.s.overrides.F }).toEqual({ "off", nil })
    t.s.mainHand = 6256
    t.pole(true)
    expect(t.Fishing:GetMode()).toBe("cast")
    t.s.bags[6530] = nil
    t.pole(false)
    expect(t.Fishing:GetMode()).toBe("cast")
    t.s.bags[6530] = 1
    t.ctl.Fire("BAG_UPDATE_DELAYED")
    expect(t.Fishing:GetMode()).toBe("lure")
    t.ns.Integrations:SetSafeMode(true)
    expect({ t.Fishing:GetMode(), next(t.s.overrides), t.ns.Events:Has("BAG_UPDATE_DELAYED") }).toEqual({ "off", nil, false })
  end)

  it("keeps casting when the client cannot make the lure button, and says so on the page", function()
    local t = lureStart({ bags = { [6530] = 2 }, lure = false })
    local create = t.env.CreateFrame
    t.env.CreateFrame = function(kind, name, parent, template)
      if template == "SecureActionButtonTemplate" then error("no template") end
      return create(kind, name, parent, template)
    end
    t.set("oneKey.lure", true)
    expect({ t.Fishing:GetMode(), t.s.overrides.F, t.Fishing:CanApplyLure() }).toEqual({ "cast", "SPELL Fishing", false })
    expect(t.run("debug fishing")).toContain("Lure on the key: no lure button")
  end)

  it("reports the lure on the key with /craftbuddy debug fishing", function()
    local t = lureStart({ bags = { [6530] = 2 } })
    expect(t.run("debug fishing")).toContain("Lure on the key: yes · next: Nightcrawlers · lure on the pole: no · passed over: none")
    t.press()
    expect(t.run("debug fishing")).toContain("next: Nightcrawlers on its way")
  end)
end)

describe("Sound enhancer", function()
  it("is off by default, works once switched on and changes no sound option once switched off", function()
    local t = start()
    t.cast()
    expect({ t.s.cvars.Sound_MusicVolume, t.ns.Services.CVarGuard:IsHeld(t.Fishing.SOUND_OWNER) }).toEqual({ "0.4", false })
    t.reel()
    t.set("sound.enabled", true)
    t.cast()
    expect({ t.s.cvars.Sound_MusicVolume, t.ns.Services.CVarGuard:IsHeld(t.Fishing.SOUND_OWNER) }).toEqual({ "0", true })
    t.reel()
    t.set("sound.enabled", false)
    t.cast()
    expect({ t.s.cvars.Sound_MusicVolume, t.ns.Services.CVarGuard:IsHeld(t.Fishing.SOUND_OWNER) }).toEqual({ "0.4", false })
  end)

  it("brings the sounds back at once when a weapon takes the pole's place", function()
    local t = start({ mainHand = 6256, saved = { sound = { enabled = true } } })
    t.cast()
    t.reel()
    expect(t.s.cvars.Sound_MusicVolume).toBe("0") -- lingering after the cast
    t.s.mainHand = 6256
    t.ctl.Fire("PLAYER_EQUIPMENT_CHANGED", 16, true) -- another pole: still lingers
    expect(t.s.cvars.Sound_MusicVolume).toBe("0")
    t.s.mainHand = 2132 -- a staff
    t.ctl.Fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
    expect({ t.s.cvars.Sound_MusicVolume, t.ns.Services.CVarGuard:IsHeld(t.Fishing.SOUND_OWNER) }).toEqual({ "0.4", false })
  end)

  it("quiets music and raises effects from the cast, until a while after the last line", function()
    local t = start({ saved = { sound = { enabled = true, volume = 80 } } })
    t.cast()
    expect({ t.s.cvars.Sound_MusicVolume, t.s.cvars.Sound_AmbienceVolume, t.s.cvars.Sound_SFXVolume, t.s.cvars.Sound_MasterVolume,
      t.s.cvars.Sound_EnableSoundWhenGameIsInBG, t.s.cvars.Sound_EnablePetSounds, t.s.cvars.Sound_EnableErrorSpeech })
      .toEqual({ "0", "0", "1", "0.80", "1", "0", nil }) -- a CVar the client lacks is skipped
    t.reel()
    t.ctl.Advance(10)
    t.cast() -- the next cast keeps it
    t.reel()
    t.ctl.Advance(15)
    expect(t.s.cvars.Sound_MusicVolume).toBe("0")
    t.ctl.Advance(6)
    expect({ t.s.cvars.Sound_MusicVolume, t.s.cvars.Sound_SFXVolume, t.s.cvars.Sound_MasterVolume, t.s.cvars.Sound_EnableSoundWhenGameIsInBG })
      .toEqual({ "0.4", "0.6", "0.5", "0" })
  end)

  it("puts the sound back at once when switched off, and leaves the player's own change", function()
    local t = start({ saved = { sound = { enabled = true } } })
    t.cast()
    t.s.cvars.Sound_MusicVolume = "0.7" -- the player moves the music slider while fishing
    t.ctl.Fire("CVAR_UPDATE", "Sound_MusicVolume", "0.7")
    t.set("sound.enabled", false)
    expect({ t.s.cvars.Sound_MusicVolume, t.s.cvars.Sound_SFXVolume, t.s.cvars.Sound_DialogVolume }).toEqual({ "0.7", "0.6", "1.0" })
  end)

  it("follows a changed setting while it holds the sound", function()
    local t = start({ saved = { sound = { enabled = true } } })
    t.cast()
    t.set("sound.quiet", false)
    expect({ t.s.cvars.Sound_MusicVolume, t.s.cvars.Sound_MasterVolume }).toEqual({ "0", "1.00" }) -- held since the cast
    t.set("sound.volume", 60)
    expect(t.s.cvars.Sound_MasterVolume).toBe("0.60")
  end)
end)

describe("Gathering sessions", function()
  it("counts a fishing session: casts, catches, items, money and their worth", function()
    local t = start({ auctionator = { [6358] = 50 } })
    t.Sessions:Start("fishing")
    expect(t.lastChat()).toContain("Fishing session started.")
    t.cast()
    t.loot({ { id = 6303, count = 2 }, { id = 6358, count = 1 } }, true)
    t.reel()
    t.cast()
    t.reel() -- got away
    t.loot({ { id = 2589, count = 1 } }, false) -- a mob's loot: not fishing
    local s = t.Sessions:Get()
    expect({ s.casts, s.catches, s.items }).toEqual({ 2, 1, { [6303] = 2, [6358] = 1 } })
    local valued, total = t.Sessions:Valued(s)
    expect({ total, valued[1].itemID, valued[1].from, valued[2].from }).toEqual({ 2 * 1 + 50, 6358, "auction", "vendor" })
  end)

  it("values a trunk caught while fishing by what it holds on average", function()
    local t = start()
    t.Sessions:Start("fishing")
    t.cast()
    t.loot({ { id = 21150, count = 1 } }, true) -- Iron Bound Trunk: no vendor price of its own
    t.reel()
    local valued, total = t.Sessions:Valued(t.Sessions:Get())
    expect({ valued[1].itemID, valued[1].from, valued[1].each > 1000, total }).toEqual({ 21150, "estimate", true, valued[1].each })
  end)

  it("counts what comes out of an opened trunk instead of the trunk; a mob's loot meanwhile is not counted", function()
    local t = start()
    t.Sessions:Start("fishing")
    t.cast()
    t.loot({ { id = 21150, count = 1 } }, true) -- Iron Bound Trunk
    t.reel()
    t.s.bags[21150] = 1
    t.loot({ { id = 2589, count = 1 } }, false, 30) -- a mob: the trunk stays in the bags
    t.wait(2)
    expect({ t.Sessions:Get().items, t.Sessions:Get().money }).toEqual({ { [21150] = 1 }, 0 })
    t.loot({ { id = 2770, count = 3 } }, false, 150) -- the trunk opened: ore and 1 s 50 c
    t.s.bags[21150] = 0
    t.wait(2)
    local s = t.Sessions:Get()
    expect({ s.items, s.money, s.opened, s.catches }).toEqual({ { [2770] = 3 }, 150, 1, 1 })
    local valued = t.Sessions:Valued(s)
    expect(valued[1].from).toBe("vendor") -- a real price now, no estimate
  end)

  it("values a container by what it holds when its own price is a token, and counts Forever's own trunks when opened", function()
    local t = start()
    t.env.ITEM_OPENABLE = "<Right Click to Open>"
    t.env.C_TooltipInfo = { GetItemByID = function(id)
      return { lines = { { leftText = "x" }, id == 280001 and { leftText = "<Right Click to Open>" } or { leftText = "y" } } }
    end }
    t.Sessions:Start("fishing")
    t.cast()
    t.loot({ { id = 6351, count = 1 }, { id = 280001, count = 1 } }, true)
    t.reel()
    local valued = t.Sessions:Valued(t.Sessions:Get())
    local crate
    for _, v in ipairs(valued) do if v.itemID == 6351 then crate = v end end
    expect({ crate.from, crate.each > 2 }).toEqual({ "estimate", true }) -- not its 2 copper
    t.s.bags[6351], t.s.bags[280001] = 1, 1
    t.loot({ { id = 2589, count = 2 } }, false, 40) -- Forever's trunk opened
    t.s.bags[280001] = 0
    t.wait(2)
    local s = t.Sessions:Get()
    expect({ s.items, s.money }).toEqual({ { [6351] = 1, [2589] = 2 }, 40 })
  end)

  it("counts a mining session only from mining, and all loot with its money in an all session", function()
    local t = start()
    t.Sessions:Start("mining")
    t.loot({ { id = 2589, count = 1 } }, false) -- a mob
    t.ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 2575)
    t.loot({ { id = 2770, count = 3 } }, false)
    t.cast()
    t.loot({ { id = 6303, count = 1 } }, true)
    t.reel()
    local s = t.Sessions:Get()
    expect({ s.items, s.catches, s.casts }).toEqual({ { [2770] = 3 }, 1, 0 })
    t.Sessions:Start("all")
    t.loot({ { id = 2589, count = 2 }, { money = true } }, false, 35)
    s = t.Sessions:Get()
    expect({ s.items, s.money, s.catches }).toEqual({ { [2589] = 2 }, 35, 1 })
    expect(#t.M.charDb.history).toBe(1) -- the mining session went to the history when the new one began
  end)

  it("counts a node whose cast the client tells after the window opened", function()
    local t = start()
    t.Sessions:Start("herbalism")
    t.s.loot = { slots = { { id = 2589, count = 1 } } }
    t.ctl.Fire("LOOT_READY", true)
    t.ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 2366)
    t.ctl.Fire("LOOT_SLOT_CLEARED", 1)
    t.ctl.Fire("LOOT_CLOSED")
    expect(t.Sessions:Get().items).toEqual({ [2589] = 1 })
  end)

  it("pauses, stops into the history and drops an empty session", function()
    local t = start()
    t.Sessions:Start("fishing")
    t.Sessions:TogglePause()
    t.cast()
    t.loot({ { id = 6303, count = 1 } }, true)
    expect({ t.Sessions:Get().casts, next(t.Sessions:Get().items) }).toEqual({ 0, nil })
    t.Sessions:TogglePause()
    t.loot({ { id = 6303, count = 4 } }, true)
    local record = t.Sessions:Stop()
    expect({ record.kind, record.items, record.value, t.Sessions:Get() }).toEqual({ "fishing", { [6303] = 4 }, 4, nil })
    expect(t.lastChat()).toContain("Fishing session over: 0:00, 4 items, worth")
    t.Sessions:Start("mining")
    t.Sessions:Stop()
    expect({ #t.M.charDb.history, t.lastChat() }).toEqual({ 1, "|cffe8a84aCraftBuddy|r: Session over. Nothing was gathered, so it is not in the history." })
    t.Sessions:ClearHistory()
    expect(#t.M.charDb.history).toBe(0)
  end)

  it("goes on after /reload", function()
    local t = start()
    t.Sessions:Start("fishing")
    t.loot({ { id = 6303, count = 2 } }, true)
    local t2 = start({ charSaved = t.env.CraftBuddyCharDB })
    expect({ t2.Sessions:Get().items, t2.Hud:IsShown(), t2.Hud:IsTicking() }).toEqual({ { [6303] = 2 }, true, true })
    t2.loot({ { id = 6303, count = 1 } }, true)
    expect(t2.Sessions:Get().items).toEqual({ [6303] = 3 })
  end)

  it("starts a fishing session on the first cast when asked to, and listens to nothing otherwise", function()
    local t = start()
    expect({ t.ns.Events:Has("LOOT_SLOT_CLEARED"), t.ns.Events:Has("UNIT_SPELLCAST_SUCCEEDED") }).toEqual({ false, false })
    t.cast()
    expect(t.Sessions:Get()).toBeNil()
    t.reel()
    t.set("sessions.autoStart", true)
    t.cast()
    expect({ t.Sessions:Get().kind, t.Sessions:Get().casts }).toEqual({ "fishing", 1 })
  end)

  it("answers /craftbuddy session and the key binding", function()
    local t = start()
    expect(t.run("session")).toContain("No gathering session runs")
    expect(t.run("session start rocks")).toContain("Unknown kind: rocks")
    expect(t.run("session start mining")).toContain("Mining session started.")
    expect({ t.M.db.sessions.kind, t.run("session") }).toEqual({ "mining", "|cffe8a84aCraftBuddy|r: Mining session: 0:00, 0 items, worth 0|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t." })
    expect(t.run("session pause")).toContain("Session paused.")
    t.run("session stop")
    t.env.CraftBuddy:ToggleSession()
    expect(t.Sessions:Get().kind).toBe("mining")
    t.env.CraftBuddy:ToggleSession()
    expect(t.Sessions:Get()).toBeNil()
  end)
end)

describe("Session window", function()
  it("shows the running session, ticks its clock and hides when it ends", function()
    local t = start()
    expect(t.Hud:IsShown()).toBe(false)
    t.Sessions:Start("fishing")
    t.cast()
    t.loot({ { id = 6303, count = 2 }, { id = 6358, count = 1 } }, true)
    t.reel()
    local hud = t.Hud:GetFrame()
    expect({ t.Hud:IsShown(), t.Hud:IsTicking(), hud.title:GetText(), hud.count:GetText() })
      .toEqual({ true, true, "Fishing", "Catches 1 · hooked 100%" })
    expect(hud.value:GetText()).toContain("Worth 6")
    expect({ hud.items[1]:IsShown(), hud.items[1].item.itemID, hud.items[1].count:GetText(), hud.items[2].item.itemID })
      .toEqual({ true, 6358, "1", 6303 })
    t.Sessions:TogglePause()
    expect({ hud.title:GetText(), t.Hud:IsTicking() }).toEqual({ "Fishing · paused", false })
    t.set("hud.enabled", false)
    expect(t.Hud:IsShown()).toBe(false)
    t.set("hud.enabled", true)
    t.Sessions:Stop()
    expect({ t.Hud:IsShown(), t.Hud:IsTicking(), t.ns.Events:Has("ITEM_DATA_LOAD_RESULT") }).toEqual({ false, false, false })
  end)

  it("ticks the clock and shows rates once the session is a minute old, in the chosen language", function()
    local t = start()
    t.Sessions:Start("fishing")
    t.cast()
    t.loot({ { id = 6303, count = 1 } }, true)
    local hud = t.Hud:GetFrame()
    t.wait(59)
    expect({ hud.clock:GetText(), hud.count:GetText() }).toEqual({ "0:59", "Catches 1 · hooked 100%" })
    t.wait(541)
    t.ns.Locale:Set("trTR")
    expect({ hud.clock:GetText(), hud.count:GetText() }).toEqual({ "10:00", "Yakalanan 1 · 6/sa · isabet %100" })
    expect(hud.value:GetText()).toContain("/sa")
    t.Sessions:TogglePause()
    t.wait(300)
    expect(hud.clock:GetText()).toBe("10:00")
  end)
end)

describe("Session stops by itself (P36)", function()
  local function hand(t, itemID, slot)
    if (slot or 16) == 16 then t.s.mainHand = itemID end
    t.ctl.Fire("PLAYER_EQUIPMENT_CHANGED", slot or 16, itemID ~= nil)
  end

  it("ends a fishing session when a weapon goes in the main hand, shows the result a minute, then closes", function()
    local t = start({ mainHand = 6256 })
    t.Sessions:Start("fishing")
    t.cast()
    t.loot({ { id = 6303, count = 2 } }, true)
    t.reel()
    t.wait(30)
    hand(t, 2132, 17) -- the off hand
    hand(t, nil) -- the pole off, the hand empty
    hand(t, 6256) -- the pole back on
    expect(t.Sessions:Get() ~= nil).toBe(true)
    hand(t, 2132) -- a staff
    expect({ t.Sessions:Get(), t.Sessions:Finished() ~= nil, #t.M.charDb.history }).toEqual({ nil, true, 1 })
    expect(t.lastChat()).toContain("A weapon went on, so the Fishing session is over: 0:30")
    local hud = t.Hud:GetFrame()
    expect({ t.Hud:IsShown(), hud.title:GetText(), hud.clock:GetText(), hud.count:GetText(), hud.pause:IsShown(), t.Hud:IsTicking() })
      .toEqual({ true, "Fishing · ended", "0:30", "Catches 1 · hooked 100%", false, false })
    expect({ hud.items[1].item.itemID, hud.items[1].count:GetText() }).toEqual({ 6303, "2" })
    t.wait(59)
    expect(t.Hud:IsShown()).toBe(true)
    t.wait(1)
    expect({ t.Hud:IsShown(), t.Sessions:Finished() }).toEqual({ false, nil })
    t.ns.Locale:Set("trTR")
    t.Sessions:Start("fishing")
    t.wait(90)
    hand(t, 2132)
    expect(hud.title:GetText()).toBe("Balıkçılık · bitti")
    expect(t.lastChat()).toContain("Eline silah aldın, oturum bitti: Balıkçılık, 1:30")
  end)

  it("closes at once on ×, on a new session or with nothing gathered; the switch and other kinds leave the hand alone", function()
    local t = start({ mainHand = 6256 })
    local hud
    t.Sessions:Start("fishing")
    t.wait(10)
    hand(t, 2132) -- nothing gathered, ten seconds: not worth the history
    expect({ t.Sessions:Get(), t.Sessions:Finished(), t.Hud:IsShown() }).toEqual({ nil, nil, false })
    expect(t.lastChat()).toContain("A weapon went on, so the session is over. Nothing was gathered")
    hand(t, 6256)
    t.Sessions:Start("fishing")
    t.wait(70)
    hand(t, 2132)
    hud = t.Hud:GetFrame()
    hud.stop:GetScript("OnClick")(hud.stop, "LeftButton") -- the ended window's ×
    expect({ t.Hud:IsShown(), t.Sessions:Finished() }).toEqual({ false, nil })
    hand(t, 6256)
    t.Sessions:Start("fishing")
    t.wait(70)
    t.Sessions:TogglePause() -- a paused one ends too
    hand(t, 2132)
    expect(t.Sessions:Finished() ~= nil).toBe(true)
    t.Sessions:Start("fishing") -- a new one while the ended one shows
    expect({ hud.title:GetText(), t.Sessions:Finished(), hud.pause:IsShown() }).toEqual({ "Fishing", nil, true })
    t.wait(60)
    expect(t.Hud:IsShown()).toBe(true)
    t.set("sessions.autoStop", false)
    hand(t, 6256)
    hand(t, 2132)
    expect(t.Sessions:Get() ~= nil).toBe(true)
    t.set("sessions.autoStop", true)
    t.Sessions:Start("mining")
    hand(t, 6256)
    hand(t, 2132)
    expect(t.Sessions:Get().kind).toBe("mining")
  end)
end)

describe("Session skill", function()
  it("shows the profession's skill, the points gained and the next rank at the trainer", function()
    local t = start({ skills = { [356] = 120 } })
    t.Sessions:Start("fishing")
    local hud = t.Hud:GetFrame()
    expect({ hud.skill:IsShown(), hud.skill:GetText() }).toEqual({ true, "Fishing 120/150" })
    t.s.skills[356] = 125
    t.ctl.Fire("SKILL_LINES_CHANGED")
    expect(hud.skill:GetText()).toBe("Fishing 125/150 · +5 · Expert at the trainer")
    t.loot({ { id = 6303, count = 1 } }, true)
    local record = t.Sessions:Stop()
    expect({ record.skillFrom, record.skillTo }).toEqual({ 120, 125 })
  end)

  it("leaves the line out for all loot and for a profession not learned", function()
    local t = start()
    t.Sessions:Start("mining")
    expect(t.Hud:GetFrame().skill:IsShown()).toBe(false)
    t.Sessions:Start("all")
    expect(t.Hud:GetFrame().skill:IsShown()).toBe(false)
  end)
end)

describe("Open with the profession window", function()
  local function main(t) return t.ns.UI.MainFrame end

  it("is off by default and hears nothing", function()
    local t = start()
    t.ctl.Fire("TRADE_SKILL_SHOW")
    expect({ main(t):IsShown(), t.P.AutoOpen:GetState().watching }).toEqual({ false, false })
  end)

  it("opens CraftBuddy on the profession's page and closes it with the window", function()
    local t = start({ saved = { autoOpen = { enabled = true } } })
    t.ctl.Fire("TRADE_SKILL_SHOW")
    expect({ main(t):IsShown(), main(t):GetPage() }).toEqual({ true, "Prof:ENGINEERING" })
    t.ctl.Fire("TRADE_SKILL_CLOSE")
    expect({ main(t):IsShown(), t.ns.Events:Has("TRADE_SKILL_LIST_UPDATE") }).toEqual({ false, false })
  end)

  it("turns the page when another profession is picked in the same window", function()
    local t = start({ saved = { autoOpen = { enabled = true } } })
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.s.tradeLine = "Tailoring"
    t.ctl.Fire("TRADE_SKILL_LIST_UPDATE")
    expect(main(t):GetPage()).toBe("Prof:TAILORING")
  end)

  it("leaves a CraftBuddy window the player opened open", function()
    local t = start({ saved = { autoOpen = { enabled = true } } })
    main(t):Open("Settings")
    t.ctl.Fire("TRADE_SKILL_SHOW")
    expect(main(t):GetPage()).toBe("Prof:ENGINEERING")
    t.ctl.Fire("TRADE_SKILL_CLOSE")
    expect(main(t):IsShown()).toBe(true)
  end)

  it("leaves it open when the player closed it and opened it again by hand", function()
    local t = start({ saved = { autoOpen = { enabled = true } } })
    t.ctl.Fire("TRADE_SKILL_SHOW")
    main(t):Close()
    main(t):Open()
    t.ctl.Fire("TRADE_SKILL_CLOSE")
    expect(main(t):IsShown()).toBe(true)
    main(t):Close()
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Fire("TRADE_SKILL_CLOSE")
    expect(main(t):IsShown()).toBe(false) -- the next time it goes with the window again
  end)

  it("goes with the window even when the client does not say", function()
    local t = start({ saved = { autoOpen = { enabled = true } } })
    local window = t.ctl.CreateFrame("Frame", "TradeSkillFrame")
    t.ctl.Fire("TRADE_SKILL_SHOW")
    expect(main(t):IsShown()).toBe(true)
    window:Hide() -- closed, and no TRADE_SKILL_CLOSE came
    expect(main(t):IsShown()).toBe(false)
    window:Show() -- opened, and no TRADE_SKILL_SHOW came
    expect({ main(t):IsShown(), main(t):GetPage() }).toEqual({ true, "Prof:ENGINEERING" })
  end)

  it("stops listening when switched off, and closes nothing then", function()
    local t = start({ saved = { autoOpen = { enabled = true } } })
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.set("autoOpen.enabled", false)
    t.ctl.Fire("TRADE_SKILL_CLOSE")
    expect({ main(t):IsShown(), t.P.AutoOpen:GetState().watching }).toEqual({ true, false })
    main(t):Close()
    t.ctl.Fire("TRADE_SKILL_SHOW")
    expect(main(t):IsShown()).toBe(false)
  end)
end)

describe("Enchant button", function()
  it("answers a question already up, casts and answers in one press when ready, and says why it cannot", function()
    local t = start()
    local G = t.P.Guide
    expect({ G.EnchantPress(2, "ready", 3) }).toEqual({ "/click StaticPopup2Button1" })
    expect({ G.EnchantPress(nil, "ready", 1) }).toEqual({ G.ENCHANT_CAST .. "\n/click StaticPopup1Button1" })
    expect({ G.EnchantPress(nil, "disabled", 1) }).toEqual({ "", "ENCHANT_NOT_READY" })
    expect({ G.EnchantPress(nil, "missing", 1) }).toEqual({ "", "ENCHANT_NO_PAGE" })
    expect({ G.EnchantPress(nil, "ready", 1, true) }).toEqual({ "", "ENCHANT_NO_TARGET" })
  end)

  it("shows one Enchant button with its key under the guide on Enchanting, the key on only while it shows", function()
    local t = start({ saved = { guide = { enabled = true } } })
    t.s.tradeLine = "Enchanting"
    t.s.trade = { { "Enchant Bracer - Minor Health", "optimal", made = 0, reagents = { { 10940, 1 } } } }
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    local f = t.P.Guide:GetFrame()
    expect({ f.enchantTitle:IsShown(), f.enchant.label:GetText(), f.enchantCount, f.enchantAll })
      .toEqual({ true, "Enchant · E", nil, nil })
    expect(t.P.Guide:GetEnchantBinding()).toBe("E")
    local before = #t.ctl.chat
    f.enchant:GetScript("PreClick")(f.enchant, "LeftButton", false) -- no profession window here
    expect({ f.enchant:GetAttribute("macrotext"), t.ctl.chat[before + 1] })
      .toEqual({ "", "|cffe8a84aCraftBuddy|r: Open the profession window's crafting page and pick the enchant first." })
    t.P.Guide:SetEnchantKey("SHIFT-F")
    t.ctl.Advance(0.3)
    expect({ t.P.Guide:GetEnchantBinding(), f.enchant.label:GetText() }).toEqual({ "SHIFT-F", "Enchant · SHIFT-F" })
    t.P.Guide:SetEnchantKey(nil)
    t.ctl.Advance(0.3)
    expect({ t.P.Guide:GetEnchantBinding(), f.enchant.label:GetText(), t.M.db.guide.enchantKey })
      .toEqual({ nil, "Enchant", false })
    t.P.Guide:SetEnchantKey("E")
    t.ctl.Fire("TRADE_SKILL_CLOSE")
    t.ctl.Advance(0.3)
    expect(t.P.Guide:GetEnchantBinding()).toBeNil()
  end)
end)

describe("Add to queue button", function()
  -- Forever's recipe details: the picked recipe, its Track Recipe box and the window's count box.
  local function details(t, recipe, count)
    local window = t.ctl.CreateFrame("Frame", "ProfessionsFrame")
    window.CraftingPage = t.ctl.CreateFrame("Frame", nil, window)
    local form = t.ctl.CreateFrame("Frame", nil, window.CraftingPage)
    form.GetRecipeInfo = function() return recipe end
    form.GetBottom = function() return 100 end
    form.TrackRecipeCheckbox = t.ctl.CreateFrame("CheckButton", nil, form)
    form.TrackRecipeCheckbox.GetBottom = function() return 110 end
    form.TrackRecipeCheckbox:SetHeight(28)
    window.CraftingPage.SchematicForm = form
    window.CraftingPage.CreateMultipleInputBox = { GetValue = function() return count end }
    return form
  end
  local function button(form)
    for _, child in ipairs(form.__children or {}) do
      if child.label and child.onClick then return child end
    end
  end

  it("comes with the guide, across from Track Recipe, with its counter, and queues the counter's number", function()
    local t = start({ saved = { guide = { enabled = true } } })
    local form = details(t, { recipeID = 3923, name = "Rough Copper Bomb" }, 0)
    t.ctl.Fire("TRADE_SKILL_SHOW")
    local b = button(form)
    expect(b ~= nil).toBe(true)
    local point, rel, relPoint, x, y = b:GetPoint(1)
    expect({ b:IsShown(), point, rel == form, relPoint, x, y }).toEqual({ true, "BOTTOMLEFT", true, "BOTTOMLEFT", 14, 10 })
    local counter = t.P.QueueButton:GetCounter()
    local cp, crel, crelPoint = counter:GetPoint(1)
    expect({ counter:GetValue(), cp, crel == b, crelPoint }).toEqual({ 1, "LEFT", true, "RIGHT" })
    b:GetScript("OnClick")(b, "LeftButton") -- the counter starts at one
    expect({ t.P.Queue:Queued(3923), t.lastChat() })
      .toEqual({ 1, "|cffe8a84aCraftBuddy|r: Queued: Rough Copper Bomb ×1 (now 1 in the queue)." })
    t.ctl.Fire("TRADE_SKILL_SHOW")
    expect(button(form) == b).toBe(true) -- made once
    t.P.Queue:Clear()
  end)

  it("adds the count to a queued row, and a right click takes it out", function()
    local t = start({ saved = { guide = { enabled = true } } })
    local form = details(t, { recipeID = 3923, name = "Rough Copper Bomb" }, 4)
    t.ctl.Fire("TRADE_SKILL_SHOW")
    local b = button(form)
    local counter = t.P.QueueButton:GetCounter()
    counter:SetValue(1)
    for _ = 1, 3 do counter.up:GetScript("OnClick")(counter.up, "LeftButton") end -- ▶ three times: 4
    b:GetScript("OnClick")(b, "LeftButton")
    b:GetScript("OnClick")(b, "LeftButton")
    expect({ t.P.Queue:Queued(3923), t.P.Queue:Next().line, t.P.Queue:Next().name }).toEqual({ 8, 202, "Rough Copper Bomb" })
    b:GetScript("OnClick")(b, "RightButton")
    expect({ t.P.Queue:Queued(3923), t.lastChat() })
      .toEqual({ 0, "|cffe8a84aCraftBuddy|r: Taken out of the queue: Rough Copper Bomb." })
  end)

  it("says so when no recipe is picked", function()
    local t = start({ saved = { guide = { enabled = true } } })
    local form = details(t, nil, 1)
    t.ctl.Fire("TRADE_SKILL_SHOW")
    local b = button(form)
    b:GetScript("OnClick")(b, "LeftButton")
    expect({ t.P.Queue:Count(), t.lastChat() })
      .toEqual({ 0, "|cffe8a84aCraftBuddy|r: Pick a recipe in the profession window first." })
  end)

  it("is not there while the guide or its row is off, and hides when switched off", function()
    local t = start()
    local form = details(t, { recipeID = 3923, name = "Rough Copper Bomb" }, 1)
    t.ctl.Fire("TRADE_SKILL_SHOW")
    expect({ button(form), t.P.QueueButton:GetState().watching }).toEqual({ nil, false })
    t.set("guide.enabled", true)
    local b = button(form)
    expect(b:IsShown()).toBe(true)
    t.set("guide.queueButton", false)
    expect({ b:IsShown(), t.P.QueueButton:GetState().watching }).toEqual({ false, false })
  end)

  it("queues more than the window's box allows: the counter is typed, stepped and kept within 1 … 9999", function()
    local t = start({ saved = { guide = { enabled = true } } })
    local form = details(t, { recipeID = 3923, name = "Rough Copper Bomb" }, 7) -- the window's box stops at 7
    t.ctl.Fire("TRADE_SKILL_SHOW")
    local b, counter = button(form), t.P.QueueButton:GetCounter()
    local edit = counter.edit
    edit:SetText("44")
    edit:GetScript("OnEnterPressed")(edit)
    edit:GetScript("OnEditFocusLost")(edit)
    b:GetScript("OnClick")(b, "LeftButton")
    expect({ counter:GetValue(), t.P.Queue:Queued(3923) }).toEqual({ 44, 44 })
    counter.down:GetScript("OnClick")(counter.down, "LeftButton")
    expect(counter:GetValue()).toBe(43)
    t.s.shift = true
    counter.up:GetScript("OnClick")(counter.up, "LeftButton") -- Shift: ten at a time
    expect(counter:GetValue()).toBe(53)
    t.s.shift = false
    edit:SetText("abc")
    edit:GetScript("OnEditFocusLost")(edit)
    expect({ counter:GetValue(), edit:GetText() }).toEqual({ 53, "53" }) -- nonsense: the number comes back
    edit:SetText("0")
    edit:GetScript("OnEditFocusLost")(edit)
    expect(counter:GetValue()).toBe(1)
    counter.down:GetScript("OnClick")(counter.down, "LeftButton")
    expect(counter:GetValue()).toBe(1) -- not under one
    edit:SetText("3")
    edit:GetScript("OnEscapePressed")(edit)
    edit:GetScript("OnEditFocusLost")(edit)
    expect(counter:GetValue()).toBe(1) -- ESC: the number comes back
    t.P.Queue:Clear()
  end)

  it("queues at least one", function()
    local QB = start().P.QueueButton
    expect({ QB.CountFrom(nil), QB.CountFrom(0), QB.CountFrom(3.7), QB.CountFrom("5") }).toEqual({ 1, 1, 3, 5 })
  end)
end)

describe("Skill-up guide", function()
  local function trade(t)
    t.s.trade = {
      { "Engineering", "header" },
      { "Rough Blasting Powder", "optimal", made = 4357, reagents = { { 2589, 1 } } },
      { "Copper Bar", "trivial", made = 2840, reagents = { { 2770, 1 } } },
      { "Handful of Copper Bolts", "easy", made = 4359, reagents = { { 2770, 1 } } },
    }
    t.s.bags[2589] = 3
  end

  it("shows the cheapest skill-ups beside the open profession window, and hides when it closes", function()
    local t = start({ saved = { guide = { enabled = true } } })
    trade(t)
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    local frame = t.P.Guide:GetFrame()
    local names = {}
    for i, e in ipairs(t.P.Guide:GetPlan()) do names[i] = e.recipe.name end
    expect({ frame:IsShown(), names, frame.skill:GetText(), frame.rows[1].name.craftbuddyToken })
      .toEqual({ true, { "Rough Blasting Powder", "Handful of Copper Bolts" }, "60/75", "skill.optimal" })
    -- no vendor sells it and no auction price: an estimate, 4 times what a vendor pays (Prices:Guide, ADR-086)
    expect(frame.rows[1].cost:GetText()).toBe("≈ 52|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t / point")
    expect(t.P.Guide.EntryLines(frame.rows[1].entry)).toContain({ "A reagent has no price yet, so this cost is an estimate. With Auctionator, a scan makes it exact.", "warning" })
    t.ctl.Fire("TRADE_SKILL_CLOSE")
    expect({ frame:IsShown(), t.ns.Events:Has("TRADE_SKILL_UPDATE") }).toEqual({ false, false }) -- the guide stops; the characters store keeps TRADE_SKILL_LIST_UPDATE
  end)

  it("goes with the profession window even when the client does not say, and × closes it until it opens again", function()
    local t = start({ saved = { guide = { enabled = true } } })
    trade(t)
    local window = t.ctl.CreateFrame("Frame", "TradeSkillFrame")
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    local frame = t.P.Guide:GetFrame()
    expect({ frame:IsShown(), select(2, frame:GetPoint(1)) == window }).toEqual({ true, true })
    window:Hide() -- closed, and no TRADE_SKILL_CLOSE came
    expect({ frame:IsShown(), t.ns.Events:Has("TRADE_SKILL_UPDATE") }).toEqual({ false, false }) -- the guide stops; the characters store keeps TRADE_SKILL_LIST_UPDATE
    window:Show()
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    expect(frame:IsShown()).toBe(true)
    frame.close:GetScript("OnClick")(frame.close, "LeftButton")
    t.ctl.Fire("TRADE_SKILL_LIST_UPDATE")
    t.ctl.Advance(0.3)
    expect(frame:IsShown()).toBe(false)
    window:Hide()
    window:Show()
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    expect(frame:IsShown()).toBe(true)
  end)

  -- Forever's ProfessionsFrame: a crafting page and a book page, profession tabs past its right edge.
  local function foreverWindow(t)
    local window = t.ctl.CreateFrame("Frame", "ProfessionsFrame")
    window.CraftingPage = t.ctl.CreateFrame("Frame", nil, window)
    window.BookPage = t.ctl.CreateFrame("Frame", nil, window)
    window.BookPage:Hide()
    window.ProfessionsOverviewTab = t.ctl.CreateFrame("Frame", nil, window)
    window.rightProfessionTabs = { t.ctl.CreateFrame("Frame", nil, window) }
    window.GetRight = function() return 700 end
    window.ProfessionsOverviewTab.GetRight = function() return 746 end
    window.rightProfessionTabs[1].GetRight = function() return 750 end
    return window
  end

  it("sits past the window's tabs, stays with the book page in front and comes back after × when the window shows it", function()
    local t = start({ saved = { guide = { enabled = true } } })
    trade(t)
    local window = foreverWindow(t)
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    local frame = t.P.Guide:GetFrame()
    local point, rel, relPoint, x = frame:GetPoint(1)
    expect({ frame:IsShown(), point, rel == window, relPoint, x }).toEqual({ true, "TOPLEFT", true, "TOPRIGHT", 50 + t.ns.UI.Theme.space[2] })
    window.CraftingPage:Hide() -- the book page (or an addon's page) in front, the profession open behind it: the
    window.BookPage:Show()     -- player keeps using the guide (3.4.1 hid it here and it never showed for them)
    t.ctl.Fire("TRADE_SKILL_LIST_UPDATE")
    t.ctl.Advance(0.3)
    expect(frame:IsShown()).toBe(true)
    expect(t.run("debug guide")).toContain("Profession window: ProfessionsFrame · shown yes · overview page yes · crafting page no · recipes 3")
    frame.close:GetScript("OnClick")(frame.close, "LeftButton")
    t.ctl.Fire("TRADE_SKILL_LIST_UPDATE")
    t.ctl.Advance(0.3)
    expect(frame:IsShown()).toBe(false)
    t.ctl.Fire("TRADE_SKILL_SHOW") -- the profession again, the window still open
    t.ctl.Advance(0.3)
    expect(frame:IsShown()).toBe(true)
    frame.close:GetScript("OnClick")(frame.close, "LeftButton")
    window:Hide()
    window:Show() -- reopened: no TRADE_SKILL_SHOW came
    t.ctl.Advance(0.3)
    expect(frame:IsShown()).toBe(true)
  end)

  it("is dragged anywhere, stays there, and Reset position puts it back beside the window", function()
    local t = start({ saved = { guide = { enabled = true } } })
    trade(t)
    local window = t.ctl.CreateFrame("Frame", "TradeSkillFrame")
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    local frame = t.P.Guide:GetFrame()
    frame.rows[1]:GetScript("OnDragStart")(frame.rows[1]) -- a row drags the whole window
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", t.env.UIParent, "CENTER", 200, -40) -- where the player let go
    t.ctl.Fire("TRADE_SKILL_LIST_UPDATE")
    t.ctl.Advance(0.3)
    expect({ frame:GetPoint(1) }).toEqual({ "CENTER", t.env.UIParent, "CENTER", 200, -40 }) -- nothing moves mid-drag
    frame.rows[1]:GetScript("OnDragStop")(frame.rows[1])
    expect({ t.P.Guide:IsMoved(), t.M.db.guidePlace.x, t.M.db.guidePlace.y }).toEqual({ true, 200, -40 })
    t.ctl.Fire("TRADE_SKILL_CLOSE")
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    local point, rel, _, x, y = frame:GetPoint(1)
    expect({ point, rel == t.env.UIParent, x, y }).toEqual({ "CENTER", true, 200, -40 })
    t.P.Guide:ResetPlace()
    point, rel = frame:GetPoint(1)
    expect({ t.P.Guide:IsMoved(), point, rel == window }).toEqual({ false, "TOPLEFT", true })
  end)

  it("says when nothing gives a point, and stays away when switched off", function()
    local t = start({ saved = { guide = { enabled = true } } })
    t.s.trade = { { "Copper Bar", "trivial", made = 2840, reagents = { { 2770, 1 } } } }
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    expect(t.P.Guide:GetFrame().note:GetText()).toContain("No known recipe gives a point now")
    t.ctl.Fire("TRADE_SKILL_CLOSE")
    t.set("guide.enabled", false)
    expect(t.ns.Events:Has("TRADE_SKILL_SHOW")).toBe(false)
  end)

  -- The tabs over the list (P35): what each says, and a click on one.
  local function tabs(frame)
    local out = {}
    for i, seg in ipairs(frame.filters.segments) do out[i] = seg.label:GetText() end
    return out
  end
  local function click(frame, value)
    for _, seg in ipairs(frame.filters.segments) do
      if seg.option.value == value then seg:GetScript("OnClick")(seg, "LeftButton") end
    end
  end
  local function names(rows, field)
    local out = {}
    for _, row in ipairs(rows) do
      if row:IsShown() then out[#out + 1] = row.name:GetText() .. (field and (":" .. tostring(row.arrow:IsShown())) or "") end
    end
    return out
  end

  it("keeps one colour per tab, says how many each colour has and remembers the tab", function()
    local t = start({ saved = { guide = { enabled = true } } })
    trade(t)
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    local frame = t.P.Guide:GetFrame()
    expect(tabs(frame)).toEqual({ "All", "1", "0", "1", "" }) -- no upgrade source here: the Upgrades tab has no count
    expect({ frame.filters.segments[2].mark ~= nil, frame.filters.segments[2].mark.texture.craftbuddyToken,
      frame.filters.segments[5].mark.texture.craftbuddyToken }).toEqual({ true, "skill.optimal", "gear.up" })
    click(frame, "easy")
    expect({ names(frame.rows), t.M.db.guide.filter, frame.filters.segments[4].active }).toEqual({ { "Handful of Copper Bolts" }, "easy", true })
    click(frame, "medium")
    expect({ names(frame.rows), frame.note:GetText(), frame.routeTitle:IsShown() }).toEqual({ {}, "No yellow recipe now.", true })
    t.ctl.Fire("TRADE_SKILL_CLOSE")
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    expect(frame.filters.segments[3].active).toBe(true)
    click(frame, "all")
    expect(names(frame.rows)).toEqual({ "Rough Blasting Powder", "Handful of Copper Bolts" })
    t.ns.Locale:Set("trTR")
    t.ctl.Advance(0.3)
    expect(tabs(frame)[1]).toBe("Tümü")
  end)

  -- A tailor with a vest, a cloak, cloth and a bag; Pawn calls the vest an upgrade.
  local function tailor(t)
    t.s.tradeLine = "Tailoring"
    t.s.trade = {
      { "Tailoring", "header" },
      { "Brown Linen Vest", "optimal", made = 2568, reagents = { { 2589, 2 } } },
      { "Linen Cloak", "medium", made = 2570, reagents = { { 2589, 1 } } },
      { "Bolt of Linen Cloth", "easy", made = 2996, reagents = { { 2589, 2 } } },
      { "Linen Bag", "easy", made = 4238, reagents = { { 2589, 3 } } },
    }
    t.s.bags[2589] = 5
  end

  it("lists what the profession makes that Pawn calls an upgrade, and marks it on every tab", function()
    local pawn = { [2568] = true, [2570] = false }
    local t = start({ saved = { guide = { enabled = true } }, pawn = pawn })
    tailor(t)
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    local frame = t.P.Guide:GetFrame()
    expect(names(frame.rows, true)).toEqual({ "Linen Cloak:false", "Brown Linen Vest:true", "Bolt of Linen Cloth:false", "Linen Bag:false" })
    expect(tabs(frame)[5]).toBe("1")
    expect(t.s.pawnAsked).toBe(2) -- the vest and the cloak: neither the cloth nor the bag is gear
    local tip = t.P.Guide.EntryLines(frame.rows[2].entry)
    expect(tip[2]).toEqual({ "An upgrade for you · Pawn", "gear.up" })
    click(frame, "upgrades")
    local ups, total, waiting, source = t.P.Guide:GetUpgrades()
    expect({ #ups, total, waiting, source }).toEqual({ 1, 1, 0, "pawn" })
    expect({ names(frame.ups, true), frame.ups[1].info:GetText(), frame.upTitle:GetText() })
      .toEqual({ { "Brown Linen Vest:true" }, "1|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t 4|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t", "UPGRADES · PAWN" }) -- the vendor's thread, estimated cloth
    expect({ names(frame.rows), frame.routeTitle:IsShown(), frame.note:IsShown() }).toEqual({ {}, false, false })
    local lines = t.P.Guide.UpgradeLines(ups[1])
    expect({ lines[2][1], lines[3][1], lines[5][1] }).toEqual({ "An upgrade for you · Pawn", "You know it",
      "Your bags hold enough for 2 crafts" })
    expect(t.run("debug guide")).toContain("Tab: upgrades · upgrades from auto > Pawn · upgrades 1 · not known yet 0")
    t.ctl.Fire("BAG_UPDATE_DELAYED")
    t.ctl.Advance(0.3)
    expect(t.s.pawnAsked).toBe(2) -- asked once per open window
    pawn[2570] = true -- the cloak is better once the old cloak comes off
    t.ctl.Fire("PLAYER_EQUIPMENT_CHANGED", 15)
    t.ctl.Advance(0.3)
    expect({ t.s.pawnAsked, names(frame.ups) }).toEqual({ 4, { "Linen Cloak", "Brown Linen Vest" } }) -- cheaper first
    t.ctl.Fire("LEARNED_SPELL_IN_SKILL_LINE", 750, 1) -- a proficiency learned (Plate Mail at 40): asked again
    t.ctl.Advance(0.3)
    expect(t.s.pawnAsked).toBe(6)
  end)

  it("puts the biggest upgrade first with its percentage, red what the level cannot wear, and hides that on request", function()
    local pawn = { [2568] = true, [2570] = true }
    local t = start({ saved = { guide = { enabled = true, filter = "upgrades" } }, pawn = pawn })
    tailor(t)
    t.s.level = 10
    local pct = { [2568] = 3, [2570] = 12.5 }
    t.ns.Services.Upgrades.TooltipPercent = function(_, id) return pct[id] end
    t.ns.Compat.GetItemLevels = function(id) return 20, id == 2570 and 15 or 5 end -- the cloak needs level 15
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    local frame = t.P.Guide:GetFrame()
    expect(names(frame.ups)).toEqual({ "Linen Cloak", "Brown Linen Vest" }) -- +12.5% before +3%, cheaper or not
    expect({ frame.ups[1].pct:GetText(), frame.ups[2].pct:GetText() }).toEqual({ "+12.5%", "+3%" })
    expect({ frame.ups[1].icon.unusable, frame.ups[2].icon.unusable }).toEqual({ true, false })
    local lines = t.P.Guide.UpgradeLines(frame.ups[1].up)
    expect({ lines[2], lines[3] }).toEqual({ { "An upgrade for you: +12.5% · Pawn", "gear.up" },
      { "Requires level 15 (you are 10)", "danger" } })
    expect({ frame.onlyLevel:IsShown(), frame.onlyLevel:GetChecked(), frame.upNote:IsShown() }).toEqual({ true, false, false })
    frame.onlyLevel:SetChecked(true)
    t.ctl.Advance(0.3)
    expect({ names(frame.ups), frame.upNote:GetText(), tabs(frame)[5], t.M.db.guide.onlyLevel })
      .toEqual({ { "Brown Linen Vest" }, "1 hidden: needs a higher level.", "1", true })
    t.ns.Locale:Set("trTR")
    t.ctl.Advance(0.3)
    expect({ frame.ups[1].pct:GetText(), frame.upNote:GetText(), frame.onlyLevel.label:GetText() })
      .toEqual({ "+%3", "1 tanesi gizli: seviyen yetmiyor.", "Sadece seviyemin yettikleri" })
    click(frame, "all")
    expect(frame.onlyLevel:IsShown()).toBe(false)
  end)

  it("picks Pawn's scale on the Upgrades tab, the same setting as Missing recipes' (user request 2026-11-27)", function()
    local pawn = { [2568] = true }
    local t = start({ saved = { guide = { enabled = true, filter = "upgrades" } }, pawn = pawn })
    tailor(t)
    t.env.PawnGetAllScalesEx = function()
      return { { Name = "Pally Ret", LocalizedName = "Pally Ret", IsVisible = true },
        { Name = "Pally Tank", LocalizedName = "Pally Tank", IsVisible = true } }
    end
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    local frame = t.P.Guide:GetFrame()
    expect({ frame.scale:IsShown(), #frame.scale.options }).toEqual({ true, 3 }) -- best, then each scale Pawn shows
    local asked = t.s.pawnAsked
    t.ns.Services.Upgrades:SetPawnScale("Pally Tank") -- what the dropdown's choice does
    t.ctl.Advance(0.3)
    expect({ t.ns.DB:Get("settings.upgrades.pawnScale"), frame.scale:IsShown(), t.s.pawnAsked > asked }).toEqual({ "Pally Tank", true, true })
    t.env.PawnGetAllScalesEx = nil -- no scales to pick (or not Pawn): no dropdown
    t.ns.Services.Upgrades:Changed()
    t.ctl.Advance(0.3)
    expect(frame.scale:IsShown()).toBe(false)
  end)

  it("asks again for what Pawn cannot tell yet, and says when there is no upgrade source", function()
    local pawn = { [2570] = false }
    local t = start({ saved = { guide = { enabled = true, filter = "upgrades" } }, pawn = pawn })
    tailor(t)
    t.ctl.Fire("TRADE_SKILL_SHOW")
    t.ctl.Advance(0.3)
    local frame = t.P.Guide:GetFrame()
    expect({ names(frame.ups), frame.upNote:GetText() }).toEqual({ {}, "Checking the items…" })
    pawn[2568] = true -- Pawn knows now
    t.ctl.Advance(1.3)
    expect({ names(frame.ups), frame.upNote:IsShown() }).toEqual({ { "Brown Linen Vest" }, false })
    t.ns.Integrations:SetEnabled("pawn", false)
    t.ctl.Advance(0.3)
    expect({ names(frame.ups), frame.upNote:GetText(), tabs(frame)[5], frame.upTitle:IsShown() })
      .toEqual({ {}, "No upgrade source: install Pawn, ForeverGear, Forever Leveling BiS or OneForAll.", "", false })
  end)
end)

describe("Professions module", function()
  it("is off with nothing held or listening when switched off", function()
    local t = start({ bindings = { F = "CRAFTBUDDY_FISHING" }, saved = { sound = { enabled = true } } })
    t.cast()
    t.Sessions:Start("fishing")
    t.ns.ModuleManager:SetEnabled("Professions", false)
    expect({ next(t.s.overrides), t.s.cvars.Sound_MusicVolume, t.s.cvars.SoftTargetInteract, t.Hud:IsShown() })
      .toEqual({ nil, "0.4", "1", false })
    expect({ t.ns.Events:Has("UNIT_SPELLCAST_CHANNEL_START"), t.ns.Events:Has("LOOT_SLOT_CLEARED") }).toEqual({ false, false })
    expect(t.run("session")).toContain("The Professions module is off")
  end)

  it("reports its state with /craftbuddy debug fishing", function()
    local t = start({ mainHand = 6256, bindings = { F = "CRAFTBUDDY_FISHING" } })
    local out = t.run("debug fishing")
    expect(out).toContain("Fishing spell: Fishing (7620) · keys: F · pole in hand: yes · mode: cast")
    expect(out).toContain("F > SPELL Fishing")
  end)
end)

describe("Professions page", function()
  local t = start({ bindings = { F = "CRAFTBUDDY_FISHING" }, addons = { "Angleur" } })
  local MF = t.ns.UI.MainFrame
  local Page = t.P.Page
  local function row(card, labelKey, nth)
    local n = 0
    for _, r in ipairs(card.rows) do
      if r.def.labelKey == labelKey then
        n = n + 1
        if n == (nth or 1) then return r end
      end
    end
  end
  local function shown(card)
    local out = {}
    for _, r in ipairs(card.rows) do
      if r:IsShown() and r.label then out[#out + 1] = r.def.labelKey end
    end
    return out
  end
  local page

  it("is a UTILITY page with its seven cards", function()
    MF:Open("Professions")
    page = Page:GetFrame()
    expect({ page.title:GetText(), page:GetCard("oneKey").headTitle:GetText(), page:GetCard("sound").headTitle:GetText(),
      page:GetCard("lure").headTitle:GetText(), page:GetCard("session").overline:GetText(), page:GetCard("history").overline:GetText(),
      page:GetCard("where").overline:GetText(), page:GetCard("guide").headTitle:GetText() })
      .toEqual({ "Professions", "One-key fishing", "Sound enhancer", "Lure reminder", "GATHERING SESSION", "HISTORY", "WHERE TO FISH", "Trade window panel" })
    expect(t.ns.UI.Sidebar:GetSelected()).toBe("Professions")
    local oneKey = page:GetCard("oneKey")
    expect(row(oneKey, "FISHING_KEY").control:GetText()).toBe("F")
    expect(shown(oneKey)).toEqual({ "CONV_OTHER_ADDON", "FISHING_KEY", "FISHING_SET_KEY", "FISHING_CLEAR_KEY", "FISHING_LURE" })
    expect(oneKey.headDesc:GetText()).toBe("With a fishing pole in your main hand, press to cast. When you hear the splash, press again to hook. Step aside to cast again. Without the pole the key does what you bound to it.")
    expect(row(oneKey, "CONV_OTHER_ADDON").desc:GetText()).toContain("Angleur")
    -- the lure reminder's switch is on its own card again (ADR-078: no Reminders page)
    expect({ page:GetCard("sound").switch:GetChecked(), page:GetCard("lure").switch:GetChecked(), page:GetCard("guide").switch:GetChecked() })
      .toEqual({ false, false, false })
  end)

  it("starts and stops a session from its card and lists it in the history", function()
    local card = page:GetCard("session")
    expect(row(card, "SESSION_START_ROW"):IsShown()).toBe(true)
    row(card, "SESSION_START_ROW").control:GetScript("OnClick")(row(card, "SESSION_START_ROW").control)
    t.loot({ { id = 6303, count = 3 } }, true)
    t.ctl.Advance(0)
    expect({ row(card, "SESSION_START_ROW"):IsShown(), row(card, "SESSION_NOW_ROW").control:GetText() })
      .toEqual({ false, "Fishing · 3 items · 3|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t" })
    expect({ row(card, "SESSION_PAUSE_ROW", 1):IsShown(), row(card, "SESSION_PAUSE_ROW", 2):IsShown() }).toEqual({ true, false })
    row(card, "SESSION_STOP_ROW").control:GetScript("OnClick")(row(card, "SESSION_STOP_ROW").control)
    t.ctl.Advance(0)
    local history = page:GetCard("history").rows[1].custom
    expect({ history.lines[1]:IsShown(), history.lines[1].text:GetText(), history.empty:IsShown() })
      .toEqual({ true, "Fishing · " .. Page.When(t.M.charDb.history[1].started) .. " · 0:00 · 3 items", false })
  end)

  it("has no Kind to pick on a gathering profession's page: the page is the kind", function()
    MF:Open("Prof:MINING")
    local prof = t.P.ProfPage:GetPage("MINING")
    prof:SelectTab("session")
    local card = prof:GetTabFrame("session"):GetCard("session")
    expect(shown(card)).toEqual({ "SESSION_START_ROW", "SESSION_HUD", "SESSION_PRICE", "INFOBAR_LOCK", "INFOBAR_SCALE",
      "INFOBAR_RESET_PLACE" })
    row(card, "SESSION_START_ROW").control:GetScript("OnClick")(row(card, "SESSION_START_ROW").control)
    expect(t.Sessions:Get().kind).toBe("mining")
    t.Sessions:Stop()
    MF:Open("Prof:FISHING")
    local fishing = t.P.ProfPage:GetPage("FISHING")
    fishing:SelectTab("session")
    local fcard = fishing:GetTabFrame("session"):GetCard("session")
    expect(shown(fcard)).toContain("SESSION_AUTO_START")
    expect(shown(fcard)[1]).toBe("SESSION_START_ROW")
    MF:Open("Professions")
  end)

  it("shows the fish of the area you are in, finds a fish and sets a waypoint to its water", function()
    t.ns.Services.Position.Get = function() return { uiMapID = 1429, x = 0.5, y = 0.5, continentID = 0, wx = 0, wy = 0 } end
    t.ns.Services.Geo.ToWorld = function(_, map, x, y) return map == 1411 and 1 or 0, x * 1000 + map, y * 1000 end
    local placed
    t.ns.Services.Waypoints.Set = function(_, spawn, title) placed = { spawn.m, spawn.x, spawn.y, title } end
    t.s.skills[356] = 60
    MF:Open("Settings")
    MF:Open("Professions")
    local box = page:GetCard("where").rows[1].custom
    expect(box.here:GetText()).toBe("Here · Elwynn Forest: skill 1 · no getaways 25 · Raw Brilliant Smallfish 59%, Raw Longjaw Mud Snapper 40%")
    expect(box.note:GetText()).toContain("Type a fish's name")
    box.search:SetText("blackm")
    local lines = {}
    for _, line in ipairs(box.lines) do
      if line:IsShown() then lines[#lines + 1] = line.text:GetText() end
    end
    expect(lines).toEqual({ "Oily Blackmouth" })
    box.lines[1]:GetScript("OnClick")(box.lines[1])
    expect(box.title:GetText()).toBe("Oily Blackmouth")
    local first = box.lines[1]
    expect({ first.go:IsShown(), first.row.reachable }).toEqual({ true, true })
    local shown = 0
    for _, line in ipairs(box.lines) do if line:IsShown() then shown = shown + 1 end end
    expect(shown).toBe(8) -- the nearest eight
    first.go:GetScript("OnClick")(first.go, "LeftButton")
    expect({ placed[1], placed[4] }).toEqual({ first.row.map, "Oily Blackmouth · " .. first.text:GetText() })
    box.search:SetText("zzz")
    expect(box.note:GetText()).toBe("No fish by that name.")
    box.search:SetText("")
  end)

  it("picks whose word the guide's Upgrades tab takes, among the sources there now", function()
    MF:Open("Professions")
    t.set("guide.enabled", true)
    t.ctl.Advance(0.3)
    local r = row(page:GetCard("guide"), "GUIDE_UPGRADES_SOURCE")
    local values = {}
    for i, o in ipairs(r.control.options) do values[i] = o.value .. ":" .. tostring(not o.disabled) end
    expect(values).toEqual({ "auto:true", "forevergear:false", "pawn:false", "levelingbis:false", "oneforall:false" })
    expect({ r:IsShown(), r.label:GetText(), r.control.label:GetText() }).toEqual({ true, "Upgrades from", "Automatic" })
    expect(r.desc:GetText()).toBe("The guide's Upgrades tab needs Pawn, ForeverGear, Forever Leveling BiS or OneForAll. None of them is there now.")
    t.set("guide.enabled", false)
  end)

  it("writes the date the way each language does", function()
    local epoch = os.time({ year = 2026, month = 10, day = 26, hour = 14, min = 2 })
    expect(Page.When(epoch)).toBe("10/26 14:02")
    t.ns.Locale:Set("trTR")
    expect(Page.When(epoch)).toBe("26.10 14:02")
    t.ns.Locale:Set("enUS")
  end)
end)

describe("Compat.GetTradeSkillRecipes", function()
  it("reads the Mainline profession window (C_TradeSkillUI)", function()
    local env = T.WoW.NewEnv({ globals = {
      C_TradeSkillUI = {
        IsTradeSkillReady = function() return true end,
        GetAllRecipeIDs = function() return { 11, 12, 13 } end,
        GetRecipeInfo = function(id)
          if id == 13 then return { learned = false, name = "Unknown" } end
          return { learned = true, name = id == 11 and "Linen Bandage" or "Heavy Linen Bandage", icon = 133688,
            relativeDifficulty = id == 11 and 2 or 0 }
        end,
        GetRecipeSchematic = function(id)
          return { outputItemID = id == 11 and 1251 or 2581, quantityMin = 1,
            reagentSlotSchematics = { { reagents = { { itemID = 2589 } }, quantityRequired = id == 11 and 1 or 2, reagentType = 1 },
              { reagents = { { itemID = 9999 } }, quantityRequired = 1, reagentType = 0 } } }
        end,
        GetBaseProfessionInfo = function() return { skillLevel = 40, maxSkillLevel = 75 } end,
      },
    } })
    local ns = T.WoW.Load(env, { "Core/Init.lua", "Core/Util.lua", "Core/Compat.lua" })
    local recipes, rank, max = ns.Compat.GetTradeSkillRecipes()
    expect({ #recipes, rank, max, recipes[1].difficulty, recipes[2].difficulty, recipes[2].reagents })
      .toEqual({ 2, 40, 75, "easy", "optimal", { { itemID = 2589, count = 2 } } })
  end)

  it("says nothing without an open window", function()
    local env = T.WoW.NewEnv()
    local ns = T.WoW.Load(env, { "Core/Init.lua", "Core/Util.lua", "Core/Compat.lua" })
    expect(ns.Compat.GetTradeSkillRecipes()).toBeNil()
  end)
end)
