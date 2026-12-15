-- The Missing recipes tab (Modules/Professions/Missing.lua, docs/24 §Eksik tarifler): which recipes a profession can
-- still learn and where, what opens its next rank, the vendors seen in game, the shipped sources and the tab itself.

local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function(unit) if unit == "npc" then return "Kaita Deepforge" end return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  UnitFactionGroup = function() return "Alliance" end,
  GetProfessions = function() return 1 end,
  GetProfessionInfo = function() return "Tailoring", nil, 60, 75, 0, 0, 197 end,
  C_Map = { GetBestMapForUnit = function() return 1453 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0.6, 0.7 end } end },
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
    expect(Logic.MissingCounts(list, true)).toEqual({ all = 3, trainer = 1, vendor = 0, drop = 1, quest = 1 })
    local vendor = list[4]
    expect({ #vendor.places, vendor.places[1].name, vendor.places[2].name, vendor.now }).toEqual({ 2, "Vendor A", "Defias Pillager", false })
    expect({ list[1].world, #list[3].places, list[3].places[1].name }).toEqual({ 40, 1, "Trainer A" }) -- not the Horde's
  end)

  it("shows a trainer recipe at the trainers who teach it, not at every trainer of the profession", function()
    local only = { spell = 11, source = "trainer", learn = 50, trainers = { 5, 7 } } -- 7: not in the sources
    local list = Logic.MissingRecipes({ rows = { only }, rank = 60, line = 197, faction = "H", sources = sources })
    expect({ #list, #list[1].places, list[1].places[1].name }).toEqual({ 1, 1, "Trainer H" })
    list = Logic.MissingRecipes({ rows = { only }, rank = 60, line = 197, faction = "A", sources = sources })
    expect({ #list, list[1].kind, #list[1].places }).toEqual({ 1, "trainer", 0 }) -- not Trainer A, who does not teach it
  end)

  it("learns a recipe only the other side's trainers teach from its recipe item (Logic.ForFaction)", function()
    local lists = { { 1, 5 }, { 5 } }
    local wing = Logic.DecodeRecipe({ 4094, 4457, 1, 175, 215, 255, 1, 500, 1, { 3404, 1 }, 2, 4609 }, lists)
    expect({ wing.source, wing.price, wing.trainers, wing.altItem }).toEqual({ "trainer", 500, { 5 }, 4609 })
    local side = { [1] = "A", [5] = "H" }
    local function friendlyTo(faction)
      return function(id) if side[id] == nil then return nil end return side[id] == faction end
    end
    expect(Logic.ForFaction(wing, friendlyTo("H"))).toBe(wing) -- Horde: Slagg teaches it
    local alliance = Logic.ForFaction(wing, friendlyTo("A"))
    expect({ alliance.source, alliance.recipeItem, alliance.price, alliance.trainers, alliance.otherSide, wing.source })
      .toEqual({ "item", 4609, nil, nil, { 5 }, "trainer" })
    local noItem = Logic.DecodeRecipe({ 9, 0, 1, 1, 10, 20, 1, 100, 1, { 1, 1 }, 2, 0 }, lists)
    expect({ noItem.altItem, Logic.ForFaction(noItem, friendlyTo("A")).source }).toEqual({ nil, "unknown" })
    local unknownSide = Logic.DecodeRecipe({ 9, 0, 1, 1, 10, 20, 1, 100, 1, { 1, 1 }, 1, 0 }, { { 77 } })
    expect(Logic.ForFaction(unknownSide, friendlyTo("A")).source).toBe("trainer") -- a trainer not known counts
    local everyone = Logic.DecodeRecipe({ 9, 0, 1, 1, 10, 20, 1, 100, 1, { 1, 1 }, 1, 0 }, lists)
    expect(Logic.ForFaction(everyone, friendlyTo("A")).source).toBe("trainer")
    local old = Logic.DecodeRecipe({ 9, 0, 1, 1, 10, 20, 1, 100, 1, { 1, 1 } }, lists) -- a row without trainers
    expect({ old.trainers, Logic.ForFaction(old, friendlyTo("A")).source }).toEqual({ nil, "trainer" })
  end)

  it("ships who teaches each trainer recipe: Barbecued Buzzard Wing only at Slagg (Horde), else its recipe", function()
    local data, src = ns.Data.LoadRecipes(), ns.Data.LoadRecipeSources()
    local wing
    for _, row in ipairs(data.lines[185]) do if row[1] == 4094 then wing = Logic.DecodeRecipe(row, data.trainers[185]) end end
    expect({ wing.source, wing.trainers, wing.altItem }).toEqual({ "trainer", { 2818 }, 4609 })
    expect({ src.npcs[2818][1], src.npcs[2818][5] }).toEqual({ "Slagg", "H" })
    -- an Alliance character's Cooking: not a trainer recipe there (the guide does not send it to Stephen Ryback)
    expect(ns.Services.Player:GetFactionCode()).toBe("A")
    local by = {}
    for _, r in ipairs(P.Module:RecipesFor(185)) do by[r.spell] = r end
    -- Forever's own recipe vendors (QuestieDB's delta base): Recipe: Plain Ol' Paletusk at Martha Wellsworth
    expect({ by[1295834].source, by[1295834].recipeItem }).toEqual({ "item", 274977 })
    expect(src.items[274977].v).toEqual({ 259860 })
    local list = Logic.MissingRecipes({ rows = P.Module:RecipesFor(185), rank = 194, max = 225, line = 185, faction = "A",
      sources = src })
    local paletusk
    for _, e in ipairs(list) do if e.recipe.spell == 1295834 then paletusk = e end end
    expect({ paletusk.kind, paletusk.places[1].name, paletusk.places[1].m, paletusk.now })
      .toEqual({ "vendor", "Martha Wellsworth", 2548, true })
    expect({ by[4094].source, by[4094].recipeItem }).toEqual({ "item", 4609 })
    expect({ by[21175].source, #by[21175].trainers > 5 }).toEqual({ "trainer", true }) -- Spider Sausage: Stormwind too
    -- every trainer of a trainer recipe has a place and a side
    for line, lists in pairs(data.trainers) do
      for _, npcs in ipairs(lists) do
        for _, id in ipairs(npcs) do
          if not src.npcs[id] then error(("trainer %d of line %d has no place"):format(id, line)) end
        end
      end
    end
  end)

  it("puts a vendor seen in game first, with what it asks", function()
    local seen = { [101] = { n = "Favor Quartermaster", m = 1453, x = 60, y = 70, price = 0,
      costs = { { name = "Merchant's Favor", amount = 5 } } } }
    local list = Logic.MissingRecipes({ rows = { rows[3] }, rank = 60, line = 197, faction = "A", sources = sources, seen = seen })
    expect({ list[1].kind, list[1].places[1].seen, list[1].places[1].costs[1].amount }).toEqual({ "vendor", true, 5 })
  end)

  it("puts the books and quests of the ranks ahead first, the next one first", function()
    local s = { ranks = { [185] = { { max = 225, need = 125, item = 16072, name = "Expert Cookbook" },
      { max = 300, need = 225, q = { 9 } } } }, items = { [16072] = { v = { 3 } } }, npcs = sources.npcs, quests = sources.quests }
    local list = Logic.MissingRecipes({ rows = {}, rank = 150, max = 150, line = 185, faction = "A", sources = s })
    expect({ #list, list[1].rank.max, list[1].recipe.name, list[1].places[1].name, list[1].now })
      .toEqual({ 2, 225, "Expert Cookbook", "Vendor A", true })
    expect({ list[2].rank.max, list[2].kind, list[2].now }).toEqual({ 300, "quest", false }) -- Artisan's too
    list = Logic.MissingRecipes({ rows = {}, rank = 200, max = 225, line = 185, faction = "A", sources = s })
    expect({ #list, list[1].kind, list[1].recipe.name, list[1].now }).toEqual({ 1, "quest", "A quest", false })
    expect(#Logic.MissingRecipes({ rows = {}, rank = 300, max = 300, line = 185, faction = "A", sources = s })).toBe(0)
  end)

  it("does not list a rank's book seen at a vendor as a recipe: once read, it is gone", function()
    local s = { ranks = { [356] = { { max = 225, need = 125, item = 16083, name = "Expert Fishing - The Bass and You" },
      { max = 300, need = 225, q = { 9 } } } }, items = { [16083] = { v = { 3 } } }, npcs = sources.npcs, quests = sources.quests }
    local seen = { [16083] = { n = "Old Man Heming", m = 1434, x = 27, y = 77, price = 10000, line = 356,
      name = "Expert Fishing - The Bass and You", skill = 125 } }
    local list = Logic.MissingRecipes({ rows = {}, rank = 144, max = 225, line = 356, faction = "A", sources = s, seen = seen })
    expect({ #list, list[1].kind, list[1].rank.max }).toEqual({ 1, "quest", 300 }) -- Expert read: only Artisan's quest
    list = Logic.MissingRecipes({ rows = {}, rank = 144, max = 150, line = 356, faction = "A", sources = s, seen = seen })
    expect({ #list, list[1].rank.max, list[2].rank.max }).toEqual({ 2, 225, 300 }) -- not read: the book, once
  end)

  it("lists a recipe a vendor was seen selling that the data has not, unless it is known by name", function()
    local seen = { [900] = { n = "Favor Quartermaster", m = 1453, x = 1, y = 2, price = 0, line = 197, name = "Pattern: New Robe",
      costs = { { name = "Merchant's Favor", amount = 5 } } }, [901] = { n = "Q", m = 1, x = 1, y = 1, line = 185, name = "Recipe: X" },
      [902] = { n = "Q", m = 1, x = 1, y = 1, line = 197, name = "Pattern: Known Robe" } }
    local list = Logic.MissingRecipes({ rows = {}, rank = 60, line = 197, faction = "A", sources = sources, seen = seen,
      knownName = function(name) return name == "Pattern: Known Robe" end })
    expect({ #list, list[1].recipe.name, list[1].kind, list[1].skill, list[1].now }).toEqual({ 1, "Pattern: New Robe", "vendor", nil, true })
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
      costs = { { name = "Merchant's Favor", amount = 3 } }, at = 1000, name = "Pattern: X" })
    P.RecipeVendors.Remember(store, { { itemID = 501, name = "Recipe: Y", price = 100, costs = {}, subclass = 5 } },
      { n = "Q", m = 1, x = 0.1, y = 0.1 }, 1)
    expect(store[501].line).toBe(185) -- cooking
    expect(P.RecipeVendors.Remember(store, {}, nil, 1)).toBe(0)
  end)

  it("listens to merchants always while the module is on, not in safe mode", function()
    expect(P.RecipeVendors:IsListening()).toBe(true)
    ns.Integrations:SetSafeMode(true)
    expect(P.RecipeVendors:IsListening()).toBe(false)
    ns.Integrations:SetSafeMode(false)
    expect(P.RecipeVendors:IsListening()).toBe(true)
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

describe("Missing recipes tab", function()
  it("is a tab on every crafting profession, listing its recipes with a way there", function()
    local MF = ns.UI.MainFrame
    local tabs = {}
    for _, t in ipairs(P.ProfPage.TabsFor("TAILORING")) do tabs[#tabs + 1] = t.id end
    expect(tabs).toEqual({ "path", "list", "profit", "upgrades" }) -- 4.0: the recipes a part of Path; gear: Upgrades
    tabs = {}
    for _, t in ipairs(P.ProfPage.TabsFor("ALCHEMY")) do tabs[#tabs + 1] = t.id end
    expect(tabs).toEqual({ "path", "list", "profit" }) -- no gear, no Upgrades tab
    expect(P.ProfPage.Find("TAILORING", "missing").id).toBe("path")
    expect(P.ProfPage.TabsFor("ENCHANTING")[#P.ProfPage.TabsFor("ENCHANTING")].id).toBe("disenchant")
    MF:Open("Prof:TAILORING")
    P.ProfPage:GetPage("TAILORING"):SelectTab("missing")
    ctl.Advance(0)
    local view = P.Missing:GetView("TAILORING")
    expect(#view.shown > 20).toBe(true)
    expect(view.note:GetText()).toContain("Open your Tailoring window once")
    local set
    ns.Services.Waypoints.Set = function(_, spawn, title) set = { spawn.m, title } end
    local row
    for _, r in ipairs(view.rows) do if r:IsShown() and r.go:IsEnabled() then row = r break end end
    row.go:GetScript("OnClick")(row.go, "LeftButton")
    expect(set ~= nil and type(set[1]) == "number").toBe(true)
    view.tabs:GetTab("trainer"):GetScript("OnClick")(view.tabs:GetTab("trainer"), "LeftButton")
    ctl.Advance(0)
    for _, e in ipairs(view.shown) do expect(e.kinds.trainer).toBe(true) end
  end)

  it("names the few trainers who teach Expert and Artisan, of the character's faction (user report 2026-11-17)", function()
    local entries = P.Missing:Entries("TAILORING")
    local expert
    for _, e in ipairs(entries) do if e.rank and e.rank.max == 225 then expert = e end end
    expect(expert ~= nil and expert.rank.t ~= nil).toBe(true)
    local names = {}
    for _, p in ipairs(expert.places) do names[#names + 1] = p.name end
    expect(names).toContain("Georgio Bolero") -- Stormwind
    for _, n in ipairs(names) do expect(n ~= "Josef Gregorian").toBe(true) end -- Undercity: the Horde's
    -- the guide's step at Blacksmithing's 150: who, where, the level; and the way there
    local title, caption, hint, place = P.CraftViews.LearnText({ rankKey = "RANK_EXPERT", at = 150,
      trainers = { 2836, 3355, 4258 }, level = 20 })
    expect(place and place.name).toBe("Bengus Deepforge") -- the Alliance's own before Booty Bay; Orgrimmar is the Horde's
    expect(title).toContain("Learn Expert from")
    expect(caption).toContain("character level 20")
    expect(hint).toContain("Bengus Deepforge")
    expect(hint).toContain("Brikk Keencraft")
    expect(hint:find("Saru Steelfury", 1, true)).toBeNil()
    -- at a cap, the page says who teaches the next rank; Journeyman (75) is any of the profession's trainers
    expect(P.CraftViews.AtCapText(164, 150)).toContain("teaches Expert")
    expect(P.CraftViews.AtCapText(164, 75)).toBeNil()
    local path = P.Logic.FullPath({ recipes = {}, from = 150, max = 150, to = 160, priceOf = function() return 1 end,
      rankOf = function(cap) return P.CraftViews.RankOf(164, cap) end })
    expect({ path.steps[1].kind, #path.steps[1].trainers, path.steps[1].level }).toEqual({ "learn", 3, 20 })
  end)

  it("groups recipes by where what they make is worn, with a row of tabs for the groups there are", function()
    expect({ Logic.SlotKind("INVTYPE_ROBE"), Logic.SlotKind("INVTYPE_2HWEAPON"), Logic.SlotKind("INVTYPE_FINGER"),
      Logic.SlotKind(nil, "Enchant Bracer - Minor Stamina"), Logic.SlotKind(nil, "Enchant 2H Weapon - Impact"),
      Logic.SlotKind("INVTYPE_BAG"), Logic.SlotKind(nil, "Bolt of Silk Cloth") })
      .toEqual({ "chest", "weapon", "jewelry", "wrist", "weapon", "other", "other" })
    expect(P.Missing.SlotTabs({ all = 3, other = 3 })).toBeNil() -- nothing worn (Cooking): no row
    local defs = P.Missing.SlotTabs({ all = 4, other = 1, chest = 2, head = 1 })
    expect({ defs[1].value, defs[2].value, defs[3].value, defs[4].value }).toEqual({ "all", "head", "chest", "other" })
    -- Tailoring with chests and the rest: the row shows, a tab keeps only its group
    env.C_Item = env.C_Item or {}
    local instant = env.C_Item.GetItemInfoInstant
    env.C_Item.GetItemInfoInstant = function(id) return id, "Armor", "Cloth", (id % 2 == 0) and "INVTYPE_CHEST" or "", 0, 4, 1 end
    local view = P.Missing:GetView("TAILORING")
    view.tabs:GetTab("all"):GetScript("OnClick")(view.tabs:GetTab("all"), "LeftButton")
    ctl.Advance(1)
    expect(view.slots:IsShown()).toBe(true)
    local all = #view.shown
    view.slots:GetTab("chest"):GetScript("OnClick")(view.slots:GetTab("chest"), "LeftButton")
    ctl.Advance(1)
    expect(#view.shown > 0 and #view.shown < all).toBe(true)
    for _, e in ipairs(view.shown) do expect(e.slot).toBe("chest") end
    view.slots:GetTab("all"):GetScript("OnClick")(view.slots:GetTab("all"), "LeftButton")
    ctl.Advance(1)
    expect(#view.shown).toBe(all)
    env.C_Item.GetItemInfoInstant = instant
    ctl.Advance(1)
  end)

  it("has the upgrade switches only on a profession that makes gear", function()
    local Upgrades = ns.Services.Upgrades
    local resolve = Upgrades.Resolve
    Upgrades.Resolve = function() return "pawn" end
    local M = P.Missing
    expect({ M.UpgradesOn("TAILORING"), M.UpgradesOn("BLACKSMITHING"), M.UpgradesOn("COOKING"), M.UpgradesOn("FIRST_AID"),
      M.UpgradesOn("ALCHEMY"), M.UpgradesOn("ENCHANTING") }).toEqual({ true, true, false, false, false, false })
    local view = M:GetView("TAILORING")
    local function redraw() -- another tab and back: the tab draws again
      for _, tab in ipairs({ "vendor", "all" }) do
        view.tabs:GetTab(tab):GetScript("OnClick")(view.tabs:GetTab(tab), "LeftButton")
        ctl.Advance(1)
      end
    end
    redraw()
    expect(ctl.errors).toEqual({})
    expect({ view.sortPct:IsShown(), view.hidePct:IsShown(), view.only:IsShown() }).toEqual({ true, true, true })
    M.GEAR_PROFESSIONS.TAILORING = nil -- as on Cooking
    redraw()
    expect({ view.sortPct:IsShown(), view.hidePct:IsShown(), view.only:IsShown() }).toEqual({ false, false, true })
    M.GEAR_PROFESSIONS.TAILORING = true
    Upgrades.Resolve = function() return nil end -- no upgrade addon: none either
    redraw()
    expect({ view.sortPct:IsShown(), view.hidePct:IsShown() }).toEqual({ false, false })
    Upgrades.Resolve = resolve
    redraw()
  end)

  it("has an Upgrades tab beside Profit on a gear profession, without the profession window (user request 2026-11-28)", function()
    local Upgrades, Compat, Chars = ns.Services.Upgrades, ns.Compat, ns.Services.Characters
    local saved = { Upgrades.Resolve, Upgrades.Ask, Upgrades.ItemPercent, Compat.GetItemLink, Compat.GetItemEquipInfo,
      Chars.KnownSet }
    local page = P.ProfPage:GetPage("TAILORING")
    -- no upgrade addon: the tab says what it needs
    Upgrades.Resolve = function() return nil end
    page:SelectTab("upgrades")
    ctl.Advance(1)
    local view = page:GetTabFrame("upgrades")
    expect({ view:IsShown(), view.note:IsShown(), view.note.text:GetText(), view.onlyLevel:IsShown() })
      .toEqual({ true, true, "No upgrade source: install Pawn, ForeverGear, Forever Leveling BiS or OneForAll.", false })
    -- Pawn there; two known recipes make gear, one an upgrade of 12%
    local data = P.Module:RecipesFor(197)
    local known, items = {}, {}
    for _, r in ipairs(data) do
      if r.item and #items < 2 then known[r.spell] = true; items[#items + 1] = r end
    end
    Upgrades.Resolve = function() return "pawn" end
    Upgrades.Ask = function(_, _, link) return link == "item:" .. items[1].item end
    Upgrades.ItemPercent = function(_, id) return id == items[1].item and 12 or nil end
    Compat.GetItemLink = function(id) return "item:" .. id end
    Compat.GetItemEquipInfo = function() return { equipLoc = "INVTYPE_CHEST" } end
    Chars.KnownSet = function(_, line) return line == 197 and known or nil end
    view:Relayout()
    expect(ctl.errors).toEqual({})
    local row = view.rows[1]
    expect({ row:IsShown(), row.tipItem, view.summary:IsShown(), view.onlyLevel:IsShown() })
      .toEqual({ true, items[1].item, true, true })
    expect(row.value:GetText()).toContain("12")
    expect(view.summary:GetText()).toContain("Pawn")
    -- a known recipe's row queues one
    row:GetScript("OnClick")(row, "LeftButton")
    expect(P.Queue:Count(197)).toBe(1)
    P.Queue:Clear(197)
    Upgrades.Resolve, Upgrades.Ask, Upgrades.ItemPercent, Compat.GetItemLink, Compat.GetItemEquipInfo, Chars.KnownSet =
      saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
    page:SelectTab("path")
    ctl.Advance(1)
  end)

  it("asks the upgrade percentages again once a proficiency is learned (user question 2026-11-24: Plate Mail at 40)", function()
    local Upgrades = ns.Services.Upgrades
    local forget, forgot = Upgrades.Forget, 0
    Upgrades.Forget = function(self) forgot = forgot + 1 return forget(self) end
    ctl.Fire("LEARNED_SPELL_IN_SKILL_LINE", 750, 1)
    expect(forgot).toBe(1)
    ctl.Fire("PLAYER_LEVEL_UP", 40)
    expect(forgot).toBe(2)
    Upgrades.Forget = forget
  end)

  it("puts the switches under the subtitle when the window is narrow, the tabs under them", function()
    local view = P.Missing:GetView("TAILORING")
    for _, t in ipairs({ view.sortPct, view.hidePct, view.only }) do t:Show(); t:SetWidth(180); t:SetHeight(26) end
    view:SetWidth(900) -- room on one line
    P.Missing.LayoutHeader(view)
    local wide = view.headerHeight
    expect(select(2, view.only:GetPoint(1))).toBe(view) -- TOPRIGHT of the page
    view:SetWidth(420) -- the smallest window: no room beside the subtitle
    P.Missing.LayoutHeader(view)
    expect(view.headerHeight > wide).toBe(true)
    local point, rel, relPoint, x = view.sortPct:GetPoint(1)
    expect({ point, rel == view, relPoint, x }).toEqual({ "TOPLEFT", true, "TOPLEFT", 8 }) -- under the subtitle, left
    local _, _, _, onlyX = view.only:GetPoint(1)
    expect(onlyX).toBe(8) -- a new line: three of 180 do not fit in 420
    view:SetWidth(900)
    P.Missing.LayoutHeader(view)
  end)

  it("lays a page out once the window has stopped changing size", function()
    local f = env.CreateFrame("Frame")
    f:Show()
    local heavy, quick = 0, 0
    ns.UI.Widgets.OnResized(f, function() heavy = heavy + 1 end, function() quick = quick + 1 end)
    for _ = 1, 10 do f:GetScript("OnSizeChanged")(f); ctl.Advance(0.05) end -- dragging the corner
    expect({ quick, heavy }).toEqual({ 10, 0 })
    ctl.Advance(0.2)
    expect(heavy).toBe(1)
  end)

  it("remembers the vendor where the player stands and says so in the chat", function()
    local C = ns.Compat
    local offers, open = C.GetMerchantRecipeOffers, C.IsMerchantOpen
    C.GetMerchantRecipeOffers = function() return { { itemID = 700, name = "Pattern: Z", price = 0, costs = {}, subclass = 2 } } end
    C.IsMerchantOpen = function() return true end
    local before = #ctl.chat
    ctl.Fire("MERCHANT_SHOW")
    ctl.Advance(1)
    expect(P.RecipeVendors:Store()[700]).toEqual({ n = "Kaita Deepforge", m = 1453, x = 60, y = 70, price = 0, at = ns.Compat.GetServerTime(),
      name = "Pattern: Z", line = 197 })
    expect(ctl.chat[before + 1]).toContain("Remembered 1 recipes Kaita Deepforge sells")
    C.GetMerchantRecipeOffers, C.IsMerchantOpen = offers, open
  end)
end)

describe("Missing recipes: what the game says of an item", function()
  it("reads the skill a recipe asks for from its tooltip", function()
    env.C_TooltipInfo = { GetItemByID = function(id)
      return { lines = { { leftText = "Pattern: Moonweave Robe" }, { leftText = "Requires Tailoring (250)" } } }
    end }
    env.ITEM_MIN_SKILL = "Requires %s (%d)"
    expect(ns.Compat.GetItemRequiredSkill(900)).toBe(250)
    env.C_TooltipInfo = { GetItemByID = function() return { lines = { { leftText = "Linen Cloth" } } } end }
    expect(ns.Compat.GetItemRequiredSkill(2589)).toBeNil()
    env.C_TooltipInfo, env.ITEM_MIN_SKILL = nil, nil
  end)

  it("gives Fishing a Next rank tab", function()
    local found
    for _, t in ipairs(P.ProfPage.PartsFor("FISHING")) do if t.id == "missing" then found = t end end
    expect({ found.view, found.labelKey }).toEqual({ "missing", "PROFPAGE_TAB_RANK" })
  end)
end)

describe("Missing recipes: upgrade percentages", function()
  it("writes a gain green and a loss red, per language, and nothing for none", function()
    expect(P.Missing.PercentText(4.25)).toContain("+4.2%")
    expect(P.Missing.PercentText(-3)).toContain("-3%")
    expect(P.Missing.PercentText(0)).toBe("")
    expect(P.Missing.PercentText(nil)).toBe("")
    expect(P.Module.defaults.missing.hidePercent).toBe(false)
  end)
end)

describe("Missing recipes: what a plan seen at a vendor makes", function()
  it("finds the item by the plan's name among the profession's recipes, for its icon and upgrade", function()
    expect({ P.Missing.BareName("Plans: Crusader's Gloves"), P.Missing.BareName("Linen Bag") })
      .toEqual({ "Crusader's Gloves", "Linen Bag" })
    local C = ns.Compat
    local spellName = C.GetSpellName
    local row
    for _, r in ipairs(P.Module:RecipesFor(197)) do if r.item then row = r break end end
    C.GetSpellName = function(id) return "Spell" .. id end
    local store = P.RecipeVendors:Store()
    store[990001] = { n = "Quartermaster", m = 1453, x = 1, y = 2, line = 197, name = "Pattern: Spell" .. row.spell, skill = 1 }
    local found
    for _, e in ipairs((P.Missing:Entries("TAILORING"))) do if e.item == 990001 then found = e end end
    expect({ found ~= nil, found and found.recipe.product, found and P.Missing.ProductOf(found) }).toEqual({ true, row.item, row.item })
    store[990001] = nil
    C.GetSpellName = spellName
  end)
end)

describe("Missing recipes: sort by upgrade", function()
  it("puts the rank first, then the biggest upgrade, then the rest as they came; off by default", function()
    local list = { { id = 1 }, { id = 2 }, { id = 3, rank = {} }, { id = 4 }, { id = 5 } }
    local pct = { [1] = 19.8, [2] = nil, [4] = 96.9, [5] = -61.6 }
    local out = {}
    for i, e in ipairs(P.Missing.SortByUpgrade(list, function(e) return pct[e.id] end)) do out[i] = e.id end
    expect(out).toEqual({ 3, 4, 1, 5, 2 })
    expect(P.Module.defaults.missing.sortUpgrade).toBe(false)
  end)
end)
