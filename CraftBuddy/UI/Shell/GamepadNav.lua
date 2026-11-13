-- Gamepad navigation in the main window (docs/04-UI-UX.md §4.5c, P22-7, V93). Off until the player turns
-- on settings.gamepad (ADR-044); then, only while the window is shown, the window takes the controller's buttons
-- (Frame:EnableGamePadButton) and a focus moves over its controls:
--   D-pad up / down     previous / next control (the sidebar's pages first, then the page, top to bottom)
--   D-pad left / right  a slider's value one step down / up; elsewhere previous / next control
--   A (PAD1)            presses the focused control (its OnClick)
--   B (PAD2)            closes the window
--   LB / RB             previous / next page in the sidebar
-- A control is a shown, mouse-enabled frame with an OnClick script (buttons, toggles, segments, rows) or a
-- CraftBuddy slider. Controls scrolled out of the page are left out; moving past the last one scrolls the page.
-- The focus is a soft accent overlay over the control (mouse goes through it). Nothing of Blizzard's is touched.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local UI = ns.UI
local ipairs, type, table_sort, math_max, math_min = ipairs, type, table.sort, math.max, math.min

local GamepadNav = {}
UI.GamepadNav = GamepadNav

local Pure = {}
GamepadNav.Pure = Pure

local OWNER = "UI.GamepadNav"
GamepadNav.SCROLL_STEP = 80 -- pixels a page scrolls when the focus would leave it
GamepadNav.FOCUS_ALPHA = 0.18

GamepadNav.BUTTONS = {
  PADDUP = "up", PADDDOWN = "down", PADDLEFT = "left", PADDRIGHT = "right",
  PAD1 = "press", PAD2 = "back", PADLSHOULDER = "pagePrev", PADRSHOULDER = "pageNext",
}

---------------------------------------------------------------------------
-- Pure rules (tests/gamepadnav_spec.lua)
---------------------------------------------------------------------------

-- What a controller button does, or nil.
function Pure.Action(button)
  return GamepadNav.BUTTONS[button]
end

-- Controls in reading order: { { zone = 1 (sidebar) | 2 (page), top, left, index } } -> a new sorted list.
-- Without positions (top/left nil) the order found stays.
function Pure.Order(items)
  local sorted = {}
  for i, item in ipairs(items) do sorted[i] = item end
  table_sort(sorted, function(a, b)
    if a.zone ~= b.zone then return a.zone < b.zone end
    if a.top and b.top and math.abs(a.top - b.top) > 2 then return a.top > b.top end
    if a.left and b.left and a.left ~= b.left then return a.left < b.left end
    return a.index < b.index
  end)
  return sorted
end

-- The index to focus after `dir` (-1 / 1) from `current` in a list of `count`; nil at either end.
function Pure.Step(count, current, dir)
  if count == 0 then return nil end
  if not current then return dir > 0 and 1 or count end
  local nextIndex = current + dir
  if nextIndex < 1 or nextIndex > count then return nil end
  return nextIndex
end

-- The page before or after `current` in the sidebar's list of ids (wraps around).
function Pure.AdjacentPage(ids, current, dir)
  if #ids == 0 then return nil end
  for i, id in ipairs(ids) do
    if id == current then return ids[(i - 1 + dir) % #ids + 1] end
  end
  return ids[1]
end

---------------------------------------------------------------------------
-- Controls
---------------------------------------------------------------------------

local window, ring
local focused -- the focused control frame
local enabled = false -- the window takes the buttons now

local function shownUpTo(frame, root)
  while frame and frame ~= root do
    if frame.IsShown and not frame:IsShown() then return false end
    frame = frame:GetParent()
  end
  return frame == root
end

local function isSlider(frame)
  return type(frame.slider) == "table" and type(frame.get) == "function" and type(frame.step) == "number"
end

-- Buttons take clicks without EnableMouse; any other frame needs it.
local CLICKABLE = { Button = true, CheckButton = true }

local function isControl(frame)
  if isSlider(frame) then return true end
  local kind = frame.GetObjectType and frame:GetObjectType()
  if not CLICKABLE[kind] and not (frame.IsMouseEnabled and frame:IsMouseEnabled()) then return false end
  if not (frame.GetScript and frame:GetScript("OnClick")) then return false end
  if frame.IsEnabled and frame:IsEnabled() == false then return false end
  return true
end

-- Inside the area's visible rect (positions unknown: yes).
local function inView(frame, area)
  local top, bottom = frame.GetTop and frame:GetTop(), frame.GetBottom and frame:GetBottom()
  local aTop, aBottom = area.GetTop and area:GetTop(), area.GetBottom and area:GetBottom()
  if not (top and bottom and aTop and aBottom) then return true end
  return bottom >= aBottom - 1 and top <= aTop + 1
end

local function collect(frame, root, zone, out, area)
  if not (frame.GetChildren) then return end
  for _, child in ipairs({ frame:GetChildren() }) do
    if child ~= ring and child.IsShown and child:IsShown() then
      if isControl(child) then
        if inView(child, area) then
          out[#out + 1] = { frame = child, zone = zone, index = #out + 1,
            top = child.GetTop and child:GetTop() or nil, left = child.GetLeft and child:GetLeft() or nil }
        end
        if not isSlider(child) then collect(child, root, zone, out, area) end
      else
        collect(child, root, zone, out, area)
      end
    end
  end
end

-- The window's controls in reading order: the sidebar's, then the shown page's.
function GamepadNav:Controls()
  if not window then return {} end
  local items = {}
  collect(window.sidebar, window, 1, items, window.sidebar)
  collect(window.content, window, 2, items, window.content)
  local ordered = Pure.Order(items)
  local list = {}
  for i, item in ipairs(ordered) do list[i] = item.frame end
  return list
end

local function indexOf(list, frame)
  for i, f in ipairs(list) do
    if f == frame then return i end
  end
  return nil
end

local function place()
  if not ring then return end
  if not (focused and focused:IsShown()) then
    ring:Hide()
    return
  end
  ring:ClearAllPoints()
  ring:SetPoint("TOPLEFT", focused, "TOPLEFT", -2, 2)
  ring:SetPoint("BOTTOMRIGHT", focused, "BOTTOMRIGHT", 2, -2)
  ring:SetFrameLevel((focused:GetFrameLevel() or 1) + 5)
  ring:Show()
end

function GamepadNav:Focus(frame)
  focused = frame
  place()
end

function GamepadNav:GetFocus()
  return focused
end

-- The scroll frame a page sits in, if any (CardPage, SettingsPage): the nearest ScrollFrame above `frame`.
local function scrollerOf(frame)
  while frame and frame ~= window do
    if frame.GetObjectType and frame:GetObjectType() == "ScrollFrame" then return frame end
    frame = frame:GetParent()
  end
  return nil
end

-- The first shown scroll frame under `frame`, looking `depth` levels down.
local function findScroller(frame, depth)
  for _, child in ipairs({ frame:GetChildren() }) do
    if child:IsShown() and child.GetObjectType then
      if child:GetObjectType() == "ScrollFrame" then return child end
      if depth > 0 then
        local found = findScroller(child, depth - 1)
        if found then return found end
      end
    end
  end
  return nil
end

-- The shown page's scroll frame (a card page keeps it under its fixed header; a tabbed page one level deeper).
local function pageScroller()
  return findScroller(window.content, 4)
end

-- Scrolls the page by one step; true when it moved.
local function scrollPage(dir)
  local scroller = (focused and scrollerOf(focused)) or pageScroller()
  if not (scroller and scroller.GetVerticalScroll) then return false end
  local range = scroller:GetVerticalScrollRange() or 0
  local before = scroller:GetVerticalScroll() or 0
  local after = math_max(0, math_min(range, before + dir * GamepadNav.SCROLL_STEP))
  if after == before then return false end
  scroller:SetVerticalScroll(after)
  return true
end

function GamepadNav:Move(dir)
  local list = self:Controls()
  local nextIndex = Pure.Step(#list, indexOf(list, focused), dir)
  if nextIndex then return self:Focus(list[nextIndex]) end
  if scrollPage(dir) then
    list = self:Controls()
    nextIndex = Pure.Step(#list, indexOf(list, focused), dir)
    if nextIndex then self:Focus(list[nextIndex]) end
  end
end

local function nudge(widget, dir)
  local ok, value = Util.SafeCallKeep("gamepad:slider", widget.get)
  if not ok or type(value) ~= "number" or widget.enabled == false then return end
  local new = UI.Slider.Pure.Snap(value + dir * widget.step, widget.min, widget.max, widget.step)
  if new == value then return end
  widget.slider:SetValue(new)
  local after = select(2, Util.SafeCallKeep("gamepad:slider", widget.get))
  local changed = widget.slider:GetScript("OnValueChanged")
  if after ~= new and changed then changed(widget.slider, new) end -- a client that did not fire it
end

function GamepadNav:Press()
  if not focused then return end
  local click = focused:GetScript("OnClick")
  if click then Util.SafeCallKeep("gamepad:press", click, focused, "LeftButton", false) end
  place()
end

function GamepadNav:Page(dir)
  local ids = {}
  for _, item in ipairs(UI.Sidebar:GetItems()) do ids[#ids + 1] = item.id end
  local target = Pure.AdjacentPage(ids, UI.Sidebar:GetSelected(), dir)
  if target then
    UI.MainFrame:Open(target)
    focused = nil
    place()
  end
end

-- One controller button; true when CraftBuddy used it.
function GamepadNav:Handle(button)
  local action = Pure.Action(button)
  if not action then return false end
  if action == "up" or action == "down" then
    self:Move(action == "up" and -1 or 1)
  elseif action == "left" or action == "right" then
    local dir = action == "left" and -1 or 1
    if focused and isSlider(focused) then nudge(focused, dir) else self:Move(dir) end
  elseif action == "press" then
    self:Press()
  elseif action == "back" then
    UI.MainFrame:Close()
  else
    self:Page(action == "pagePrev" and -1 or 1)
  end
  return true
end

---------------------------------------------------------------------------
-- The window takes the buttons while it is shown and the setting is on
---------------------------------------------------------------------------

function GamepadNav:IsActive()
  return enabled
end

function GamepadNav:Refresh()
  local want = window ~= nil and window:IsShown() and ns.DB:Get("settings.gamepad") == true
    and ns.Compat.CanGamePadButtons(window)
  if want == enabled then return end
  enabled = want
  ns.Compat.EnableGamePadButtons(window, want)
  if want then
    window:SetScript("OnGamePadButtonDown", function(_, button)
      Util.SafeCallKeep("gamepad:button", GamepadNav.Handle, GamepadNav, button)
    end)
  else
    window:SetScript("OnGamePadButtonDown", nil)
    focused = nil
    place()
  end
end

-- MainFrame calls this once it has built the window.
function GamepadNav:Attach(frame)
  window = frame
  ring = CreateFrame("Frame", nil, frame)
  Widgets.Surface(ring, "control")
  Widgets.SetSurface(ring, "accent", nil, GamepadNav.FOCUS_ALPHA)
  ring:EnableMouse(false)
  ring:Hide()
  frame:HookScript("OnShow", function() GamepadNav:Refresh() end)
  frame:HookScript("OnHide", function() GamepadNav:Refresh() end)
  ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if path == "settings.gamepad" then GamepadNav:Refresh() end
  end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_PAGE_CHANGED", function()
    focused = nil
    place()
  end, OWNER)
  self:Refresh()
end
