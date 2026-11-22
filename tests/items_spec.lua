-- The Items tab (Modules/Professions/Items.lua, docs/24 §Meslek eşyaları, user request 2026-11-14): the gear, lures and
-- glove enchantments that raise a profession, where each is got, Forever's own gear by its tooltip, and the tab.

local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  UnitFactionGroup = function() return "Alliance" end,
  GetProfessions = function() return nil, nil, nil, 1 end,
  GetProfessionInfo = function() return "Fishing", nil, 60, 75, 0, 0, 356 end,
  C_Map = { GetBestMapForUnit = function() return 1453 end,
    GetPlayerMapPosition = function() return { GetXY = function() return 0.6, 0.7 end } end },
} })
local P = ns.Modules.Professions
local Logic = P.Logic

describe("Logic.ProfessionItems", function()
  local sources = {
    profItems = { [356] = {
      { 6365, 5, "equip", 17, 5, 1 }, { 19022, 25, "equip", 17, 0, 2 }, { 6533, 100, "use", 0, 0, 1 },
      { 13620, 2, "enchant", 10, 0, 1, "Enchant Gloves - Fishing" }, { 276272, 0, "equip", 0, 0, 2, nil, true },
      { 10542, 5, "equip", 1, 0, 2 },
    } },
    items = { [6365] = { v = { 1, 2 } }, [19022] = { q = { 9 } }, [6533] = { v = { 2 } }, [500] = { w = 30 } },
    npcs = { [1] = { "Lumak", 1454, 10, 10, "H" }, [2] = { "Old Man Heming", 1434, 27, 77, "AH" }, [3] = { "Nat Pagle", 1445, 58, 60, "AH" } },
    quests = { [9] = { "Nat's Measuring Tape", 3 } },
  }

  it("lists gear by its bonus, then lures, then enchantments, each with where it is got for the faction", function()
    local list = Logic.ProfessionItems({ line = 356, faction = "A", sources = sources,
      crafted = { [10542] = { line = 202, learn = 205 } },
      enchantRecipe = function(spell) return spell == 13620 and { learn = 145, recipeItem = 500 } or nil end,
      owned = function(id) return id == 6365 end })
    local ids = {}
    for i, e in ipairs(list) do ids[i] = e.item or e.spell end
    expect(ids).toEqual({ 19022, 6365, 10542, 276272, 6533, 13620 })
    expect({ list[1].places[1].kind, list[1].places[1].name, list[1].places[1].title }).toEqual({ "quest", "Nat Pagle", "Nat's Measuring Tape" })
    expect({ #list[2].places, list[2].places[1].name, list[2].owned }).toEqual({ 1, "Old Man Heming", true }) -- not the Horde's Lumak
    expect({ list[3].craft.line, list[3].craft.learn, #list[3].places }).toEqual({ 202, 205, 0 })
    expect({ list[4].forever, list[4].bonus }).toEqual({ true, nil }) -- read in game
    expect({ list[6].spell, list[6].craft.learn, list[6].world }).toEqual({ 13620, 145, 30 })
  end)
end)

describe("Shipped profession items", function()
  it("name only the professions the tab is on, each item with a bonus and the classic ones with a source", function()
    local s = ns.Data.LoadRecipeSources()
    local lines, sourced = {}, 0
    for line, list in pairs(s.profItems) do
      lines[#lines + 1] = line
      for _, r in ipairs(list) do
        expect(r[2] > 0 or r[8] == true).toBe(true)
        if s.items[r[1]] then sourced = sourced + 1 end
      end
    end
    table.sort(lines)
    local keys = {}
    for key in pairs(P.Items.KEYS) do keys[#keys + 1] = ns.Data.ProfessionByKey[key].skillLine end
    table.sort(keys)
    expect(lines).toEqual(keys)
    expect(sourced > 10).toBe(true)
    expect(#s.profItems[356] > 10).toBe(true)
  end)
end)

describe("Items tab", function()
  it("is on Fishing, Mining, Herbalism and Skinning, lists the items and goes to one", function()
    local function has(key)
      for _, t in ipairs(P.ProfPage.PartsFor(key)) do if t.id == "items" then return true end end
      return false
    end
    expect({ has("FISHING"), has("MINING"), has("HERBALISM"), has("SKINNING"), has("TAILORING") })
      .toEqual({ true, true, true, true, false })
    ns.UI.MainFrame:Open("Prof:FISHING")
    P.ProfPage:GetPage("FISHING"):SelectTab("items")
    ctl.Advance(0)
    local view = P.Items:GetView("FISHING")
    expect(#view.shown > 10).toBe(true)
    local set
    ns.Services.Waypoints.Set = function(_, spawn, title) set = { spawn.m, title } end
    for _, r in ipairs(view.rows) do
      if r:IsShown() and r.go:IsEnabled() then r.go:GetScript("OnClick")(r.go, "LeftButton") break end
    end
    expect(set ~= nil and type(set[1]) == "number").toBe(true)
    expect(ctl.errors).toEqual({})
  end)

  it("keeps Forever's own gear only when its tooltip names the profession, with the bonus it says", function()
    local C = ns.Compat
    local display, bonus = C.GetItemDisplay, C.GetItemSkillBonus
    C.GetItemDisplay = function(id) return "Item" .. id, 2, 134400 end
    C.GetItemSkillBonus = function(id) return id == 276272 and 10 or nil end
    local kept = {}
    for _, e in ipairs(P.Items:Entries("FISHING")) do if e.forever then kept[#kept + 1] = { e.item, e.bonus } end end
    expect(kept).toEqual({ { 276272, 10 } })
    C.GetItemDisplay, C.GetItemSkillBonus = display, bonus
  end)

  it("reads a profession's bonus from an item's tooltip", function()
    env.C_TooltipInfo = { GetItemByID = function()
      return { lines = { { leftText = "Miner's Workgloves" }, { leftText = "Equip: Increased Mining +4." } } }
    end }
    expect({ ns.Compat.GetItemSkillBonus(270012, "Mining"), ns.Compat.GetItemSkillBonus(270012, "Fishing") }).toEqual({ 4, nil })
    env.C_TooltipInfo = nil
  end)

  it("says where an item comes from when it has no place", function()
    expect(P.Items.SourceLine({ spell = 13620, craft = { line = 333, learn = 145 }, places = {} })).toBe("An enchanter puts it on gloves · Enchanting 145")
    expect(P.Items.SourceLine({ item = 1, craft = { line = 202, learn = 205 }, places = {} })).toBe("Crafted · Engineering 205")
    expect(P.Items.SourceLine({ item = 1, forever = true, places = {} })).toContain("Forever item")
    expect(P.Items.BonusText({ bonus = 25 })).toBe("+25")
  end)
end)

describe("Items learned from tooltips", function()
  it("reads what an Equip: or Use: line does for a profession, smelting as Mining's", function()
    local lines = P.Items.ProfessionLines({ "Smelter's Trousers", "Mining", "Equip: Increases the speed of smelting by 25%." })
    expect(#lines).toBe(1)
    expect({ lines[1].key, lines[1].bonus, lines[1].text }).toEqual({ "MINING", nil, "Equip: Increases the speed of smelting by 25%." })
    lines = P.Items.ProfessionLines({ "Miner's Workgloves", "Equip: Increased Mining +4." })
    expect({ lines[1].key, lines[1].bonus }).toEqual({ "MINING", 4 })
    expect(#P.Items.ProfessionLines({ "Fishing Hat", "Requires Fishing (100)" })).toBe(0) -- no Equip: line
  end)

  it("remembers an item once its tooltip is seen and lists it on that profession's tab", function()
    local C = ns.Compat
    local texts, asked = C.GetItemTooltipTexts, 0
    C.GetItemTooltipTexts = function(id)
      asked = asked + 1
      if id == 281777 then return { "Smelter's Trousers", "Equip: Increases the speed of smelting by 25%." } end
      return { "Linen Cloth" }
    end
    P.Items.Learn(281777)
    P.Items.Learn(281777)
    P.Items.Learn(2589)
    expect({ asked, P.Items:Learned()[281777].key, P.Items:Learned()[2589] }).toEqual({ 2, "MINING", nil })
    local found
    for _, e in ipairs(P.Items:Entries("MINING")) do if e.item == 281777 then found = e end end
    expect({ found ~= nil, found and found.learned, P.Items.SourceLine(found) })
      .toEqual({ true, true, "Equip: Increases the speed of smelting by 25%. · learned from its tooltip; where it comes from is not in the data" })
    expect(P.Items.BonusText(found)).toBe("")
    ns.Integrations:SetSafeMode(true)
    P.Items.Learn(281778)
    expect(P.Items:Learned()[281778]).toBeNil()
    ns.Integrations:SetSafeMode(false)
    C.GetItemTooltipTexts = texts
  end)
end)
