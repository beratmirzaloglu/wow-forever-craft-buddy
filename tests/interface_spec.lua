-- Interface module (P13-4, docs/18-FEATURE-INTERFACE.md, ADR-025): Logic.State and Logic.Active,
-- the bag bar and micro menu against fake client frames (alpha and mouse only, the pointer by
-- OnEnter and a short timer, combat and protected frames, Edit Mode, safe mode and the module),
-- /nestie debug interface, and the page in both languages.

local Logic
do
  local env = T.WoW.NewEnv()
  Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.Interface.Logic
end

describe("Interface.Logic", function()
  it("keeps a known mode and turns anything else into shown", function()
    expect({ Logic.NormalizeMode("hidden"), Logic.NormalizeMode("mouseover"), Logic.NormalizeMode("fade"), Logic.NormalizeMode(nil) })
      .toEqual({ "hidden", "mouseover", "shown", "shown" })
  end)

  it("says what a piece looks like: its own, hidden without clicks, or drawn under the mouse", function()
    expect(Logic.State({ mode = "shown" })).toEqual({ visible = true, mouse = true, touched = false })
    expect(Logic.State({ mode = "hidden" })).toEqual({ visible = false, mouse = false, touched = true })
    expect(Logic.State({ mode = "mouseover" })).toEqual({ visible = false, mouse = true, touched = true })
    expect(Logic.State({ mode = "mouseover", hovered = true })).toEqual({ visible = true, mouse = true, touched = true })
    expect(Logic.State({ mode = "hidden", editing = true })).toEqual({ visible = true, mouse = true, touched = false })
  end)

  it("is active only with the module on, out of safe mode, and some piece not shown", function()
    expect(Logic.Active(true, false, { bags = "shown", micro = "shown" })).toBe(false)
    expect(Logic.Active(true, false, { bags = "hidden" })).toBe(true)
    expect(Logic.Active(true, true, { bags = "hidden" })).toBe(false)
    expect(Logic.Active(false, false, { micro = "mouseover" })).toBe(false)
    expect(Logic.Active(true, false, nil)).toBe(false)
  end)
end)

---------------------------------------------------------------------------
-- A fake client: BagsBar with three buttons, MicroMenu with two, Edit Mode and EventRegistry.
---------------------------------------------------------------------------

local function start(opts)
  opts = opts or {}
  local s = { combat = false, over = {}, editing = false, callbacks = {} }
  local env, ctl = T.WoW.NewEnv({ globals = {
    UISpecialFrames = {},
    InCombatLockdown = function() return s.combat end,
    EventRegistry = { RegisterCallback = function(_, event, fn, owner) s.callbacks[event] = function() fn(owner) end end },
  } })
  -- A bar: its own alpha, buttons that take the mouse, IsMouseOver from s.over.
  local function bar(name, buttons, alpha)
    local root = env.CreateFrame("Frame", name, env.UIParent)
    root:SetAlpha(alpha or 1)
    root.buttons = {}
    for i = 1, buttons do
      local b = env.CreateFrame("Button", name .. "Button" .. i, root)
      b:EnableMouse(true)
      root.buttons[i] = b
    end
    function root:GetChildren() return unpack(self.buttons) end
    function root:IsMouseOver() return s.over[name] == true end
    return root
  end
  if opts.bags ~= false then bar("BagsBar", 3, 0.9) end
  if opts.micro ~= false then bar("MicroMenu", 2) end
  env.EditModeManagerFrame = env.CreateFrame("Frame", "EditModeManagerFrame")
  env.EditModeManagerFrame:Hide()
  env.NestieDB = { modules = { Interface = opts.saved } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "Nestie")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local Interface = ns.Modules.Interface
  local t = { s = s, ns = ns, ctl = ctl, env = env, Bars = Interface.Bars, M = Interface.Module }
  function t.set(piece, mode) ns.DB:Set("modules.Interface." .. piece, mode) end
  -- "alpha mouse mouse …": the bar's alpha and whether each button takes the mouse.
  function t.look(name)
    local root = env[name]
    local out = { ("%.1f"):format(root:GetAlpha()) }
    for _, b in ipairs(root.buttons) do out[#out + 1] = b:IsMouseEnabled() and "m" or "-" end
    return table.concat(out, " ")
  end
  function t.enter(name, i)
    local b = env[name].buttons[i or 1]
    s.over[name] = true
    local fn = b:GetScript("OnEnter")
    if fn then fn(b) end
  end
  function t.edit(open)
    if open then env.EditModeManagerFrame:Show() else env.EditModeManagerFrame:Hide() end
    s.callbacks[open and "EditMode.Enter" or "EditMode.Exit"]()
  end
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.NESTIE(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  return t
end

describe("Bag bar and micro menu", function()
  it("start shown and untouched: nothing hooked, nothing listened to", function()
    local t = start()
    expect({ t.look("BagsBar"), t.look("MicroMenu") }).toEqual({ "0.9 m m m", "1.0 m m" })
    expect({ t.Bars:State() }).toEqual({ false, false, false })
    expect(t.env.BagsBar.buttons[1]:GetScript("OnEnter")).toBeNil()
  end)

  it("hide a piece without clicks, and give its own alpha and mouse back", function()
    local t = start()
    t.set("bags", "hidden")
    expect({ t.look("BagsBar"), t.look("MicroMenu"), t.Bars:MutedCount("bags") }).toEqual({ "0.0 - - -", "1.0 m m", 3 })
    t.set("bags", "shown")
    expect({ t.look("BagsBar"), t.Bars:MutedCount("bags"), (t.Bars:State()) }).toEqual({ "0.9 m m m", 0, false })
  end)

  it("draw a mouseover piece when the pointer reaches a button and hide it once it has left", function()
    local t = start({ saved = { micro = "mouseover" } })
    expect(t.look("MicroMenu")).toBe("0.0 m m") -- keeps the mouse, so the pointer is noticed
    t.enter("MicroMenu", 2)
    local active, watching = t.Bars:State()
    expect({ t.look("MicroMenu"), active, watching }).toEqual({ "1.0 m m", true, true })
    t.ctl.Advance(0.2)
    expect(t.look("MicroMenu")).toBe("1.0 m m") -- still over it (between buttons)
    t.s.over.MicroMenu = false
    t.ctl.Advance(0.2)
    active, watching = t.Bars:State()
    expect({ t.look("MicroMenu"), watching }).toEqual({ "0.0 m m", false }) -- the timer stopped
    t.set("micro", "shown")
    t.enter("MicroMenu", 1) -- the hook stays but does nothing now
    expect({ t.look("MicroMenu"), (select(2, t.Bars:State())) }).toEqual({ "1.0 m m", false })
  end)

  it("leave protected buttons alone in combat and catch up after it", function()
    local t = start()
    local guarded = t.env.BagsBar.buttons[2]
    function guarded:IsProtected() return true end
    t.s.combat = true
    t.set("bags", "hidden")
    expect(t.look("BagsBar")).toBe("0.0 - m -") -- alpha changes in combat, the protected mouse waits
    t.s.combat = false
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(t.look("BagsBar")).toBe("0.0 - - -")
  end)

  it("show everything while Edit Mode is open", function()
    local t = start({ saved = { bags = "hidden", micro = "mouseover" } })
    t.edit(true)
    expect({ t.look("BagsBar"), t.look("MicroMenu"), (select(3, t.Bars:State())) }).toEqual({ "0.9 m m m", "1.0 m m", true })
    t.edit(false)
    expect({ t.look("BagsBar"), t.look("MicroMenu") }).toEqual({ "0.0 - - -", "0.0 m m" })
  end)

  it("give everything back in safe mode and with the module off", function()
    local t = start({ saved = { bags = "hidden", micro = "hidden" } })
    t.ns.Integrations:SetSafeMode(true)
    expect({ t.look("BagsBar"), t.look("MicroMenu"), (t.Bars:State()) }).toEqual({ "0.9 m m m", "1.0 m m", false })
    t.ns.Integrations:SetSafeMode(false)
    expect(t.look("BagsBar")).toBe("0.0 - - -")
    t.ns.ModuleManager:SetEnabled("Interface", false)
    expect({ t.look("BagsBar"), t.look("MicroMenu") }).toEqual({ "0.9 m m m", "1.0 m m" })
    expect(t.ctl.errors).toEqual({})
  end)

  it("take the container when the client has no MicroMenu frame, and skip a missing bag bar", function()
    local t = start({ bags = false, micro = false })
    local container = t.env.CreateFrame("Frame", "MicroMenuContainer", t.env.UIParent)
    t.set("micro", "hidden")
    t.set("bags", "hidden")
    expect({ container:GetAlpha(), select(2, t.Bars:FrameOf("micro")), t.Bars:FrameOf("bags") })
      .toEqual({ 0, "MicroMenuContainer", nil })
    expect(t.ctl.errors).toEqual({})
  end)

  it("are explained by /nestie debug interface", function()
    local t = start({ micro = false, saved = { bags = "mouseover" } })
    local out = t.run("debug interface")
    expect(out).toContain("Bag bar: frame BagsBar · mode On hover · buttons without mouse: 0")
    expect(out).toContain("Micro menu: frame none · mode Shown")
    expect(out).toContain("Looked for: MicroMenu, MicroMenuContainer")
    expect(out).toContain("Nestie holds the bars: yes · watching the pointer: no · Edit Mode open: no")
  end)
end)

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

describe("Interface page", function()
  local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
  local MF = ns.UI.MainFrame
  local Interface = ns.Modules.Interface
  local M = Interface.Module

  local function fire(frame, script, ...)
    return frame:GetScript(script)(frame, ...)
  end
  local function settle() ctl.Advance(0) end
  local function row(card, labelKey)
    for _, r in ipairs(card.rows) do
      if r.def.labelKey == labelKey then return r end
    end
  end
  local function texts(card)
    local out = {}
    for _, r in ipairs(card.rows) do
      if r:IsShown() and r.label then out[#out + 1] = r.label:GetText() end
    end
    return out
  end

  -- Picks a mode from a piece's dropdown (1 shown, 2 on hover, 3 hidden in combat, 4 hidden).
  local function pick(card, labelKey, index)
    local dd = row(card, labelKey).control
    fire(dd, "OnClick", "LeftButton")
    fire(dd.menu:GetItemRows()[index], "OnClick", "LeftButton")
  end

  local page, bars, minimap

  it("is a UTILITY page: the bars and the minimap's buttons, each with a mode", function()
    MF:Open("Interface")
    page = Interface.Page:GetFrame()
    bars, minimap = page:GetCard("bars"), page:GetCard("minimap")
    expect({ page.title:GetText(), page.subtitle:GetText(), bars.overline:GetText(), minimap.overline:GetText() })
      .toEqual({ "Game bars", "Tidy up the game's own bars", "BARS", "MINIMAP" })
    expect(texts(bars)).toEqual({ "Bag bar", "Micro menu", "XP and reputation bar", "Quest tracker", "Edit Mode shows everything" })
    expect(texts(minimap)).toEqual({ "Zoom buttons", "Clock", "Calendar button", "The tracking button stays" })
    expect(row(bars, "INTERFACE_PIECE_BAGS").control.label:GetText()).toBe("Shown")
    expect(ns.UI.Sidebar:GetSelected()).toBe("Screen") -- a tab of the Screen hub
  end)

  it("writes the mode a dropdown picks", function()
    pick(bars, "INTERFACE_PIECE_BAGS", 4)
    pick(bars, "INTERFACE_PIECE_MICRO", 2)
    pick(bars, "INTERFACE_PIECE_TRACKER", 3)
    pick(minimap, "INTERFACE_PIECE_CLOCK", 4)
    settle()
    expect({ M.db.bags, M.db.micro, M.db.tracker, M.db.clock }).toEqual({ "hidden", "mouseover", "combat", "hidden" })
    expect(row(bars, "INTERFACE_PIECE_TRACKER").control.label:GetText()).toBe("Hidden in combat")
    for _, piece in ipairs({ "bags", "micro", "tracker", "clock" }) do ns.DB:Set("modules.Interface." .. piece, "shown") end
    settle()
  end)

  it("names an addon that can hide these bars too", function()
    ctl.loadedAddons.ForeverPlus = true
    ctl.Fire("ADDON_LOADED", "ForeverPlus")
    settle()
    expect(row(bars, "CONV_OTHER_ADDON").desc:GetText())
      .toBe("ForeverPlus can hide these bars as well. Set them in one addon only, or the two fight over the bar.")
    ctl.loadedAddons.ForeverPlus = nil
    ctl.Fire("ADDON_LOADED", "Other")
    settle()
    expect(row(bars, "CONV_OTHER_ADDON"):IsShown()).toBe(false)
  end)

  it("writes everything in Turkish at once", function()
    ns.Locale:Set("trTR")
    settle()
    expect({ page.title:GetText(), bars.overline:GetText() }).toEqual({ "Oyun çubukları", "ÇUBUKLAR" })
    expect(texts(bars)).toEqual({ "Çanta çubuğu", "Mikro menü", "XP ve itibar çubuğu", "Görev takipçisi", "Edit Mode'da hepsi görünür" })
    ns.Locale:Set("enUS")
    settle()
    expect(ctl.errors).toEqual({})
  end)
end)

describe("More pieces and hidden in combat (P14-5)", function()
  it("hides a piece made of two frames, found under nested names, in combat only", function()
    local t = start({ bags = false, micro = false })
    local env = t.env
    local main = env.CreateFrame("Frame", "MainStatusTrackingBarContainer", env.UIParent)
    local second = env.CreateFrame("Frame", "SecondaryStatusTrackingBarContainer", env.UIParent)
    env.Minimap = env.CreateFrame("Frame", nil, env.UIParent)
    env.Minimap.ZoomIn = env.CreateFrame("Button", nil, env.Minimap)
    env.Minimap.ZoomOut = env.CreateFrame("Button", nil, env.Minimap)
    t.set("xpbar", "combat")
    t.set("zoom", "hidden")
    expect({ main:GetAlpha(), second:GetAlpha(), env.Minimap.ZoomIn:GetAlpha(), env.Minimap.ZoomOut:GetAlpha() })
      .toEqual({ 1, 1, 0, 0 })
    t.s.combat = true
    t.ctl.Fire("PLAYER_REGEN_DISABLED")
    expect({ main:GetAlpha(), second:GetAlpha() }).toEqual({ 0, 0 })
    t.s.combat = false
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect({ main:GetAlpha(), second:GetAlpha() }).toEqual({ 1, 1 })
    expect(select(2, t.Bars:FrameOf("zoom"))).toBe("Minimap.ZoomIn, Minimap.ZoomOut")
    t.set("xpbar", "shown")
    t.s.combat = true
    t.ctl.Fire("PLAYER_REGEN_DISABLED")
    expect(main:GetAlpha()).toBe(1) -- shown again: combat changes nothing
    expect(t.ctl.errors).toEqual({})
  end)

  it("lists every name a missing piece was looked for", function()
    local t = start({ bags = false, micro = false })
    local out = t.run("debug interface")
    expect(out).toContain("XP and reputation bar: frame none")
    expect(out).toContain("Looked for: MainStatusTrackingBarContainer, StatusTrackingBarManager, SecondaryStatusTrackingBarContainer")
  end)
end)

describe("Quest tracker frames that come later (game test, 2026-10-23)", function()
  it("hooks the modules and quest blocks the client adds after login, and mutes them while hidden", function()
    local t = start({ bags = false, micro = false })
    local env = t.env
    local otf = env.CreateFrame("Frame", "ObjectiveTrackerFrame", env.UIParent)
    otf.kids = {}
    function otf:GetChildren() return unpack(self.kids) end
    function otf:IsMouseOver() return t.s.over.tracker == true end
    function otf:AddModule(module) self.kids[#self.kids + 1] = module end
    t.set("tracker", "mouseover")
    expect(otf:GetAlpha()).toBe(0)
    -- After login the client adds the quest module, then a quest block that takes the mouse.
    local module = env.CreateFrame("Frame", "QuestObjectiveTracker", otf)
    module.kids = {}
    function module:GetChildren() return unpack(self.kids) end
    function module:AddBlock(block) self.kids[#self.kids + 1] = block end
    otf:AddModule(module)
    t.ctl.Advance(0)
    local block = env.CreateFrame("Button", nil, module)
    block:EnableMouse(true)
    module:AddBlock(block)
    expect(block:GetScript("OnEnter")).toBeNil() -- a frame later, never inside the client's call
    t.ctl.Advance(0)
    t.s.over.tracker = true
    block:GetScript("OnEnter")(block)
    expect(otf:GetAlpha()).toBe(1)
    t.s.over.tracker = false
    t.ctl.Advance(0.2)
    expect(otf:GetAlpha()).toBe(0)
    -- Hidden: a block added later gives up the mouse too.
    t.set("tracker", "hidden")
    local second = env.CreateFrame("Button", nil, module)
    second:EnableMouse(true)
    module:AddBlock(second)
    t.ctl.Advance(0)
    expect({ block:IsMouseEnabled(), second:IsMouseEnabled() }).toEqual({ false, false })
    t.set("tracker", "shown")
    expect({ otf:GetAlpha(), block:IsMouseEnabled(), second:IsMouseEnabled() }).toEqual({ 1, true, true })
    expect(t.ctl.errors).toEqual({})
  end)
end)
