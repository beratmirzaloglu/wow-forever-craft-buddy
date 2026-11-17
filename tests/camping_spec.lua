-- The Camping guide (Cooking page, user request 2026-11-17): every kit and camp object against the client's recipes,
-- where the character stands with each, and the view's sections.

local bags = { [4470] = 0 }
local AREAS = { [1581] = "The Deadmines", [718] = "Wailing Caverns" }
local PROFS = {
  [1] = { "Blacksmithing", 30, 75, 164 },
  [5] = { "Cooking", 100, 150, 185 },
}
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  GetProfessions = function() return 1, nil, nil, nil, 5 end,
  GetProfessionInfo = function(i)
    local p = PROFS[i]
    return p[1], nil, p[2], p[3], 0, 0, p[4]
  end,
  GetItemCount = function(id) return bags[id] or 0 end,
  GetItemInfo = function(id) return "Item" .. id, nil, 1, 5, 1, nil, nil, 20, nil, 134400, 3 end,
  C_Map = { GetAreaInfo = function(id) return AREAS[id] end },
} })
local P = ns.Modules.Professions
local C = P.Camping
local data = ns.Data.Guides.Camping

describe("Camping data", function()
  -- the recipe of each row in the client's tables: its profession's line, the item it makes, the skill it turns yellow
  local function recipeOf(line, spell)
    for _, row in ipairs(ns.Services.Recipes:Rows(line)) do
      if row[1] == spell then return row end
    end
  end

  it("takes every kit and camp object from the client's recipes, at the skill they can be made", function()
    local wrong = {}
    for _, k in ipairs(data.kits) do
      local r = recipeOf(185, k.spell)
      if not r or r[2] ~= k.item or r[5] ~= k.skill then wrong[#wrong + 1] = "kit " .. k.spell end
    end
    for key, list in pairs(data.objects) do
      local line = ns.Data.ProfessionByKey[key].skillLine
      for _, o in ipairs(list) do
        local r = recipeOf(line, o.spell)
        if not r or r[2] ~= o.item or r[5] ~= o.skill then wrong[#wrong + 1] = key .. " " .. o.spell end
      end
    end
    expect(wrong).toEqual({})
    expect({ #data.kits, data.kits[1].slots, data.kits[2].slots, data.kits[3].slots }).toEqual({ 3, 3, 5, 10 })
  end)

  it("knows every profession that makes camp objects", function()
    local n = 0
    for key in pairs(data.objects) do
      expect(ns.Data.ProfessionByKey[key] ~= nil).toBe(true)
      n = n + 1
    end
    expect(n).toBe(12) -- every profession but Lockpicking
  end)

  it("learns the first of each from the trainer, every other from a blueprint", function()
    local wrong, blueprints, seen = {}, 0, {}
    local function check(list, isKit)
      for i, o in ipairs(list) do
        local first = isKit and i == 1 or (not isKit and o.skill == 20)
        if first == (o.blueprint ~= nil) then wrong[#wrong + 1] = o.spell end
        if o.blueprint then
          blueprints = blueprints + 1
          if seen[o.blueprint] then wrong[#wrong + 1] = o.blueprint end
          seen[o.blueprint] = true
        end
      end
    end
    check(data.kits, true)
    for _, list in pairs(data.objects) do check(list, false) end
    expect({ wrong, blueprints }).toEqual({ {}, 26 })
  end)

  it("takes every dungeon entrance from the recipe sources", function()
    local src = ns.Data.LoadRecipeSources()
    local places = {}
    for _, t in ipairs({ src.npcs, src.objects }) do
      for _, e in pairs(t) do places[e[2] .. "," .. e[3] .. "," .. e[4]] = true end
    end
    local wrong = {}
    local function check(list)
      for _, o in ipairs(list) do
        for _, d in ipairs(o.by or {}) do
          if type(d.name) ~= "string" or type(d.npc) ~= "number" then wrong[#wrong + 1] = tostring(o.blueprint) end
          if d.at and not places[d.at[1] .. "," .. d.at[2] .. "," .. d.at[3]] then wrong[#wrong + 1] = d.name end
        end
      end
    end
    check(data.kits)
    for _, list in pairs(data.objects) do check(list) end
    expect(wrong).toEqual({})
  end)
end)

describe("Camping guide", function()
  it("says where the character stands with a recipe, and how it is learned", function()
    expect({ C.State(20, nil, false), C.State(20, 19, false), C.State(20, 20, false), C.State(140, 20, true) })
      .toEqual({ "none", "locked", "ready", "known" })
    expect({ C.State(140, 150, false, 273086, false), C.State(140, 150, false, 273086, true), C.State(140, 100, false, 273086, true) })
      .toEqual({ "blueprint", "inbags", "locked" })
    expect({ C.LearnedBy(true, 1), C.LearnedBy(false, 1), C.LearnedBy(true, 2, 273087) }).toEqual({ "profession", "trainer", "blueprint" })
    local t = C.Target({ { name = "A" }, { name = "B", at = { 1436, 42.5, 71.7 } } })
    expect({ t.m, t.x, t.y, t.by.name, C.Target(nil) }).toEqual({ 1436, 42.5, 71.7, "B", nil })
  end)

  it("puts the kits first, the character's professions' objects next, the others last", function()
    local skills = { COOKING = 100, BLACKSMITHING = 30 }
    local rows = C.Rows(data, function(key) return skills[key] end,
      function(_, spell) return spell == 1230171 end, function(key) return key end,
      function(item) return item == 273087 and 1 or 0 end)
    local kits = {}
    for i, k in ipairs(rows.kits) do kits[i] = k.state .. ":" .. k.how end
    -- the first comes with Cooking; 95 met at 100 and its blueprint is in the bags; 205 not
    expect(kits).toEqual({ "known:profession", "inbags:blueprint", "locked:blueprint" })
    local mine = {}
    for i, r in ipairs(rows.mine) do mine[i] = r.key .. ":" .. r.state end
    expect(mine).toEqual({ "BLACKSMITHING:known", "BLACKSMITHING:locked", "BLACKSMITHING:locked", "COOKING:locked",
      "COOKING:locked" })
    skills.BLACKSMITHING = 150
    rows = C.Rows(data, function(key) return skills[key] end, function() return false end, function(key) return key end)
    expect({ rows.mine[1].state, rows.mine[2].state, rows.mine[2].blueprint, rows.mine[2].by[1].name })
      .toEqual({ "ready", "blueprint", 273086, "Gilnid" })
    skills.BLACKSMITHING = 30
    expect({ rows.others[1].key, rows.others[1].state, #rows.others }).toEqual({ "ALCHEMY", "none", 31 })
  end)

  it("shows the steps, the kits and the objects on the Cooking page's Camping tab", function()
    local MF = ns.UI.MainFrame
    MF:Open("Prof:COOKING")
    ctl.Advance(1)
    local page = P.ProfPage:GetPage("COOKING")
    page:SelectTab("camping")
    ctl.Advance(1)
    local view = page:GetTabFrame("camping")
    expect(view:IsShown()).toBe(true)
    expect(ctl.errors).toEqual({})
    expect(view.what:GetText()).toContain("campfire")
    expect(view.steps[1]:GetText()).toBe("1. Buy Simple Wood from a trade goods vendor; the first campfire kit takes one. In your bags: 0.")
    expect(view.steps[1].craftbuddyToken).toBe("warning")
    local first = view.rows[1]
    expect({ first.title:GetText(), first.caption:GetText(), first.state:GetText(), first.go:IsShown() })
      .toEqual({ "Item279981", "Cooking 1 · holds 3 camp objects", "Known", false })
    -- Cooking 100: the Journeyman kit's skill is met, its blueprint drops in Wailing Caverns (no entrance known)
    local journeyman = view.rows[2]
    expect({ journeyman.caption:GetText(), journeyman.state:GetText(), journeyman.go:IsShown() })
      .toEqual({ "Cooking 95 · holds 5 camp objects · Blueprint: Lord Serpentis · Wailing Caverns", "Find the blueprint", false })
    expect(view.rows[3].caption:GetText()).toBe("Cooking 205 · holds 10 camp objects · Blueprint: Slavecrusher Grox")
    expect({ view.rows[4].caption:GetText(), view.rows[4].state:GetText() })
      .toEqual({ "Blacksmithing 20 · from your trainer", "Your skill is enough" })
    -- the Anvil: skill 140 is not there yet, its blueprint drops in The Deadmines, the arrow goes there
    local anvil = view.rows[5]
    expect({ anvil.caption:GetText(), anvil.state:GetText(), anvil.go:IsShown(), view.noneMine:IsShown() })
      .toEqual({ "Blacksmithing 140 · Blueprint: Gilnid · The Deadmines", "Needs 140", true, false })
    local placed
    ns.Services.Waypoints.Set = function(_, target, title)
      placed = { target.m, ("%.3f"):format(target.x), ("%.3f"):format(target.y), title }
    end
    anvil.go:GetScript("OnClick")(anvil.go, "LeftButton")
    expect(placed).toEqual({ 1436, "0.425", "0.717", "Item273086 · Gilnid · The Deadmines" })
    anvil:GetScript("OnEnter")(anvil)
    local tt = ns.UI.Tooltip:Get()
    expect(tt:IsShown()).toBe(true)
    local said = table.concat(tt.__lines, "\n")
    expect(said).toContain("Learn it from Item273086: use the blueprint.")
    expect(said).toContain("Drops from Gilnid · The Deadmines")
    expect(said).toContain("Blueprints can be traded: look at the auction house too.")
    anvil:GetScript("OnLeave")(anvil)
    view.rows[4]:GetScript("OnEnter")(view.rows[4])
    expect(table.concat(tt.__lines, "\n")).toContain("Learn it from a Blacksmithing trainer.")
    view.rows[4]:GetScript("OnLeave")(view.rows[4])
    expect(view.rows[7].caption:GetText()).toBe("Cooking 145 · Blueprint: Cookie · The Deadmines")
    -- unknown sources say so
    local loom
    for i = 1, view.used do if view.rows[i].entry.blueprint == 273124 then loom = view.rows[i] end end
    expect(loom.caption:GetText()).toBe("Tailoring 300 · Blueprint, source not known yet")
    expect(view.used).toBe(3 + 5 + 31)
    bags[4470] = 2
    ctl.Fire("BAG_UPDATE_DELAYED")
    ctl.Advance(0.2)
    expect({ view.steps[1]:GetText():match("In your bags: (%d+)"), view.steps[1].craftbuddyToken }).toEqual({ "2", "text.secondary" })
    ns.Locale:Set("trTR")
    ctl.Advance(0.2)
    expect(view.rows[1].caption:GetText()).toBe("Aşçılık 1 · 3 kamp eşyası alır")
    local trAnvil
    for i = 1, view.used do if view.rows[i].entry.blueprint == 273086 then trAnvil = view.rows[i] end end
    expect(trAnvil.caption:GetText()).toBe("Demircilik 140 · Plan: Gilnid · The Deadmines") -- Aşçılık sorts first in Turkish
    ns.Locale:Set("enUS")
    MF:Close()
    expect(ns.Events:Has("BAG_UPDATE_DELAYED")).toBe(false)
    expect(ctl.errors).toEqual({})
  end)
end)
