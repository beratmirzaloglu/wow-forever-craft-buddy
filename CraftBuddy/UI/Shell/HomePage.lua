-- Overview (25 §6.1, C1, P23-13): the first page of the sidebar and of every session (S3-C).
--
--   Overview
--   Warrior · Level 14 · Elwynn Forest
--   FEATURES · 3/19 ON ─────────────────────────────────────────
--   [▢ Auto-repair   Conveniences [●]] [▢ Auto-sell junk …] [▢ …]   three columns
--
-- The tiles come from a registry (Services/Features.lua): the core page never calls a module. A click on
-- a tile opens its page. While shown it follows the features, the settings, the modules and the zone.
local ADDON_NAME, ns = ...

local Theme, Widgets = ns.UI.Theme, ns.UI.Widgets
local L = ns.L
local UI = ns.UI
local ipairs, pairs, math_max, math_min, math_floor = ipairs, pairs, math.max, math.min, math.floor

local HomePage = {}
UI.HomePage = HomePage

HomePage.ID = "Home"
HomePage.COLUMNS = 3 -- feature tiles in a row
local OWNER = "UI.HomePage"
local WHEEL_STEP = 40
local FEATURE_HEIGHT = 48

local page

---------------------------------------------------------------------------
-- Pure (tests)
---------------------------------------------------------------------------

local Pure = {}
HomePage.Pure = Pure

-- Width of each of `count` columns across `width` with `gap` between them, whole pixels.
function Pure.Column(width, count, gap)
  return math_floor((width - (count - 1) * gap) / count)
end

---------------------------------------------------------------------------
-- Tiles
---------------------------------------------------------------------------

local function surface(frame)
  Widgets.Surface(frame, "card")
  Widgets.SetSurface(frame, "bg.raised", "border.subtle")
end

local function onTileEnter(tile) Widgets.SetSurface(tile, "bg.hover", "border.subtle") end
local function onTileLeave(tile) Widgets.SetSurface(tile, "bg.raised", "border.subtle") end

local function fontString(parent, token, colorToken)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  Widgets.TextColor(fs, colorToken)
  return fs
end

local function newFeatureTile(parent)
  local tile = CreateFrame("Button", nil, parent)
  surface(tile)
  tile:SetHeight(FEATURE_HEIGHT)
  local pad = Theme.space[2] + 2
  tile.icon = Widgets.IconTile(tile, Theme.icon.category)
  tile.icon:SetPoint("LEFT", tile, "LEFT", pad, 0)
  tile.switch = UI.Toggle:Create(tile, {
    get = function() return tile.feature and ns.Services.Features:IsOn(tile.feature.id) end,
    set = function(on) if tile.feature then ns.Services.Features:Set(tile.feature.id, on) end end })
  tile.switch:SetPoint("RIGHT", tile, "RIGHT", -pad, 0)
  tile.name = fontString(tile, "strong", "text.primary")
  tile.name:SetPoint("BOTTOMLEFT", tile.icon, "RIGHT", Theme.space[2], 1)
  tile.name:SetPoint("RIGHT", tile.switch, "LEFT", -Theme.space[2], 0)
  tile.where = fontString(tile, "caption", "text.muted")
  tile.where:SetPoint("TOPLEFT", tile.icon, "RIGHT", Theme.space[2], -1)
  tile.where:SetPoint("RIGHT", tile.switch, "LEFT", -Theme.space[2], 0)
  tile:RegisterForClicks("LeftButtonUp")
  tile:SetScript("OnEnter", onTileEnter)
  tile:SetScript("OnLeave", onTileLeave)
  tile:SetScript("OnClick", function() if tile.feature and tile.feature.page then UI.MainFrame:Open(tile.feature.page) end end)
  UI.Tooltip:Attach(tile, function()
    local f = tile.feature
    if not f then return nil end
    local lines = { { L[f.labelKey], "text.primary" } }
    if f.descKey then lines[#lines + 1] = { L[f.descKey], "text.secondary", wrap = true } end
    return lines
  end)
  return tile
end

-- The page's name for a feature's page: a module's navKey or title (a hub tab's module too).
local function pageName(id)
  local m = id and ns.ModuleManager:Get(id)
  if m then return L[m.navKey or m.titleKey] end
  return ""
end

local function bindFeatureTile(tile, feature)
  tile.feature = feature
  tile.icon:SetIcon(feature.icon)
  tile.name:SetText(L[feature.labelKey])
  tile.where:SetText(pageName(feature.page))
  tile.switch:Refresh()
  tile:Show()
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

local Methods = {}

local function pooled(self, kind, make)
  local pool = self.pools[kind]
  pool.used = pool.used + 1
  local item = pool[pool.used]
  if not item then
    item = make(self.child)
    pool[pool.used] = item
  end
  return item
end

local function header(self, key, y)
  local h = self.headers[key]
  if not h then
    h = UI.SectionHeader:Create(self.child, { textKey = key })
    self.headers[key] = h
  end
  h:ClearAllPoints()
  h:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -y)
  h:SetPoint("RIGHT", self.child, "RIGHT", 0, 0)
  h:Show()
  return h, y + Theme.size.listHeader + Theme.space[1]
end

-- The subtitle: class · level · zone.
local function context()
  local Player = ns.Services.Player
  local parts = {}
  local class = Player:GetClass()
  if class then parts[#parts + 1] = L:Term("CLASS_" .. class) end
  local level = Player:GetLevel()
  if level then parts[#parts + 1] = L:F("LEVEL_N", { level = level }) end
  local pos = ns.Services.Position:Get()
  local zone = pos and pos.uiMapID and ns.Compat.GetMapName(pos.uiMapID)
  if zone then parts[#parts + 1] = zone end
  return table.concat(parts, " · ")
end

function Methods:Relayout()
  local width = self.child:GetWidth()
  if not width or width < 1 then width = Theme.size.windowWidth - Theme.size.sidebar - 2 * Theme.size.contentPadding end
  for _, pool in pairs(self.pools) do
    for i = 1, pool.used do pool[i]:Hide() end
    pool.used = 0
  end
  for _, h in pairs(self.headers) do h:Hide() end
  self.subtitle:SetText(context())
  local y = Widgets.TextHeight(self.title) + Theme.space[1] + Widgets.TextHeight(self.subtitle) + Theme.space[4]
  local gap = Theme.space[2]

  -- FEATURES
  local features = ns.Services.Features:List()
  if #features > 0 then
    local h
    local on, total = ns.Services.Features:Count()
    h, y = header(self, "OVERVIEW_FEATURES", y)
    h:SetCount(L:F("OVERVIEW_FEATURES_ON", { on = on, total = total }))
    local w = Pure.Column(width, HomePage.COLUMNS, gap)
    for i, f in ipairs(features) do
      local tile = pooled(self, "feature", newFeatureTile)
      bindFeatureTile(tile, f)
      local col, row = (i - 1) % HomePage.COLUMNS, math_floor((i - 1) / HomePage.COLUMNS)
      tile:ClearAllPoints()
      tile:SetPoint("TOPLEFT", self.child, "TOPLEFT", col * (w + gap), -(y + row * (FEATURE_HEIGHT + gap)))
      tile:SetWidth(w)
    end
    y = y + math.ceil(#features / HomePage.COLUMNS) * (FEATURE_HEIGHT + gap)
  end

  self.child:SetHeight(math_max(1, y))
  self:ScrollBy(0)
  self.pending = false
end

function Methods:ScrollBy(delta)
  local range = self:GetVerticalScrollRange() or 0
  local y = math_max(0, math_min(range, (self:GetVerticalScroll() or 0) + delta))
  self:SetVerticalScroll(y)
  self.indicator:Update(y, range, self:GetHeight() or 0)
end

function Methods:Schedule(delay)
  if self.pending then return end
  self.pending = true
  C_Timer.After(delay or 0, function()
    if self.pending then self:Relayout() end
  end)
end

-- Built tiles of a kind (tests): "feature".
function Methods:Tiles(kind)
  local out = {}
  local pool = self.pools[kind]
  for i = 1, pool.used do out[i] = pool[i] end
  return out
end

local function create(parent)
  local scroll = CreateFrame("ScrollFrame", nil, parent)
  Widgets.Mix(scroll, Methods)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetHeight(1)
  scroll:SetScrollChild(child)
  scroll.child = child
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta) self:ScrollBy(-delta * WHEEL_STEP) end)
  scroll:SetScript("OnSizeChanged", function(self, width)
    if width and width ~= self.lastWidth then
      self.lastWidth = width
      child:SetWidth(width)
      self:Schedule()
    end
  end)
  scroll.indicator = Widgets.ScrollIndicator(scroll)
  scroll.pools = { feature = { used = 0 } }
  scroll.headers = {}
  scroll.title = child:CreateFontString(nil, "OVERLAY")
  scroll.title:SetFontObject(Theme.font("title"))
  Widgets.TextColor(scroll.title, "text.primary")
  UI.Text.Set(scroll.title, "NAV_HOME")
  scroll.title:SetPoint("TOPLEFT", child, "TOPLEFT", 0, 0)
  scroll.subtitle = child:CreateFontString(nil, "OVERLAY")
  scroll.subtitle:SetFontObject(Theme.font("body"))
  Widgets.TextColor(scroll.subtitle, "text.secondary")
  scroll.subtitle:SetPoint("TOPLEFT", scroll.title, "BOTTOMLEFT", 0, -Theme.space[1])
  page = scroll
  scroll:Relayout()
  Widgets.FollowLanguage(scroll)
  return scroll
end

local function onShow()
  if not page then return end
  local schedule = function() page:Schedule() end
  for _, msg in ipairs({ "CRAFTBUDDY_FEATURES_CHANGED", "CRAFTBUDDY_SETTINGS_CHANGED", "CRAFTBUDDY_MODULE_CHANGED",
    "CRAFTBUDDY_PLAYER_CHANGED", "CRAFTBUDDY_ZONE_CHANGED" }) do
    ns.Bus:Listen(msg, schedule, OWNER)
  end
  page:Relayout()
end

local function onHide()
  ns.Bus:UnlistenAll(OWNER)
end

function HomePage:GetPage()
  return page
end

UI.MainFrame:RegisterPage(HomePage.ID, { create = create, onShow = onShow, onHide = onHide })
