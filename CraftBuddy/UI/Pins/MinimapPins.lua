-- The CraftBuddy waypoint on the minimap (docs/14-FEATURE-NAVIGATION.md).
--
-- The active CraftBuddy waypoint gets one pin in an unnamed layer frame on the Minimap (button collectors
-- leave unnamed frames alone; no frame-level race with Questie, GatherMate2, HandyNotes): the waypoint
-- icon in the accent, an edge arrow while it is out of range. It is drawn for the CraftBuddy provider only
-- (Pure.DrawsWaypoint): TomTom draws its own arrow, Blizzard's user waypoint its own marker. While the
-- pin is up an OnUpdate driver runs at most 30 times a second and skips work while nothing that moves it
-- has changed. Positions come from Position's snapshot (live updates are acquired for "MinimapPins"),
-- facing is read fresh for the rotating minimap. Right-click removes the waypoint.
--
-- CraftBuddy never changes the Minimap's size, shape, scale or position; it reads them every tick. The pin
-- hides outside the open world (stale position), for another continent, with settings.pins.minimap off
-- and in safe mode.
local ADDON_NAME, ns = ...

local Compat, Util, Bus = ns.Compat, ns.Util, ns.Bus
local Theme = ns.UI.Theme
local L = ns.L
local ipairs, type, math_sqrt = ipairs, type, math.sqrt

local MinimapPins = {}
ns.UI.MinimapPins = MinimapPins

local OWNER = "MinimapPins"

-- Sizes from 04 §4.2.
MinimapPins.PIN_SIZE = 18
MinimapPins.ICON_SIZE = 12
MinimapPins.ARROW_SIZE = 14
MinimapPins.ARROW_ICON_SIZE = 10
MinimapPins.HOVER_SCALE = 1.15
MinimapPins.UPDATE_INTERVAL = 1 / 30
local DISC_ALPHA = 0.9
local EDGE_ICON_OFFSET = 12 -- the edge arrow's icon sits this far toward the minimap's center

-- V44 (docs/01-TARGET-CLIENT.md): does the Blizzard user waypoint show on the minimap without
-- super-tracking? Until it is checked in game, only the CraftBuddy provider gets CraftBuddy's waypoint
-- pin. If V44 says it does not show, set this to true: the Blizzard provider gets the pin too
-- (one marker either way, never two).
MinimapPins.DRAW_FOR_BLIZZARD_WAYPOINT = false

---------------------------------------------------------------------------
-- Pure placement (no WoW API; tests/minimappins_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
MinimapPins.Pure = Pure

-- Where each pin goes: { visible, x, y, onEdge, rotation } in pixels from the minimap's center.
--   pins = { { spawn } }
--   ctx  = { pos = Position snapshot, radius = yards, halfWidth = px, shape, rotate, facing,
--            edgeArrows = bool, world = function(spawn) -> continentID, wx, wy }
function Pure.Place(pins, ctx)
  local Geo = ns.Services.Geo.Pure
  local pos = ctx.pos
  local ready = pos and pos.live and pos.wx and ctx.radius and ctx.halfWidth and ctx.halfWidth > 0
  local places = {}
  for i, pin in ipairs(pins) do
    local place = { visible = false }
    if ready then
      local c, wx, wy = ctx.world(pin.spawn)
      if c ~= nil and c == pos.continentID then
        local x, y = Geo.MinimapOffset(pos.wx, pos.wy, wx, wy, ctx.radius, ctx.halfWidth, ctx.rotate, ctx.facing)
        local cx, cy, onEdge = Geo.ClampToEdge(x, y, ctx.halfWidth, ctx.shape)
        if not onEdge or ctx.edgeArrows then
          place.visible, place.x, place.y, place.onEdge = true, cx, cy, onEdge
          if onEdge then place.rotation = Geo.EdgeRotation(cx, cy) end
        end
      end
    end
    places[i] = place
  end
  return places
end

-- Whether CraftBuddy draws its own pin for the active waypoint of this provider: always for
-- "CraftBuddy", for "Blizzard" only when its marker does not show on the minimap (forBlizzard, V44),
-- never for "TomTom" (TomTom draws its own) or chat.
function Pure.DrawsWaypoint(provider, forBlizzard)
  return provider == "CraftBuddy" or (provider == "Blizzard" and forBlizzard == true)
end

---------------------------------------------------------------------------
-- Tooltip (04 §6)
---------------------------------------------------------------------------

-- Lines for the waypoint pin (w: Waypoints:GetActive()): title, what it is, place, distance, hint.
function MinimapPins.WaypointTooltipLines(w)
  local Display = ns.Services.Display
  local lines = {
    { w.title or "?", "text.primary" }, { L.PIN_WAYPOINT, "accent" }, { Display.Place(w), "text.secondary" },
  }
  local pos = ns.Services.Position:Get()
  if pos and pos.wx and w.c ~= nil and w.c == pos.continentID then
    local Geo = ns.Services.Geo.Pure
    lines[#lines + 1] = { L:F("PIN_DISTANCE", {
      distance = Display.Distance(Geo.Distance(pos.wx, pos.wy, w.wx, w.wy)),
      direction = Display.Direction(Geo.Bearing(pos.wx, pos.wy, w.wx, w.wy)),
    }), "text.primary" }
  end
  lines[#lines + 1] = { L.PIN_WAYPOINT_HINT, "text.muted" }
  return lines
end

---------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------

local layer
local waypoint, waypointFrame -- the waypoint drawn on the minimap (or nil), and its one frame
local last = {} -- inputs of the last placement
local sinceUpdate = 0

local function setSize(f, scale)
  local s = MinimapPins.PIN_SIZE * scale
  f:SetSize(s, s)
  if not f.onEdge then f.icon:SetSize(MinimapPins.ICON_SIZE * scale, MinimapPins.ICON_SIZE * scale) end
end

local function setEdge(f, onEdge, rotation, x, y)
  f.onEdge = onEdge
  f.disc:SetShown(not onEdge)
  f.ring:SetShown(not onEdge)
  f.arrow:SetShown(onEdge)
  f.icon:ClearAllPoints()
  if onEdge then
    f.arrow:SetRotation(rotation)
    local d = math_sqrt(x * x + y * y)
    local ux, uy = 0, 0
    if d > 0 then ux, uy = -x / d, -y / d end
    f.icon:SetSize(MinimapPins.ARROW_ICON_SIZE, MinimapPins.ARROW_ICON_SIZE)
    f.icon:SetPoint("CENTER", f, "CENTER", ux * EDGE_ICON_OFFSET, uy * EDGE_ICON_OFFSET)
  else
    f.icon:SetSize(MinimapPins.ICON_SIZE, MinimapPins.ICON_SIZE)
    f.icon:SetPoint("CENTER", f, "CENTER", 0, 0)
  end
end

local function onEnter(self)
  if not self.waypoint then return end
  setSize(self, MinimapPins.HOVER_SCALE)
  ns.UI.Tooltip:Show(self, "ANCHOR_RIGHT", MinimapPins.WaypointTooltipLines(self.waypoint))
end

local function onLeave(self)
  setSize(self, 1)
  ns.UI.Tooltip:Hide()
end

local function onClick(self)
  if self.waypoint then ns.Services.Waypoints:Clear() end
end

-- The pin in the waypoint's colors: accent ring, icon and edge arrow; right-click removes it.
local function createPin()
  local f = CreateFrame("Button", nil, layer)
  f.disc = f:CreateTexture(nil, "BACKGROUND")
  f.disc:SetAllPoints()
  f.disc:SetTexture(Theme.texture("pin"))
  local r, g, b = Theme.color("bg.raised")
  f.disc:SetVertexColor(r, g, b, DISC_ALPHA)
  f.ring = f:CreateTexture(nil, "BORDER")
  f.ring:SetAllPoints()
  f.ring:SetTexture(Theme.texture("pin-ring"))
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetTexture(Theme.texture("waypoint"))
  f.arrow = f:CreateTexture(nil, "ARTWORK")
  f.arrow:SetSize(MinimapPins.ARROW_SIZE, MinimapPins.ARROW_SIZE)
  f.arrow:SetPoint("CENTER")
  f.arrow:SetTexture(Theme.texture("edge-arrow"))
  r, g, b = Theme.color("accent")
  f.icon:SetVertexColor(r, g, b, 1)
  f.ring:SetVertexColor(r, g, b, 1)
  f.arrow:SetVertexColor(r, g, b, 1)
  setEdge(f, false)
  setSize(f, 1)
  f:SetFrameLevel(layer:GetFrameLevel() + 1)
  f:RegisterForClicks("RightButtonUp")
  f:SetScript("OnEnter", function(self) Util.SafeCallAs("minimappins:enter", onEnter, self) end)
  f:SetScript("OnLeave", function(self) Util.SafeCallAs("minimappins:leave", onLeave, self) end)
  f:SetScript("OnClick", function(self) Util.SafeCallAs("minimappins:click", onClick, self) end)
  f:Hide()
  return f
end

local function waypointWorld(w)
  return w.c, w.wx, w.wy
end

local function show(f, place)
  if place and place.visible then
    f:ClearAllPoints()
    f:SetPoint("CENTER", layer, "CENTER", place.x, place.y)
    setEdge(f, place.onEdge, place.rotation, place.x, place.y)
    f:Show()
  else
    f:Hide()
  end
end

-- Places the pin; skipped while nothing that moves it changed (force: always).
local function update(force)
  if not waypoint then return end
  local pos = ns.Services.Position:Get()
  local radius = Compat.GetMinimapRadius()
  local halfWidth = (Minimap:GetWidth() or 0) / 2
  local shape = Compat.GetMinimapShape()
  local rotate = Compat.GetCVar("rotateMinimap") == "1"
  local facing = rotate and Compat.GetPlayerFacing() or nil
  if not force and pos == last.pos and radius == last.radius and halfWidth == last.halfWidth
    and shape == last.shape and rotate == last.rotate and facing == last.facing then
    return
  end
  last.pos, last.radius, last.halfWidth, last.shape, last.rotate, last.facing =
    pos, radius, halfWidth, shape, rotate, facing
  local ctx = {
    pos = pos, radius = radius, halfWidth = halfWidth, shape = shape, rotate = rotate, facing = facing,
    edgeArrows = true, world = waypointWorld, -- the target is always shown, at least as an arrow
  }
  last.waypointPlace = Pure.Place({ { spawn = waypoint } }, ctx)[1]
  show(waypointFrame, last.waypointPlace)
end

local function onUpdate(_, elapsed)
  sinceUpdate = sinceUpdate + elapsed
  if sinceUpdate < MinimapPins.UPDATE_INTERVAL then return end
  sinceUpdate = 0
  Util.SafeCallAs("minimappins:update", update)
end

local function createLayer()
  layer = CreateFrame("Frame", nil, Minimap)
  layer:SetAllPoints(Minimap)
  layer:SetFrameLevel(Minimap:GetFrameLevel() + 5)
end

-- The pin is on: setting, safe mode and a Minimap to draw on.
function MinimapPins:IsEnabled()
  return Minimap ~= nil and ns.DB:IsReady() and not ns.Integrations:IsSafeMode()
    and ns.DB:Get("settings.pins.minimap") ~= false
end

-- The active waypoint when CraftBuddy draws it (pin on, a provider that needs it, a world position).
local function drawnWaypoint(enabled)
  local w = enabled and ns.Services.Waypoints:GetActive() or nil
  if w and w.c ~= nil and Pure.DrawsWaypoint(w.provider, MinimapPins.DRAW_FOR_BLIZZARD_WAYPOINT) then return w end
  return nil
end

local function bindWaypoint(w)
  waypoint = w
  if w and not waypointFrame then waypointFrame = createPin() end
  if not waypointFrame or waypointFrame.waypoint == w then return end
  if ns.UI.Tooltip:IsOwnedBy(waypointFrame) then ns.UI.Tooltip:Hide() end
  waypointFrame.waypoint = w
  if not w then waypointFrame:Hide() end
end

-- The driver and live positions run while there is a waypoint to place.
local function setRunning()
  if waypoint then
    ns.Services.Position:Acquire(OWNER)
    layer:SetScript("OnUpdate", onUpdate)
    update(true)
  else
    if layer then layer:SetScript("OnUpdate", nil) end
    ns.Services.Position:Release(OWNER)
    last = {}
  end
end

-- Rebinds the waypoint pin: CRAFTBUDDY_WAYPOINT_CHANGED, safe mode, settings.pins.
function MinimapPins:Refresh()
  local w = drawnWaypoint(self:IsEnabled())
  if w and not layer then createLayer() end
  bindWaypoint(w)
  setRunning()
end

-- The waypoint pin's frame while it has a waypoint (tests).
function MinimapPins:GetWaypointFrame()
  return waypoint and waypointFrame or nil
end

-- Where the pin went last (tests): { visible, x, y, onEdge, rotation } or nil.
function MinimapPins:GetPlace()
  return last.waypointPlace
end

-- Starts at PLAYER_LOGIN (Bootstrap).
function MinimapPins:Init()
  local function refresh() Util.SafeCallAs("minimappins:refresh", self.Refresh, self) end
  Bus:Listen("CRAFTBUDDY_WAYPOINT_CHANGED", refresh, OWNER)
  Bus:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", refresh, OWNER)
  Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if type(path) == "string" and path:find("^settings%.pins") then refresh() end
  end, OWNER)
  refresh()
end
