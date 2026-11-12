-- Layout mode (25 §8, B6, P23-15): every place CraftBuddy puts something on the screen (UI.Movable:Declare),
-- moved at once. A frame that is up is edited where it is (Movable:SetEditing: an outline, drags even
-- when locked); one that is not shows as a named placeholder with a dashed accent rim. A bar at the
-- bottom: the title, a hint, Grid (a 32 px grid from the screen's centre; a drop snaps to it), Reset all
-- and Done. Right-click on a placeholder puts it back. ESC, Done and combat end it; it does not start
-- in combat. Nothing of the game's Edit Mode is touched.
--
--   ns.UI.LayoutMode:Start()   :Stop()   :Toggle()   :IsActive()
--   /craftbuddy move · the Screen hub's button · the minimap button's menu
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local UI = ns.UI
local ipairs, type, math_floor = ipairs, type, math.floor

local LayoutMode = {}
UI.LayoutMode = LayoutMode

LayoutMode.GRID = 32
LayoutMode.BAR_NAME = "CraftBuddyLayoutBar"
local OWNER = "UI.LayoutMode"

local active = false
local bar, grid
local placeholders = {} -- key -> frame
local editing = {} -- frames this mode put in editing

-- The toast's place (Toast.lua loads before Movable).
UI.Movable:Declare("settings.toastPlace", { labelKey = "LAYOUT_TOAST", icon = "bell", default = UI.Toast.DEFAULT_PLACE,
  size = { Theme.size.toastWidth, 80 } })

---------------------------------------------------------------------------
-- Pure (tests)
---------------------------------------------------------------------------

local Pure = {}
LayoutMode.Pure = Pure

-- An offset on the grid.
function Pure.Snap(v, step)
  step = step or LayoutMode.GRID
  return math_floor(v / step + 0.5) * step
end

---------------------------------------------------------------------------
-- Places
---------------------------------------------------------------------------

local function gridOn()
  return ns.DB:Get("settings.layoutGrid") == true
end

-- Writes a place for a key, keeping its lock.
local function writePlace(key, point, relPoint, x, y)
  local db = ns.DB:Get(key)
  if type(db) ~= "table" then
    ns.DB:Set(key, { point = point, relPoint = relPoint, x = x, y = y, locked = false })
    return
  end
  db.point, db.relPoint, db.x, db.y = point, relPoint, x, y
end

-- After a drop with the grid on: the frame's centre on the grid, anchored to the screen's centre.
local function snap(frame, key)
  if not gridOn() then return end
  local cx, cy = frame:GetCenter()
  local ux, uy = UIParent:GetCenter()
  if not (cx and ux) then return end
  local x, y = Pure.Snap(cx - ux), Pure.Snap(cy - uy)
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", x, y)
  writePlace(key, "CENTER", "CENTER", x, y)
end

local function placeOf(decl)
  local db = ns.DB:Get(decl.key)
  if type(db) == "table" and db.x ~= nil and db.y ~= nil then return db end
  return decl.default
end

local function reset(decl)
  local d = decl.default
  writePlace(decl.key, d.point, d.relPoint, d.x, d.y)
  local frame = UI.Movable:Frame(decl.key)
  if frame and frame.ApplyPlace then frame:ApplyPlace() end
  local ph = placeholders[decl.key]
  if ph then
    local point, relPoint, x, y = UI.MainFrame.Pure.Place(d)
    ph:ClearAllPoints()
    ph:SetPoint(point, UIParent, relPoint, x, y)
  end
end

---------------------------------------------------------------------------
-- Placeholders
---------------------------------------------------------------------------

local function onPlaceholderDrop(ph)
  ph:StopMovingOrSizing()
  local point, _, relPoint, x, y = ph:GetPoint(1)
  if point then writePlace(ph.decl.key, point, relPoint, math_floor(x + 0.5), math_floor(y + 0.5)) end
  snap(ph, ph.decl.key)
  local frame = UI.Movable:Frame(ph.decl.key)
  if frame and frame.ApplyPlace then frame:ApplyPlace() end
end

local function placeholder(decl)
  local ph = placeholders[decl.key]
  if not ph then
    ph = CreateFrame("Button", nil, UIParent)
    ph:SetFrameStrata("HIGH")
    ph:SetMovable(true)
    ph:SetClampedToScreen(true)
    ph:EnableMouse(true)
    ph:RegisterForDrag("LeftButton")
    ph:RegisterForClicks("RightButtonUp")
    Widgets.Surface(ph, "control")
    Widgets.SetSurface(ph, "accent.soft", "accent")
    ph.glyph = ph:CreateTexture(nil, "ARTWORK")
    ph.glyph:SetSize(Theme.icon.inline - 4, Theme.icon.inline - 4)
    Widgets.Paint(ph.glyph, "accent")
    ph.label = ph:CreateFontString(nil, "OVERLAY")
    ph.label:SetFontObject(Theme.font("strong"))
    Widgets.TextColor(ph.label, "text.primary")
    ph.label:SetPoint("CENTER", ph, "CENTER", (Theme.icon.inline) / 2, 0)
    ph.glyph:SetPoint("RIGHT", ph.label, "LEFT", -Theme.space[1], 0)
    ph:SetScript("OnDragStart", function(self) self:StartMoving() end)
    ph:SetScript("OnDragStop", function(self) Util.SafeCallKeep("layout:drop", onPlaceholderDrop, self) end)
    ph:SetScript("OnClick", function(self) reset(self.decl) end)
    UI.Tooltip:Attach(ph, function() return { { L[decl.labelKey], "text.primary" }, { L.LAYOUT_PLACEHOLDER_TIP, "text.muted" } } end)
    placeholders[decl.key] = ph
  end
  ph.decl = decl
  ph.glyph:SetTexture(Theme.texture(decl.icon or "move"))
  UI.Text.Set(ph.label, decl.labelKey)
  local size = decl.size or { 200, 40 }
  ph:SetSize(size[1], size[2])
  local point, relPoint, x, y = UI.MainFrame.Pure.Place(placeOf(decl))
  ph:ClearAllPoints()
  ph:SetPoint(point, UIParent, relPoint, x, y)
  ph:Show()
  return ph
end

---------------------------------------------------------------------------
-- The bar and the grid
---------------------------------------------------------------------------

local function drawGrid()
  if grid then return grid end
  grid = CreateFrame("Frame", nil, UIParent)
  grid:SetAllPoints(UIParent)
  grid:SetFrameStrata("BACKGROUND")
  grid.lines = {}
  local w, h = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
  local step = LayoutMode.GRID
  local function line(vertical, offset)
    local t = grid:CreateTexture(nil, "BACKGROUND")
    t:SetColorTexture(1, 1, 1, 1)
    Widgets.Paint(t, "border.subtle")
    if vertical then
      t:SetWidth(1)
      t:SetPoint("TOP", grid, "TOP", offset, 0)
      t:SetPoint("BOTTOM", grid, "BOTTOM", offset, 0)
    else
      t:SetHeight(1)
      t:SetPoint("LEFT", grid, "LEFT", 0, offset)
      t:SetPoint("RIGHT", grid, "RIGHT", 0, offset)
    end
    grid.lines[#grid.lines + 1] = t
  end
  for k = 0, math_floor(w / 2 / step) do
    line(true, k * step)
    if k > 0 then line(true, -k * step) end
  end
  for k = 0, math_floor(h / 2 / step) do
    line(false, k * step)
    if k > 0 then line(false, -k * step) end
  end
  return grid
end

local function refreshGrid()
  if active and gridOn() then
    drawGrid():Show()
  elseif grid then
    grid:Hide()
  end
end

local function buildBar()
  bar = UI.Panel:Create(UIParent, { variant = "window", name = LayoutMode.BAR_NAME })
  bar:Hide()
  bar:SetFrameStrata("DIALOG")
  bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, Theme.space[6] * 4)
  bar:SetHeight(Theme.size.control + 2 * Theme.space[2])
  bar:EnableMouse(true)
  local pad = Theme.space[3]
  bar.glyph = bar:CreateTexture(nil, "ARTWORK")
  bar.glyph:SetTexture(Theme.texture("move"))
  bar.glyph:SetSize(Theme.icon.inline, Theme.icon.inline)
  bar.glyph:SetPoint("LEFT", bar, "LEFT", pad, 0)
  Widgets.Paint(bar.glyph, "accent")
  bar.title = bar:CreateFontString(nil, "OVERLAY")
  bar.title:SetFontObject(Theme.font("strong"))
  Widgets.TextColor(bar.title, "text.primary")
  bar.title:SetPoint("LEFT", bar.glyph, "RIGHT", Theme.space[2], 0)
  UI.Text.Set(bar.title, "LAYOUT_MODE")
  bar.hint = bar:CreateFontString(nil, "OVERLAY")
  bar.hint:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(bar.hint, "text.muted")
  bar.hint:SetPoint("LEFT", bar.title, "RIGHT", Theme.space[3], 0)
  UI.Text.Set(bar.hint, "LAYOUT_HINT")
  bar.done = UI.Button:Create(bar, { variant = "primary", textKey = "LAYOUT_DONE", onClick = function() LayoutMode:Stop() end })
  bar.done:SetPoint("RIGHT", bar, "RIGHT", -Theme.space[2], 0)
  bar.reset = UI.Button:Create(bar, { variant = "secondary", textKey = "LAYOUT_RESET_ALL", onClick = function() LayoutMode:ResetAll() end })
  bar.reset:SetPoint("RIGHT", bar.done, "LEFT", -Theme.space[2], 0)
  bar.grid = UI.Toggle:Create(bar, { labelKey = "LAYOUT_GRID", get = gridOn,
    set = function(on) ns.DB:Set("settings.layoutGrid", on == true) refreshGrid() end })
  bar.grid:SetPoint("RIGHT", bar.reset, "LEFT", -Theme.space[3], 0)
  bar.Relayout = function()
    local w = pad + Theme.icon.inline + Theme.space[2] + Widgets.TextWidth(bar.title) + Theme.space[3] + Widgets.TextWidth(bar.hint)
      + Theme.space[6] + (bar.grid.fitWidth or bar.grid:GetWidth() or 0) + Theme.space[3]
      + (bar.reset.fitWidth or 0) + Theme.space[2] + (bar.done.fitWidth or 0) + Theme.space[2]
    bar:SetWidth(w)
  end
  Widgets.FollowLanguage(bar)
  bar:SetScript("OnHide", function() if active then LayoutMode:Stop() end end) -- ESC (UISpecialFrames)
  if type(UISpecialFrames) == "table" then UISpecialFrames[#UISpecialFrames + 1] = LayoutMode.BAR_NAME end
end

---------------------------------------------------------------------------
-- On and off
---------------------------------------------------------------------------

function LayoutMode:Start()
  if active then return true end
  if InCombatLockdown() then
    Util.Print(L.LAYOUT_IN_COMBAT)
    return false
  end
  active = true
  if not bar then buildBar() end
  for _, decl in ipairs(UI.Movable:Declared()) do
    local frame = UI.Movable:Frame(decl.key)
    if frame and frame:IsShown() and frame.SetEditing then
      frame:SetEditing(true)
      editing[#editing + 1] = frame
    else
      placeholder(decl)
    end
  end
  UI.Movable.onDropped = function(frame)
    if active and frame.movable then snap(frame, frame.movable.key) end
  end
  bar:Show()
  bar:Raise()
  bar:Relayout()
  refreshGrid()
  ns.Events:On("PLAYER_REGEN_DISABLED", function() LayoutMode:Stop() end, OWNER)
  return true
end

function LayoutMode:Stop()
  if not active then return end
  active = false
  ns.Events:OffAll(OWNER)
  UI.Movable.onDropped = nil
  for _, frame in ipairs(editing) do frame:SetEditing(false) end
  editing = {}
  for _, ph in pairs(placeholders) do ph:Hide() end
  if grid then grid:Hide() end
  if bar and bar:IsShown() then bar:Hide() end
end

function LayoutMode:Toggle()
  if active then
    self:Stop()
    return false
  end
  return self:Start()
end

function LayoutMode:IsActive()
  return active
end

function LayoutMode:ResetAll()
  for _, decl in ipairs(UI.Movable:Declared()) do reset(decl) end
end

-- The placeholder of a place (tests).
function LayoutMode:GetPlaceholder(key)
  return placeholders[key]
end

function LayoutMode:GetBar()
  return bar
end

ns.Slash:Register("move", function() LayoutMode:Toggle() end, "HELP_MOVE")
