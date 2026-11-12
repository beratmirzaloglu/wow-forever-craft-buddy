-- UI/Integrations/QuickMenu.lua against fake Menu/MenuUtil APIs: the launchers' quick menu (its title,
-- the window, the switches other parts of CraftBuddy add, the layout mode), fonts on its own rows only,
-- safe mode and /craftbuddy menu (docs/04-UI-UX.md §4.4, ADR-013, ADR-014, ADR-060). Blizzard's menus are
-- never modified.

-- A menu description that records what is added to it.
local function fakeDesc(kind, text)
  local d = { kind = kind, text = text, items = {}, initializers = {}, enabled = true }
  local function add(child)
    d.items[#d.items + 1] = child
    return child
  end
  function d:CreateDivider() return add(fakeDesc("divider")) end
  function d:CreateTitle(t) return add(fakeDesc("title", t)) end
  function d:CreateButton(t, fn)
    local c = add(fakeDesc("button", t))
    c.onClick = fn
    return c
  end
  function d:CreateCheckbox(t, isSelected, setSelected)
    local c = add(fakeDesc("checkbox", t))
    c.isSelected, c.setSelected = isSelected, setSelected
    return c
  end
  function d:AddInitializer(fn) self.initializers[#self.initializers + 1] = fn end
  function d:SetEnabled(v) self.enabled = v end
  return d
end

-- A font object; with failInter, Inter files do not load (SetFont reports false), as on a client
-- that cannot read the packaged font (V28).
local function fakeFont(name, failInter)
  local f = { name = name }
  function f:CopyFontObject(src) self.copied = src end
  function f:SetFont(file, size, flags)
    if failInter and file:find("Inter") then return false end
    self.file, self.size, self.flags = file, size, flags
    return true
  end
  function f:GetFont() return self.file, self.size, self.flags end
  -- Theme's own font objects (the welcome dialog builds widgets at a first login) set these too.
  function f:SetShadowOffset() end
  function f:SetShadowColor() end
  function f:SetTextColor() end
  return f
end

-- opts.noContext: a client without MenuUtil.
local function start(opts)
  opts = opts or {}
  local state = { modifyCalls = 0, fonts = {} }
  local globals = {
    MenuResponse = { Refresh = 2 },
    CreateFont = function(name)
      local f = fakeFont(name, opts.failInter)
      state.fonts[#state.fonts + 1] = f
      return f
    end,
    GameFontHighlight = { name = "GameFontHighlight" },
    Menu = { ModifyMenu = function() state.modifyCalls = state.modifyCalls + 1 end },
  }
  if not opts.noContext then
    globals.MenuUtil = { CreateContextMenu = function(owner, generator)
      state.context = { owner = owner, generator = generator }
    end }
  end
  local env, ctl = T.WoW.NewEnv({ globals = globals })
  env.Minimap = ctl.CreateFrame("Frame", "Minimap")
  env.CraftBuddyDB = T.WoW.WithoutModules(opts.saved) -- only the test's own switches
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local t = { state = state, env = env, ctl = ctl, ns = ns }
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  -- Opens the menu the way a launcher does and builds it.
  function t.open(owner)
    ns.UI.QuickMenu:Open(owner)
    local root = fakeDesc("root")
    state.context.generator(state.context.owner, root)
    return root
  end
  return t
end

local function shape(desc)
  local out = {}
  for i, item in ipairs(desc.items) do
    out[i] = item.kind .. (item.text and (":" .. item.text) or "") .. (item.enabled and "" or " (disabled)")
  end
  return out
end

local function switch(t, def, value)
  local state = { value = value == true }
  def.owner = def.owner or "Test"
  def.get = def.get or function() return state.value end
  def.set = def.set or function(v) state.value = v end
  t.ns.UI.QuickMenu:AddSwitch(def)
  return state
end

describe("Quick menu", function()
  it("opens at the launcher with the window and the layout mode, and never touches Blizzard's menus", function()
    local t = start()
    local owner = t.ctl.CreateFrame("Button", nil)
    local root = t.open(owner)
    expect(t.state.context.owner).toBe(owner)
    expect(shape(root)).toEqual({ "title:CraftBuddy", "button:Open CraftBuddy", "divider", "button:Layout mode" })
    root.items[2].onClick()
    expect(t.ns.UI.MainFrame:IsShown()).toBe(true)
    expect(t.ns.UI.LayoutMode:IsActive()).toBe(false)
    root.items[4].onClick()
    expect(t.ns.UI.LayoutMode:IsActive()).toBe(true)
    t.ns.UI.LayoutMode:Stop()
    expect(t.state.modifyCalls).toBe(0)
    expect(#t.ctl.errors).toBe(0)
  end)

  it("lists the switches by owner and order, and switches them while the menu stays open", function()
    local t = start()
    local b = switch(t, { id = "b", owner = "B", order = 1, labelKey = "LAYOUT_MODE" })
    switch(t, { id = "a2", owner = "A", order = 20, label = function() return "Second" end })
    switch(t, { id = "a1", owner = "A", order = 10, label = function() return "First" end }, true)
    switch(t, { id = "hidden", owner = "A", order = 5, label = function() return "Hidden" end, isVisible = function() return false end })
    local root = t.open()
    expect(shape(root)).toEqual({ "title:CraftBuddy", "button:Open CraftBuddy", "divider", "title:Automation",
      "checkbox:First", "checkbox:Second", "checkbox:Layout mode", "divider", "button:Layout mode" })
    expect(root.items[5].isSelected()).toBe(true)
    local last = root.items[7]
    expect(last.isSelected()).toBe(false)
    expect(last.setSelected()).toBe(2) -- MenuResponse.Refresh
    expect(b.value).toBe(true)
    t.ns.UI.QuickMenu:RemoveSwitches("A")
    expect(#t.ns.UI.QuickMenu:GetSwitches()).toBe(1)
  end)

  it("replaces a switch added again under the same id", function()
    local t = start()
    switch(t, { id = "same", label = function() return "Old" end })
    switch(t, { id = "same", label = function() return "New" end })
    expect(shape(t.open())[5]).toBe("checkbox:New")
  end)

  it("leaves the switches out in safe mode", function()
    local t = start({ saved = { safeMode = true } })
    switch(t, { id = "x", label = function() return "X" end })
    expect(shape(t.open())).toEqual({ "title:CraftBuddy", "button:Open CraftBuddy", "divider", "button:Layout mode" })
  end)

  it("opens at the cursor with /craftbuddy menu, and says so when the client cannot open menus", function()
    local t = start()
    expect(t.run("help")).toContain("Open CraftBuddy's quick menu")
    t.run("menu")
    expect(t.state.context.owner).toBe(t.env.UIParent)
    local bare = start({ noContext = true })
    expect(bare.run("menu")).toContain("This game client can't open menus.")
    expect(bare.ns.UI.QuickMenu:Open()).toBe(false)
  end)
end)

describe("Quick menu fonts (ADR-014)", function()
  local function fakeRow(text, fontObject)
    local fs = { text = text, fontObject = fontObject }
    function fs:GetFontObject() return self.fontObject end
    function fs:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
    function fs:SetFontObject(f) self.fontObject = f end
    function fs:GetText() return self.text end
    function fs:SetTextToFit(s) self.fitted = s end
    return { fontString = fs }
  end

  it("adds an initializer to each of CraftBuddy's rows, never to the root or a divider", function()
    local t = start()
    local root = t.open()
    expect(#root.initializers).toBe(0)
    expect(#root.items[1].initializers).toBe(1) -- title
    expect(#root.items[2].initializers).toBe(1) -- button
    expect(#root.items[3].initializers).toBe(0) -- divider
  end)

  it("switches the row to an Inter copy of its own font object and refits the text", function()
    local t = start()
    local root = t.open()
    local highlight = t.env.GameFontHighlight
    local row = fakeRow("Open CraftBuddy", highlight)
    root.items[2].initializers[1](row)
    local font = row.fontString.fontObject
    expect({ font.file, font.size, font.copied }).toEqual({ t.ns.UI.Theme.FONT_FILES.regular, 12, highlight })
    expect(row.fontString.fitted).toBe("Open CraftBuddy")
    local again = fakeRow("CraftBuddy", highlight)
    root.items[1].initializers[1](again)
    expect(again.fontString.fontObject).toBe(font) -- one CraftBuddy font per source font
    root.items[1].initializers[1]({}) -- a frame without a font string is left alone
    expect(#t.ctl.errors).toBe(0)
  end)

  it("falls back to ARIALN, one size up, when Inter does not load", function()
    local t = start({ failInter = true })
    local row = fakeRow("Open CraftBuddy", t.env.GameFontHighlight)
    t.open().items[2].initializers[1](row)
    local font = row.fontString.fontObject
    expect({ font.file, font.size }).toEqual({ "Fonts\\ARIALN.TTF", 13 })
  end)
end)
