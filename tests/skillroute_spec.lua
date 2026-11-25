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
  local NAMES = { [3275] = "Linen Bandage", [3276] = "Heavy Linen Bandage", [3277] = "Wool Bandage" }
  local ITEMS = { [2589] = { "Linen Cloth", 13 }, [2592] = { "Wool Cloth", 33 }, [1251] = { "Linen Bandage", 10 } }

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
          GetAllRecipeIDs = function() return { 3275 } end,
          GetRecipeInfo = function(id) return { learned = true, name = NAMES[id], recipeID = id, relativeDifficulty = 0 } end,
          GetRecipeSchematic = function() return { outputItemID = 1251, quantityMin = 1,
            reagentSlotSchematics = { { reagents = { { itemID = 2589 } }, quantityRequired = 1, reagentType = 1 } } } end,
          GetBaseProfessionInfo = function()
            return { skillLevel = s.skill, maxSkillLevel = s.max, professionID = 129, professionName = "First Aid" }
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
    click(frame.steps[1]) -- a route step known: Linen Bandage
    expect(t.s.opened).toEqual({ 3275, 3275 })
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

  it("never picks in the window's list itself: only the client's request (user report 2026-11-25, bank blocked)", function()
    local t = boot({ window = true })
    click(t.Guide:GetFrame().rows[1])
    t.ctl.Advance(1)
    expect(t.s.opened).toEqual({ 3275 })
    expect(t.s.picked).toBeNil()
  end)

  it("points a recipe not learned yet at its nearest trainer, not at the profession window (user report 2026-11-25)", function()
    local t = boot()
    local step = t.Guide:GetFrame().steps[2] -- Heavy Linen Bandage, from a trainer, not known
    expect(step.step.known).toBe(false)
    local trainer = t.Guide.TrainerOf(step.step.recipe)
    expect(trainer ~= nil and trainer.name ~= nil).toBe(true)
    expect(t.Guide.ClickOf(step.step.recipe, false)).toBe("trainer")
    local lines = t.Guide.StepLines(step.step)
    expect(lines[#lines][1]).toContain("show the way to the trainer (" .. trainer.name)
    local set
    t.ns.Services.Waypoints.Set = function(_, spawn, title) set = { spawn = spawn, title = title } end
    click(step)
    expect(#t.s.opened).toBe(0) -- the window is not asked
    expect(set ~= nil and set.title or "").toContain(trainer.name)
    expect(set.spawn.m).toBe(trainer.m)
    -- a recipe no trainer teaches, not known: no click, no line
    expect(t.Guide.ClickOf({ spell = 1, source = "item" }, false)).toBeNil()
    expect(t.Guide.OpenLine({ spell = 1, source = "item" }, false)).toBeNil()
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

  it("speaks Turkish", function()
    local t = boot()
    t.env.SlashCmdList.CRAFTBUDDY("lang tr")
    t.ctl.Advance(0.3)
    expect(t.Guide:GetFrame().routeTitle:GetText()).toContain("75 İÇİN YOL")
  end)
end)
