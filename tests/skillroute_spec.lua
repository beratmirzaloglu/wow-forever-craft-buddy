-- The skill-up route planner (P21-4b, docs/24-FEATURE-PROFESSIONS.md §Yol planı, ADR-053): the recipe colours
-- and odds, the cheapest route over synthetic recipes, the real Data/Recipes (First Aid), and the route section
-- of the guide beside a Mainline profession window.

local Logic, LoadRecipes
do
  local env = T.WoW.NewEnv()
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  Logic, LoadRecipes = ns.Modules.Professions.Logic, ns.Data.LoadRecipes
end

describe("Skill-up odds and colours", function()
  it("gives a point every craft while orange, then fewer to none at gray", function()
    expect(Logic.SkillChance(10, 30, 60)).toBe(1)
    expect(Logic.SkillChance(30, 30, 60)).toBe(1)
    expect(Logic.SkillChance(45, 30, 60)).toBeCloseTo(0.5, 1e-9)
    expect(Logic.SkillChance(60, 30, 60)).toBe(0)
    expect(Logic.SkillChance(70, 30, 60)).toBe(0)
  end)

  it("colours a recipe the way the client does: green from halfway to gray", function()
    expect(Logic.GreenAt(105, 155)).toBe(130)
    local colors = {}
    for i, skill in ipairs({ 100, 105, 129, 130, 154, 155 }) do colors[i] = Logic.RecipeColor(skill, 105, 155) end
    expect(colors).toEqual({ "optimal", "medium", "medium", "easy", "easy", "trivial" })
  end)

  it("decodes a data row", function()
    local r = Logic.DecodeRecipe({ 3276, 2581, 1, 40, 50, 100, 1, 100, 1, { 2589, 2 } })
    expect({ r.spell, r.item, r.learn, r.yellow, r.gray, r.source, r.price, r.recipeItem, r.reagents })
      .toEqual({ 3276, 2581, 40, 50, 100, "trainer", 100, nil, { { itemID = 2589, count = 2 } } })
    expect(Logic.DecodeRecipe({ 1, 0, 1, 0, 5, 9, 0, 0, 1, {} }).item).toBeNil()
    expect(Logic.DecodeRecipe({ 7935, 6453, 3, 130, 130, 200, 2, 6454, 1, {} }).recipeItem).toBe(6454)
  end)
end)

describe("Logic.RoutePlan", function()
  local function recipe(spell, learn, yellow, gray, source, price, reagent, count)
    return Logic.DecodeRecipe({ spell, spell + 1000, 1, learn, yellow, gray, source, price or 0, 1, { reagent, count or 1 } })
  end
  local prices = { [1] = 10, [2] = 30, [3] = 5 }
  local function priceOf(id) return prices[id] end

  it("takes the cheapest point at every skill and pays a trainer once", function()
    local cheap = recipe(10, 1, 20, 30, 3, 0, 1)        -- with the profession, orange to 20, gone at 30
    local next = recipe(20, 15, 35, 60, 1, 500, 2)      -- a trainer's, from 15
    local plan = Logic.RoutePlan({ recipes = { cheap, next }, from = 1, to = 50, priceOf = priceOf })
    local shape = {}
    for i, s in ipairs(plan.steps) do shape[i] = { s.recipe.spell, s.from, s.to, s.learnCost } end
    -- cheap until its odds fall below a third of next's price (10 / p > 30 at p < 1/3: skill 27)
    expect(shape).toEqual({ { 10, 1, 27, 0 }, { 20, 27, 50, 500 } })
    expect(plan.learnCost).toBe(500)
    expect(plan.gap).toBeNil()
    -- 19 orange crafts (1–19), then 20–26 at 1, 0.9 … 0.4: 10.96 more, 30 on average; enough for 9 in 10 players
    -- (mean + 1.28 sd, sd from the geometric draws of 0.9 … 0.4): 34
    expect({ plan.steps[1].average, plan.steps[1].crafts }).toEqual({ 30, 34 })
    expect(plan.reagents[1]).toBe(plan.steps[1].crafts)
    expect(plan.cost).toBe(plan.steps[1].cost + plan.steps[2].cost + 500)
  end)

  it("uses a recipe item's recipe only when it is known, and says where nothing covers", function()
    local drop = recipe(30, 1, 10, 40, 2, 7777, 3)       -- from a recipe item
    local unknown = recipe(40, 0, 10, 40, 0, 0, 3)       -- no source in the data
    local plan = Logic.RoutePlan({ recipes = { drop, unknown }, from = 5, to = 20, priceOf = priceOf })
    expect({ #plan.steps, plan.gap }).toEqual({ 0, 5 })
    plan = Logic.RoutePlan({ recipes = { drop, unknown }, from = 5, to = 20, priceOf = priceOf,
      known = function(r) return r.spell == 40 end })
    expect({ #plan.steps, plan.steps[1].recipe.spell, plan.steps[1].known, plan.learnCost }).toEqual({ 1, 40, true, 0 })
  end)

  it("leaves out recipes whose reagents have no price, and counts them", function()
    local priced = recipe(10, 1, 30, 60, 3, 0, 1)
    local unpriced = recipe(11, 1, 30, 60, 3, 0, 99)
    local plan = Logic.RoutePlan({ recipes = { unpriced, priced }, from = 1, to = 10, priceOf = priceOf })
    expect({ plan.unpriced, plan.steps[1].recipe.spell }).toEqual({ 1, 10 })
  end)

  it("ends at the rank's cap, and has no target at the cap", function()
    expect(Logic.RouteTarget(60, 75)).toBe(75)
    expect(Logic.RouteTarget(75, 75)).toBeNil()
    expect(Logic.RouteTarget(nil, 75)).toBeNil()
  end)
end)

describe("Data/Recipes", function()
  local data = LoadRecipes()

  local function line(id)
    local list = {}
    for i, row in ipairs(data.lines[id]) do list[i] = Logic.DecodeRecipe(row) end
    return list
  end

  it("holds the professions' recipes with the client's thresholds and where they are learned", function()
    expect(data.meta.recipes > 2000).toBe(true)
    local tube
    for _, r in ipairs(line(202)) do if r.spell == 3938 then tube = r end end
    expect({ tube.item, tube.learn, tube.yellow, tube.gray, tube.source }).toEqual({ 4371, 105, 105, 155, "trainer" })
  end)

  it("plans First Aid from 1 to 150 on bandages, the trainer's recipes learned on the way", function()
    local prices = { [2589] = 10, [2592] = 33 } -- Linen Cloth, Wool Cloth
    local plan = Logic.RoutePlan({ recipes = line(129), from = 1, to = 150, priceOf = function(id) return prices[id] end,
      known = function(r) return r.spell == 3275 end })
    local spells = {}
    for i, s in ipairs(plan.steps) do spells[i] = s.recipe.spell end
    expect(spells[1]).toBe(3275) -- Linen Bandage
    expect(spells).toContain(3276) -- Heavy Linen Bandage, trainer, 40
    expect(spells).toContain(3277) -- Wool Bandage, trainer, 80
    expect(plan.gap).toBeNil()
    expect(plan.steps[#plan.steps].to).toBe(150)
    expect(plan.learnCost >= 350).toBe(true)
  end)
end)

describe("Skill-up guide: the route", function()
  local NAMES = { [3275] = "Linen Bandage", [3276] = "Heavy Linen Bandage", [3277] = "Wool Bandage",
    [7147] = "Guardian Pants", [439114] = "Guardian Pants" }
  local ITEMS = { [2589] = { "Linen Cloth", 13 }, [2592] = { "Wool Cloth", 33 }, [1251] = { "Linen Bandage", 10 },
    [4234] = { "Heavy Leather", 60 }, [4305] = { "Bolt of Silk Cloth", 150 }, [2321] = { "Fine Thread", 25 } }

  local function boot(opts)
    opts = opts or {}
    local s = { skill = opts.skill or 1, max = opts.max or 75, opened = {} }
    local env, ctl, ns = T.WoW.Boot({
      globals = {
        UISpecialFrames = {},
        C_Spell = { GetSpellName = function(id) return NAMES[id] end, GetSpellTexture = function() return 136245 end },
        C_Item = {
          GetItemInfo = function(id)
            local i = ITEMS[id]
            if i then return i[1], "|Hitem:" .. id .. "|h", 1, 1, 1, "", "", 20, "", 134400, i[2] end
          end,
          GetItemInfoInstant = function(id) return id, "", "", "", 134400, 7, 0 end,
        },
        C_TradeSkillUI = {
          IsTradeSkillReady = function() return true end,
          GetAllRecipeIDs = function() return opts.ids or { 3275 } end,
          GetRecipeInfo = function(id) return { learned = true, name = NAMES[id], recipeID = id, relativeDifficulty = 0 } end,
          GetRecipeSchematic = function(id) return { outputItemID = opts.items and opts.items[id] or 1251, quantityMin = 1,
            reagentSlotSchematics = { { reagents = { { itemID = 2589 } }, quantityRequired = 1, reagentType = 1 } } } end,
          GetBaseProfessionInfo = function()
            return { skillLevel = s.skill, maxSkillLevel = s.max, professionID = opts.line or 129,
              professionName = opts.lineName or "First Aid" }
          end,
          -- the client's request to show a recipe in the profession window (V137)
          OpenRecipe = (not opts.noOpen) and function(id) s.opened[#s.opened + 1] = id end or nil,
        },
        -- Forever's profession window: what it has picked, and its list's own pick (the fallback)
        ProfessionsFrame = opts.window and { CraftingPage = {
          SchematicForm = { GetRecipeInfo = function() return s.selected and { recipeID = s.selected } or nil end },
          RecipeList = { SelectRecipe = function(_, info) s.picked = info.recipeID end },
        } } or nil,
      },
      savedVariables = { CraftBuddyDB = { modules = { Professions = { guide = { enabled = true, route = opts.route },
        sessions = { price = "vendor" } } } } },
    })
    ctl.Fire("TRADE_SKILL_SHOW")
    ctl.Advance(0.3)
    return { env = env, ctl = ctl, ns = ns, s = s, Guide = ns.Modules.Professions.Guide }
  end

  it("lists the way to the cap under the cheapest skill-ups", function()
    local t = boot()
    local frame = t.Guide:GetFrame()
    expect(frame:IsShown()).toBe(true)
    local route = t.Guide:GetRoute()
    expect(route.steps[1].recipe.spell).toBe(3275)
    expect(route.steps[#route.steps].to).toBe(75)
    expect(frame.routeTitle:GetText()).toContain("ROUTE TO 75")
    -- the coin icon stays an icon in the upper-case title (its closing |t is not upper-cased)
    expect(frame.routeTitle:GetText():find("|TINTERFACE", 1, true)).toBeNil()
    expect(frame.routeTitle:GetText()).toContain("|t")
    expect(frame.steps[1].name:GetText()).toBe("Linen Bandage")
    expect(frame.steps[1].range:GetText()).toContain("1–")
    local tip = t.Guide.StepLines(route.steps[2])
    expect(tip[1][1]).toBe("Heavy Linen Bandage")
    local text = {}
    for _, l in ipairs(tip) do text[#text + 1] = l[1] or "" end
    text = table.concat(text, "\n")
    expect(text).toContain("Learn it at a trainer")
    expect(text).toContain("× Linen Cloth")
  end)

  it("on First Aid has Only bandages, for the list, the counts and the route (user request 2026-12-21)", function()
    local t = boot({ skill = 85, max = 150, ids = { 3275, 3277, 7934 }, items = { [3275] = 1251, [3277] = 3530, [7934] = 6452 } })
    local frame, Guide = t.Guide:GetFrame(), t.Guide
    local function listed()
      local out = {}
      for _, e in ipairs(Guide:GetPlan()) do out[e.recipe.spell] = true end
      return { wool = out[3277] == true, antidote = out[7934] == true }
    end
    local function antidotes()
      local n = 0
      for _, s in ipairs(Guide:GetRoute().steps) do if s.recipe.spell == 7934 then n = n + 1 end end
      return n
    end
    expect({ frame.bandages:IsShown(), frame.bandages:GetChecked() }).toEqual({ true, false })
    expect(listed()).toEqual({ wool = true, antidote = true })
    expect(antidotes() > 0).toBe(true)
    frame.bandages:SetChecked(true)
    t.ctl.Advance(0.5)
    expect(listed()).toEqual({ wool = true, antidote = false })
    expect({ antidotes(), Guide:GetRoute().bandages }).toEqual({ 0, true })
    expect(t.ns.Modules.Professions.Module.db.craft.bandagesOnly).toBe(true) -- the page's Path has the same switch
    -- where no bandage goes on, the note says who sells the manual
    expect(Guide.RouteNote({ gap = 210, bandages = true }, 0)).toContain("manual")
    expect(Guide.RouteNote({ gap = 210 }, 0)).toContain("From 210")
  end)

  it("has no Only bandages switch on another profession", function()
    local t = boot({ line = 197, lineName = "Tailoring" })
    expect(t.Guide:GetFrame().bandages:IsShown()).toBe(false)
  end)

  it("knows a recipe by the client's ID, and by its name only when the data has no row of that ID", function()
    local known = boot().Guide.KnownSet
    -- two recipes of one name (user report 2026-12-18): Guardian Pants and Season of Discovery's
    local pants, sod = { spell = 7147, item = 5962 }, { spell = 439114, item = 217267 }
    local data = { pants, sod }
    local function both(window)
      local k = known(window, data)
      return { k(pants), k(sod) }
    end
    expect(both({ { spell = 7147, name = "Guardian Pants", item = 5962 } })).toEqual({ true, false })
    expect(both({ { name = "Guardian Pants", item = 5962 } })).toEqual({ true, false }) -- the old API: name and product
    expect(both({ { spell = 70001, name = "Guardian Pants", item = 5962 } })).toEqual({ true, false }) -- not the data's ID
    expect(both({ { name = "Guardian Pants" } })).toEqual({ true, true }) -- no product to tell them apart
    expect(both({ { spell = 3275, name = "Linen Bandage" } })).toEqual({ false, false })
  end)

  it("does not route over a same-named recipe the character does not know (user report 2026-12-18)", function()
    -- Leatherworking 176: the known Guardian Pants (7147) is gray from 175; Season of Discovery's (439114) is orange
    -- to 180 and was taken as known by its name, so the route said "Guardian Pants 176–185" for no points
    local t = boot({ line = 165, lineName = "Leatherworking", skill = 176, max = 225, ids = { 7147 } })
    local data = t.ns.Modules.Professions.Module:RecipesFor(165)
    local pants = {}
    for _, r in ipairs(data) do
      if r.spell == 7147 or r.spell == 439114 then pants[#pants + 1] = r end
    end
    local plan = Logic.RoutePlan({ recipes = pants, from = 176, to = 225, priceOf = function() return 10 end,
      known = t.Guide.KnownSet(t.ns.Compat.GetTradeSkillRecipes(), data) })
    expect({ #pants, #plan.steps }).toEqual({ 2, 0 })
  end)

  it("says so at the rank's cap, and keeps the route away when switched off", function()
    local t = boot({ skill = 75, max = 75 })
    expect(t.Guide:GetRoute().atCap).toBe(true)
    expect(t.Guide:GetFrame().routeNote:GetText()).toContain("learn the next rank")
    t.ns.DB:Set("modules.Professions.guide.route", false)
    t.ctl.Fire("TRADE_SKILL_LIST_UPDATE")
    t.ctl.Advance(0.3)
    expect(t.Guide:GetRoute()).toBeNil()
    expect(t.Guide:GetFrame().routeTitle:IsShown()).toBe(false)
  end)

  -- A click on a row, as the client sends it: the mouse goes down and up (a drag starts in between).
  local function click(row, button, drag)
    row:GetScript("OnMouseDown")(row, button or "LeftButton")
    if drag then
      row:GetScript("OnDragStart")(row)
      row:GetScript("OnDragStop")(row)
    end
    row:GetScript("OnMouseUp")(row, button or "LeftButton")
  end

  it("shows a row's recipe in the profession window on a click, and not after a drag (P37)", function()
    local t = boot()
    local frame = t.Guide:GetFrame()
    click(frame.rows[1]) -- the cheapest skill-up: Linen Bandage
    click(frame.steps[2]) -- a route step: Heavy Linen Bandage, from a trainer
    expect(t.s.opened).toEqual({ 3275, 3276 })
    click(frame.rows[1], "LeftButton", true) -- dragged the guide: nothing opens
    click(frame.rows[1], "RightButton")
    expect(#t.s.opened).toBe(2)
    frame.rows[1]:GetScript("OnEnter")(frame.rows[1])
    expect(frame.rows[1].hover.craftbuddyToken).toBe("bg.hover")
    frame.rows[1]:GetScript("OnLeave")(frame.rows[1])
    expect(frame.rows[1].hover:IsShown()).toBe(false)
    local lines = t.Guide.EntryLines(frame.rows[1].entry)
    expect(lines[#lines]).toEqual({ "Click: show it in the profession window", "text.muted" })
    lines = t.Guide.StepLines(t.Guide:GetRoute().steps[1])
    expect(lines[#lines][1]).toBe("Click: show it in the profession window")
  end)

  it("picks the recipe in the window's list when the client's request did not", function()
    local t = boot({ window = true })
    click(t.Guide:GetFrame().rows[1])
    expect(t.s.picked).toBeNil()
    t.ctl.Advance(0.3)
    expect(t.s.picked).toBe(3275)
    t.s.picked, t.s.selected = nil, 3275
    click(t.Guide:GetFrame().rows[1]) -- picked this time: the list is left alone
    t.ctl.Advance(0.3)
    expect(t.s.picked).toBeNil()
  end)

  it("asks for the client's own recipe ID: the data's, else the window's one of that name or product", function()
    local t = boot()
    local live = { { spell = 70001, name = "Linen Bandage", item = 1251 }, { spell = 70002, name = "Other", item = 2581 } }
    expect(t.Guide.ClientRecipeID({ spell = 70002 }, live)).toBe(70002)
    expect(t.Guide.ClientRecipeID({ spell = 3275, name = "Linen Bandage" }, live)).toBe(70001)
    expect(t.Guide.ClientRecipeID({ spell = 9999, name = "Nope", item = 2581 }, live)).toBe(70002)
    expect(t.Guide.ClientRecipeID({ spell = 9999, name = "Nope" }, live)).toBe(9999)
  end)

  it("stays a plain row on a client that cannot show a recipe", function()
    local t = boot({ noOpen = true })
    local frame = t.Guide:GetFrame()
    click(frame.rows[1])
    frame.rows[1]:GetScript("OnEnter")(frame.rows[1])
    local lines = t.Guide.EntryLines(frame.rows[1].entry)
    expect({ #t.s.opened, frame.rows[1].hover:IsShown(), lines[#lines][1] == "Click: show it in the profession window" })
      .toEqual({ 0, false, false })
    frame.rows[1]:GetScript("OnLeave")(frame.rows[1])
  end)

  it("makes room for the whole Enchant hint under Do (user report 2026-11-28: it ran past the panel)", function()
    local t = boot({ line = 333, lineName = "Enchanting" })
    local frame = t.Guide:GetFrame()
    local hint = frame.enchantHint
    expect(hint:IsShown()).toBe(true)
    local _, _, _, _, y = hint:GetPoint(1)
    local height = t.ns.UI.Widgets.TextHeight(hint)
    expect(height > 12).toBe(true) -- wrapped to the panel's width, not measured as one line
    expect(-y + height <= frame:GetHeight()).toBe(true)
    expect(frame.enchant ~= nil).toBe(true) -- the press button sits above it
  end)

  it("hushes the game's sound effects for a moment while the Enchant button presses (user report 2026-11-28)", function()
    local t = boot({ line = 333, lineName = "Enchanting" })
    local Compat, cvars = t.ns.Compat, { Sound_EnableSFX = "1" }
    t.env.C_CVar = { GetCVar = function(n) return cvars[n] end,
      SetCVar = function(n, v) cvars[n] = tostring(v); t.ctl.Fire("CVAR_UPDATE", n, tostring(v)); return true end }
    local saved = { Compat.GetCreateButtonState, Compat.EnchantTargetEmpty, Compat.FindPopup, Compat.FreePopup }
    Compat.GetCreateButtonState = function() return "ready" end
    Compat.EnchantTargetEmpty = function() return false end
    Compat.FindPopup = function() return nil end
    Compat.FreePopup = function() return 1 end
    local b = t.Guide:GetFrame().enchant
    b:GetScript("PreClick")(b, "LeftButton", false)
    expect(cvars.Sound_EnableSFX).toBe("0")
    t.ctl.Advance(0.3)
    b:GetScript("PreClick")(b, "LeftButton", false) -- a second press keeps it quiet a moment longer
    t.ctl.Advance(0.4)
    expect(cvars.Sound_EnableSFX).toBe("0")
    t.ctl.Advance(0.5)
    expect(cvars.Sound_EnableSFX).toBe("1")
    -- switched off: a press leaves the sound alone
    t.ns.DB:Set(t.ns.Modules.Professions.Module.PATH .. "guide.enchantQuiet", false)
    b:GetScript("PreClick")(b, "LeftButton", false)
    expect(cvars.Sound_EnableSFX).toBe("1")
    Compat.GetCreateButtonState, Compat.EnchantTargetEmpty, Compat.FindPopup, Compat.FreePopup =
      saved[1], saved[2], saved[3], saved[4]
  end)

  it("speaks Turkish", function()
    local t = boot()
    t.env.SlashCmdList.CRAFTBUDDY("lang tr")
    t.ctl.Advance(0.3)
    expect(t.Guide:GetFrame().routeTitle:GetText()).toContain("75 İÇİN YOL")
  end)
end)
