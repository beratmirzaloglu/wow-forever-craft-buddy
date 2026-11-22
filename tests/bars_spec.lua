-- Game bars (Modules/Conveniences/Bars.lua, docs/13 §Oyun çubukları, ADR-025, ADR-084): Logic.BarState and
-- Logic.BarsActive, the stance, pet and bag bars and the micro menu against fake client frames (alpha and mouse only,
-- the pointer by OnEnter and a short timer, combat and protected frames, Edit Mode, safe mode, the card switch and the
-- module), the client setting a bar's alpha itself (user report 2026-11-15), /craftbuddy debug bars, and the card in
-- both languages.

local Logic
do
  local env = T.WoW.NewEnv()
  Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.Conveniences.Logic
end

describe("Conveniences.Logic: game bars", function()
  it("makes every action bar follow All action bars unless it is each on its own", function()
    local modes, linked = Logic.BarModes({ action1 = "hidden", action2 = "combat", stance = "hidden" })
    expect({ modes.action1, modes.action2, modes.action3, modes.stance, linked }).toEqual({ "hidden", "combat", "shown", "hidden", false })
    modes, linked = Logic.BarModes({ actionAll = "mouseover", action1 = "hidden", stance = "hidden" })
    expect({ modes.action1, modes.action8, modes.stance, linked }).toEqual({ "mouseover", "mouseover", "hidden", true })
    expect({ Logic.ActionAllMode(nil), Logic.ActionAllMode("odd"), Logic.ActionAllMode("hidden") }).toEqual({ "separate", "separate", "hidden" })
  end)

  it("keeps a known mode and turns anything else into shown", function()
    expect({ Logic.BarMode("hidden"), Logic.BarMode("mouseover"), Logic.BarMode("fade"), Logic.BarMode(nil) })
      .toEqual({ "hidden", "mouseover", "shown", "shown" })
  end)

  it("says what a piece looks like: its own, hidden without clicks, or drawn under the mouse", function()
    expect(Logic.BarState({ mode = "shown" })).toEqual({ visible = true, mouse = true, touched = false })
    expect(Logic.BarState({ mode = "hidden" })).toEqual({ visible = false, mouse = false, touched = true })
    expect(Logic.BarState({ mode = "mouseover" })).toEqual({ visible = false, mouse = true, touched = true })
    expect(Logic.BarState({ mode = "mouseover", hovered = true })).toEqual({ visible = true, mouse = true, touched = true })
    expect(Logic.BarState({ mode = "combat", inCombat = true })).toEqual({ visible = false, mouse = true, touched = true })
    expect(Logic.BarState({ mode = "hidden", editing = true })).toEqual({ visible = true, mouse = true, touched = false })
  end)

  it("is active only with the card on, out of safe mode, and some piece not shown", function()
    expect(Logic.BarsActive(true, false, { bags = "shown", micro = "shown" })).toBe(false)
    expect(Logic.BarsActive(true, false, { stance = "hidden" })).toBe(true)
    expect(Logic.BarsActive(true, true, { bags = "hidden" })).toBe(false)
    expect(Logic.BarsActive(false, false, { micro = "mouseover" })).toBe(false)
    expect(Logic.BarsActive(true, false, nil)).toBe(false)
    expect({ Logic.BarAlpha(false, 0.8), Logic.BarAlpha(true, 0.8), Logic.BarAlpha(true, nil) }).toEqual({ 0, 0.8, 1 })
  end)
end)

---------------------------------------------------------------------------
-- A fake client: StanceBar (protected buttons), PetActionBar, BagsBar, MicroMenu, Edit Mode and EventRegistry.
---------------------------------------------------------------------------

local function start(opts)
  opts = opts or {}
  local s = { combat = false, over = {}, callbacks = {} }
  local env, ctl = T.WoW.NewEnv({ globals = {
    UISpecialFrames = {},
    InCombatLockdown = function() return s.combat end,
    EventRegistry = { RegisterCallback = function(_, event, fn, owner) s.callbacks[event] = function() fn(owner) end end },
  } })
  -- A bar: its own alpha, buttons that take the mouse, IsMouseOver from s.over.
  local function bar(name, buttons, alpha, protected)
    local root = env.CreateFrame("Frame", name, env.UIParent)
    root:SetAlpha(alpha or 1)
    root.buttons = {}
    for i = 1, buttons do
      local b = env.CreateFrame("Button", name .. "Button" .. i, root)
      b:EnableMouse(true)
      if protected then function b:IsProtected() return true end end
      root.buttons[i] = b
    end
    function root:GetChildren() return unpack(self.buttons) end
    function root:IsMouseOver() return s.over[name] == true end
    return root
  end
  if opts.stance ~= false then bar("StanceBar", 3, 1, true) end
  if opts.pet ~= false then bar("PetActionBar", 2, 1, true) end
  if opts.bags ~= false then bar("BagsBar", 3, 0.9) end
  if opts.micro ~= false then bar("MicroMenu", 2) end
  for _, name in ipairs(opts.actionBars or {}) do bar(name, 4, 1, true) end
  env.EditModeManagerFrame = env.CreateFrame("Frame", "EditModeManagerFrame")
  env.EditModeManagerFrame:Hide()
  local saved = opts.saved
  if saved then saved.enabled = saved.enabled ~= false end
  env.CraftBuddyDB = { modules = { Conveniences = { bars = saved } } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local Conveniences = ns.Modules.Conveniences
  local t = { s = s, ns = ns, ctl = ctl, env = env, Bars = Conveniences.Bars, M = Conveniences.Module }
  function t.set(piece, mode) t.M:Write("bars." .. piece, mode) end
  -- Switches the card on and sets a piece.
  function t.mode(piece, mode)
    t.set("enabled", true)
    t.set(piece, mode)
  end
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
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  return t
end

describe("Game bars", function()
  it("start shown and untouched: nothing hooked, nothing listened to", function()
    local t = start()
    expect({ t.look("StanceBar"), t.look("BagsBar"), t.look("MicroMenu") }).toEqual({ "1.0 m m m", "0.9 m m m", "1.0 m m" })
    expect({ t.Bars:State() }).toEqual({ false, false, false })
    expect(t.env.BagsBar.buttons[1]:GetScript("OnEnter")).toBeNil()
  end)

  it("touch nothing while the card is off, whatever a piece's mode", function()
    local t = start()
    t.set("bags", "hidden")
    expect({ t.look("BagsBar"), (t.Bars:State()) }).toEqual({ "0.9 m m m", false })
    t.set("enabled", true)
    expect(t.look("BagsBar")).toBe("0.0 - - -")
    t.set("enabled", false)
    expect(t.look("BagsBar")).toBe("0.9 m m m")
  end)

  it("hide a piece without clicks, and give its own alpha and mouse back", function()
    local t = start()
    t.mode("bags", "hidden")
    expect({ t.look("BagsBar"), t.look("MicroMenu"), t.Bars:MutedCount("bags") }).toEqual({ "0.0 - - -", "1.0 m m", 3 })
    t.set("bags", "shown")
    expect({ t.look("BagsBar"), t.Bars:MutedCount("bags"), (t.Bars:State()) }).toEqual({ "0.9 m m m", 0, false })
  end)

  it("hide the stance and pet bars, their buttons without clicks out of combat", function()
    local t = start()
    t.mode("stance", "hidden")
    t.set("pet", "hidden")
    expect({ t.look("StanceBar"), t.look("PetActionBar") }).toEqual({ "0.0 - - -", "0.0 - -" })
    t.set("stance", "mouseover")
    expect(t.look("StanceBar")).toBe("0.0 m m m")
    t.enter("StanceBar", 3)
    expect(t.look("StanceBar")).toBe("1.0 m m m")
    expect(t.ctl.errors).toEqual({})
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

  it("stay hidden when the client sets a bar's alpha itself (user report 2026-11-15)", function()
    local t = start({ saved = { micro = "mouseover", bags = "hidden" } })
    -- Edit Mode lays the bars out again after a loading screen, or its opacity setting changes.
    t.env.MicroMenu:SetAlpha(1)
    t.env.BagsBar:SetAlpha(0.7)
    expect({ t.look("MicroMenu"), t.look("BagsBar") }).toEqual({ "0.0 m m", "0.0 - - -" })
    -- The client's alpha is the bar's own now: it is drawn at it under the mouse and given back with it.
    t.enter("MicroMenu", 1)
    expect(t.look("MicroMenu")).toBe("1.0 m m")
    t.env.MicroMenu:SetAlpha(0.6) -- while drawn, the client's value stays
    expect(t.look("MicroMenu")).toBe("0.6 m m")
    t.s.over.MicroMenu = false
    t.ctl.Advance(0.2)
    expect(t.look("MicroMenu")).toBe("0.0 m m")
    t.set("bags", "shown")
    expect(t.look("BagsBar")).toBe("0.7 m m m")
    t.set("enabled", false)
    expect(t.look("MicroMenu")).toBe("0.6 m m")
    t.env.MicroMenu:SetAlpha(1) -- the hook stays but does nothing while off
    expect(t.look("MicroMenu")).toBe("1.0 m m")
    expect(t.ctl.errors).toEqual({})
  end)

  it("lay the bars out again after a loading screen", function()
    local t = start({ saved = { bags = "hidden" } })
    t.env.BagsBar.__alpha = 1 -- changed without SetAlpha (an animation)
    t.ctl.Fire("PLAYER_ENTERING_WORLD")
    expect(t.look("BagsBar")).toBe("0.0 - - -")
  end)

  it("leave protected buttons alone in combat and catch up after it", function()
    local t = start()
    local guarded = t.env.BagsBar.buttons[2]
    function guarded:IsProtected() return true end
    t.s.combat = true
    t.mode("bags", "hidden")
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
    t.env.MicroMenu.__alpha = 1 -- the client lays the bar out after the callback
    t.ctl.Advance(0)
    expect(t.look("MicroMenu")).toBe("0.0 m m")
  end)

  it("give everything back in safe mode and with the module off", function()
    local t = start({ saved = { bags = "hidden", micro = "hidden" } })
    t.ns.Integrations:SetSafeMode(true)
    expect({ t.look("BagsBar"), t.look("MicroMenu"), (t.Bars:State()) }).toEqual({ "0.9 m m m", "1.0 m m", false })
    t.ns.Integrations:SetSafeMode(false)
    expect(t.look("BagsBar")).toBe("0.0 - - -")
    t.ns.ModuleManager:SetEnabled("Conveniences", false)
    expect({ t.look("BagsBar"), t.look("MicroMenu") }).toEqual({ "0.9 m m m", "1.0 m m" })
    expect(t.ctl.errors).toEqual({})
  end)

  it("take the container when the client has no MicroMenu frame, and skip a missing bag bar", function()
    local t = start({ bags = false, micro = false })
    local container = t.env.CreateFrame("Frame", "MicroMenuContainer", t.env.UIParent)
    t.mode("micro", "hidden")
    t.set("bags", "hidden")
    expect({ container:GetAlpha(), select(2, t.Bars:FrameOf("micro")), t.Bars:FrameOf("bags") })
      .toEqual({ 0, "MicroMenuContainer", nil })
    expect(t.ctl.errors).toEqual({})
  end)

  it("are explained by /craftbuddy debug bars", function()
    local t = start({ micro = false, saved = { bags = "mouseover" } })
    local out = t.run("debug bars")
    expect(out).toContain("Stance bar: frame StanceBar · mode Shown · buttons without mouse: 0")
    expect(out).toContain("Bag bar: frame BagsBar · mode On hover · buttons without mouse: 0")
    expect(out).toContain("Micro menu: frame none · mode Shown")
    expect(out).toContain("Looked for: MicroMenu, MicroMenuContainer")
    expect(out).toContain("CraftBuddy holds the bars: yes · watching the pointer: no · Edit Mode open: no")
  end)
end)

describe("Game bars: more pieces and hidden in combat", function()
  it("hides a piece made of two frames, found under nested names, in combat only", function()
    local t = start({ bags = false, micro = false })
    local env = t.env
    local mainRoot = env.CreateFrame("Frame", "MainStatusTrackingBarContainer", env.UIParent)
    local secondRoot = env.CreateFrame("Frame", "SecondaryStatusTrackingBarContainer", env.UIParent)
    -- The XP bar is held by what is inside its containers (Bars.INNER): here one bar in each.
    local main = env.CreateFrame("StatusBar", nil, mainRoot)
    local second = env.CreateFrame("StatusBar", nil, secondRoot)
    env.Minimap = env.CreateFrame("Frame", nil, env.UIParent)
    env.Minimap.ZoomIn = env.CreateFrame("Button", nil, env.Minimap)
    env.Minimap.ZoomOut = env.CreateFrame("Button", nil, env.Minimap)
    t.mode("xpbar", "combat")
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
    expect({ mainRoot:GetAlpha(), secondRoot:GetAlpha() }).toEqual({ 1, 1 })
    expect(t.ctl.errors).toEqual({})
  end)

  it("keeps the XP bar hidden while the client fades its container in and out (user reports 2026-11-19)", function()
    local t = start({ bags = false, micro = false })
    local env = t.env
    -- The client's container: alpha 0 until its FadeInAnimation (an Alpha animation, no SetAlpha call) brings it up.
    local container = env.CreateFrame("Frame", "MainStatusTrackingBarContainer", env.UIParent)
    container:SetAlpha(0)
    local art = container:CreateTexture()
    local xp = env.CreateFrame("StatusBar", nil, container)
    local rep = env.CreateFrame("StatusBar", nil, container)
    xp:EnableMouse(true)
    function container:IsMouseOver() return t.s.over.MainStatusTrackingBarContainer == true end
    local hooks = {}
    local fadeIn = { HookScript = function(_, script, fn) hooks[#hooks + 1] = { script, fn } end }
    function container:GetAnimationGroups() return fadeIn end
    -- What the animation does: alpha set without SetAlpha, then OnFinished.
    local function fade(alpha)
      container.__alpha = alpha
      for _, h in ipairs(hooks) do if h[1] == "OnFinished" then h[2](fadeIn) end end
    end
    local function looks() return { container:GetAlpha(), art:GetAlpha(), xp:GetAlpha(), rep:GetAlpha() } end
    t.mode("xpbar", "hidden")
    expect(looks()).toEqual({ 0, 0, 0, 0 })
    fade(1)
    expect(looks()).toEqual({ 0, 0, 0, 0 })
    -- While the fade plays (before OnFinished) only the container's alpha moves: what is inside stays hidden.
    container.__alpha = 0.5
    expect({ art:GetAlpha(), xp:GetAlpha(), rep:GetAlpha() }).toEqual({ 0, 0, 0 })
    fade(1)
    t.ctl.Fire("PLAYER_ENTERING_WORLD")
    expect({ container:GetAlpha(), xp:GetAlpha(), xp:IsMouseEnabled() }).toEqual({ 0, 0, false })
    expect(t.run("debug bars")).toContain("  MainStatusTrackingBarContainer: alpha 0.00 · 2 frames inside")
    -- On hover: drawn at the client's own alpha (its fade's end) while the pointer is over it, gone after.
    t.set("xpbar", "mouseover")
    t.s.over.MainStatusTrackingBarContainer = true
    xp:GetScript("OnEnter")(xp)
    expect(looks()).toEqual({ 1, 1, 1, 1 })
    t.s.over.MainStatusTrackingBarContainer = nil
    t.ctl.Advance(t.Bars.WATCH)
    fade(1)
    expect(looks()).toEqual({ 0, 0, 0, 0 })
    t.set("xpbar", "shown")
    expect(looks()).toEqual({ 1, 1, 1, 1 })
    expect(t.ctl.errors).toEqual({})
  end)

  it("hooks the quest tracker's modules and blocks the client adds after login, and mutes them while hidden", function()
    local t = start({ bags = false, micro = false })
    local env = t.env
    local otf = env.CreateFrame("Frame", "ObjectiveTrackerFrame", env.UIParent)
    otf.kids = {}
    function otf:GetChildren() return unpack(self.kids) end
    function otf:IsMouseOver() return t.s.over.tracker == true end
    function otf:AddModule(module) self.kids[#self.kids + 1] = module end
    t.mode("tracker", "mouseover")
    expect(otf:GetAlpha()).toBe(0)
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

---------------------------------------------------------------------------
-- The card on the Conveniences page
---------------------------------------------------------------------------

describe("Game bars: action bars (ADR-091)", function()
  it("sets each action bar on its own, the main bar under its old name too", function()
    local t = start({ actionBars = { "MainMenuBar", "MultiBarBottomLeft", "MultiBarRight" } })
    t.mode("action1", "mouseover")
    t.set("action2", "hidden")
    expect({ t.look("MainMenuBar"), t.look("MultiBarBottomLeft"), t.look("MultiBarRight") })
      .toEqual({ "0.0 m m m m", "0.0 - - - -", "1.0 m m m m" })
    expect(select(2, t.Bars:FrameOf("action1"))).toBe("MainMenuBar")
    t.enter("MainMenuBar", 2)
    expect(t.look("MainMenuBar")).toBe("1.0 m m m m")
    t.s.over.MainMenuBar = nil
    t.ctl.Advance(t.Bars.WATCH)
    expect(t.look("MainMenuBar")).toBe("0.0 m m m m")
    t.set("action2", "shown")
    t.set("action1", "shown")
    expect({ t.look("MainMenuBar"), t.look("MultiBarBottomLeft") }).toEqual({ "1.0 m m m m", "1.0 m m m m" })
    expect(t.ctl.errors).toEqual({})
  end)

  it("shows and hides all action bars together while All action bars is on hover", function()
    local t = start({ actionBars = { "MainMenuBar", "MultiBarBottomLeft", "MultiBarRight" } })
    t.mode("action2", "hidden") -- its own mode, overridden while linked
    t.set("actionAll", "mouseover")
    local function looks() return { t.look("MainMenuBar"), t.look("MultiBarBottomLeft"), t.look("MultiBarRight") } end
    expect(looks()).toEqual({ "0.0 m m m m", "0.0 m m m m", "0.0 m m m m" })
    t.enter("MultiBarRight", 3)
    expect(looks()).toEqual({ "1.0 m m m m", "1.0 m m m m", "1.0 m m m m" })
    -- The pointer moves from one bar to another: all stay drawn.
    t.s.over.MultiBarRight = nil
    t.s.over.MainMenuBar = true
    t.ctl.Advance(t.Bars.WATCH)
    expect(looks()).toEqual({ "1.0 m m m m", "1.0 m m m m", "1.0 m m m m" })
    t.s.over.MainMenuBar = nil
    t.ctl.Advance(t.Bars.WATCH)
    expect(looks()).toEqual({ "0.0 m m m m", "0.0 m m m m", "0.0 m m m m" })
    expect(select(1, t.Bars:State())).toBe(true)
    expect(select(2, t.Bars:State())).toBe(false) -- the pointer timer stopped
    -- Each on its own again: every bar its own mode.
    t.set("actionAll", "separate")
    expect(looks()).toEqual({ "1.0 m m m m", "0.0 - - - -", "1.0 m m m m" })
    t.set("action1", "mouseover")
    t.enter("MainMenuBar", 1)
    expect({ t.look("MainMenuBar"), t.look("MultiBarRight") }).toEqual({ "1.0 m m m m", "1.0 m m m m" })
    expect(t.ctl.errors).toEqual({})
  end)

  it("takes MainActionBar before MainMenuBar, and skips a bar the client does not have", function()
    local t = start({ actionBars = { "MainActionBar", "MainMenuBar" } })
    t.mode("action1", "hidden")
    t.set("action8", "hidden")
    expect({ t.look("MainActionBar"), t.look("MainMenuBar"), t.Bars:FrameOf("action8") })
      .toEqual({ "0.0 - - - -", "1.0 m m m m", nil })
    expect(t.run("debug bars")).toContain("Looked for: MultiBar7")
    expect(t.ctl.errors).toEqual({})
  end)

  it("leaves the taxi's Request Stop button drawn and clickable while the main bar is hidden or on hover", function()
    local t = start({ actionBars = { "MainActionBar" } })
    local bar, env = t.env.MainActionBar, t.env
    local leave = env.CreateFrame("Button", "MainMenuBarVehicleLeaveButton", bar)
    leave:EnableMouse(true)
    local ignoring = false
    function leave:SetIgnoreParentAlpha(on) ignoring = on end
    function leave:IsIgnoringParentAlpha() return ignoring end
    table.insert(bar.buttons, leave)
    t.mode("action1", "hidden")
    expect({ t.look("MainActionBar"), ignoring }).toEqual({ "0.0 - - - - m", true }) -- the bar hidden, not the button
    t.set("action1", "mouseover")
    expect({ t.look("MainActionBar"), ignoring }).toEqual({ "0.0 m m m m m", true })
    t.set("action1", "shown")
    expect({ t.look("MainActionBar"), ignoring }).toEqual({ "1.0 m m m m m", false }) -- given back
    expect(t.ctl.errors).toEqual({})
  end)

  it("keeps an action bar's buttons clickable when hidden in combat, and catches up its mouse after it", function()
    local t = start({ actionBars = { "MultiBarBottomRight" } })
    t.s.combat = true
    t.mode("action3", "hidden")
    expect(t.look("MultiBarBottomRight")).toBe("0.0 m m m m")
    t.s.combat = false
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(t.look("MultiBarBottomRight")).toBe("0.0 - - - -")
    expect(t.ctl.errors).toEqual({})
  end)
end)

describe("Game bars card", function()
  local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
  local MF = ns.UI.MainFrame
  local Conveniences = ns.Modules.Conveniences
  local M = Conveniences.Module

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

  local card

  it("is a Game card on the Conveniences page with every piece and its mode", function()
    MF:Open("Conveniences")
    Conveniences.Page:GetFrame():SelectTab("CONV_SECTION_GAME") -- the Interface tab (QoL's tabs, 2026-11-22)
    card = Conveniences.Page:GetFrame():GetCard("bars")
    M:Write("bars.enabled", true)
    settle()
    expect(card.headTitle:GetText()).toBe("Game bars")
    expect(texts(card)).toEqual({ "Stance bar", "Pet bar", "Bag bar", "Micro menu", "XP and reputation bar", "Quest tracker",
      "Minimap zoom buttons", "Clock", "Calendar button", "Edit Mode shows everything" })
    expect(row(card, "CONV_BARS_STANCE").control.label:GetText()).toBe("Shown")
  end)

  it("writes the mode a dropdown picks", function()
    pick(card, "CONV_BARS_STANCE", 4)
    pick(card, "CONV_BARS_PET", 2)
    pick(card, "CONV_BARS_MICRO", 3)
    settle()
    local db = M:Settings().bars
    expect({ db.stance, db.pet, db.micro }).toEqual({ "hidden", "mouseover", "combat" })
    expect(row(card, "CONV_BARS_MICRO").control.label:GetText()).toBe("Hidden in combat")
    for _, piece in ipairs({ "stance", "pet", "micro" }) do M:Write("bars." .. piece, "shown") end
    settle()
  end)

  it("lists only the action bars the client has, each with its own dropdown", function()
    env.CreateFrame("Frame", "MainMenuBar", env.UIParent)
    env.CreateFrame("Frame", "MultiBarBottomLeft", env.UIParent)
    M:Write("bars.enabled", false)
    M:Write("bars.enabled", true)
    settle()
    local shown = texts(card)
    expect({ shown[1], shown[2], shown[3], shown[4] }).toEqual({ "All action bars", "Action Bar 1", "Action Bar 2", "Stance bar" })
    pick(card, "CONV_BARS_ACTION2", 2)
    settle()
    expect({ M:Settings().bars.action1, M:Settings().bars.action2 }).toEqual({ "shown", "mouseover" })
    M:Write("bars.action2", "shown")
    settle()
  end)

  it("locks every action bar's row to the mode All action bars picks, and frees them on Each on its own", function()
    expect(row(card, "CONV_BARS_ACTIONALL").control.label:GetText()).toBe("Each on its own")
    M:Write("bars.action1", "hidden")
    pick(card, "CONV_BARS_ACTIONALL", 3) -- On hover
    settle()
    local a1, a2 = row(card, "CONV_BARS_ACTION1").control, row(card, "CONV_BARS_ACTION2").control
    expect({ M:Settings().bars.actionAll, a1.label:GetText(), a2.label:GetText(), a1.enabled, a2.enabled })
      .toEqual({ "mouseover", "On hover", "On hover", false, false })
    expect(row(card, "CONV_BARS_STANCE").control.enabled).toBe(true)
    pick(card, "CONV_BARS_ACTIONALL", 1)
    settle()
    expect({ a1.label:GetText(), a2.label:GetText(), a1.enabled }).toEqual({ "Hidden", "Shown", true })
    M:Write("bars.action1", "shown")
    settle()
  end)

  it("names an addon that can hide these bars too", function()
    ctl.loadedAddons.Bartender4 = true
    ctl.Fire("ADDON_LOADED", "Bartender4")
    settle()
    expect(row(card, "CONV_OTHER_ADDON").desc:GetText())
      .toBe("Bartender4 can hide these bars as well. Set them in one addon only, or the two fight over the bar.")
    ctl.loadedAddons.Bartender4 = nil
    ctl.Fire("ADDON_LOADED", "Other")
    settle()
    expect(row(card, "CONV_OTHER_ADDON"):IsShown()).toBe(false)
  end)

  it("writes everything in Turkish at once", function()
    ns.Locale:Set("trTR")
    settle()
    expect(card.headTitle:GetText()).toBe("Oyun çubukları")
    expect({ texts(card)[1], texts(card)[2] }).toEqual({ "Bütün eylem çubukları", "Eylem çubuğu 1" })
    expect(row(card, "CONV_BARS_ACTIONALL").control.label:GetText()).toBe("Her biri ayrı")
    expect(row(card, "CONV_BARS_PET").control.label:GetText()).toBe("Görünür")
    ns.Locale:Set("enUS")
    settle()
    M:Write("bars.enabled", false)
    settle()
    expect(ctl.errors).toEqual({})
  end)
end)
