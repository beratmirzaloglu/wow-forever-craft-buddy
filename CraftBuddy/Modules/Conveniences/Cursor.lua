-- Mouse circle (docs/13-FEATURE-CONVENIENCES.md §Fare halkası, user request 2026-11-13): a ring around the mouse
-- pointer, so it is found at a glance on a busy screen. Off by default (ADR-044).
--
--        ╭───╮
--       │  ↖  │   the ring's middle on the pointer's tip; size, color (accent, the class's, white) and opacity are
--        ╰───╯   the player's; "only in combat" shows it while fighting only
--
-- The ring is CraftBuddy's own frame in the TOOLTIP strata and takes no mouse. It follows the pointer in OnUpdate,
-- which runs only while the ring is shown; while the player turns the camera with the mouse (the pointer is hidden
-- then) it is clear. Switched off: no frame is made, nothing listens (ADR-072).
local ADDON_NAME, ns = ...

local Theme, Widgets, Compat, Util = ns.UI.Theme, ns.UI.Widgets, ns.Compat, ns.Util

local Conveniences = ns.Modules.Conveniences

local Cursor = {}
Conveniences.Cursor = Cursor

Cursor.MIN, Cursor.MAX = 24, 96 -- the ring's size in pixels
Cursor.COLORS = { "accent", "class", "white" }
local OWNER = "Conveniences.Cursor"

local frame
local running = false

local function M() return Conveniences.Module end

-- Whether the ring shows (pure): switched on, and fighting when it shows only in combat.
function Cursor.Shown(s, inCombat)
  if type(s) ~= "table" or s.enabled ~= true then return false end
  if s.combat == true and not inCombat then return false end
  return true
end

-- The ring's color (pure): r, g, b, a. classColor: r, g, b of the player's class, or nil.
function Cursor.Color(mode, opacity, classR, classG, classB)
  local a = math.max(0.1, math.min(1, (tonumber(opacity) or 80) / 100))
  if mode == "white" then return 1, 1, 1, a end
  if mode == "class" and classR then return classR, classG, classB, a end
  local r, g, b = Theme.color("accent")
  return r, g, b, a
end

function Cursor.Size(size)
  return math.max(Cursor.MIN, math.min(Cursor.MAX, math.floor(tonumber(size) or 48)))
end

local function follow(self)
  if Compat.IsMouselooking() then
    self.ring:SetAlpha(0)
    return
  end
  self.ring:SetAlpha(1)
  local x, y = Compat.GetCursorPosition()
  if not x then return end
  self:ClearAllPoints()
  self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
end

local function build()
  frame = CreateFrame("Frame", nil, UIParent)
  frame:SetFrameStrata("TOOLTIP")
  frame:EnableMouse(false)
  frame.ring = frame:CreateTexture(nil, "OVERLAY")
  frame.ring:SetTexture(Theme.texture("cursor-ring"))
  frame.ring:SetAllPoints(frame)
  frame:Hide()
  frame:SetScript("OnUpdate", function(self) Util.SafeCallAs("conveniences:cursor", follow, self) end)
end

local function settings() return M():Settings().cursor end

-- Size, color and whether it shows now.
function Cursor:Paint()
  if not frame then return end
  local s = settings()
  local size = Cursor.Size(s.size)
  frame:SetSize(size, size)
  frame.ring:SetVertexColor(Cursor.Color(s.color, s.opacity, Compat.GetClassColor(ns.Services.Player:GetClass())))
  local show = running and Cursor.Shown(s, Compat.InCombat() or self.fighting == true)
  if show then follow(frame) end
  frame:SetShown(show)
end

-- Follows the settings and safe mode.
function Cursor:Refresh()
  local m = M()
  local want = m and m:IsEnabled() and not ns.Integrations:IsSafeMode() and settings().enabled == true
  if want then
    if not frame then build() end
    if not running then
      running = true
      ns.Events:On("PLAYER_REGEN_DISABLED", function() Cursor.fighting = true; Cursor:Paint() end, OWNER)
      ns.Events:On("PLAYER_REGEN_ENABLED", function() Cursor.fighting = false; Cursor:Paint() end, OWNER)
    end
  else
    self:Stop()
  end
  self:Paint()
end

function Cursor:Stop()
  if running then ns.Events:OffAll(OWNER) end
  running, Cursor.fighting = false, false
  if frame then frame:Hide() end
end

-- Tests: the ring's frame (nil until first switched on).
function Cursor:GetFrame() return frame end
