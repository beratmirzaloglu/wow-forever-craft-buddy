-- Sidebar (docs/26 §4.2, ui-mockup-v4.html §1–§2, C1-3): the main window's navigation, the window's full height.
--
--   [icon] CraftBuddy                      the brand (it moves the window)
--   [⌕ Search or go …            ]          UI.Search's box
--   MY PROFESSIONS                          the character's professions: the game icon in a tile with the
--   [■] Tailoring                142        profession's colour, the skill at the right and a thin line under the
--       ───────────                         name (the skill out of 300)
--   GENERAL                                 the enabled modules under their group titles
--   ⚡ Conveniences
--   ───────────────────────────
--   ⚙ Settings                              at the bottom, always
--   ♥ Support · v1.0.0                      Support (settings.showSupport) and the version
--
-- The selected item sits on bg.selected with primary text and a 2 px accent bar at its left; hover is bg.hover.
-- Classic theme (ADR-081): the list is the game's Settings category list (Options_List_Active / Options_List_Hover,
-- gold names that turn white), and the brand gives way to the window's title strip.
-- The list scrolls by itself, so the window is never taller for it. A module that is switched off leaves at once,
-- and if its page was showing, the window moves to the default page.
--
--   ns.UI.Sidebar:Build(window.sidebar)   -- MainFrame does this when it builds the window
--
-- Module fields it reads: navKey (short label; titleKey otherwise), navIcon (a Theme glyph, tinted; the module's
-- game icon otherwise), navHidden (not listed: the Professions
-- module, whose cards live on the profession pages) and navBadge(self) -> short text or nil.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, type, table_remove, table_sort, tostring, tonumber = ipairs, type, table.remove, table.sort, tostring, tonumber
local math_max, math_min = math.max, math.min

local Sidebar = {}
UI.Sidebar = Sidebar

local Pure = {}
Sidebar.Pure = Pure

Sidebar.TODAY = "Today" -- 4.0: the first page (Modules/Professions/Today.lua registers it)
Sidebar.SETTINGS = "Settings"
Sidebar.SUPPORT = "Support"
Sidebar.PROF_PREFIX = "Prof:" -- a profession's page id: "Prof:TAILORING"
Sidebar.SKILL_MAX = 300
local OWNER = "UI.Sidebar"
local BAR_WIDTH = 2
local BAR_INSET = 8
local ICON_CROP = 0.07
local ICON_GAP = 10
local BADGE_PAD = 5
local WHEEL_STEP = 34

local frame, window -- the sidebar area, the main window
local brand, scroll, child, indicator
local selected
local items = {} -- list items in list order
local pool, profPool = {}, {}
local headers, headerPool = {}, {}
local emptyNote
local settingsItem, supportItem, divider, version
local listHeight = 0

---------------------------------------------------------------------------
-- Pure: what the list shows
---------------------------------------------------------------------------

-- The list for module groups (ModuleManager:GetGroups(true) shape): { { header = titleKey }, { id, labelKey,
-- icon, module }, … }. Hidden and disabled modules are left out; a group without items has no header.
function Pure.Entries(groups, order)
  local byGroup, ids = {}, {}
  local function bucket(id)
    if not byGroup[id] then
      byGroup[id] = {}
      ids[#ids + 1] = id
    end
    return byGroup[id]
  end
  for _, g in ipairs(groups) do
    for _, m in ipairs(g.modules) do
      if m.enabled and not m.navHidden then
        local b = bucket(g.id)
        b[#b + 1] = { id = m.name, labelKey = m.navKey or m.titleKey, icon = m.navIcon or m.icon, order = m.order, module = m }
      end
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

-- A skill out of 300 as a 0–1 share for the line under a profession (pure).
function Pure.SkillShare(rank)
  rank = tonumber(rank) or 0
  return math_max(0, math_min(1, rank / Sidebar.SKILL_MAX))
end

-- The profession pages to list: the character's professions that have a page (Player:GetProfessions order).
local function professions()
  local out = {}
  for _, p in ipairs(ns.Services.Player:GetProfessions()) do
    local id = Sidebar.PROF_PREFIX .. p.key
    if UI.MainFrame:IsRegistered(id) then out[#out + 1] = { id = id, key = p.key, rank = p.rank, max = p.max } end
  end
  return out
end

-- Today when it is there (4.0), else the first profession's page id, or nil (MainFrame:DefaultPage).
function Sidebar.FirstPage()
  if UI.MainFrame:IsRegistered(Sidebar.TODAY) then return Sidebar.TODAY end
  local list = professions()
  return list[1] and list[1].id or nil
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------

local function paint(item)
  local isSelected = item.id == selected
  local hover = item.hovered == true
  local classic = ns.UI.Skin.Controls() and ns.UI.Skin.ListHighlight(item, true, isSelected, hover)
  if not classic then ns.UI.Skin.ListHighlight(item, false) end
  Widgets.PaintOrHide(item.bg, (not classic) and ((isSelected and "bg.selected") or (hover and "bg.hover")) or nil)
  Widgets.TextColor(item.label, (isSelected or hover) and "text.primary" or "text.secondary")
  item.bar:SetShown(isSelected and not classic)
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

local function base(parent)
  local item = CreateFrame("Button", nil, parent)
  item:SetHeight(Theme.size.sidebarItem)
  item.bg = Widgets.RoundedTexture(item, "BACKGROUND", "control", 0)
  item.bar = item:CreateTexture(nil, "ARTWORK")
  item.bar:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(item.bar, "accent")
  item.bar:SetWidth(BAR_WIDTH)
  item.bar:SetPoint("TOPLEFT", item, "TOPLEFT", 0, -BAR_INSET)
  item.bar:SetPoint("BOTTOMLEFT", item, "BOTTOMLEFT", 0, BAR_INSET)
  item.label = item:CreateFontString(nil, "OVERLAY")
  item.label:SetFontObject(Theme.font("label"))
  item.label:SetJustifyH("LEFT")
  item.label:SetWordWrap(false)
  item:RegisterForClicks("LeftButtonUp")
  item:SetScript("OnEnter", onEnter)
  item:SetScript("OnLeave", onLeave)
  item:SetScript("OnClick", onClick)
  item:EnableMouseWheel(true)
  item:SetScript("OnMouseWheel", onWheel)
  return item
end

local function newItem(parent)
  local item = base(parent)
  item.icon = item:CreateTexture(nil, "ARTWORK")
  item.icon:SetSize(Theme.icon.inline, Theme.icon.inline)
  item.icon:SetPoint("LEFT", item, "LEFT", Theme.space[3], 0)
  item.label:SetPoint("LEFT", item.icon, "RIGHT", ICON_GAP, 0)
  item.label:SetPoint("RIGHT", item, "RIGHT", -Theme.space[2], 0)
  -- a count at the right (navBadge): a small accent pill
  item.badge = CreateFrame("Frame", nil, item)
  item.badge:SetHeight(Theme.size.badge)
  item.badge:SetPoint("RIGHT", item, "RIGHT", -Theme.space[2], 0)
  Widgets.Surface(item.badge, "badge")
  Widgets.SetSurface(item.badge, "accent", nil)
  item.badge.text = item.badge:CreateFontString(nil, "OVERLAY")
  item.badge.text:SetFontObject(Theme.font("overline"))
  Widgets.TextColor(item.badge.text, "text.onAccent")
  item.badge.text:SetPoint("CENTER", item.badge, "CENTER", 0, 0)
  item.badge:Hide()
  return item
end

-- A profession: its game icon in a tile with the profession's colour, the skill at the right, a line under it.
local function newProfItem(parent)
  local item = base(parent)
  item.tile = Widgets.IconTile(item, Theme.size.profIcon)
  item.tile:SetPoint("LEFT", item, "LEFT", Theme.space[2], 0)
  item.skill = item:CreateFontString(nil, "OVERLAY")
  item.skill:SetFontObject(Theme.font("caption"))
  item.skill:SetPoint("RIGHT", item, "RIGHT", -Theme.space[2], 1)
  item.label:SetPoint("LEFT", item.tile, "RIGHT", ICON_GAP, 1)
  item.label:SetPoint("RIGHT", item.skill, "LEFT", -Theme.space[1], 0)
  item.track = item:CreateTexture(nil, "ARTWORK")
  item.track:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(item.track, "border.subtle")
  item.track:SetHeight(Theme.size.profBar)
  item.track:SetPoint("BOTTOMLEFT", item, "BOTTOMLEFT", Theme.space[2] + Theme.size.profIcon + ICON_GAP, Theme.space[1])
  item.track:SetPoint("RIGHT", item, "RIGHT", -Theme.space[2], 0)
  item.fill = item:CreateTexture(nil, "ARTWORK", nil, 1)
  item.fill:SetColorTexture(1, 1, 1, 1)
  item.fill:SetHeight(Theme.size.profBar)
  item.fill:SetPoint("LEFT", item.track, "LEFT", 0, 0)
  item.isProfession = true
  item:SetScript("OnSizeChanged", paintFill) -- once the client has laid the item out
  return item
end

-- id, label key, icon (Theme glyph name or game icon)
local function bind(item, id, labelKey, icon)
  item.id = id
  UI.Text.Set(item.label, labelKey)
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

-- The width the line under a profession spans at full skill.
-- From the item's own width: the line's own width is not settled when the item is bound and read as almost
-- nothing (0.2.0-test.4: every line looked empty).
local function trackWidth(item)
  local width = (item:GetWidth() or 0) - 2 * Theme.space[2] - Theme.size.profIcon - ICON_GAP
  if width > 20 then return width end
  return Theme.size.sidebar - 4 * Theme.space[2] - Theme.size.profIcon - ICON_GAP
end

local function paintFill(item)
  item.fill:SetWidth(math_max(1, trackWidth(item) * (item.share or 0)))
end

local function bindProfession(item, p)
  local prof = ns.Data.ProfessionByKey[p.key]
  item.id, item.key = p.id, p.key
  UI.Text.SetTerm(item.label, "PROF_" .. p.key)
  item.tile:SetIcon(Compat.GetSpellIcon(prof.spell) or prof.iconFallback)
  Widgets.Paint(item.tile.rim, "prof." .. p.key)
  local atCap = p.rank and p.max and p.rank >= p.max and p.max < Sidebar.SKILL_MAX
  item.skill:SetText(p.rank and tostring(p.rank) or "")
  Widgets.TextColor(item.skill, atCap and "warning" or "text.muted")
  Widgets.Paint(item.fill, "prof." .. p.key)
  item.share = Pure.SkillShare(p.rank)
  paintFill(item)
  item.atCap = atCap
  item.hovered = false
  paint(item)
  item:Show()
end

-- The item's count from its module's navBadge, if any.
local function bindBadge(item)
  local text
  local m = item.module
  if m and type(m.navBadge) == "function" then
    local ok, value = Util.SafeCallKeep("sidebar:badge", m.navBadge, m)
    if ok and value ~= nil and value ~= "" then text = tostring(value) end
  end
  item.badge:SetShown(text ~= nil)
  item.label:ClearAllPoints()
  item.label:SetPoint("LEFT", item.icon, "RIGHT", ICON_GAP, 0)
  if text then
    item.badge.text:SetText(text)
    item.badge:SetWidth(math_max(Theme.size.badge, Widgets.TextWidth(item.badge.text) + 2 * BADGE_PAD))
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

-- The pages the sidebar lists now, in its order, without the group headers (the search): the professions, then
-- the modules.
function Sidebar.Pages()
  local out = {}
  if UI.MainFrame:IsRegistered(Sidebar.TODAY) then
    out[#out + 1] = { id = Sidebar.TODAY, labelKey = "NAV_TODAY", icon = "home" }
  end
  for _, p in ipairs(professions()) do
    local prof = ns.Data.ProfessionByKey[p.key]
    out[#out + 1] = { id = p.id, labelKey = "PROF_" .. p.key, term = true, profession = p.key,
      icon = Compat.GetSpellIcon(prof.spell) or prof.iconFallback }
  end
  for _, e in ipairs(Pure.Entries(ns.ModuleManager:GetGroups(true), ns.ModuleManager.GROUP_ORDER)) do
    if not e.header then out[#out + 1] = e end
  end
  return out
end

local function release()
  for _, item in ipairs(items) do
    item:Hide()
    item.id, item.module, item.key = nil, nil, nil
    if item.isProfession then profPool[#profPool + 1] = item else pool[#pool + 1] = item end
  end
  items = {}
  for _, fs in ipairs(headers) do
    UI.Text.Clear(fs)
    fs:Hide()
    headerPool[#headerPool + 1] = fs
  end
  headers = {}
end

-- Lists the professions and the enabled modules again.
function Sidebar:Refresh()
  if not frame then return end
  release()
  local pad = Theme.space[2]
  local y = 0
  local function title(key)
    local fs = header()
    UI.Text.SetUpper(fs, key)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", child, "TOPLEFT", pad + Theme.space[2], -(y + Theme.space[3]))
    y = y + Theme.space[3] + Widgets.TextHeight(fs) + Theme.space[2]
  end
  local function placeItem(item)
    item:ClearAllPoints()
    item:SetPoint("TOPLEFT", child, "TOPLEFT", pad, -y)
    item:SetPoint("RIGHT", child, "RIGHT", -pad, 0)
    items[#items + 1] = item
    y = y + Theme.size.sidebarItem + 2
  end

  if UI.MainFrame:IsRegistered(Sidebar.TODAY) then
    local item = table_remove(pool) or newItem(child)
    item.module = nil
    bind(item, Sidebar.TODAY, "NAV_TODAY", "home")
    bindBadge(item)
    placeItem(item)
  end
  title("GROUP_PROFESSIONS")
  local list = professions()
  emptyNote:ClearAllPoints()
  emptyNote:SetShown(#list == 0)
  if #list == 0 then
    emptyNote:SetPoint("TOPLEFT", child, "TOPLEFT", pad + Theme.space[2], -y)
    emptyNote:SetPoint("RIGHT", child, "RIGHT", -(pad + Theme.space[2]), 0)
    y = y + Widgets.TextHeight(emptyNote) + Theme.space[2]
  end
  for _, p in ipairs(list) do
    local item = table_remove(profPool) or newProfItem(child)
    placeItem(item)
    bindProfession(item, p)
  end

  for _, e in ipairs(Pure.Entries(ns.ModuleManager:GetGroups(true), ns.ModuleManager.GROUP_ORDER)) do
    if e.header then
      title(e.header)
    else
      local item = table_remove(pool) or newItem(child)
      item.module = e.module
      bind(item, e.id, e.labelKey, e.icon)
      bindBadge(item)
      placeItem(item)
    end
  end
  listHeight = y + Theme.space[2]
  child:SetHeight(listHeight)
  self:ScrollBy(0)
end

-- The counts and the skills only (a level, a skill point).
function Sidebar:RefreshBadges()
  local byId = {}
  for _, p in ipairs(professions()) do byId[p.id] = p end
  for _, item in ipairs(items) do
    if item.isProfession then
      if byId[item.id] then bindProfession(item, byId[item.id]) end
    else
      bindBadge(item)
    end
  end
  self:Select(selected)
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
  if supportItem then
    paint(supportItem)
    Widgets.Paint(supportItem.icon, "danger")
  end
  reveal(id)
end

function Sidebar:GetSelected()
  return selected
end

-- Items in list order, then Settings and Support (tests, debugging, the gamepad's LB / RB).
function Sidebar:GetItems()
  local list = {}
  for i, item in ipairs(items) do list[i] = item end
  list[#list + 1] = settingsItem
  if supportItem and supportItem:IsShown() then list[#list + 1] = supportItem end
  return list
end

function Sidebar:GetBrand() return brand end

-- The brand shows in the modern theme; in the classic one the window's title strip names CraftBuddy and the search
-- box takes the brand's place. Items are repainted for the theme's selection.
local searchBox
function Sidebar:ApplyTheme()
  if not frame then return end
  local classic = ns.UI.Skin.Applies(UI.MainFrame:GetWindow() or frame)
  brand:SetShown(not classic)
  if searchBox then
    local pad = Theme.space[2]
    searchBox:ClearAllPoints()
    if classic then
      searchBox:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + Theme.space[1], -Theme.space[3])
      searchBox:SetPoint("RIGHT", frame, "RIGHT", -(pad + Theme.space[1]), 0)
    else
      searchBox:SetPoint("TOPLEFT", brand, "BOTTOMLEFT", 0, -Theme.space[2])
      searchBox:SetPoint("RIGHT", frame, "RIGHT", -pad, 0)
    end
  end
  self:Select(selected)
end
function Sidebar:GetVersion() return version end

local function refreshSupport()
  if not supportItem then return end
  supportItem:SetShown(ns.DB:Get("settings.showSupport") ~= false)
end

function Sidebar:Build(area)
  frame = area
  window = UI.MainFrame:GetWindow()
  local pad = Theme.space[2]

  -- the brand: the app icon and the wordmark; it moves the window
  brand = CreateFrame("Frame", nil, frame)
  brand:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -Theme.space[3])
  brand:SetPoint("RIGHT", frame, "RIGHT", -pad, 0)
  brand:SetHeight(Theme.size.control + Theme.space[1])
  brand.icon = brand:CreateTexture(nil, "ARTWORK")
  brand.icon:SetTexture(Theme.texture("app-icon"))
  brand.icon:SetSize(Theme.icon.row - 4, Theme.icon.row - 4)
  brand.icon:SetPoint("LEFT", brand, "LEFT", Theme.space[1], 0)
  brand.wordmark = brand:CreateFontString(nil, "OVERLAY")
  brand.wordmark:SetFontObject(Theme.font("wordmark"))
  Widgets.TextColor(brand.wordmark, "text.primary")
  brand.wordmark:SetText("CraftBuddy")
  brand.wordmark:SetPoint("LEFT", brand.icon, "RIGHT", Theme.space[2], 0)
  UI.MainFrame:MakeDragHandle(brand)

  local top = brand
  if UI.Search and window then
    local box = UI.Search:Build(window, frame)
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", brand, "BOTTOMLEFT", 0, -Theme.space[2])
    box:SetPoint("RIGHT", frame, "RIGHT", -pad, 0)
    top = box
    searchBox = box
  end

  -- the bottom: Support (with the version) under Settings
  supportItem = newItem(frame)
  bind(supportItem, Sidebar.SUPPORT, "NAV_SUPPORT", "heart")
  supportItem:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", pad, Theme.space[2])
  supportItem:SetPoint("RIGHT", frame, "RIGHT", -pad, 0)
  supportItem:SetScript("OnMouseWheel", nil)
  version = supportItem:CreateFontString(nil, "OVERLAY")
  version:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(version, "text.muted")
  version:SetPoint("RIGHT", supportItem, "RIGHT", -Theme.space[2], 0)
  UI.Text.Set(version, "SIDEBAR_VERSION", { version = ns.version })
  supportItem.label:ClearAllPoints()
  supportItem.label:SetPoint("LEFT", supportItem.icon, "RIGHT", ICON_GAP, 0)
  supportItem.label:SetPoint("RIGHT", version, "LEFT", -Theme.space[1], 0)

  settingsItem = newItem(frame)
  bind(settingsItem, Sidebar.SETTINGS, "NAV_SETTINGS", "gear")
  settingsItem:SetPoint("BOTTOMLEFT", supportItem, "TOPLEFT", 0, 2)
  settingsItem:SetPoint("RIGHT", frame, "RIGHT", -pad, 0)
  settingsItem:SetScript("OnMouseWheel", nil)

  divider = Widgets.Line(frame, "ARTWORK", "border.subtle")
  divider:SetPoint("BOTTOMLEFT", settingsItem, "TOPLEFT", 0, Theme.space[2])
  divider:SetPoint("RIGHT", frame, "RIGHT", -pad, 0)

  scroll = CreateFrame("ScrollFrame", nil, frame)
  scroll:SetPoint("TOPLEFT", top, "BOTTOMLEFT", -pad, -Theme.space[3])
  scroll:SetPoint("BOTTOMRIGHT", divider, "TOPRIGHT", pad, Theme.space[1])
  child = CreateFrame("Frame", nil, scroll)
  child:SetWidth(Theme.size.sidebar)
  child:SetHeight(1)
  scroll:SetScrollChild(child)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", onWheel)
  scroll:SetScript("OnSizeChanged", function() Sidebar:ScrollBy(0) end)
  indicator = Widgets.ScrollIndicator(scroll)

  emptyNote = child:CreateFontString(nil, "OVERLAY")
  emptyNote:SetFontObject(Theme.font("caption"))
  emptyNote:SetJustifyH("LEFT")
  Widgets.TextColor(emptyNote, "text.muted")
  UI.Text.Set(emptyNote, "SIDEBAR_NO_PROFESSIONS")

  refreshSupport()
  self:Refresh()
  self:Select(UI.MainFrame:GetPage())

  ns.Bus:Listen("CRAFTBUDDY_PAGE_CHANGED", function(id) Sidebar:Select(id) end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", function(field)
    if field == "professions" then
      Sidebar:Refresh()
      Sidebar:Select(selected)
    else
      Sidebar:RefreshBadges()
    end
  end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if path == "settings.showSupport" or path == "*" then refreshSupport() end
  end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_MODULE_CHANGED", function(name, enabled)
    Sidebar:Refresh()
    Sidebar:Select(selected)
    local page = UI.MainFrame:GetPage()
    if not enabled and page and not UI.MainFrame:IsPage(page) then
      UI.MainFrame:ShowPage(UI.MainFrame:DefaultPage())
    end
  end, OWNER)
  Sidebar.Relayout = function() Sidebar:Refresh(); Sidebar:Select(selected) end
  Widgets.FollowLanguage(Sidebar)
end

-- Settings is a page from the start: selectable, on the placeholder until SettingsPage (P7-3)
-- registers its frame.
if not UI.MainFrame:IsRegistered(Sidebar.SETTINGS) then UI.MainFrame:RegisterPage(Sidebar.SETTINGS) end
