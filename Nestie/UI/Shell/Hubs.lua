-- Hub pages (25 §2, §6.3, ADR-046): one sidebar item for several pages, shown as tabs. Screen (Info
-- Bar, Threat, Damage numbers, Game bars) and Reminders (its own Notifications tab, then Buffs).
--
--   ┌ Screen                                     [⤧ Layout mode] ┐
--   │ Everything Nestie puts on your screen                       │
--   │ Info Bar   Threat   Damage numbers   Game bars              │  UI.Tabs, 2 px accent line
--   │ ─────────────────────────────────────────────────────────── │
--   │ (the tab's own page; a card page leaves its title out)      │
--
--   ns.UI.Hubs:Register("Screen", { navKey, navIcon, group, order, titleKey, subtitleKey,
--     action = { textKey, icon, onClick } })                -- a button at the header's right (optional)
--   ns.UI.Hubs:AddTab("Reminders", { id = "Notifications", labelKey, order, create = fn(parent), onShow, onHide })
--
-- A module joins a hub with hub = "<id>" in its ModuleManager definition: its page (CreatePage,
-- OnPageShow, OnPageHide) becomes a tab labelled with its navKey (titleKey otherwise), in module
-- order. Core tabs come before modules of the same order. A hub is a page (MainFrame) while it has a
-- tab; MainFrame:Open("InfoBar") opens the Screen hub on that tab. The chosen tab is remembered per hub
-- (NestieDB.window.tabs).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local UI = ns.UI
local ipairs, pairs, type, table_sort = ipairs, pairs, type, table.sort

local Hubs = {}
UI.Hubs = Hubs

local defs, order = {}, {} -- id -> definition; ids in registration order
local nextTab = {} -- hub id -> the tab the next SelectTab(nil) shows (MainFrame opening a hub on a tab)
local coreTabs = {} -- hub id -> { tab, ... }
local pages = {} -- hub id -> built page

function Hubs:Register(id, def)
  def = def or {}
  def.id = id
  if not defs[id] then order[#order + 1] = id end
  defs[id] = def
  coreTabs[id] = coreTabs[id] or {}
  UI.MainFrame:RegisterPage(id, {
    hub = true,
    create = function(parent) return Hubs:CreatePage(id, parent) end,
    onShow = function() if pages[id] then pages[id]:SetWindowShown(true) end end,
    onHide = function() if pages[id] then pages[id]:SetWindowShown(false) end end,
  })
end

function Hubs:Get(id)
  return defs[id]
end

-- Hubs in registration order.
function Hubs:List()
  local list = {}
  for i, id in ipairs(order) do list[i] = defs[id] end
  return list
end

function Hubs:AddTab(hubId, tab)
  coreTabs[hubId] = coreTabs[hubId] or {}
  tab.order = tab.order or 0
  coreTabs[hubId][#coreTabs[hubId] + 1] = tab
end

-- The tabs a hub shows now: its core tabs and its enabled modules, in order.
function Hubs:Tabs(hubId)
  local tabs = {}
  for _, tab in ipairs(coreTabs[hubId] or {}) do tabs[#tabs + 1] = { id = tab.id, labelKey = tab.labelKey, order = tab.order, core = tab } end
  for _, m in ipairs(ns.ModuleManager:List()) do
    if m.hub == hubId and m.enabled then
      tabs[#tabs + 1] = { id = m.name, labelKey = m.navKey or m.titleKey, order = m.order, module = m }
    end
  end
  table_sort(tabs, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    if (a.core ~= nil) ~= (b.core ~= nil) then return a.core ~= nil end
    return a.id < b.id
  end)
  return tabs
end

function Hubs:IsVisible(hubId)
  return defs[hubId] ~= nil and #self:Tabs(hubId) > 0
end

-- hub id, tab id for a page id that lives in a hub (a module with a hub field, or a core tab), else nil.
function Hubs:HubOf(pageId)
  local m = ns.ModuleManager:Get(pageId)
  if m and m.hub and defs[m.hub] then return m.hub, pageId end
  for hubId, tabs in pairs(coreTabs) do
    for _, tab in ipairs(tabs) do
      if tab.id == pageId then return hubId, pageId end
    end
  end
end

function Hubs:GetPage(hubId)
  return pages[hubId]
end

---------------------------------------------------------------------------
-- The hub page
---------------------------------------------------------------------------

local function savedTabs()
  local window = ns.DB:Get("window")
  window.tabs = type(window.tabs) == "table" and window.tabs or {}
  return window.tabs
end

local Methods = {}

local function tabCallback(tab, which)
  if tab.core then return tab.core[which] end
  local m, method = tab.module, which == "onShow" and "OnPageShow" or "OnPageHide"
  if m and type(m[method]) == "function" then return function() m[method](m) end end
end

-- onShow / onHide of the current tab, once per change.
local function setTabShown(self, shown)
  local id = self.current
  local built = id and self.built[id]
  if not built or built.visible == shown then return end
  built.visible = shown
  local fn = tabCallback(built.tab, shown and "onShow" or "onHide")
  if fn then Util.SafeCallAs("hub:" .. self.hubId .. ":" .. id, fn) end
end

-- The hub page shows or hides with the window (MainFrame's onShow / onHide); so does its tab.
function Methods:SetWindowShown(shown)
  self.windowShown = shown
  setTabShown(self, shown)
end

local function build(self, tab)
  local create = tab.core and tab.core.create
  if tab.module and type(tab.module.CreatePage) == "function" then
    create = function(parent) return tab.module:CreatePage(parent) end
  end
  if not create then return nil end
  local ok, frame = Util.SafeCallAs("hub:" .. self.hubId .. ":" .. tab.id, create, self.content)
  if not (ok and type(frame) == "table") then return nil end
  frame:SetParent(self.content)
  frame:ClearAllPoints()
  frame:SetAllPoints(self.content)
  return { tab = tab, frame = frame }
end

-- The tab a hub opens on when it is built or shown next (MainFrame:ShowPage of a tab's page id).
function Hubs:SetNextTab(hubId, tabId)
  nextTab[hubId] = tabId
end

-- Shows a tab (nil: the remembered one, else the first). Returns the tab id shown.
function Methods:SelectTab(id)
  if id == nil and nextTab[self.hubId] then id = nextTab[self.hubId] end
  nextTab[self.hubId] = nil
  local tabs = Hubs:Tabs(self.hubId)
  local chosen
  for _, tab in ipairs(tabs) do
    if tab.id == id then chosen = tab end
  end
  if not chosen then
    local remembered = savedTabs()[self.hubId]
    for _, tab in ipairs(tabs) do
      if tab.id == remembered then chosen = tab end
    end
  end
  chosen = chosen or tabs[1]
  if self.current and self.current ~= (chosen and chosen.id) then
    local old = self.built[self.current]
    setTabShown(self, false)
    if old then old.frame:Hide() end
  end
  self.current = chosen and chosen.id or nil
  self.tabs:Refresh()
  if not chosen then return nil end
  savedTabs()[self.hubId] = chosen.id
  local built = self.built[chosen.id]
  if built and built.tab.module ~= chosen.module then built = nil end
  if not built then
    built = build(self, chosen)
    self.built[chosen.id] = built
  end
  if built then
    built.tab = chosen
    built.frame:Show()
    if self.windowShown then setTabShown(self, true) end
  end
  return chosen.id
end

function Methods:GetTab()
  return self.current
end

-- The page of a tab, once it has been shown (tests, the search).
function Methods:GetTabFrame(id)
  local built = self.built[id]
  return built and built.frame
end

-- Tabs again after a module was switched on or off; a tab that left takes the page to the first one.
function Methods:RefreshTabs()
  local tabs = Hubs:Tabs(self.hubId)
  local options, present = {}, {}
  for i, tab in ipairs(tabs) do
    options[i] = { value = tab.id, textKey = tab.labelKey }
    present[tab.id] = true
  end
  self.tabs:SetTabs(options)
  for id, built in pairs(self.built) do
    if not present[id] then
      if id == self.current then setTabShown(self, false) end
      built.frame:Hide()
    end
  end
  if not present[self.current or ""] then
    self.current = nil
    self:SelectTab(nil)
  else
    self.tabs:Refresh()
  end
end

function Methods:Relayout()
  local y = Widgets.TextHeight(self.title) + Theme.space[1] + Widgets.TextHeight(self.subtitle) + Theme.space[3]
  self.tabs:ClearAllPoints()
  self.tabs:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
  self.tabs:SetPoint("RIGHT", self, "RIGHT", 0, 0)
  self.tabs:Relayout()
  y = y + Theme.size.tabs + Theme.space[4]
  self.content:ClearAllPoints()
  self.content:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
  self.content:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
end

function Hubs:CreatePage(hubId, parent)
  local def = defs[hubId]
  local page = CreateFrame("Frame", nil, parent)
  Widgets.Mix(page, Methods)
  page.hubId, page.built = hubId, {}
  page.title = page:CreateFontString(nil, "OVERLAY")
  page.title:SetFontObject(Theme.font("title"))
  Widgets.TextColor(page.title, "text.primary")
  page.title:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
  UI.Text.Set(page.title, def.titleKey or def.navKey)
  page.subtitle = page:CreateFontString(nil, "OVERLAY")
  page.subtitle:SetFontObject(Theme.font("body"))
  Widgets.TextColor(page.subtitle, "text.secondary")
  page.subtitle:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -Theme.space[1])
  UI.Text.Set(page.subtitle, def.subtitleKey)
  if def.action then
    page.action = UI.Button:Create(page, { variant = "secondary", textKey = def.action.textKey, icon = def.action.icon,
      onClick = function() if def.action.onClick then Util.SafeCallAs("hub:" .. hubId .. ":action", def.action.onClick) end end })
    page.action:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
    for _, fs in ipairs({ page.title, page.subtitle }) do
      fs:SetJustifyH("LEFT")
      fs:SetPoint("RIGHT", page.action, "LEFT", -Theme.space[3], 0)
    end
  end
  page.tabs = UI.Tabs:Create(page, { tabs = {}, line = true,
    get = function() return page.current end,
    set = function(value) page:SelectTab(value) end })
  page.content = CreateFrame("Frame", nil, page)
  page.content.nestieEmbedded = true
  pages[hubId] = page
  page:RefreshTabs()
  page:Relayout()
  Widgets.FollowLanguage(page)
  ns.Bus:Listen("NESTIE_MODULE_CHANGED", function(name)
    local m = ns.ModuleManager:Get(name)
    if m and m.hub == hubId then page:RefreshTabs() end
  end, page)
  return page
end

-- Screen: everything Nestie puts on the screen; its modules join with hub = "Screen" (P23-8).
-- Its header's button starts the layout mode (UI/Shell/LayoutMode.lua loads later).
Hubs:Register("Screen", { navKey = "NAV_SCREEN", navIcon = "monitor", group = "utility", order = 42,
  titleKey = "HUB_SCREEN_TITLE", subtitleKey = "HUB_SCREEN_SUBTITLE",
  action = { textKey = "LAYOUT_MODE", icon = "move", onClick = function() UI.LayoutMode:Toggle() end } })
