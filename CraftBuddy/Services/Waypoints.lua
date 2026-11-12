-- Waypoints (docs/07-MINIMAP-WAYPOINT.md §5, docs/14-FEATURE-NAVIGATION.md, docs/12-COMPATIBILITY.md §3).
--
-- CraftBuddy keeps one waypoint at a time. It goes to TomTom when the TomTom integration is active,
-- else to the Blizzard user waypoint, else to CraftBuddy itself (no game API: its own minimap pin and
-- arrow draw it), else to chat as coordinates. settings.waypointProvider ("auto" | "tomtom" |
-- "blizzard" | "craftbuddy" | "none") narrows the choice; a provider that cannot place the point (no
-- TomTom, a map without user waypoints, a map without a world position, an error) hands over to
-- the next one.
--
-- CraftBuddy only removes the waypoint it placed: a new Set replaces it, Clear removes it, and so
-- does arriving within ARRIVAL_YARDS. A waypoint the user replaced or removed is left alone:
-- TomTom's is checked on every position update (TomTom has no event for it), the Blizzard one on
-- USER_WAYPOINT_UPDATED. While a waypoint waits for arrival, Position runs live updates for the
-- owner "Waypoints".
--
-- Every change is sent as CRAFTBUDDY_WAYPOINT_CHANGED(active | nil, reason, previous):
--   "set"       a new waypoint was placed (previous: the one it replaced, if any)
--   "cleared"   Clear, or a Set that replaced the waypoint but could only write to chat
--   "arrived"   the player came within ARRIVAL_YARDS
--   "replaced"  the user put their own Blizzard waypoint in its place, or removed it in TomTom
--
-- A router (Services/Routes.lua, docs/22-FEATURE-ROUTES.md) may take a Set over and place the legs of a route
-- instead: Set(spawn, title, { leg = true }) is one of those and goes past the router.
local ADDON_NAME, ns = ...

local Compat, Util, Bus, Events = ns.Compat, ns.Util, ns.Bus, ns.Events
local L = ns.L
local ipairs, type, math_abs = ipairs, type, math.abs

local Waypoints = {}
ns.Services.Waypoints = Waypoints

local OWNER = "Waypoints"
local TOMTOM_SOURCE = "waypoints:tomtom" -- SafeCall source; one TomTom error turns TomTom use off
Waypoints.ARRIVAL_YARDS = 10
local SAME_POINT = 1e-4 -- map units: a user waypoint this close to ours is ours
local SAME_YARDS = 5 -- the same, in the world

---------------------------------------------------------------------------
-- Pure rules (no WoW API; tests/waypoints_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
Waypoints.Pure = Pure

-- Providers to try, in order: TomTom → Blizzard → CraftBuddy → None. "None" (chat) is always last,
-- so a waypoint always lands somewhere.
--   setting      settings.waypointProvider; anything unknown counts as "auto"
--   hasTomTom    the TomTom integration is active
--   hasBlizzard  the client has user waypoints
--   hasWorld     the client turns map positions into world positions (all the CraftBuddy provider needs)
function Pure.Order(setting, hasTomTom, hasBlizzard, hasWorld)
  local order = {}
  if setting ~= "none" then
    if hasTomTom and setting ~= "blizzard" and setting ~= "craftbuddy" then order[#order + 1] = "TomTom" end
    if hasBlizzard and setting ~= "craftbuddy" then order[#order + 1] = "Blizzard" end
    if hasWorld then order[#order + 1] = "CraftBuddy" end
  end
  order[#order + 1] = "None"
  return order
end

-- pos: Position snapshot; target: { c, wx, wy, arrival }. Only a live position on the target's continent
-- arrives; target.arrival (yards) widens the circle for a leg's end (a dock lies off the pier).
function Pure.Arrived(pos, target, yards)
  if not (pos and pos.live and pos.wx and target.c) or pos.continentID ~= target.c then return false end
  return ns.Services.Geo.Pure.Distance(pos.wx, pos.wy, target.wx, target.wy) <= (target.arrival or yards)
end

-- Whether the client's user waypoint (m, x, y; c, wx, wy: its world position, or nil) is the one
-- CraftBuddy placed (w). The client may hand the point back on another map than it was set on (the
-- zone around a city, the continent) and a hair off, so the world position decides when both
-- have one.
function Pure.SamePoint(w, m, x, y, c, wx, wy)
  if c and w.c then
    return c == w.c and ns.Services.Geo.Pure.Distance(wx, wy, w.wx, w.wy) <= SAME_YARDS
  end
  return m == w.m and math_abs(x - w.x) < SAME_POINT and math_abs(y - w.y) < SAME_POINT
end

---------------------------------------------------------------------------
-- Providers: place(w) -> true when placed; remove(w) removes it if it is still ours.
-- w = { m, x, y, title, provider, uid (TomTom), c, wx, wy (arrival), byEvent (Blizzard: checked
-- on USER_WAYPOINT_UPDATED), leg and arrival (a route's leg, see Set) }
---------------------------------------------------------------------------

local tomtomActive = false -- set by the TomTom integration through UseProvider

local function hasTomTom()
  return tomtomActive and not Util.IsDisabled(TOMTOM_SOURCE)
end

local providers = {}

providers.TomTom = {
  place = function(w)
    if type(TomTom) ~= "table" or type(TomTom.AddWaypoint) ~= "function" then return false end
    local ok, uid = Util.SafeCallAs(TOMTOM_SOURCE, TomTom.AddWaypoint, TomTom, w.m, w.x, w.y, {
      title = w.title, persistent = false, minimap = true, world = true, crazy = true, from = ADDON_NAME,
    })
    if not ok or not uid then return false end
    w.uid = uid
    return true
  end,
  -- false once TomTom no longer has it (the user removed it, or TomTom cleared it on arrival).
  exists = function(w)
    if type(TomTom) ~= "table" or type(TomTom.IsValidWaypoint) ~= "function" then return true end
    local ok, valid = Util.SafeCallAs(TOMTOM_SOURCE, TomTom.IsValidWaypoint, TomTom, w.uid)
    return ok and valid and true or false
  end,
  remove = function(w)
    if type(TomTom) ~= "table" or type(TomTom.RemoveWaypoint) ~= "function" then return end
    if not providers.TomTom.exists(w) then return end
    Util.SafeCallAs(TOMTOM_SOURCE, TomTom.RemoveWaypoint, TomTom, w.uid)
  end,
}

providers.Blizzard = {
  -- Also keeps the point as the client hands it back right after it was set (w.echo): the client
  -- may answer on another map, even one without a world position, and the same answer later
  -- means the point is still ours (game test, 2026-10-23: the pin stayed after ✕).
  place = function(w)
    if not Compat.SetUserWaypoint(w.m, w.x, w.y) then return false end
    local m, x, y = Compat.GetUserWaypoint()
    if m then w.echo = { m = m, x = x, y = y } end
    return true
  end,
  -- false once the client has no user waypoint or another one; one it cannot read counts as ours.
  exists = function(w)
    local m, x, y = Compat.GetUserWaypoint()
    if not m then return Compat.HasUserWaypoint() ~= false end
    if w.echo and Pure.SamePoint(w.echo, m, x, y) then return true end
    local c, wx, wy
    if w.c then c, wx, wy = ns.Services.Geo:ToWorldUncached(m, x, y) end
    return Pure.SamePoint(w, m, x, y, c, wx, wy)
  end,
  remove = function(w)
    if providers.Blizzard.exists(w) then Compat.ClearUserWaypoint() end
  end,
}

-- CraftBuddy's own: no game API at all, so it takes any target with a world position (also on maps
-- without user waypoints). Only CraftBuddy's minimap pin and arrow show it.
providers.CraftBuddy = {
  place = function(w)
    return ns.Services.Geo:ToWorld(w.m, w.x, w.y) ~= nil
  end,
  exists = function() return true end,
  remove = function() end,
}

---------------------------------------------------------------------------
-- Service
---------------------------------------------------------------------------

local active -- the waypoint CraftBuddy placed, or nil
local router -- fn(spawn, title) -> provider when it placed a route instead, or nil (Routes)
local ROUTER_SOURCE = "waypoints:router" -- SafeCall source; one error and Set places plain waypoints again

local function setting()
  return ns.DB:IsReady() and ns.DB:Get("settings.waypointProvider") or "auto"
end

local function order()
  return Pure.Order(setting(), hasTomTom(), Compat.has.UserWaypoint == true, Compat.has.WorldPosition == true)
end

local function send(reason, previous)
  Bus:Send("CRAFTBUDDY_WAYPOINT_CHANGED", active, reason, previous)
end

-- Stops watching for arrival and forgets the waypoint (without removing it).
local function forget()
  Bus:Unlisten("CRAFTBUDDY_POSITION_CHANGED", OWNER)
  Events:Off("USER_WAYPOINT_UPDATED", OWNER)
  ns.Services.Position:Release(OWNER)
  active = nil
end

-- Removes the CraftBuddy waypoint if it is still there; sends reason when given. True when there was one.
local function drop(reason)
  local w = active
  if not w then return false end
  forget()
  providers[w.provider].remove(w)
  if reason then send(reason, w) end
  return true
end

local function onPosition(pos)
  local w = active
  if not w then return end
  local arrived = Pure.Arrived(pos, w, Waypoints.ARRIVAL_YARDS)
  if not w.byEvent and not providers[w.provider].exists(w) then
    -- Gone from TomTom: TomTom clears its own waypoints on arrival too.
    forget()
    send(arrived and "arrived" or "replaced", w)
  elseif arrived then
    drop("arrived")
  end
end

-- The user set a Blizzard waypoint of their own: ours is gone, stop watching.
local function onUserWaypoint()
  local w = active
  if w and w.provider == "Blizzard" and not providers.Blizzard.exists(w) then
    forget()
    send("replaced", w)
  end
end

local function watch(w)
  local c, wx, wy = ns.Services.Geo:ToWorld(w.m, w.x, w.y)
  if not c then return end -- no world position (instance maps): nothing to arrive at
  w.c, w.wx, w.wy = c, wx, wy
  Bus:Listen("CRAFTBUDDY_POSITION_CHANGED", onPosition, OWNER)
  if w.provider == "Blizzard" then
    w.byEvent = Events:On("USER_WAYPOINT_UPDATED", onUserWaypoint, OWNER) == true
  end
  ns.Services.Position:Acquire(OWNER)
end

local function printCoordinates(w, failed)
  Util.Print(L:F(failed and "WAYPOINT_CANT" or "WAYPOINT_CHAT", {
    title = w.title or "?",
    map = Compat.GetMapName(w.m) or w.m,
    coords = Util.FormatCoords(w.x, w.y),
  }))
end

-- Places a waypoint at a spawn ({ m, x, y } with x, y 0–1) and
-- replaces the previous CraftBuddy waypoint. Returns the provider that took it: "TomTom" |
-- "Blizzard" | "CraftBuddy" | "None" (written to chat), or nil for a spawn without a position.
-- opts.leg: a route's leg (the router's own, not routed again); opts.arrival: its arrival yards.
function Waypoints:Set(spawn, title, opts)
  if type(spawn) ~= "table" or not spawn.m or not spawn.x or not spawn.y then return nil end
  local leg = type(opts) == "table" and opts.leg == true
  if router and not leg then
    local ok, provider = Util.SafeCallAs(ROUTER_SOURCE, router, spawn, title)
    if ok and provider then return provider end
  end
  local previous = active
  drop(nil) -- one message for the whole replacement, below
  local w = { m = spawn.m, x = spawn.x, y = spawn.y, title = title, leg = leg or nil,
    arrival = leg and opts.arrival or nil }
  local tried = false
  for _, name in ipairs(order()) do
    if name == "None" then
      printCoordinates(w, tried)
      if previous then send("cleared", previous) end
      return name
    end
    tried = true
    if providers[name].place(w) then
      w.provider = name
      active = w
      watch(w)
      if ns.DB:IsReady() and ns.DB:Get("settings.sounds") ~= false then Compat.PlaySound("MAP_PING") end
      send("set", previous)
      return name
    end
  end
end

-- Removes the CraftBuddy waypoint if it is still there. Returns true when there was one.
function Waypoints:Clear()
  return drop("cleared")
end

-- The CraftBuddy waypoint { m, x, y, title, provider, c, wx, wy, leg } or nil; c, wx, wy (its world
-- position) only on maps that have one. Read only.
function Waypoints:GetActive()
  return active
end

-- fn(spawn, title) -> provider | nil: called on every Set that is not a leg; a provider means it placed a route
-- (through Set(..., { leg = true })), nil lets Set place the waypoint itself. nil removes the router.
function Waypoints:SetRouter(fn)
  router = fn
end

-- The provider the next Set tries first: "TomTom" | "Blizzard" | "CraftBuddy" | "None".
function Waypoints:GetProviderName()
  return order()[1]
end

-- The TomTom integration switches TomTom use on ("TomTom") and off ("Blizzard"). Switching it
-- off also removes the waypoint CraftBuddy placed in TomTom.
function Waypoints:UseProvider(name)
  tomtomActive = name == "TomTom"
  if not tomtomActive and active and active.provider == "TomTom" then self:Clear() end
end

ns.Integrations:Register({
  id = "tomtom",
  labelKey = "COMPAT_TOMTOM",
  addon = "TomTom",
  detect = function()
    return Compat.IsAddOnLoaded("TomTom") and type(TomTom) == "table"
      and type(TomTom.AddWaypoint) == "function" and type(TomTom.RemoveWaypoint) == "function"
  end,
  enable = function() Waypoints:UseProvider("TomTom") end,
  disable = function() Waypoints:UseProvider("Blizzard") end,
})

---------------------------------------------------------------------------
-- /craftbuddy debug waypoint [clear]
---------------------------------------------------------------------------

local function providerLabel(name)
  return L["WAYPOINT_PROVIDER_" .. name:upper()]
end

ns.Slash:RegisterDebug("waypoint", function(arg)
  arg = arg or ""
  if arg == "" then
    Util.Print(L:F("DEBUG_WAYPOINT_PROVIDER", { provider = providerLabel(Waypoints:GetProviderName()), setting = setting() }))
    local w = active
    if w then
      Util.Print(L:F("DEBUG_WAYPOINT_ACTIVE", {
        title = w.title or "?", map = Compat.GetMapName(w.m) or w.m,
        coords = Util.FormatCoords(w.x, w.y), provider = providerLabel(w.provider),
      }))
    else
      Util.Print(L.DEBUG_WAYPOINT_NONE)
    end
    -- The Blizzard map pin as the client reports it: its map may differ from the one CraftBuddy set.
    if Compat.has.UserWaypoint then
      local m, x, y = Compat.GetUserWaypoint()
      if m then
        Util.Print(L:F("DEBUG_WAYPOINT_CLIENT", {
          map = Compat.GetMapName(m) or m, mapID = m, coords = Util.FormatCoords(x, y),
        }))
      elseif Compat.HasUserWaypoint() == false then
        Util.Print(L.DEBUG_WAYPOINT_CLIENT_NONE)
      end
    end
    return
  end
  if arg:lower() == "clear" then
    Util.Print(Waypoints:Clear() and L.DEBUG_WAYPOINT_CLEARED or L.DEBUG_WAYPOINT_NONE)
    return
  end

  Util.Print(L.DEBUG_WAYPOINT_USAGE)
end)
