-- P7-4 launchers (docs/04-UI-UX.md §4.4, 12 §3): CraftBuddy's own minimap button, LibDBIcon and
-- LibDataBroker when another addon loaded them, the Addon Compartment entry and the key bindings.
-- Fake LibStub libraries record what CraftBuddy asks of them; MenuUtil records quick menus.

local function fakeLibraries()
  local ldb = { objects = {} }
  function ldb:NewDataObject(name, object)
    if self.objects[name] then return nil end
    self.objects[name] = object
    return object
  end
  local icon = { registered = {}, hidden = {} }
  function icon:Register(name, object, db)
    self.registered[name] = { object = object, db = db }
    self.hidden[name] = db.hide == true
  end
  function icon:IsRegistered(name) return self.registered[name] ~= nil end
  function icon:Hide(name) self.hidden[name] = true end
  function icon:Show(name) self.hidden[name] = false end
  local libs = { ["LibDataBroker-1.1"] = ldb, ["LibDBIcon-1.0"] = icon }
  local LibStub = setmetatable({}, { __call = function(_, name) return libs[name] end })
  return LibStub, ldb, icon
end

-- A logged-in client with a 140 px minimap; opts.libraries adds LibStub with LDB and LibDBIcon.
local function start(opts)
  opts = opts or {}
  local menus, cursor = {}, { 0, 0 }
  local globals = {
    UISpecialFrames = {},
    AddonCompartmentFrame = {},
    C_Minimap = { GetViewRadius = function() return 100 end },
    MenuUtil = { CreateContextMenu = function(owner) menus[#menus + 1] = owner end },
    GetCursorPosition = function() return cursor[1], cursor[2] end,
  }
  local LibStub, ldb, icon
  if opts.libraries then
    LibStub, ldb, icon = fakeLibraries()
    globals.LibStub = LibStub
  end
  local env, ctl, ns = T.WoW.Boot({ globals = globals, stopAfterLoad = true })
  local minimap = ctl.CreateFrame("Frame", "Minimap")
  minimap:SetSize(140, 140)
  minimap.GetCenter = function() return 500, 400 end
  minimap.GetEffectiveScale = function() return 1 end
  ctl.Fire("PLAYER_LOGIN")
  ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
  return { env = env, ctl = ctl, ns = ns, menus = menus, cursor = cursor, ldb = ldb, icon = icon }
end

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function tooltipLines(ns)
  local tt = ns.UI.Tooltip:Get()
  return tt:IsShown() and tt.__lines or {}
end

describe("MinimapButton.Pure", function()
  local _, _, ns = T.WoW.Boot()
  local Pure = ns.UI.MinimapButton.Pure

  local function round(x) return math.floor(x * 10 + 0.5) / 10 end

  it("puts the button on a circle around a round minimap, 5 px outside", function()
    local x, y = Pure.Offset(0, 70, 70, "ROUND")
    expect({ round(x), round(y) }).toEqual({ 75, 0 })
    x, y = Pure.Offset(90, 70, 70, nil)
    expect({ round(x), round(y) }).toEqual({ 0, 75 })
  end)

  it("slides it along the edge of a square minimap", function()
    local x, y = Pure.Offset(0, 70, 70, "SQUARE")
    expect({ round(x), round(y) }).toEqual({ 75, 0 })
    x, y = Pure.Offset(45, 70, 70, "SQUARE")
    expect({ round(x), round(y) }).toEqual({ 67.9, 67.9 }) -- the corner, pulled in
  end)

  it("reads the cursor's angle around the minimap's centre", function()
    expect({ Pure.Angle(0, 0, 0, 10), Pure.Angle(0, 0, -10, 0), Pure.Angle(0, 0, 0, -10), Pure.Angle(0, 0, 10, 0) })
      .toEqual({ 90, 180, 270, 0 })
  end)
end)

describe("CraftBuddy's own minimap button (no LibDBIcon)", function()
  local c = start()
  local ns, env = c.ns, c.env
  local MB = ns.UI.MinimapButton
  local button = env.CraftBuddyMinimapButton

  it("sits on the minimap's rim where it was left", function()
    expect({ MB:GetKind(), button ~= nil, button:GetParent() == env.Minimap, button:GetWidth() }).toEqual({ "own", true, true, 31 })
    local point, rel, relPoint, x, y = button:GetPoint(1)
    local ex, ey = MB.Pure.Offset(215, 70, 70, nil)
    expect({ point, rel == env.Minimap, relPoint, x, y }).toEqual({ "CENTER", true, "CENTER", ex, ey })
    expect({ ns.Integrations:GetState("libdbicon"), ns.Integrations:GetState("databroker") }).toEqual({ "not_detected", "not_detected" })
  end)

  it("opens the window on left click and the quick menu on right click", function()
    fire(button, "OnClick", "LeftButton")
    expect(ns.UI.MainFrame:IsShown()).toBe(true)
    fire(button, "OnClick", "LeftButton")
    expect(ns.UI.MainFrame:IsShown()).toBe(false)
    fire(button, "OnClick", "RightButton")
    expect({ #c.menus, c.menus[1] == button }).toEqual({ 1, true })
  end)

  it("explains both clicks and the drag in CraftBuddyTooltip", function()
    fire(button, "OnEnter")
    expect(tooltipLines(ns)).toEqual({ "CraftBuddy", "Left-click: open or close", "Right-click: quick menu",
      "Drag: move it around the minimap" })
    fire(button, "OnLeave")
    expect(ns.UI.Tooltip:IsOwnedBy(button)).toBe(false)
  end)

  it("follows the cursor around the rim and remembers the angle", function()
    fire(button, "OnDragStart")
    c.cursor[1], c.cursor[2] = 500, 500 -- straight above the centre
    fire(button, "OnUpdate", 0.016)
    fire(button, "OnDragStop")
    expect({ ns.DB:Get("settings.minimapButton.minimapPos"), button:GetScript("OnUpdate") }).toEqual({ 90, nil })
    local _, _, _, x, y = button:GetPoint(1)
    expect({ math.floor(x + 0.5), math.floor(y + 0.5) }).toEqual({ 0, 75 })
  end)

  it("hides when the setting says so, and in safe mode", function()
    ns.DB:Set("settings.minimapButton.hide", true)
    expect({ button:IsShown(), MB:GetKind() }).toEqual({ false, nil })
    ns.DB:Set("settings.minimapButton.hide", false)
    expect(button:IsShown()).toBe(true)
    ns.Integrations:SetSafeMode(true)
    expect(button:IsShown()).toBe(false)
    ns.Integrations:SetSafeMode(false)
    expect(button:IsShown()).toBe(true)
  end)
end)

describe("Addon Compartment", function()
  local c = start()
  local ns, env = c.ns, c.env

  it("toggles the window and opens the quick menu at the cursor", function()
    expect(ns.Integrations:GetState("compartment")).toBe("active")
    env.CraftBuddy_OnAddonCompartmentClick("CraftBuddy", "LeftButton", nil)
    expect(ns.UI.MainFrame:IsShown()).toBe(true)
    env.CraftBuddy_OnAddonCompartmentClick("CraftBuddy", "RightButton", nil)
    expect({ #c.menus, c.menus[1] == env.UIParent }).toEqual({ 1, true })
    local entry = c.ctl.CreateFrame("Button")
    env.CraftBuddy_OnAddonCompartmentEnter("CraftBuddy", entry)
    expect(tooltipLines(ns)[2]).toBe("Left-click: open or close")
    env.CraftBuddy_OnAddonCompartmentLeave("CraftBuddy", entry)
    expect(ns.UI.Tooltip:IsOwnedBy(entry)).toBe(false)
  end)

  it("does nothing while switched off, and points at safe mode when that is why", function()
    ns.UI.MainFrame:Close()
    ns.Integrations:SetEnabled("compartment", false)
    env.CraftBuddy_OnAddonCompartmentClick("CraftBuddy", "LeftButton", nil)
    expect(ns.UI.MainFrame:IsShown()).toBe(false)
    ns.Integrations:SetEnabled("compartment", true)
    ns.Integrations:SetSafeMode(true)
    local before = #c.ctl.chat
    env.CraftBuddy_OnAddonCompartmentClick("CraftBuddy", "LeftButton", nil)
    expect({ ns.UI.MainFrame:IsShown(), table.concat(c.ctl.chat, "\n", before + 1) })
      .toEqual({ false, ns.CHAT_PREFIX .. ns.L.SAFE_MODE_ACTIVE })
    ns.Integrations:SetSafeMode(false)
  end)
end)

describe("LibDBIcon and LibDataBroker", function()
  local c = start({ libraries = true })
  local ns, env = c.ns, c.env
  local MB = ns.UI.MinimapButton
  local object = c.ldb.objects.CraftBuddy

  it("make the launcher and the minimap button through the libraries", function()
    expect({ ns.Integrations:GetState("libdbicon"), ns.Integrations:GetState("databroker") }).toEqual({ "active", "active" })
    expect({ object.type, object.label, object.icon }).toEqual({ "launcher", "CraftBuddy", ns.UI.Theme.texture("logo-icon") })
    local reg = c.icon.registered.CraftBuddy
    expect({ reg.object == object, reg.db == ns.DB:Get("settings.minimapButton"), c.icon.hidden.CraftBuddy }).toEqual({ true, true, false })
    expect({ MB:GetKind(), env.CraftBuddyMinimapButton }).toEqual({ "library", nil })
  end)

  it("act like the button: clicks and CraftBuddyTooltip", function()
    local panel = c.ctl.CreateFrame("Button")
    object.OnClick(panel, "LeftButton")
    expect(ns.UI.MainFrame:IsShown()).toBe(true)
    object.OnClick(panel, "LeftButton")
    object.OnClick(panel, "RightButton")
    expect(c.menus[1] == panel).toBe(true)
    object.OnEnter(panel)
    expect(tooltipLines(ns)).toEqual({ "CraftBuddy", "Left-click: open or close", "Right-click: quick menu" })
    object.OnLeave(panel)
  end)

  it("follow the hide setting", function()
    ns.DB:Set("settings.minimapButton.hide", true)
    expect(c.icon.hidden.CraftBuddy).toBe(true)
    ns.DB:Set("settings.minimapButton.hide", false)
    expect(c.icon.hidden.CraftBuddy).toBe(false)
  end)

  it("give way to CraftBuddy's own button when LibDBIcon is switched off", function()
    ns.Integrations:SetEnabled("libdbicon", false)
    expect({ c.icon.hidden.CraftBuddy, MB:GetKind(), env.CraftBuddyMinimapButton ~= nil }).toEqual({ true, "own", true })
    ns.Integrations:SetEnabled("databroker", false)
    object.OnClick(c.ctl.CreateFrame("Button"), "LeftButton") -- nobody uses the launcher now
    expect(ns.UI.MainFrame:IsShown()).toBe(false)
    ns.Integrations:SetEnabled("databroker", true)
    ns.Integrations:SetEnabled("libdbicon", true)
    expect({ c.icon.hidden.CraftBuddy, MB:GetKind(), env.CraftBuddyMinimapButton:IsShown() }).toEqual({ false, "library", false })
    ns.Integrations:SetSafeMode(true)
    expect({ c.icon.hidden.CraftBuddy, MB:GetKind() }).toEqual({ true, nil })
    ns.Integrations:SetSafeMode(false)
    expect(MB:GetKind()).toBe("library")
    expect(#c.ctl.errors).toBe(0)
  end)
end)

describe("Key bindings", function()
  local env, ctl, ns = T.WoW.Boot()

  local function read(path)
    local fh = assert(io.open(T.root .. path, "r"))
    local text = fh:read("*a")
    fh:close()
    return text
  end

  it("declare three bindings without a default key", function()
    local xml = read("CraftBuddy/Bindings.xml")
    local names = {}
    for name in xml:gmatch('<Binding name="([%w_]+)"') do names[#names + 1] = name end
    expect(names).toEqual({ "CRAFTBUDDY_TOGGLE", "CRAFTBUDDY_FISHING", "CRAFTBUDDY_SESSION" })
    expect(xml:find("default=", 1, true)).toBeNil()
    expect(xml).toContain('header="CRAFTBUDDY"')
  end)

  it("name them in the chosen language, Turkish without letters the Key Bindings font lacks", function()
    expect({ env.BINDING_HEADER_CRAFTBUDDY, env.BINDING_NAME_CRAFTBUDDY_TOGGLE }).toEqual({ "CraftBuddy", "Open or close CraftBuddy" })
    ns.Locale:Set("trTR")
    expect(env.BINDING_NAME_CRAFTBUDDY_TOGGLE).toBe("CraftBuddy'yi aç veya kapat")
    for _, global in ipairs({ "BINDING_NAME_CRAFTBUDDY_TOGGLE", "BINDING_NAME_CRAFTBUDDY_FISHING", "BINDING_NAME_CRAFTBUDDY_SESSION" }) do
      for _, letter in ipairs({ "ğ", "Ğ", "ş", "Ş", "İ" }) do
        expect(env[global]:find(letter, 1, true)).toBeNil()
      end
    end
    ns.Locale:Set("enUS")
    expect(#ctl.errors).toBe(0)
  end)
end)
