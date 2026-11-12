-- UI/Shell/Hubs (P23-8, 25 §2, §6.3): a hub groups pages as tabs under one sidebar item. Modules join with
-- hub = "<id>", core tabs with AddTab; a module's page id opens the hub on its tab, the tab is
-- remembered, the tab's page shows and hides with the window, and the tabs follow modules switched
-- off and on. A card page inside a hub leaves its title out.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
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
  it("knows Screen and Reminders, their tabs in order and which hub a page is in", function()
    expect(tabIds("Screen")).toEqual({ "InfoBar", "Threat", "CombatText", "Interface" })
    expect(tabIds("Reminders")).toEqual({ "Notifications", "Skills" })
    expect({ Hubs:HubOf("Threat") }).toEqual({ "Screen", "Threat" })
    expect({ Hubs:HubOf("Notifications") }).toEqual({ "Reminders", "Notifications" })
    expect({ Hubs:HubOf("Services"), Hubs:IsVisible("Screen"), Hubs:IsVisible("Nope") }).toEqual({ nil, true, false })
  end)

  it("opens a module's page as its hub on that tab, with the tab's title left out", function()
    MF:Open("CombatText")
    local hub = Hubs:GetPage("Screen")
    expect({ MF:GetPage(), hub:GetTab(), hub.title:GetText(), hub.subtitle:GetText() })
      .toEqual({ "Screen", "CombatText", "Screen", "Everything Nestie puts on your screen" })
    local tabs = {}
    for i, tab in ipairs(hub.tabs.tabs) do tabs[i] = tab.label:GetText() end
    expect(tabs).toEqual({ "Info Bar", "Threat", "Damage numbers", "Game bars" })
    local page = hub:GetTabFrame("CombatText")
    expect({ page:IsShown(), page.embedded, page.title:IsShown(), ns.DB:Get("window.page"), ns.DB:Get("window").tabs.Screen })
      .toEqual({ true, true, false, "Screen", "CombatText" })
    expect(hub:GetTabFrame("InfoBar")).toBeNil() -- not built: the hub opened on the tab asked for
  end)

  it("switches tabs from the tab row, hiding the old tab's page and telling it", function()
    local hub = Hubs:GetPage("Screen")
    local m = ns.ModuleManager:Get("Threat")
    local calls = {}
    local show, hide = m.OnPageShow, m.OnPageHide
    m.OnPageShow = function(self) calls[#calls + 1] = "show"; show(self) end
    m.OnPageHide = function(self) calls[#calls + 1] = "hide"; hide(self) end
    fire(hub.tabs.tabs[2], "OnClick", "LeftButton")
    expect({ hub:GetTab(), hub:GetTabFrame("CombatText"):IsShown(), hub:GetTabFrame("Threat"):IsShown(), calls })
      .toEqual({ "Threat", false, true, { "show" } })
    MF:Close()
    expect(calls).toEqual({ "show", "hide" })
    MF:Open()
    expect({ MF:GetPage(), hub:GetTab(), calls }).toEqual({ "Screen", "Threat", { "show", "hide", "show" } })
    MF:Open("Settings")
    expect(calls).toEqual({ "show", "hide", "show", "hide" })
    MF:Open("Screen") -- the hub itself: the remembered tab
    expect(hub:GetTab()).toBe("Threat")
    m.OnPageShow, m.OnPageHide = show, hide
  end)

  it("drops the tab of a module switched off, and moves to the first tab if it was showing", function()
    local hub = Hubs:GetPage("Screen")
    ns.ModuleManager:SetEnabled("Threat", false)
    expect({ tabIds("Screen"), hub:GetTab(), #hub.tabs.tabs, hub:GetTabFrame("Threat"):IsShown() })
      .toEqual({ { "InfoBar", "CombatText", "Interface" }, "InfoBar", 3, false })
    ns.ModuleManager:SetEnabled("Threat", true)
    expect({ tabIds("Screen"), hub:GetTab() }).toEqual({ { "InfoBar", "Threat", "CombatText", "Interface" }, "InfoBar" })
    expect(ctl.errors).toEqual({})
  end)
end)
