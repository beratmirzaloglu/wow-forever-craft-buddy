-- Today (4.0, ADR-095): each profession's next step, the page that lists them with a button, and the sidebar item.

local PROFS = {
  [1] = { "Tailoring", 30, 75, 197 },
  [2] = { "Mining", 118, 150, 186 },
  [4] = { "Fishing", 64, 75, 356 },
}
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  GetProfessions = function() return 1, 2, nil, 4, nil end,
  GetProfessionInfo = function(i)
    local p = PROFS[i]
    return p[1], nil, p[2], p[3], 0, 0, p[4]
  end,
  GetItemInfo = function(id) return "Item" .. id, nil, 1, 5, 1, nil, nil, 20, nil, 134400, 3 end,
} })
local P = ns.Modules.Professions

describe("NextStep", function()
  it("gives each profession one thing to do: open the window, a gathering zone, a fishing water", function()
    local tailoring, mining = P.NextStep.For("TAILORING"), P.NextStep.For("MINING")
    expect({ tailoring.kind, tailoring.title }).toEqual({ "open", "Open your Tailoring window once" })
    expect({ mining.kind, mining.detail, mining.title:find("^Gather ") ~= nil, mining.action.textKey })
      .toEqual({ "gather", "65-125", true, "ACTION_DIRECTIONS" })
    expect(P.NextStep.For("ALCHEMY")).toBeNil() -- not learned
    local byKey = {}
    for _, s in ipairs(P.NextStep.All()) do byKey[s.key] = s end
    expect({ byKey.TAILORING ~= nil, byKey.MINING ~= nil, byKey.TAILORING.rank }).toEqual({ true, true, 30 })
  end)

  it("says 300 is done", function()
    local top = P.NextStep.TOP
    P.NextStep.TOP = 118
    expect(P.NextStep.For("MINING").kind).toBe("done")
    P.NextStep.TOP = top
  end)

  it("sets a waypoint from the gathering step's button", function()
    local placed
    local set = ns.Services.Waypoints.Set
    ns.Services.Waypoints.Set = function(_, target, title) placed = { target.m, title } end
    P.NextStep.For("MINING").action.run()
    expect(placed ~= nil and placed[1] ~= nil).toBe(true)
    ns.Services.Waypoints.Set = set
  end)
end)

describe("Today page", function()
  it("is the window's first page and lists a row per step, the first button primary", function()
    ns.UI.MainFrame:Open()
    ctl.Advance(1)
    expect(ns.UI.MainFrame:GetPage()).toBe("Today")
    local view = P.Today:GetFrame()
    local rows = 0
    for _, row in ipairs(view.rows) do if row:IsShown() then rows = rows + 1 end end
    expect({ rows >= 2, view.rows[1].action.variant, view.rows[2].action.variant, view.empty:IsShown() })
      .toEqual({ true, "primary", "secondary", false })
    expect(view.tips[2]:GetText()).toContain("Shift + right-click")
    expect(ctl.errors).toEqual({})
  end)

  it("opens the profession's page from a row and shows what waits in the list", function()
    local view = P.Today:GetFrame()
    local row
    for _, r in ipairs(view.rows) do if r.step and r.step.key == "TAILORING" then row = r end end
    row:GetScript("OnClick")(row)
    expect(ns.UI.MainFrame:GetPage()).toBe("Prof:TAILORING")
    P.Queue:Add(2387, 5, 197, "Linen Cloak")
    ns.UI.MainFrame:ShowPage("Today")
    ctl.Advance(1)
    expect({ view.queue:IsShown(), view.queue.text:GetText() }).toEqual({ true, "1 recipe, 5 crafts" })
    view.openList:GetScript("OnClick")(view.openList, "LeftButton")
    local page = P.ProfPage:GetPage("TAILORING")
    expect({ ns.UI.MainFrame:GetPage(), page:GetTab(), page:GetPart() }).toEqual({ "Prof:TAILORING", "list", "queue" })
  end)

  it("writes itself in Turkish", function()
    ns.Locale:Set("trTR")
    ns.UI.MainFrame:ShowPage("Today")
    ctl.Advance(1)
    local view = P.Today:GetFrame()
    local titles = {}
    for _, r in ipairs(view.rows) do if r:IsShown() then titles[r.step.key] = r.title:GetText() end end
    expect({ view.title:GetText(), titles.TAILORING }).toEqual({ "Bugün", "Terzilik pencereni bir kez aç" })
    ns.Locale:Set("enUS")
  end)
end)

describe("Quick menu: the next step", function()
  local function fakeDesc(kind, text)
    local d = { kind = kind, text = text, items = {} }
    local function add(child) d.items[#d.items + 1] = child; return child end
    function d:CreateDivider() return add(fakeDesc("divider")) end
    function d:CreateTitle(t) return add(fakeDesc("title", t)) end
    function d:CreateButton(t, fn) local c = add(fakeDesc("button", t)); c.onClick = fn; return c end
    function d:CreateCheckbox(t) return add(fakeDesc("checkbox", t)) end
    function d:AddInitializer() end
    return d
  end

  it("sits right under Open window, before the switches, and its button opens or does the step", function()
    local root = fakeDesc("root")
    ns.UI.QuickMenu.Build(nil, root)
    local kinds = {}
    for i = 1, 4 do kinds[i] = root.items[i].kind .. ":" .. tostring(root.items[i].text) end
    expect({ kinds[1], kinds[3], kinds[4]:find("^title:Next step") ~= nil }).toEqual({ "title:CraftBuddy", "divider:nil", true })
    local line
    for _, item in ipairs(root.items) do
      if item.kind == "button" and item.text and item.text:find("^Tailoring: ") then line = item end
    end
    expect(line.text).toBe("Tailoring: Open your Tailoring window once")
    line.onClick()
    expect(ns.UI.MainFrame:GetPage()).toBe("Prof:TAILORING")
  end)
end)

describe("Opening the window (1.3.0-alpha.1 report)", function()
  it("starts a session on Today even when another page was left open, then goes back to the page left", function()
    local _, ctl2, ns2 = T.WoW.Boot({ globals = { UISpecialFrames = {} },
      savedVariables = { CraftBuddyDB = { window = { page = "Conveniences" } } } })
    ns2.UI.MainFrame:Open()
    expect(ns2.UI.MainFrame:GetPage()).toBe("Today")
    ns2.UI.MainFrame:ShowPage("Conveniences")
    ns2.UI.MainFrame:Close()
    ns2.UI.MainFrame:Open()
    expect(ns2.UI.MainFrame:GetPage()).toBe("Conveniences")
    expect(ctl2.errors).toEqual({})
  end)
end)
