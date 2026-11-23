-- The route's flight on the flight map (docs/22-FEATURE-ROUTES.md §Uçuş haritasında hedef, user request 2026-11-13):
-- when the route's next step is a flight and the flight map opens, where to fly glows on it: a breathing gold glow
-- and a ring over that flight point. "Fly to Menethil Harbor" lights Menethil Harbor up.
--
-- Blizzard's flight map is never touched: the glow is a frame of CraftBuddy's own, on top of the map's strata, only
-- anchored to the point's pin or button (Compat.GetTaxiNodeRegion, read only), and the mouse goes through it. It
-- hears the flight map only while a route has a flight to come (CRAFTBUDDY_ROUTE_CHANGED); with no route it hears
-- nothing. Placed a moment after TAXIMAP_OPENED, when the client has laid its points out.
--
-- Another addon's flight map (OpenMap Flightmap, user report 2026-11-19: with it nothing glowed): its pins are found
-- by the node they carry (Compat.GetTaxiNodeRegion → FindTaxiPin). When no pin on the screen shows the point at all,
-- a small card at the bottom right of the flight map says where to fly and its button flies there (TakeTaxiNode, the
-- same call the map's own click makes). The map is the game's (FlightMapFrame, TaxiFrame) or the window holding
-- another point's pin (another addon's map); without one the card sits low in the middle of the screen. (It was at
-- the top of the screen, over the route's pill and card: user report, 1.3.0.)
--
--   ┌──────────────────────────────────────────┐
--   │ Flight: Menethil Harbor           [ Fly ] │
--   └──────────────────────────────────────────┘
local ADDON_NAME, ns = ...

local Theme, Compat, Util, Widgets = ns.UI.Theme, ns.Compat, ns.Util, ns.UI.Widgets
local ipairs, type = ipairs, type

local TaxiHighlight = {}
ns.UI.TaxiHighlight = TaxiHighlight

TaxiHighlight.GLOW = 64
TaxiHighlight.RING = 30
TaxiHighlight.TRIES = { 0, 0.2, 0.6, 1.2, 2.5 } -- seconds after the map opens: the client lays its points out on show
TaxiHighlight.STRATA = "FULLSCREEN" -- over the flight map and its pins, whatever their levels (user report 2026-11-13)
TaxiHighlight.CARD_AFTER = 0.6 -- seconds after the map opens with no pin found before the card shows
TaxiHighlight.CARD_BOTTOM = 220 -- with no flight map found: the card's distance from the bottom of the screen
TaxiHighlight.MAP_FRAMES = { "FlightMapFrame", "TaxiFrame" } -- the game's flight maps, in the order they are asked
TaxiHighlight.MAP_TRIES = 3 -- other points whose pin may tell another addon's map window
TaxiHighlight.CHECK = 0.5 -- seconds between looks, while the map is open, that the glow's pin still shows the point
TaxiHighlight.SEARCH_EVERY = 4 -- with no pin found, every 4th look searches again (a walk over the frames)
local OWNER, MAP_OWNER = "UI.TaxiHighlight", "UI.TaxiHighlight.map"

---------------------------------------------------------------------------
-- Pure (tests/taxihighlight_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
TaxiHighlight.Pure = Pure

-- The flight point (a route place: kind "flight", id = TaxiNodes ID) the route flies to next, or nil: the flight
-- now, or the one after the walks before it (to its flight master, a flight path to learn on the way).
function Pure.Target(route)
  if not (route and route.legs) then return nil end
  for _, leg in ipairs(route.legs) do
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
local card -- the "fly there" card, when no pin shows the point
local cardSlot -- the slot its button flies to
local placedFor -- { id, slot } of the point the glow sits on
local checker -- while the map is open: the glow's pin still shows the point; with none, a search now and then
local mapOpen, looks = false, 0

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

local function hideCard()
  cardSlot = nil
  if card then card:Hide() end
end

local function stopCheck()
  if checker then
    checker:Cancel()
    checker = nil
  end
end

local function hide()
  placed, placedFor = nil, nil
  hideCard()
  if not frame then return end
  if frame.pulse then frame.pulse:Stop() end
  frame:Hide()
end

local function buildCard()
  local pad = Theme.space[3]
  card = ns.UI.Panel:Create(UIParent, { variant = "window", classic = "tooltip" })
  card:SetFrameStrata(TaxiHighlight.STRATA)
  card:SetClampedToScreen(true)
  card:EnableMouse(true)
  card.text = card:CreateFontString(nil, "OVERLAY")
  card.text:SetFontObject(Theme.font("strong"))
  Widgets.TextColor(card.text, "text.primary")
  card.text:SetPoint("LEFT", card, "LEFT", pad, 0)
  card.fly = ns.UI.Button:Create(card, { variant = "primary", textKey = "ROUTE_FLY", onClick = function()
    if cardSlot then Compat.TakeTaxiNode(cardSlot) end
  end })
  card.fly:SetPoint("RIGHT", card, "RIGHT", -pad, 0)
  card:Hide()
end

-- The window a region sits in: its last parent under UIParent.
local function topWindow(region)
  local f = region
  for _ = 1, 30 do
    local ok, parent = pcall(f.GetParent, f)
    if not ok or not parent or parent == UIParent then return f end
    f = parent
  end
  return f
end

-- The flight map on the screen: the game's, else the window of another point's pin (another addon's map), else nil.
function TaxiHighlight.MapFrame(nodes, skipID)
  for _, name in ipairs(TaxiHighlight.MAP_FRAMES) do
    local f = _G[name]
    if type(f) == "table" and type(f.IsVisible) == "function" and f:IsVisible() then return f end
  end
  local tries = 0
  for _, node in ipairs(nodes or {}) do
    if node.id ~= skipID then
      local region = Compat.GetTaxiNodeRegion(node.id, node.slot)
      if region then return topWindow(region) end
      tries = tries + 1
      if tries >= TaxiHighlight.MAP_TRIES then break end
    end
  end
end

-- The card for a flight point no pin on the screen shows: where to fly, and a button that flies there.
local function showCard(name, slot, nodes, targetID)
  if not card then buildCard() end
  cardSlot = slot
  card.text:SetText(ns.L:F("ROUTE_PILL_FLY", { place = name or "?" }))
  local pad = Theme.space[3]
  card:SetSize(pad * 3 + (card.text:GetStringWidth() or 120) + card.fly:GetWidth(),
    math.max(card.fly:GetHeight(), card.text:GetStringHeight() or 14) + pad * 2)
  card:ClearAllPoints()
  local map = TaxiHighlight.MapFrame(nodes, targetID)
  if map then
    card:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", -Theme.space[3], Theme.space[3])
  else
    card:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, TaxiHighlight.CARD_BOTTOM)
  end
  card.map = map
  card:Show()
end

-- Puts the glow on the route's next flight on the open map; false when the map does not show that point yet. With
-- card, a point the map has (a slot, not out of reach) but no pin on the screen shows gets the card instead.
function TaxiHighlight:Place(withCard)
  local target = Pure.Target(ns.Services.Routes:Get())
  if not target then hide() return false end
  local _, nodes = Compat.GetTaxiMap()
  local slot, name, state
  for _, node in ipairs(nodes or {}) do
    if node.id == target.id then slot, name, state = node.slot, node.name, node.state end
  end
  local region = Compat.GetTaxiNodeRegion(target.id, slot)
  if not region then
    hide()
    if withCard and slot and state ~= "unreachable" and state ~= "current" then showCard(name or target.name, slot, nodes, target.id) end
    return false
  end
  hideCard()
  if not frame then build() end
  placedFor = { id = target.id, slot = slot }
  frame:SetFrameStrata(TaxiHighlight.STRATA)
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", region, "CENTER", 0, 0)
  frame:Show()
  if frame.pulse and Theme.motion.enabled then frame.pulse:Play() end
  placed = region
  return true
end

-- While the map is open: the glow's pin still shows the point (a map that redraws hands its pins out again, or moves
-- one out of its view); otherwise the glow is put again, the card shown when no pin shows it now.
function TaxiHighlight:Check()
  if not (listening and mapOpen) then stopCheck() return end
  looks = looks + 1
  if placed and placedFor then
    if Compat.TaxiRegionShows(placed, placedFor.id, placedFor.slot) then return end
    self:Place(true)
  elseif looks % TaxiHighlight.SEARCH_EVERY == 0 then
    self:Place(true)
  end
end

local function closed()
  mapOpen = false
  stopCheck()
  hide()
end

local function opened()
  mapOpen, looks = true, 0
  if not checker then
    checker = C_Timer.NewTicker(TaxiHighlight.CHECK, function()
      Util.SafeCallAs("taxihighlight", TaxiHighlight.Check, TaxiHighlight)
    end)
  end
  for _, delay in ipairs(TaxiHighlight.TRIES) do
    C_Timer.After(delay, function()
      if listening and not placed then
        Util.SafeCallAs("taxihighlight", TaxiHighlight.Place, TaxiHighlight, delay >= TaxiHighlight.CARD_AFTER)
      end
    end)
  end
end

-- Hears the flight map only while the route has a flight to come.
function TaxiHighlight:Refresh()
  local want = Pure.Target(ns.Services.Routes:Get()) ~= nil
  if want and not listening then
    listening = true
    ns.Events:On("TAXIMAP_OPENED", function() Util.SafeCallAs("taxihighlight", opened) end, MAP_OWNER)
    ns.Events:On("TAXIMAP_CLOSED", closed, MAP_OWNER)
  elseif not want and listening then
    listening = false
    ns.Events:OffAll(MAP_OWNER)
    closed()
  elseif want and placed then
    Util.SafeCallAs("taxihighlight", self.Place, self) -- the route changed while the map is open
  end
end

-- Starts at PLAYER_LOGIN (Bootstrap).
function TaxiHighlight:Init()
  ns.Bus:Listen("CRAFTBUDDY_ROUTE_CHANGED", function() Util.SafeCallAs("taxihighlight", self.Refresh, self) end, OWNER)
  self:Refresh()
end

-- Tests: the glow's frame (nil before it was first needed), the region it sits on, whether it hears the map, and the
-- card (shown, its text, its button).
function TaxiHighlight:GetState()
  return { shown = frame ~= nil and frame:IsShown(), on = placed, listening = listening,
    card = card ~= nil and card:IsShown(), cardText = card and card.text:GetText(), cardButton = card and card.fly,
    cardOn = card and card.map, cardPoint = card and { card:GetPoint(1) } }
end
