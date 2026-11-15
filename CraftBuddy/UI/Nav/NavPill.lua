-- Nav Pill (docs/14-FEATURE-NAVIGATION.md §Nav Pill, docs/04-UI-UX.md §4.6b): CraftBuddy's own arrow
-- to the waypoint, so a player without TomTom sees direction and distance without opening the
-- map. A small capsule on the screen: an arrow turned by where the player faces, the waypoint's
-- name, and its distance and zone. It follows CRAFTBUDDY_WAYPOINT_CHANGED; on arrival it shows a
-- check and "You've arrived" for ARRIVED_SECONDS, then fades out (at once with reduced motion).
--
-- settings.navPill: "auto" (shown unless TomTom has the waypoint: TomTom draws its own arrow),
-- "always" or "off"; hidden in safe mode. Left-drag moves it (UI.Movable: CraftBuddyDB.navPill keeps
-- the place, not while locked), ✕ removes the waypoint, right-click opens a small menu, hover
-- shows the details in CraftBuddyTooltip.
--
-- While hidden it only hears waypoint, settings and safe mode messages: no OnUpdate, no position
-- updates. While shown, the text follows CRAFTBUDDY_POSITION_CHANGED (Position runs live for
-- "UI.NavPill") and the arrow turns through DirectionArrow's shared driver.
--
-- A route's leg (docs/22-FEATURE-ROUTES.md §Nav Pill, Services/Routes.lua) shows as its step: the glyph of the
-- step (walk, flight, boat, zeppelin) with a small arrow while walking, "2/3 · Boat: Theramore", and what to do
-- now (the dock and its distance, waiting, on board, in flight). A left click opens the route card
-- (UI/Nav/RouteCard.lua) under the pill; a leg's arrival goes on to the next step without "You've arrived".
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat, Bus = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat, ns.Bus
local L = ns.L
local UI = ns.UI
local type = type

local NavPill = {}
UI.NavPill = NavPill

local Pure = {}
NavPill.Pure = Pure

local NAME = "CraftBuddyNavPill"
local OWNER = "UI.NavPill"
local LIVE_OWNER = "UI.NavPill.live" -- listeners that only run while the pill is shown
NavPill.ARRIVED_SECONDS = 1.5
NavPill.ARRIVAL_SOUND = "IG_QUEST_LIST_COMPLETE" -- SOUNDKIT key; silent when the client lacks it

---------------------------------------------------------------------------
-- Pure rules (tests/navpill_spec.lua)
---------------------------------------------------------------------------

-- Whether the pill shows a waypoint of this provider. Never with "off" or without a placed
-- waypoint ("None": chat only); with "always" for every provider; with "auto" (and anything
-- unknown) unless TomTom has it, since TomTom draws its own arrow.
function Pure.Visible(setting, provider)
  if setting == "off" or provider == nil or provider == "None" then return false end
  if setting == "always" then return true end
  return provider ~= "TomTom"
end

-- What the pill shows for a waypoint w ({ title, m, x, y, c, wx, wy }) seen from a Position
-- snapshot, at speed yards a second (Compat.GetPlayerSpeed; nil: no arrival time):
--   { kind = "near", distance, bearing, seconds }   same continent, live position; seconds at that speed
--   { kind = "far" }                                another continent
--   { kind = "lost" }                               no live position (instance, not known yet)
--   { kind = "place" }                              the waypoint has no world position (instance maps)
-- The pill itself adds { kind = "arrived" } while "You've arrived" is up.
function Pure.State(w, pos, speed)
  if w.c == nil then return { kind = "place" } end
  if not (pos and pos.live and pos.wx) then return { kind = "lost" } end
  if pos.continentID ~= w.c then return { kind = "far" } end
  local Geo = ns.Services.Geo.Pure
  local distance = Geo.Distance(pos.wx, pos.wy, w.wx, w.wy)
  return {
    kind = "near",
    distance = distance,
    bearing = Geo.Bearing(pos.wx, pos.wy, w.wx, w.wy),
    seconds = type(speed) == "number" and speed > 0 and distance / speed or nil,
  }
end

local function aboutMinutes(seconds)
  return L:F("ROUTE_MINUTES_ABOUT", { n = ns.Services.Routes.Pure.Minutes(seconds) })
end

-- The arrival time as the pill says it: "~45 s" under a minute (in steps of 5 s, so it does not flicker), else
-- "~3 min".
function Pure.Eta(seconds)
  if seconds < 57.5 then
    return L:F("NAV_ETA_SECONDS", { n = math.max(5, math.floor(seconds / 5 + 0.5) * 5) })
  end
  return aboutMinutes(seconds)
end

-- The pill's two lines for a state. names = { zone, continent }: the waypoint's map and continent
-- names from the client (never translated).
function Pure.Lines(state, w, names)
  names = names or {}
  local kind = state.kind
  if kind == "arrived" then return L.NAV_ARRIVED, w.title or "" end
  local title = w.title or "?"
  if kind == "near" then
    local distance = ns.Services.Display.Distance(state.distance)
    if state.seconds then distance = L:F("NAV_DISTANCE_ETA", { distance = distance, eta = Pure.Eta(state.seconds) }) end
    if not names.zone then return title, distance end
    return title, L:F("NAV_DISTANCE", { distance = distance, zone = names.zone })
  elseif kind == "far" then
    return title, L:F("NAV_OTHER_CONTINENT", { continent = names.continent or names.zone or "?" })
  elseif kind == "lost" then
    return title, L.NAV_NO_POSITION
  end
  return title, names.zone or Util.FormatCoords(w.x, w.y)
end

-- The texture of a step's glyph; an airship uses the zeppelin's.
Pure.GLYPHS = { walk = "walk", fly = "flight", boat = "boat", zeppelin = "zeppelin", airship = "zeppelin", tram = "tram", portal = "portal" }
Pure.AT_DOCK = 100 -- yards from the dock where waiting for a transport turns into being on board

-- A ride's line with when the transport comes: "… · boat in ~2 min" once a ride taught it (Routes:NextCall), else
-- "… · every ~6 min" from its round; as it was without either.
function Pure.WithCall(text, kind, seconds, cycle)
  if seconds then
    return L:F("ROUTE_CALL_IN", { text = text, transport = L["ROUTE_KIND_" .. kind:upper()], time = Pure.Eta(seconds) })
  end
  if cycle then return L:F("ROUTE_CALL_EVERY", { text = text, time = aboutMinutes(cycle) }) end
  return text
end

-- The pill for a route's leg w: name, detail, the step's glyph texture and whether the small arrow points.
-- ctx = { pos (Position snapshot), onTaxi }.
function Pure.RouteLines(route, state, w, names, ctx)
  local steps, i = ns.Services.Routes.Pure.Steps(route)
  i = i or #steps
  local step, leg = steps[i], route.legs[1]
  local final = i == #steps and step.kind == "walk"
  local what = final and (route.goal.title or "?")
    or L:F(step.main.learn and "ROUTE_PILL_LEARN" or "ROUTE_PILL_" .. step.kind:upper(), { place = step.main.to.name or "?" })
  local name = L:F("ROUTE_PILL_STEP", { i = i, n = #steps, step = what })
  local detail
  if final and leg.to.kind ~= "gate" then
    local _, line = Pure.Lines(state, w, names)
    detail = line
  elseif leg.kind == "walk" then -- on the way to the flight master or the dock, or through a gate between zones
    local key = leg.to.kind == "gate" and "ROUTE_VIA" or (leg.learn and "ROUTE_BOARD_FLY" or "ROUTE_BOARD_" .. step.kind:upper())
    local where = L:F(key, { place = leg.to.name or "?" })
    detail = state.kind == "near"
      and L:F("ROUTE_DETAIL", { text = where, distance = ns.Services.Display.Distance(state.distance) }) or where
    if ctx.call and step.main ~= leg then detail = Pure.WithCall(detail, step.main.kind, ctx.call(step.main)) end
  elseif leg.kind == "fly" then
    detail = ctx.onTaxi and L:F("ROUTE_IN_FLIGHT", { time = aboutMinutes(leg.seconds) }) or L.ROUTE_TALK_FLIGHT_MASTER
  else
    local pos, from = ctx.pos, leg.from
    local atDock = pos and pos.live and pos.wx and pos.continentID == from.c
      and ns.Services.Geo.Pure.Distance(pos.wx, pos.wy, from.wx, from.wy) <= Pure.AT_DOCK
    detail = atDock and L["ROUTE_WAIT_" .. leg.kind:upper()]
      or L:F("ROUTE_ON_BOARD", { time = aboutMinutes(leg.seconds - (leg.wait or 0)) })
    if atDock and ctx.call then detail = Pure.WithCall(detail, leg.kind, ctx.call(leg)) end
  end
  return name, detail, step.main.learn and Pure.GLYPHS.fly or Pure.GLYPHS[step.kind], leg.kind == "walk" and state.kind == "near"
end

-- Hover lines: the full name, place and coordinates, the straight-line distance (or why there is
-- none) and what the mouse does. route: the route w is a leg of, if any; shown: { name, detail } the pill shows now,
-- in full (a long step does not fit the pill; user report 2026-11-13).
function Pure.TooltipLines(w, state, names, locked, route, shown)
  local Display = ns.Services.Display
  if route then
    local lines = { { route.goal.title or "?", "text.primary" } }
    if shown and shown[1] then lines[#lines + 1] = { shown[1], "text.primary", wrap = true } end
    if shown and shown[2] and shown[2] ~= "" then lines[#lines + 1] = { shown[2], "accent", wrap = true } end
    lines[#lines + 1] = { L:F("ROUTE_CARD_TITLE", { time = aboutMinutes(route.seconds) }), "text.secondary" }
    if route.noFlights then lines[#lines + 1] = { L.ROUTE_NO_FLIGHTS, "text.secondary" } end
    lines[#lines + 1] = { L.ROUTE_HINT, "text.muted" }
    lines[#lines + 1] = { locked and L.NAV_HINT_LOCKED or L.NAV_HINT, "text.muted" }
    return lines
  end
  local lines = { { w.title or "?", "text.primary" }, { Display.Place(w), "text.secondary" } }
  if state.kind == "near" then
    lines[#lines + 1] = { L:F("PIN_DISTANCE", {
      distance = Display.Distance(state.distance), direction = Display.Direction(state.bearing),
    }), "text.primary" }
    if state.seconds then lines[#lines + 1] = { L:F("NAV_ETA_TOOLTIP", { eta = Pure.Eta(state.seconds) }), "text.secondary" } end
  elseif state.kind == "far" and names and names.continent then
    lines[#lines + 1] = { names.continent, "text.secondary" }
  elseif state.kind == "lost" then
    lines[#lines + 1] = { L.NAV_NO_POSITION, "text.secondary" }
  end
  lines[#lines + 1] = { locked and L.NAV_HINT_LOCKED or L.NAV_HINT, "text.muted" }
  return lines
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

local pill -- the frame, built the first time it shows
local live = false -- shown: the language listener is on
local following = false -- position updates are on as well
local shownFor -- the waypoint on the pill (the arrived one while "You've arrived" is up)
local names = {} -- zone and continent names of shownFor
local arrival -- { w, token } while "You've arrived" is up
local arrivalToken = 0

NavPill.DEFAULT_PLACE = { point = "TOP", relPoint = "TOP", x = 0, y = -80 } -- DB.defaults.navPill
UI.Movable:Declare("navPill", { labelKey = "SETTING_NAV_PILL", icon = "arrow", default = NavPill.DEFAULT_PLACE, size = { 260, 36 } })

local function isLocked()
  return pill ~= nil and pill:IsLocked()
end

local function bindNames(w)
  if shownFor == w then return end
  shownFor = w
  local continent = Compat.GetContinentMapID(w.m)
  names = { zone = Compat.GetMapName(w.m), continent = continent and Compat.GetMapName(continent) or nil }
end

local function currentState()
  if arrival then return { kind = "arrived" } end
  local speed = ns.DB:Get("settings.navEta") == true and Compat.GetPlayerSpeed() or nil
  return Pure.State(shownFor, ns.Services.Position:Get(), speed)
end

-- The route the shown waypoint is a leg of, or nil.
local function routeOf(w)
  if arrival or not (w and w.leg) then return nil end
  return ns.Services.Routes:Get()
end

local tick -- below: one more render in a second, while a transport's countdown shows

-- Fills the pill for its waypoint and where the player is now.
local function render()
  if not (pill and shownFor) then return end
  local state = currentState()
  local route = routeOf(shownFor)
  local name, detail, glyph, pointing
  if route then
    local counting = false
    name, detail, glyph, pointing = Pure.RouteLines(route, state, shownFor, names,
      { pos = ns.Services.Position:Get(), onTaxi = Compat.IsOnTaxi(),
        call = function(leg)
          local seconds, cycle = ns.Services.Routes:NextCall(leg)
          counting = counting or seconds ~= nil
          return seconds, cycle
        end })
    if counting then tick() end -- standing on the pier moves nothing, the clock does
  else
    name, detail = Pure.Lines(state, shownFor, names)
  end
  pill.name:SetText(name)
  pill.detail:SetText(detail)
  pill.shown = { name, detail }
  -- as wide as its text, up to a limit (the tooltip has the rest)
  local size, space = Theme.size, Theme.space
  local fixed = space[2] + size.arrowHud + space[2] + space[1] + size.iconButton + space[1]
  local text = math.max(Widgets.TextWidth(pill.name), Widgets.TextWidth(pill.detail))
  pill:SetWidth(math.max(size.navPillWidth, math.min(size.navPillMaxWidth, text + fixed)))
  local arrived = state.kind == "arrived"
  pill.check:SetShown(arrived)
  pill.arrow:SetShown(not arrived and glyph == nil)
  pill.arrow:SetBearing(glyph == nil and state.kind == "near" and state.bearing or nil)
  pill.kind:SetShown(glyph ~= nil)
  if glyph then pill.kind:SetTexture(Theme.texture(glyph)) end
  pill.glyph = glyph -- the texture name shown (tests)
  pill.mini:SetShown(pointing == true)
  pill.mini:SetBearing(pointing and state.bearing or nil)
  pill.state = state
  if not route then UI.RouteCard:Hide() end
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------

-- ✕ and "Remove waypoint": removes the waypoint, or puts "You've arrived" away early.
local function remove()
  if arrival then
    arrival = nil
    NavPill:Refresh()
  else
    ns.Services.Waypoints:Clear()
  end
end

local function openMenu()
  if not (Compat.has.ContextMenu and shownFor) then return end
  local Menu, w, locked = UI.QuickMenu, shownFor, isLocked()
  MenuUtil.CreateContextMenu(pill, function(_, root)
    Menu.Styled(root:CreateTitle(w.title or "?"))
    Menu.Styled(root:CreateButton(L.NAV_REMOVE, function() Util.SafeCallAs("navpill:remove", remove) end))
    if type(OpenWorldMap) == "function" then
      Menu.Styled(root:CreateButton(L.ACTION_SHOW_ON_MAP, function() OpenWorldMap(w.m) end))
    end
    Menu.Styled(root:CreateButton(locked and L.NAV_UNLOCK or L.NAV_LOCK, function() pill:SetLocked(not locked) end))
  end)
end

local function applyScale()
  pill:SetScale(UI.MainFrame.Pure.ClampScale(ns.DB:Get("settings.uiScale")))
end

local function fontString(token, colorToken)
  local fs = pill:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  Widgets.TextColor(fs, colorToken)
  return fs
end

local function build()
  local size, space = Theme.size, Theme.space
  pill = UI.Panel:Create(UIParent, { variant = "window", name = NAME, classic = "tooltip" })
  pill:Hide()
  pill:SetFrameStrata("MEDIUM")
  pill:SetSize(size.navPillWidth, size.navPillHeight)
  UI.Movable:Attach(pill, { key = "navPill", default = NavPill.DEFAULT_PLACE }) -- CraftBuddyDB.navPill

  pill.shadow = Widgets.RoundedTexture(pill, "BACKGROUND", "window", 0, -1)
  pill.shadow:ClearAllPoints()
  pill.shadow:SetPoint("TOPLEFT", pill, "TOPLEFT", -space[1], 0)
  pill.shadow:SetPoint("BOTTOMRIGHT", pill, "BOTTOMRIGHT", space[1], -space[1])
  Widgets.Paint(pill.shadow, "shadow")

  pill.arrow = UI.DirectionArrow:Create(pill, { size = "hud", token = "accent" })
  pill.arrow:SetPoint("LEFT", pill, "LEFT", space[2], 0)
  pill.check = pill:CreateTexture(nil, "ARTWORK")
  pill.check:SetTexture(Theme.texture("check"))
  pill.check:SetSize(size.arrowHud, size.arrowHud)
  pill.check:SetPoint("CENTER", pill.arrow, "CENTER", 0, 0)
  Widgets.Paint(pill.check, "success")
  pill.check:Hide()
  -- a route's step: its glyph, and a small arrow at its corner while walking
  pill.kind = pill:CreateTexture(nil, "ARTWORK")
  pill.kind:SetSize(size.routeGlyph, size.routeGlyph)
  pill.kind:SetPoint("CENTER", pill.arrow, "CENTER", -1, 1)
  Widgets.Paint(pill.kind, "text.primary")
  pill.kind:Hide()
  pill.mini = UI.DirectionArrow:Create(pill, { size = "row", token = "accent" })
  pill.mini:SetPoint("CENTER", pill.kind, "BOTTOMRIGHT", 1, 1)
  pill.mini:Hide()

  pill.close = UI.IconButton:Create(pill, { icon = "close", tooltipKey = "NAV_REMOVE",
    onClick = function() Util.SafeCallAs("navpill:remove", remove) end })
  pill.close:SetPoint("RIGHT", pill, "RIGHT", -space[1], 0)

  pill.name = fontString("strong", "text.primary")
  pill.name:SetPoint("BOTTOMLEFT", pill.arrow, "RIGHT", space[2], 1)
  pill.name:SetPoint("BOTTOMRIGHT", pill.close, "LEFT", -space[1], 1)
  pill.detail = fontString("caption", "text.secondary")
  pill.detail:SetPoint("TOPLEFT", pill.arrow, "RIGHT", space[2], -1)
  pill.detail:SetPoint("TOPRIGHT", pill.close, "LEFT", -space[1], -1)

  -- a left click (not the end of a drag) opens a route's card
  pill:SetScript("OnMouseDown", function() pill.dragged = false end)
  pill:HookScript("OnDragStart", function() pill.dragged = true end)
  pill:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then
      Util.SafeCallAs("navpill:menu", openMenu)
    elseif button == "LeftButton" and not pill.dragged and routeOf(shownFor) then
      Util.SafeCallAs("navpill:card", UI.RouteCard.Toggle, UI.RouteCard, pill)
    end
  end)
  -- The full name (cut short on the pill), place, distance and the mouse hints.
  UI.Tooltip:Attach(pill, function()
    if shownFor then return Pure.TooltipLines(shownFor, currentState(), names, isLocked(), routeOf(shownFor), pill.shown) end
  end, "ANCHOR_BOTTOM")

  applyScale()
end

---------------------------------------------------------------------------
-- Showing and hiding
---------------------------------------------------------------------------

local function refresh() Util.SafeCallAs("navpill:render", render) end

local ticking = false
function tick()
  if ticking then return end
  ticking = true
  C_Timer.After(1, function()
    ticking = false
    if pill and pill:IsShown() then refresh() end
  end)
end

-- Listeners while shown; position updates only when the text can change with them (not while
-- "You've arrived" is up, not for a waypoint without a world position).
local function goLive(withPosition)
  if not live then
    live = true
    Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", refresh, LIVE_OWNER)
  end
  if withPosition == following then return end
  following = withPosition
  if withPosition then
    Bus:Listen("CRAFTBUDDY_POSITION_CHANGED", refresh, LIVE_OWNER)
    ns.Services.Position:Acquire(OWNER)
  else
    Bus:Unlisten("CRAFTBUDDY_POSITION_CHANGED", LIVE_OWNER)
    ns.Services.Position:Release(OWNER)
  end
end

local function goQuiet()
  if not live then return end
  live, following = false, false
  Bus:UnlistenAll(LIVE_OWNER)
  ns.Services.Position:Release(OWNER)
end

local function stopFade()
  if pill.fade then pill.fade:Stop() end
  pill:SetAlpha(1)
end

local function show(w)
  if not pill then build() end
  bindNames(w)
  goLive(arrival == nil and w.c ~= nil)
  stopFade()
  render()
  if not pill:IsShown() then
    pill:Show()
    Widgets.FadeIn(pill, Theme.motion.navPill)
  end
end

local function hide()
  goQuiet()
  shownFor = nil
  if not pill then return end
  stopFade()
  if UI.Tooltip:IsOwnedBy(pill) then UI.Tooltip:Hide() end
  pill:Hide()
end

local function allowed(w)
  return w ~= nil and ns.DB:IsReady() and not ns.Integrations:IsSafeMode()
    and Pure.Visible(ns.DB:Get("settings.navPill"), w.provider)
end

-- Shows the pill for the current waypoint (or the one just arrived at), or hides it.
function NavPill:Refresh()
  local w = arrival and arrival.w or ns.Services.Waypoints:GetActive()
  if allowed(w) then
    show(w)
  else
    arrival = nil
    hide()
  end
end

---------------------------------------------------------------------------
-- Arrival
---------------------------------------------------------------------------

local function finishArrival(token)
  if not (arrival and arrival.token == token) then return end
  arrival = nil
  NavPill:Refresh()
end

-- After ARRIVED_SECONDS: fades out, or goes at once with reduced motion (or no animations).
local function fadeOut(token)
  if not (arrival and arrival.token == token and pill) then return end
  local group = pill.fade
  if not group and Theme.motion.enabled and pill.CreateAnimationGroup then
    group = pill:CreateAnimationGroup()
    if group then
      group.alpha = group:CreateAnimation("Alpha")
      group.alpha:SetFromAlpha(1)
      group.alpha:SetToAlpha(0)
      if group.SetToFinalAlpha then group:SetToFinalAlpha(true) end
      group:SetScript("OnFinished", function() Util.SafeCallAs("navpill:fade", finishArrival, group.token) end)
      pill.fade = group
    end
  end
  if group and Theme.motion.enabled then
    group.token = token
    group.alpha:SetDuration(Theme.motion.navPill)
    group:Play()
  else
    finishArrival(token)
  end
end

local function startArrival(w)
  arrivalToken = arrivalToken + 1
  local token = arrivalToken
  arrival = { w = w, token = token }
  NavPill:Refresh()
  if not arrival then return end -- the pill would not show this waypoint
  if ns.DB:Get("settings.sounds") ~= false then Compat.PlaySound(NavPill.ARRIVAL_SOUND) end
  C_Timer.After(NavPill.ARRIVED_SECONDS, function() Util.SafeCallAs("navpill:arrival", fadeOut, token) end)
end

-- Whether a leg's arrival leads on to another step (Routes may have planned it already, or not yet).
local function routeGoesOn(previous)
  local route = previous and previous.leg and ns.Services.Routes:Get()
  if not route then return false end
  return #route.legs > 1 or not ns.Services.Routes.Pure.SameTarget(previous, route.legs[1].to)
end

local function onWaypoint(_, reason, previous)
  if reason == "arrived" and previous and not routeGoesOn(previous) then
    startArrival(previous)
  else
    arrival = nil
    NavPill:Refresh()
  end
end

---------------------------------------------------------------------------
-- Setup and test access
---------------------------------------------------------------------------

-- Starts at PLAYER_LOGIN (Bootstrap).
function NavPill:Init()
  local function refresh() Util.SafeCallAs("navpill:refresh", self.Refresh, self) end
  Bus:Listen("CRAFTBUDDY_WAYPOINT_CHANGED", function(active, reason, previous)
    Util.SafeCallAs("navpill:waypoint", onWaypoint, active, reason, previous)
  end, OWNER)
  Bus:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", refresh, OWNER)
  Bus:Listen("CRAFTBUDDY_ROUTE_CHANGED", refresh, OWNER) -- a step, a new plan, the end of a route
  Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if path == "settings.navPill" then
      refresh()
    elseif path == "settings.navEta" then
      render()
    elseif path == "settings.uiScale" and pill then
      applyScale()
    end
  end, OWNER)
  refresh()
end

-- The frame, nil before it first showed (tests).
function NavPill:GetFrame()
  return pill
end

function NavPill:IsShown()
  return pill ~= nil and pill:IsShown() == true
end

-- true while "You've arrived" is up (tests).
function NavPill:IsArriving()
  return arrival ~= nil
end

-- live: listeners on (none while hidden); following: position updates too (tests).
function NavPill:IsLive()
  return live, following
end
