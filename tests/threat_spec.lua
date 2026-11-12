-- Threat module (P14-1, docs/19-FEATURE-THREAT.md, ADR-026): Logic (source, rows, fill, warning,
-- visibility), the meter against a fake group and mob (rows, warning colour and sound, following a
-- friendly target's mob, preview, safe mode), /nestie debug threat, and the page.

local Logic
do
  local env = T.WoW.NewEnv()
  Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.Threat.Logic
end

local function e(name, value, scaled, extra)
  local entry = { name = name, value = value, scaled = scaled }
  for k, v in pairs(extra or {}) do entry[k] = v end
  return entry
end

describe("Threat.Logic", function()
  it("reads the target, else what a friendly target fights", function()
    expect({ Logic.Source({ target = true }), Logic.Source({ targetTarget = true }), Logic.Source({}) })
      .toEqual({ "target", "targettarget", nil })
  end)

  it("orders rows by threat, the one tanking first on a tie, and always keeps the player's row", function()
    local entries = {
      e("A", 100, 60), e("Tank", 300, 100, { tanking = true }), e("B", 300, 98), e("C", 50, 20),
      e("Me", 10, 4, { isPlayer = true }), e("NoTable", 0, nil),
    }
    local rows = Logic.Rows(entries, 3)
    local out = {}
    for i, r in ipairs(rows) do out[i] = r.rank .. ":" .. r.entry.name end
    expect(out).toEqual({ "1:Tank", "2:B", "5:Me" })
    rows = Logic.Rows(entries, 10)
    expect(#rows).toBe(5)
  end)

  it("fills the bar toward what pulls aggro, full for the one tanking", function()
    expect({ Logic.Fill(e("x", 1, 45)), Logic.Fill(e("x", 1, 130)), Logic.Fill(e("x", 1, 10, { tanking = true })) })
      .toEqual({ 0.45, 1, 1 })
  end)

  it("warns from the line, alarms at 100, never while tanking", function()
    expect({ Logic.Level(e("x", 1, 89), 90), Logic.Level(e("x", 1, 90), 90), Logic.Level(e("x", 1, 100), 90),
      Logic.Level(e("x", 1, 120, { tanking = true }), 90), Logic.Level(nil, 90) })
      .toEqual({ nil, "warning", "danger", nil, nil })
  end)

  it("sounds once per crossing", function()
    expect({ Logic.ShouldSound(nil, "warning"), Logic.ShouldSound("warning", "warning"), Logic.ShouldSound("warning", "danger"),
      Logic.ShouldSound("danger", "danger"), Logic.ShouldSound("danger", "warning"), Logic.ShouldSound("warning", nil) })
      .toEqual({ true, false, true, false, false, false })
  end)

  it("shows in combat or always, for a preview, never in safe mode or with the module off", function()
    local base = { module = true, enabled = true, showWhen = "combat" }
    local function with(t) local s = {} for k, v in pairs(base) do s[k] = v end for k, v in pairs(t) do s[k] = v end return s end
    expect({ Logic.Visible(base), Logic.Visible(with({ inCombat = true })), Logic.Visible(with({ showWhen = "always" })),
      Logic.Visible(with({ enabled = false, preview = true })), Logic.Visible(with({ inCombat = true, safeMode = true })),
      Logic.Visible(with({ module = false, preview = true })) })
      .toEqual({ false, true, true, true, false, false })
    expect(Logic.ThreatPoints(520049)).toBe(5200)
  end)
end)

---------------------------------------------------------------------------
-- A fake client: a mob ("Hogger"), the player (a mage), a party member, a pet.
---------------------------------------------------------------------------

local function start(opts)
  opts = opts or {}
  local s = { combat = false, target = "Hogger", friendlyTarget = false, sounds = {}, party = opts.party ~= false,
    threat = {
      player = { false, 92, 101, 494000 }, party1 = { true, 100, 100, 520000 }, pet = { false, 30, 33, 160000 },
    },
  }
  local units = { player = { "Berat", "MAGE" }, party1 = { "Thrall", "WARRIOR" }, pet = { "Wolfie" }, target = { "Hogger" } }
  -- Nameplates (other mobs): s.plates.nameplateN = { name, on = the unit it attacks, threat = the
  -- player's percent on it }; s.targetPlate names the plate of the target; s.roles[unit] = role.
  s.plates, s.roles = {}, {}
  -- "nameplate2target" -> the unit that mob attacks; the target's plate -> "target".
  local function resolve(u)
    local plate = u:match("^(nameplate%d+)target$")
    if plate then return s.plates[plate] and s.plates[plate].on end
    if u == s.targetPlate then return "target" end
    return u
  end
  local env, ctl = T.WoW.NewEnv({ globals = {
    UISpecialFrames = {},
    InCombatLockdown = function() return s.combat end,
    UnitExists = function(u)
      if u:find("^nameplate%d+$") then return s.plates[u] ~= nil end
      u = resolve(u)
      if u == nil then return false end
      if u == "target" then return s.target ~= nil end
      if u == "targettarget" then return s.friendlyTarget end
      if u == "party1" then return s.party end
      return units[u] ~= nil
    end,
    UnitCanAttack = function(_, u)
      if u:find("^nameplate%d+$") then return s.plates[u] ~= nil end
      if u == "target" then return s.target ~= nil and not s.friendlyTarget end
      return u == "targettarget" and s.friendlyTarget
    end,
    UnitIsUnit = function(a, b)
      a, b = resolve(a), resolve(b)
      return a ~= nil and a == b
    end,
    UnitPlayerOrPetInParty = function(u)
      u = resolve(u)
      return s.party and (u == "party1" or u == "pet" or u == "player")
    end,
    UnitGroupRolesAssigned = function(u) return s.roles[resolve(u)] or "NONE" end,
    UnitIsPlayer = function(u)
      u = resolve(u)
      return u == "player" or u == "party1"
    end,
    UnitName = function(u)
      if s.plates[u] then return s.plates[u].name end
      u = resolve(u)
      return u and units[u] and units[u][1]
    end,
    UnitClass = function(u)
      u = resolve(u)
      return "Localized", u and units[u] and units[u][2]
    end,
    IsInRaid = function() return false end,
    IsInGroup = function() return s.party end,
    UnitDetailedThreatSituation = function(u, mob)
      local plate = s.plates[mob]
      if plate and u == "player" then return false, 1, plate.threat, plate.threat, plate.threat * 1000 end
      if mob ~= "target" and mob ~= "targettarget" then return nil end
      local t = s.threat[u]
      if t then return t[1], 3, t[2], t[3], t[4] end
    end,
    C_Texture = { GetAtlasInfo = function(name) if opts.atlases ~= false then return { file = name } end end },
    CLASS_ICON_TCOORDS = { MAGE = { 0.25, 0.5, 0, 0.25 }, WARRIOR = { 0, 0.25, 0, 0.25 } },
    SOUNDKIT = { RAID_WARNING = 8959 },
    PlaySound = function(id) s.sounds[#s.sounds + 1] = id end,
    MenuUtil = { CreateContextMenu = function() end },
  } })
  env.NestieDB = { modules = { Threat = opts.saved } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "Nestie")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
  ctl.Advance(0)
  local Threat = ns.Modules.Threat
  local t = { s = s, ns = ns, ctl = ctl, env = env, Meter = Threat.Meter, M = Threat.Module }
  function t.on() ns.DB:Set("modules.Threat.meter.enabled", true) end
  function t.fight(on)
    s.combat = on
    ctl.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
  end
  function t.threatChanged()
    ctl.Fire("UNIT_THREAT_LIST_UPDATE", "target")
    ctl.Advance(0.2)
  end
  -- "1. Thrall|100%|class:WARRIOR" per shown row.
  function t.rows()
    local out = {}
    for _, row in ipairs(t.Meter:GetFrame().rows) do
      if row:IsShown() then out[#out + 1] = row.left:GetText() .. "|" .. row.right:GetText() .. "|" .. row.colorToken end
    end
    return out
  end
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.NESTIE(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  -- "Gnoll → Thrall|20%|meter.mob" per shown row of other mobs.
  function t.mobs()
    local out = {}
    for _, row in ipairs(t.Meter:GetFrame().mobRows) do
      if row:IsShown() then out[#out + 1] = row.left:GetText() .. "|" .. row.right:GetText() .. "|" .. row.colorToken end
    end
    return out
  end
  return t
end

describe("Threat meter", function()
  it("starts off: no frame, nothing listens", function()
    local t = start()
    t.fight(true)
    expect({ t.Meter:IsShown(), (t.Meter:IsLive()) }).toEqual({ false, false })
  end)

  it("shows in combat with the group's threat on the target, in the game's meter order", function()
    local t = start()
    t.on()
    expect(t.Meter:IsShown()).toBe(false) -- out of combat
    t.fight(true)
    expect({ t.Meter:IsShown(), (t.Meter:IsLive()) }).toEqual({ true, true })
    expect(t.Meter:GetFrame().title:GetText()).toBe("Threat · Hogger")
    expect(t.rows()).toEqual({ "1. Thrall|100%|class:WARRIOR", "2. Berat|92%|warning", "3. Wolfie|30%|meter.pet" })
    t.fight(false)
    expect({ t.Meter:IsShown(), (t.Meter:IsLive()) }).toEqual({ false, false })
  end)

  it("warns with the bar's colour and one sound per crossing", function()
    local t = start()
    t.on()
    t.fight(true)
    expect(#t.s.sounds).toBe(1) -- 92% with the line at 90%
    t.threatChanged()
    expect(#t.s.sounds).toBe(1)
    t.s.threat.player[2] = 50
    t.threatChanged()
    expect(t.rows()[2]).toBe("2. Berat|50%|class:MAGE")
    t.s.threat.player[2] = 104
    t.threatChanged()
    expect({ t.rows()[2], #t.s.sounds }).toEqual({ "2. Berat|104%|danger", 2 })
    t.ns.DB:Set("modules.Threat.warn.sound", false)
    t.s.threat.player[2] = 10
    t.threatChanged()
    t.s.threat.player[2] = 95
    t.threatChanged()
    expect(#t.s.sounds).toBe(2)
    t.ns.DB:Set("modules.Threat.warn.enabled", false)
    expect(t.rows()[2]).toBe("2. Berat|95%|class:MAGE")
  end)

  it("follows the mob a friendly target fights, re-reading on a short timer in combat", function()
    local t = start()
    t.on()
    t.s.friendlyTarget = true
    t.fight(true)
    local _, following = t.Meter:IsLive()
    expect({ following, #t.rows() }).toEqual({ true, 3 })
    t.s.friendlyTarget = false
    t.s.target = nil
    t.threatChanged()
    _, following = t.Meter:IsLive()
    expect({ following, #t.rows(), t.Meter:GetFrame().empty:GetText() }).toEqual({ false, 0, "No enemy targeted" })
  end)

  it("writes threat points with the percent, keeps the player's row and follows the size settings", function()
    local t = start({ saved = { meter = { enabled = true, showWhen = "always", value = "both", rows = 3 } } })
    expect(t.rows()[1]).toBe("1. Thrall|5,200 · 100%|class:WARRIOR")
    t.ns.DB:Set("modules.Threat.meter.rows", 4)
    t.ns.DB:Set("modules.Threat.meter.width", 300)
    expect(t.Meter:GetFrame():GetWidth()).toBe(300)
    t.ns.DB:Set("modules.Threat.meter.pets", false)
    expect(#t.rows()).toBe(2)
  end)

  it("draws with Theme tokens where the client lacks the damage meter art", function()
    local t = start({ atlases = false, saved = { meter = { enabled = true, showWhen = "always" } } })
    local frame = t.Meter:GetFrame()
    expect({ frame.header.bg.nestieToken, frame.rows[1].track.nestieToken, frame.rows[1].edge }).toEqual({ "meter.header", "meter.track", nil })
    local t2 = start({ saved = { meter = { enabled = true, showWhen = "always" } } })
    expect(t2.Meter:GetFrame().header.bg.nestieToken).toBeNil()
  end)

  it("hides in safe mode and with the module off; the preview shows sample rows out of combat", function()
    local t = start({ saved = { meter = { enabled = true, showWhen = "always" } } })
    t.ns.Integrations:SetSafeMode(true)
    expect(t.Meter:IsShown()).toBe(false)
    t.ns.Integrations:SetSafeMode(false)
    t.ns.DB:Set("modules.Threat.meter.enabled", false)
    local sounds = #t.s.sounds
    t.Meter:SetPreview(true)
    expect({ t.Meter:IsShown(), (t.Meter:IsLive()), t.Meter:GetFrame().title:GetText() }).toEqual({ true, false, "Threat · Preview" })
    expect({ #t.rows(), t.rows()[2] }).toEqual({ 5, "2. Berat|92%|warning" })
    expect(#t.s.sounds).toBe(sounds) -- the preview never sounds
    t.Meter:SetPreview(false)
    expect(t.Meter:IsShown()).toBe(false)
    t.ns.ModuleManager:SetEnabled("Threat", false)
    expect(t.ctl.errors).toEqual({})
  end)

  it("is explained by /nestie debug threat", function()
    local t = start()
    local out = t.run("debug threat")
    expect(out).toContain("Threat on target: Berat 92%, Wolfie 30%, Thrall 100% (tanking)")
    expect(out).toContain("ui-damagemeters-header-bar yes")
    expect(out).toContain("Meter shown: no · listening: no")
  end)
end)

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

describe("Threat page", function()
  local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
  local MF = ns.UI.MainFrame
  local Threat = ns.Modules.Threat
  local M = Threat.Module
  local function fire(frame, script, ...) return frame:GetScript(script)(frame, ...) end
  local function settle() ctl.Advance(0) end
  local function row(card, labelKey)
    for _, r in ipairs(card.rows) do
      if r.def.labelKey == labelKey then return r end
    end
  end
  local function texts(card)
    local out = {}
    for _, r in ipairs(card.rows) do
      if r:IsShown() and r.label then out[#out + 1] = r.label:GetText() end
    end
    return out
  end

  local page, meter, warn

  it("is a UTILITY page: the meter card off and the warning card locked with it", function()
    MF:Open("Threat")
    page = Threat.Page:GetFrame()
    meter, warn = page:GetCard("meter"), page:GetCard("warn")
    expect({ page.title:GetText(), meter.headTitle:GetText(), warn.headTitle:GetText(), meter.switch:GetChecked(), meter.folded })
      .toEqual({ "Threat", "Threat meter", "Pull warning", false, true })
    expect(texts(warn)).toEqual({ "Warn from", "Sound" })
    expect(row(warn, "THREAT_WARN_AT").label.nestieToken).toBe("text.muted")
    expect(ns.UI.Sidebar:GetSelected()).toBe("Screen") -- a tab of the Screen hub
  end)

  it("shows a sample meter on top while the meter is off, and when it shows once it is on (P23-16)", function()
    local preview = page:GetCard("preview")
    local sample = Threat.Page:GetSample()
    local rows = {}
    for i = 1, sample.count do rows[i] = sample.rows[i].left:GetText() .. "|" .. sample.rows[i].right:GetText() end
    expect({ preview.overline:GetText(), sample:IsShown(), sample.badge.label:GetText(), sample.title:GetText(), #rows })
      .toEqual({ "PREVIEW", true, "SAMPLE", "Threat · Preview", 5 })
    expect({ rows[1], rows[3] }).toEqual({ "1. Thrall|100%", "3. Jaina|64%" })
    expect(sample.rows[2].colorToken).toBe("warning") -- the player at 92% of the pull
    expect(row(preview, "THREAT_PREVIEW_ON"):IsShown()).toBe(false)
    ns.DB:Set("modules.Threat.meter.rows", 3)
    settle()
    expect(sample.count).toBe(3)
    ns.DB:Set("modules.Threat.meter.rows", 5)
    meter.switch:SetChecked(true)
    settle()
    local on = row(preview, "THREAT_PREVIEW_ON")
    expect({ sample:GetParent():IsShown(), on:IsShown(), on.desc:GetText() })
      .toEqual({ false, true, "It shows in combat. Preview below puts sample rows on the screen now." })
    meter.switch:SetChecked(false)
    settle()
  end)

  it("switches the meter on, writes its rows and previews it until the page closes", function()
    meter.switch:SetChecked(true)
    settle()
    fire(row(meter, "THREAT_SHOW_WHEN").control.segments[2], "OnClick")
    fire(row(meter, "THREAT_VALUE").control.segments[2], "OnClick")
    fire(row(meter, "THREAT_ROWS").control.slider, "OnValueChanged", 7)
    fire(row(warn, "THREAT_WARN_AT").control.slider, "OnValueChanged", 80)
    settle()
    expect({ M.db.meter.enabled, M.db.meter.showWhen, M.db.meter.value, M.db.meter.rows, M.db.warn.at })
      .toEqual({ true, "always", "both", 7, 80 })
    expect(Threat.Meter:IsShown()).toBe(true)
    ns.DB:Set("modules.Threat.meter.enabled", false)
    fire(row(meter, "THREAT_PREVIEW").control, "OnClick")
    expect({ Threat.Meter:IsPreview(), Threat.Meter:IsShown() }).toEqual({ true, true })
    MF:Open("Quests")
    expect({ Threat.Meter:IsPreview(), Threat.Meter:IsShown() }).toEqual({ false, false })
    MF:Open("Threat")
  end)

  it("names another threat meter and writes Turkish at once", function()
    ctl.loadedAddons.Omen = true
    ctl.Fire("ADDON_LOADED", "Omen")
    settle()
    expect(row(meter, "CONV_OTHER_ADDON").desc:GetText())
      .toBe("Omen shows a threat meter as well. Both work side by side: hide one if you see the same list twice.")
    ctl.loadedAddons.Omen = nil
    ns.Locale:Set("trTR")
    settle()
    expect({ page.title:GetText(), meter.headTitle:GetText(), warn.headTitle:GetText() })
      .toEqual({ "Tehdit", "Tehdit sayacı", "Aggro uyarısı" })
    ns.Locale:Set("enUS")
    settle()
    expect(ctl.errors).toEqual({})
  end)
end)

---------------------------------------------------------------------------
-- Other mobs (game test, 2026-10-23: a mob behind the target turning to the healer went unseen)
---------------------------------------------------------------------------

describe("Threat.Logic other mobs", function()
  local Logic
  do
    local env = T.WoW.NewEnv()
    Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.Threat.Logic
  end

  it("puts a mob on the player first, then a loose one, then what a tank holds", function()
    local mobs = {
      { name = "Gnoll", onTank = true, scaled = 20 },
      { name = "Kobold", onTank = false, scaled = 40 },
      { name = "Murloc", onPlayer = true, scaled = 100 },
      { name = "Wolf", onTank = false },
    }
    local function look(rows)
      local out = {}
      for i, r in ipairs(rows) do out[i] = r.mob.name .. ":" .. tostring(r.alert) end
      return out
    end
    expect(look(Logic.MobRows(mobs, false, 3))).toEqual({ "Murloc:danger", "Kobold:warning", "Wolf:warning" })
    expect(look(Logic.MobRows(mobs, true, 5))).toEqual({ "Kobold:warning", "Wolf:warning", "Murloc:nil", "Gnoll:nil" })
    expect(#Logic.MobRows(nil, false, 3)).toBe(0)
  end)

  it("counts the group finder's tank, or without roles whoever tanks the shown mob", function()
    expect({ Logic.IsTank("TANK", false), Logic.IsTank("HEALER", true), Logic.IsTank("NONE", true), Logic.IsTank(nil, false) })
      .toEqual({ true, false, true, false })
  end)
end)

describe("Threat meter other mobs", function()
  it("lists the group's other mobs from the nameplates: whom each attacks and the player's threat", function()
    local t = start()
    t.s.targetPlate = "nameplate1"
    t.s.plates = {
      nameplate1 = { name = "Hogger", on = "party1", threat = 92 }, -- the target: its rows are above
      nameplate2 = { name = "Gnoll", on = "party1", threat = 20 }, -- the tank has it
      nameplate3 = { name = "Kobold", on = "pet", threat = 40 }, -- loose, on the pet
      nameplate4 = { name = "Murloc", on = "player", threat = 100 }, -- on the mage
      nameplate5 = { name = "Wolf" }, -- attacks nobody
      nameplate6 = { name = "Bandit", on = "stranger", threat = 10 }, -- another group's fight
    }
    t.on()
    t.fight(true)
    expect(t.mobs()).toEqual({ "Murloc → Berat|100%|danger", "Kobold → Wolfie|40%|warning", "Gnoll → Thrall|20%|meter.mob" })
    expect(t.Meter:GetFrame().mobTitle:IsShown()).toBe(true)
    expect(#t.s.sounds).toBe(1) -- one sound for the pull and the mob on the player together
    t.s.plates.nameplate4.on = "party1" -- the tank took it back
    t.ctl.Fire("UNIT_TARGET", "nameplate4")
    t.ctl.Advance(0.2)
    expect(t.mobs()).toEqual({ "Kobold → Wolfie|40%|warning", "Murloc → Thrall|100%|meter.mob", "Gnoll → Thrall|20%|meter.mob" })
    t.s.roles.player = "TANK"
    t.s.plates.nameplate2.on = "player"
    t.ctl.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
    t.ctl.Advance(0.2)
    expect(t.mobs()[3]).toBe("Gnoll → Berat|20%|meter.mob") -- on the tank: fine
    expect(t.ctl.errors).toEqual({})
  end)

  it("goes with its switch and sizes the meter for its rows", function()
    local t = start({ saved = { meter = { enabled = true, showWhen = "always", rows = 3 } } })
    local frame = t.Meter:GetFrame()
    local full = frame:GetHeight()
    t.ns.DB:Set("modules.Threat.meter.mobRows", 1)
    local one = frame:GetHeight()
    t.ns.DB:Set("modules.Threat.meter.mobs", false)
    expect({ frame.mobTitle:IsShown(), full > one, one > frame:GetHeight(), #t.mobs() }).toEqual({ false, true, true, 0 })
    t.s.plates.nameplate2 = { name = "Gnoll", on = "pet", threat = 5 }
    t.ctl.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
    t.ctl.Advance(0.2)
    expect(#t.mobs()).toBe(0)
  end)

  it("shows sample mobs in the preview", function()
    local t = start({ saved = { meter = { enabled = false } } })
    t.Meter:SetPreview(true)
    expect(t.mobs()).toEqual({ "Defias Pillager → Anduin|71%|warning", "Defias Miner → Thrall|38%|meter.mob" })
    t.Meter:SetPreview(false)
  end)
end)
