-- Movable frames (docs/14-FEATURE-NAVIGATION.md §Nav Pill, 16 §Çubuk, 17 §Gösterim): a frame on the
-- screen that the player drags to a place CraftBuddyDB keeps, locks, and puts back. The Nav Pill, the
-- Info Bar and the buff reminder use it.
--
--   ns.UI.Movable:Attach(frame, {
--     key = "navPill",               -- CraftBuddyDB path of { point, relPoint, x, y, locked }
--     default = { point = "TOP", relPoint = "TOP", x = 0, y = -80 },  -- where ResetPlace puts it
--     mouse = "always",              -- or "editing": the mouse only while editing, clicks go
--                                    -- through to the world otherwise
--     onEditing = function(frame, editing) end,
--   })
--   frame:ApplyPlace()        frame:ResetPlace()
--   frame:IsLocked()          frame:SetLocked(locked)      -- writes key.locked through DB:Set
--   frame:IsEditing()         frame:SetEditing(editing)    -- drags even while locked, with an outline
--   frame:AddDragHandle(child)                             -- a button on the frame drags it too
--
-- Left-drag moves the frame unless it is locked and not being edited. The place is the frame's first
-- anchor relative to UIParent, rounded to whole pixels; the client's layout cache is not used
-- (SetDontSavePosition). Editing ends by itself when combat starts.
--
-- The layout mode (UI/Shell/LayoutMode.lua, P23-15) moves every place at once, also of frames not built
-- or not shown yet, so each place is declared when its file loads:
--   ns.UI.Movable:Declare("navPill", { labelKey = "SETTING_NAV_PILL", icon = "arrow", default = { … },
--     size = { 260, 36 } })                                -- the placeholder's size while the frame is not up
--   Movable:Declared()   -- { decl, … } in declaring order · Movable:Frame(key) -- the attached frame, if any
--   Movable.onDropped = fn(frame)                          -- after a drag (the layout mode's grid)
local ADDON_NAME, ns = ...

local Util, Widgets, Theme = ns.Util, ns.UI.Widgets, ns.UI.Theme
local type, pairs, ipairs, math_floor = type, pairs, ipairs, math.floor

local Movable = {}
ns.UI.Movable = Movable

local editingFrames = {} -- frame -> true while editing (combat ends it)
local combatHooked = false
local declared, declaredOrder, attached = {}, {}, {} -- key -> declaration; keys; key -> frame

function Movable:Declare(key, decl)
  decl.key = key
  if not declared[key] then declaredOrder[#declaredOrder + 1] = key end
  declared[key] = decl
end

function Movable:Declared()
  local list = {}
  for i, key in ipairs(declaredOrder) do list[i] = declared[key] end
  return list
end

function Movable:Frame(key)
  return attached[key]
end

local Methods = {}

local function savedOf(frame)
  local db = ns.DB:IsReady() and ns.DB:Get(frame.movable.key)
  return type(db) == "table" and db or nil
end

local function updateMouse(frame)
  if frame.movable.mouse == "editing" then frame:EnableMouse(frame.movable.editing == true) end
end

function Methods:IsLocked()
  local db = savedOf(self)
  return db ~= nil and db.locked == true
end

function Methods:SetLocked(locked)
  if not savedOf(self) then return end
  ns.DB:Set(self.movable.key .. ".locked", locked == true)
end

-- The saved place, or the default while nothing was saved yet (a table with only `locked`).
function Methods:ApplyPlace()
  local db = savedOf(self)
  local place = (db and db.x ~= nil and db.y ~= nil) and db or self.movable.default
  local point, relPoint, x, y = ns.UI.MainFrame.Pure.Place(place)
  self:ClearAllPoints()
  self:SetPoint(point, UIParent, relPoint, x, y)
end

-- Back to the default place; the lock stays as it is.
function Methods:ResetPlace()
  local db, default = savedOf(self), self.movable.default
  if db then
    db.point, db.relPoint, db.x, db.y = default.point, default.relPoint, default.x, default.y
  end
  self:ApplyPlace()
end

function Methods:IsEditing()
  return self.movable.editing == true
end

local function outline(frame)
  local o = frame.movable.outline
  if o then return o end
  o = CreateFrame("Frame", nil, frame)
  local pad = Theme.space[1]
  o:SetPoint("TOPLEFT", frame, "TOPLEFT", -pad, pad)
  o:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", pad, -pad)
  o:SetFrameLevel((frame:GetFrameLevel() or 0) + 10)
  Widgets.Surface(o, "card")
  Widgets.SetSurface(o, "accent", "accent", 0.12)
  frame.movable.outline = o
  return o
end

local function onCombat()
  for frame in pairs(editingFrames) do frame:SetEditing(false) end
end

function Methods:SetEditing(editing)
  editing = editing == true
  local m = self.movable
  if m.editing == editing then return end
  m.editing = editing
  editingFrames[self] = editing or nil
  if editing and not combatHooked then
    combatHooked = true
    ns.Events:On("PLAYER_REGEN_DISABLED", onCombat, "UI.Movable")
  end
  outline(self):SetShown(editing)
  updateMouse(self)
  if m.onEditing then Util.SafeCallKeep("movable:editing", m.onEditing, self, editing) end
end

local function onDragStart(self)
  if self:IsLocked() and not self:IsEditing() then return end
  self.moving = true
  self:StartMoving()
end

local function onDragStop(self)
  if not self.moving then return end
  self.moving = false
  self:StopMovingOrSizing()
  local point, _, relPoint, x, y = self:GetPoint(1)
  local db = savedOf(self)
  if not point or not db then return end
  db.point, db.relPoint = point, relPoint
  db.x, db.y = math_floor(x + 0.5), math_floor(y + 0.5)
  if Movable.onDropped then Util.SafeCallKeep("movable:dropped", Movable.onDropped, self) end
end

-- A child that takes the mouse (a button on the frame) also starts a drag of the whole frame.
function Methods:AddDragHandle(child)
  child:RegisterForDrag("LeftButton")
  child:SetScript("OnDragStart", function() Util.SafeCallKeep("movable:drag", onDragStart, self) end)
  child:SetScript("OnDragStop", function() Util.SafeCallKeep("movable:drag", onDragStop, self) end)
end

function Movable:Attach(frame, opts)
  frame.movable = { key = opts.key, default = opts.default, mouse = opts.mouse or "always", onEditing = opts.onEditing }
  Widgets.Mix(frame, Methods)
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:RegisterForDrag("LeftButton")
  if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end -- CraftBuddyDB keeps it
  frame:EnableMouse(frame.movable.mouse == "always")
  frame:SetScript("OnDragStart", function(self) Util.SafeCallKeep("movable:drag", onDragStart, self) end)
  frame:SetScript("OnDragStop", function(self) Util.SafeCallKeep("movable:drag", onDragStop, self) end)
  frame:ApplyPlace()
  if opts.key then attached[opts.key] = frame end
  return frame
end
