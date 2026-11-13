-- The route's flight on the flight map (docs/22-FEATURE-ROUTES.md §Uçuş haritasında hedef, user request 2026-11-13):
-- when the route's next step is a flight and the flight map opens, where to fly glows on it: a breathing gold glow
-- and a ring over that flight point. "Fly to Menethil Harbor" lights Menethil Harbor up.
--
-- Blizzard's flight map is never touched: the glow is a frame of CraftBuddy's own, on top of the map's strata, only
-- anchored to the point's pin or button (Compat.GetTaxiNodeRegion, read only), and the mouse goes through it. It
-- hears the flight map only while a route has a flight to come (CRAFTBUDDY_ROUTE_CHANGED); with no route it hears
-- nothing. Placed a moment after TAXIMAP_OPENED, when the client has laid its points out.
local ADDON_NAME, ns = ...

local Theme, Compat, Util, Widgets = ns.UI.Theme, ns.Compat, ns.Util, ns.UI.Widgets
local ipairs, type = ipairs, type

local TaxiHighlight = {}
ns.UI.TaxiHighlight = TaxiHighlight

TaxiHighlight.GLOW = 64
TaxiHighlight.RING = 30
TaxiHighlight.TRIES = { 0, 0.2, 0.6 } -- seconds after the map opens: the client lays its points out on show
TaxiHighlight.WINDOWS = { "FlightMapFrame", "TaxiFrame" }
local OWNER, MAP_OWNER = "UI.TaxiHighlight", "UI.TaxiHighlight.map"

---------------------------------------------------------------------------
-- Pure (tests/taxihighlight_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
TaxiHighlight.Pure = Pure

-- The flight point (a route place: kind "flight", id = TaxiNodes ID) the route flies to next, or nil: the flight
-- now, or the one right after the walk to its flight master.
function Pure.Target(route)
  if not (route and route.legs) then return nil end
  for i = 1, 2 do
    local leg = route.legs[i]
    if not leg then return nil end
    if leg.kind == "fly" then return leg.to and leg.to.kind == "flight" and leg.to or nil end
    if leg.kind ~= "walk" then return nil end
  end
  return nil
end

---------------------------------------------------------------------------
-- The glow
---------------------------------------------------------------------------

local frame, listening = nil, false
local placed -- the region the glow sits on

local function build()
  frame = CreateFrame("Frame", nil, UIParent)
  frame:SetSize(TaxiHighlight.GLOW, TaxiHighlight.GLOW)
  frame:EnableMouse(false)
  frame.glow = frame:CreateTexture(nil, "ARTWORK")
  frame.glow:SetTexture(Theme.texture("glow"))
  frame.glow:SetAllPoints(frame)
  frame.glow:SetBlendMode("ADD")
  Widgets.Paint(frame.glow, "accent")
  frame.ring = frame:CreateTexture(nil, "OVERLAY")
  frame.ring:SetTexture(Theme.texture("pin-ring"))
  frame.ring:SetSize(TaxiHighlight.RING, TaxiHighlight.RING)
  frame.ring:SetPoint("CENTER", frame, "CENTER", 0, 0)
  Widgets.Paint(frame.ring, "accent")
  local group = frame.glow.CreateAnimationGroup and frame.glow:CreateAnimationGroup()
  if group then
    local a = group:CreateAnimation("Alpha")
    a:SetFromAlpha(0.35)
    a:SetToAlpha(1)
    a:SetDuration(Theme.motion.beaconPulse / 2)
    a:SetSmoothing("IN_OUT")
    group:SetLooping("BOUNCE")
    frame.pulse = group
  end
  frame:Hide()
end

local function hide()
  placed = nil
  if not frame then return end
  if frame.pulse then frame.pulse:Stop() end
  frame:Hide()
end

-- Puts the glow on the route's next flight on the open map; false when the map does not show that point yet.
function TaxiHighlight:Place()
  local target = Pure.Target(ns.Services.Routes:Get())
  if not target then hide() return false end
  local _, nodes = Compat.GetTaxiMap()
  local slot
  for _, node in ipairs(nodes or {}) do
    if node.id == target.id then slot = node.slot end
  end
  local region = Compat.GetTaxiNodeRegion(target.id, slot)
  if not region then hide() return false end
  if not frame then build() end
  local window = Compat.GetUIFrame(TaxiHighlight.WINDOWS)
  frame:SetFrameStrata(window and window:GetFrameStrata() or "HIGH")
  frame:SetFrameLevel(((window and window:GetFrameLevel()) or (region.GetFrameLevel and region:GetFrameLevel()) or 1) + 50)
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", region, "CENTER", 0, 0)
  frame:Show()
  if frame.pulse and Theme.motion.enabled then frame.pulse:Play() end
  placed = region
  return true
end

local function opened()
  for _, delay in ipairs(TaxiHighlight.TRIES) do
    C_Timer.After(delay, function()
      if listening and not placed then Util.SafeCallAs("taxihighlight", TaxiHighlight.Place, TaxiHighlight) end
    end)
  end
end

-- Hears the flight map only while the route has a flight to come.
function TaxiHighlight:Refresh()
  local want = Pure.Target(ns.Services.Routes:Get()) ~= nil
  if want and not listening then
    listening = true
    ns.Events:On("TAXIMAP_OPENED", function() Util.SafeCallAs("taxihighlight", opened) end, MAP_OWNER)
    ns.Events:On("TAXIMAP_CLOSED", hide, MAP_OWNER)
  elseif not want and listening then
    listening = false
    ns.Events:OffAll(MAP_OWNER)
    hide()
  elseif want and placed then
    Util.SafeCallAs("taxihighlight", self.Place, self) -- the route changed while the map is open
  end
end

-- Starts at PLAYER_LOGIN (Bootstrap).
function TaxiHighlight:Init()
  ns.Bus:Listen("CRAFTBUDDY_ROUTE_CHANGED", function() Util.SafeCallAs("taxihighlight", self.Refresh, self) end, OWNER)
  self:Refresh()
end

-- Tests: the glow's frame (nil before it was first needed), the region it sits on, whether it hears the map.
function TaxiHighlight:GetState()
  return { shown = frame ~= nil and frame:IsShown(), on = placed, listening = listening }
end
