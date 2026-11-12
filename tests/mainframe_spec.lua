-- UI/Shell/MainFrame (P7-1, P23-12, docs/04-UI-UX.md §4.5, 25 §3.3): built on first open, saved place /
-- size / page, clamped size and scale, live location chip, the footer (waypoint, location, hint, Support,
-- version), page hosting with a placeholder, ESC, sounds, hiding in combat and language changes. Dragging, resizing and the open animation
-- themselves are checked in game (09 §0 9l).

local sounds = {}
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  SOUNDKIT = { IG_MAINMENU_OPEN = 850, IG_MAINMENU_CLOSE = 851 },
  PlaySound = function(id) sounds[#sounds + 1] = id end,
} })
local MF = ns.UI.MainFrame
local Pure = MF.Pure
local L = ns.L

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

-- The position the window reads (Position:Get / GetUnavailableReason).
local Position = ns.Services.Position
local fakePos, fakeReason
Position.Get = function() return fakePos end
Position.GetUnavailableReason = function() return fakeReason end
ns.Compat.GetMapName = function(id) return id == 1429 and "Elwynn Forest" or nil end
-- The waypoint the footer reads.
local fakeWaypoint, cleared
ns.Services.Waypoints.GetActive = function() return fakeWaypoint end
ns.Services.Waypoints.Clear = function() cleared = true; fakeWaypoint = nil end

local function contains(list, value)
  for _, v in ipairs(list) do if v == value then return true end end
  return false
end

describe("MainFrame.Pure", function()
  it("keeps the saved size inside 640 × 420 … 1120 × 820", function()
    expect({ Pure.ClampSize(2000, 100) }).toEqual({ 1120, 420 })
    expect({ Pure.ClampSize(800, 600) }).toEqual({ 800, 600 })
    expect({ Pure.ClampSize(nil, "x") }).toEqual({ 840, 580 })
    expect({ Pure.ClampSize(800, 440) }).toEqual({ 800, 440 }) -- the sidebar scrolls: no taller minimum (P23-7)
  end)

  it("says on the footer's left the waypoint, else a location that is not live, else a hint", function()
    expect({ Pure.FooterLeft({}, "Woo Ping · 1.2k yd", "success", "x") }).toEqual({ "waypoint", "Woo Ping · 1.2k yd" })
    expect({ Pure.FooterLeft(nil, nil, "warning", "In a dungeon") }).toEqual({ "location", "In a dungeon" })
    expect({ Pure.FooterLeft(nil, nil, "success", "Live") }).toEqual({ "hint", "Tip: Shift + right-click the world map for directions" })
  end)

  it("restores a saved place and falls back to the centre", function()
    expect({ Pure.Place({ point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 10, y = 20 }) }).toEqual({ "TOPLEFT", "BOTTOMLEFT", 10, 20 })
    expect({ Pure.Place({ point = "NOPE", x = 5, y = 5 }) }).toEqual({ "CENTER", "CENTER", 5, 5 })
    expect({ Pure.Place({ point = "TOP", x = "a" }) }).toEqual({ "TOP", "TOP", 0, 0 })
    expect({ Pure.Place(nil) }).toEqual({ "CENTER", "CENTER", 0, 0 })
  end)

  it("keeps the UI scale between 80 and 130 %", function()
    expect({ Pure.ClampScale(2), Pure.ClampScale(0.5), Pure.ClampScale(nil), Pure.ClampScale(1.1) }).toEqual({ 1.3, 0.8, 1, 1.1 })
  end)
end)

describe("MainFrame", function()
  it("is built on first open, where and as big as it was left", function()
    expect(MF:GetWindow()).toBeNil()
    local db = ns.DB:Get("window")
    db.w, db.h, db.point, db.relPoint, db.x, db.y = 800, 700, "TOPLEFT", "TOPLEFT", 100, -50
    fakePos = { uiMapID = 1429, x = 0.412, y = 0.658, live = true }
    expect(env.CraftBuddy:Toggle()).toBe(true)
    local window = MF:GetWindow()
    local point, rel, relPoint, x, y = window:GetPoint(1)
    expect({ window:GetWidth(), window:GetHeight(), point, rel == env.UIParent, relPoint, x, y })
      .toEqual({ 800, 700, "TOPLEFT", true, "TOPLEFT", 100, -50 })
    expect({ env.CraftBuddyMainFrame == window, contains(env.UISpecialFrames, "CraftBuddyMainFrame"), sounds })
      .toEqual({ true, true, { 850 } })
  end)

  it("shows the live location in the chip and the footer while open", function()
    local window = MF:GetWindow()
    expect({ window.chip.label:GetText(), window.chip.dot.craftbuddyToken }).toEqual({ "Elwynn Forest · 41.2, 65.8", "success" })
    local footer = window.footer
    expect({ footer.kind, footer.status:GetText(), footer.dot:IsShown(), footer.pin:IsShown(), footer.version:GetText(), footer.support.label:GetText() })
      .toEqual({ "hint", "Tip: Shift + right-click the world map for directions", false, false, "v" .. ns.version, "Support" })
    expect(contains(Position:GetUsers(), "UI.MainFrame")).toBe(true)
    fakePos, fakeReason = { uiMapID = 1429, x = 0.412, y = 0.658, live = false }, "instance"
    ns.Bus:Send("CRAFTBUDDY_LOCATION_UNAVAILABLE", "instance")
    expect({ window.footer.status:GetText(), window.footer.dot.craftbuddyToken, window.footer.dot:IsShown() })
      .toEqual({ "In a dungeon · last known position", "warning", true })
    fakePos, fakeReason = nil, "unknown"
    ns.Bus:Send("CRAFTBUDDY_POSITION_CHANGED")
    expect({ window.chip.label:GetText(), window.footer.status:GetText() }).toEqual({ "Location unknown", "Your location isn't known yet" })
    fakePos, fakeReason = { uiMapID = 1429, x = 0.412, y = 0.658, live = true }, nil
    ns.Bus:Send("CRAFTBUDDY_POSITION_CHANGED")
  end)

  it("shows the active waypoint in the footer, with a button that takes it away", function()
    local footer = MF:GetWindow().footer
    fakeWaypoint = { title = "Woo Ping", m = 1429, x = 0.5, y = 0.5 } -- no world position: where it is
    ns.Bus:Send("CRAFTBUDDY_WAYPOINT_CHANGED", fakeWaypoint, "set")
    expect({ footer.kind, footer.status:GetText(), footer.pin:IsShown(), footer.clear:IsShown(), footer.dot:IsShown() })
      .toEqual({ "waypoint", "Woo Ping · Elwynn Forest", true, true, false })
    fire(footer.clear, "OnClick", "LeftButton")
    expect({ cleared, footer.kind, footer.clear:IsShown() }).toEqual({ true, "hint", false })
  end)

  it("opens Support from the footer, and drops the link with its setting", function()
    local footer = MF:GetWindow().footer
    fire(footer.support, "OnClick", "LeftButton")
    expect(MF:GetPage()).toBe("Support")
    ns.DB:Set("settings.showSupport", false)
    expect(footer.support:IsShown()).toBe(false)
    ns.DB:Set("settings.showSupport", true)
    expect(footer.support:IsShown()).toBe(true)
    MF:Open("Professions")
  end)

  it("remembers where it was dragged and how big it was made", function()
    local window = MF:GetWindow()
    window:ClearAllPoints()
    window:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 300.4, 200.6) -- where the client leaves it
    fire(window.header, "OnDragStop")
    local db = ns.DB:Get("window")
    expect({ db.point, db.relPoint, db.x, db.y }).toEqual({ "BOTTOMLEFT", "BOTTOMLEFT", 300, 201 })
    window:SetSize(2000, 100)
    fire(window.grip, "OnMouseUp")
    expect({ db.w, db.h, window:GetWidth(), window:GetHeight(), MF:GetMinHeight() }).toEqual({ 1120, 420, 1120, 420, 420 })
  end)

  it("follows the UI scale setting", function()
    ns.DB:Set("settings.uiScale", 1.2)
    expect(MF:GetWindow():GetScale()).toBe(1.2)
    ns.DB:Set("settings.uiScale", 3)
    expect(MF:GetWindow():GetScale()).toBe(1.3)
    ns.DB:Set("settings.uiScale", 1)
  end)

  it("hosts pages, made once, with a placeholder for pages that do not exist yet", function()
    local window = MF:GetWindow()
    -- The remembered Professions page is the module's own page.
    expect({ MF:GetPage(), window.placeholder:IsShown(), ns.Modules.Professions.Page:GetFrame():IsShown() })
      .toEqual({ "Professions", false, true })
    local made, shown, hidden, changes = 0, 0, 0, {}
    ns.Bus:Listen("CRAFTBUDDY_PAGE_CHANGED", function(id) changes[#changes + 1] = tostring(id) end, "test")
    MF:RegisterPage("Test", {
      create = function(parent) made = made + 1; return env.CreateFrame("Frame", nil, parent) end,
      onShow = function() shown = shown + 1 end, onHide = function() hidden = hidden + 1 end,
    })
    env.CraftBuddy:Open("Test")
    expect({ made, shown, hidden, MF:GetPage(), ns.DB:Get("window.page"), window.placeholder:IsShown() })
      .toEqual({ 1, 1, 0, "Test", "Test", false })
    MF:Open("Missing")
    expect({ MF:GetPage(), window.placeholder:IsShown(), hidden }).toEqual({ nil, true, 1 })
    MF:Open("Test")
    MF:Close()
    MF:Toggle() -- back on the same page: shown again, not made again
    expect({ made, shown, hidden, MF:GetPage() }).toEqual({ 1, 3, 2, "Test" })
    expect(changes).toEqual({ "Test", "nil", "Test" })
    ns.Bus:UnlistenAll("test")
  end)

  it("shows an enabled module's page and hides a disabled one's", function()
    local m = ns.ModuleManager:Get("Conveniences")
    local calls = {}
    m.CreatePage = function(self, parent) calls[#calls + 1] = self == m; return env.CreateFrame("Frame", nil, parent) end
    m.OnPageShow = function(self) calls[#calls + 1] = "show" end
    MF:Open("Conveniences")
    expect({ MF:GetPage(), calls }).toEqual({ "Conveniences", { true, "show" } })
    m.enabled = false
    MF:Open("Test")
    MF:Open("Conveniences")
    expect({ MF:GetPage(), MF:GetWindow().placeholder:IsShown() }).toEqual({ nil, true })
    m.enabled, m.CreatePage, m.OnPageShow = true, nil, nil
  end)

  it("closes with a sound, and steps aside in combat only when asked", function()
    local window = MF:GetWindow()
    MF:Open("Test")
    for i = #sounds, 1, -1 do sounds[i] = nil end
    MF:Close()
    expect({ window:IsShown(), sounds, contains(Position:GetUsers(), "UI.MainFrame") }).toEqual({ false, { 851 }, false })
    MF:Open()
    ctl.Fire("PLAYER_REGEN_DISABLED")
    expect(window:IsShown()).toBe(true) -- hideInCombat is off by default
    ns.DB:Set("settings.hideInCombat", true)
    for i = #sounds, 1, -1 do sounds[i] = nil end
    ctl.Fire("PLAYER_REGEN_DISABLED")
    expect({ window:IsShown(), sounds }).toEqual({ false, {} })
    ctl.Fire("PLAYER_REGEN_ENABLED")
    expect({ window:IsShown(), MF:GetPage() }).toEqual({ true, "Test" })
    ns.DB:Set("settings.hideInCombat", false)
    ns.DB:Set("settings.sounds", false)
    MF:Toggle()
    MF:Toggle()
    expect(sounds).toEqual({})
    ns.DB:Set("settings.sounds", true)
  end)

  it("writes the footer in the new language at once", function()
    local window = MF:GetWindow()
    ns.Locale:Set("trTR")
    expect({ window.footer.status:GetText(), window.footer.support.label:GetText() })
      .toEqual({ "İpucu: yol tarifi için dünya haritasında Shift + sağ tık", "Destek" })
    ns.Locale:Set("enUS")
    expect(#ctl.errors).toBe(0)
  end)
end)
