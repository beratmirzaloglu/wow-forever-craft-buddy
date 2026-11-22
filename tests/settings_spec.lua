-- UI/Shell/SettingsPage (P7-3, docs/04-UI-UX.md §4.7): every group, controls writing the DB and the
-- services reacting, rows that depend on other settings, the language and integrations, and the
-- two-click reset.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local MF, SettingsPage = ns.UI.MainFrame, ns.UI.SettingsPage
local Pure = SettingsPage.Pure

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function settle() ctl.Advance(0) end

describe("SettingsPage.Pure", function()
  it("names a badge for each integration state", function()
    expect({ Pure.BadgeFor("active") }).toEqual({ "success", "STATUS_ACTIVE" })
    expect({ Pure.BadgeFor("not_detected") }).toEqual({ "neutral", "STATUS_NOT_FOUND" })
    expect({ Pure.BadgeFor("safe_mode") }).toEqual({ "warning", "STATUS_SAFE_MODE" })
    expect(Pure.BadgeFor("pending")).toBeNil()
  end)
end)

describe("Settings page", function()
  local page

  it("is the window's Settings page, built when first shown, in three tabs without module cards (4.0)", function()
    expect(SettingsPage:GetPage()).toBeNil()
    MF:Open("Settings")
    page = SettingsPage:GetPage()
    local ids, tabs = {}, {}
    for _, card in ipairs(SettingsPage.Groups()) do ids[#ids + 1] = card.tab .. ":" .. card.id end
    expect(ids).toEqual({ "general:general", "general:profiles", "advanced:modules", "advanced:compat", "advanced:data", "advanced:about" })
    for i, tab in ipairs(page.tabs.tabs) do tabs[i] = tab.label:GetText() end
    expect(tabs).toEqual({ "General", "Features", "Advanced" }) -- maps and routes: the Navigation page
    expect({ page.title:GetText(), page:GetTab(), page.built.general:IsShown(), page.built.advanced }).toEqual({ "Settings", "general", true, nil })
    expect({ page:GetCard("general").overline:GetText(), page:GetCard("module.Services") }).toEqual({ "GENERAL", nil })
  end)

  it("shows a tab's cards from the tab row and remembers the tab", function()
    fire(page.tabs.tabs[3], "OnClick", "LeftButton")
    expect({ page:GetTab(), page.built.advanced:IsShown(), page.built.general:IsShown(), ns.DB:Get("window").tabs.Settings })
      .toEqual({ "advanced", true, false, "advanced" })
    page:SelectTab("general")
    expect(page:Reveal("compat", "SETTING_SAFE_MODE")).toBe(true)
    expect(page:GetTab()).toBe("advanced")
    expect(page:SelectTab("profiles")).toBe("general") -- a tab of 3.x goes to the tab that holds it now
    page:SelectTab("general")
  end)

  it("switches the language at once and shows Game terms only in Turkish", function()
    local language, terms = page:GetRow("SETTING_LANGUAGE"), page:GetRow("SETTING_TERMS")
    expect({ language.control.segments[1].label:GetText(), language.control.segments[2].label:GetText(), terms:IsShown() })
      .toEqual({ "English", "Türkçe", false })
    fire(language.control.segments[2], "OnClick")
    settle()
    expect({ ns.Locale:Get(), terms:IsShown(), language.label:GetText(), page:GetCard("general").overline:GetText() })
      .toEqual({ "trTR", true, "Dil", "GENEL" })
    fire(terms.control.segments[2], "OnClick")
    expect(ns.Locale:GetGameTerms()).toBe("original")
    fire(terms.control.segments[1], "OnClick")
    fire(language.control.segments[1], "OnClick")
    settle()
    expect({ ns.Locale:Get(), terms:IsShown() }).toEqual({ "enUS", false })
  end)

  it("scales the window, and switches sounds, motion and combat hiding", function()
    local scale = page:GetRow("SETTING_UI_SCALE")
    expect(scale.control.valueText:GetText()).toBe("100%")
    fire(scale.control.slider, "OnValueChanged", 112)
    expect({ ns.DB:Get("settings.uiScale"), MF:GetWindow():GetScale() }).toEqual({ 1.1, 1.1 })
    fire(scale.control.slider, "OnValueChanged", 100)
    fire(page:GetRow("SETTING_SOUNDS").control, "OnClick")
    fire(page:GetRow("SETTING_REDUCE_MOTION").control, "OnClick")
    fire(page:GetRow("SETTING_HIDE_IN_COMBAT").control, "OnClick")
    expect({ ns.DB:Get("settings.sounds"), ns.DB:Get("settings.reduceMotion"), ns.DB:Get("settings.hideInCombat") })
      .toEqual({ false, true, true })
  end)

  it("switches the waypoint pin (Navigation) and the minimap button (General)", function()
    MF:Open("Navigation")
    local nav = ns.Modules.Navigation:GetFrame()
    local minimap = nav:FindRow("waypoint", "SETTING_PINS_MINIMAP")
    expect(minimap.label:GetText()).toBe("Waypoint on the minimap")
    fire(minimap.control, "OnClick")
    settle()
    expect(ns.DB:Get("settings.pins.minimap")).toBe(false)
    fire(minimap.control, "OnClick")
    MF:Open("Settings")
    fire(page:GetRow("SETTING_MINIMAP_BUTTON").control, "OnClick")
    expect({ ns.DB:Get("settings.pins.minimap"), ns.DB:Get("settings.minimapButton.hide") }).toEqual({ true, true })
    expect({ page:GetRow("SETTING_PINS_EDGE"), page:GetRow("SETTING_PINS_COUNT"), page:GetRow("SETTING_PINS_WORLD") })
      .toEqual({ nil, nil, nil })
  end)

  it("picks the waypoint provider from a dropdown, TomTom only when it is there", function()
    MF:Open("Navigation")
    local provider = ns.Modules.Navigation:GetFrame():FindRow("waypoint", "SETTING_PROVIDER").control
    fire(provider, "OnClick", "LeftButton")
    local rows = provider.menu:GetItemRows()
    local texts = {}
    for i, row in ipairs(rows) do texts[i] = row.label:GetText() end
    expect(texts).toEqual({ "Auto", "TomTom", "Blizzard", "CraftBuddy only", "Off" })
    expect({ rows[2].item.disabled, rows[2].item.tooltip, rows[1].item.checked }).toEqual({ true, "SETTING_TOMTOM_MISSING", true })
    fire(rows[2], "OnClick", "LeftButton")
    expect(ns.DB:Get("settings.waypointProvider")).toBe("auto")
    fire(rows[4], "OnClick", "LeftButton")
    expect({ ns.DB:Get("settings.waypointProvider"), provider.label:GetText() }).toEqual({ "craftbuddy", "CraftBuddy only" })
    fire(provider, "OnClick", "LeftButton")
    fire(provider.menu:GetItemRows()[3], "OnClick", "LeftButton")
    expect(ns.DB:Get("settings.waypointProvider")).toBe("blizzard")
    MF:Open("Settings")
  end)

  it("switches modules; their own settings are on their pages now", function()
    local infoBar = page:GetRow("MODULE_INFOBAR_TITLE")
    expect(infoBar.desc:GetText()).toBe(ns.L.MODULE_INFOBAR_DESC)
    fire(infoBar.control, "OnClick")
    settle()
    expect(ns.ModuleManager:Get("InfoBar").enabled).toBe(false)
    fire(infoBar.control, "OnClick")
    settle()
    expect({ ns.ModuleManager:Get("InfoBar").enabled, page:GetRow("INFOBAR_CLOCK_SHOW") }).toEqual({ true, nil })
  end)

  it("shows each integration's state, and safe mode turns them all off", function()
    local tomtom = page:GetRow("COMPAT_TOMTOM")
    expect({ tomtom.badge.label:GetText(), tomtom.badge.variant, tomtom.desc:GetText(), tomtom.control:IsEnabled() })
      .toEqual({ "NOT FOUND", "neutral", "not found", true })
    fire(tomtom.control, "OnClick")
    settle()
    expect({ ns.DB:Get("settings.integrations.tomtom"), tomtom.badge.label:GetText() }).toEqual({ false, "OFF" })
    fire(tomtom.control, "OnClick")
    fire(page:GetRow("SETTING_SAFE_MODE").control, "OnClick")
    settle()
    expect({ ns.Integrations:IsSafeMode(), tomtom.badge.label:GetText(), tomtom.badge.variant, tomtom.control:IsEnabled() })
      .toEqual({ true, "SAFE MODE", "warning", false })
    fire(page:GetRow("SETTING_SAFE_MODE").control, "OnClick")
    settle()
    expect({ ns.Integrations:IsSafeMode(), tomtom.control:IsEnabled() }).toEqual({ false, true })
  end)

  it("tells the version and the license", function()
    expect({ page:GetRow("SETTING_VERSION").control:GetText(), page:GetRow("SETTING_LICENSE").control:GetText() })
      .toEqual({ ns.version, "GPL-3.0" })
    expect({ page:GetRow("SETTING_LEARNED"), page:GetRow("SETTING_EXPORT") }).toEqual({ nil, nil })
  end)

  it("resets only on a second click", function()
    local reset = page:GetRow("SETTING_RESET").control
    expect(reset.variant).toBe("danger")
    fire(reset, "OnClick", "LeftButton")
    expect({ reset.label:GetText(), ctl.reloaded, ns.DB:Get("settings.sounds") }).toEqual({ "Click again to reset", false, false })
    ctl.Advance(5)
    expect(reset.label:GetText()).toBe("Reset")
    fire(reset, "OnClick", "LeftButton")
    fire(reset, "OnClick", "LeftButton")
    expect({ ns.UI.SettingsPage.ReloadWanted(), ns.DB:Get("settings.sounds"), ns.DB:Get("settings.pins.minimap") })
      .toEqual({ true, true, true }) -- the player reloads (Forever blocks ReloadUI from an addon)
    expect(#ctl.errors).toBe(0)
  end)
end)
