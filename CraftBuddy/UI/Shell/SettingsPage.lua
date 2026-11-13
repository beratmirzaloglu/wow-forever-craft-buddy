-- Settings page (docs/04-UI-UX.md §4.7, 25 §3.5, docs/26 §4.3 #8): Features (every switch, UI/Shell/FeaturesView.lua)
-- and cards of setting rows in five more tabs: General; Map and route (Minimap, Waypoint); Modules; Compatibility;
-- Data and about (Data, About). Module settings are on the
-- modules' own card pages. Every change is written at once and applies
-- without a reload. It is the main window's "Settings" page, built the first time it is shown; while
-- shown it follows settings, modules, integrations and the language. The tab is remembered.
--
-- Rows and cards are drawn by UI/Shell/SettingRows.lua (row definitions are listed there).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type, tonumber = ipairs, pairs, type, tonumber
local math_floor = math.floor

local SettingsPage = {}
UI.SettingsPage = SettingsPage

local Pure = {}
SettingsPage.Pure = Pure

SettingsPage.ID = "Settings"
local LIVE_OWNER = "UI.SettingsPage"
local RESET_WINDOW = 5 -- seconds the reset button waits for its second click

local page -- the built page, nil until it is first shown

---------------------------------------------------------------------------
-- Pure: integration badges
---------------------------------------------------------------------------

local BADGES = {
  active = { "success", "STATUS_ACTIVE" },
  not_detected = { "neutral", "STATUS_NOT_FOUND" },
  user_disabled = { "neutral", "STATUS_OFF" },
  safe_mode = { "warning", "STATUS_SAFE_MODE" },
  error = { "danger", "STATUS_ERROR" },
}

-- Badge variant and text key for an integration state; nil before login ("pending").
function Pure.BadgeFor(state)
  local badge = BADGES[state]
  if badge then return badge[1], badge[2] end
end

---------------------------------------------------------------------------
-- Groups
---------------------------------------------------------------------------

local function on(path) -- settings that default to on
  return function() return ns.DB:Get(path) ~= false end
end

local function is(path) -- settings that default to off
  return function() return ns.DB:Get(path) == true end
end

local function write(path)
  return function(value) ns.DB:Set(path, value) end
end

local function integrationEntry(id)
  for _, entry in ipairs(ns.Integrations:List()) do
    if entry.id == id then return entry end
  end
end

local function integrationDesc(id)
  local entry = integrationEntry(id)
  if not entry then return "" end
  local state = L["INTEGRATION_STATE_" .. entry.state:upper()]
  if entry.detail then return L:F("SETTING_STATE_DETAIL", { state = state, detail = entry.detail }) end
  return state
end

local function resetClicked(button)
  if button.armed then
    ns.DB:Reset()
    Util.Print(L.RESET_DONE)
    ReloadUI()
    return
  end
  button.armed = true
  button:SetTextKey("ACTION_RESET_CONFIRM")
  if page then page:Schedule() end
  C_Timer.After(RESET_WINDOW, function()
    if button.armed then
      button.armed = false
      button:SetTextKey("ACTION_RESET")
      if page then page:Schedule() end
    end
  end)
end

local function general()
  local languages = {}
  for i, lang in ipairs(ns.Locale:GetLanguages()) do
    languages[i] = { value = lang, text = ns.Locale:GetLanguageName(lang) } -- each in its own language
  end
  return { id = "general", titleKey = "SETTINGS_GENERAL", rows = {
    { type = "segmented", labelKey = "SETTING_LANGUAGE", descKey = "SETTING_LANGUAGE_DESC", options = languages,
      get = function() return ns.Locale:Get() end, set = function(lang) ns.Locale:Set(lang) end },
    { type = "segmented", labelKey = "SETTING_TERMS", descKey = "SETTING_TERMS_DESC",
      options = { { value = "translated", textKey = "SETTING_TERMS_TRANSLATED" }, { value = "original", textKey = "SETTING_TERMS_ORIGINAL" } },
      get = function() return ns.Locale:GetGameTerms() end, set = function(mode) ns.Locale:SetGameTerms(mode) end,
      visible = function() return ns.Locale:Get() == "trTR" end },
    { type = "range", labelKey = "SETTING_UI_SCALE", descKey = "SETTING_UI_SCALE_DESC", min = 80, max = 130, step = 5,
      format = UI.Slider.Percent,
      get = function() return math_floor((tonumber(ns.DB:Get("settings.uiScale")) or 1) * 100 + 0.5) end,
      set = function(percent) ns.DB:Set("settings.uiScale", percent / 100) end },
    { type = "toggle", labelKey = "SETTING_SOUNDS", descKey = "SETTING_SOUNDS_DESC", get = on("settings.sounds"), set = write("settings.sounds") },
    { type = "toggle", labelKey = "SETTING_REDUCE_MOTION", descKey = "SETTING_REDUCE_MOTION_DESC",
      get = is("settings.reduceMotion"), set = write("settings.reduceMotion") },
    { type = "toggle", labelKey = "SETTING_HIDE_IN_COMBAT", descKey = "SETTING_HIDE_IN_COMBAT_DESC",
      get = is("settings.hideInCombat"), set = write("settings.hideInCombat") },
    { type = "toggle", labelKey = "SETTING_GAMEPAD", descKey = "SETTING_GAMEPAD_DESC",
      get = is("settings.gamepad"), set = write("settings.gamepad") },
  } }
end

-- The experimental test window (UI/Dev/Lab.lua, docs/26 §11.4): gone once the tests are done.
local function experimental()
  return { id = "experimental", titleKey = "SETTINGS_EXPERIMENTAL", rows = {
    { type = "button", labelKey = "SETTING_LAB", descKey = "SETTING_LAB_DESC", buttonKey = "LAB_OPEN",
      onClick = function() UI.Lab:Show() end },
  } }
end

local function map()
  return { id = "map", titleKey = "SETTINGS_MAP", rows = {
    { type = "toggle", labelKey = "SETTING_PINS_MINIMAP", descKey = "SETTING_PINS_MINIMAP_DESC",
      get = on("settings.pins.minimap"), set = write("settings.pins.minimap") },
    { type = "toggle", labelKey = "SETTING_MINIMAP_BUTTON",
      get = function() return ns.DB:Get("settings.minimapButton.hide") ~= true end,
      set = function(shown) ns.DB:Set("settings.minimapButton.hide", not shown) end },
    { type = "toggle", labelKey = "SETTING_BUTTON_BIN", descKey = "SETTING_BUTTON_BIN_DESC",
      get = is("settings.buttonBin.enabled"), set = write("settings.buttonBin.enabled") },
  } }
end

-- Five providers do not fit a segmented control (2–4 choices, 04 §3), so the provider is a dropdown.
local function waypoint()
  return { id = "waypoint", titleKey = "SETTINGS_WAYPOINT", rows = {
    { type = "select", labelKey = "SETTING_PROVIDER", descKey = "SETTING_PROVIDER_DESC",
      options = {
        { value = "auto", textKey = "SETTING_PROVIDER_AUTO" }, { value = "tomtom", text = "TomTom" },
        { value = "blizzard", text = "Blizzard" }, { value = "craftbuddy", textKey = "SETTING_PROVIDER_CRAFTBUDDY" },
        { value = "none", textKey = "SETTING_PROVIDER_OFF" },
      },
      get = function() return ns.DB:Get("settings.waypointProvider") or "auto" end,
      set = write("settings.waypointProvider"),
      optionEnabled = function(value)
        if value ~= "tomtom" then return true end
        return ns.Integrations:GetState("tomtom") == "active", "SETTING_TOMTOM_MISSING"
      end },
    { type = "segmented", labelKey = "SETTING_NAV_PILL", descKey = "SETTING_NAV_PILL_DESC",
      options = {
        { value = "auto", textKey = "SETTING_NAV_PILL_AUTO" }, { value = "always", textKey = "SETTING_NAV_PILL_ALWAYS" },
        { value = "off", textKey = "SETTING_NAV_PILL_OFF" },
      },
      get = function() return ns.DB:Get("settings.navPill") or "auto" end,
      set = write("settings.navPill") },
    { type = "toggle", labelKey = "SETTING_NAV_ETA", descKey = "SETTING_NAV_ETA_DESC",
      get = function() return ns.DB:Get("settings.navEta") == true end, set = write("settings.navEta") },
    -- step-by-step routes (docs/22-FEATURE-ROUTES.md §Ayarlar)
    { type = "toggle", labelKey = "SETTING_ROUTES", descKey = "SETTING_ROUTES_DESC",
      get = function() return ns.DB:Get("settings.routes.auto") ~= false end,
      set = write("settings.routes.auto") },
    { type = "segmented", labelKey = "SETTING_ROUTE_FLIGHTS", descKey = "SETTING_ROUTE_FLIGHTS_DESC",
      options = {
        { value = "known", textKey = "SETTING_ROUTE_FLIGHTS_KNOWN" }, { value = "all", textKey = "SETTING_ROUTE_FLIGHTS_ALL" },
      },
      get = function() return ns.DB:Get("settings.routes.flights") or "known" end,
      set = write("settings.routes.flights") },
    { type = "toggle", labelKey = "SETTING_ROUTE_LEARN", descKey = "SETTING_ROUTE_LEARN_DESC",
      get = function() return ns.DB:Get("settings.routes.learnFlights") ~= false end,
      set = write("settings.routes.learnFlights") },
    { type = "toggle", labelKey = "SETTING_ROUTE_TRAIL", descKey = "SETTING_ROUTE_TRAIL_DESC",
      get = function() return ns.DB:Get("settings.routes.trail") ~= false end,
      set = write("settings.routes.trail") },
    { type = "toggle", labelKey = "SETTING_MAP_CLICK", descKey = "SETTING_MAP_CLICK_DESC",
      get = function() return ns.DB:Get("settings.routes.mapClick") ~= false end,
      set = write("settings.routes.mapClick") },
    { type = "toggle", labelKey = "SETTING_ROUTE_CHAT", descKey = "SETTING_ROUTE_CHAT_DESC",
      get = function() return ns.DB:Get("settings.routes.chat") == true end,
      set = write("settings.routes.chat") },
    -- flight times beside the flight map (docs/22-FEATURE-ROUTES.md §Uçuş süreleri)
    { type = "toggle", labelKey = "SETTING_FLIGHT_TIMES", descKey = "SETTING_FLIGHT_TIMES_DESC",
      get = function() return ns.DB:Get("settings.routes.flightTimes") == true end,
      set = write("settings.routes.flightTimes") },
    UI.SettingRows.OtherAddons(function() return UI.FlightTimes:OtherAddons() end, "FLIGHT_OTHER",
      function() ns.DB:Set("settings.routes.flightTimes", false) end),
  } }
end

local function modules()
  local rows = {}
  for _, m in ipairs(ns.ModuleManager:List()) do
    local name = m.name
    rows[#rows + 1] = { type = "toggle", labelKey = m.titleKey, descKey = m.descKey,
      get = function() return m.enabled == true end,
      set = function(enabled) ns.ModuleManager:SetEnabled(name, enabled) end }
  end
  return { id = "modules", titleKey = "SETTINGS_MODULES", rows = rows }
end

local function data()
  return { id = "data", titleKey = "SETTINGS_DATA", rows = {
    { type = "button", labelKey = "SETTING_RESET", descKey = "SETTING_RESET_DESC", buttonKey = "ACTION_RESET",
      variant = "danger", onClick = resetClicked },
  } }
end

local function compat()
  local rows = {}
  for _, entry in ipairs(ns.Integrations:List()) do
    local id = entry.id
    rows[#rows + 1] = { type = "toggle", labelKey = entry.labelKey,
      desc = function() return integrationDesc(id) end,
      get = function() return ns.DB:Get("settings.integrations." .. id) ~= false end,
      set = function(enabled) ns.Integrations:SetEnabled(id, enabled) end,
      enabled = function() return not ns.Integrations:IsSafeMode() end,
      badge = function() return Pure.BadgeFor(ns.Integrations:GetState(id)) end }
  end
  rows[#rows + 1] = { type = "toggle", labelKey = "SETTING_SAFE_MODE", descKey = "SETTING_SAFE_MODE_DESC",
    get = function() return ns.Integrations:IsSafeMode() end,
    set = function(on) ns.Integrations:SetSafeMode(on) end }
  return { id = "compat", titleKey = "SETTINGS_COMPAT", rows = rows }
end

local function about()
  return { id = "about", titleKey = "SETTINGS_ABOUT", rows = {
    { type = "value", labelKey = "SETTING_VERSION", value = function() return ns.version end },
    { type = "value", labelKey = "SETTING_LICENSE", value = function() return Pure.LICENSE end },
    { type = "info", labelKey = "SETTING_CREDITS", descKey = "SETTING_CREDITS_DESC" },
    { type = "toggle", labelKey = "SETTING_SUPPORT_NAV", descKey = "SETTING_SUPPORT_NAV_DESC",
      get = on("settings.showSupport"), set = write("settings.showSupport") },
  } }
end
Pure.LICENSE = "GPL-3.0" -- the TOC's X-License

-- The page's tabs (25 §3.5, A5) and their cards, in order. Module settings live on the modules'
-- pages (UI/Shell/CardPage.lua, A4).
SettingsPage.TABS = {
  { id = "general", labelKey = "SETTINGS_TAB_GENERAL", cards = function() return { general(), experimental() } end },
  { id = "features", labelKey = "SETTINGS_TAB_FEATURES", view = function(parent) return UI.FeaturesView:Create(parent) end },
  { id = "map", labelKey = "SETTINGS_TAB_MAP", cards = function() return { map(), waypoint() } end },
  { id = "modules", labelKey = "SETTINGS_MODULES", cards = function() return { modules() } end },
  { id = "compat", labelKey = "SETTINGS_COMPAT", cards = function() return { compat() } end },
  { id = "about", labelKey = "SETTINGS_TAB_ABOUT", cards = function() return { data(), about() } end },
}

-- Every card in page order.
function SettingsPage.Groups()
  local groups = {}
  for _, tab in ipairs(SettingsPage.TABS) do
    for _, card in ipairs(tab.cards and tab.cards() or {}) do
      card.tab = tab.id
      groups[#groups + 1] = card
    end
  end
  return groups
end

---------------------------------------------------------------------------
-- The page: a header, the tabs, and a card page per tab (made when first shown)
---------------------------------------------------------------------------

local Methods = {}

local function savedTab()
  local window = ns.DB:Get("window")
  window.tabs = type(window.tabs) == "table" and window.tabs or {}
  return window.tabs
end

local function tabDef(id)
  for _, tab in ipairs(SettingsPage.TABS) do
    if tab.id == id then return tab end
  end
end

-- The card page of a tab, made the first time.
function Methods:TabPage(id)
  local built = self.built[id]
  if built then return built end
  local tab = tabDef(id)
  if not tab then return nil end
  if tab.view then
    built = tab.view(self.content)
  else
    local cards = tab.cards()
    for _, card in ipairs(cards) do card.tab = id end
    built = UI.CardPage:Create(self.content, { groups = cards })
  end
  built:ClearAllPoints()
  built:SetAllPoints(self.content)
  built:Hide()
  self.built[id] = built
  return built
end

function Methods:SelectTab(id)
  if not tabDef(id) then id = savedTab().Settings end
  if not tabDef(id) then id = SettingsPage.TABS[1].id end
  local ok, made = Util.SafeCall(self.TabPage, self, id)
  if not (ok and made) then return self.current end -- the tab could not be built: stay where we are
  for tabId, built in pairs(self.built) do
    if tabId ~= id then built:Hide() end
  end
  self.current = id
  savedTab().Settings = id
  local built = self:TabPage(id)
  built:Show()
  built:Relayout()
  self.tabs:Refresh()
  return id
end

function Methods:GetTab()
  return self.current
end

function Methods:Relayout()
  local y = Widgets.TextHeight(self.title) + Theme.space[1] + Widgets.TextHeight(self.subtitle) + Theme.space[3]
  self.tabs:ClearAllPoints()
  self.tabs:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
  self.tabs:SetPoint("RIGHT", self, "RIGHT", 0, 0)
  self.tabs:Relayout()
  self.content:ClearAllPoints()
  self.content:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(y + Theme.size.tabs + Theme.space[4]))
  self.content:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
  for _, built in pairs(self.built) do built:Relayout() end -- the hidden ones too: their rows stay current
  self.pending = false
end

-- Many changes in one frame (a reset, an integration switch) make one relayout, after the
-- services have applied them.
function Methods:Schedule()
  if self.pending then return end
  self.pending = true
  C_Timer.After(0, function()
    if self.pending then self:Relayout() end
  end)
end

-- Every tab's page (tests, the search, debugging).
local function allPages(self)
  for _, tab in ipairs(SettingsPage.TABS) do self:TabPage(tab.id) end
  return self.built
end

-- Rows by label key (tests, debugging), in any tab.
function Methods:GetRow(labelKey)
  for _, tab in ipairs(SettingsPage.TABS) do
    local built = allPages(self)[tab.id]
    for _, card in ipairs(built.cards) do
      for _, row in ipairs(card.rows) do
        if row.def.labelKey == labelKey then
          if not self.built[tab.id]:IsShown() then UI.SettingRows:LayoutCard(card) end
          return row
        end
      end
    end
  end
end

function Methods:GetCard(id)
  for _, tab in ipairs(SettingsPage.TABS) do
    local card = allPages(self)[tab.id]:GetCard(id)
    if card then
      if not self.built[tab.id]:IsShown() then UI.SettingRows:LayoutCard(card) end
      return card
    end
  end
end

-- Goes to a card (and row) for the search: its tab, then the card page's Reveal.
function Methods:Reveal(cardId, labelKey)
  for _, tab in ipairs(SettingsPage.TABS) do
    if allPages(self)[tab.id]:GetCard(cardId) then
      self:SelectTab(tab.id)
      return self.built[tab.id]:Reveal(cardId, labelKey)
    end
  end
  return false
end

local function create(parent)
  local frame = CreateFrame("Frame", nil, parent)
  Widgets.Mix(frame, Methods)
  frame.built = {}
  frame.title = frame:CreateFontString(nil, "OVERLAY")
  frame.title:SetFontObject(Theme.font("title"))
  Widgets.TextColor(frame.title, "text.primary")
  ns.UI.Text.Set(frame.title, "NAV_SETTINGS")
  frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
  frame.subtitle = frame:CreateFontString(nil, "OVERLAY")
  frame.subtitle:SetFontObject(Theme.font("body"))
  Widgets.TextColor(frame.subtitle, "text.secondary")
  ns.UI.Text.Set(frame.subtitle, "SETTINGS_SUBTITLE")
  frame.subtitle:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -Theme.space[1])
  local options = {}
  for i, tab in ipairs(SettingsPage.TABS) do options[i] = { value = tab.id, textKey = tab.labelKey } end
  frame.tabs = UI.Tabs:Create(frame, { tabs = options, line = true,
    get = function() return frame.current end, set = function(id) frame:SelectTab(id) end })
  frame.content = CreateFrame("Frame", nil, frame)
  frame.content.craftbuddyEmbedded = true
  page = frame
  frame:Relayout()
  frame:SelectTab(nil)
  Widgets.FollowLanguage(frame)
  return frame
end

local function onShow()
  local schedule = function() if page then page:Schedule() end end
  for _, msg in ipairs({ "CRAFTBUDDY_SETTINGS_CHANGED", "CRAFTBUDDY_MODULE_CHANGED", "CRAFTBUDDY_SAFE_MODE_CHANGED" }) do
    ns.Bus:Listen(msg, schedule, LIVE_OWNER)
  end
  if page then page:Relayout() end
end

local function onHide()
  ns.Bus:UnlistenAll(LIVE_OWNER)
end

function SettingsPage:GetPage()
  return page
end

UI.MainFrame:RegisterPage(SettingsPage.ID, { create = create, onShow = onShow, onHide = onHide })
