-- The launchers' quick menu (docs/04-UI-UX.md §4.4): right-click on the minimap button, the LibDBIcon or
-- LibDataBroker launcher or the Addon Compartment entry opens it at the launcher. It holds the on/off
-- switches other parts of CraftBuddy add (P22-4) and the layout mode (P23-15). Nothing is added to Blizzard's
-- menus.
--
-- Styled(desc) gives one of CraftBuddy's own menu descriptions the Turkish-capable font (ADR-014: SetFont is
-- swallowed by the menu compositor, SetFontObject works); every CraftBuddy context menu (the threat meter, the
-- info bar, the direction arrow, the session window) uses it.
local ADDON_NAME, ns = ...

local Compat, Util, Theme = ns.Compat, ns.Util, ns.UI.Theme
local L = ns.L
local ipairs, type, table_sort, table_remove = ipairs, type, table.sort, table.remove

local QuickMenu = {}
ns.UI.QuickMenu = QuickMenu

-- A def field that may be a value or a function of L.
local function evaluate(value)
  if type(value) ~= "function" then return value end
  local ok, result = Util.SafeCall(value, L)
  if ok then return result end
  return nil
end

---------------------------------------------------------------------------
-- Fonts (ADR-014)
---------------------------------------------------------------------------

local function applyFont(frame)
  local fs = frame and frame.fontString
  if not fs then return end
  fs:SetFontObject(Theme.turkishFontFor(fs))
  fs:SetTextToFit(fs:GetText()) -- the menu measures row width after the initializers
end

function QuickMenu.Styled(desc)
  if type(desc) == "table" and type(desc.AddInitializer) == "function" then
    desc:AddInitializer(function(frame) Util.SafeCallAs("quickmenu:font", applyFont, frame) end)
  end
  return desc
end
local styled = QuickMenu.Styled

---------------------------------------------------------------------------
-- Switches (P22-4): on/off checkboxes other parts of CraftBuddy add to the quick menu.
--   QuickMenu:AddSwitch({ id, owner, order, labelKey | label(L), get(), set(value), isVisible() })
---------------------------------------------------------------------------

local switches = {}

function QuickMenu:AddSwitch(def)
  assert(type(def) == "table" and type(def.id) == "string", "a switch needs an id")
  for i, s in ipairs(switches) do
    if s.id == def.id then
      switches[i] = def
      return def
    end
  end
  switches[#switches + 1] = def
  return def
end

function QuickMenu:RemoveSwitches(owner)
  for i = #switches, 1, -1 do
    if switches[i].owner == owner then table_remove(switches, i) end
  end
end

---------------------------------------------------------------------------
-- Entries: a row other parts of CraftBuddy build themselves, with a submenu when they need one.
--   QuickMenu:AddEntry({ id, owner, order, build(root), isVisible(), lead })   build adds its rows to the menu;
--   lead = true puts it right under "Open window", before the switches (4.0: the next step)
---------------------------------------------------------------------------

local entries = {}

function QuickMenu:AddEntry(def)
  assert(type(def) == "table" and type(def.id) == "string" and type(def.build) == "function", "an entry needs an id and build")
  for i, e in ipairs(entries) do
    if e.id == def.id then
      entries[i] = def
      return def
    end
  end
  entries[#entries + 1] = def
  return def
end

function QuickMenu:RemoveEntries(owner)
  for i = #entries, 1, -1 do
    if entries[i].owner == owner then table_remove(entries, i) end
  end
end

-- The entries shown now, by order.
function QuickMenu:GetEntries()
  local list = {}
  for _, e in ipairs(entries) do
    if not e.isVisible or evaluate(e.isVisible) == true then list[#list + 1] = e end
  end
  table_sort(list, function(a, b) return (a.order or 100) < (b.order or 100) end)
  return list
end

-- The switches shown now, by owner then order.
function QuickMenu:GetSwitches()
  local list = {}
  for _, s in ipairs(switches) do
    if not s.isVisible or evaluate(s.isVisible) == true then list[#list + 1] = s end
  end
  table_sort(list, function(a, b)
    if (a.owner or "") ~= (b.owner or "") then return (a.owner or "") < (b.owner or "") end
    return (a.order or 100) < (b.order or 100)
  end)
  return list
end

---------------------------------------------------------------------------
-- Content
---------------------------------------------------------------------------

-- Fills a menu description: the title, the window, the switches and the entries (not in safe mode) and the layout
-- mode.
function QuickMenu.Build(owner, root)
  styled(root:CreateTitle(ns.UI.Launcher and ns.UI.Launcher.BRAND or "CraftBuddy"))
  styled(root:CreateButton(L.QUICK_OPEN_WINDOW, function() ns.UI.MainFrame:Toggle() end))
  local extra = not ns.Integrations:IsSafeMode() and QuickMenu:GetEntries() or {}
  for _, e in ipairs(extra) do
    if e.lead then
      root:CreateDivider()
      Util.SafeCallAs("quickmenu:" .. e.id, e.build, root)
    end
  end
  local list = QuickMenu:GetSwitches()
  if #list > 0 and not ns.Integrations:IsSafeMode() then
    root:CreateDivider()
    styled(root:CreateTitle(L.QUICK_SWITCHES_TITLE))
    for _, s in ipairs(list) do
      styled(root:CreateCheckbox(evaluate(s.label) or L[s.labelKey] or s.id,
        function() return evaluate(s.get) == true end,
        function()
          Util.SafeCallAs("quickmenu:switch", s.set, not (evaluate(s.get) == true))
          return MenuResponse and MenuResponse.Refresh -- keeps the menu open for the next click
        end))
    end
  end
  local rest = {}
  for _, e in ipairs(extra) do if not e.lead then rest[#rest + 1] = e end end
  if #rest > 0 then
    root:CreateDivider()
    for _, e in ipairs(rest) do Util.SafeCallAs("quickmenu:" .. e.id, e.build, root) end
  end
  local layout = ns.UI.LayoutMode
  if layout then
    root:CreateDivider()
    styled(root:CreateButton(L.LAYOUT_MODE, function() layout:Toggle() end))
  end
end

-- Opens the menu at owner (nil: at the cursor). false on a client without context menus.
function QuickMenu:Open(owner)
  if not Compat.has.ContextMenu then
    Util.Print(L.QUICK_MENU_UNAVAILABLE)
    return false
  end
  MenuUtil.CreateContextMenu(owner or UIParent, function(o, root)
    Util.SafeCallAs("quickmenu:build", QuickMenu.Build, o, root)
  end)
  return true
end

ns.Slash:Register("menu", function() QuickMenu:Open() end, "HELP_MENU")
