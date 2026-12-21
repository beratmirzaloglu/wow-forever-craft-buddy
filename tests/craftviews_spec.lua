-- The crafting tabs (C3-1 … C3-4): the whole way to 300 rank by rank (Logic.FullPath), the shopping list, recipes by
-- profit, and the views on a Tailoring page: the step you are on, the time line, the queue, Shopping and Profit.

local bags = { [2589] = 10 }
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  GetProfessions = function() return 1 end,
  GetProfessionInfo = function() return "Tailoring", nil, 1, 75, 0, 0, 197 end,
  GetItemCount = function(id) return bags[id] or 0 end,
  GetItemInfo = function(id) return "Item" .. id, nil, 1, 5, 1, nil, nil, 20, nil, 134400, 3 end,
} })
local Logic, P = ns.Modules.Professions.Logic, ns.Modules.Professions

local function recipe(spell, learn, yellow, gray, reagent, count, item)
  return { spell = spell, learn = learn, yellow = yellow, gray = gray, source = "trainer", price = 10, ups = 1,
    item = item or spell + 1000, made = 1, reagents = { { itemID = reagent, count = count } } }
end

describe("Logic.FullPath", function()
  local recipes = {
    recipe(1, 1, 30, 60, 100, 1), recipe(2, 50, 80, 110, 101, 2), recipe(3, 100, 160, 200, 102, 1),
    recipe(4, 150, 210, 240, 103, 1), recipe(5, 200, 260, 300, 104, 1), recipe(6, 250, 300, 320, 105, 1),
  }
  local priceOf = function() return 10 end

  it("goes rank by rank with a trainer step at each cap", function()
    local path = Logic.FullPath({ recipes = recipes, from = 1, max = 75, to = 300, priceOf = priceOf, sellOf = function() return 2 end })
    local kinds = {}
    for i, s in ipairs(path.steps) do kinds[i] = s.kind == "learn" and ("learn" .. s.at) or ("make" .. s.recipe.spell) end
    expect(kinds[1]).toBe("make1")
    expect(kinds).toContain("learn75")
    expect(kinds).toContain("learn150")
    expect(kinds).toContain("learn225")
    expect({ path.gap, path.sell > 0, path.net == path.cost - path.sell }).toEqual({ nil, true, true })
  end)

  it("starts with the trainer at a cap, and stops at a gap", function()
    local path = Logic.FullPath({ recipes = recipes, from = 75, max = 75, to = 300, priceOf = priceOf })
    expect({ path.steps[1].kind, path.steps[1].rankKey }).toEqual({ "learn", "RANK_JOURNEYMAN" })
    local short = Logic.FullPath({ recipes = { recipes[1] }, from = 1, max = 75, to = 300, priceOf = priceOf })
    expect(short.gap).toBe(60)
  end)

  it("splits the way at each rank cap, each part from the skill now (user request 2026-12-18)", function()
    local path = Logic.FullPath({ recipes = recipes, from = 120, max = 150, to = 300, priceOf = priceOf, sellOf = function() return 2 end })
    local parts = Logic.PathMilestones(path)
    local marks = {}
    for i, m in ipairs(parts) do marks[i] = m.to end
    expect(marks).toEqual({ 150, 225, 300 })
    -- each part has the one before it; the last is the whole way
    expect(parts[1].cost < parts[2].cost and parts[2].cost < parts[3].cost).toBe(true)
    expect({ parts[3].steps, parts[3].cost, parts[3].sell }).toEqual({ #path.steps, path.cost, path.sell })
    -- the part to 150 ends at 150: its makes, not the trainer's Expert at 150
    local makes, cost = 0, 0
    for _, s in ipairs(path.steps) do
      if s.kind == "make" and s.to <= 150 then makes, cost = makes + 1, cost + s.cost + s.learnCost end
    end
    expect({ parts[1].steps, parts[1].cost }).toEqual({ makes, cost })
    -- a gap ends the way there; past the last cap there is one part
    local short = Logic.PathMilestones(Logic.FullPath({ recipes = { recipes[1] }, from = 1, max = 75, to = 300, priceOf = priceOf }))
    expect({ #short, short[1].to }).toEqual({ 1, 60 })
    local late = Logic.PathMilestones(Logic.FullPath({ recipes = recipes, from = 260, max = 300, to = 300, priceOf = priceOf }))
    expect({ #late, late[1].to }).toEqual({ 1, 300 })
  end)

  it("says Cooking's Expert comes from a book and Artisan from a quest, not a trainer", function()
    local ranks = { [225] = { max = 225, item = 16072, name = "Expert Cookbook" }, [300] = { max = 300, q = { 6610 } } }
    local path = Logic.FullPath({ recipes = recipes, from = 150, max = 150, to = 300, priceOf = priceOf,
      rankOf = function(cap) return ranks[cap] end })
    local learn = {}
    for _, s in ipairs(path.steps) do if s.kind == "learn" then learn[#learn + 1] = { s.at, s.book, s.quest } end end
    expect(learn).toEqual({ { 150, "Expert Cookbook" }, { 225, nil, true } })
    expect((P.CraftViews.LearnText(path.steps[1]))).toBe("Learn Expert from Expert Cookbook")
    expect(P.CraftViews.RankOf(185, 225).item).toBe(16072)
    local tailoring = P.CraftViews.RankOf(197, 225) -- Tailoring: only some trainers (Data/Recipes/RankTrainers.lua)
    expect({ tailoring.item, #tailoring.t > 0, tailoring.level }).toEqual({ nil, true, 20 })
  end)

  it("lists what is missing first, then by how much is needed", function()
    local list = Logic.ShoppingList({ [1] = 10, [2] = 5, [3] = 20 }, function(id) return ({ [1] = 10, [2] = 1 })[id] or 0 end)
    expect({ list[1].itemID, list[1].missing, list[2].itemID, list[2].missing, list[3].itemID, list[3].have })
      .toEqual({ 3, 20, 2, 4, 1, 10 })
  end)

  it("orders known recipes by profit, unpriced last", function()
    local rows = Logic.ProfitList({ recipe(1, 1, 10, 20, 100, 2, 501), recipe(2, 1, 10, 20, 101, 1, 502), recipe(3, 1, 10, 20, 102, 1, 503) },
      function(id) if id ~= 102 then return 10 end end, function(id) return ({ [501] = 50, [502] = 5, [503] = 99 })[id] end)
    expect({ rows[1].recipe.spell, rows[1].profit, rows[2].recipe.spell, rows[2].profit, rows[3].unknown }).toEqual({ 1, 30, 2, -5, true })
  end)
end)

describe("Tailoring page tabs", function()
  local MF, ProfPage = ns.UI.MainFrame, P.ProfPage

  it("shows the guide: the summary, a note to open the window, and the step you are on", function()
    MF:Open("Prof:TAILORING")
    ctl.Advance(1)
    local page = ProfPage:GetPage("TAILORING")
    local view = page:GetTabFrame("guide")
    expect({ page:GetTab(), page:GetPart(), view:IsShown() }).toEqual({ "path", "guide", true })
    expect(view.summary:GetText()).toContain("1-" .. (view.data.path.gap or 300)) -- a gap ends the way there
    -- a line per rank cap, each from the skill now (user request 2026-12-18)
    local lines = {}
    for l in view.summary:GetText():gmatch("[^\n]+") do lines[#lines + 1] = l:match("^(%d+%-%d+)") end
    local marks = {}
    for i, m in ipairs(Logic.PathMilestones(view.data.path)) do marks[i] = "1-" .. m.to end
    expect(lines).toEqual(marks)
    expect(#lines > 1).toBe(true)
    expect(view.note.text:GetText()).toContain("Open your Tailoring window once")
    expect({ view.hero:IsShown(), view.hero.overline:GetText():match("^NOW") ~= nil }).toEqual({ true, true })
    expect(view.hero.queue:IsShown()).toBe(true)
    -- the step's money is what it costs to buy (reagents and the trainer), not less what the products sell for
    local step = view.hero.step
    expect(view.hero.cost:GetText()).toBe(ns.Compat.CoinText(step.cost + (step.learnCost or 0)))
    expect(view.summary:GetText()).toContain("to buy")
  end)

  it("queues the step's crafts, and the Queue tab lists them", function()
    local page = ProfPage:GetPage("TAILORING")
    local view = page:GetTabFrame("guide")
    local step = view.hero.step
    view.hero.queue:GetScript("OnClick")(view.hero.queue, "LeftButton")
    expect({ P.Queue:Count(197), P.Queue:Next(197).spell, P.Queue:Next(197).count }).toEqual({ 1, step.recipe.spell, step.crafts })
    page:SelectTab("queue")
    ctl.Advance(1)
    local q = page:GetTabFrame("queue")
    expect({ q.empty:IsShown(), q.rows[1]:IsShown(), q.craft:IsEnabled() }).toEqual({ false, true, false }) -- no trade window open
    expect(q.note.text:GetText()).toContain("Open your Tailoring window to craft.")
    q.rows[1]:GetScript("OnClick")(q.rows[1], "LeftButton") -- the row itself is dragged, a click does not remove it
    ctl.Advance(1)
    expect(P.Queue:Count(197)).toBe(1)
    q.rows[1].remove:GetScript("OnClick")(q.rows[1].remove, "LeftButton") -- ✕ does
    ctl.Advance(1)
    expect({ P.Queue:Count(197), q.empty:IsShown() }).toEqual({ 0, true })
  end)

  it("queues a later step from its own button, not from the row, and sums the queue's reagents", function()
    local page = ProfPage:GetPage("TAILORING")
    page:SelectTab("guide")
    ctl.Advance(1)
    local view = page:GetTabFrame("guide")
    local row
    for _, r in ipairs(view.rows) do
      if r:IsShown() and r.action and r.action:IsShown() then row = r break end
    end
    expect(row).toBeTruthy()
    expect(row.action.label:GetText()).toContain("Queue")
    row:GetScript("OnClick")(row, "LeftButton") -- the row itself does nothing
    ctl.Advance(1)
    expect(P.Queue:Count(197)).toBe(0)
    row.action:GetScript("OnClick")(row.action, "LeftButton")
    ctl.Advance(1)
    expect(P.Queue:Count(197)).toBe(1)
    expect(row.caption:GetText()).toContain("in the queue")
    expect({ row.action.label:GetText(), row.action:IsEnabled() }).toEqual({ "In the queue", false }) -- not twice
    page:SelectTab("queue")
    ctl.Advance(1)
    local q = page:GetTabFrame("queue")
    expect({ q.reagents:IsShown(), #q.list > 0, q.send:IsShown() }).toEqual({ true, true, false }) -- no Auctionator
    expect(q.reagents:GetText()).toContain("reagents for the queue")
    local shown = 0
    for _, r in ipairs(q.rows) do if r:IsShown() then shown = shown + 1 end end
    expect(shown).toBe(1 + #q.list) -- the queued craft, then each reagent
    P.Queue:Clear(197)
    ctl.Advance(1)
    expect({ q.reagents:IsShown(), q.empty:IsShown() }).toEqual({ false, true })
    page:SelectTab("guide")
    ctl.Advance(1)
    expect({ row.action.label:GetText():match("^Queue") ~= nil, row.action:IsEnabled() }).toEqual({ true, true })
  end)

  it("counts a queued craft down once a cast, by name when the cast reports another ID", function()
    env.C_TradeSkillUI = { CraftRecipe = function() end }
    env.C_Spell = { GetSpellName = function(id) return (id == 9001 or id == 5001) and "Bolt" or nil end }
    P.Queue:Add(5001, 3, 197, "Bolt")
    P.Queue:CraftNext(197)
    P.Queue:CraftNext(197) -- a second click: still one count a cast
    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 5001)
    expect(P.Queue:Queued(5001)).toBe(2)
    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 9001)
    expect(P.Queue:Queued(5001)).toBe(1)
    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 7777) -- something else
    expect(P.Queue:Queued(5001)).toBe(1)
    P.Queue:Clear(197)
    env.C_TradeSkillUI, env.C_Spell = nil, nil
  end)

  it("puts a row in another place by drag and drop, the other lines' rows staying where they are", function()
    P.Queue:Clear()
    P.Queue:Add(11, 1, 197, "A")
    P.Queue:Add(91, 1, 186, "Smelt")
    P.Queue:Add(12, 2, 197, "B")
    P.Queue:Add(13, 3, 197, "C")
    local page = ProfPage:GetPage("TAILORING")
    page:SelectTab("queue")
    ctl.Advance(1)
    local q = page:GetTabFrame("queue")
    local plain = q.groups.plain
    expect({ #plain, #q.groups.smelt, plain[1].title:GetText(), plain[3].title:GetText() }).toEqual({ 3, 1, "A", "C" })
    -- held under the last row: the accent line goes there; dropped: A is crafted last
    q.CursorY = function() return plain[3].top + 40 end
    plain[1]:GetScript("OnDragStart")(plain[1])
    expect(plain[1]:GetAlpha() < 1).toBe(true)
    P.Queue:Add(14, 1, 197, "D") -- a change while dragging waits for the drop
    ctl.Advance(1)
    expect(q.groups.plain[1]).toBe(plain[1])
    q:GetScript("OnUpdate")(q, 0.02)
    expect(q.dropLine:IsShown()).toBe(true)
    plain[1]:GetScript("OnDragStop")(plain[1])
    ctl.Advance(1)
    local order = {}
    for _, it in ipairs(P.Queue:List()) do order[#order + 1] = it.entry.spell end
    expect(order).toEqual({ 12, 91, 13, 11, 14 }) -- the smelting kept its slot
    expect({ q.dropLine:IsShown(), q:GetScript("OnUpdate") }).toEqual({ false, nil })
    expect(q.groups.plain[1].title:GetText()).toBe("B")
    expect(P.Queue:Next(197).spell).toBe(12) -- Craft next follows the order
    -- dropped where it was: nothing moves
    q.CursorY = function() return q.groups.plain[1].top + 5 end
    q.groups.plain[1]:GetScript("OnDragStart")(q.groups.plain[1])
    q.groups.plain[1]:GetScript("OnDragStop")(q.groups.plain[1])
    expect(P.Queue:Next(197).spell).toBe(12)
    P.Queue:Clear()
    ctl.Advance(1)
  end)

  it("takes a typed count from a queue row's box, ESC and nonsense bring the count back", function() -- UI.NumberBox
    P.Queue:Clear()
    P.Queue:Add(21, 7, 197, "Ribs")
    local page = ProfPage:GetPage("TAILORING")
    page:SelectTab("queue")
    ctl.Advance(1)
    local q = page:GetTabFrame("queue")
    local edit = q.groups.plain[1].count.edit
    expect(edit:GetText()).toBe("7")
    edit:SetText("44")
    edit:GetScript("OnEnterPressed")(edit)
    edit:GetScript("OnEditFocusLost")(edit)
    ctl.Advance(1)
    expect({ P.Queue:Queued(21), q.groups.plain[1].count.edit:GetText() }).toEqual({ 44, "44" })
    edit:SetText("abc")
    edit:GetScript("OnEditFocusLost")(edit)
    expect({ P.Queue:Queued(21), edit:GetText() }).toEqual({ 44, "44" })
    edit:SetText("3")
    edit:GetScript("OnEscapePressed")(edit)
    edit:GetScript("OnEditFocusLost")(edit)
    expect({ P.Queue:Queued(21), edit:GetText() }).toEqual({ 44, "44" })
    P.Queue:Clear()
    ctl.Advance(1)
  end)

  it("on Enchanting picks the queued recipe in the profession window, and the Enchant press counts it down", function()
    local cast, opened = 0, {}
    env.C_TradeSkillUI = { CraftRecipe = function() cast = cast + 1 end,
      OpenRecipe = function(id) opened[#opened + 1] = id end }
    P.Queue:Clear()
    P.Queue:Add(7418, 3, 333, "Enchant Bracer - Minor Health")
    expect(P.Queue:CraftNext(333)).toBe(true)
    expect({ cast, opened[1] }).toEqual({ 0, 7418 }) -- picked, not cast (an enchant needs a target)
    expect(P.Queue:IsCrafting(7418)).toBe(false) -- no Stop: the Enchant press makes it
    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 7418)
    expect(P.Queue:Queued(7418)).toBe(2)
    expect({ P.Queue.Picks(333), P.Queue.Picks(197) }).toEqual({ true, false })
    P.Queue:Clear()
    env.C_TradeSkillUI = nil
  end)

  it("turns a Craft button into Stop while its recipe is made, until the count is done or it stops", function()
    local repeating, stopped = false, 0
    env.C_TradeSkillUI = { CraftRecipe = function() repeating = true end,
      IsRecipeRepeating = function() return repeating end,
      StopRecipeRepeat = function() stopped = stopped + 1; repeating = false end }
    P.Queue:Clear()
    expect(P.Queue:IsCrafting()).toBe(false)
    expect(P.Queue:Craft(31, 2)).toBe(true)
    expect({ P.Queue:IsCrafting(31), P.Queue:IsCrafting(32), P.Queue:IsCrafting() }).toEqual({ true, false, true })
    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 31)
    expect(P.Queue:IsCrafting(31)).toBe(true)
    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 31)
    expect(P.Queue:IsCrafting(31)).toBe(false) -- both made
    P.Queue:Craft(31, 5)
    ctl.Fire("UNIT_SPELLCAST_FAILED", "player", "guid", 777) -- another spell's failure is not ours
    expect(P.Queue:IsCrafting(31)).toBe(true)
    expect(P.Queue:Stop()).toBe(true)
    expect({ stopped, P.Queue:IsCrafting(31) }).toEqual({ 1, false })
    P.Queue:Craft(31, 5)
    ctl.Fire("UNIT_SPELLCAST_INTERRUPTED", "player", "guid", 31) -- moved
    expect(P.Queue:IsCrafting(31)).toBe(false)
    -- the Queue tab's button says Stop while its next row is made
    P.Queue:Add(31, 5, 197, "Bolt")
    P.Queue:Craft(31, 5)
    local page = ProfPage:GetPage("TAILORING")
    page:SelectTab("queue")
    ctl.Advance(1)
    local q = page:GetTabFrame("queue")
    expect({ q.craft.label:GetText(), q.craft:IsEnabled() }).toEqual({ "Stop", true })
    q.craft:GetScript("OnClick")(q.craft, "LeftButton")
    ctl.Advance(1)
    expect({ stopped, q.craft.label:GetText():match("^Craft") ~= nil }).toEqual({ 2, true })
    P.Queue:Clear()
    ctl.Advance(1)
    env.C_TradeSkillUI = nil
  end)

  it("shows the recipe's tooltip on the step card and the rows, the game's item tooltip under it", function()
    local page = ProfPage:GetPage("TAILORING")
    page:SelectTab("guide")
    ctl.Advance(1)
    local view = page:GetTabFrame("guide")
    local hero = view.hero
    expect(hero.tip[1][1]).toContain("Item")
    expect(hero.tipItem).toBe(hero.step.recipe.item)
    expect(hero.open).toBe(nil) -- "Show in the trade window" is gone (the Craft button does the work)
    local row
    for _, r in ipairs(view.rows) do
      if r:IsShown() and r.tip then row = r break end
    end
    expect(row).toBeTruthy()
    expect(row.tip(row)[1][1]).toContain("Item")
  end)

  it("counts every reagent of the way in Shopping, and lists Profit", function()
    local page = ProfPage:GetPage("TAILORING")
    page:SelectTab("shopping")
    ctl.Advance(1)
    local shop = page:GetTabFrame("shopping")
    expect({ #shop.list > 0, shop.rows[1]:IsShown(), shop.send:IsShown() }).toEqual({ true, true, false }) -- no Auctionator
    page:SelectTab("profit")
    ctl.Advance(1)
    local profit = page:GetTabFrame("profit")
    expect(profit.note.text:GetText()).toContain("Open your Tailoring window once")
  end)

  it("follows the hand-picked recipes only in Recommended", function()
    local function recommended()
      local n = 0
      for _, st in ipairs(P.CraftViews.Compute("TAILORING").path.steps) do
        if st.recommended then n = n + 1 end
      end
      return n
    end
    expect(recommended()).toBe(0) -- Cheapest
    ns.DB:Set(P.Module.PATH .. "craft.mode", "recommended")
    expect(recommended() > 0).toBe(true)
    ns.DB:Set(P.Module.PATH .. "craft.mode", "cheapest")
  end)

  it("writes the tabs in Turkish", function()
    ns.Locale:Set("trTR")
    local page = ProfPage:GetPage("TAILORING")
    page:SelectTab("guide")
    ctl.Advance(1)
    expect(page:GetTabFrame("guide").mode.segments[3].label:GetText()).toBe("Kendim toplarım")
    ns.Locale:Set("enUS")
    expect(ctl.errors).toEqual({})
  end)
end)

describe("Skill-up route: the cost", function()
  local function r(spell, price, yellow, gray, reagent, opts)
    local t = { spell = spell, learn = 1, yellow = yellow, gray = gray, source = "trainer", price = price, ups = 1,
      item = spell + 1000, made = 1, reagents = { { itemID = reagent, count = 1 } } }
    for k, v in pairs(opts or {}) do t[k] = v end
    return t
  end

  it("buys a trainer recipe once, though the way goes on past a rank's cap", function()
    local only = r(1, 500, 160, 200, 100)
    local path = Logic.FullPath({ recipes = { only }, from = 145, max = 150, to = 160, priceOf = function() return 10 end })
    local learn, makes = 0, 0
    for _, s in ipairs(path.steps) do
      if s.kind == "make" then makes, learn = makes + 1, learn + s.learnCost end
    end
    expect({ makes, learn }).toEqual({ 2, 500 })
  end)

  it("picks by what you buy, not by what the products sell back for", function()
    -- a near-gray recipe whose product sells back almost all of its cost (user report 2026-11-16: 69 knives for
    -- 5 points) against an orange one
    local knife = r(1, 0, 10, 20, 100) -- at 19: one point in ten crafts; 100 a craft, sells back for 99
    local bracer = r(2, 0, 30, 60, 101) -- orange: a point a craft for 300
    local priceOf = function(id) return id == 100 and 100 or 300 end
    local sellOf = function(id) return id == 1001 and 99 or nil end
    local plan = Logic.RoutePlan({ recipes = { knife, bracer }, from = 19, to = 20, priceOf = priceOf, sellOf = sellOf })
    expect({ plan.steps[1].recipe.spell, plan.steps[1].crafts }).toEqual({ 2, 1 })
    local path = Logic.FullPath({ recipes = { knife, bracer }, from = 19, max = 75, to = 20, priceOf = priceOf, sellOf = sellOf })
    expect({ path.steps[1].sell, path.net }).toEqual({ 0, 300 }) -- what sells back is still shown
  end)

  it("does not pick a near-gray recipe while one with a fair chance is there", function()
    local stone = r(1, 0, 40, 50, 100) -- at 48: one point in five crafts, 10 a craft (50 a point)
    local belt = r(2, 0, 40, 90, 101) -- at 48: a point in about 1.2 crafts, 80 a craft (~96 a point)
    local priceOf = function(id) return id == 100 and 10 or 80 end
    local plan = Logic.RoutePlan({ recipes = { stone, belt }, from = 48, to = 49, priceOf = priceOf })
    expect(plan.steps[1].recipe.spell).toBe(2)
    plan = Logic.RoutePlan({ recipes = { stone }, from = 48, to = 49, priceOf = priceOf }) -- the only one: still used
    expect(plan.steps[1].recipe.spell).toBe(1)
  end)

  it("asks for enough crafts to reach a step's end 9 times in 10, not on average", function()
    local yellow = r(1, 0, 10, 40, 100) -- from 10 the odds fall: 1, 29/30, 28/30 …
    local plan = Logic.RoutePlan({ recipes = { yellow }, from = 10, to = 20, priceOf = function() return 1 end })
    local s = plan.steps[1]
    expect(s.crafts > s.average).toBe(true)
    -- play the step many times: the crafts asked for reach 20 at least 9 times in 10
    math.randomseed(3)
    local reached = 0
    for _ = 1, 2000 do
      local skill, n = 10, 0
      while skill < 20 do
        n = n + 1
        if math.random() < Logic.SkillChance(skill, 10, 40) then skill = skill + 1 end
      end
      if n <= s.crafts then reached = reached + 1 end
    end
    expect(reached / 2000 >= 0.88).toBe(true)
    local orange = r(2, 0, 50, 60, 100) -- a point every craft: nothing more
    expect(Logic.RoutePlan({ recipes = { orange }, from = 10, to = 20, priceOf = function() return 1 end }).steps[1].crafts).toBe(10)
  end)

  it("leaves out a trainer recipe whose price is more than it saves", function()
    local known = r(1, 0, 50, 80, 100, { source = "item" }) -- 12 a craft
    local trainer = r(2, 1000, 50, 80, 101) -- 10 a craft, 1000 to learn
    local priceOf = function(id) return id == 100 and 12 or 10 end
    local isKnown = function(x) return x.spell == 1 end
    local plan = Logic.RoutePlan({ recipes = { known, trainer }, from = 1, to = 10, priceOf = priceOf, known = isKnown })
    expect({ #plan.steps, plan.steps[1].recipe.spell, plan.learnCost }).toEqual({ 1, 1, 0 })
    trainer.price = 5 -- now it pays for itself
    plan = Logic.RoutePlan({ recipes = { known, trainer }, from = 1, to = 10, priceOf = priceOf, known = isKnown })
    expect({ plan.steps[1].recipe.spell, plan.learnCost }).toEqual({ 2, 5 })
  end)

  it("counts ore the character can smelt against the bars it needs, once", function()
    local smelt = { [2840] = { made = 1, reagents = { { itemID = 2770, count = 1 } } },   -- Copper Bar <- Copper Ore
      [3576] = { made = 1, reagents = { { itemID = 2771, count = 1 } } },                  -- Tin Bar <- Tin Ore
      [2841] = { made = 2, reagents = { { itemID = 2840, count = 1 }, { itemID = 3576, count = 1 } } } } -- Bronze x2
    local bags = { [2770] = 10, [2840] = 3 }
    local have = function(id) return bags[id] or 0 end
    -- the user's case: 50 Copper Bars, 3 in the bags, 10 Copper Ore: 37 left to buy
    local list = Logic.SmeltCover(Logic.ShoppingList({ [2840] = 50 }, have), smelt, have)
    expect({ list[1].missing, list[1].smelt }).toEqual({ 37, 10 })
    -- two steps down: Bronze from the ore of both bars; the ore goes once
    bags = { [2770] = 4, [2771] = 3 }
    list = Logic.SmeltCover(Logic.ShoppingList({ [2841] = 10 }, have), smelt, have)
    expect({ list[1].missing, list[1].smelt, list[1].casts }).toEqual({ 4, 6, 3 }) -- 3 smelts (tin runs out) make 6
    -- the user's bars: 30 Bronze smelts (x2) need 30 Copper and 30 Tin Bars first; the order puts the ore's first
    bags = { [2770] = 30, [2771] = 30, [2840] = 14, [2841] = 92 }
    list = Logic.SmeltCover(Logic.ShoppingList({ [2841] = 180 }, have), smelt, have)
    local first = {}
    for _, f in ipairs(list[1].first) do first[#first + 1] = f.itemID .. "x" .. f.casts end
    expect({ list[1].casts, list[1].made, list[1].smelt, first }).toEqual({ 30, 2, 60, { "2840x16", "3576x30" } })
    local order = {}
    for _, o in ipairs(list.smelts) do order[#order + 1] = o.itemID .. "x" .. o.casts end
    expect(order).toEqual({ "2840x16", "3576x30", "2841x30" })
    -- ore the list itself needs is not smelted away
    bags = { [2770] = 5 }
    list = Logic.SmeltCover(Logic.ShoppingList({ [2840] = 5, [2770] = 5 }, have), smelt, have)
    for _, e in ipairs(list) do if e.itemID == 2840 then expect({ e.missing, e.smelt }).toEqual({ 5, nil }) end end
    -- no Mining: nothing smelted
    expect(P.CraftViews.Smeltable()).toEqual({})
    -- Mining 87, the smelting window never open: only what Mining teaches (Smelt Copper), not a trainer's Smelt Bronze;
    -- once the client has told the recipes known, those
    local Player, Chars = ns.Services.Player, ns.Services.Characters
    local get, known = Player.GetProfession, Chars.KnownSet
    Player.GetProfession = function(_, key) if key == "MINING" then return { key = "MINING", rank = 87, max = 150 } end end
    Chars.KnownSet = function() return nil end
    local can = P.CraftViews.Smeltable()
    expect({ can[2840] ~= nil, can[2841] == nil }).toEqual({ true, true })
    Chars.KnownSet = function(_, line) if line == 186 then return { [2657] = true, [3304] = true, [2659] = true } end end
    can = P.CraftViews.Smeltable()
    expect({ can[2841] and can[2841].made, can[2842] == nil }).toEqual({ 2, true }) -- Bronze makes 2; Silver not known
    Player.GetProfession, Chars.KnownSet = get, known
  end)

  it("places a dragged queue row", function()
    local middles = { 20, 62, 104 } -- three rows, 42 px apart
    expect({ Logic.QueueDropPlace(middles, 1, 0) }).toEqual({ 0, 1 }) -- above all: stays first
    expect({ Logic.QueueDropPlace(middles, 1, 70) }).toEqual({ 2, 2 })
    expect({ Logic.QueueDropPlace(middles, 1, 500) }).toEqual({ 3, 3 })
    expect({ Logic.QueueDropPlace(middles, 3, 0) }).toEqual({ 0, 1 })
    expect({ Logic.QueueDropPlace(middles, 3, 70) }).toEqual({ 2, 3 }) -- just above itself: stays
    expect({ Logic.QueueDropPlace(middles, 2, 30) }).toEqual({ 1, 2 })
  end)

  it("sums a queue's reagents", function()
    local recipes = { [1] = r(1, 0, 50, 80, 100), [2] = r(2, 0, 50, 80, 100) }
    recipes[2].reagents[2] = { itemID = 101, count = 3 }
    local need = Logic.QueueReagents({ { spell = 1, count = 4 }, { spell = 2, count = 2 }, { spell = 9, count = 1 } },
      function(spell) return recipes[spell] end)
    expect(need).toEqual({ [100] = 6, [101] = 6 })
  end)
end)

describe("First Aid: only bandages (user request 2026-12-21)", function()
  local env2, ctl2, ns2 = T.WoW.Boot({ globals = {
    UISpecialFrames = {},
    UnitName = function() return "Ayla" end,
    GetRealmName = function() return "Forever" end,
    GetProfessions = function() return nil, nil, nil, nil, nil, 1 end,
    GetProfessionInfo = function() return "First Aid", nil, 60, 75, 0, 0, 129 end,
    -- cloth costs more than a Small Venom Sac (Anti-Venom's reagent)
    GetItemInfo = function(id) return "Item" .. id, nil, 1, 5, 1, nil, nil, 20, nil, 134400, id == 1475 and 1 or 50 end,
  } })
  local P2 = ns2.Modules.Professions
  local bandage = {}
  for _, id in ipairs(ns2.Data.Guides.Bandages) do bandage[id] = true end
  local function others()
    local n, makes = 0, 0
    for _, s in ipairs(P2.CraftViews.Compute("FIRST_AID").path.steps) do
      if s.kind == "make" then
        makes = makes + 1
        if not bandage[s.recipe.item] then n = n + 1 end
      end
    end
    return n, makes
  end

  it("names only bandages the recipe data makes", function()
    local made = {}
    for _, r in ipairs(P2.Module:RecipesFor(129)) do if r.item then made[r.item] = true end end
    for _, id in ipairs(ns2.Data.Guides.Bandages) do expect(made[id]).toBe(true) end
    expect(#P2.Module:GuideRecipes(129)).toBe(#P2.Module:RecipesFor(129)) -- off: every recipe
  end)

  it("has a switch beside the mode that takes everything else out of the way, and brings it back", function()
    ns2.UI.MainFrame:Open("Prof:FIRST_AID")
    ctl2.Advance(1)
    local view = P2.ProfPage:GetPage("FIRST_AID"):GetTabFrame("guide")
    expect({ view.bandages:IsShown(), view.bandages:GetChecked(), view.bandages.label:GetText() })
      .toEqual({ true, false, "Only bandages" })
    local before = others()
    expect(before > 0).toBe(true) -- the cheapest way goes through an antidote
    view.bandages:SetChecked(true)
    ctl2.Advance(1)
    expect(P2.Module.db.craft.bandagesOnly).toBe(true)
    local left, makes = others()
    expect({ left, makes > 1 }).toEqual({ 0, true })
    -- the manuals of Heavy Silk and Mageweave are a vendor's: until one is known the way stops there and says so
    expect(view.data.path.gap).toBe(210)
    local Chars = ns2.Services.Characters
    local knownSet = Chars.KnownSet
    Chars.KnownSet = function(_, line) if line == 129 then return { [3275] = true } end end
    P2.CraftViews.Invalidate()
    view:Relayout()
    expect(view.note.text:GetText()).toContain("No bandage you know or a trainer teaches gives points at 210")
    Chars.KnownSet = function(_, line) if line == 129 then return { [3275] = true, [10840] = true } end end -- Mageweave
    P2.CraftViews.Invalidate()
    view:Relayout()
    expect({ view.data.path.gap, (others()) }).toEqual({ nil, 0 }) -- bandages all the way to 300
    Chars.KnownSet = knownSet
    P2.CraftViews.Invalidate()
    view.bandages:SetChecked(false)
    ctl2.Advance(1)
    expect((others())).toBe(before)
  end)

  it("leaves the other professions alone", function()
    ns2.DB:Set("modules.Professions.craft.bandagesOnly", true)
    expect(#P2.Module:GuideRecipes(197)).toBe(#P2.Module:RecipesFor(197))
    expect(P2.Module:BandagesOnly(197)).toBe(false)
    ns2.UI.MainFrame:Open("Prof:TAILORING")
    ctl2.Advance(1)
    local page = P2.ProfPage:GetPage("TAILORING")
    expect(page == nil or page:GetTabFrame("guide").bandages == nil).toBe(true)
    ns2.DB:Set("modules.Professions.craft.bandagesOnly", false)
  end)
end)

describe("Recommended recipes", function()
  it("prefers the guide's pick in its range and points out a much cheaper one", function()
    local cheap = { spell = 10, learn = 1, yellow = 50, gray = 80, source = "trainer", ups = 1, item = 900, made = 1,
      reagents = { { itemID = 1, count = 1 } } }
    local pick = { spell = 11, learn = 1, yellow = 50, gray = 80, source = "trainer", ups = 1, item = 901, made = 1,
      reagents = { { itemID = 2, count = 1 } } }
    local priceOf = function(id) return id == 1 and 10 or 100 end
    pick.gray = 60 -- the pick gives no point from 60 on: the way goes on with the cheapest
    local prefer = Logic.GuidePrefer({ 901 })
    local plan = Logic.RoutePlan({ recipes = { cheap, pick }, from = 1, to = 70, priceOf = priceOf, prefer = prefer })
    expect({ plan.steps[1].recipe.spell, plan.steps[1].recommended, plan.steps[1].cheaper.spell, plan.steps[1].to })
      .toEqual({ 11, true, 10, 58 }) -- from 58 the pick is near gray (under MIN_CHANCE): the cheapest goes on
    expect({ plan.steps[2].recipe.spell, plan.steps[2].recommended }).toEqual({ 10, false })
    expect(Logic.GuidePrefer({})).toBeNil()
  end)

  it("has a recommended list for every crafting profession", function()
    for _, key in ipairs({ "ALCHEMY", "BLACKSMITHING", "ENCHANTING", "ENGINEERING", "LEATHERWORKING", "TAILORING",
      "COOKING", "FIRST_AID" }) do
      expect(#(ns.Data.Guides.Crafting[key] or {}) >= 10).toBe(true)
    end
  end)

  it("has backbones that only name items or spells the recipe data knows", function()
    for key, ranges in pairs(ns.Data.Guides.Crafting) do
      local made = {}
      for _, r in ipairs(P.Module:RecipesFor(ns.Data.ProfessionByKey[key].skillLine)) do
        if r.item then made[r.item] = true end
        made[r.spell] = true
      end
      for _, id in ipairs(ranges) do
        if not made[id] then error(key .. ": " .. id .. " is not in Data/Recipes") end
      end
    end
  end)
end)
