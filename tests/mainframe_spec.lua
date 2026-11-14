-- UI/Shell/MainFrame (C1-3, docs/26 §4.1): built on first open, saved place / size / page, clamped size and
-- scale, no header bar or footer (the sidebar runs full height, a drag strip and a close button sit over the
-- content), page hosting with a placeholder, the first profession when nothing is remembered, ESC, sounds,
-- hiding in combat. Dragging, resizing and the open animation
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
    expect(env.CraftBuddy:Toggle()).toBe(true)
    local window = MF:GetWindow()
    local point, rel, relPoint, x, y = window:GetPoint(1)
    expect({ window:GetWidth(), window:GetHeight(), point, rel == env.UIParent, relPoint, x, y })
      .toEqual({ 800, 700, "TOPLEFT", true, "TOPLEFT", 100, -50 })
    expect({ env.CraftBuddyMainFrame == window, contains(env.UISpecialFrames, "CraftBuddyMainFrame"), sounds })
      .toEqual({ true, true, { 850 } })
    -- No Overview: nothing remembered opens the first profession the character has, else the first page.
    expect(MF:GetPage()).toBe(MF:DefaultPage())
    expect({ window.chip, window.footer, window.close:IsShown(), window.sidebar:IsShown() }).toEqual({ nil, nil, true, true })
  end)

  it("closes from its close button", function()
    local window = MF:GetWindow()
    fire(window.close, "OnClick", "LeftButton")
    expect(window:IsShown()).toBe(false)
    MF:Open("Settings")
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
    expect({ MF:GetPage(), window.placeholder:IsShown() }).toEqual({ "Settings", false })
    local made, shown, hidden, changes = 0, 0, 0, {}
    ns.Bus:Listen("CRAFTBUDDY_PAGE_CHANGED", function(id) changes[#changes + 1] = tostring(id) end, "test")
    MF:RegisterPage("Test", {
      create = function(parent) made = made + 1; return env.CreateFrame("Frame", nil, parent) end,
      onShow = function() shown = shown + 1 end, onHide = function() hidden = hidden + 1 end,
    })
    env.CraftBuddy:Open("Test")
    expect({ made, shown, hidden, MF:GetPage(), ns.DB:Get("window.page"), window.placeholder:IsShown() })
      .toEqual({ 1, 1, 0, "Test", "Test", false })
    MF:Open("NoSuchPage")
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
    expect({ window:IsShown(), sounds }).toEqual({ false, { 851 } })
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
end)

describe("MainFrame in combat", function()
  it("opens after the fight when the game would refuse it, and says so", function()
    local MF = ns.UI.MainFrame
    MF:Close()
    local window = MF:GetWindow()
    local combat = true
    env.InCombatLockdown = function() return combat end
    window.IsProtected = function() return true end
    local before = #ctl.chat
    expect(MF:Open("Settings")).toBe(false)
    expect({ window:IsShown(), ctl.chat[before + 1] }).toEqual({ false,
      "|cffe8a84aCraftBuddy|r: The game does not let CraftBuddy open during combat; it opens when the fight ends." })
    combat = false
    ctl.Fire("PLAYER_REGEN_ENABLED")
    expect({ window:IsShown(), MF:GetPage() }).toEqual({ true, "Settings" })
    combat = true
    MF:Close()
    expect(window:IsShown()).toBe(true) -- the game would refuse: it stays, the chat says why
    combat = false
    MF:Close()
    expect(window:IsShown()).toBe(false)
    window.IsProtected = nil
    env.InCombatLockdown = nil
  end)

  it("steps aside as a fight starts while a secure button sits on it, and comes back after", function()
    local MF = ns.UI.MainFrame
    local window = MF:GetWindow()
    MF:Open("Settings")
    window.IsProtected = function() return true end
    ctl.Fire("PLAYER_REGEN_DISABLED") -- before the lockdown (user report 2026-11-14: "Interface action failed")
    expect(window:IsShown()).toBe(false)
    ctl.Fire("PLAYER_REGEN_ENABLED")
    expect({ window:IsShown(), MF:GetPage() }).toEqual({ true, "Settings" })
    window.IsProtected = nil
    ctl.Fire("PLAYER_REGEN_DISABLED") -- nothing secure on it: it stays
    expect(window:IsShown()).toBe(true)
    ctl.Fire("PLAYER_REGEN_ENABLED")
    MF:Close()
  end)
end)
