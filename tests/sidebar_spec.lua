-- UI/Shell/Sidebar (C1-3, docs/26 §4.2, ui-mockup-v4.html §1–§2): the brand, the search box, MY PROFESSIONS
-- (the character's professions with skill and line, a profession at its rank's cap in the warning colour), the
-- module groups and hubs, Settings and Support at the bottom with the version, selection following the page,
-- the profession pages (C1-4), modules leaving and coming back, and both languages.

local skills = {
  [1] = { name = "Tailoring", rank = 150, max = 150, skillLine = 197 },
  [2] = { name = "Fishing", rank = 42, max = 75, skillLine = 356 },
}
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  GetProfessions = function() return 1, nil, nil, 2 end,
  GetProfessionInfo = function(i) local s = skills[i]; return s.name, nil, s.rank, s.max, 0, 0, s.skillLine end,
} })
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

local ALL = { "Today", "Prof:TAILORING", "Prof:FISHING", "Characters", "Navigation", "InfoBar", "Conveniences", "Settings", "Support" }

describe("Sidebar.Pure", function()
  it("puts the modules in their groups by order, leaving hidden modules and empty groups out", function()
    local groups = {
      { id = "explore", modules = { { name = "W", enabled = true, order = 10, titleKey = "W" } } },
      { id = "utility", modules = { { name = "C", enabled = true, order = 40, titleKey = "C" },
        { name = "I", enabled = true, order = 36, titleKey = "I" },
        { name = "P", enabled = true, order = 2, titleKey = "P", navHidden = true },
        { name = "X", enabled = false, order = 1, titleKey = "X" } } },
      { id = "character", modules = { { name = "Q", enabled = false, order = 30, titleKey = "Q" } } },
    }
    local list = Sidebar.Pure.Entries(groups, { "explore", "character", "utility" })
    local out = {}
    for i, e in ipairs(list) do out[i] = e.header or e.id end
    expect(out).toEqual({ "GROUP_EXPLORE", "W", "GROUP_UTILITY", "I", "C" })
  end)

  it("fills the line under a profession by its share of 300", function()
    local P = Sidebar.Pure
    expect({ P.SkillShare(150), P.SkillShare(0), P.SkillShare(400), P.SkillShare(nil) }).toEqual({ 0.5, 0, 1, 0 })
  end)
end)

describe("Sidebar", function()
  it("opens on Today: the brand, the search, Today, the professions, General, Settings and Support", function()
    MF:Open()
    expect({ MF:GetPage(), Sidebar:GetSelected() }).toEqual({ "Today", "Today" })
    -- 4.0: Today has one row per profession with its next step and a button
    local today = ns.Modules.Professions.Today:GetFrame()
    local shown = 0
    for _, row in ipairs(today.rows or {}) do if row:IsShown() then shown = shown + 1 end end
    expect({ today:IsShown(), today.title:GetText(), shown >= 1, today.rows[1].title:GetText() ~= "" }).toEqual({ true, "Today", true, true })
    expect(item("Today").label:GetText()).toBe("Today")
    expect(ids()).toEqual(ALL)
    local tailoring, fishing = item("Prof:TAILORING"), item("Prof:FISHING")
    expect({ tailoring.label:GetText(), tailoring.skill:GetText(), tailoring.skill.craftbuddyToken, tailoring.tile.rim.craftbuddyToken })
      .toEqual({ "Tailoring", "150", "warning", "prof.TAILORING" }) -- at Journeyman's cap
    expect({ fishing.label:GetText(), fishing.skill:GetText(), fishing.skill.craftbuddyToken }).toEqual({ "Fishing", "42", "text.muted" })
    expect({ Sidebar:GetBrand().wordmark:GetText(), item("Support").label:GetText(), Sidebar:GetVersion():GetText() })
      .toEqual({ "CraftBuddy", "Support", "v" .. ns.version })
    local texts = sidebarTexts()
    expect(texts).toContain("MY PROFESSIONS")
    expect(texts).toContain("GENERAL")
    expect(item("Professions")).toBeNil() -- its cards live on the profession pages
  end)

  it("shows a profession's page: header, rank, skill, the cap band and its tabs", function()
    MF:Open("Prof:TAILORING")
    local page = ns.Modules.Professions.ProfPage:GetPage("TAILORING")
    expect({ page:IsShown(), page.name:GetText(), page.rank.label:GetText(), page.skill:GetText():match("^150"), page.cap:IsShown() })
      .toEqual({ true, "Tailoring", "Journeyman", "150", true })
    expect({ page:GetTab(), page:GetPart() }).toEqual({ "path", "guide" })
    MF:Open("Prof:FISHING")
    local fish = ns.Modules.Professions.ProfPage:GetPage("FISHING")
    expect({ fish.cap:IsShown(), fish:GetTab(), fish:GetPart(), fish:GetTabFrame("fishlevel"):IsShown() })
      .toEqual({ false, "path", "fishlevel", true })
    fish:SelectTab("where")
    expect({ fish:GetTab(), fish:GetTabFrame("fishlevel"):IsShown(), fish:GetTabFrame("where"):IsShown(), ns.DB:Get("window.profTabs").FISHING })
      .toEqual({ "fish", false, true, "fish" })
    -- the old Fishing tab's cards are behind ⚙ now
    expect({ fish:IsSettingsShown(), fish.gear.label:GetText(), fish.gear:IsShown() }).toEqual({ false, "Settings", true })
    -- the labelled button sits at the end of the tab row (alpha.2 feedback), the tabs end before it
    expect(select(2, fish.tabs:GetPoint(2))).toBe(fish.gear)
    fish.gear:GetScript("OnClick")(fish.gear, "LeftButton")
    expect({ fish:IsSettingsShown(), fish.drawer.cards:GetCard("oneKey") ~= nil, fish.drawer.title:GetText() })
      .toEqual({ true, true, "Fishing settings" })
    fish.drawer.close:GetScript("OnClick")(fish.drawer.close, "LeftButton")
    expect(fish:IsSettingsShown()).toBe(false)
  end)

  it("marks the page the window shows: fill, text and bar", function()
    MF:Open("InfoBar")
    local bar, conv = item("InfoBar"), item("Conveniences")
    expect({ Sidebar:GetSelected(), bar.bg.craftbuddyToken, bar.label.craftbuddyToken, bar.bar:IsShown() })
      .toEqual({ "InfoBar", "bg.selected", "text.primary", true })
    expect({ conv.bg:IsShown(), conv.label.craftbuddyToken, conv.bar:IsShown() }).toEqual({ false, "text.secondary", false })
    fire(conv, "OnEnter")
    expect({ conv.bg.craftbuddyToken, conv.label.craftbuddyToken }).toEqual({ "bg.hover", "text.primary" })
    fire(conv, "OnLeave")
  end)

  it("opens a page on click and follows pages opened elsewhere", function()
    fire(item("Prof:FISHING"), "OnClick", "LeftButton")
    expect({ MF:GetPage(), Sidebar:GetSelected(), item("Prof:FISHING").bar:IsShown(), item("InfoBar").bar:IsShown() })
      .toEqual({ "Prof:FISHING", "Prof:FISHING", true, false })
    fire(item("Settings"), "OnClick", "LeftButton")
    expect({ MF:GetPage(), item("Settings").bar:IsShown(), ns.UI.SettingsPage:GetPage():IsShown() }).toEqual({ "Settings", true, true })
    fire(item("Support"), "OnClick", "LeftButton")
    expect(MF:GetPage()).toBe("Support")
    env.CraftBuddy:Open("Conveniences")
    expect({ MF:GetPage(), Sidebar:GetSelected() }).toEqual({ "Conveniences", "Conveniences" })
    MF:Open("Nope")
    expect({ Sidebar:GetSelected(), item("InfoBar").bar:IsShown() }).toEqual({ nil, false })
  end)

  it("drops a module that is switched off, moving off its page, and brings it back", function()
    MF:Open("InfoBar")
    ns.ModuleManager:SetEnabled("InfoBar", false)
    expect({ ids()[6], MF:GetPage() }).toEqual({ "Conveniences", "Today" })
    ns.ModuleManager:SetEnabled("InfoBar", true)
    expect(ids()).toEqual(ALL)
  end)

  it("drops Support with its setting", function()
    ns.DB:Set("settings.showSupport", false)
    expect(item("Support")).toBeNil()
    ns.DB:Set("settings.showSupport", true)
    expect(item("Support") ~= nil).toBe(true)
  end)

  it("follows a skill point and a new rank", function()
    skills[2].rank = 43
    skills[1].max = 225
    ctl.Fire("SKILL_LINES_CHANGED")
    ctl.Advance(1)
    expect({ item("Prof:FISHING").skill:GetText(), item("Prof:TAILORING").skill.craftbuddyToken }).toEqual({ "43", "text.muted" })
  end)

  it("never makes the window taller for its list: the list scrolls", function()
    local window = MF:GetWindow()
    expect(MF:GetMinHeight()).toBe(ns.UI.Theme.size.windowMinHeight)
    window:SetHeight(380)
    ns.ModuleManager:SetEnabled("InfoBar", false)
    ns.ModuleManager:SetEnabled("InfoBar", true)
    expect(window:GetHeight()).toBe(380)
  end)

  it("counts what a module asks for at its item's right", function()
    local m = ns.ModuleManager:Get("Conveniences")
    local badge = m.navBadge
    m.navBadge = function() return "9" end
    Sidebar:RefreshBadges()
    local conv = item("Conveniences")
    expect({ conv.badge:IsShown(), conv.badge.text:GetText() }).toEqual({ true, "9" })
    m.navBadge = function() return nil end
    ns.Bus:Send("CRAFTBUDDY_PLAYER_CHANGED", "level")
    expect(conv.badge:IsShown()).toBe(false)
    m.navBadge = badge
  end)

  it("writes every label in the new language at once", function()
    ns.Locale:Set("trTR")
    expect({ item("Prof:TAILORING").label:GetText(), item("InfoBar").label:GetText(), item("Conveniences").label:GetText(),
      item("Settings").label:GetText(), item("Support").label:GetText() })
      .toEqual({ "Terzilik", "Bilgi çubuğu", "Kolaylıklar", "Ayarlar", "Destek" })
    local texts = sidebarTexts()
    expect(texts).toContain("MESLEKLERİM")
    expect(texts).toContain("GENEL")
    ns.Locale:Set("enUS")
    expect(#ctl.errors).toBe(0)
  end)
end)

describe("Sidebar without professions", function()
  it("says how to get one, and the window opens on the first page", function()
    local _, ctl2, ns2 = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
    ns2.UI.MainFrame:Open()
    expect({ ns2.UI.MainFrame:GetPage(), ns2.UI.Sidebar:GetItems()[1].id }).toEqual({ "Today", "Today" })
    -- Today says how to get a profession
    expect(ns2.Modules.Professions.Today:GetFrame().empty:IsShown()).toBe(true)
    local found = false
    for _, region in ipairs(ctl2.frames) do
      if region.__type == "FontString" and region:IsShown() and region:GetText() == "No profession yet. A trainer in any city teaches one." then found = true end
    end
    expect(found).toBe(true)
  end)
end)
