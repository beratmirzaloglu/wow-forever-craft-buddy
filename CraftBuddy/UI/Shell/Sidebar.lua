-- Sidebar (docs/04-UI-UX.md §4.5, 25 §2, §3.1): the main window's navigation. Overview at the top, then
-- the enabled modules and the hubs (Screen, Reminders; UI.Hubs) under their group titles (EXPLORE,
-- CHARACTER, UTILITY) in order, in a list that scrolls by itself; Settings stays at the bottom. The
-- selected item sits on bg.selected with primary text, an accent icon and a 2 px accent bar at the
-- sidebar's edge; hover is bg.hover. A module that is switched off leaves the list at once, and if
-- its page was showing, the window moves to the default page. Support and the version are in the
-- footer (P23-12).
--
--   ns.UI.Sidebar:Build(window.sidebar)   -- MainFrame does this when it builds the window
--
-- Module fields it reads: navKey (short label; titleKey otherwise), navIcon (a Theme glyph, tinted;
-- the module's game icon otherwise), hub (the module is a tab of that hub, not an item) and
-- navBadge(self) -> short text or nil (a count at the item's right: Weapons' learnable weapons).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local UI = ns.UI
local ipairs, type, table_remove, table_sort = ipairs, type, table.remove, table.sort
local math_max, math_min = math.max, math.min

local Sidebar = {}
UI.Sidebar = Sidebar

local Pure = {}
Sidebar.Pure = Pure

Sidebar.SETTINGS = "Settings"
Sidebar.SUPPORT = "Support"
Sidebar.HOME = "Home"
local OWNER = "UI.Sidebar"
local BAR_WIDTH = 2
local BAR_INSET = 7 -- the accent bar leaves 7 px above and below (mockup)
local ICON_CROP = 0.07
local ICON_GAP = 10 -- between icon and label (mockup)
local BADGE_PAD = 5
local WHEEL_STEP = 32

local frame -- the sidebar area
local scroll, child, indicator
local selected
local items = {} -- list items in list order
local pool = {}
local headers, headerPool = {}, {}
local settingsItem, divider
local listHeight = 0

---------------------------------------------------------------------------
-- Pure: what the list shows
---------------------------------------------------------------------------

-- The list for module groups (ModuleManager:GetGroups(true) shape) and hubs ({ id, group, order,
-- navKey, navIcon, visible }): { { header = titleKey }, { id, labelKey, icon, module | hub }, … }.
-- Modules in a hub and disabled modules are left out; a hub sits in its group by order; a group
-- without items has no header.
function Pure.Entries(groups, hubs, order)
  local byGroup, ids, known = {}, {}, {}
  for _, h in ipairs(hubs or {}) do known[h.id] = true end -- a module of an unknown hub stays an item
  local function bucket(id)
    if not byGroup[id] then
      byGroup[id] = {}
      ids[#ids + 1] = id
    end
    return byGroup[id]
  end
  for _, g in ipairs(groups) do
    for _, m in ipairs(g.modules) do
      if m.enabled and not (m.hub and known[m.hub]) then
        local b = bucket(g.id)
        b[#b + 1] = { id = m.name, labelKey = m.navKey or m.titleKey, icon = m.navIcon or m.icon, order = m.order, module = m }
      end
    end
  end
  for _, h in ipairs(hubs or {}) do
    if h.visible then
      local b = bucket(h.group or "utility")
      b[#b + 1] = { id = h.id, labelKey = h.navKey, icon = h.navIcon, order = h.order or 100, hub = h }
    end
  end
  local rank = {}
  for i, id in ipairs(order or {}) do rank[id] = i end
  table_sort(ids, function(a, b)
    local ra, rb = rank[a] or math.huge, rank[b] or math.huge
    if ra ~= rb then return ra < rb end
    return a < b
  end)
  local list = {}
  for _, id in ipairs(ids) do
    local b = byGroup[id]
    table_sort(b, function(x, y)
      if x.order ~= y.order then return x.order < y.order end
      return x.id < y.id
    end)
    list[#list + 1] = { header = "GROUP_" .. id:upper() }
    for _, e in ipairs(b) do list[#list + 1] = e end
  end
  return list
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------

local function paint(item)
  local isSelected = item.id == selected
  local hover = item.hovered == true
  Widgets.PaintOrHide(item.bg, (isSelected and "bg.selected") or (hover and "bg.hover") or nil)
  Widgets.TextColor(item.label, (isSelected or hover) and "text.primary" or "text.secondary")
  item.bar:SetShown(isSelected)
  if item.themed then
    Widgets.Paint(item.icon, isSelected and "accent" or ((hover and "text.primary") or "text.secondary"))
  end
end

local function onEnter(item) item.hovered = true; paint(item) end
local function onLeave(item) item.hovered = false; paint(item) end
local function onClick(item)
  if item.id then UI.MainFrame:ShowPage(item.id) end
end
local function onWheel(_, delta) Sidebar:ScrollBy(-delta * WHEEL_STEP) end

local function newItem(parent)
  local item = CreateFrame("Button", nil, parent)
  item:SetHeight(Theme.size.sidebarItem)
  item.bg = Widgets.RoundedTexture(item, "BACKGROUND", "control", 0)
  item.bar = item:CreateTexture(nil, "ARTWORK")
  item.bar:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(item.bar, "accent")
  item.bar:SetWidth(BAR_WIDTH)
  item.bar:SetPoint("TOPLEFT", item, "TOPLEFT", -Theme.space[2], -BAR_INSET)
  item.bar:SetPoint("BOTTOMLEFT", item, "BOTTOMLEFT", -Theme.space[2], BAR_INSET)
  item.icon = item:CreateTexture(nil, "ARTWORK")
  item.icon:SetSize(Theme.icon.inline, Theme.icon.inline)
  item.icon:SetPoint("LEFT", item, "LEFT", Theme.space[2], 0)
  item.label = item:CreateFontString(nil, "OVERLAY")
  item.label:SetFontObject(Theme.font("label"))
  item.label:SetJustifyH("LEFT")
  item.label:SetWordWrap(false)
  item.label:SetPoint("LEFT", item.icon, "RIGHT", ICON_GAP, 0)
  item.label:SetPoint("RIGHT", item, "RIGHT", -Theme.space[2], 0)
  -- a count at the right (navBadge): a small pill
  item.badge = CreateFrame("Frame", nil, item)
  item.badge:SetHeight(Theme.size.badge)
  item.badge:SetPoint("RIGHT", item, "RIGHT", -Theme.space[2], 0)
  Widgets.Surface(item.badge, "card")
  Widgets.SetSurface(item.badge, "border.subtle", nil)
  item.badge.text = item.badge:CreateFontString(nil, "OVERLAY")
  item.badge.text:SetFontObject(Theme.font("overline"))
  Widgets.TextColor(item.badge.text, "text.secondary")
  item.badge.text:SetPoint("CENTER", item.badge, "CENTER", 0, 0)
  item.badge:Hide()
  item:RegisterForClicks("LeftButtonUp")
  item:SetScript("OnEnter", onEnter)
  item:SetScript("OnLeave", onLeave)
  item:SetScript("OnClick", onClick)
  item:EnableMouseWheel(true)
  item:SetScript("OnMouseWheel", onWheel)
  return item
end

-- id, label key, icon (Theme glyph name or game icon)
local function bind(item, id, labelKey, icon)
  item.id = id
  ns.UI.Text.Set(item.label, labelKey)
  item.themed = Widgets.IsThemeIcon(icon)
  if item.themed then
    item.icon:SetTexture(Theme.texture(icon))
    item.icon:SetTexCoord(0, 1, 0, 1)
  else
    item.icon:SetTexture(icon)
    item.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    item.icon:SetVertexColor(1, 1, 1, 1)
    item.icon.craftbuddyToken = nil
  end
  item.hovered = false
  paint(item)
  item:Show()
end

-- The item's count from its module's navBadge, if any.
local function bindBadge(item)
  local text
  local m = item.module
  if m and type(m.navBadge) == "function" then
    local ok, value = Util.SafeCallAs("sidebar:badge", m.navBadge, m)
    if ok and value ~= nil and value ~= "" then text = tostring(value) end
  end
  item.badge:SetShown(text ~= nil)
  item.label:ClearAllPoints()
  item.label:SetPoint("LEFT", item.icon, "RIGHT", ICON_GAP, 0)
  if text then
    item.badge.text:SetText(text)
    item.badge:SetWidth(Widgets.TextWidth(item.badge.text) + 2 * BADGE_PAD)
    item.label:SetPoint("RIGHT", item.badge, "LEFT", -Theme.space[1], 0)
  else
    item.label:SetPoint("RIGHT", item, "RIGHT", -Theme.space[2], 0)
  end
end

local function header()
  local fs = table_remove(headerPool)
  if not fs then
    fs = child:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(Theme.font("overline"))
    Widgets.TextColor(fs, "text.muted")
  end
  fs:Show()
  headers[#headers + 1] = fs
  return fs
end

---------------------------------------------------------------------------
-- Building the list
---------------------------------------------------------------------------

local function hubEntries()
  local list = {}
  if not UI.Hubs then return list end
  for _, h in ipairs(UI.Hubs:List()) do
    list[#list + 1] = { id = h.id, group = h.group, order = h.order, navKey = h.navKey, navIcon = h.navIcon,
      visible = UI.Hubs:IsVisible(h.id) }
  end
  return list
end

-- The modules and hubs the sidebar lists now, in its order, without the group headers (the search).
function Sidebar.Pages()
  local out = {}
  for _, e in ipairs(Pure.Entries(ns.ModuleManager:GetGroups(true), hubEntries(), ns.ModuleManager.GROUP_ORDER)) do
    if not e.header then out[#out + 1] = e end
  end
  return out
end

-- Lists Overview, the enabled modules and the hubs again (after a module was switched on or off).
function Sidebar:Refresh()
  if not frame then return end
  for _, item in ipairs(items) do
    item:Hide()
    item.id, item.module = nil, nil
    pool[#pool + 1] = item
  end
  items = {}
  for _, fs in ipairs(headers) do
    ns.UI.Text.Clear(fs)
    fs:Hide()
    headerPool[#headerPool + 1] = fs
  end
  headers = {}

  local pad = Theme.space[2]
  local y = Theme.space[3]
  local function place(id, labelKey, icon, module)
    local item = table_remove(pool) or newItem(child)
    item.module = module
    bind(item, id, labelKey, icon)
    bindBadge(item)
    item:ClearAllPoints()
    item:SetPoint("TOPLEFT", child, "TOPLEFT", pad, -y)
    item:SetPoint("RIGHT", child, "RIGHT", -pad, 0)
    items[#items + 1] = item
    y = y + Theme.size.sidebarItem
  end
  if UI.MainFrame:IsRegistered(Sidebar.HOME) then
    place(Sidebar.HOME, "NAV_HOME", "home")
    y = y + Theme.space[2]
  end
  local entries = Pure.Entries(ns.ModuleManager:GetGroups(true), hubEntries(), ns.ModuleManager.GROUP_ORDER)
  for _, e in ipairs(entries) do
    if e.header then
      local title = header()
      ns.UI.Text.SetUpper(title, e.header)
      title:ClearAllPoints()
      title:SetPoint("TOPLEFT", child, "TOPLEFT", pad + Theme.space[2], -(y + Theme.space[1]))
      y = y + Theme.space[1] + Widgets.TextHeight(title) + Theme.space[2]
    else
      place(e.id, e.labelKey, e.icon, e.module)
    end
  end
  listHeight = y + Theme.space[2]
  child:SetHeight(listHeight)
  self:ScrollBy(0)
end

-- The counts only (a level, a learned spell).
function Sidebar:RefreshBadges()
  for _, item in ipairs(items) do bindBadge(item) end
end

function Sidebar:ScrollBy(delta)
  if not scroll then return end
  local range = math_max(0, listHeight - (scroll:GetHeight() or 0))
  local y = math_max(0, math_min(range, (scroll:GetVerticalScroll() or 0) + delta))
  scroll:SetVerticalScroll(y)
  indicator:Update(y, range, scroll:GetHeight() or 0)
end

-- Scrolls the list so the item of this page is in view.
local function reveal(id)
  if not scroll then return end
  for i, item in ipairs(items) do
    if item.id == id then
      local _, _, _, _, top = item:GetPoint(1)
      top = -(top or 0)
      local view = scroll:GetHeight() or 0
      local offset = scroll:GetVerticalScroll() or 0
      if view > 0 and top < offset then
        Sidebar:ScrollBy(top - offset - Theme.space[2])
      elseif view > 0 and top + Theme.size.sidebarItem > offset + view then
        Sidebar:ScrollBy(top + Theme.size.sidebarItem - offset - view + Theme.space[2])
      end
      return i
    end
  end
end

-- Repaints for the page the window shows.
function Sidebar:Select(id)
  selected = id
  for _, item in ipairs(items) do paint(item) end
  if settingsItem then paint(settingsItem) end
  reveal(id)
end

function Sidebar:GetSelected()
  return selected
end

-- Items in list order, then Settings (tests, debugging, the gamepad's LB / RB).
function Sidebar:GetItems()
  local list = {}
  for i, item in ipairs(items) do list[i] = item end
  list[#list + 1] = settingsItem
  return list
end

function Sidebar:Build(area)
  frame = area
  local pad = Theme.space[2]

  settingsItem = newItem(frame)
  bind(settingsItem, Sidebar.SETTINGS, "NAV_SETTINGS", "gear")
  settingsItem:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", pad, Theme.space[3])
  settingsItem:SetPoint("RIGHT", frame, "RIGHT", -pad, 0)
  settingsItem:SetScript("OnMouseWheel", nil)

  divider = Widgets.Line(frame, "ARTWORK", "border.subtle")
  divider:SetPoint("BOTTOMLEFT", settingsItem, "TOPLEFT", 0, Theme.space[2])
  divider:SetPoint("RIGHT", frame, "RIGHT", -pad, 0)

  scroll = CreateFrame("ScrollFrame", nil, frame)
  scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
  scroll:SetPoint("BOTTOMRIGHT", divider, "TOPRIGHT", pad, Theme.space[1])
  child = CreateFrame("Frame", nil, scroll)
  child:SetWidth(Theme.size.sidebar)
  child:SetHeight(1)
  scroll:SetScrollChild(child)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", onWheel)
  scroll:SetScript("OnSizeChanged", function() Sidebar:ScrollBy(0) end)
  indicator = Widgets.ScrollIndicator(scroll)

  self:Refresh()
  self:Select(UI.MainFrame:GetPage())

  ns.Bus:Listen("CRAFTBUDDY_PAGE_CHANGED", function(id) Sidebar:Select(id) end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", function() Sidebar:RefreshBadges() end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_MODULE_CHANGED", function(name, enabled)
    Sidebar:Refresh()
    Sidebar:Select(selected)
    local page = UI.MainFrame:GetPage()
    if not enabled and page and not UI.MainFrame:IsPage(page) then
      UI.MainFrame:ShowPage(UI.MainFrame:DefaultPage())
    end
  end, OWNER)
end

-- Settings is a page from the start: selectable, on the placeholder until SettingsPage (P7-3)
-- registers its frame.
if not UI.MainFrame:IsRegistered(Sidebar.SETTINGS) then UI.MainFrame:RegisterPage(Sidebar.SETTINGS) end
