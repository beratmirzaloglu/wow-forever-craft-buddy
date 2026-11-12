-- Search (25 §10, A6, P23-17): the box in the window's header. As you type (SearchBox's 0.15 s pause) a
-- flyout under it lists, at most five each:
--   SETTINGS  a setting row or card by its name (or a word of its description), with its page on the right
--   PAGES     the sidebar's pages, the hubs' tabs, the Settings tabs
-- ↑ ↓ choose, Enter opens, ESC closes the list (a second ESC clears the box). Going to a setting opens its
-- page (or its tab), scrolls the row into view and lights it up for 1.2 s.
--
-- The index is read in the current language at each search, from what the pages draw: the sidebar and
-- the hubs, SettingsPage.Groups(), a module's M:GetSearchGroups() (card pages), RemindersPage.Groups() and
-- the Features registry.
-- Matching ignores case and Turkish letters (ı = i, ş = s …), so "tamir", "TAMİR" and "tamır" agree.
--
--   ns.UI.Search:Find("repair") -> { settings = { entry, … }, pages = { … } }
--   ns.UI.Search:SetQuery("repair")            -- /craftbuddy search repair (/craftbuddy ara tamir)
local ADDON_NAME, ns = ...

local Util = ns.Util
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type, table_sort, math_min = ipairs, pairs, type, table.sort, math.min

local Search = {}
UI.Search = Search

Search.MAX = 5 -- results per section
Search.MIN = 2 -- letters before anything is looked up
Search.PLACES = 4 -- towns to go to (C5-3)
Search.WIDTH = 360 -- the result list
local OWNER = "UI.Search"

---------------------------------------------------------------------------
-- Pure: matching (tests)
---------------------------------------------------------------------------

local Pure = {}
Search.Pure = Pure

local FOLD = {
  ["\195\167"] = "c", ["\196\159"] = "g", ["\196\177"] = "i", ["\195\182"] = "o", ["\197\159"] = "s",
  ["\195\188"] = "u", ["\195\162"] = "a", ["\195\174"] = "i", ["\195\187"] = "u", ["\195\169"] = "e",
}

-- Lower case in either language with the Turkish letters folded to plain ones and spaces squeezed.
function Pure.Fold(s)
  s = Util.LowerTR(s or "")
  s = s:gsub("[\195-\197][\128-\191]", function(c) return FOLD[c] end)
  s = s:gsub("%s+", " ")
  return Util.Trim(s)
end

local function startsWith(s, prefix)
  return s:sub(1, #prefix) == prefix
end

-- How well a folded query matches a text and its description: nil (not at all) or a score.
-- The whole query in the name counts most (equal, start, a word's start, anywhere), then every word
-- found in the name or the description.
function Pure.Score(query, text, desc)
  if query == "" then return nil end
  local t = Pure.Fold(text)
  if t == query then return 100 end
  if startsWith(t, query) then return 80 end
  if t:find(" " .. query, 1, true) then return 60 end
  if t:find(query, 1, true) then return 40 end
  local d = desc and Pure.Fold(desc) or ""
  local score = 0
  for word in query:gmatch("%S+") do
    if startsWith(t, word) or t:find(" " .. word, 1, true) then
      score = score + 10
    elseif t:find(word, 1, true) then
      score = score + 6
    elseif d:find(word, 1, true) then
      score = score + 2
    else
      return nil
    end
  end
  return score
end

-- The best `max` entries for a query (raw text), the better first, then in index order.
function Pure.Rank(entries, query, max)
  local q = Pure.Fold(query)
  local found = {}
  for i, e in ipairs(entries) do
    local score = Pure.Score(q, e.text, e.desc)
    if score then found[#found + 1] = { entry = e, score = score, index = i } end
  end
  table_sort(found, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    return a.index < b.index
  end)
  local out = {}
  for i = 1, math_min(max or Search.MAX, #found) do out[i] = found[i].entry end
  return out
end

---------------------------------------------------------------------------
-- Index
---------------------------------------------------------------------------

local function text(value)
  if type(value) == "function" then
    local ok, v = Util.SafeCallKeep("search:text", value)
    value = ok and v or nil
  end
  if type(value) == "string" and value ~= "" then return value end
end

local function shown(def)
  if def.visible == nil then return true end
  local ok, v = Util.SafeCallKeep("search:visible", def.visible)
  return ok and v ~= false
end

local SKIP_ROWS = { custom = true, notice = true, link = true }

-- The frame a page draws in: a hub's tab, else the page itself.
local function pageFrame(pageId)
  local hubId, tabId = UI.Hubs:HubOf(pageId)
  if hubId then
    local hub = UI.Hubs:GetPage(hubId)
    return hub and hub:GetTab() == tabId and hub:GetTabFrame(tabId) or nil
  end
  return UI.MainFrame:GetPageFrame(pageId)
end

local function revealOn(pageId, cardId, labelKey)
  UI.MainFrame:Open(pageId)
  local frame = pageFrame(pageId)
  if frame and frame.Reveal and cardId then frame:Reveal(cardId, labelKey) end
end

-- Setting entries of SettingRows groups. reveal(cardId, labelKey) goes there.
local function addGroups(out, groups, where, icon, reveal)
  for _, group in ipairs(groups or {}) do
    if shown(group) then
      local title = group.titleKey and L[group.titleKey]
      if title then
        out[#out + 1] = { kind = "setting", text = title, desc = group.descKey and L[group.descKey] or text(group.desc),
          where = where, icon = icon, card = group.id, go = function() reveal(group.id, nil) end }
      end
      for _, row in ipairs(group.rows or {}) do
        if not SKIP_ROWS[row.type] and shown(row) then
          local label = row.labelKey and L[row.labelKey] or text(row.label)
          if label then
            out[#out + 1] = { kind = "setting", text = label, desc = row.descKey and L[row.descKey] or text(row.desc),
              where = where, icon = icon, card = group.id, labelKey = row.labelKey,
              go = function() reveal(group.id, row.labelKey) end }
          end
        end
      end
    end
  end
end

local function moduleName(m)
  return L[m.navKey or m.titleKey]
end

local function settingEntries()
  local out = {}
  -- Settings, tab by tab
  local settingsName = L.NAV_SETTINGS
  for _, tab in ipairs(UI.SettingsPage.TABS) do
    addGroups(out, tab.cards and tab.cards() or {}, settingsName .. L.LIST_SEPARATOR .. L[tab.labelKey], "gear", function(cardId, labelKey)
      UI.MainFrame:Open(UI.SettingsPage.ID)
      local page = UI.SettingsPage:GetPage()
      if page then page:Reveal(cardId, labelKey) end
    end)
  end
  -- Reminders
  if UI.RemindersPage and UI.Hubs:IsVisible("Reminders") then
    addGroups(out, UI.RemindersPage.Groups(), L.NAV_REMINDERS, "bell", function(cardId, labelKey)
      revealOn(UI.RemindersPage.TAB, cardId, labelKey)
    end)
  end
  -- The modules' card pages
  for _, m in ipairs(ns.ModuleManager:List()) do
    if m.enabled then
      local where, icon = moduleName(m), m.navIcon or m.icon
      if type(m.GetSearchGroups) == "function" then
        local ok, groups = Util.SafeCallAs("module:" .. m.name .. ":search", m.GetSearchGroups, m)
        if ok then
          addGroups(out, groups, where, icon, function(cardId, labelKey) revealOn(m.name, cardId, labelKey) end)
        end
      end
    end
  end
  -- Every feature's switch: Settings → Features
  local featuresWhere = settingsName .. L.LIST_SEPARATOR .. L.SETTINGS_TAB_FEATURES
  for _, f in ipairs(ns.Services.Features:List()) do
    local id = f.id
    out[#out + 1] = { kind = "setting", text = L[f.labelKey], desc = f.descKey and L[f.descKey], where = featuresWhere,
      icon = f.icon, feature = id, go = function()
        UI.MainFrame:Open(UI.SettingsPage.ID)
        local page = UI.SettingsPage:GetPage()
        if page then
          page:SelectTab("features")
          local view = page:TabPage("features")
          if view and view.RevealFeature then view:RevealFeature(id) end
        end
      end }
  end
  return out
end

local function pageEntries()
  local out = {}
  local function add(id, labelKey, icon, where, desc, go)
    out[#out + 1] = { kind = "page", text = L[labelKey], where = where, icon = icon, desc = desc,
      go = go or function() UI.MainFrame:Open(id) end }
  end
  for _, e in ipairs(UI.Sidebar.Pages()) do
    add(e.id, e.labelKey, e.icon, nil, e.module and e.module.descKey and L[e.module.descKey])
    if e.hub then
      for _, tab in ipairs(UI.Hubs:Tabs(e.id)) do
        local m = tab.module
        add(tab.id, tab.labelKey, m and (m.navIcon or m.icon) or e.icon, L[e.labelKey], m and m.descKey and L[m.descKey])
      end
    end
  end
  add(UI.SettingsPage.ID, "NAV_SETTINGS", "gear")
  for _, tab in ipairs(UI.SettingsPage.TABS) do
    add(UI.SettingsPage.ID, tab.labelKey, "gear", L.NAV_SETTINGS, nil, function()
      UI.MainFrame:Open(UI.SettingsPage.ID)
      local page = UI.SettingsPage:GetPage()
      if page then page:SelectTab(tab.id) end
    end)
  end
  if UI.MainFrame:IsRegistered("Support") and ns.DB:Get("settings.showSupport") ~= false then
    add("Support", "NAV_SUPPORT", "heart")
  end
  return out
end

-- "Or go" (docs/26 §4.3 #5, C5-3): the towns with a flight master of the player's side (Data/Travel). Enter puts a
-- waypoint there; Services/Routes turns it into the route (flights, boats) when walking is not the fastest.
local towns
local function placeEntries()
  if not towns then
    towns = {}
    local data = type(ns.Data.LoadTravel) == "function" and ns.Data.LoadTravel() or nil
    for _, f in pairs(data and data.flights or {}) do
      towns[#towns + 1] = { name = f[1], m = f[5], x = f[6] / 100, y = f[7] / 100, side = f.f }
    end
    table.sort(towns, function(a, b) return a.name < b.name end)
  end
  -- every town, the player's side first (a tie in the ranking keeps this order)
  local code = ns.Services.Player:GetFactionCode()
  local mine, others = {}, {}
  for _, t in ipairs(towns) do
    local entry = { kind = "place", text = t.name, where = L.SEARCH_GO, icon = "waypoint",
      go = function() ns.Services.Waypoints:Set({ m = t.m, x = t.x, y = t.y }, t.name) end }
    local list = (not code or not t.side or t.side:find(code, 1, true)) and mine or others
    list[#list + 1] = entry
  end
  for _, e in ipairs(others) do mine[#mine + 1] = e end
  return mine
end

-- Everything a query finds, ranked.
function Search:Find(query)
  local q = Pure.Fold(query)
  local found = { settings = {}, pages = {}, places = {} }
  if #q < Search.MIN then return found end
  found.settings = Pure.Rank(settingEntries(), q, Search.MAX)
  found.pages = Pure.Rank(pageEntries(), q, Search.MAX)
  found.places = Pure.Rank(placeEntries(), q, Search.PLACES)
  return found
end

-- Every entry the search knows now (tests, /craftbuddy debug).
function Search:Index()
  return { settings = settingEntries(), pages = pageEntries(), places = placeEntries() }
end

---------------------------------------------------------------------------
-- The box and its list
---------------------------------------------------------------------------

local box, flyout
local results = {} -- the entries the list shows, in order
local selected = 1

function Search:Go(entry)
  if flyout then flyout:Close() end
  if box then
    box:SetText("")
    box.edit:ClearFocus()
  end
  if entry and entry.go then Util.SafeCallKeep("search:go", entry.go) end
end

local function render()
  local items = {}
  local found = Search.found or {}
  results = {}
  local function section(key, list)
    if #list == 0 then return end
    items[#items + 1] = { isHeader = true, textKey = key }
    for _, e in ipairs(list) do
      if not e.disabled then results[#results + 1] = e end
      local n = #results
      items[#items + 1] = { text = e.text, rightText = e.where, icon = e.icon, disabled = e.disabled,
        selected = not e.disabled and n == selected,
        onClick = function() Search:Go(e) end }
    end
  end
  section("SEARCH_SETTINGS", found.settings or {})
  section("SEARCH_PAGES", found.pages or {})
  section("SEARCH_PLACES", found.places or {})
  if #items == 0 then
    items[1] = { textKey = "SEARCH_EMPTY", textArgs = { query = box:GetText() }, disabled = true }
  end
  flyout:SetItems(items)
end

-- Looks the box's text up and shows (or closes) the list.
function Search:Update(query)
  if not (box and flyout) then return end
  query = query or box:GetText()
  if #Pure.Fold(query) < Search.MIN then
    Search.found = nil
    flyout:Close()
    return
  end
  Search.found = self:Find(query)
  selected = 1
  render()
  if not flyout:IsOpen() then flyout:Open(box, { side = "BOTTOM", bounds = UI.MainFrame:GetWindow() }) end
end

local function move(delta)
  if not (flyout and flyout:IsOpen()) or #results == 0 then return end
  selected = (selected - 1 + delta) % #results + 1
  render()
end

-- parent: where the box sits (the sidebar, C1-3); the window keeps it as window.search.
function Search:Build(window, parent)
  box = UI.SearchBox:Create(parent or window, { placeholderKey = "SEARCH_PLACEHOLDER",
    onChange = function(query) Search:Update(query) end })
  if box.edit.SetAltArrowKeyMode then box.edit:SetAltArrowKeyMode(false) end
  box.onArrow = function(key)
    if key == "UP" then move(-1) elseif key == "DOWN" then move(1) end
  end
  box.onEnter = function()
    if flyout:IsOpen() and results[selected] then
      Search:Go(results[selected])
      return true
    end
  end
  box.onEscape = function()
    if flyout:IsOpen() then
      flyout:Close()
      return true
    end
  end
  box.onFocus = function()
    if #Pure.Fold(box:GetText()) >= Search.MIN and not flyout:IsOpen() then Search:Update() end
  end
  flyout = UI.Flyout:Create({ width = Search.WIDTH })
  ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", function()
    if flyout:IsOpen() then Search:Update() end
  end, OWNER)
  window.search = box
  return box
end

-- Opens the window with this text in the box and its results shown.
function Search:SetQuery(query)
  UI.MainFrame:Open()
  if not box then return false end
  box:SetText(query or "")
  box.edit:SetFocus()
  return true
end

function Search:GetBox()
  return box
end

function Search:GetFlyout()
  return flyout
end

-- The entries the list shows and the chosen one (tests).
function Search:GetResults()
  return results, selected
end

local function slash(rest)
  Search:SetQuery(Util.Trim(rest or ""))
end
ns.Slash:Register("search", slash, "HELP_SEARCH")
ns.Slash:Register("ara", slash)
