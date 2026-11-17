-- The Camping guide (Cooking page, user request 2026-11-17): every kit and camp object against the client's recipes,
-- where the character stands with each, and the view's sections.

local bags = { [4470] = 0 }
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
end)

describe("Camping guide", function()
  it("says where the character stands with a recipe", function()
    expect({ C.State(20, nil, false), C.State(20, 19, false), C.State(20, 20, false), C.State(140, 20, true) })
      .toEqual({ "none", "locked", "ready", "known" })
  end)

  it("puts the kits first, the character's professions' objects next, the others last", function()
    local skills = { COOKING = 100, BLACKSMITHING = 30 }
    local rows = C.Rows(data, function(key) return skills[key] end,
      function(_, spell) return spell == 1230171 end, function(key) return key end)
    local kits = {}
    for i, k in ipairs(rows.kits) do kits[i] = k.state end
    expect(kits).toEqual({ "known", "ready", "locked" }) -- the first comes with Cooking; 95 met at 100; 205 not
    local mine = {}
    for i, r in ipairs(rows.mine) do mine[i] = r.key .. ":" .. r.state end
    expect(mine).toEqual({ "BLACKSMITHING:known", "BLACKSMITHING:locked", "BLACKSMITHING:locked", "COOKING:locked",
      "COOKING:locked" })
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
    expect({ first.title:GetText(), first.caption:GetText(), first.state:GetText() })
      .toEqual({ "Item279981", "Cooking 1 · holds 3 camp objects", "Known" })
    expect(view.rows[3].caption:GetText()).toBe("Cooking 205 · holds 10 camp objects · from a blueprint")
    expect({ view.rows[4].caption:GetText(), view.rows[4].state:GetText() }).toEqual({ "Blacksmithing 20", "Your skill is enough" })
    expect({ view.rows[5].state:GetText(), view.noneMine:IsShown() }).toEqual({ "Needs 140", false })
    expect(view.used).toBe(3 + 5 + 31)
    bags[4470] = 2
    ctl.Fire("BAG_UPDATE_DELAYED")
    ctl.Advance(0.2)
    expect({ view.steps[1]:GetText():match("In your bags: (%d+)"), view.steps[1].craftbuddyToken }).toEqual({ "2", "text.secondary" })
    ns.Locale:Set("trTR")
    ctl.Advance(0.2)
    expect(view.rows[1].caption:GetText()).toBe("Aşçılık 1 · 3 kamp eşyası alır")
    ns.Locale:Set("enUS")
    MF:Close()
    expect(ns.Events:Has("BAG_UPDATE_DELAYED")).toBe(false)
    expect(ctl.errors).toEqual({})
  end)
end)
