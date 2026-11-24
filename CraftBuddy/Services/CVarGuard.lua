-- Temporary game option changes (ADR-041, docs/24-FEATURE-PROFESSIONS.md §CVarGuard): the only
-- place CraftBuddy writes a CVar. A feature the player switched on sets a few CVars for a while and
-- this puts them back.
--
--   CVarGuard:Apply("Professions.sound", { Sound_MusicVolume = "0" })   -> number of CVars held
--   CVarGuard:Release("Professions.sound")
--   CVarGuard:IsHeld(owner)        CVarGuard:Held() -> { name = { original, value, owner } }
--
-- * The first saved value wins: a CVar another owner applies again keeps its first original and
--   passes to the new owner. The earlier owner still holds it (entry.others): the CVar goes back
--   only once every owner let go, and until then it has the value of an owner still holding it
--   (one-key fishing and the skinning mark both hold the interact key, P31). CVars the client lacks
--   are skipped.
-- * CraftBuddyDB.cvarGuard keeps what is held, so a crash or a quit before Release is undone at the
--   next login, where the value is still the one CraftBuddy wrote.
-- * The player wins: a held CVar that turns into something else (CVAR_UPDATE: the player, or
--   another addon) is let go and never written back.
-- * A write back the client refuses in combat waits for PLAYER_REGEN_ENABLED.
-- * Logging out, /reload and safe mode put everything back.
-- * /craftbuddy reset wipes CraftBuddyDB, not what is held: the list goes back in, so it can still be put back.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local pairs, ipairs, type, tostring, tonumber, next, math_abs = pairs, ipairs, type, tostring, tonumber, next, math.abs

local CVarGuard = {}
ns.Services.CVarGuard = CVarGuard

local OWNER = "Services.CVarGuard"
local waiting = false -- write-backs wait for the end of combat

-- The held CVars: CraftBuddyDB.cvarGuard (name -> { original, value, owner, others }); owner nil once
-- released while its write back waits; others (nil while one owner holds it) = { owner = value }
-- of the earlier owners that still hold it. The session keeps the same table, so a /craftbuddy reset (DB:Reset wipes
-- CraftBuddyDB) does not forget what CraftBuddy wrote.
local session
local function held()
  local db = ns.DB:IsReady() and ns.DB.global
  if not db then return session or {} end
  if type(db.cvarGuard) ~= "table" then db.cvarGuard = session or {} end
  session = db.cvarGuard
  return session
end

-- The interact key's soft targeting (SoftTargetInteract): 0 off, 1 gamepad, 2 keyboard and mouse, 3 both. The value
-- to hold so the game finds the object or corpse in front of the player, or nil when the player's own value already
-- does (or the client has no such option). Pure; the skinning mark and the glows hold it.
function CVarGuard.InteractReach(current)
  if current == nil then return nil end
  local n = tonumber(current)
  if n == 2 or n == 3 then return nil end
  return "3"
end

-- The same CVar value: "1" and "1.0" are the same volume.
function CVarGuard.Same(a, b)
  if a == nil or b == nil then return a == b end
  a, b = tostring(a), tostring(b)
  if a == b then return true end
  local na, nb = tonumber(a), tonumber(b)
  return na ~= nil and nb ~= nil and math_abs(na - nb) < 1e-4
end
local Same = CVarGuard.Same

-- Writes and reads back: true when the client holds the value now.
local function write(name, value)
  return Compat.SetCVar(name, value) and Same(Compat.GetCVar(name), value)
end

local function waitForCombatEnd()
  if waiting then return end
  waiting = true
  ns.Events:On("PLAYER_REGEN_ENABLED", function()
    ns.Events:Off("PLAYER_REGEN_ENABLED", OWNER)
    waiting = false
    CVarGuard:FlushReleased()
  end, OWNER)
end

-- Puts one CVar back: its original when the value is still CraftBuddy's. The entry goes once done (or
-- once the value is no longer CraftBuddy's); a refusal in combat keeps it for the end of combat.
local function putBack(list, name, entry)
  entry.others = nil -- going back to the original: no owner holds it any more
  local current = Compat.GetCVar(name)
  if current == nil or not Same(current, entry.value) or Same(current, entry.original) then
    list[name] = nil
    return true
  end
  if write(name, entry.original) then
    list[name] = nil
    return true
  end
  if Compat.InCombat() then
    entry.owner = nil
    waitForCombatEnd()
    return false
  end
  list[name] = nil
  return false
end

-- Holds and writes values = { name = value } for owner. Returns how many CVars it holds.
function CVarGuard:Apply(owner, values)
  if ns.Integrations:IsSafeMode() then return 0 end
  local list, count = held(), 0
  for name, value in pairs(values) do
    value = tostring(value)
    local current = Compat.GetCVar(name)
    if current ~= nil then
      local entry = list[name]
      local fresh = entry == nil
      if fresh then
        entry = { original = tostring(current) }
        list[name] = entry
      end
      if not fresh and entry.owner and entry.owner ~= owner then
        entry.others = entry.others or {}
        entry.others[entry.owner] = entry.value
      end
      if entry.others then
        entry.others[owner] = nil
        if next(entry.others) == nil then entry.others = nil end
      end
      entry.owner, entry.value = owner, value
      if Same(current, value) or write(name, value) then
        count = count + 1
      elseif fresh then
        list[name] = nil -- refused (combat, a locked CVar): nothing to put back
      end
    end
  end
  return count
end

-- Passes a CVar its owner lets go to an earlier owner still holding it, with that owner's value.
local function handOver(name, entry)
  local next_owner, value = next(entry.others)
  entry.others[next_owner] = nil
  if next(entry.others) == nil then entry.others = nil end
  local before = entry.value
  entry.owner, entry.value = next_owner, value -- before the write: its CVAR_UPDATE must see CraftBuddy's value
  if not (Same(Compat.GetCVar(name), value) or write(name, value)) then entry.value = before end
end

-- Puts back every CVar owner holds; one another owner still holds passes to it.
function CVarGuard:Release(owner)
  local list = held()
  for name, entry in pairs(list) do
    if entry.owner == owner then
      if entry.others then
        handOver(name, entry)
      else
        putBack(list, name, entry)
      end
    elseif entry.others and entry.others[owner] ~= nil then
      entry.others[owner] = nil
      if next(entry.others) == nil then entry.others = nil end
    end
  end
end

-- Puts back only what waits from an earlier release (owner gone: a write the client refused in combat). What an owner
-- holds again by now stays (user report 2026-11-14: after a fight in a mine the glows held their options again at
-- PLAYER_REGEN_ENABLED and this put them all back, so no icon until a /reload).
function CVarGuard:FlushReleased()
  local list = held()
  for name, entry in pairs(list) do
    if entry.owner == nil then putBack(list, name, entry) end
  end
end

-- Puts back everything held, and what waits from an earlier release (logout, safe mode, login).
function CVarGuard:Flush()
  local list = held()
  for name, entry in pairs(list) do putBack(list, name, entry) end
end

function CVarGuard:IsHeld(owner)
  for _, entry in pairs(held()) do
    if entry.owner == owner or (entry.others and entry.others[owner] ~= nil) then return true end
  end
  return false
end

function CVarGuard:Held()
  return held()
end

-- A held CVar that no longer has CraftBuddy's value was changed by the player: let it go.
local function onCVarUpdate()
  local list = held()
  for name, entry in pairs(list) do
    if entry.owner and not Same(Compat.GetCVar(name), entry.value) then list[name] = nil end
  end
end

-- PLAYER_LOGIN: undoes what an earlier session left held (a crash, a quit before Release), then
-- follows the player's changes, logging out and safe mode.
function CVarGuard:Init()
  self:Flush()
  ns.Events:On("CVAR_UPDATE", onCVarUpdate, OWNER)
  ns.Events:On("PLAYER_LOGOUT", function() CVarGuard:Flush() end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", function(on)
    if on then CVarGuard:Flush() end
  end, OWNER)
end

---------------------------------------------------------------------------
-- /craftbuddy debug cvars
---------------------------------------------------------------------------

ns.Slash:RegisterDebug("cvars", function()
  local L = ns.L
  local list = held()
  if next(list) == nil then
    Util.Print(L.DEBUG_CVARS_NONE)
    return
  end
  local names = Util.Keys(list)
  table.sort(names)
  for _, name in ipairs(names) do
    local entry = list[name]
    Util.Print(L:F("DEBUG_CVARS_ENTRY", {
      name = name, owner = entry.owner or L.DEBUG_CVARS_RELEASED, original = entry.original, value = entry.value,
      current = tostring(Compat.GetCVar(name)),
    }))
  end
end)
