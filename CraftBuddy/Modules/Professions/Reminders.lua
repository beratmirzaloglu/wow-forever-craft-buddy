-- Two profession reminders (docs/26 §11 #1, C5-1, C5-2), each a switch, off by default:
--   professions.cooldowns  a toast once when one of this character's recipe cooldowns is ready (Mooncloth,
--                          transmutes …; read when the profession window opens, Services/Characters)
--   professions.rankCap    a toast once per rank when a profession reaches its rank's cap: learn the next rank
-- The profession page's band and the sidebar's warning colour show the cap without any switch.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, pairs, type, time = ipairs, pairs, type, time

local Professions = ns.Modules.Professions
local Logic = Professions.Logic
local Reminders = {}
Professions.Reminders = Reminders

Reminders.TICK = 60
local OWNER = "Professions.Reminders"
local ticker
local capListening = false

local function db() return Professions.Module.db end
local function cooldownsOn()
  local m = Professions.Module
  return m.enabled and db().cooldowns.enabled == true and not ns.Integrations:IsSafeMode()
end
local function capOn()
  local m = Professions.Module
  return m.enabled and db().rankCap.enabled == true and not ns.Integrations:IsSafeMode()
end

-- Cooldowns ready now that were not told yet (pure): cooldowns = { [spell] = { ready, told } }.
function Reminders.Ready(cooldowns, now)
  local out = {}
  for spell, cd in pairs(cooldowns or {}) do
    if type(cd) == "table" and cd.ready and cd.ready <= now and cd.told ~= cd.ready then out[#out + 1] = spell end
  end
  table.sort(out)
  return out
end

function Reminders:CheckCooldowns()
  local me = ns.Services.Characters:Me()
  if not me then return end
  for _, spell in ipairs(Reminders.Ready(me.cooldowns, time())) do
    local cd = me.cooldowns[spell]
    cd.told = cd.ready
    ns.UI.Toast:Show({ key = "professions.cooldowns", icon = Compat.GetSpellIcon(spell) or "clock",
      title = L.COOLDOWN_READY_TITLE, text = L:F("COOLDOWN_READY_TEXT", { name = cd.name or Compat.GetSpellName(spell) or "?" }) })
  end
end

-- Professions at their rank's cap that were not told for that cap yet: { { key, max } }.
function Reminders.AtCap(professions, told)
  local out = {}
  for _, p in ipairs(professions or {}) do
    if p.rank and p.max and p.rank >= p.max and p.max < Logic.SKILL_TOP and (told or {})[p.key] ~= p.max then
      out[#out + 1] = p
    end
  end
  return out
end

function Reminders:CheckCaps()
  local told = db().rankCap.told
  for _, p in ipairs(Reminders.AtCap(ns.Services.Player:GetProfessions(), told)) do
    told[p.key] = p.max
    local key = p.key
    ns.UI.Toast:Show({ key = "professions.rankCap", icon = "star", title = L:F("RANKCAP_TITLE", { profession = L:Term("PROF_" .. key) }),
      text = L:F("RANKCAP_TEXT", { max = p.max, rank = L:Term(Logic.RANK_KEYS[p.max] or "RANK_ARTISAN") }),
      action = { textKey = "ACTION_OPEN", onClick = function() ns.UI.MainFrame:Open("Prof:" .. key) end } })
  end
end

function Reminders:Refresh()
  if cooldownsOn() then
    ns.Services.Characters:Use(OWNER)
    if not ticker then
      ticker = C_Timer.NewTicker(Reminders.TICK, function() Util.SafeCallAs("professions:cooldowns", Reminders.CheckCooldowns, Reminders) end)
    end
  else
    ns.Services.Characters:Release(OWNER)
    if ticker then ticker:Cancel(); ticker = nil end
  end
  if capOn() and not capListening then
    capListening = true
    ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", function(field)
      if field == "professions" then Util.SafeCallAs("professions:rankcap", Reminders.CheckCaps, Reminders) end
    end, OWNER)
    Reminders:CheckCaps()
  elseif not capOn() and capListening then
    capListening = false
    ns.Bus:UnlistenAll(OWNER)
  end
end

function Reminders:State() return { ticking = ticker ~= nil, caps = capListening } end
