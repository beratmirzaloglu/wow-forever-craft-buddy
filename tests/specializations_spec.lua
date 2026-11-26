-- Profession specializations (user request 2026-11-24: "Armorsmith opens with a quest in Blacksmithing: send me
-- there"): the shipped quests (Data/Recipes/Sources specs), which groups are still open, the guide's step at the skill
-- that opens them with a button per choice, the Today line and the Missing recipes rows.

local known, done = {}, {}
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  UnitLevel = function() return 40 end,
  GetRealmName = function() return "Forever" end,
  UnitFactionGroup = function() return "Alliance" end,
  GetProfessions = function() return 1 end,
  GetProfessionInfo = function() return "Blacksmithing", nil, 200, 225, 0, 0, 164 end,
  IsPlayerSpell = function(id) return known[id] == true end,
  C_QuestLog = { IsQuestFlaggedCompleted = function(id) return done[id] == true end },
  C_Map = { GetBestMapForUnit = function() return 1455 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end },
} })
local P = ns.Modules.Professions
local Logic, CV = P.Logic, P.CraftViews

local function src() return P.Missing:Sources() end

describe("Specialization data", function()
  it("ships the quests that open each specialization, with their givers", function()
    local specs = src().specs
    expect({ #specs[164], #specs[165], #specs[202] }).toEqual({ 2, 1, 1 })
    local bs = specs[164][1]
    expect({ bs.need, bs.level, bs.options[1].key, bs.options[2].key }).toEqual({ 200, 40, "ARMORSMITH", "WEAPONSMITH" })
    expect(specs[164][2].after).toBe(9787) -- the master smiths: only a Weaponsmith
    expect({ specs[165][1].need, specs[202][1].need, specs[202][1].level }).toEqual({ 225, 200, 30 })
    for _, groups in pairs(specs) do
      for _, g in ipairs(groups) do
        for _, o in ipairs(g.options) do
          expect(ns.L["PSPEC_" .. o.key] ~= nil).toBe(true)
          for _, q in ipairs(o.q) do expect(src().quests[q[1]] ~= nil).toBe(true) end
        end
      end
    end
  end)

  it("sends each faction to its own quest giver", function()
    local armor = src().specs[164][1].options[1]
    expect(Logic.SpecPlaces(src(), armor, "A")[1].name).toBe("Grumnus Steelshaper")
    expect(Logic.SpecPlaces(src(), armor, "H")[1].name).toBe("Okothos Ironrager")
    -- Gnomish Engineering: an engineer's quest first, then the pledge at a master
    local gnome = src().specs[202][1].options[1]
    local first, later = {}, {}
    for _, p in ipairs(Logic.SpecPlaces(src(), gnome, "A")) do
      local list = p.later and later or first
      list[#list + 1] = p.name
    end
    expect(first).toContain("Lilliam Sparkspindle")
    expect(later).toEqual({ "Tinkmaster Overspark" })
    later = {}
    for _, p in ipairs(Logic.SpecPlaces(src(), gnome, "H")) do if p.later then later[#later + 1] = p.name end end
    expect(later).toEqual({ "Oglethorpe Obnoticus" })
  end)
end)

describe("Logic.OpenSpecs", function()
  local groups = { { need = 200, options = { { key = "A", spell = 1, q = { { 10, "AH" } } }, { key = "B", spell = 2, q = { { 11, "AH" } } } } },
    { need = 250, after = 2, options = { { key = "C", spell = 3, q = { { 12, "AH" } } } } } }

  it("keeps a group until one of its choices is taken, and one that asks another first until that is known", function()
    local function open(spells, quests)
      local out = {}
      for i, g in ipairs(Logic.OpenSpecs(groups, function(s) return spells[s] == true end,
        function(q) return quests[q] == true end)) do out[i] = g.need end
      return out
    end
    expect(open({}, {})).toEqual({ 200 })
    expect(open({ [1] = true }, {})).toEqual({})
    expect(open({ [2] = true }, {})).toEqual({ 250 })
    expect(open({}, { [11] = true })).toEqual({}) -- the quest finished: B is taken even when the spell does not say so
    expect(open({ [2] = true, [3] = true }, {})).toEqual({})
  end)
end)

describe("Logic.FullPath with specializations", function()
  local function recipe(spell, learn, yellow, gray)
    return { spell = spell, learn = learn, yellow = yellow, gray = gray, source = "trainer", price = 10, ups = 1,
      item = spell + 1000, made = 1, reagents = { { itemID = 100, count = 1 } } }
  end
  local recipes = { recipe(1, 150, 210, 240), recipe(2, 200, 260, 300), recipe(3, 250, 300, 320) }
  local priceOf = function() return 10 end
  local function kinds(path)
    local out = {}
    for i, s in ipairs(path.steps) do
      out[i] = s.kind == "make" and ("make" .. s.from) or (s.kind .. s.at)
    end
    return out
  end

  it("puts the step where the skill reaches it, after a rank at the same cap, and not once passed", function()
    local g = { need = 200, options = {} }
    local path = Logic.FullPath({ recipes = recipes, from = 180, max = 225, to = 230, priceOf = priceOf, specs = { g } })
    local k = kinds(path)
    expect({ k[1], path.steps[1].to }).toEqual({ "make180", 200 })
    expect(k[2]).toBe("spec200")
    expect({ k[3], k[#k - 1] }).toEqual({ "make200", "learn225" })
    expect(Logic.FullPath({ recipes = recipes, from = 200, max = 225, to = 210, priceOf = priceOf, specs = { g } }).steps[1].kind)
      .toBe("spec")
    expect(kinds(Logic.FullPath({ recipes = recipes, from = 201, max = 225, to = 210, priceOf = priceOf, specs = { g } }))[1])
      .toBe("make201")
    local lw = Logic.FullPath({ recipes = recipes, from = 225, max = 225, to = 230, priceOf = priceOf,
      specs = { { need = 225, options = {} } } })
    expect({ lw.steps[1].kind, lw.steps[2].kind, lw.steps[3].kind }).toEqual({ "learn", "spec", "make" })
  end)
end)

describe("Blacksmithing at 200", function()
  local MF, ProfPage = ns.UI.MainFrame, P.ProfPage

  it("names the choices, their quests and givers", function()
    local title, caption, hint, choices = CV.SpecText({ kind = "spec", at = 200, group = src().specs[164][1] })
    expect(title).toBe("Specialize: Armorsmith or Weaponsmith")
    expect(caption).toContain("character level 40")
    expect(hint).toContain("The Art of the Armorsmith, from Grumnus Steelshaper")
    expect(hint).toContain("The Way of the Weaponsmith, from Ironus Coldsteel")
    expect({ #choices, choices[1].best.name }).toEqual({ 2, "Grumnus Steelshaper" })
    local _, _, masters = CV.SpecText({ kind = "spec", at = 250, group = src().specs[164][2] })
    expect(masters).toContain("Only for a Weaponsmith.")
  end)

  it("shows the step on the guide with a button per choice that sets the waypoint", function()
    MF:Open("Prof:BLACKSMITHING")
    ctl.Advance(1)
    local page = ProfPage:GetPage("BLACKSMITHING")
    local view = page:GetTabFrame("guide")
    expect(view.hero.step.kind).toBe("spec")
    expect(view.hero.title:GetText()).toBe("Specialize: Armorsmith or Weaponsmith")
    expect({ view.hero.ways[1]:IsShown(), view.hero.ways[2]:IsShown(), view.hero.way:IsShown(), view.hero.queue:IsShown() })
      .toEqual({ true, true, false, false })
    expect(view.hero.ways[2].label:GetText()).toBe("Weaponsmith")
    local set
    local real = ns.Services.Waypoints.Set
    ns.Services.Waypoints.Set = function(_, spot, title) set = { spot.m, title } end
    view.hero.ways[2]:GetScript("OnClick")(view.hero.ways[2], "LeftButton")
    ns.Services.Waypoints.Set = real
    expect(set).toEqual({ 1455, "Weaponsmith: The Way of the Weaponsmith" })
    -- Today says the same once the recipes are known (until then: open the window)
    local Chars = ns.Services.Characters
    local knownSet = Chars.KnownSet
    Chars.KnownSet = function() return {} end
    CV.Invalidate()
    local step = P.NextStep.For("BLACKSMITHING")
    Chars.KnownSet = knownSet
    CV.Invalidate()
    expect({ step.kind, step.title }).toEqual({ "spec", "Specialize: Armorsmith or Weaponsmith" })
  end)

  it("lists each choice under Missing recipes, after the rank", function()
    local entries = P.Missing:Entries("BLACKSMITHING")
    local specs = {}
    for _, e in ipairs(entries) do if e.spec then specs[#specs + 1] = e end end
    expect(#specs).toBe(2)
    expect({ specs[1].kind, specs[1].now, specs[1].places[1].name }).toEqual({ "quest", true, "Grumnus Steelshaper" })
    for i, e in ipairs(entries) do
      if not (e.rank or e.spec) then
        for j = i + 1, #entries do expect(entries[j].spec == nil).toBe(true) end
        break
      end
    end
  end)

  it("drops the step once a choice is taken", function()
    known[9788] = true -- Armorsmith
    CV.Invalidate()
    local data = CV.Compute("BLACKSMITHING")
    for _, s in ipairs(data.path.steps) do expect(s.kind ~= "spec").toBe(true) end
    local entries = P.Missing:Entries("BLACKSMITHING")
    for _, e in ipairs(entries) do expect(e.spec == nil).toBe(true) end
    known[9788] = nil
  end)
end)
