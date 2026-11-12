-- Pure rules of the threat meter (docs/19-FEATURE-THREAT.md): which mob, which rows in what order,
-- how alarming the player's own threat is, and when the meter shows. No WoW API: every input is a
-- parameter (tests/threat_spec.lua).
local ADDON_NAME, ns = ...

local ipairs, type, tonumber = ipairs, type, tonumber
local math_floor, math_max, math_min, table_sort = math.floor, math.max, math.min, table.sort

ns.Modules.Threat = ns.Modules.Threat or {}
local Logic = {}
ns.Modules.Threat.Logic = Logic

-- The mob whose threat table is shown: the target when the player can attack it, else what the
-- target is fighting (a healer who targets the tank). s = { target, targetTarget }: attackable.
function Logic.Source(s)
  if s.target then return "target" end
  if s.targetTarget then return "targettarget" end
  return nil
end

-- Rows in meter order: most threat first (the one tanking first on a tie), at most `max` rows.
-- The player's own row always shows: when it would fall below the last row it takes that place
-- with its real rank (as damage meters do).
--   entries = { { unit, name, class, tanking, scaled, raw, value, isPlayer } }
--   -> rows = { { rank, entry } }
function Logic.Rows(entries, max)
  local list = {}
  for _, e in ipairs(entries) do
    if type(e.scaled) == "number" then list[#list + 1] = e end
  end
  table_sort(list, function(a, b)
    local va, vb = a.value or 0, b.value or 0
    if va ~= vb then return va > vb end
    if (a.tanking == true) ~= (b.tanking == true) then return a.tanking == true end
    if a.scaled ~= b.scaled then return a.scaled > b.scaled end
    return (a.name or "") < (b.name or "")
  end)
  max = math_max(1, tonumber(max) or 5)
  local rows, playerShown, playerAt = {}, false, nil
  for i, e in ipairs(list) do
    if e.isPlayer then playerAt = i end
    if i <= max then
      rows[#rows + 1] = { rank = i, entry = e }
      if e.isPlayer then playerShown = true end
    end
  end
  if playerAt and not playerShown then rows[max] = { rank = playerAt, entry = list[playerAt] } end
  return rows
end

-- The other mobs of the fight (game test, 2026-10-23: a tank sees only the target's table, so a
-- mob behind it turning to the healer went unseen). Each comes with its alert: "danger" when it
-- attacks the player and the player is not the tank, "warning" when it attacks a group member who
-- is not a tank (a loose mob), nil while a tank has it. Worst first, then the player's threat on
-- it, at most `max`.
--   mobs = { { name, target, onPlayer, onTank, scaled (the player's, or nil) } }
--   -> { { mob, alert } }
function Logic.MobRows(mobs, playerTank, max)
  local list = {}
  for _, mob in ipairs(mobs or {}) do
    local alert
    if mob.onPlayer then
      if not playerTank then alert = "danger" end
    elseif not mob.onTank then
      alert = "warning"
    end
    list[#list + 1] = { mob = mob, alert = alert }
  end
  local weight = { danger = 2, warning = 1 }
  table_sort(list, function(a, b)
    local wa, wb = weight[a.alert] or 0, weight[b.alert] or 0
    if wa ~= wb then return wa > wb end
    local sa, sb = a.mob.scaled or -1, b.mob.scaled or -1
    if sa ~= sb then return sa > sb end
    return (a.mob.name or "") < (b.mob.name or "")
  end)
  for i = #list, math_max(0, tonumber(max) or 3) + 1, -1 do list[i] = nil end
  return list
end

-- Who counts as a tank: the role the group finder gave, or, without roles, whoever tanks the mob
-- the meter shows. role: "TANK" | "HEALER" | "DAMAGER" | "NONE" | nil.
function Logic.IsTank(role, tanksShownMob)
  if role == "TANK" then return true end
  if role == nil or role == "NONE" then return tanksShownMob == true end
  return false
end

-- The share of the bar a row fills, 0–1: its threat against what pulls aggro (the one tanking is full).
function Logic.Fill(entry)
  if entry.tanking then return 1 end
  return math_max(0, math_min(1, (tonumber(entry.scaled) or 0) / 100))
end

-- How alarming the player's own threat is: nil (fine, or tanking), "warning" from `at` percent of
-- what pulls aggro, "danger" from 100.
function Logic.Level(entry, at)
  if not entry or entry.tanking or type(entry.scaled) ~= "number" then return nil end
  if entry.scaled >= 100 then return "danger" end
  if entry.scaled >= (tonumber(at) or 90) then return "warning" end
  return nil
end

-- Whether a warning sounds now: the level rose to warning or danger since the last look. The
-- sound waits until the threat drops back below the line before it can play again.
function Logic.ShouldSound(previous, level)
  if not level then return false end
  if level == "danger" then return previous ~= "danger" end
  return previous == nil
end

-- Whether the meter shows. s = { module, enabled, safeMode, showWhen ("combat" | "always"),
-- inCombat, preview }.
function Logic.Visible(s)
  if not s.module or s.safeMode then return false end
  if s.preview then return true end
  if not s.enabled then return false end
  return s.showWhen == "always" or s.inCombat == true
end

-- Threat as the client keeps it (hundredths) to show: 123456 -> 1234.
function Logic.ThreatPoints(value)
  return math_floor((tonumber(value) or 0) / 100 + 0.5)
end

-- Sample rows for the preview: a tank, the player close behind, a few more.
--   classes: the player's class first, then any order.
function Logic.Sample(playerName, playerClass)
  return {
    { name = "Thrall", class = "WARRIOR", tanking = true, scaled = 100, raw = 100, value = 520000 },
    { name = playerName, class = playerClass, isPlayer = true, scaled = 92, raw = 101, value = 494000 },
    { name = "Jaina", class = "MAGE", scaled = 64, raw = 83, value = 431000 },
    { name = "Anduin", class = "PRIEST", scaled = 41, raw = 45, value = 234000 },
    { name = "Rexxar", class = "HUNTER", scaled = 33, raw = 43, value = 223000 },
    { name = "Valeera", class = "ROGUE", scaled = 18, raw = 20, value = 104000 },
  }
end

-- Sample other mobs for the preview: one loose on the healer, one the tank holds.
function Logic.SampleMobs()
  return {
    { name = "Defias Pillager", target = "Anduin", targetClass = "PRIEST", onTank = false, scaled = 71 },
    { name = "Defias Miner", target = "Thrall", targetClass = "WARRIOR", onTank = true, scaled = 38 },
  }
end
