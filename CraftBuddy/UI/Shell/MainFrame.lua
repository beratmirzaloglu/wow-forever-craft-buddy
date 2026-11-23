-- The main window (docs/26 §4.2, ui-mockup-v4.html §1–§2, C1-3): the sidebar runs the window's full height (the
-- brand, the search box, the player's professions, the general pages, Settings and Support at the bottom; UI.Sidebar
-- fills it) and the page area takes the rest, with the close button in the top-right corner. No header strip and no
-- footer: the page names itself, the Nav Pill tells the waypoint. Created on first open. Moved by the strip over
-- the page area's top (window.header) and by the brand, resized from the bottom-right grip within
-- 640 × 420 … 1120 × 820, kept on screen, closed by ESC; place, size and page are remembered (CraftBuddyDB.window)
-- and settings.uiScale scales it. Opens with alpha 0→1 and scale 0.98→1 (120 ms) unless motion is reduced. With
-- settings.hideInCombat it steps aside while in combat.
--
--   ns.UI.MainFrame:Toggle()          -- bare /craftbuddy, CraftBuddy:Toggle(), the key binding (P7-4)
--   ns.UI.MainFrame:Open("Conveniences")  -- CraftBuddy:Open(pageId); nil opens the last page
--   ns.UI.MainFrame:RegisterPage("Settings", { create = fn(parent) -> frame, onShow = fn, onHide = fn })
--
-- Pages: a module with CreatePage(parent) is the page with its name; core pages (Settings) register
-- themselves. A page frame is made the first time it is shown and filled into the page area; its
-- OnPageShow / OnPageHide (onShow / onHide) follow. CRAFTBUDDY_PAGE_CHANGED (id) tells the sidebar.
-- An enabled module without CreatePage (and a page registered without create) is still a page: it
-- is selected and shows the placeholder. An unknown id or a disabled module shows it too, with no
-- current page. When the remembered page is gone, Open() starts on DefaultPage().
-- There is no Overview (docs/26 §11): the window opens on the last page, else the first profession.
--
-- Classic theme (ADR-081): the window is the game's panel frame (UI/Widgets/Skin.lua "window"): the metal frame over
-- the rock, "CraftBuddy" in gold in the title strip (which moves the window), the red close button in its corner, and
-- the sidebar in an inset panel under the strip. MainFrame.ApplyTheme lays the parts out for the theme in use.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type, tonumber = ipairs, pairs, type, tonumber
local math_max, math_min, math_floor = math.max, math.min, math.floor

local MainFrame = {}
UI.MainFrame = MainFrame

local Pure = {}
MainFrame.Pure = Pure

local NAME = "CraftBuddyMainFrame"
local OWNER = "UI.MainFrame"
local LIVE_OWNER = "UI.MainFrame.live" -- listeners that only run while the window is shown
local GRIP = 12
local SCALE_MIN, SCALE_MAX = 0.8, 1.3

local POINTS = {
  TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
  BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

---------------------------------------------------------------------------
-- Pure: saved size, place and scale
---------------------------------------------------------------------------

-- A saved size inside the window's bounds; missing values take the default size.
function Pure.ClampSize(w, h)
  local size = Theme.size
  w = tonumber(w) or size.windowWidth
  h = tonumber(h) or size.windowHeight
  return math_max(size.windowMinWidth, math_min(size.windowMaxWidth, w)),
    math_max(size.windowMinHeight, math_min(size.windowMaxHeight, h))
end

-- point, relativePoint, x, y from CraftBuddyDB.window; anything unusable falls back to the centre.
function Pure.Place(saved)
  saved = type(saved) == "table" and saved or {}
  local point = POINTS[saved.point] and saved.point or "CENTER"
  local relPoint = POINTS[saved.relPoint] and saved.relPoint or point
  local x, y = tonumber(saved.x), tonumber(saved.y)
  if not x or not y then return point, relPoint, 0, 0 end
  return point, relPoint, x, y
end

function Pure.ClampScale(scale)
  scale = tonumber(scale) or 1
  return math_max(SCALE_MIN, math_min(SCALE_MAX, scale))
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

local window
local registered = {} -- id -> page definition (core pages)
local built = {} -- id -> { def, frame }
local currentPage
local hiddenForCombat = false
local afterCombat -- { page } the window waits to open at the end of a fight, or nil
local skipPageShow = false -- Open is about to switch pages: the old one is not shown on the way

local function saved()
  return ns.DB:Get("window")
end

local function playSound(kit)
  if ns.DB:Get("settings.sounds") == false then return end
  if type(PlaySound) == "function" and type(SOUNDKIT) == "table" and SOUNDKIT[kit] then
    PlaySound(SOUNDKIT[kit])
  end
end

---------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------

-- def: { create = fn(parent) -> frame, onShow, onHide }; without create the page is known (the
-- sidebar can select it) and shows the placeholder.
function MainFrame:RegisterPage(id, def)
  registered[id] = def or {}
end

function MainFrame:IsRegistered(id)
  return registered[id] ~= nil
end

-- A page is a registered core page or an enabled module (with or without CreatePage).
local function pageDef(id)
  if id == nil then return nil end
  if registered[id] then return registered[id] end
  local m = ns.ModuleManager:Get(id)
  if m and m.enabled then
    return {
      module = m,
      create = type(m.CreatePage) == "function" and function(parent) return m:CreatePage(parent) end or nil,
      onShow = type(m.OnPageShow) == "function" and function() m:OnPageShow() end or nil,
      onHide = type(m.OnPageHide) == "function" and function() m:OnPageHide() end or nil,
    }
  end
end

-- The first profession, else the first page in sidebar order, else Settings: where the window opens when the
-- remembered page is gone.
function MainFrame:DefaultPage()
  if UI.Sidebar and UI.Sidebar.FirstPage then
    local first = UI.Sidebar.FirstPage()
    if first and pageDef(first) then return first end
  end
  for _, group in ipairs(ns.ModuleManager:GetGroups()) do
    for _, m in ipairs(group.modules) do
      if not m.navHidden then return m.name end
    end
  end
  if registered.Settings then return "Settings" end
end

function MainFrame:IsPage(id)
  return pageDef(id) ~= nil
end

-- onShow / onHide run once per change: a page is "shown" while it is current and the window is.
local function setPageShown(id, shown)
  local page = id and built[id]
  if not page or page.visible == shown then return end
  page.visible = shown
  local fn = shown and page.def.onShow or page.def.onHide
  if fn then Util.SafeCallKeep("page:" .. id, fn) end
end

local function hideCurrent()
  local page = currentPage and built[currentPage]
  if page then
    page.frame:Hide()
    setPageShown(currentPage, false)
  end
  window.placeholder:Hide()
end

-- Shows a page in the page area. Returns true when a page frame shows; a known page without one
-- (not built yet, or its CreatePage failed) and an unknown id show the placeholder, and only a
-- known page becomes the current one.
function MainFrame:ShowPage(id)
  if not window then return false end
  hideCurrent()
  local def = pageDef(id)
  if not def then
    currentPage = nil
    window.placeholder:Show()
    ns.Bus:Send("CRAFTBUDDY_PAGE_CHANGED", nil)
    return false
  end
  local page = built[id]
  if page and page.def.module ~= def.module then page = nil end
  if not page and def.create then
    local ok, frame = Util.SafeCallKeep("page:" .. id, def.create, window.content)
    if ok and type(frame) == "table" then
      frame:SetParent(window.content)
      frame:ClearAllPoints()
      frame:SetAllPoints(window.content)
      page = { def = def, frame = frame }
      built[id] = page
    end
  end
  currentPage = id
  saved().page = id
  if page then
    page.def = def
    page.frame:Show()
    if window:IsShown() then setPageShown(id, true) end
  else
    window.placeholder:Show()
  end
  ns.Bus:Send("CRAFTBUDDY_PAGE_CHANGED", id)
  return page ~= nil
end

function MainFrame:GetPage()
  return currentPage
end

-- A page's frame once it was built (the search reveals a row on it), else nil.
function MainFrame:GetPageFrame(id)
  local page = built[id]
  return page and page.frame or nil
end

-- The page area (Sidebar and tests), nil before the first open.
function MainFrame:GetWindow()
  return window
end

---------------------------------------------------------------------------
-- Place, size, scale
---------------------------------------------------------------------------

local function savePlace()
  local point, _, relPoint, x, y = window:GetPoint(1)
  if not point then return end
  local db = saved()
  db.point, db.relPoint = point, relPoint
  db.x, db.y = math_floor(x + 0.5), math_floor(y + 0.5)
end

local function saveSize()
  local w, h = Pure.ClampSize(window:GetWidth(), window:GetHeight())
  window:SetSize(w, h)
  local db = saved()
  db.w, db.h = w, h
end

local function applyPlace()
  local db = saved()
  window:SetSize(Pure.ClampSize(db.w, db.h))
  local point, relPoint, x, y = Pure.Place(db)
  window:ClearAllPoints()
  window:SetPoint(point, UIParent, relPoint, x, y)
end

local function applyScale()
  window:SetScale(Pure.ClampScale(ns.DB:Get("settings.uiScale")))
end

local function setResizeBounds()
  local size = Theme.size
  window:SetResizable(true)
  if window.SetResizeBounds then
    window:SetResizeBounds(size.windowMinWidth, size.windowMinHeight, size.windowMaxWidth, size.windowMaxHeight)
  else
    if window.SetMinResize then window:SetMinResize(size.windowMinWidth, size.windowMinHeight) end
    if window.SetMaxResize then window:SetMaxResize(size.windowMaxWidth, size.windowMaxHeight) end
  end
end

-- The window's minimum height (tests, debugging): the theme's, whatever the sidebar holds.
function MainFrame:GetMinHeight()
  return Theme.size.windowMinHeight
end

---------------------------------------------------------------------------
-- Open animation (AnimationGroup; instant with reduced motion)
---------------------------------------------------------------------------

local function playOpen()
  if not Theme.motion.enabled then return end
  local group = window.openAnim
  if group == nil then
    group = window.CreateAnimationGroup and window:CreateAnimationGroup() or false
    if group then
      local alpha = group:CreateAnimation("Alpha")
      alpha:SetFromAlpha(0)
      alpha:SetToAlpha(1)
      local scale = group:CreateAnimation("Scale")
      local from = Theme.motion.windowScaleFrom
      if scale.SetScaleFrom then
        scale:SetScaleFrom(from, from)
        scale:SetScaleTo(1, 1)
      else
        scale:SetFromScale(from, from)
        scale:SetToScale(1, 1)
      end
      scale:SetOrigin("CENTER", 0, 0)
      for _, anim in ipairs({ alpha, scale }) do
        anim:SetDuration(Theme.motion.windowOpen)
        anim:SetSmoothing("OUT")
      end
    end
    window.openAnim = group
  end
  if group then
    group:Stop()
    group:Play()
  end
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------

-- While the window is open, the characters store hears the profession window (Services/Characters): opening a
-- profession then teaches the guide your recipes even with every feature off; closing the window stops it.
local function onShow()
  if ns.Services.Characters then ns.Services.Characters:Use("UI.MainFrame") end
  if not skipPageShow then setPageShown(currentPage, true) end
end

local function onHide()
  if ns.Services.Characters then ns.Services.Characters:Release("UI.MainFrame") end
  setPageShown(currentPage, false)
  if not hiddenForCombat then playSound("IG_MAINMENU_CLOSE") end
end

local function startMoving() window:StartMoving() end
local function stopMoving()
  window:StopMovingOrSizing()
  savePlace()
end

-- The sidebar (UI.Sidebar fills it) down the whole left side, the page area beside it, the close button in the
-- corner and the strip over the page area's top that moves the window (under the pages, so their own controls
-- still take clicks).
local function buildBody()
  local sidebar = CreateFrame("Frame", nil, window)
  sidebar:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)
  sidebar:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 0, 0)
  sidebar:SetWidth(Theme.size.sidebar)
  Widgets.Surface(sidebar, "card") -- the classic inset panel; the modern look is sidebar.bg and the edge
  sidebar.skinKind, sidebar.skinAlways = "inset", true
  sidebar.border:Hide()
  sidebar.fill:Hide()
  sidebar.bg = Widgets.RoundedTexture(sidebar, "BACKGROUND", "window", 1, 2)
  sidebar.bg:ClearAllPoints()
  sidebar.bg:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 1, -1)
  sidebar.bg:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", Theme.radius.window, 1)
  Widgets.Paint(sidebar.bg, "bg.sidebar")
  local edge = sidebar:CreateTexture(nil, "ARTWORK")
  edge:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(edge, "border.subtle")
  if PixelUtil and PixelUtil.SetWidth then PixelUtil.SetWidth(edge, 1) else edge:SetWidth(1) end
  edge:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", 0, -1)
  edge:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", 0, 1)
  sidebar.skinModernOnly = { sidebar.bg, edge }
  window.sidebar = sidebar

  local header = CreateFrame("Frame", nil, window)
  header:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 0, 0)
  header:SetPoint("TOPRIGHT", window, "TOPRIGHT", 0, 0)
  header:SetHeight(Theme.size.header)
  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", startMoving)
  header:SetScript("OnDragStop", stopMoving)
  window.header = header

  window.close = UI.IconButton:Create(window, { icon = "close", tooltipKey = "ACTION_CLOSE",
    onClick = function() window:Hide() end })
  window.close:SetFrameLevel(header:GetFrameLevel() + 5)

  local content = CreateFrame("Frame", nil, window)
  content:SetFrameLevel(header:GetFrameLevel() + 1)
  window.content = content

  window.placeholder = UI.EmptyState:Create(content, { variant = "neutral", icon = "logo",
    titleKey = "WINDOW_EMPTY_TITLE", bodyKey = "WINDOW_EMPTY_BODY" })
  window.placeholder:SetPoint("CENTER", content, "CENTER", 0, 0)
  window.placeholder:Hide()

  -- Resize grip in the bottom-right corner.
  local grip = CreateFrame("Button", nil, window)
  grip:SetSize(GRIP, GRIP)
  grip:SetFrameLevel(content:GetFrameLevel() + 5)
  grip.icon = grip:CreateTexture(nil, "ARTWORK")
  grip.icon:SetAllPoints(grip)
  grip.icon:SetTexture(Theme.texture("grip"))
  Widgets.Paint(grip.icon, "text.muted")
  grip:SetScript("OnEnter", function() Widgets.Paint(grip.icon, "text.secondary") end)
  grip:SetScript("OnLeave", function() Widgets.Paint(grip.icon, "text.muted") end)
  UI.Tooltip:Attach(grip, "ACTION_RESIZE", "ANCHOR_TOP")
  grip:SetScript("OnMouseDown", function() window:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function()
    window:StopMovingOrSizing()
    saveSize()
    savePlace()
  end)
  window.grip = grip
end

-- Lays the window's parts out for the theme in use: the modern window (the sidebar the full height, the close button
-- in the corner, the strip over the page area moves the window) or the game's panel frame (the title strip moves
-- it, the sidebar and the page area sit inside the metal frame).
function MainFrame.ApplyTheme()
  if not window then return end
  local sidebar, header, close, content, grip = window.sidebar, window.header, window.close, window.content, window.grip
  local classic = ns.UI.Skin.Applies(window)
  sidebar:ClearAllPoints()
  header:ClearAllPoints()
  close:ClearAllPoints()
  content:ClearAllPoints()
  grip:ClearAllPoints()
  if classic then
    local w = ns.UI.Skin.WINDOW
    sidebar:SetPoint("TOPLEFT", window, "TOPLEFT", w.insetLeft, -w.insetTop)
    sidebar:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", w.insetLeft, w.insetBottom)
    header:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", window, "TOPRIGHT", -w.close, 0)
    header:SetHeight(w.title)
    close:SetSize(w.close, w.close)
    close:SetPoint("TOPRIGHT", window, "TOPRIGHT", w.closeX, w.closeY)
    local pad = Theme.space[4]
    content:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", pad, -Theme.space[3])
    content:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -(w.insetRight + pad), w.insetBottom + Theme.space[3])
    grip:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -(w.insetRight + 2), w.insetBottom + 2)
  else
    sidebar:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)
    sidebar:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 0, 0)
    header:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 0, 0)
    header:SetPoint("TOPRIGHT", window, "TOPRIGHT", 0, 0)
    header:SetHeight(Theme.size.header)
    close:SetSize(Theme.size.iconButton, Theme.size.iconButton)
    close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -Theme.space[3], -Theme.space[3])
    local pad = Theme.space[6]
    content:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", pad, -(Theme.space[4] + Theme.space[1]))
    content:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -pad, Theme.space[4])
    grip:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -Theme.space[1], Theme.space[1])
  end
  close:Paint()
  if UI.Sidebar and UI.Sidebar.ApplyTheme then UI.Sidebar:ApplyTheme() end
end

-- The sidebar's brand moves the window too (UI.Sidebar calls this with its brand frame).
function MainFrame:MakeDragHandle(frame)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", startMoving)
  frame:SetScript("OnDragStop", stopMoving)
end

local function build()
  window = UI.Panel:Create(UIParent, { variant = "window", name = NAME, classic = "window" })
  ns.UI.Skin.SetTitle(window, "CraftBuddy")
  window:Hide() -- before its scripts: building it is not closing it
  window:SetFrameStrata("HIGH")
  window:SetToplevel(true)
  window:SetMovable(true)
  window:SetClampedToScreen(true)
  window:EnableMouse(true)
  if window.SetDontSavePosition then window:SetDontSavePosition(true) end -- CraftBuddyDB.window keeps it
  setResizeBounds()

  window.shadow = Widgets.RoundedTexture(window, "BACKGROUND", "window", 0, -1)
  window.shadow:ClearAllPoints()
  window.shadow:SetPoint("TOPLEFT", window, "TOPLEFT", -Theme.space[2], -Theme.space[1])
  window.shadow:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", Theme.space[2], -Theme.space[4])
  Widgets.Paint(window.shadow, "shadow")
  window.skinModernOnly = { window.shadow }
  Widgets.SetSurface(window, window.surfaceTokens[1], window.surfaceTokens[2]) -- the shadow follows the theme too

  buildBody()
  if UI.Sidebar then UI.Sidebar:Build(window.sidebar) end
  Widgets.SetSurface(window.sidebar, nil, nil)
  MainFrame.ApplyTheme()
  applyPlace()
  applyScale()

  window:SetScript("OnShow", onShow)
  window:SetScript("OnHide", onHide)
  if UI.GamepadNav then UI.GamepadNav:Attach(window) end -- settings.gamepad (P22-7)
  Widgets.FollowLanguage(window)
  if type(UISpecialFrames) == "table" then UISpecialFrames[#UISpecialFrames + 1] = NAME end -- ESC closes it

  ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if path == "settings.uiScale" or path == "*" then applyScale() end
  end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_THEME_CHANGED", MainFrame.ApplyTheme, OWNER)
  ns.Events:On("PLAYER_REGEN_DISABLED", function()
    -- before the lockdown: a window with a secure button on it (Enchanting's) could not be closed in the fight
    -- ("Interface action failed", user report 2026-11-14), so it steps aside now and comes back after
    if window:IsShown() and (ns.DB:Get("settings.hideInCombat") == true or MainFrame:Protected()) then
      hiddenForCombat = true
      window:Hide()
    end
  end, OWNER)
  ns.Events:On("PLAYER_REGEN_ENABLED", function()
    if hiddenForCombat then
      hiddenForCombat = false
      window:Show()
    end
    if afterCombat then
      local wait = afterCombat
      afterCombat = nil
      MainFrame:Open(wait.page)
    end
  end, OWNER)
end

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------

-- Opens the window on a page (nil: the current or last remembered one).
-- Whether the game would refuse to show or hide the window now: in a fight, while a secure button sits on it (the
-- Disenchant tab's; anchoring makes the window protected too). User report 2026-11-13: "action failed because of an
-- AddOn" when opening in combat.
function MainFrame:Locked()
  if not Compat.InCombat() then return false end
  return self:Protected()
end

-- Whether a secure button sits on the window now (then the game locks it in a fight).
function MainFrame:Protected()
  if not (window and window.IsProtected) then return false end
  local ok, protected = pcall(window.IsProtected, window)
  return ok and protected == true
end

function MainFrame:Open(pageId)
  if not ns.DB:IsReady() then return false end
  if not window then build() end
  if not window:IsShown() and self:Locked() then -- opens when the fight ends
    if not afterCombat then Util.Print(L.MAIN_AFTER_COMBAT) end
    afterCombat = { page = pageId }
    return false
  end
  hiddenForCombat = false
  -- 4.0 (ADR-095): the first open of a session starts on Today, the home page; later opens go back to the page you left
  local home = UI.Sidebar and UI.Sidebar.TODAY
  if home and not registered[home] then home = nil end
  local target = pageId or currentPage or home or saved().page
  if pageId == nil and not pageDef(target) then target = self:DefaultPage() end
  local switching = currentPage == nil or target ~= currentPage
  if not window:IsShown() then
    skipPageShow = switching
    window:Show() -- OnShow: live status, and the current page unless it is about to change
    skipPageShow = false
    window:Raise()
    playOpen()
    playSound("IG_MAINMENU_OPEN")
  end
  if switching then self:ShowPage(target) end
  return true
end

function MainFrame:Close()
  afterCombat = nil
  if window and window:IsShown() then
    if self:Locked() then
      Util.Print(L.MAIN_LOCKED_COMBAT)
      return
    end
    window:Hide()
  end
end

-- Returns true when the window is now shown.
function MainFrame:Toggle()
  if window and window:IsShown() then
    self:Close()
    return window:IsShown()
  end
  if afterCombat then -- a second press takes the wait back
    afterCombat = nil
    return false
  end
  return self:Open()
end

function MainFrame:IsShown()
  return window ~= nil and window:IsShown() == true
end

ns.Slash:SetDefault(function() MainFrame:Toggle() end, "HELP_OPEN")
ns.Core.SetApiHandler("Toggle", function() return MainFrame:Toggle() end)
ns.Core.SetApiHandler("Open", function(pageId) return MainFrame:Open(pageId) end)
