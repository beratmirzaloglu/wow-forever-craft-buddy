-- Nameplate quest marks (docs/15-FEATURE-QUESTS.md §Nameplate görev işareti, ADR-021): a sword on
-- the nameplate of an NPC the player's quests ask to kill, a bag on one that drops a quest item,
-- with how many are still needed, and when asked an orange health bar (Blizzard's nameplates,
-- ADR-024). The data says which NPCs a quest wants (Data/Quests/Generated.lua), the quest log what
-- is still open (Services.QuestLog); UI.NameplateMarkers draws.
--
-- An NPC is read from its nameplate's GUID once, when the nameplate appears. In combat the GUID
-- may be secret: that nameplate gets no mark until combat ends and every nameplate is read again.
-- Marks already shown keep following the quest log. A dead unit (a corpse whose nameplate stays up) gets no mark:
-- its health event takes the mark away at once, and every later look checks again (user report, 2026-11-05).
-- While the feature is off nothing listens.
local ADDON_NAME, ns = ...

local Compat, Bus, Events = ns.Compat, ns.Bus, ns.Events
local ipairs, pairs, type, tostring, tonumber = ipairs, pairs, type, tostring, tonumber

local Quests = ns.Modules.Quests
local Logic, M = Quests.Logic, Quests.Module

local Marks = {}
Quests.Marks = Marks

local OWNER = "Quests.Marks"
local LOOK = { kill = { icon = "sword", token = "quest.kill" }, loot = { icon = "bag", token = "quest.loot" } }

local running = false
local npcs = {} -- unit -> npcID while its nameplate shows (nil: not an NPC, or not readable yet)
local parsed = {} -- npcID -> targets (Logic.UnpackTargets)

local function settings()
  return M.db.nameplates
end

-- An NPC's quest targets of the kinds switched on.
function Marks:TargetsOf(npcID)
  local targets = parsed[npcID]
  if targets == nil then
    targets = Logic.UnpackTargets(ns.Data.QuestTargets and ns.Data.QuestTargets[npcID])
    parsed[npcID] = targets
  end
  local s = settings()
  if s.kill ~= false and s.loot ~= false then return targets end
  local out = {}
  for _, t in ipairs(targets) do
    if (t[2] == Logic.KILL and s.kill ~= false) or (t[2] == Logic.LOOT and s.loot ~= false) then out[#out + 1] = t end
  end
  return out
end

-- The mark an NPC gets now (Logic.MarkerFor), or nil.
function Marks:MarkFor(npcID)
  if not npcID then return nil end
  return Logic.MarkerFor(self:TargetsOf(npcID), ns.Services.QuestLog:Get())
end

function Marks:Update(unit)
  local mark = not Compat.UnitIsDead(unit) and self:MarkFor(npcs[unit]) or nil
  if not mark then return ns.UI.NameplateMarkers:Clear(unit) end
  local s, look = settings(), LOOK[mark.kind]
  ns.UI.NameplateMarkers:Set(unit, {
    icon = look.icon, token = look.token, position = s.position, size = s.size, gap = tonumber(s.offset),
    text = s.count ~= false and mark.remaining and tostring(mark.remaining) or nil,
    tint = s.tint == true and "quest.tint" or nil,
  })
end

local function onAdded(unit)
  if type(unit) ~= "string" then return end
  npcs[unit] = Compat.UnitNpcID(unit) -- nil for players, pets and secret GUIDs
  Marks:Update(unit)
end

local function onRemoved(unit)
  if type(unit) ~= "string" then return end
  npcs[unit] = nil
  ns.UI.NameplateMarkers:Clear(unit)
end

-- A nameplate unit's health changed: it may have died.
local function onHealth(unit)
  if type(unit) == "string" and npcs[unit] then Marks:Update(unit) end
end

local function updateAll()
  for unit in pairs(npcs) do Marks:Update(unit) end
end

-- Reads every nameplate shown now again (at the start, after combat, after a settings change).
local function rescan()
  npcs = {}
  ns.UI.NameplateMarkers:ClearAll()
  for _, unit in ipairs(Compat.GetNamePlateUnits()) do onAdded(unit) end
end

function Marks:Wanted()
  return M:IsEnabled() and settings().enabled == true and not ns.Integrations:IsSafeMode()
end

-- Starts, refreshes or stops the marks to match the settings.
function Marks:Refresh()
  if not self:Wanted() then return self:Stop() end
  if not running then
    running = true
    ns.Services.QuestLog:Acquire(OWNER)
    Events:On("NAME_PLATE_UNIT_ADDED", onAdded, OWNER)
    Events:On("NAME_PLATE_UNIT_REMOVED", onRemoved, OWNER)
    Events:On("PLAYER_REGEN_ENABLED", rescan, OWNER)
    Events:On("UNIT_HEALTH", onHealth, OWNER)
    Bus:Listen("NESTIE_QUESTLOG_CHANGED", updateAll, OWNER)
  end
  rescan()
end

function Marks:Stop()
  if not running then return end
  running = false
  Events:OffAll(OWNER)
  Bus:UnlistenAll(OWNER)
  ns.Services.QuestLog:Release(OWNER)
  npcs = {}
  ns.UI.NameplateMarkers:ClearAll()
end

function Marks:IsRunning()
  return running
end
