-- Sound follows the computer's output device (docs/13-FEATURE-CONVENIENCES.md §Ses cihazı, user request; Leatrix Plus
-- and AudioDeviceSync do the same): the game keeps playing on the device it started with even with its output set to
-- "System Default". When the client says its sound devices changed, CraftBuddy restarts the game's sound system
-- (Compat.RestartSound), which then takes the computer's default device. Off by default (ADR-044).
--
-- Which event the client sends on a device change is not documented: both SOUND_DEVICE_UPDATE and
-- VOICE_CHAT_OUTPUT_DEVICES_UPDATED are heard (V143). A burst of events makes one restart (Audio.DELAY); the
-- events a restart itself causes are ignored for Audio.QUIET seconds, so a restart never starts another. Nothing
-- happens while the game's output is a chosen device rather than System Default, in combat and in safe mode.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L

local Conveniences = ns.Modules.Conveniences

local Audio = {}
Conveniences.Audio = Audio

Audio.EVENTS = { "SOUND_DEVICE_UPDATE", "VOICE_CHAT_OUTPUT_DEVICES_UPDATED" }
Audio.DELAY = 1 -- seconds: devices settle, a burst of events makes one restart
Audio.QUIET = 5 -- seconds after a restart whose device events are its own

local OWNER = "Conveniences.Audio"
local running = false
local pending = false -- a restart waits for Audio.DELAY
local restartedAt -- Compat.GetTime() of the last restart
local count = 0

local function M() return Conveniences.Module end

-- Whether a device event should restart the sound (pure): not our own restart's echo, output on System Default,
-- not in combat.
function Audio.ShouldRestart(now, lastRestart, followsSystem, inCombat)
  if lastRestart and now - lastRestart < Audio.QUIET then return false end
  return followsSystem == true and not inCombat
end

local function restart()
  pending = false
  if not running then return end
  if not Audio.ShouldRestart(Compat.GetTime(), restartedAt, Compat.SoundFollowsSystem(), Compat.InCombat()) then return end
  if Compat.RestartSound() then
    restartedAt = Compat.GetTime()
    count = count + 1
    if M():Settings().summary ~= false then Util.Print(L.CONV_AUDIO_SWITCHED) end
  end
end

local function onDevices()
  if pending then return end
  if restartedAt and Compat.GetTime() - restartedAt < Audio.QUIET then return end -- the restart's own echo
  pending = true
  C_Timer.After(Audio.DELAY, function() Util.SafeCallAs("conveniences:audio", restart) end)
end

-- Listens while switched on, or for nothing.
function Audio:Refresh()
  self:Stop()
  local m = M()
  if not (m and m:IsEnabled()) or ns.Integrations:IsSafeMode() then return end
  local s = m:Settings()
  if not (type(s.audio) == "table" and s.audio.enabled == true) then return end
  for _, event in ipairs(Audio.EVENTS) do
    ns.Events:On(event, function() Util.SafeCallAs("conveniences:audio", onDevices) end, OWNER)
  end
  running = true
end

function Audio:Stop()
  if not running then return end
  running, pending = false, false
  ns.Events:OffAll(OWNER)
end

-- The sound system again now (the page's button, /craftbuddy sound): the computer's device right away.
function Audio:RestartNow()
  if Compat.RestartSound() then
    restartedAt = Compat.GetTime()
    count = count + 1
    return true
  end
  return false
end

function Audio:GetState()
  return { running = running, pending = pending, restarts = count }
end
