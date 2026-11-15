-- Layers (docs/27-FEATURE-LAYERS.md): which copy of the zone ("layer") the player is in, read from the NPCs around
-- them, and the layers friends and guild members told CraftBuddy about. Forever has no layer API: every creature's
-- GUID carries the zone copy it lives in,
--
--   Creature-0-<server>-<instance>-<zoneUID>-<npcID>-<spawnUID>
--
-- and the zoneUID (decimal) is the layer of that zone (V145). A copy's id only means something inside its zone, so a
-- layer is always { map = zone uiMapID, id = zoneUID }. Layer numbers ("Layer 2") are the id's place among the ids
-- known in that zone this session (own readings and friends' reports), lowest first.
--
--   Layers:Acquire(owner) / Release(owner)   reads NPCs only while someone needs it (no owner: no events, ADR-072)
--   Layers:Get()            -> { map, id } | nil       Layers:Number(map, id) -> n, total
--   Layers:Learn(map, id)                              a friend's layer counts towards the numbers
--   Layers:Scan()                                      reads the target, the mouseover and every nameplate now
--   Layers:SetPeer(name, info) / GetPeer(name) / GetPeers() / ForgetPeer(name)   (Modules/Layers fills them)
--
-- Messages: CRAFTBUDDY_LAYER_CHANGED(layer, previous, reason)  reason: "first" (first reading in a zone),
--   "changed" (another copy of the same zone, confirmed by Layers.CONFIRM NPCs), "zone" (the zone changed: layer nil)
--   CRAFTBUDDY_LAYER_PEERS (a friend's layer changed)
-- Pure parts (Parse, Observe, NumberOf) take every input as a parameter (tests/layers_spec.lua).
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local ipairs, pairs, next, type, tonumber, strsplit = ipairs, pairs, next, type, tonumber, strsplit
local table_sort = table.sort

local Layers = {}
ns.Services.Layers = Layers

Layers.MESSAGE = "CRAFTBUDDY_LAYER_CHANGED"
Layers.PEERS = "CRAFTBUDDY_LAYER_PEERS"
Layers.CONFIRM = 2 -- different NPCs that must show a new id before the layer is taken as changed
Layers.PEER_TTL = 25 * 60 -- seconds a friend's report stays without a new one

local OWNER = "Services.Layers"

---------------------------------------------------------------------------
-- Pure rules
---------------------------------------------------------------------------

-- A GUID -> zoneUID (number), spawnUID (string) for creatures and vehicles; nil for players, pets, objects, secret or
-- malformed GUIDs.
function Layers.Parse(guid)
  if type(guid) ~= "string" then return nil end
  local kind, _, _, _, zone, _, spawn = strsplit("-", guid)
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  local id = tonumber(zone)
  if not id or id <= 0 then return nil end
  return id, spawn or ""
end

-- One reading (zone map, zoneUID, spawnUID) into a state { map, id, candidate = { id, spawns, n } }.
-- -> reason ("first" | "changed" | nil: nothing new), previous id.
function Layers.Observe(state, map, id, spawn)
  if state.map ~= map then
    state.map, state.id, state.candidate = map, id, nil
    return "first", nil
  end
  if state.id == id then
    state.candidate = nil
    return nil
  end
  if state.id == nil then
    state.id, state.candidate = id, nil
    return "first", nil
  end
  local c = state.candidate
  if not c or c.id ~= id then
    c = { id = id, spawns = {}, n = 0 }
    state.candidate = c
  end
  if not c.spawns[spawn] then
    c.spawns[spawn] = true
    c.n = c.n + 1
  end
  if c.n < Layers.CONFIRM then return nil end
  local previous = state.id
  state.id, state.candidate = id, nil
  return "changed", previous
end

-- The number of id among the ids known in a zone (a set id -> true), lowest first: n, total; nil when unknown.
function Layers.NumberOf(ids, id)
  if type(ids) ~= "table" or not ids[id] then return nil end
  local list = {}
  for k in pairs(ids) do list[#list + 1] = k end
  table_sort(list)
  for i, k in ipairs(list) do
    if k == id then return i, #list end
  end
  return nil
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

local users = {}
local live = false
local state = {}
local known = {} -- map -> { [id] = true }
local peers = {} -- short name -> { name, map, id, zone, at, via }

local function learn(map, id)
  if not (map and id) then return end
  known[map] = known[map] or {}
  known[map][id] = true
end

function Layers:Learn(map, id)
  learn(tonumber(map), tonumber(id))
end

function Layers:Get()
  if not (state.map and state.id) then return nil end
  return { map = state.map, id = state.id }
end

function Layers:Number(map, id)
  return Layers.NumberOf(known[map], id)
end

-- Every id known in a zone, lowest first.
function Layers:Known(map)
  local list = {}
  for id in pairs(known[map] or {}) do list[#list + 1] = id end
  table_sort(list)
  return list
end

local function read(unit)
  if not live then return end
  local guid = Compat.UnitGUID(unit)
  local id, spawn = Layers.Parse(guid)
  if not id then return end
  if Compat.IsInInstance() then return end
  local map = Compat.GetPlayerZoneMap()
  if not map then return end
  learn(map, id)
  local reason, previous = Layers.Observe(state, map, id, spawn)
  if reason then ns.Bus:Send(Layers.MESSAGE, Layers:Get(), previous and { map = map, id = previous } or nil, reason) end
end

-- The zone changed: the old copy's id means nothing here.
local function zoneChanged()
  local map = Compat.GetPlayerZoneMap()
  if map == state.map then return end
  local had = state.id ~= nil
  state.map, state.id, state.candidate = map, nil, nil
  if had then ns.Bus:Send(Layers.MESSAGE, nil, nil, "zone") end
end

function Layers:Scan()
  read("target")
  read("mouseover")
  read("softinteract")
  for _, unit in ipairs(Compat.GetNamePlateUnits()) do read(unit) end
end

local function start()
  if live then return end
  live = true
  ns.Events:On("UPDATE_MOUSEOVER_UNIT", function() read("mouseover") end, OWNER)
  ns.Events:On("PLAYER_TARGET_CHANGED", function() read("target") end, OWNER)
  ns.Events:On("NAME_PLATE_UNIT_ADDED", function(unit) read(unit) end, OWNER)
  ns.Events:On("ZONE_CHANGED_NEW_AREA", zoneChanged, OWNER)
  ns.Events:On("PLAYER_ENTERING_WORLD", zoneChanged, OWNER)
  zoneChanged()
  Util.SafeCallAs("layers:scan", Layers.Scan, Layers)
end

local function stop()
  if not live then return end
  live = false
  ns.Events:OffAll(OWNER)
end

function Layers:Acquire(owner)
  users[owner] = true
  start()
end

function Layers:Release(owner)
  users[owner] = nil
  if next(users) == nil then stop() end
end

function Layers:IsLive()
  return live
end

-- Sorted names of the owners that keep the readings running.
function Layers:GetUsers()
  local list = {}
  for owner in pairs(users) do list[#list + 1] = tostring(owner) end
  table_sort(list)
  return list
end

---------------------------------------------------------------------------
-- Friends' layers (filled by Modules/Layers from their messages)
---------------------------------------------------------------------------

local function key(name)
  return Compat.ShortName(name) or name
end

-- info = { map, id (0: not known), zone (the client's zone name), via = "guild" | "friend" | "bnet", bnet, guid, invite }
function Layers:SetPeer(name, info)
  if type(name) ~= "string" or type(info) ~= "table" then return end
  local k = key(name)
  info.name, info.at = k, GetTime()
  if info.map and info.id and info.id > 0 then learn(info.map, info.id) end
  peers[k] = info
  ns.Bus:Send(Layers.PEERS)
end

function Layers:GetPeer(name)
  local p = peers[key(name)]
  if p and GetTime() - p.at > Layers.PEER_TTL then
    peers[key(name)] = nil
    return nil
  end
  return p
end

-- The friend with this player GUID, or nil.
function Layers:GetPeerByGUID(guid)
  if type(guid) ~= "string" then return nil end
  for _, p in pairs(peers) do
    if p.guid == guid and GetTime() - p.at <= Layers.PEER_TTL then return p end
  end
  return nil
end

function Layers:ForgetPeer(name)
  if peers[key(name)] then
    peers[key(name)] = nil
    ns.Bus:Send(Layers.PEERS)
  end
end

function Layers:ForgetPeers()
  if next(peers) then
    peers = {}
    ns.Bus:Send(Layers.PEERS)
  end
end

-- Every friend whose report is fresh, by name.
function Layers:GetPeers()
  local list, now = {}, GetTime()
  for k, p in pairs(peers) do
    if now - p.at > Layers.PEER_TTL then
      peers[k] = nil
    else
      list[#list + 1] = p
    end
  end
  table_sort(list, function(a, b) return Util.Compare(a.name, b.name) end)
  return list
end

-- Friends in the player's zone on another known layer: the ones a layer change can go to.
function Layers:Hosts()
  local here, out = Layers:Get(), {}
  if not here then return out end
  for _, p in ipairs(Layers:GetPeers()) do
    if p.map == here.map and p.id and p.id > 0 and p.id ~= here.id then out[#out + 1] = p end
  end
  return out
end

-- Tests: start from nothing.
function Layers:Reset()
  stop()
  users, state, known, peers = {}, {}, {}, {}
end
