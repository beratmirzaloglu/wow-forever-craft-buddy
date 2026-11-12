-- UI/Shell/Hubs (P23-8, 25 §2, §6.3): a hub groups pages as tabs under one sidebar item. Modules join with
-- hub = "<id>", core tabs with AddTab; a module's page id opens the hub on its tab, the tab is
-- remembered, the tab's page shows and hides with the window, and the tabs follow modules switched
-- off and on. A card page inside a hub leaves its title out.
--
-- No shipped module joins a hub now (Reminders has only its Notifications tab), so a sample module does.

local env, ctl = T.WoW.NewEnv({ globals = { UISpecialFrames = {} } })
local ns = T.WoW.Load(env, T.WoW.ReadToc())
local Sample = ns.ModuleManager:Register("Sample", { order = 50, titleKey = "MODULE_INFOBAR_TITLE",
  navKey = "MODULE_INFOBAR_NAV", group = "utility", hub = "Reminders", defaults = {} })
function Sample:CreatePage(parent)
  return ns.UI.CardPage:Create(parent, { titleKey = "MODULE_INFOBAR_TITLE", groups = {} })
end
function Sample:OnPageShow() end
function Sample:OnPageHide() end
ctl.Fire("ADDON_LOADED", "CraftBuddy")
ctl.Fire("PLAYER_LOGIN")
ctl.Fire("PLAYER_ENTERING_WORLD", true, false)

local MF, Hubs = ns.UI.MainFrame, ns.UI.Hubs

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function tabIds(hubId)
  local out = {}
  for i, tab in ipairs(Hubs:Tabs(hubId)) do out[i] = tab.id end
  return out
end

describe("Hubs", function()
  it("knows Reminders, its tabs in order and which hub a page is in", function()
    expect(tabIds("Reminders")).toEqual({ "Notifications", "Sample" })
    expect({ Hubs:HubOf("Sample") }).toEqual({ "Reminders", "Sample" })
    expect({ Hubs:HubOf("Notifications") }).toEqual({ "Reminders", "Notifications" })
    expect({ Hubs:HubOf("Professions"), Hubs:IsVisible("Reminders"), Hubs:IsVisible("Nope") }).toEqual({ nil, true, false })
  end)

  it("opens a module's page as its hub on that tab, with the tab's title left out", function()
    MF:Open("Sample")
    local hub = Hubs:GetPage("Reminders")
    expect({ MF:GetPage(), hub:GetTab(), hub.title:GetText(), hub.subtitle:GetText() })
      .toEqual({ "Reminders", "Sample", "Reminders", "When and where CraftBuddy lets you know" })
    local tabs = {}
    for i, tab in ipairs(hub.tabs.tabs) do tabs[i] = tab.label:GetText() end
    expect(tabs).toEqual({ "Notifications", "Info Bar" })
    local page = hub:GetTabFrame("Sample")
    expect({ page:IsShown(), page.embedded, page.title:IsShown(), ns.DB:Get("window.page"), ns.DB:Get("window").tabs.Reminders })
      .toEqual({ true, true, false, "Reminders", "Sample" })
    expect(hub:GetTabFrame("Notifications")).toBeNil() -- not built: the hub opened on the tab asked for
  end)

  it("switches tabs from the tab row, hiding the old tab's page and telling it", function()
    local hub = Hubs:GetPage("Reminders")
    local calls = {}
    Sample.OnPageShow = function() calls[#calls + 1] = "show" end
    Sample.OnPageHide = function() calls[#calls + 1] = "hide" end
    fire(hub.tabs.tabs[1], "OnClick", "LeftButton")
    expect({ hub:GetTab(), hub:GetTabFrame("Sample"):IsShown(), hub:GetTabFrame("Notifications"):IsShown(), calls })
      .toEqual({ "Notifications", false, true, { "hide" } })
    fire(hub.tabs.tabs[2], "OnClick", "LeftButton")
    expect({ hub:GetTab(), calls }).toEqual({ "Sample", { "hide", "show" } })
    MF:Close()
    expect(calls).toEqual({ "hide", "show", "hide" })
    MF:Open()
    expect({ MF:GetPage(), hub:GetTab(), calls }).toEqual({ "Reminders", "Sample", { "hide", "show", "hide", "show" } })
    MF:Open("Settings")
    expect(calls).toEqual({ "hide", "show", "hide", "show", "hide" })
    MF:Open("Reminders") -- the hub itself: the remembered tab
    expect(hub:GetTab()).toBe("Sample")
    Sample.OnPageShow, Sample.OnPageHide = function() end, function() end
  end)

  it("drops the tab of a module switched off, and moves to the first tab if it was showing", function()
    local hub = Hubs:GetPage("Reminders")
    ns.ModuleManager:SetEnabled("Sample", false)
    expect({ tabIds("Reminders"), hub:GetTab(), #hub.tabs.tabs, hub:GetTabFrame("Sample"):IsShown() })
      .toEqual({ { "Notifications" }, "Notifications", 1, false })
    ns.ModuleManager:SetEnabled("Sample", true)
    expect({ tabIds("Reminders"), hub:GetTab() }).toEqual({ { "Notifications", "Sample" }, "Notifications" })
    expect(ctl.errors).toEqual({})
  end)
end)
