-- The main window (docs/04-UI-UX.md §4.5, 25 §3): a header (logo, wordmark, search, live location chip,
-- close), the sidebar area (Sidebar fills it, P7-2), the page area and a footer (the active waypoint or
-- the location state, Support, the version; P23-12). Created on first open. Moved by its header,
-- resized from the bottom-right grip within 560 × 380 … 960 × 720 (the sidebar scrolls, so the module
-- count never makes it taller), kept on screen, closed by ESC; place, size and page are remembered
-- (CraftBuddyDB.window) and settings.uiScale scales it. Opens with alpha 0→1 and scale 0.98→1 (120 ms)
-- unless motion is reduced. With settings.hideInCombat it steps aside while in combat.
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
-- A module in a hub (UI.Hubs, P23-8) is a tab: its id opens the hub on that tab, and the hub is the page.
-- The first Open() of a session (login or /reload) without a page shows Overview ("Home", S3-C).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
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
local DOT = 6
local FOOTER_GLYPH = 12
local CHIP_HEIGHT = 22
local CHIP_MIN = 96 -- the location chip's least width in a narrow window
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
local skipPageShow = false -- Open is about to switch pages: the old one is not shown on the way
local openedThisSession = false -- the first Open() of a session shows Overview (S3-C)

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
-- Header chip and footer
---------------------------------------------------------------------------

-- status token, footer text for the current position.
local function locationStatus()
  local Position = ns.Services.Position
  local pos = Position:Get()
  if pos and pos.live then return "success", L.FOOTER_LIVE, pos end
  if pos then
    local reason = Position:GetUnavailableReason()
    return "warning", reason == "instance" and L.FOOTER_LAST_KNOWN_INSTANCE or L.FOOTER_LAST_KNOWN, pos
  end
  return "warning", L.FOOTER_NO_POSITION, nil
end

-- The footer's left side (P23-12): the active waypoint with its distance and a clear button; else
-- the location state while it is not live; else a hint. Returns kind, text.
function Pure.FooterLeft(waypoint, lines, token, locationText)
  if waypoint then return "waypoint", lines end
  if token ~= "success" then return "location", locationText end
  return "hint", L.FOOTER_HINT
end

local function waypointLine(w)
  local NavPill = UI.NavPill
  if not (NavPill and NavPill.Pure) then return w.title or "?" end
  local continent = ns.Compat.GetContinentMapID(w.m)
  local names = { zone = ns.Compat.GetMapName(w.m), continent = continent and ns.Compat.GetMapName(continent) or nil }
  local state = NavPill.Pure.State(w, ns.Services.Position:Get(), nil)
  local title, detail = NavPill.Pure.Lines(state, w, names)
  return L:F("FOOTER_WAYPOINT", { title = title, detail = detail }), state
end

-- Chip: "Elwynn Forest · 41.2, 65.8" with a green (live) or yellow (last known) dot.
function MainFrame:RefreshStatus()
  if not window then return end
  local token, footerText, pos = locationStatus()
  local chip = window.chip
  Widgets.Paint(chip.dot, token)
  if pos and pos.uiMapID and pos.x and pos.y then
    chip.label:SetText(ns.Services.Display.Place({ m = pos.uiMapID, x = pos.x, y = pos.y }))
  else
    chip.label:SetText(L.WINDOW_LOCATION_UNKNOWN)
  end
  chip.natural = Theme.space[2] + DOT + Theme.space[1] + 2 + Widgets.TextWidth(chip.label) + Theme.space[2]
  self:LayoutHeader()
  self:RefreshFooter(token, footerText)
end

-- The search box (P23-17) takes up to Theme.size.search between the wordmark and the location chip;
-- when the window is narrow the chip gives way first (its text is cut), then the box, down to
-- Theme.size.searchMin.
function Pure.HeaderWidths(free, chipNatural, gap)
  local size = Theme.size
  local search = math_min(size.search, math_max(size.searchMin, free - chipNatural - gap))
  local chip = math_max(CHIP_MIN, math_min(chipNatural, free - search - gap))
  return search, chip
end

function MainFrame:LayoutHeader()
  if not window then return end
  local chip, search = window.chip, window.search
  local width = window.header:GetWidth() or 0
  local natural = chip.natural or CHIP_MIN
  if width <= 0 or not search then
    chip:SetWidth(natural)
    return
  end
  local left = Theme.size.contentPadding + Theme.icon.category + Theme.space[2] + Widgets.TextWidth(window.wordmark) + Theme.space[4]
  local right = Theme.space[3] + (window.close:GetWidth() or 0) + Theme.space[2]
  local searchWidth, chipWidth = Pure.HeaderWidths(width - left - right, natural, Theme.space[3])
  search:SetWidth(searchWidth)
  chip:SetWidth(chipWidth)
end

function MainFrame:RefreshFooter(token, locationText)
  if not window then return end
  if not token then token, locationText = locationStatus() end
  local footer = window.footer
  local w = ns.Services.Waypoints:GetActive()
  local line, state
  if w then line, state = waypointLine(w) end
  local kind, text = Pure.FooterLeft(w, line, token, locationText)
  footer.kind = kind
  footer.status:SetText(text or "")
  footer.dot:SetShown(kind == "location")
  if kind == "location" then Widgets.Paint(footer.dot, token) end
  footer.pin:SetShown(kind == "waypoint")
  footer.clear:SetShown(kind == "waypoint")
  local bearing = state and state.kind == "near" and state.bearing or nil
  footer.arrow:SetBearing(bearing)
  footer.arrow:SetShown(bearing ~= nil)
  footer.status:ClearAllPoints()
  if kind == "hint" then
    footer.status:SetPoint("LEFT", footer, "LEFT", Theme.size.contentPadding, 0)
  else
    footer.status:SetPoint("LEFT", kind == "waypoint" and footer.pin or footer.dot, "RIGHT", Theme.space[1] + 2, 0)
  end
  footer.arrow:ClearAllPoints()
  footer.arrow:SetPoint("LEFT", footer.status, "RIGHT", Theme.space[1], 0)
  footer.clear:ClearAllPoints()
  footer.clear:SetPoint("LEFT", bearing and footer.arrow or footer.status, "RIGHT", Theme.space[1], 0)
  Widgets.TextColor(footer.status, kind == "waypoint" and "text.secondary" or "text.muted")
  local support = ns.DB:Get("settings.showSupport") ~= false
  footer.support:SetShown(support)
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
  if registered[id] then
    if registered[id].hub and not (UI.Hubs and UI.Hubs:IsVisible(id)) then return nil end
    return registered[id]
  end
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

-- Overview, else the first page in sidebar order, else Settings: where the window opens when the
-- remembered page is gone.
function MainFrame:DefaultPage()
  if registered.Home and registered.Home.create then return "Home" end
  for _, group in ipairs(ns.ModuleManager:GetGroups()) do
    for _, m in ipairs(group.modules) do
      if not m.hub then return m.name end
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
  if fn then Util.SafeCallAs("page:" .. id, fn) end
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
  local hubId, tabId
  if UI.Hubs then hubId, tabId = UI.Hubs:HubOf(id) end
  if hubId then
    local hub = UI.Hubs:GetPage(hubId)
    if currentPage == hubId and hub then
      hub:SelectTab(tabId)
      return true
    end
    UI.Hubs:SetNextTab(hubId, tabId) -- the hub opens on this tab, not on its first one
    local shown = self:ShowPage(hubId)
    hub = UI.Hubs:GetPage(hubId)
    if hub and hub:GetTab() ~= tabId then hub:SelectTab(tabId) end
    return shown
  end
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
    local ok, frame = Util.SafeCallAs("page:" .. id, def.create, window.content)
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

local function onShow()
  ns.Services.Position:Acquire(OWNER)
  local refresh = function() MainFrame:RefreshStatus() end
  for _, msg in ipairs({ "CRAFTBUDDY_POSITION_CHANGED", "CRAFTBUDDY_LOCATION_UNAVAILABLE", "CRAFTBUDDY_WAYPOINT_CHANGED" }) do
    ns.Bus:Listen(msg, refresh, LIVE_OWNER)
  end
  MainFrame:RefreshStatus()
  if not skipPageShow then setPageShown(currentPage, true) end
end

local function onHide()
  ns.Services.Position:Release(OWNER)
  ns.Bus:UnlistenAll(LIVE_OWNER)
  setPageShown(currentPage, false)
  if not hiddenForCombat then playSound("IG_MAINMENU_CLOSE") end
end

local function buildHeader()
  local pad = Theme.size.contentPadding
  local header = CreateFrame("Frame", nil, window)
  header:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)
  header:SetPoint("TOPRIGHT", window, "TOPRIGHT", 0, 0)
  header:SetHeight(Theme.size.header)
  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function() window:StartMoving() end)
  header:SetScript("OnDragStop", function()
    window:StopMovingOrSizing()
    savePlace()
  end)
  window.header = header

  local logo = header:CreateTexture(nil, "ARTWORK")
  logo:SetTexture(Theme.texture("logo"))
  logo:SetSize(Theme.icon.category, Theme.icon.category)
  logo:SetPoint("LEFT", header, "LEFT", pad, 0)
  Widgets.Paint(logo, "accent")
  local wordmark = header:CreateFontString(nil, "OVERLAY")
  wordmark:SetFontObject(Theme.font("wordmark"))
  Widgets.TextColor(wordmark, "text.primary")
  wordmark:SetText("CraftBuddy")
  wordmark:SetPoint("LEFT", logo, "RIGHT", Theme.space[2], 0)
  window.wordmark = wordmark

  window.close = UI.IconButton:Create(header, { icon = "close", tooltipKey = "ACTION_CLOSE",
    onClick = function() window:Hide() end })
  window.close:SetPoint("RIGHT", header, "RIGHT", -Theme.space[3], 0)

  local chip = CreateFrame("Frame", nil, header)
  chip:SetHeight(CHIP_HEIGHT)
  chip:SetPoint("RIGHT", window.close, "LEFT", -Theme.space[2], 0)
  Widgets.Surface(chip, "window")
  Widgets.SetSurface(chip, "bg.raised", "border.subtle")
  chip.dot = chip:CreateTexture(nil, "ARTWORK")
  chip.dot:SetTexture(Theme.texture("pin"))
  chip.dot:SetSize(DOT, DOT)
  chip.dot:SetPoint("LEFT", chip, "LEFT", Theme.space[2], 0)
  chip.label = chip:CreateFontString(nil, "OVERLAY")
  chip.label:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(chip.label, "text.secondary")
  chip.label:SetPoint("LEFT", chip.dot, "RIGHT", Theme.space[1] + 2, 0)
  chip.label:SetPoint("RIGHT", chip, "RIGHT", -Theme.space[2], 0) -- cut when the chip gives way
  chip.label:SetJustifyH("LEFT")
  chip.label:SetWordWrap(false)
  window.chip = chip

  if UI.Search then
    UI.Search:Build(window)
    window.search:SetPoint("LEFT", wordmark, "RIGHT", Theme.space[4], 0)
  end
  header:SetScript("OnSizeChanged", function() MainFrame:LayoutHeader() end)

  local line = Widgets.Line(header, "ARTWORK", "border.subtle")
  line:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
  line:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
end

-- A small footer button: a glyph and, optionally, a label; text.muted, primary on hover.
local function footerButton(footer, glyph, labelKey, tooltipKey, onClick)
  local button = CreateFrame("Button", nil, footer)
  button:SetHeight(Theme.size.footer)
  button.glyph = button:CreateTexture(nil, "ARTWORK")
  button.glyph:SetTexture(Theme.texture(glyph))
  button.glyph:SetSize(FOOTER_GLYPH - 2, FOOTER_GLYPH - 2)
  button.glyph:SetPoint("LEFT", button, "LEFT", 0, 0)
  if glyph == "close" then Widgets.Paint(button.glyph, "text.muted") end
  if labelKey then
    button.label = button:CreateFontString(nil, "OVERLAY")
    button.label:SetFontObject(Theme.font("caption"))
    Widgets.TextColor(button.label, "text.secondary")
    button.label:SetPoint("LEFT", button.glyph, "RIGHT", Theme.space[1], 0)
    UI.Text.Set(button.label, labelKey)
  end
  button.Relayout = function()
    button:SetWidth(FOOTER_GLYPH + (button.label and (Theme.space[1] + Widgets.TextWidth(button.label)) or 0))
  end
  button:Relayout()
  Widgets.FollowLanguage(button)
  button:RegisterForClicks("LeftButtonUp")
  button:SetScript("OnEnter", function()
    if button.label then Widgets.TextColor(button.label, "text.primary") end
    if glyph == "close" then Widgets.Paint(button.glyph, "text.primary") end
  end)
  button:SetScript("OnLeave", function()
    if button.label then Widgets.TextColor(button.label, "text.secondary") end
    if glyph == "close" then Widgets.Paint(button.glyph, "text.muted") end
  end)
  button:SetScript("OnClick", function() Util.SafeCallAs("window:footer", onClick) end)
  if tooltipKey and not labelKey then UI.Tooltip:Attach(button, tooltipKey, "ANCHOR_TOP") end
  return button
end

local function buildFooter()
  local pad = Theme.size.contentPadding
  local footer = CreateFrame("Frame", nil, window)
  footer:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 0, 0)
  footer:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", 0, 0)
  footer:SetHeight(Theme.size.footer)
  footer.dot = footer:CreateTexture(nil, "ARTWORK")
  footer.dot:SetTexture(Theme.texture("pin"))
  footer.dot:SetSize(DOT, DOT)
  footer.dot:SetPoint("LEFT", footer, "LEFT", pad, 0)
  footer.pin = footer:CreateTexture(nil, "ARTWORK")
  footer.pin:SetTexture(Theme.texture("waypoint"))
  footer.pin:SetSize(FOOTER_GLYPH, FOOTER_GLYPH)
  footer.pin:SetPoint("LEFT", footer, "LEFT", pad - 2, 0)
  Widgets.Paint(footer.pin, "accent")
  footer.status = footer:CreateFontString(nil, "OVERLAY")
  footer.status:SetFontObject(Theme.font("caption"))
  footer.status:SetWordWrap(false)
  Widgets.TextColor(footer.status, "text.muted")
  footer.status:SetPoint("LEFT", footer.dot, "RIGHT", Theme.space[1] + 2, 0)
  footer.arrow = UI.DirectionArrow:Create(footer)
  footer.arrow:Hide()
  footer.clear = footerButton(footer, "close", nil, "NAV_REMOVE", function()
    ns.Services.Waypoints:Clear()
    MainFrame:RefreshFooter()
  end)
  footer.version = footer:CreateFontString(nil, "OVERLAY")
  footer.version:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(footer.version, "text.muted")
  UI.Text.Set(footer.version, "SIDEBAR_VERSION", { version = ns.version })
  footer.version:SetPoint("RIGHT", footer, "RIGHT", -(pad + GRIP), 0)
  footer.support = footerButton(footer, "heart", "NAV_SUPPORT", "NAV_SUPPORT", function() MainFrame:Open("Support") end)
  footer.support:SetPoint("RIGHT", footer.version, "LEFT", -Theme.space[3], 0)
  Widgets.Paint(footer.support.glyph, "danger")
  local line = Widgets.Line(footer, "ARTWORK", "border.subtle")
  line:SetPoint("TOPLEFT", footer, "TOPLEFT", 0, 0)
  line:SetPoint("TOPRIGHT", footer, "TOPRIGHT", 0, 0)
  window.footer = footer

  -- Resize grip in the bottom-right corner.
  local grip = CreateFrame("Button", nil, window)
  grip:SetSize(GRIP, GRIP)
  grip:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -Theme.space[1], Theme.space[1])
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

local function buildBody()
  local body = CreateFrame("Frame", nil, window)
  body:SetPoint("TOPLEFT", window.header, "BOTTOMLEFT", 0, 0)
  body:SetPoint("BOTTOMRIGHT", window.footer, "TOPRIGHT", 0, 0)
  window.body = body

  local sidebar = CreateFrame("Frame", nil, body)
  sidebar:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
  sidebar:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 0, 0)
  sidebar:SetWidth(Theme.size.sidebar)
  sidebar.bg = sidebar:CreateTexture(nil, "BACKGROUND")
  sidebar.bg:SetColorTexture(1, 1, 1, 1)
  sidebar.bg:SetAllPoints(sidebar)
  Widgets.Paint(sidebar.bg, "bg.sidebar")
  local edge = sidebar:CreateTexture(nil, "ARTWORK")
  edge:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(edge, "border.subtle")
  if PixelUtil and PixelUtil.SetWidth then PixelUtil.SetWidth(edge, 1) else edge:SetWidth(1) end
  edge:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", 0, 0)
  edge:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", 0, 0)
  window.sidebar = sidebar

  local pad = Theme.size.contentPadding
  local content = CreateFrame("Frame", nil, body)
  content:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", pad, -pad)
  content:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -pad, pad)
  window.content = content

  window.placeholder = UI.EmptyState:Create(content, { variant = "neutral", icon = "logo",
    titleKey = "WINDOW_EMPTY_TITLE", bodyKey = "WINDOW_EMPTY_BODY" })
  window.placeholder:SetPoint("CENTER", content, "CENTER", 0, 0)
  window.placeholder:Hide()
end

local function build()
  window = UI.Panel:Create(UIParent, { variant = "window", name = NAME })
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

  buildHeader()
  buildFooter()
  buildBody()
  if UI.Sidebar then UI.Sidebar:Build(window.sidebar) end
  applyPlace()
  applyScale()

  window:SetScript("OnShow", onShow)
  window:SetScript("OnHide", onHide)
  if UI.GamepadNav then UI.GamepadNav:Attach(window) end -- settings.gamepad (P22-7)
  window.Relayout = function() MainFrame:RefreshStatus() end
  Widgets.FollowLanguage(window)
  if type(UISpecialFrames) == "table" then UISpecialFrames[#UISpecialFrames + 1] = NAME end -- ESC closes it

  ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if path == "settings.uiScale" or path == "*" then applyScale() end
    if path == "settings.showSupport" or path == "*" then MainFrame:RefreshFooter() end
  end, OWNER)
  ns.Events:On("PLAYER_REGEN_DISABLED", function()
    if window:IsShown() and ns.DB:Get("settings.hideInCombat") == true then
      hiddenForCombat = true
      window:Hide()
    end
  end, OWNER)
  ns.Events:On("PLAYER_REGEN_ENABLED", function()
    if hiddenForCombat then
      hiddenForCombat = false
      window:Show()
    end
  end, OWNER)
end

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------

-- Opens the window on a page (nil: the current or last remembered one).
function MainFrame:Open(pageId)
  if not ns.DB:IsReady() then return false end
  if not window then build() end
  hiddenForCombat = false
  local target = pageId or currentPage or saved().page
  if pageId == nil and not openedThisSession and registered.Home and registered.Home.create then target = "Home" end
  openedThisSession = true
  if pageId == nil and not pageDef(target) and not (UI.Hubs and UI.Hubs:HubOf(target)) then target = self:DefaultPage() end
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
  if window then window:Hide() end
end

-- Returns true when the window is now shown.
function MainFrame:Toggle()
  if window and window:IsShown() then
    window:Hide()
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
