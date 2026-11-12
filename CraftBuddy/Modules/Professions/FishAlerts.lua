-- Fishing alerts (docs/26 §12.4, C4-4), switch professions.fishAlerts, off by default: a sound, or the client's text
-- to speech in the addon's language (fishAlerts.voice), when
--   a fish is caught       the fishing loot window opens (IsFishingLoot)
--   it got away            the channel stops and no fishing loot came within ESCAPE seconds
--   time to cast again     no new cast within fishAlerts.recast seconds after the last one ended (0: never)
-- Each can be switched off. Nothing listens while the switch is off; with Forever Fishing loaded (it has its own
-- alerts) the card says so and CraftBuddy stays quiet.
local ADDON_NAME, ns = ...

local Compat, Util, Events = ns.Compat, ns.Util, ns.Events
local L = ns.L
local ipairs, tonumber = ipairs, tonumber

local Professions = ns.Modules.Professions

local FishAlerts = {}
Professions.FishAlerts = FishAlerts

FishAlerts.ESCAPE = 1.2
FishAlerts.SOUNDS = { catch = "IG_QUEST_LIST_COMPLETE", escape = "IG_PLAYER_INVITE_DECLINE", recast = "ALARM_CLOCK_WARNING_2" }
FishAlerts.OTHER_ADDONS = { { name = "Forever Fishing", folder = "ForeverFishing" } }
local OWNER = "Professions.FishAlerts"
local running = false
local caughtAt, stopTimer, recastTimer = 0, nil, nil

local function db() return Professions.Module.db.fishAlerts end

function FishAlerts:OtherAddons()
  local names = {}
  for _, a in ipairs(FishAlerts.OTHER_ADDONS) do
    if Compat.IsAddOnLoaded(a.folder) then names[#names + 1] = a.name end
  end
  return names
end

local function wanted()
  local m = Professions.Module
  return m.enabled and db().enabled == true and not ns.Integrations:IsSafeMode() and #FishAlerts:OtherAddons() == 0
end

-- Says or plays one alert: "catch", "escape", "recast".
function FishAlerts:Alert(kind)
  if db()[kind] == false then return end
  self.last = kind
  if db().voice and Compat.SpeakText(L["FISH_ALERT_SAY_" .. kind:upper()]) then return end
  Compat.PlaySound(FishAlerts.SOUNDS[kind])
end

local function cancel(t)
  if t then t:Cancel() end
  return nil
end

local function onStart(_, _, spellID)
  if not Professions.Fishing:IsFishingCast(spellID) then return end
  stopTimer, recastTimer = cancel(stopTimer), cancel(recastTimer)
end

local function onStop(_, _, spellID)
  if not Professions.Fishing:IsFishingCast(spellID) then return end
  local stoppedAt = GetTime()
  stopTimer = cancel(stopTimer)
  stopTimer = C_Timer.NewTimer(FishAlerts.ESCAPE, function()
    stopTimer = nil
    if caughtAt < stoppedAt - 0.5 then FishAlerts:Alert("escape") end
  end)
  local wait = tonumber(db().recast) or 0
  recastTimer = cancel(recastTimer)
  if wait > 0 then
    recastTimer = C_Timer.NewTimer(wait, function()
      recastTimer = nil
      FishAlerts:Alert("recast")
    end)
  end
end

local function onLoot()
  if not Compat.IsFishingLoot() then return end
  if GetTime() - caughtAt < 2 then return end -- LOOT_READY and LOOT_OPENED: once
  caughtAt = GetTime()
  FishAlerts:Alert("catch")
end

function FishAlerts:Refresh()
  if wanted() and not running then
    running = true
    Events:OnUnit("UNIT_SPELLCAST_CHANNEL_START", "player", onStart, OWNER)
    Events:OnUnit("UNIT_SPELLCAST_CHANNEL_STOP", "player", onStop, OWNER)
    Events:On("LOOT_READY", onLoot, OWNER)
    Events:On("LOOT_OPENED", onLoot, OWNER)
  elseif not wanted() and running then
    running = false
    Events:OffAll(OWNER)
    stopTimer, recastTimer = cancel(stopTimer), cancel(recastTimer)
  end
end

function FishAlerts:IsRunning() return running end
