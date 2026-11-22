-- Fishing and Cooking together (user request 2026-11-17): the steps against the client's recipes and the fishing
-- data, the waters a card picks, and the tab on the Fishing and Cooking pages.

local bags = { [6289] = 12, [4592] = 3 }
local PROFS = {
  [4] = { "Fishing", 64, 75, 356 },
  [5] = { "Cooking", 52, 75, 185 },
}
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  GetProfessions = function() return nil, nil, nil, 4, 5 end,
  GetProfessionInfo = function(i)
    local p = PROFS[i]
    return p[1], nil, p[2], p[3], 0, 0, p[4]
  end,
  GetItemCount = function(id) return bags[id] or 0 end,
  GetItemInfo = function(id) return "Item" .. id, nil, 1, 5, 1, nil, nil, 20, nil, 134400, 3 end,
} })
local P = ns.Modules.Professions
local F = P.FishCook
local steps = ns.Data.Guides.FishCook

describe("Fishing and Cooking data", function()
  local function recipeOf(spell)
    for _, row in ipairs(ns.Services.Recipes:Rows(185)) do
      if row[1] == spell then return P.Logic.DecodeRecipe(row) end
    end
  end

  it("runs from 1 to 300 without a gap", function()
    expect({ steps[1].from, steps[#steps].to }).toEqual({ 1, 300 })
    for i = 2, #steps do expect(steps[i].from).toBe(steps[i - 1].to) end
  end)

  it("cooks each fish into its dish, learnable at the start of its range and still giving points at its end", function()
    local wrong = {}
    for _, s in ipairs(steps) do
      for _, d in ipairs(s.dishes) do
        local r = recipeOf(d.spell)
        local takesFish = false
        for _, g in ipairs(r and r.reagents or {}) do if g.itemID == d.fish then takesFish = true end end
        if not r or r.item ~= d.made or not takesFish or (r.learn or r.yellow) > s.from or r.gray < s.to then
          wrong[#wrong + 1] = d.spell
        end
      end
    end
    expect(wrong).toEqual({})
  end)

  it("finds every fish in the fishing data", function()
    local missing = {}
    for _, s in ipairs(steps) do
      for _, d in ipairs(s.dishes) do
        if #F.Waters({ P.Where:Rows(d.fish) }, 300, 4) == 0 then missing[#missing + 1] = d.fish end
      end
    end
    expect(missing).toEqual({})
  end)
end)

describe("Fishing and Cooking together", function()
  it("finds the card a Cooking skill is on", function()
    expect({ F.StepAt(steps, 1), F.StepAt(steps, 50), F.StepAt(steps, 174), F.StepAt(steps, 300) }).toEqual({ 1, 2, 3, #steps })
  end)

  it("picks open waters within the skill first, one per map, and says the Fishing they need", function()
    local a = { { kind = "area", area = 1, map = 10, base = 130, chance = 50 }, { kind = "area", area = 2, map = 20, base = -20, chance = 30 },
      { kind = "hole", name = "School", map = 30, base = -20, chance = 90 }, { kind = "area", area = 3, map = 20, base = -20, chance = 40 } }
    local b = { { kind = "area", area = 4, map = 40, base = 55, chance = 2 }, { kind = "area", area = 5, map = 50, base = 55, chance = 60 } }
    local w = F.Waters({ a, b }, 60, 4)
    local maps = {}
    for i, r in ipairs(w) do maps[i] = r.map end
    expect(maps).toEqual({ 50, 20, 10 }) -- 55 is within 60; the school and the 2 % water are left out
    expect({ F.NeedOf(w), F.NeedOf({}) }).toEqual({ 1, nil })
    expect(#F.Waters({ a, b }, 60, 2)).toBe(2)
  end)

  it("is a tab on the Fishing and the Cooking page", function()
    local PP = P.ProfPage
    local fishing = {}
    for i, t in ipairs(PP.PartsFor("FISHING")) do if i <= 4 then fishing[i] = t.id end end
    expect(fishing).toEqual({ "fishing", "fishlevel", "fishcook", "where" })
    local cooking = PP.PartsFor("COOKING")
    expect({ cooking[#cooking - 1].id, cooking[#cooking].id }).toEqual({ "fishcook", "camping" })
    -- 4.0: on the page they are parts of the Path tab
    local path = PP.TabsFor("FISHING")[1]
    local ids = {}
    for i, p in ipairs(path.parts) do ids[i] = p.id end
    expect({ path.id, ids }).toEqual({ "path", { "fishlevel", "fishcook", "missing", "items" } })
  end)

  it("Level up: counts the strongest lure in the bags until one is picked, and a water sets a waypoint", function()
    local placed
    local set = ns.Services.Waypoints.Set
    ns.Services.Waypoints.Set = function(_, target, title) placed = { target.m, title } end
    bags[6532] = 2 -- Bright Baubles, +75
    ns.UI.MainFrame:Open("Prof:FISHING")
    ctl.Advance(1)
    local page = P.ProfPage:GetPage("FISHING")
    page:SelectTab("fishlevel")
    ctl.Advance(1)
    local view = page:GetTabFrame("fishlevel")
    expect(ctl.errors).toEqual({})
    expect({ view:IsShown(), P.FishLevel.LureBonus(), view.skill:GetText():find("+ lure 75", 1, true) ~= nil })
      .toEqual({ true, 75, true })
    local row = view.rows[1]
    expect({ row:IsShown(), row.water.clean, row.caption:GetText():find("No fish gets away", 1, true) ~= nil })
      .toEqual({ true, true, true })
    -- 4.0: the nearest clean water also sits on top as the Now card, and is Fishing's next step on Today
    expect({ view.now:IsShown(), P.NextStep.For("FISHING").kind, P.FishLevel.Best().map }).toEqual({ true, "fish", row.water.map })
    row:GetScript("OnClick")(row)
    expect(placed[1]).toBe(row.water.map)
    view.lure.set(0) -- the player picks no lure
    expect({ P.FishLevel.LureBonus(), ns.DB:Get("modules.Professions.fishLevel.lure"), view.skill:GetText():find("lure", 1, true) })
      .toEqual({ 0, 0, nil })
    ns.DB:Set("modules.Professions.fishLevel.lure", "auto")
    bags[6532] = nil
    ns.Services.Waypoints.Set = set
  end)

  it("shows the card you are on with your bags and the nearest waters, and a water sets a waypoint", function()
    local placed
    ns.Services.Waypoints.Set = function(_, target, title) placed = { target.m, title } end
    local MF = ns.UI.MainFrame
    MF:Open("Prof:COOKING")
    ctl.Advance(1)
    local page = P.ProfPage:GetPage("COOKING")
    page:SelectTab("fishcook")
    ctl.Advance(1)
    local view = page:GetTabFrame("fishcook")
    expect(ctl.errors).toEqual({})
    expect({ view:IsShown(), view.now }).toEqual({ true, 2 })
    expect(view.intro:GetText()).toBe("Fishing 64 · Cooking 52: level them together. Every fish you catch is a Cooking point too, so catch what the card you are on says and cook it.")
    local b = view.blocks[2]
    expect({ b.title:GetText(), b.range:GetText() }).toEqual({ "Item6289 · Item6361", "Cooking 50-100" })
    expect(b.lines[1]:GetText()).toBe("You are here: catch these and cook them into Item4592 · Item5095.")
    expect(b.lines[2]:GetText()).toBe("In your bags: 12 raw · 3 cooked")
    expect(b.lines[3]:GetText()).toBe("These waters catch from Fishing 1 (a lure adds to it); you have 64.")
    expect(view.blocks[1].lines[1]:GetText()).toBe("Done")
    expect(view.blocks[1].buttons[1] == nil or not view.blocks[1].buttons[1]:IsShown()).toBe(true)
    local btn = b.buttons[1]
    expect(btn:IsShown()).toBe(true)
    btn:GetScript("OnClick")(btn, "LeftButton")
    expect(placed[1]).toBe(btn.water.map)
    -- the last card: its waters need more than a skill of 64, said in warning
    local last = view.blocks[#steps]
    local warn
    for _, fs in ipairs(last.lines) do
      if fs:IsShown() and fs:GetText():match("^These waters") then warn = fs end
    end
    expect({ warn:GetText(), warn.craftbuddyToken }).toEqual({ "These waters catch from Fishing 330 (a lure adds to it); you have 64.", "warning" })
    -- the Spotted Yellowtail card's dish takes nothing else; Nightfin Soup takes water
    expect(view.blocks[6].lines[1]:GetText()).toBe("Cook them into Item13932 · Item13931.")
    -- at 255 the Nightfin Soup card is the one: its dish also takes Refreshing Spring Water
    PROFS[5][2] = 255
    ctl.Fire("SKILL_LINES_CHANGED")
    ctl.Advance(1)
    local said = {}
    for _, fs in ipairs(view.blocks[6].lines) do if fs:IsShown() then said[#said + 1] = fs:GetText() end end
    expect({ view.now, said[3] }).toEqual({ 6, "Also takes: Item159 (vendors)" })
    PROFS[5][2] = 52
    ctl.Fire("SKILL_LINES_CHANGED")
    ctl.Advance(1)
    ns.Locale:Set("trTR")
    ctl.Advance(0.2)
    expect(b.range:GetText()).toBe("Aşçılık 50-100")
    ns.Locale:Set("enUS")
    MF:Close()
    expect(ns.Events:Has("BAG_UPDATE_DELAYED")).toBe(false)
    expect(ctl.errors).toEqual({})
  end)
end)
