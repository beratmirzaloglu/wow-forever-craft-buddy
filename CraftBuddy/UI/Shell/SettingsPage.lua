-- Settings page (docs/04-UI-UX.md §4.7, 25 §3.5, docs/26 §4.3 #8): Features (every switch, UI/Shell/FeaturesView.lua)
-- and cards of setting rows in two more tabs (4.0, ADR-095): General (with Profiles, ADR-093); Advanced (Modules,
-- Compatibility, Data and about)
-- (Data, About). Module settings are on the
-- modules' own card pages. Every change is written at once and applies
-- without a reload. It is the main window's "Settings" page, built the first time it is shown; while
-- shown it follows settings, modules, integrations and the language. The tab is remembered.
--
-- Rows and cards are drawn by UI/Shell/SettingRows.lua (row definitions are listed there).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local Compat = ns.Compat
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

-- The interface must reload for a profile or a reset to take effect. Forever blocks ReloadUI from an addon's own
-- code (user report 2026-11-22: "Interface action failed because of an AddOn", the settings copied but no reload), so
-- a row asks for it: a secure macro button running /reload (the player's click runs it, as typing /reload would).
local reloadWanted = false
function SettingsPage.WantReload()
  reloadWanted = true
  if page then page:Schedule() end
end

function SettingsPage.ReloadWanted() return reloadWanted end

local function reloadRow()
  return { type = "custom", visible = function() return reloadWanted end,
    create = function(row)
      local box = CreateFrame("Frame", nil, row)
      box.text = box:CreateFontString(nil, "OVERLAY")
      box.text:SetFontObject(UI.Theme.font("body"))
      box.text:SetJustifyH("LEFT")
      box.text:SetWordWrap(true)
      UI.Widgets.TextColor(box.text, "warning")
      box.text:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
      box.button = UI.Button:CreateMacro(box, { name = "CraftBuddyReloadButton", textKey = "SETTING_RELOAD_NOW", variant = "primary" })
      if box.button then
        Compat.SetMacroText(box.button, "/reload")
        box.button:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
        box.text:SetPoint("RIGHT", box.button, "LEFT", -UI.Theme.space[3], 0)
      else
        box.text:SetPoint("RIGHT", box, "RIGHT", 0, 0)
      end
      return box
    end,
    layout = function(box)
      UI.Text.Set(box.text, box.button and "SETTING_RELOAD_DESC" or "SETTING_RELOAD_TYPE")
      if box.button then box.button:SetWanted(reloadWanted) end
      local height = math.max(UI.Widgets.TextHeight(box.text), box.button and UI.Theme.size.control or 0)
      box:SetHeight(height)
      return height
    end }
end

local function resetClicked(button)
  if button.armed then
    ns.DB:Reset()
    Util.Print(L.RESET_DONE)
    SettingsPage.WantReload()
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
    { type = "segmented", labelKey = "SETTING_THEME", descKey = "SETTING_THEME_DESC",
      options = { { value = "modern", textKey = "THEME_MODERN" }, { value = "classic", textKey = "THEME_CLASSIC" } },
      get = function() return UI.Theme.Current() end, set = function(theme) UI.Theme.Set(theme) end },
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
    { type = "toggle", labelKey = "SETTING_MINIMAP_BUTTON",
      get = function() return ns.DB:Get("settings.minimapButton.hide") ~= true end,
      set = function(shown) ns.DB:Set("settings.minimapButton.hide", not shown) end },
    { type = "toggle", labelKey = "SETTING_BUTTON_BIN", descKey = "SETTING_BUTTON_BIN_DESC",
      get = is("settings.buttonBin.enabled"), set = write("settings.buttonBin.enabled") },
    { type = "button", labelKey = "BIN_CHOOSE_LABEL", descKey = "BIN_CHOOSE_DESC", buttonKey = "BIN_CHOOSE",
      visible = is("settings.buttonBin.enabled"), onClick = function() ns.UI.ButtonBin:Choose(true) end },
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
    reloadRow(),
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

-- Profiles (ADR-093, Core/DB.lua): which one this character uses, a new one, a copy from another, delete, reset.
-- Choosing, copying and resetting reload the interface (the settings change everywhere at once, as after Reset).
local NONE = "" -- the "choose a profile" line of the copy and delete lists

-- A profile's name as shown: Default in the player's language, the others as typed.
function Pure.ProfileText(name)
  if name == ns.DB.DEFAULT_PROFILE then return L.PROFILE_DEFAULT end
  return name
end

local function profileOptions(filter)
  local out = {}
  for _, name in ipairs(ns.DB:GetProfiles()) do
    if not filter or filter(name) then out[#out + 1] = { value = name, text = Pure.ProfileText(name) } end
  end
  return out
end

local function othersOptions(deletable)
  local current = ns.DB:GetProfile()
  local out = profileOptions(function(name)
    return name ~= current and not (deletable and name == ns.DB.DEFAULT_PROFILE)
  end)
  table.insert(out, 1, { value = NONE, textKey = "PROFILE_CHOOSE" })
  return out
end

local function reload(key, name)
  Util.Print(L:F(key, { name = Pure.ProfileText(name) }))
  SettingsPage.WantReload()
end

local function profileResetClicked(button)
  if button.armed then
    ns.DB:ResetProfile()
    reload("PROFILE_RESET_DONE", ns.DB:GetProfile())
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

local function profiles()
  return { id = "profiles", titleKey = "SETTINGS_PROFILES", rows = {
    reloadRow(),
    { type = "select", labelKey = "SETTING_PROFILE", descKey = "SETTING_PROFILE_DESC",
      options = function() return profileOptions() end,
      get = function() return ns.DB:GetProfile() end,
      set = function(name)
        if name == ns.DB:GetProfile() then return end
        local used = ns.DB:SetProfile(name)
        if used then reload("PROFILE_SWITCHED", used) end
      end },
    { type = "value", labelKey = "SETTING_PROFILE_USERS",
      value = function() return tostring(ns.DB:ProfileUsers(ns.DB:GetProfile())) end },
    { type = "input", labelKey = "SETTING_PROFILE_NEW", descKey = "SETTING_PROFILE_NEW_DESC",
      placeholderKey = "PROFILE_NEW_HINT", buttonKey = "PROFILE_CREATE",
      onSubmit = function(text)
        local name = ns.DB.CleanProfileName(text)
        if not name then
          Util.Print(L.PROFILE_NAME_EMPTY)
          return false
        end
        local existed = ns.DB:HasProfile(name)
        ns.DB:SetProfile(name)
        reload(existed and "PROFILE_SWITCHED" or "PROFILE_CREATED", name)
        return true
      end },
    { type = "select", labelKey = "SETTING_PROFILE_COPY", descKey = "SETTING_PROFILE_COPY_DESC",
      options = function() return othersOptions(false) end,
      get = function() return NONE end,
      set = function(name)
        if name ~= NONE and ns.DB:CopyProfile(name) then reload("PROFILE_COPIED", name) end
      end },
    { type = "select", labelKey = "SETTING_PROFILE_DELETE", descKey = "SETTING_PROFILE_DELETE_DESC",
      options = function() return othersOptions(true) end,
      get = function() return NONE end,
      set = function(name)
        if name ~= NONE and ns.DB:DeleteProfile(name) then
          Util.Print(L:F("PROFILE_DELETED", { name = Pure.ProfileText(name) }))
        end
      end },
    { type = "button", labelKey = "SETTING_PROFILE_RESET", descKey = "SETTING_PROFILE_RESET_DESC",
      buttonKey = "ACTION_RESET", variant = "danger", onClick = profileResetClicked },
    { type = "info", labelKey = "SETTING_PROFILE_NOTE", descKey = "SETTING_PROFILE_NOTE_DESC" },
  } }
end

-- The page's tabs (25 §3.5, A5) and their cards, in order. Module settings live on the modules'
-- pages (UI/Shell/CardPage.lua, A4).
-- 4.0 (ADR-095): three tabs instead of six. General holds the profiles; Features every switch; Advanced the
-- modules, the other addons, the data and the version.
SettingsPage.TABS = {
  { id = "general", labelKey = "SETTINGS_TAB_GENERAL", cards = function() return { general(), profiles() } end },
  { id = "features", labelKey = "SETTINGS_TAB_FEATURES", view = function(parent) return UI.FeaturesView:Create(parent) end },
  { id = "advanced", labelKey = "SETTINGS_TAB_ADVANCED", cards = function() return { modules(), compat(), data(), about() } end },
}
-- The tabs of 3.x, by the tab that holds their cards now (a remembered tab, the search, old callers).
SettingsPage.OLD_TABS = { profiles = "general", modules = "advanced", compat = "advanced", about = "advanced" }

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
  id = SettingsPage.OLD_TABS[id] or id
  if not tabDef(id) then id = SettingsPage.OLD_TABS[savedTab().Settings] or savedTab().Settings end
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
