-- Sound follows the computer's output device (docs/13-FEATURE-CONVENIENCES.md §Ses cihazı, user request; Leatrix Plus
-- and AudioDeviceSync do the same): the game keeps playing on the device it started with even with its output set to
-- "System Default". When the client says its sound devices changed, CraftBuddy restarts the game's sound system
-- (Compat.RestartSound), which then takes the computer's default device. Off by default (ADR-044).
--
-- Which event the client sends on a device change is not documented: both SOUND_DEVICE_UPDATE and
-- VOICE_CHAT_OUTPUT_DEVICES_UPDATED are heard (V143). The voice event also comes when nothing changed (leaving a party:
-- user report 2026-11-13, the game froze for a moment on a needless restart), so the voice event alone is passed over
-- for Audio.GROUP_QUIET seconds after a group or voice channel change (Audio.GROUP_EVENTS). A real switch restarts the
-- sound whatever event told it; the client's device list (Compat.GetDefaultOutputDevice) is not needed for that (on
-- Forever it did not change on a switch: user report, the sound stopped following). Not again for Audio.QUIET seconds
-- (a restart's own echo). A change is looked at Audio.DELAY and again Audio.RECHECK seconds later when the device list
-- shows a switch that came late; the next switch is heard as soon as the first look is done (user report 2026-11-14:
-- switched 5 times, not every one followed: a switch within about 6 s of the last was swallowed by a 5 s echo window
-- and a 4 s wait). Should the echo ever come later than Audio.QUIET, at most Audio.BURST restarts in
-- Audio.BURST_WINDOW seconds: never a loop. Nothing happens while the game's output is a chosen
-- device rather than System Default, in combat and in safe mode.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L

local Conveniences = ns.Modules.Conveniences

local Audio = {}
Conveniences.Audio = Audio

Audio.EVENTS = { "SOUND_DEVICE_UPDATE", "VOICE_CHAT_OUTPUT_DEVICES_UPDATED" }
Audio.DELAY = 1 -- seconds: devices settle, a burst of events makes one restart
Audio.QUIET = 2 -- seconds after a restart whose device events are its own (devices not listed)
Audio.BURST, Audio.BURST_WINDOW = 4, 30 -- at most this many restarts in this many seconds
Audio.RECHECK = 3 -- seconds after Audio.DELAY: a second look
Audio.GROUP_QUIET = 3 -- seconds after a group or voice channel change when voice chat's device event alone is passed over
Audio.GROUP_EVENTS = { "GROUP_ROSTER_UPDATE", "GROUP_LEFT", "GROUP_JOINED", "VOICE_CHAT_CHANNEL_ACTIVATED",
  "VOICE_CHAT_CHANNEL_DEACTIVATED", "VOICE_CHAT_CHANNEL_JOINED", "VOICE_CHAT_CHANNEL_REMOVED" }

local OWNER = "Conveniences.Audio"
local running = false
local pending = false -- a restart waits for Audio.DELAY
local restartedAt -- Compat.GetTime() of the last restart
local count = 0
local device -- the default device at the last look (Compat.GetDefaultOutputDevice), or nil
local voiceOnly = true -- the burst waiting had only voice chat's event
local groupAt -- Compat.GetTime() of the last group or voice channel change

local function M() return Conveniences.Module end

local recent = {} -- Compat.GetTime() of the last restarts, oldest first

-- Whether another restart now would make more than Audio.BURST in Audio.BURST_WINDOW (pure but for its list).
function Audio.TooMany(list, now)
  while list[1] and now - list[1] >= Audio.BURST_WINDOW do table.remove(list, 1) end
  return #list >= Audio.BURST
end

-- Whether a device event should restart the sound (pure). before, after: the default device at the last look and now
-- (nil: the client does not say); voiceOnly: only voice chat's event came; groupAt: the last group or voice channel
-- change.
function Audio.ShouldRestart(now, lastRestart, followsSystem, inCombat, before, after, voiceOnly, groupAt)
  if followsSystem ~= true or inCombat then return false end
  if before ~= nil and after ~= nil and after ~= before then return true end -- the default device is another one
  if voiceOnly and groupAt and now - groupAt < Audio.GROUP_QUIET then return false end -- a party change's echo
  return not (lastRestart and now - lastRestart < Audio.QUIET)
end

local function look(last)
  if not running then return end
  local now = Compat.GetDefaultOutputDevice()
  local changed = device ~= nil and now ~= nil and now ~= device
  -- the second look only acts on a switch the device list shows late; the first one on any event
  local yes = (not last or changed) and Audio.ShouldRestart(Compat.GetTime(), restartedAt, Compat.SoundFollowsSystem(),
    Compat.InCombat(), device, now, voiceOnly, groupAt)
  if now ~= nil and device == nil then device = now end -- the first look: nothing to compare yet
  if not last then pending, voiceOnly = false, true end -- the next switch is heard from now on
  if not yes or Audio.TooMany(recent, Compat.GetTime()) then return end
  device = now
  if Compat.RestartSound() then
    restartedAt = Compat.GetTime()
    recent[#recent + 1] = restartedAt
    count = count + 1
    if M():Settings().summary ~= false then Util.Print(L.CONV_AUDIO_SWITCHED) end
  end
end

local function onDevices(event)
  if restartedAt and Compat.GetTime() - restartedAt < Audio.QUIET then return end -- the restart's own echo
  if event ~= "VOICE_CHAT_OUTPUT_DEVICES_UPDATED" then voiceOnly = false end
  if pending then return end
  pending = true
  C_Timer.After(Audio.DELAY, function() Util.SafeCallAs("conveniences:audio", look, false) end)
  C_Timer.After(Audio.DELAY + Audio.RECHECK, function() Util.SafeCallAs("conveniences:audio", look, true) end)
end

-- Listens while switched on, or for nothing.
function Audio:Refresh()
  self:Stop()
  local m = M()
  if not (m and m:IsEnabled()) or ns.Integrations:IsSafeMode() then return end
  local s = m:Settings()
  if not (type(s.audio) == "table" and s.audio.enabled == true) then return end
  for _, event in ipairs(Audio.EVENTS) do
    ns.Events:On(event, function() Util.SafeCallAs("conveniences:audio", onDevices, event) end, OWNER)
  end
  for _, event in ipairs(Audio.GROUP_EVENTS) do
    ns.Events:On(event, function() groupAt = Compat.GetTime() end, OWNER)
  end
  device, voiceOnly = Compat.GetDefaultOutputDevice(), true
  running = true
end

function Audio:Stop()
  if not running then return end
  running, pending, voiceOnly = false, false, true
  ns.Events:OffAll(OWNER)
end

-- The sound system again now (the page's button, /craftbuddy sound): the computer's device right away.
function Audio:RestartNow()
  device = Compat.GetDefaultOutputDevice()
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
