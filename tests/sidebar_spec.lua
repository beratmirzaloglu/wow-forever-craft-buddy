-- UI/Shell/Sidebar (P7-2, P23-7, docs/04-UI-UX.md §4.5, 25 §2, §3.1): groups (Character, Utility; an
-- empty group is left out) and items from ModuleManager and the hubs, selection following the page, Settings at the
-- bottom, a list that scrolls instead of making the window taller, the badge, modules leaving and
-- coming back when they are switched off and on, and labels in the current language.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local MF, Sidebar = ns.UI.MainFrame, ns.UI.Sidebar

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function ids()
  local out = {}
  for i, item in ipairs(Sidebar:GetItems()) do out[i] = item.id end
  return out
end

local function item(id)
  for _, it in ipairs(Sidebar:GetItems()) do
    if it.id == id then return it end
  end
end

local function sidebarTexts()
  local found = {}
  for _, region in ipairs(ctl.frames) do
    if region.__type == "FontString" and region:IsShown() and region:GetText() then
      local p = region.__parent
      while p and p ~= MF:GetWindow().sidebar do p = p.__parent end
      if p then found[#found + 1] = region:GetText() end
    end
  end
  return found
end

local ALL = { "Home", "Quests", "Professions", "Gear", "Conveniences", "Reminders", "Screen", "Settings" }

describe("Sidebar.Pure", function()
  it("puts the modules and the hubs in their groups by order, leaving hub tabs and empty groups out", function()
    local groups = {
      { id = "explore", modules = { { name = "W", enabled = true, order = 10, titleKey = "W" } } },
      { id = "utility", modules = { { name = "C", enabled = true, order = 40, titleKey = "C" },
        { name = "I", enabled = true, order = 36, titleKey = "I", hub = "Screen" },
        { name = "X", enabled = false, order = 1, titleKey = "X" } } },
      { id = "character", modules = { { name = "Q", enabled = false, order = 30, titleKey = "Q" } } },
    }
    local hubs = { { id = "Screen", group = "utility", order = 42, navKey = "NAV_SCREEN", visible = true },
      { id = "Reminders", group = "utility", order = 41, navKey = "NAV_REMINDERS", visible = false } }
    local list = Sidebar.Pure.Entries(groups, hubs, { "explore", "character", "utility" })
    local out = {}
    for i, e in ipairs(list) do out[i] = e.header or e.id end
    expect(out).toEqual({ "GROUP_EXPLORE", "W", "GROUP_UTILITY", "C", "Screen" })
  end)
end)

describe("Sidebar", function()
  it("lists Overview, the enabled modules and the hubs under their groups, then Settings", function()
    MF:Open() -- the first open of a session: Overview (S3-C)
    expect({ MF:GetPage(), Sidebar:GetSelected(), item("Home").label:GetText() }).toEqual({ "Home", "Home", "Overview" })
    MF:Open("Quests")
    expect(ids()).toEqual(ALL)
    expect({ item("Quests").label:GetText(), item("Conveniences").label:GetText(), item("Reminders").label:GetText(),
      item("Screen").label:GetText(), item("Settings").label:GetText() })
      .toEqual({ "Quests", "Conveniences", "Reminders", "Screen", "Settings" })
    local texts = sidebarTexts()
    expect(texts).never.toContain("EXPLORE") -- no module in it
    expect(texts).toContain("CHARACTER")
    expect(texts).toContain("UTILITY")
    expect(texts).never.toContain("v" .. ns.version) -- the version is in the footer now
    expect(item("Support")).toBeNil()
  end)

  it("marks the page the window shows: fill, text, accent icon and bar", function()
    local weapons, services = item("Quests"), item("Professions")
    expect({ Sidebar:GetSelected(), weapons.bg.nestieToken, weapons.label.nestieToken, weapons.bar:IsShown() })
      .toEqual({ "Quests", "bg.selected", "text.primary", true })
    expect({ weapons.themed, weapons.icon.nestieToken }).toEqual({ true, "accent" }) -- the quest glyph
    expect({ services.bg:IsShown(), services.label.nestieToken, services.bar:IsShown(), services.icon.nestieToken })
      .toEqual({ false, "text.secondary", false, "text.secondary" })
    fire(services, "OnEnter")
    expect({ services.bg.nestieToken, services.label.nestieToken, services.icon.nestieToken })
      .toEqual({ "bg.hover", "text.primary", "text.primary" })
    fire(services, "OnLeave")
  end)

  it("opens a page on click and follows pages opened elsewhere, a hub's tab selecting the hub", function()
    fire(item("Professions"), "OnClick", "LeftButton")
    expect({ MF:GetPage(), Sidebar:GetSelected(), item("Professions").bar:IsShown(), item("Quests").bar:IsShown() })
      .toEqual({ "Professions", "Professions", true, false })
    fire(item("Settings"), "OnClick", "LeftButton")
    expect({ MF:GetPage(), item("Settings").bar:IsShown(), ns.UI.SettingsPage:GetPage():IsShown() }).toEqual({ "Settings", true, true })
    env.Nestie:Open("Threat")
    expect({ MF:GetPage(), Sidebar:GetSelected(), ns.UI.Hubs:GetPage("Screen"):GetTab() }).toEqual({ "Screen", "Screen", "Threat" })
    env.Nestie:Open("Quests")
    expect(Sidebar:GetSelected()).toBe("Quests")
    MF:Open("Nope")
    expect({ Sidebar:GetSelected(), item("Quests").bar:IsShown() }).toEqual({ nil, false })
  end)

  it("drops a module that is switched off, moving off its page, and brings it back", function()
    MF:Open("Professions")
    ns.ModuleManager:SetEnabled("Professions", false)
    expect({ ids(), MF:GetPage(), Sidebar:GetSelected() })
      .toEqual({ { "Home", "Quests", "Gear", "Conveniences", "Reminders", "Screen", "Settings" }, "Home", "Home" })
    MF:Open("Quests")
    ns.ModuleManager:SetEnabled("Quests", false)
    expect({ ids()[2], MF:GetPage() }).toEqual({ "Gear", "Home" })
    ns.ModuleManager:SetEnabled("Quests", true)
    ns.ModuleManager:SetEnabled("Professions", true)
    expect({ ids(), MF:GetPage() }).toEqual({ ALL, "Home" })
  end)

  it("keeps a hub while one of its modules is on, and drops it with the last one", function()
    MF:Open("InfoBar")
    for _, name in ipairs({ "InfoBar", "Threat", "CombatText" }) do ns.ModuleManager:SetEnabled(name, false) end
    expect({ item("Screen") ~= nil, MF:GetPage(), ns.UI.Hubs:GetPage("Screen"):GetTab() }).toEqual({ true, "Screen", "Interface" })
    ns.ModuleManager:SetEnabled("Interface", false)
    expect({ item("Screen"), MF:GetPage() }).toEqual({ nil, "Home" })
    for _, name in ipairs({ "InfoBar", "Threat", "CombatText", "Interface" }) do ns.ModuleManager:SetEnabled(name, true) end
    expect(ids()).toEqual(ALL)
    ns.ModuleManager:SetEnabled("Skills", false) -- Reminders keeps its own tab
    expect(item("Reminders") ~= nil).toBe(true)
    ns.ModuleManager:SetEnabled("Skills", true)
  end)

  it("never makes the window taller for its list: the list scrolls", function()
    local window = MF:GetWindow()
    expect(MF:GetMinHeight()).toBe(ns.UI.Theme.size.windowMinHeight)
    window:SetHeight(380)
    ns.ModuleManager:SetEnabled("Skills", false)
    ns.ModuleManager:SetEnabled("Skills", true)
    expect(window:GetHeight()).toBe(380)
  end)

  it("counts what a module asks for at its item's right", function()
    local m = ns.ModuleManager:Get("Quests")
    local badge = m.navBadge
    m.navBadge = function() return "9" end
    Sidebar:RefreshBadges()
    local weapons = item("Quests")
    expect({ weapons.badge:IsShown(), weapons.badge.text:GetText(), select(2, weapons.label:GetPoint(2)) == weapons.badge })
      .toEqual({ true, "9", true })
    m.navBadge = function() return nil end
    ns.Bus:Send("NESTIE_PLAYER_CHANGED", "level")
    expect(weapons.badge:IsShown()).toBe(false)
    m.navBadge = badge
  end)

  it("uses the module's game icon when it has no glyph", function()
    local m = ns.ModuleManager:Get("Professions")
    local navIcon = m.navIcon
    m.navIcon = nil
    Sidebar:Refresh()
    local services = item("Professions")
    expect({ services.themed, services.icon.nestieToken }).toEqual({ false, nil })
    m.navIcon = navIcon
    Sidebar:Refresh()
  end)

  it("writes every label in the new language at once", function()
    ns.Locale:Set("trTR")
    expect({ item("Quests").label:GetText(), item("Professions").label:GetText(), item("Conveniences").label:GetText(),
      item("Reminders").label:GetText(), item("Screen").label:GetText(), item("Settings").label:GetText() })
      .toEqual({ "Görevler", "Meslekler", "Kolaylıklar", "Hatırlatıcılar", "Ekran", "Ayarlar" })
    local texts = sidebarTexts()
    expect(texts).toContain("KARAKTER")
    expect(texts).toContain("ARAÇLAR")
    ns.Locale:Set("enUS")
    expect(#ctl.errors).toBe(0)
  end)
end)
