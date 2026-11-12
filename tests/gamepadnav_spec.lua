-- UI/Shell/GamepadNav.lua (P22-7, docs/04-UI-UX.md §4.5c): the controller's buttons in the main window, off until
-- settings.gamepad is on; focus order, pressing, sliders, pages and closing.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local Nav, MF = ns.UI.GamepadNav, ns.UI.MainFrame
local Pure = Nav.Pure

describe("GamepadNav.Pure", function()
  it("maps the controller's buttons", function()
    expect({ Pure.Action("PADDUP"), Pure.Action("PAD1"), Pure.Action("PAD2"), Pure.Action("PADRSHOULDER"), Pure.Action("PAD5") })
      .toEqual({ "up", "press", "back", "pageNext", nil })
  end)

  it("orders controls: sidebar first, then top to bottom and left to right, else as found", function()
    local items = {
      { name = "row2", zone = 2, top = 300, left = 10, index = 1 },
      { name = "side", zone = 1, top = 100, left = 0, index = 2 },
      { name = "row1b", zone = 2, top = 400, left = 50, index = 3 },
      { name = "row1a", zone = 2, top = 401, left = 20, index = 4 },
      { name = "x", zone = 2, index = 5 }, { name = "y", zone = 2, index = 6 },
    }
    local names = {}
    for i, item in ipairs(Pure.Order(items)) do names[i] = item.name end
    expect({ names[1], names[2], names[3], names[4] }).toEqual({ "side", "row1a", "row1b", "row2" })
    local plain = Pure.Order({ { name = "x", zone = 2, index = 1 }, { name = "y", zone = 2, index = 2 } })
    expect({ plain[1].name, plain[2].name }).toEqual({ "x", "y" })
  end)

  it("steps within the list and stops at its ends; pages wrap around", function()
    expect({ Pure.Step(3, nil, 1), Pure.Step(3, nil, -1), Pure.Step(3, 2, 1), Pure.Step(3, 3, 1), Pure.Step(3, 1, -1), Pure.Step(0, nil, 1) })
      .toEqual({ 1, 3, 3, nil, nil, nil })
    local ids = { "A", "B", "C" }
    expect({ Pure.AdjacentPage(ids, "A", 1), Pure.AdjacentPage(ids, "A", -1), Pure.AdjacentPage(ids, "C", 1), Pure.AdjacentPage(ids, "?", 1) })
      .toEqual({ "B", "C", "A", "A" })
  end)
end)

describe("Gamepad navigation in the main window", function()
  local window

  it("stays out until switched on", function()
    MF:Open("Settings")
    window = MF:GetWindow()
    expect({ Nav:IsActive(), window:GetScript("OnGamePadButtonDown") }).toEqual({ false, nil })
  end)

  it("takes the buttons once switched on, moves the focus and presses", function()
    ns.DB:Set("settings.gamepad", true)
    expect({ Nav:IsActive(), window:GetScript("OnGamePadButtonDown") ~= nil }).toEqual({ true, true })
    local press = window:GetScript("OnGamePadButtonDown")
    press(window, "PADDDOWN")
    local first = Nav:GetFocus()
    -- a sidebar page first (the stub has no positions, so the order is the order they were made)
    expect({ first:GetParent() == window.sidebar, first.id ~= nil }).toEqual({ true, true })
    press(window, "PADDUP")
    expect(Nav:GetFocus() == first).toBe(true) -- the top stays
    press(window, "PADDDOWN")
    local second = Nav:GetFocus()
    expect(second ~= first).toBe(true)
    press(window, "PAD1")
    expect(ns.UI.Sidebar:GetSelected()).toBe(second.id)
  end)

  it("changes pages with the shoulders and wraps around", function()
    local items = ns.UI.Sidebar:GetItems()
    local press = window:GetScript("OnGamePadButtonDown")
    MF:Open(items[1].id)
    press(window, "PADRSHOULDER")
    expect(ns.UI.Sidebar:GetSelected()).toBe(items[2].id)
    press(window, "PADLSHOULDER")
    press(window, "PADLSHOULDER")
    expect(ns.UI.Sidebar:GetSelected()).toBe(items[#items].id)
  end)

  it("steps a slider with left and right", function()
    MF:Open("Settings")
    local controls, slider = Nav:Controls(), nil
    for _, c in ipairs(controls) do
      if c.slider and c.min == 80 and c.max == 130 then slider = c end -- the interface scale
    end
    expect(slider ~= nil).toBe(true)
    Nav:Focus(slider)
    local press = window:GetScript("OnGamePadButtonDown")
    local before = ns.DB:Get("settings.uiScale")
    press(window, "PADDRIGHT")
    expect(ns.DB:Get("settings.uiScale")).toBe(before + 0.05)
    press(window, "PADDLEFT")
    expect(ns.DB:Get("settings.uiScale")).toBe(before)
  end)

  it("closes the window with B and lets the buttons go", function()
    window:GetScript("OnGamePadButtonDown")(window, "PAD2")
    expect({ MF:IsShown(), Nav:IsActive(), window:GetScript("OnGamePadButtonDown") }).toEqual({ false, false, nil })
    MF:Open()
    expect(Nav:IsActive()).toBe(true)
    ns.DB:Set("settings.gamepad", false)
    expect(Nav:IsActive()).toBe(false)
    expect(#ctl.errors).toBe(0)
  end)
end)
