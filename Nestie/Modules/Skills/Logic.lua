-- Pure rules of the missing buff reminder (docs/17-FEATURE-SKILLS.md §Mantık): which buffs are on,
-- whether an aura covers a buff, what is missing or about to run out, and when the reminder shows.
-- No WoW API: every input is a parameter (tests/skills_spec.lua).
local ADDON_NAME, ns = ...

local ipairs, math_floor, table_sort, table_remove = ipairs, math.floor, table.sort, table.remove

ns.Modules.Skills = ns.Modules.Skills or {}
local Logic = {}
ns.Modules.Skills.Logic = Logic

-- Settings key of one kind of one buff: "self:ARCANE_INTELLECT", "group:…", "weapon:…", "track:FIND_HERBS".
function Logic.Key(kind, id)
  return kind .. ":" .. id
end

-- Whether a kind of a buff is switched on: the player's choice, else the data's default (entries
-- with off = true start off).
function Logic.IsOn(choices, kind, def)
  local choice = choices and choices[Logic.Key(kind, def.id)]
  if choice ~= nil then return choice == true end
  return not def.off
end

-- Spell IDs and client names an aura may carry to count for a buff: { ids = {}, names = {} }.
-- nameOf(spellID) -> the client's name or nil (names keep matching when Forever changed an ID).
function Logic.Matcher(def, nameOf)
  local m = { ids = {}, names = {} }
  for _, list in ipairs({ def.spells or {}, def.also or {} }) do
    for _, id in ipairs(list) do
      m.ids[id] = true
      local name = nameOf and nameOf(id)
      if name then m.names[name] = true end
    end
  end
  return m
end

-- The matching aura that lasts longest (no end beats any end), or nil.
--   auras = { { spellId, name, expires } }, expires 0 for no end
function Logic.FindAura(auras, matcher)
  local best
  for _, a in ipairs(auras or {}) do
    if (a.spellId and matcher.ids[a.spellId]) or (a.name and matcher.names[a.name]) then
      if not best or (best.expires ~= 0 and (a.expires == 0 or a.expires > best.expires)) then best = a end
    end
  end
  return best
end

-- Whether a tracking ability is on (P30-6): true when one of the minimap's tracking types it matches is active,
-- false when none is, nil without the tracking list.
--   list = { { spellID, name, active } } (Compat.GetTrackingSpells)
function Logic.Tracking(list, matcher)
  if not list then return nil end
  for _, t in ipairs(list) do
    if t.active and ((t.spellID and matcher.ids[t.spellID]) or (t.name and matcher.names[t.name])) then return true end
  end
  return false
end

-- Seconds left on an aura, nil without an end.
local function left(aura, now)
  if not aura.expires or aura.expires == 0 then return nil end
  return aura.expires - now
end

-- What to show, in order: weapon enchants, the player's own buffs, tracking abilities that are off, buffs
-- missing in the group, the buffs added by hand.
--   defs  = the class's entries (Data.Buffs)
--   state = { now, known = { [id] = true }, matchers = { [id] = Matcher }, player = auras,
--             members = { { auras, usesMana } } (reachable members only; nil when alone),
--             weapon = { main = { has, remaining, isWeapon }, off = { … } } (nil: not known now),
--             tracking = { { spellID, name, active } } (nil: no tracking list) }
--   opts  = { choices, expiring (seconds; 0 = only missing), custom = { { key, matcher } } }
-- -> { { key, def | custom, kind = "weapon" | "self" | "track" | "group" | "custom", reason = "missing" |
--        "expiring", remaining, count, hand = "main" | "off" } }
-- A tracking ability counts as on when the tracking list says so or an aura of it is on the player; without
-- the list and without the aura it is not known, and nothing shows for it.
-- A buff missing on the player and in the group shows once, with the group's count.
function Logic.Missing(defs, state, opts)
  local out, byId = {}, {}
  local now, expiring, choices = state.now or 0, opts.expiring or 0, opts.choices or {}
  local function soon(remaining)
    return expiring > 0 and remaining ~= nil and remaining < expiring
  end

  for _, def in ipairs(defs) do
    if def.weapon and state.known[def.id] and Logic.IsOn(choices, "weapon", def) then
      for _, hand in ipairs(def.hands == "both" and { "main", "off" } or { "main" }) do
        local w = state.weapon and state.weapon[hand]
        if w and w.isWeapon and (not w.has or soon(w.remaining)) then
          out[#out + 1] = {
            key = Logic.Key("weapon", def.id) .. ":" .. hand, def = def, kind = "weapon", hand = hand,
            reason = w.has and "expiring" or "missing", remaining = w.has and w.remaining or nil,
          }
        end
      end
    end
  end

  for _, def in ipairs(defs) do
    if def.self and state.known[def.id] and Logic.IsOn(choices, "self", def) then
      local aura = Logic.FindAura(state.player, state.matchers[def.id])
      local entry
      if not aura then
        entry = { key = Logic.Key("self", def.id), def = def, kind = "self", reason = "missing" }
      elseif soon(left(aura, now)) then
        entry = { key = Logic.Key("self", def.id), def = def, kind = "self", reason = "expiring", remaining = left(aura, now) }
      end
      if entry then
        out[#out + 1] = entry
        byId[def.id] = entry
      end
    end
  end

  for _, def in ipairs(defs) do
    if def.track and state.known[def.id] and Logic.IsOn(choices, "track", def) then
      local m = state.matchers[def.id]
      local on = Logic.Tracking(state.tracking, m)
      if on ~= true and Logic.FindAura(state.player, m) then on = true end
      if on == false then
        out[#out + 1] = { key = Logic.Key("track", def.id), def = def, kind = "track", reason = "missing" }
      end
    end
  end

  if state.members and #state.members > 0 then
    for _, def in ipairs(defs) do
      if def.group and state.known[def.id] and Logic.IsOn(choices, "group", def) then
        local count = 0
        for _, member in ipairs(state.members) do
          if (not def.manaOnly or member.usesMana) and not Logic.FindAura(member.auras, state.matchers[def.id]) then
            count = count + 1
          end
        end
        if count > 0 then
          local entry = byId[def.id]
          if entry then
            entry.count = count
          else
            out[#out + 1] = { key = Logic.Key("group", def.id), def = def, kind = "group", reason = "missing", count = count }
          end
        end
      end
    end
  end

  for _, custom in ipairs(opts.custom or {}) do
    local aura = Logic.FindAura(state.player, custom.matcher)
    if not aura then
      out[#out + 1] = { key = custom.key, custom = custom, kind = "custom", reason = "missing" }
    elseif soon(left(aura, now)) then
      out[#out + 1] = { key = custom.key, custom = custom, kind = "custom", reason = "expiring", remaining = left(aura, now) }
    end
  end
  return out
end

-- The keys a spell the player just cast may settle (P30-7): the own buff or tracking it is, the main hand's imbue
-- it puts on (a shaman's Rockbiter Weapon) and the buffs added by hand it casts (an elixir's spell). A group buff
-- cast on someone is not one of them (who got it is not known), nor an entry for both hands (which one is not).
--   spellID, name: the cast (name: the client's, may be nil); defs, matchers as for Missing; custom as for Missing
-- -> { [key] = true }
function Logic.CastKeys(spellID, name, defs, matchers, custom)
  local keys = {}
  local function hit(m)
    return m and ((spellID and m.ids[spellID]) or (name and m.names[name])) and true or false
  end
  for _, def in ipairs(defs) do
    if hit(matchers[def.id]) then
      if def.self then keys[Logic.Key("self", def.id)] = true end
      if def.track then keys[Logic.Key("track", def.id)] = true end
      if def.weapon and def.hands ~= "both" then keys[Logic.Key("weapon", def.id) .. ":main"] = true end
    end
  end
  for _, c in ipairs(custom or {}) do
    if hit(c.matcher) then keys[c.key] = true end
  end
  return keys
end

-- The spell a cast was most likely for when the client hid the cast's spell ID (P30-7): the newest press within
-- `window` seconds, taken out of the list so one press settles one cast. Older presses are dropped.
--   pressed = { { spellID, name, at } } oldest first (changed in place) -> the press or nil
function Logic.TakePress(pressed, now, window)
  local found
  for i = #pressed, 1, -1 do
    local p = pressed[i]
    if now - (p.at or 0) > window then
      table_remove(pressed, i)
    elseif not found then
      found = table_remove(pressed, i)
    end
  end
  return found
end

local KIND_RANK = { weapon = 1, self = 2, track = 3, group = 4, custom = 5 }

-- The list to show after a read the client hid part of (secret auras in combat, ADR-023, P30-7). What the hidden
-- part decides keeps what the last list said: an own buff or one added by hand stays only while the read does not
-- find it (it is in fresh) and it was not cast since (casts[key]); so a buff cast in combat goes at once, and
-- nothing new shows up from a hidden aura. A group buff keeps the last count unless every member could be read.
-- Weapon enchants and tracking come fresh while they could be read.
--   last, fresh: lists from Missing (the shown one, the one of this read); casts = { [key] = true }
--   readable = { weapon = bool, group = bool, track = bool }
-- -> the list in Missing's order
function Logic.Settle(last, fresh, casts, readable)
  casts, readable = casts or {}, readable or {}
  local freshByKey = {}
  for _, e in ipairs(fresh) do freshByKey[e.key] = e end
  local out, seen = {}, {}
  local function add(e)
    if e and not seen[e.key] then
      seen[e.key] = true
      out[#out + 1] = e
    end
  end
  local function fromFresh(kind) return readable[kind] == true end
  for _, e in ipairs(fresh) do
    if (e.kind == "weapon" or e.kind == "track" or e.kind == "group") and fromFresh(e.kind) then add(e) end
  end
  for _, e in ipairs(last or {}) do
    if e.kind == "self" or e.kind == "custom" then
      if freshByKey[e.key] and not casts[e.key] then add(e) end
    elseif (e.kind == "track" or e.kind == "weapon") and not fromFresh(e.kind) then
      if not casts[e.key] then add(e) end
    elseif not fromFresh(e.kind) then
      add(e)
    end
  end
  local rank = {}
  for i, e in ipairs(out) do rank[e] = (KIND_RANK[e.kind] or 9) * 10000 + i end
  table_sort(out, function(a, b) return rank[a] < rank[b] end)
  return out
end

-- Whether the reminder shows. s = { enabled, safeMode, dead, taxi, vehicle, combat, mounted,
-- resting, inCombat (allowed), whileMounted, whileResting }
function Logic.Shown(s)
  if not s.enabled or s.safeMode or s.dead or s.taxi or s.vehicle then return false end
  if s.combat and not s.inCombat then return false end
  if s.mounted and not s.whileMounted then return false end
  if s.resting and not s.whileResting then return false end
  return true
end

-- Time left under an icon: "4m" from a minute, "45s" below. minutes / seconds: locale formats with {n}.
function Logic.Remaining(seconds, F)
  if not seconds then return nil end
  if seconds >= 60 then return F("BUFFS_MINUTES", math_floor(seconds / 60)) end
  return F("BUFFS_SECONDS", math_floor(seconds > 0 and seconds or 0))
end
