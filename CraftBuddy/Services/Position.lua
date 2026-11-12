-- The player's position (docs/02-ARCHITECTURE.md "Position", "Performans bütçesi").
--
-- Get() returns a snapshot { uiMapID, x, y, continentID, wx, wy, facing, live, t }. Each update
-- makes a new table, so callers may keep the one they got. Outside the open world (instances,
-- loading) live = false and the snapshot is the last known open-world position, which is also
-- kept across sessions in CraftBuddyCharDB.lastPosition.
--
-- Updates come from zone and movement events. Live consumers (minimap pins, the main window)
-- call Acquire(owner) to run a 0.25 s ticker and Release(owner) when done; a tick is skipped
-- while the player stands still and does not turn.
--
-- Messages (ns.Bus): CRAFTBUDDY_POSITION_CHANGED (pos), CRAFTBUDDY_ZONE_CHANGED (uiMapID),
-- CRAFTBUDDY_LOCATION_UNAVAILABLE (reason: "instance" | "unknown").
local ADDON_NAME, ns = ...

local Compat, Bus, Events, Util = ns.Compat, ns.Bus, ns.Events, ns.Util
local L = ns.L
local math_abs, math_deg, next, pairs = math.abs, math.deg, next, pairs

local Position = {}
ns.Services.Position = Position

local OWNER = "Position"
Position.TICK = 0.25
-- Every n-th tick reads even when idle: taxi flights and knockbacks may not send move events.
Position.FORCE_EVERY = 8
local FACING_EPSILON = 0.001

local current -- latest snapshot, nil until the first read or saved position
local moving = false
local ticker, tickCount = nil, 0
local users = {} -- owner -> true while it needs live updates
local unavailableReason -- the reason last announced; nil while live

function Position:Get()
  return current
end

-- Why the position is not live right now ("instance" | "unknown"), or nil when it is.
function Position:GetUnavailableReason()
  return unavailableReason
end

local function sameFacing(a, b)
  if a == nil or b == nil then return a == b end
  return math_abs(a - b) < FACING_EPSILON
end

local function samePlace(a, b)
  return a and b and a.uiMapID == b.uiMapID and a.x == b.x and a.y == b.y
end

-- A fresh live snapshot, or nil plus the reason there is none.
local function read()
  local inInstance = Compat.IsInInstance()
  if inInstance then return nil, "instance" end
  local uiMapID, x, y = Compat.GetPlayerMapPosition()
  if not uiMapID then return nil, "unknown" end
  local continentID, wx, wy = ns.Services.Geo:ToWorldUncached(uiMapID, x, y)
  return {
    uiMapID = uiMapID, x = x, y = y,
    continentID = continentID, wx = wx, wy = wy,
    facing = Compat.GetPlayerFacing(),
    live = true, t = GetTime(),
  }
end

-- Same place, marked not live (the last known position).
local function asLastKnown(pos)
  local copy = {}
  for k, v in pairs(pos) do copy[k] = v end
  copy.live = false
  return copy
end

-- Reads the position now and sends messages for whatever changed.
function Position:Update()
  local pos, reason = read()
  if pos then
    local previous = current
    current = pos
    unavailableReason = nil
    if not samePlace(previous, pos) then
      local saved = ns.DB:GetChar("lastPosition")
      if type(saved) ~= "table" then
        saved = {}
        ns.DB:SetChar("lastPosition", saved)
      end
      saved.uiMapID, saved.x, saved.y = pos.uiMapID, pos.x, pos.y
    end
    if not previous or not previous.live or previous.uiMapID ~= pos.uiMapID then
      Bus:Send("CRAFTBUDDY_ZONE_CHANGED", pos.uiMapID)
    end
    if not previous or not previous.live or not samePlace(previous, pos)
      or not sameFacing(previous.facing, pos.facing) then
      Bus:Send("CRAFTBUDDY_POSITION_CHANGED", pos)
    end
    return
  end

  if current and current.live then
    current = asLastKnown(current)
    Bus:Send("CRAFTBUDDY_POSITION_CHANGED", current)
  end
  if unavailableReason ~= reason then
    unavailableReason = reason
    Bus:Send("CRAFTBUDDY_LOCATION_UNAVAILABLE", reason)
  end
end

local function tick()
  tickCount = tickCount + 1
  local forced = tickCount % Position.FORCE_EVERY == 0
  if not moving and not forced and current and sameFacing(Compat.GetPlayerFacing(), current.facing) then
    return
  end
  Position:Update()
end

local function startTicker()
  if ticker then return end
  tickCount = 0
  ticker = C_Timer.NewTicker(Position.TICK, function()
    Util.SafeCallAs("position.tick", tick)
  end)
end

local function stopTicker()
  if not ticker then return end
  ticker:Cancel()
  ticker = nil
end

-- Live updates while at least one owner needs them.
function Position:Acquire(owner)
  users[owner] = true
  startTicker()
end

function Position:Release(owner)
  users[owner] = nil
  if next(users) == nil then stopTicker() end
end

function Position:IsLive()
  return ticker ~= nil
end

-- Sorted names of the owners that hold live updates.
function Position:GetUsers()
  local list = {}
  for owner in pairs(users) do list[#list + 1] = tostring(owner) end
  table.sort(list)
  return list
end

-- Starts at PLAYER_LOGIN (Bootstrap): restores the saved position, then reads the real one.
function Position:Init()
  local saved = ns.DB:GetChar("lastPosition")
  if not current and type(saved) == "table" and saved.uiMapID and saved.x and saved.y then
    local continentID, wx, wy = ns.Services.Geo:ToWorld(saved.uiMapID, saved.x, saved.y)
    current = {
      uiMapID = saved.uiMapID, x = saved.x, y = saved.y,
      continentID = continentID, wx = wx, wy = wy, live = false,
    }
  end

  local function update() Position:Update() end
  for _, event in pairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS" }) do
    Events:On(event, update, OWNER)
  end
  Events:On("PLAYER_STARTED_MOVING", function()
    moving = true
    Position:Update()
  end, OWNER)
  Events:On("PLAYER_STOPPED_MOVING", function()
    moving = false
    Position:Update()
  end, OWNER)

  self:Update()
end

---------------------------------------------------------------------------
-- /craftbuddy debug pos
---------------------------------------------------------------------------

local function printPosition(pos)
  if not pos then
    Util.Print(L.DEBUG_POS_NONE)
    return
  end
  Util.Print(L:F(pos.live and "DEBUG_POS_LIVE" or "DEBUG_POS_LAST", {
    map = Compat.GetMapName(pos.uiMapID) or "?", mapID = pos.uiMapID,
    coords = Util.FormatCoords(pos.x, pos.y),
  }))
  if pos.wx then
    Util.Print(L:F("DEBUG_POS_WORLD", {
      continent = pos.continentID,
      wx = Util.FormatNumber(pos.wx, 1), wy = Util.FormatNumber(pos.wy, 1),
      facing = pos.facing and Util.FormatNumber(math_deg(pos.facing), 0) or "?",
    }))
  else
    Util.Print(L.DEBUG_POS_NO_WORLD)
  end
end

local REASON_KEYS = { instance = "LOCATION_REASON_INSTANCE", unknown = "LOCATION_REASON_UNKNOWN" }

ns.Slash:RegisterDebug("pos", function()
  Position:Update()
  printPosition(current)
  if unavailableReason then
    Util.Print(L:F("DEBUG_POS_UNAVAILABLE", { reason = L[REASON_KEYS[unavailableReason]] }))
  end
  local list = Position:GetUsers()
  if #list > 0 then
    Util.Print(L:P("DEBUG_POS_UPDATES", #list, { list = table.concat(list, ", ") }))
  else
    Util.Print(L.DEBUG_POS_UPDATES_OFF)
  end
end)
