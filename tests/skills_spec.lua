-- Modules/Skills (P12-10, P30-6, P30-7, docs/17-FEATURE-SKILLS.md): the pure rules of the missing buff
-- reminder, then the module and the icon row against a fake client: own, group, weapon and hand-added
-- buffs, tracking abilities, time left, buffs cast while combat hides the auras, the conditions that hide
-- the row, choices per character, editing the position, /nestie buffs and /nestie debug buffs.

local Logic
do
  local env = T.WoW.NewEnv()
  Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.Skills.Logic
end

local AI = { id = "AI", class = "MAGE", self = true, group = true, manaOnly = true, spells = { 1459, 10157 }, also = { 23028 } }
local ARMOR = { id = "ARMOR", class = "MAGE", self = true, spells = { 168, 7302 } }
local DAMPEN = { id = "DAMPEN", class = "MAGE", self = true, off = true, spells = { 604 } }
local BLESSING = { id = "BLESSING", class = "PALADIN", group = true, spells = { 19740 } }
local POISON = { id = "POISON", class = "ROGUE", weapon = true, hands = "both", spells = { 2842 }, icon = "x" }
local IMBUE = { id = "IMBUE", class = "SHAMAN", weapon = true, hands = "main", spells = { 8017 }, icon = "y" }

local NAMES = { [1459] = "Arcane Intellect", [10157] = "Arcane Intellect", [23028] = "Arcane Brilliance", [168] = "Frost Armor" }
local function nameOf(id) return NAMES[id] end

local function aura(spellId, expires, name) return { spellId = spellId, name = name or NAMES[spellId], expires = expires or 0 } end

local function state(fields)
  local s = { now = 100, known = { AI = true, ARMOR = true, DAMPEN = true, BLESSING = true, POISON = true, IMBUE = true }, matchers = {}, player = {} }
  for _, def in ipairs({ AI, ARMOR, DAMPEN, BLESSING, POISON, IMBUE }) do s.matchers[def.id] = Logic.Matcher(def, nameOf) end
  for k, v in pairs(fields or {}) do s[k] = v end
  return s
end

local function keys(list)
  local out = {}
  for i, e in ipairs(list) do
    out[i] = e.key .. ":" .. e.reason .. (e.count and (":" .. e.count) or "") .. (e.remaining and (":" .. e.remaining) or "")
  end
  return out
end

describe("Skills.Logic.IsOn and FindAura", function()
  it("follows the player's choice, else the data's default", function()
    expect({ Logic.IsOn({}, "self", AI), Logic.IsOn({}, "self", DAMPEN) }).toEqual({ true, false })
    expect({ Logic.IsOn({ ["self:AI"] = false }, "self", AI), Logic.IsOn({ ["self:DAMPEN"] = true }, "self", DAMPEN) }).toEqual({ false, true })
    expect(Logic.IsOn({ ["self:AI"] = false }, "group", AI)).toBe(true)
  end)

  it("matches by spell ID, by the client's name, and keeps the longest", function()
    local m = Logic.Matcher(AI, nameOf)
    expect(Logic.FindAura({ aura(10157, 500) }, m).spellId).toBe(10157)
    expect(Logic.FindAura({ aura(23028, 500) }, m).spellId).toBe(23028) -- Arcane Brilliance counts
    expect(Logic.FindAura({ aura(99999, 500, "Arcane Intellect") }, m).spellId).toBe(99999) -- an ID Forever changed
    expect(Logic.FindAura({ aura(1459, 300), aura(10157, 900) }, m).expires).toBe(900)
    expect(Logic.FindAura({ aura(1459, 300), aura(10157, 0) }, m).expires).toBe(0)
    expect(Logic.FindAura({ aura(168, 300) }, m)).toBeNil()
  end)
end)

describe("Skills.Logic.Missing", function()
  local opts = { expiring = 120 }

  it("lists own buffs that are missing or running out, unknown and switched-off ones left out", function()
    local s = state({ player = { aura(10157, 160) } })
    expect(keys(Logic.Missing({ AI, ARMOR, DAMPEN }, s, opts))).toEqual({ "self:AI:expiring:60", "self:ARMOR:missing" })
    expect(keys(Logic.Missing({ AI, ARMOR }, s, { expiring = 0 }))).toEqual({ "self:ARMOR:missing" })
    s.known.ARMOR = nil
    expect(keys(Logic.Missing({ AI, ARMOR }, s, { expiring = 0, choices = {} }))).toEqual({})
    expect(keys(Logic.Missing({ DAMPEN }, s, { choices = { ["self:DAMPEN"] = true } }))).toEqual({ "self:DAMPEN:missing" })
  end)

  it("counts group members missing a group buff, mana users only when it asks", function()
    local s = state({ player = { aura(10157, 0), aura(168, 0) }, members = {
      { auras = {}, usesMana = true }, { auras = { aura(23028, 0) }, usesMana = true }, { auras = {}, usesMana = false },
    } })
    expect(keys(Logic.Missing({ AI, ARMOR }, s, opts))).toEqual({ "group:AI:missing:1" })
    s.player = { aura(168, 0) }
    expect(keys(Logic.Missing({ AI, ARMOR }, s, opts))).toEqual({ "self:AI:missing:1" }) -- one icon with the count
    expect(keys(Logic.Missing({ BLESSING }, state({ members = { { auras = {} }, { auras = {} } } }), opts)))
      .toEqual({ "group:BLESSING:missing:2" })
    expect(keys(Logic.Missing({ BLESSING }, state(), opts))).toEqual({}) -- alone
  end)

  it("checks weapon enchants per hand, weapons only", function()
    local weapon = { main = { has = false, isWeapon = true }, off = { has = true, remaining = 90, isWeapon = true } }
    expect(keys(Logic.Missing({ POISON }, state({ weapon = weapon }), opts))).toEqual({ "weapon:POISON:main:missing", "weapon:POISON:off:expiring:90" })
    weapon.off.isWeapon = false -- a shield
    expect(keys(Logic.Missing({ POISON, IMBUE }, state({ weapon = weapon }), opts))).toEqual({ "weapon:POISON:main:missing", "weapon:IMBUE:main:missing" })
    local list = Logic.Missing({ POISON }, state({ weapon = weapon }), opts)
    expect(list[1].hand).toBe("main")
  end)

  it("puts weapon, own, group and hand-added buffs in that order", function()
    local custom = { key = "item:13452", matcher = { ids = { [17538] = true }, names = {} } }
    local s = state({ weapon = { main = { has = false, isWeapon = true }, off = {} }, members = { { auras = {}, usesMana = true } } })
    expect(keys(Logic.Missing({ BLESSING, ARMOR, POISON }, s, { expiring = 0, custom = { custom } })))
      .toEqual({ "weapon:POISON:main:missing", "self:ARMOR:missing", "group:BLESSING:missing:1", "item:13452:missing" })
    s.player = { aura(17538, 230) }
    expect(keys(Logic.Missing({}, s, { expiring = 120, custom = { custom } }))).toEqual({})
    s.player = { aura(17538, 210) }
    expect(keys(Logic.Missing({}, s, { expiring = 120, custom = { custom } }))).toEqual({ "item:13452:expiring:110" })
  end)
end)

describe("Skills.Logic tracking abilities (P30-6)", function()
  local HERBS = { id = "HERBS", track = true, spells = { 2383 } }
  local ORE = { id = "ORE", track = true, spells = { 2580 } }
  local TRACK_NAMES = { [2383] = "Find Herbs", [2580] = "Find Minerals" }
  local function trackState(fields)
    local st = { now = 0, known = { HERBS = true, ORE = true }, player = {}, matchers = {
      HERBS = Logic.Matcher(HERBS, function(id) return TRACK_NAMES[id] end),
      ORE = Logic.Matcher(ORE, function(id) return TRACK_NAMES[id] end) } }
    for k, v in pairs(fields or {}) do st[k] = v end
    return st
  end

  it("tells on, off and not known from the tracking list", function()
    local m = trackState().matchers.HERBS
    expect(Logic.Tracking(nil, m)).toBeNil()
    expect(Logic.Tracking({ { spellID = 2383, name = "Find Herbs", active = false } }, m)).toBe(false)
    expect(Logic.Tracking({ { spellID = 2383, active = true } }, m)).toBe(true)
    expect(Logic.Tracking({ { name = "Find Herbs", active = true } }, m)).toBe(true) -- by the client's name
    expect(Logic.Tracking({ { spellID = 2580, active = true } }, m)).toBe(false)
  end)

  it("reminds of a tracking ability that is off, after the own buffs and before the group's", function()
    local list = { { spellID = 2383, active = false }, { spellID = 2580, active = true } }
    local out = Logic.Missing({ HERBS, ORE, ARMOR, AI }, trackState({
      tracking = list, known = { HERBS = true, ORE = true, ARMOR = true, AI = true },
      matchers = { HERBS = Logic.Matcher(HERBS), ORE = Logic.Matcher(ORE), ARMOR = Logic.Matcher(ARMOR, nameOf),
        AI = Logic.Matcher(AI, nameOf) }, members = { { auras = {}, usesMana = true } }, player = { aura(1459) } }), {})
    expect(keys(out)).toEqual({ "self:ARMOR:missing", "track:HERBS:missing", "group:AI:missing:1" })
    expect(out[2].kind).toBe("track")
  end)

  it("follows the choices, leaves unknown ones out and says nothing without the list or an aura", function()
    local list = { { spellID = 2383, active = false }, { spellID = 2580, active = false } }
    expect(keys(Logic.Missing({ HERBS, ORE }, trackState({ tracking = list }), { choices = { ["track:ORE"] = false } })))
      .toEqual({ "track:HERBS:missing" })
    expect(keys(Logic.Missing({ HERBS, ORE }, trackState({ tracking = list, known = { ORE = true } }), {})))
      .toEqual({ "track:ORE:missing" })
    expect(Logic.Missing({ HERBS, ORE }, trackState(), {})).toEqual({}) -- no tracking list: not known
    -- a client where tracking is an aura on the player counts it too
    expect(keys(Logic.Missing({ HERBS, ORE }, trackState({ tracking = list, player = { aura(2383, 0, "Find Herbs") } }), {})))
      .toEqual({ "track:ORE:missing" })
  end)
end)

describe("Skills.Logic.CastKeys and Settle (P30-7)", function()
  local ELIXIR = { key = "item:13452", matcher = { ids = { [17538] = true }, names = {} } }

  it("names the own buffs, tracking and hand-added buffs a cast settles, never a group's", function()
    local matchers = { AI = Logic.Matcher(AI, nameOf), ARMOR = Logic.Matcher(ARMOR, nameOf), BLESSING = Logic.Matcher(BLESSING) }
    expect(Logic.CastKeys(10157, "Arcane Intellect", { AI, ARMOR, BLESSING }, matchers, { ELIXIR })).toEqual({ ["self:AI"] = true })
    expect(Logic.CastKeys(99999, "Frost Armor", { AI, ARMOR }, matchers, {})).toEqual({ ["self:ARMOR"] = true }) -- by name
    expect(Logic.CastKeys(19740, nil, { BLESSING }, matchers, {})).toEqual({})
    expect(Logic.CastKeys(17538, nil, { AI }, matchers, { ELIXIR })).toEqual({ ["item:13452"] = true })
    expect(Logic.CastKeys(nil, nil, { AI }, matchers, { ELIXIR })).toEqual({})
  end)

  it("keeps the last list through a hidden read, less what was cast and what the read found", function()
    local last = {
      { key = "weapon:IMBUE:main", kind = "weapon", reason = "missing" },
      { key = "self:ARMOR", kind = "self", reason = "missing" },
      { key = "self:AI", kind = "self", reason = "expiring", remaining = 50 },
      { key = "group:BLESSING", kind = "group", reason = "missing", count = 2 },
      { key = "item:13452", kind = "custom", reason = "missing" },
    }
    -- the read hides everything: every own buff looks missing, the weapon reads as enchanted now
    local fresh = {
      { key = "self:ARMOR", kind = "self", reason = "missing" }, { key = "self:AI", kind = "self", reason = "missing" },
      { key = "self:DAMPEN", kind = "self", reason = "missing" }, { key = "item:13452", kind = "custom", reason = "missing" },
    }
    local out = Logic.Settle(last, fresh, { ["self:ARMOR"] = true }, { weapon = true, group = false, track = true })
    expect(keys(out)).toEqual({ "self:AI:expiring:50", "group:BLESSING:missing:2", "item:13452:missing" })
    -- the weapon could not be read either: its last entry stays; the elixir was found in what could be read
    out = Logic.Settle(last, { fresh[1], fresh[2] }, {}, { weapon = false, group = false, track = true })
    expect(keys(out)).toEqual({ "weapon:IMBUE:main:missing", "self:ARMOR:missing", "self:AI:expiring:50", "group:BLESSING:missing:2" })
  end)

  it("takes the group and the tracking fresh while they could be read", function()
    local last = { { key = "group:BLESSING", kind = "group", reason = "missing", count = 2 },
      { key = "track:HERBS", kind = "track", reason = "missing" } }
    local fresh = { { key = "track:ORE", kind = "track", reason = "missing" },
      { key = "group:BLESSING", kind = "group", reason = "missing", count = 1 } }
    expect(keys(Logic.Settle(last, fresh, {}, { group = true, track = true })))
      .toEqual({ "track:ORE:missing", "group:BLESSING:missing:1" })
    expect(keys(Logic.Settle(last, fresh, { ["track:HERBS"] = true }, { group = false, track = false })))
      .toEqual({ "group:BLESSING:missing:2" })
  end)

  it("settles the main hand's imbue a cast puts on, never one for both hands", function()
    local IMBUE = { id = "IMBUE", weapon = true, hands = "main", spells = { 8017 } }
    local POISON = { id = "POISON", weapon = true, hands = "both", spells = { 8679 } }
    local matchers = { IMBUE = Logic.Matcher(IMBUE), POISON = Logic.Matcher(POISON) }
    expect(Logic.CastKeys(8017, nil, { IMBUE, POISON }, matchers, {})).toEqual({ ["weapon:IMBUE:main"] = true })
    expect(Logic.CastKeys(8679, nil, { IMBUE, POISON }, matchers, {})).toEqual({})
    local last = { { key = "weapon:IMBUE:main", kind = "weapon", reason = "missing" } }
    expect(keys(Logic.Settle(last, {}, { ["weapon:IMBUE:main"] = true }, { weapon = false }))).toEqual({})
  end)

  it("takes the newest press of the last moment for a hidden cast, once, and forgets old ones", function()
    local pressed = { { spellID = 1, at = 10 }, { spellID = 2, at = 19.5 }, { spellID = 3, at = 19.8 } }
    expect(Logic.TakePress(pressed, 20, 1).spellID).toBe(3)
    expect(Logic.TakePress(pressed, 20, 1).spellID).toBe(2)
    expect(Logic.TakePress(pressed, 20, 1)).toBeNil()
    expect(#pressed).toBe(0) -- the one from 10 s ago went too
  end)
end)

describe("Skills.Logic.Shown and Remaining", function()
  it("hides when dead, on a taxi, in a vehicle, and by the player's conditions", function()
    local base = { enabled = true, whileResting = true }
    expect(Logic.Shown(base)).toBe(true)
    for _, k in ipairs({ "safeMode", "dead", "taxi", "vehicle" }) do
      local s = { enabled = true, whileResting = true }
      s[k] = true
      expect(Logic.Shown(s)).toBe(false)
    end
    expect(Logic.Shown({ enabled = true, combat = true })).toBe(false)
    expect(Logic.Shown({ enabled = true, combat = true, inCombat = true })).toBe(true)
    expect(Logic.Shown({ enabled = true, mounted = true })).toBe(false)
    expect(Logic.Shown({ enabled = true, resting = true })).toBe(false)
    expect(Logic.Shown({ enabled = true, resting = true, whileResting = true })).toBe(true)
    expect(Logic.Shown({ enabled = false })).toBe(false)
  end)

  it("writes time left in minutes from a minute, seconds below", function()
    local F = function(key, n) return key .. "=" .. n end
    expect({ Logic.Remaining(250, F), Logic.Remaining(59.6, F), Logic.Remaining(-1, F), Logic.Remaining(nil, F) })
      .toEqual({ "BUFFS_MINUTES=4", "BUFFS_SECONDS=59", "BUFFS_SECONDS=0", nil })
  end)
end)

---------------------------------------------------------------------------
-- The module against a fake client: a Mage who knows Arcane Intellect and Frost Armor, or a Rogue
-- with poisons. auras[unit] = { { spellId, name, expirationTime } }.
---------------------------------------------------------------------------

local SPELL_NAMES = {
  [1459] = "Arcane Intellect", [10157] = "Arcane Intellect", [23028] = "Arcane Brilliance", [168] = "Frost Armor",
  [7302] = "Ice Armor", [17538] = "Elixir of the Mongoose", [2842] = "Poisons",
}

local function start(opts)
  opts = opts or {}
  local s = {
    class = opts.class or "MAGE", known = opts.known or { [1459] = true, [168] = true }, auras = { player = {} },
    party = {}, mana = {}, items = opts.items or {}, enchants = { false, nil, 0, nil, false, nil, 0, nil },
    combat = false, mounted = false, resting = false, dead = false, now = 1000, secret = false,
    tracking = opts.tracking, hiding = nil, actions = {}, macros = {},
  }
  local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
  local function hide(v) if s.secret then return SECRET end return v end
  local env, ctl = T.WoW.NewEnv({ globals = {
    UISpecialFrames = {},
    UnitClass = function() return "Localized", s.class end,
    UnitFactionGroup = function() return "Alliance" end,
    IsPlayerSpell = function(id) return s.known[id] == true end,
    C_Spell = {
      GetSpellName = function(id) return SPELL_NAMES[id] end,
      GetSpellTexture = function(id) return 100000 + id end,
    },
    C_UnitAuras = {
      -- how combat hides the auras (t.combat): "secret" values, "omit" (no auras at all), "table" (a secret table),
      -- "error" (reading a field fails)
      GetAuraDataByIndex = function(unit, i)
        local a = s.auras[unit] and s.auras[unit][i]
        if a and s.hiding == "omit" then return nil end
        if a and s.hiding == "table" then return SECRET end
        if a and s.hiding == "error" then return setmetatable({}, { __index = function() error("secret aura") end }) end
        if a then
          return { spellId = hide(a[1]), name = hide(a[2] or SPELL_NAMES[a[1]]), expirationTime = hide(a[3] or 0) }
        end
      end,
    },
    GetWeaponEnchantInfo = function() return unpack(s.enchants, 1, 8) end,
    GetInventoryItemID = function(_, slot) return s.items[slot] end,
    C_Item = {
      GetItemInfoInstant = function(id) return id, "", "", "", 200000 + id, id < 1000 and 4 or 2, 0 end, -- < 1000: armor (a shield)
      GetItemSpell = function(id) if id == 13452 then return "Elixir of the Mongoose", 17538 end end,
      GetItemInfo = function(id) if id == 13452 then return "Elixir of the Mongoose", "link", 1, 1, 0, "", "", 20, "", 134800, 1 end end,
    },
    IsInGroup = function() return #s.party > 0 end,
    IsInRaid = function() return false end,
    UnitExists = function(unit) return s.party[tonumber(unit:match("party(%d)") or 0)] ~= nil end,
    UnitIsConnected = function() return true end,
    UnitIsDeadOrGhost = function(unit) if unit == "player" then return s.dead end return false end,
    UnitIsVisible = function() return true end,
    UnitPowerType = function(unit) return s.mana[unit] == false and 1 or 0 end,
    UnitOnTaxi = function() return false end,
    UnitInVehicle = function() return false end,
    IsMounted = function() return s.mounted end,
    IsResting = function() return s.resting end,
    InCombatLockdown = function() return s.combat end,
    issecretvalue = function(v) return v == SECRET end,
    -- action buttons: s.actions[slot] = { "spell", id } | { "macro", index }; s.macros[index] = spellID
    UseAction = function() end,
    CastSpellByName = function() end,
    GetActionInfo = function(slot) local a = s.actions[slot] if a then return a[1], a[2] end end,
    GetMacroSpell = function(index) return s.macros[index] end,
    C_Minimap = opts.tracking and {
      GetNumTrackingTypes = function() return #s.tracking end,
      GetTrackingInfo = function(i)
        local t = s.tracking[i]
        return { name = t.name, active = t.active, type = t.type or "spell", spellID = t.spellID }
      end,
    } or nil,
  } })
  env.NestieDB = { modules = { Skills = opts.saved } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "Nestie")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local Skills = ns.Modules.Skills
  local t = { s = s, ns = ns, ctl = ctl, env = env, M = Skills.Module, Display = Skills.Display, SECRET = SECRET }
  function t.on() ns.DB:Set("modules.Skills.buffs.enabled", true) ctl.Advance(0.2) end
  -- "name:caption" of every shown icon, by the client's spell name (or the custom name).
  function t.icons()
    local out = {}
    for _, e in ipairs(t.Display:GetTiles()) do
      local entry = e.entry
      local name = entry.def and (t.M:DefDisplay(entry.def)) or (entry.custom and entry.custom.name) or "?"
      out[#out + 1] = name .. ":" .. (e.caption or "")
    end
    return out
  end
  function t.aura(unit, list)
    s.auras[unit] = list
    ctl.Fire("UNIT_AURA", unit)
    ctl.Advance(0.2)
  end
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.NESTIE(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  function t.cast(spellID)
    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", spellID)
    ctl.Advance(0.2)
  end
  function t.combat(on, how)
    s.combat = on
    s.hiding = on and (how or "secret") or nil
    s.secret = s.hiding == "secret"
    ctl.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
    ctl.Advance(0.2)
  end
  -- The player presses an action button, then the cast event comes with spellID (SECRET: hidden).
  function t.press(slot, spellID)
    env.UseAction(slot)
    ctl.Advance(0.1)
    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", spellID)
    ctl.Advance(0.2)
  end
  return t
end

describe("Missing buff reminder", function()
  it("starts off and shows nothing", function()
    local t = start()
    expect(t.env.NestieDB.modules.Skills.buffs.enabled).toBe(false)
    expect(t.Display:IsShown()).toBe(false)
    expect(t.ctl.errors).toEqual({})
  end)

  it("shows the known own buffs that are missing, and drops one once it is cast", function()
    local t = start()
    t.on()
    expect(t.icons()).toEqual({ "Arcane Intellect:", "Frost Armor:" })
    t.aura("player", { { 168 } })
    expect(t.icons()).toEqual({ "Arcane Intellect:" })
    t.aura("player", { { 168 }, { 10157 } })
    expect(t.Display:IsShown()).toBe(false)
    expect(t.Display:GetFrame():IsMouseEnabled()).toBe(false) -- clicks go through to the world
  end)

  it("names a group of spells by the ones the player knows, with the icon of the last learned", function()
    local t = start({ known = { [1459] = true, [168] = true, [7302] = true } })
    t.on()
    expect(t.icons()).toEqual({ "Arcane Intellect:", "Frost Armor / Ice Armor:" })
    expect(t.Display:GetTiles()[2].tile.icon).toBe(107302)
  end)

  it("counts group members without it, mana users only", function()
    local t = start()
    t.s.party = { true, true, true }
    t.s.mana.party3 = false
    t.on()
    t.aura("player", { { 168 }, { 10157 } })
    expect(t.icons()).toEqual({ "Arcane Intellect:2" })
    t.aura("party1", { { 23028 } })
    expect(t.icons()).toEqual({ "Arcane Intellect:1" })
  end)

  it("warns before a buff runs out, with the time left and a warning rim", function()
    local t = start()
    t.on()
    t.aura("player", { { 168, nil, 0 }, { 10157, nil, t.ctl.now + 90 } })
    expect(t.icons()).toEqual({ "Arcane Intellect:1m" })
    expect(t.Display:GetTiles()[1].tile.rim.nestieToken).toBe("warning")
    t.ctl.Advance(40) -- the 5 s ticker
    expect(t.icons()).toEqual({ "Arcane Intellect:50s" })
  end)

  it("hides in combat, while mounted and dead, and in safe mode", function()
    local t = start()
    t.on()
    t.s.combat = true
    t.ctl.Fire("PLAYER_REGEN_DISABLED")
    t.ctl.Advance(0.2)
    expect(t.Display:IsShown()).toBe(false)
    t.s.combat = false
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    t.ctl.Advance(0.2)
    expect(t.Display:IsShown()).toBe(true)
    t.s.mounted = true
    t.ctl.Fire("PLAYER_MOUNT_DISPLAY_CHANGED")
    t.ctl.Advance(0.2)
    expect(t.Display:IsShown()).toBe(false)
    t.ns.DB:Set("modules.Skills.buffs.mounted", true)
    t.ctl.Advance(0.2)
    expect(t.Display:IsShown()).toBe(true)
    t.ns.Integrations:SetSafeMode(true)
    t.ctl.Advance(0.2)
    expect(t.Display:IsShown()).toBe(false)
  end)

  it("keeps choices per character and reminds of buffs added by hand", function()
    local t = start()
    t.on()
    local armor
    for _, def in ipairs(t.M:GetDefs()) do if def.id == "MAGE_ARMOR" then armor = def end end
    t.M:SetOn("self", armor, false)
    t.ctl.Advance(0.2)
    expect(t.icons()).toEqual({ "Arcane Intellect:" })
    expect(t.env.NestieCharDB.modules.Skills.buffs.choices["self:MAGE_ARMOR"]).toBe(false)
    expect(t.run("buffs add |cffffffff|Hitem:13452::|h[Elixir of the Mongoose]|h|r")).toContain("Reminded from now on: Elixir of the Mongoose")
    t.ctl.Advance(0.2)
    expect(t.icons()).toEqual({ "Arcane Intellect:", "Elixir of the Mongoose:" })
    t.aura("player", { { 17538 } })
    expect(t.icons()).toEqual({ "Arcane Intellect:" })
    expect(t.run("buffs remove 13452")).toContain("No longer reminded")
    expect(t.run("buffs nonsense")).toContain("Usage: /nestie buffs")
  end)

  it("checks a Rogue's poisons on both weapons, not on a shield", function()
    local t = start({ class = "ROGUE", known = { [2842] = true }, items = { [16] = 2000, [17] = 2001 } })
    t.on()
    expect(t.icons()).toEqual({ "Poisons:Main", "Poisons:Off" })
    t.s.enchants = { true, 1800000, 0, 1, false, nil, 0, nil }
    t.ctl.Fire("UNIT_INVENTORY_CHANGED", "player")
    t.ctl.Advance(0.2)
    expect(t.icons()).toEqual({ "Poisons:Off" })
    t.s.items[17] = 500 -- a shield (item IDs below 1000 are armour here)
    t.ctl.Fire("PLAYER_EQUIPMENT_CHANGED")
    t.ctl.Advance(0.2)
    expect(t.Display:IsShown()).toBe(false)
  end)

  it("shows samples to drag while the position is set, then hides again", function()
    local t = start()
    t.on()
    t.aura("player", { { 168 }, { 10157 } })
    t.Display:SetEditing(true)
    expect({ t.Display:IsShown(), #t.Display:GetTiles(), t.Display:GetFrame():IsMouseEnabled() }).toEqual({ true, 3, true })
    t.Display:SetEditing(false)
    expect(t.Display:IsShown()).toBe(false)
  end)

  it("reports in /nestie debug buffs", function()
    local t = start()
    local out = t.run("debug buffs")
    expect(out).toContain("Buffs of MAGE: Arcane Intellect, Frost Armor, ")
    expect(out).toContain("(not known)")
    expect(out).toContain("Missing now: Arcane Intellect (own, missing), Frost Armor (own, missing)")
    expect(out).toContain("Reminder: off · shows now: no · group members: 0")
  end)
end)

describe("Tracking abilities in the reminder (P30-6)", function()
  local function tracking(herbs, ore)
    return { { spellID = 2383, name = "Find Herbs", active = herbs }, { spellID = 2580, name = "Find Minerals", active = ore },
      { name = "Repair", type = "other", active = false } }
  end

  it("shows a known tracking ability while it is off in the tracking menu, and drops it once it is on", function()
    SPELL_NAMES[2383], SPELL_NAMES[2580] = "Find Herbs", "Find Minerals"
    local herbsOnly = function(on) return { { spellID = 2383, name = "Find Herbs", active = on }, { name = "Repair", type = "other" } } end
    local t = start({ known = { [1459] = true, [168] = true, [2383] = true }, tracking = herbsOnly(false) })
    t.on()
    t.aura("player", { { 168 }, { 10157 } })
    expect(t.icons()).toEqual({ "Find Herbs:" }) -- Find Minerals is neither known nor in the list
    t.s.tracking = herbsOnly(true)
    t.ctl.Fire("MINIMAP_UPDATE_TRACKING")
    t.ctl.Advance(0.2)
    expect(t.Display:IsShown()).toBe(false)
    expect(t.ctl.errors).toEqual({})
  end)

  it("counts what the tracking list holds as known, and follows the per-character switch", function()
    local t = start({ tracking = tracking(false, false) })
    t.on()
    t.aura("player", { { 168 }, { 10157 } })
    expect(t.icons()).toEqual({ "Find Herbs:", "Find Minerals:" })
    local ore
    for _, def in ipairs(t.M:GetDefs()) do if def.id == "FIND_MINERALS" then ore = def end end
    t.M:SetOn("track", ore, false)
    t.ctl.Advance(0.2)
    expect(t.icons()).toEqual({ "Find Herbs:" })
    expect(t.env.NestieCharDB.modules.Skills.buffs.choices["track:FIND_MINERALS"]).toBe(false)
    expect(t.run("debug buffs")).toContain("Find Herbs (tracking, missing)")
  end)
end)

describe("Buffs cast in combat (P30-7)", function()
  it("drops a buff cast while the game hides the auras at once, and keeps the rest", function()
    local t = start()
    t.on()
    expect(t.ns.Events:Has("UNIT_SPELLCAST_SUCCEEDED")).toBe(false) -- casts only matter shown in combat
    t.ns.DB:Set("modules.Skills.buffs.inCombat", true)
    t.ctl.Advance(0.2)
    expect(t.ns.Events:Has("UNIT_SPELLCAST_SUCCEEDED")).toBe(true)
    expect(t.icons()).toEqual({ "Arcane Intellect:", "Frost Armor:" })
    t.combat(true)
    expect(t.icons()).toEqual({ "Arcane Intellect:", "Frost Armor:" }) -- hidden auras: the last list
    t.s.auras.player = { { 168 } }
    t.cast(168) -- Frost Armor
    expect(t.icons()).toEqual({ "Arcane Intellect:" })
    t.aura("player", { { 168 } }) -- another hidden read does not bring it back
    expect(t.icons()).toEqual({ "Arcane Intellect:" })
    t.cast(133) -- a spell that is no buff changes nothing
    expect(t.icons()).toEqual({ "Arcane Intellect:" })
    t.combat(false) -- the full read decides again
    expect(t.icons()).toEqual({ "Arcane Intellect:" })
    t.aura("player", {})
    expect(t.icons()).toEqual({ "Arcane Intellect:", "Frost Armor:" })
    t.ns.DB:Set("modules.Skills.buffs.inCombat", false)
    expect(t.ns.Events:Has("UNIT_SPELLCAST_SUCCEEDED")).toBe(false)
    expect(t.ctl.errors).toEqual({})
  end)

  it("drops a hand-added buff cast in combat, and ignores a spell ID the client hides", function()
    local t = start()
    t.on()
    t.ns.DB:Set("modules.Skills.buffs.inCombat", true)
    t.M:AddCustom("item", 13452)
    t.aura("player", { { 168 }, { 10157 } })
    expect(t.icons()).toEqual({ "Elixir of the Mongoose:" })
    t.combat(true)
    t.ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", setmetatable({}, {})) -- not a number: ignored
    t.ctl.Advance(0.2)
    expect(t.icons()).toEqual({ "Elixir of the Mongoose:" })
    t.cast(17538) -- the elixir's spell
    expect(t.Display:IsShown()).toBe(false)
    expect(t.run("debug buffs")).toContain("In combat (or while the client hides auras)")
  end)

  -- The user's report (2026-11-05): Lightning Shield cast in combat stayed until the fight ended. The client may
  -- hide the auras in any of these ways; each must let the cast take the icon away.
  for _, how in ipairs({ "secret", "omit", "table", "error" }) do
    it("drops Lightning Shield cast in combat while the client hides the auras (" .. how .. ")", function()
      SPELL_NAMES[324], SPELL_NAMES[325] = "Lightning Shield", "Lightning Shield"
      local t = start({ class = "SHAMAN", known = { [324] = true, [325] = true } })
      t.on()
      t.ns.DB:Set("modules.Skills.buffs.inCombat", true)
      t.ctl.Advance(0.2)
      expect(t.icons()).toEqual({ "Lightning Shield:" })
      t.combat(true, how)
      expect(t.icons()).toEqual({ "Lightning Shield:" })
      t.s.auras.player = { { 325 } }
      t.cast(325)
      expect(t.Display:IsShown()).toBe(false)
      t.aura("player", { { 325 } }) -- the next hidden read does not bring it back
      expect(t.Display:IsShown()).toBe(false)
      t.combat(false)
      expect(t.Display:IsShown()).toBe(false)
      expect(t.ctl.errors).toEqual({})
    end)
  end

  it("takes the spell pressed just before when the cast event hides its spell ID", function()
    SPELL_NAMES[325] = "Lightning Shield"
    local t = start({ class = "SHAMAN", known = { [325] = true } })
    t.on()
    t.ns.DB:Set("modules.Skills.buffs.inCombat", true)
    t.ctl.Advance(0.2)
    t.s.actions[1] = { "spell", 403 } -- Lightning Bolt
    t.s.actions[2] = { "macro", 7 }
    t.s.macros[7] = 325 -- a macro that casts Lightning Shield
    t.combat(true, "omit")
    t.press(1, t.SECRET) -- a hidden cast of Lightning Bolt changes nothing
    expect(t.icons()).toEqual({ "Lightning Shield:" })
    t.press(2, t.SECRET)
    expect(t.Display:IsShown()).toBe(false)
    expect(t.ctl.errors).toEqual({})
  end)

  it("uses a press only for a cast event that comes soon after it, once", function()
    SPELL_NAMES[325] = "Lightning Shield"
    local t = start({ class = "SHAMAN", known = { [325] = true } })
    t.on()
    t.ns.DB:Set("modules.Skills.buffs.inCombat", true)
    t.ctl.Advance(0.2)
    t.s.actions[2] = { "spell", 325 }
    t.combat(true, "omit")
    t.env.UseAction(2)
    t.ctl.Advance(2) -- too long ago for the cast event below
    t.ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", t.SECRET)
    t.ctl.Advance(0.2)
    expect(t.icons()).toEqual({ "Lightning Shield:" })
    expect(t.run("debug buffs")).toContain("last cast event: spell ID hidden")
  end)

  it("says in debug mode what a cast in combat settled", function()
    SPELL_NAMES[325] = "Lightning Shield"
    local t = start({ class = "SHAMAN", known = { [325] = true } })
    t.on()
    t.ns.DB:Set("modules.Skills.buffs.inCombat", true)
    t.run("debug on")
    t.combat(true, "omit")
    local before = #t.ctl.chat
    t.cast(325)
    expect(table.concat(t.ctl.chat, "\n", before + 1)).toContain("Buffs: Lightning Shield cast (cast event) → self:LIGHTNING_SHIELD")
    t.s.actions[3] = { "spell", 8042 } -- Earth Shock: no buff
    before = #t.ctl.chat
    t.ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-5", t.SECRET)
    t.ctl.Advance(0.2)
    expect(table.concat(t.ctl.chat, "\n", before + 1)).toContain("its ID is hidden and nothing was pressed")
  end)

  it("keeps a group buff's count in combat and does not follow presses in safe mode", function()
    local t = start()
    t.on()
    t.ns.DB:Set("modules.Skills.buffs.inCombat", true)
    t.ctl.Advance(0.2)
    t.run("safe")
    t.s.actions[1] = { "spell", 168 }
    t.env.UseAction(1)
    expect(t.run("debug buffs")).toContain("last pressed: none")
    t.run("safe off")
    expect(t.ctl.errors).toEqual({})
  end)
end)
