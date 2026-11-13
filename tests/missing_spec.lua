-- The Missing Recipes page (Modules/Professions/Missing.lua, docs/24 §Eksik tarifler): which recipes a profession can
-- still learn and where, the vendors seen in game, the shipped sources and the page itself.

local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function(unit) if unit == "npc" then return "Kaita Deepforge" end return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  UnitFactionGroup = function() return "Alliance" end,
  GetProfessions = function() return 1 end,
  GetProfessionInfo = function() return "Tailoring", nil, 60, 75, 0, 0, 197 end,
} })
local P = ns.Modules.Professions
local Logic = P.Logic

describe("Logic.MissingRecipes", function()
  local sources = {
    trainers = { [197] = { 1, 5 } },
    npcs = {
      [1] = { "Trainer A", 1453, 50, 50, "A" }, [5] = { "Trainer H", 1454, 50, 50, "H" },
      [2] = { "Vendor H", 1454, 10, 10, "H" }, [3] = { "Vendor A", 1453, 20, 20, "AH" },
      [4] = { "Defias Pillager", 1436, 30, 30, nil }, [6] = { "Quest giver", 1429, 40, 40, "A" },
    },
    items = { [100] = { v = { 2, 3 }, d = { 4 } }, [101] = { w = 40 }, [102] = { q = { 9 } } },
    quests = { [9] = { "A quest", 6 } },
    objects = {},
  }
  local rows = {
    { spell = 1, source = "trainer", learn = 50 },
    { spell = 2, source = "item", recipeItem = 100, learn = 100 },
    { spell = 3, source = "item", recipeItem = 101, learn = 10 },
    { spell = 4, source = "profession", learn = 1 },
    { spell = 5, source = "item", recipeItem = 999, learn = 1 }, -- nobody sells or drops it
    { spell = 6, source = "unknown", learn = 1 },
    { spell = 7, source = "item", recipeItem = 102, learn = 30 },
    { spell = 8, source = "trainer", learn = 1 }, -- known already
  }

  it("lists what is not known with its sources, the faction's only, learnable now first", function()
    local list, counts = Logic.MissingRecipes({ rows = rows, known = { [8] = true }, rank = 60, line = 197, faction = "A",
      sources = sources })
    local spells, kinds = {}, {}
    for i, e in ipairs(list) do spells[i], kinds[i] = e.recipe.spell, e.kind end
    expect(spells).toEqual({ 3, 7, 1, 2 }) -- 10, 30, 50 (now), then 100
    expect(kinds).toEqual({ "drop", "quest", "trainer", "vendor" })
    expect(counts).toEqual({ all = 4, trainer = 1, vendor = 1, drop = 2, quest = 1 })
    local vendor = list[4]
    expect({ #vendor.places, vendor.places[1].name, vendor.places[2].name, vendor.now }).toEqual({ 2, "Vendor A", "Defias Pillager", false })
    expect({ list[1].world, #list[3].places, list[3].places[1].name }).toEqual({ 40, 1, "Trainer A" }) -- not the Horde's
  end)

  it("puts a vendor seen in game first, with what it asks", function()
    local seen = { [101] = { n = "Favor Quartermaster", m = 1453, x = 60, y = 70, price = 0,
      costs = { { name = "Merchant's Favor", amount = 5 } } } }
    local list = Logic.MissingRecipes({ rows = { rows[3] }, rank = 60, line = 197, faction = "A", sources = sources, seen = seen })
    expect({ list[1].kind, list[1].places[1].seen, list[1].places[1].costs[1].amount }).toEqual({ "vendor", true, 5 })
  end)

  it("filters by tab and by what can be learned now", function()
    local list = Logic.MissingRecipes({ rows = rows, rank = 60, line = 197, faction = "A", sources = sources })
    expect(#Logic.MissingFilter(list, "drop", false)).toBe(2)
    expect(#Logic.MissingFilter(list, "all", true)).toBe(4) -- 8 is unknown here: a trainer recipe at 1
    expect(#Logic.MissingFilter(list, "vendor", true)).toBe(0)
  end)
end)

describe("Recipe vendors seen in game", function()
  it("remembers what a merchant sells, its price and where it stands", function()
    local store = {}
    local n = P.RecipeVendors.Remember(store, { { itemID = 500, name = "Pattern: X", price = 0,
      costs = { { name = "Merchant's Favor", amount = 3 } } } }, { n = "Quartermaster", m = 1453, x = 0.512, y = 0.4 }, 1000)
    expect(n).toBe(1)
    expect(store[500]).toEqual({ n = "Quartermaster", m = 1453, x = 51.2, y = 40, price = 0,
      costs = { { name = "Merchant's Favor", amount = 3 } }, at = 1000 })
    expect(P.RecipeVendors.Remember(store, {}, nil, 1)).toBe(0)
  end)

  it("listens to merchants only while switched on", function()
    expect(P.RecipeVendors:IsListening()).toBe(false)
    ns.DB:Set("modules.Professions.recipeVendors.enabled", true)
    expect(P.RecipeVendors:IsListening()).toBe(true)
    ns.DB:Set("modules.Professions.recipeVendors.enabled", false)
    expect(P.RecipeVendors:IsListening()).toBe(false)
  end)
end)

describe("Shipped recipe sources", function()
  it("load, name a place for every creature, object and quest giver, and have trainers for every crafting line", function()
    local s = ns.Data.LoadRecipeSources()
    expect(s.meta.items > 500).toBe(true)
    local missing = {}
    for item, e in pairs(s.items) do
      for _, key in ipairs({ "v", "d" }) do
        for _, id in ipairs(e[key] or {}) do if not s.npcs[id] then missing[#missing + 1] = key .. id end end
      end
      for _, id in ipairs(e.o or {}) do if not s.objects[id] then missing[#missing + 1] = "o" .. id end end
      for _, id in ipairs(e.q or {}) do
        if not (s.quests[id] and s.npcs[s.quests[id][2]]) then missing[#missing + 1] = "q" .. id end
      end
    end
    expect(missing).toEqual({})
    for _, line in ipairs({ 171, 164, 333, 202, 165, 197, 185, 129 }) do expect(#(s.trainers[line] or {}) > 0).toBe(true) end
  end)
end)

describe("Missing recipes page", function()
  it("sits under the professions and lists Tailoring's recipes with a way there", function()
    local MF = ns.UI.MainFrame
    expect(ns.UI.Sidebar.ProfessionPages()[1].id).toBe("Missing")
    MF:Open("Missing")
    ctl.Advance(0)
    local page = P.Missing:GetPage()
    expect({ MF:GetPage(), page.title:GetText(), page.profession.label:GetText() }).toEqual({ "Missing", "Missing recipes", "Tailoring" })
    expect(#page.shown > 20).toBe(true)
    expect(page.note:GetText()).toContain("Open your Tailoring window once")
    local set
    ns.Services.Waypoints.Set = function(_, spawn, title) set = { spawn.m, title } end
    local row
    for _, r in ipairs(page.rows) do if r:IsShown() and r.go:IsEnabled() then row = r break end end
    row.go:GetScript("OnClick")(row.go, "LeftButton")
    expect(set ~= nil and type(set[1]) == "number").toBe(true)
    page.tabs:GetTab("trainer"):GetScript("OnClick")(page.tabs:GetTab("trainer"), "LeftButton")
    ctl.Advance(0)
    for _, e in ipairs(page.shown) do expect(e.kinds.trainer).toBe(true) end
  end)
end)
