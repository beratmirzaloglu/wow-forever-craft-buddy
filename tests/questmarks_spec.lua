-- Nameplate quest marks (P12-13, docs/15-FEATURE-QUESTS.md §Nameplate görev işareti, ADR-021):
-- Logic.MarkerFor, the QuestLog service, and the marks against fake nameplates: kill and loot,
-- numbers left following the log, settings, anchors with and without Blizzard's unit frame, secret
-- GUIDs in combat, nameplates leaving, the module and safe mode, and /nestie debug quests <npcID>.

local Logic
do
  local env = T.WoW.NewEnv()
  Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.Quests.Logic
end
local KILL, LOOT = Logic.KILL, Logic.LOOT

local function monster(have, need) return { type = "monster", have = have, need = need, finished = have >= need } end
local function item(have, need) return { type = "item", have = have, need = need, finished = have >= need } end

describe("Quests.Logic.MarkerFor", function()
  it("marks a kill target with the number left", function()
    local log = { [7] = { complete = false, objectives = { monster(3, 10) } } }
    expect(Logic.MarkerFor({ { 7, KILL, 1 } }, log)).toEqual({ kind = "kill", remaining = 7 })
  end)

  it("marks nothing for a quest not in the log, complete, or an objective already done", function()
    expect(Logic.MarkerFor({ { 7, KILL, 1 } }, {})).toBeNil()
    expect(Logic.MarkerFor({ { 7, KILL, 1 } }, { [7] = { complete = true, objectives = { monster(3, 10) } } })).toBeNil()
    expect(Logic.MarkerFor({ { 7, KILL, 2 } }, { [7] = { complete = false, objectives = { monster(3, 10), monster(5, 5) } } })).toBeNil()
  end)

  it("prefers kill over loot and adds up what is left", function()
    local log = {
      [7] = { complete = false, objectives = { monster(8, 10) } },
      [9] = { complete = false, objectives = { item(1, 4), monster(0, 3) } },
    }
    expect(Logic.MarkerFor({ { 7, KILL, 1 }, { 9, KILL, 1 }, { 9, LOOT, 1 } }, log)).toEqual({ kind = "kill", remaining = 5 })
    expect(Logic.MarkerFor({ { 9, LOOT, 1 } }, log)).toEqual({ kind = "loot", remaining = 3 })
  end)

  it("marks without a number when the client lists fewer objectives of the kind than the data (V49)", function()
    local log = { [7] = { complete = false, objectives = { monster(1, 6) } } }
    expect(Logic.MarkerFor({ { 7, KILL, 2 } }, log)).toEqual({ kind = "kill" })
    log[7].objectives[1] = monster(6, 6)
    expect(Logic.MarkerFor({ { 7, KILL, 2 } }, log)).toBeNil()
  end)
end)

---------------------------------------------------------------------------
-- A fake client: a quest log, nameplates and their units. plates[unit] = { guid, frame }.
---------------------------------------------------------------------------

local function start(opts)
  opts = opts or {}
  local s = { log = opts.log or {}, plates = {}, seen = {}, combat = false }
  local env, ctl = T.WoW.NewEnv({ globals = {
    UISpecialFrames = {},
    C_QuestLog = {
      GetNumQuestLogEntries = function() return #s.log, #s.log end,
      GetInfo = function(i)
        local q = s.log[i]
        if q then return { questID = q.id, isHeader = false, isComplete = q.complete } end
      end,
      GetQuestObjectives = function(questID)
        for _, q in ipairs(s.log) do
          if q.id == questID then
            local out = {}
            for i, o in ipairs(q.objectives) do
              out[i] = { type = o[1], numFulfilled = o[2], numRequired = o[3], finished = o[2] >= o[3] }
            end
            return out
          end
        end
      end,
    },
    C_NamePlate = { GetNamePlateForUnit = function(unit) return s.plates[unit] and s.plates[unit].frame end },
    UnitExists = function(unit) return s.plates[unit] ~= nil end,
    UnitGUID = function(unit)
      local p = s.plates[unit]
      if not p then return nil end
      return s.combat and "SECRET" or p.guid
    end,
    issecretvalue = function(v) return v == "SECRET" end,
    InCombatLockdown = function() return s.combat end,
    UnitIsDead = function(unit)
      local p = s.plates[unit]
      if p and p.dead and s.combat and s.deadSecret then return "SECRET" end
      return p ~= nil and p.dead == true
    end,
    UnitIsTapDenied = function(unit) return s.plates[unit] ~= nil and s.plates[unit].tapped == true end,
    -- Blizzard's colour pass: red, or grey when tagged; it keeps the colour it set on the bar.
    CompactUnitFrame_UpdateHealthColor = function(frame)
      local r, g, b = 1, 0, 0
      if s.plates[frame.unit] and s.plates[frame.unit].tapped then r, g, b = 0.5, 0.5, 0.5 end
      local bar = frame.healthBar
      if r ~= bar.r or g ~= bar.g or b ~= bar.b then
        bar:SetStatusBarColor(r, g, b)
        bar.r, bar.g, bar.b = r, g, b
      end
    end,
  } })
  env.NestieDB = { modules = { Quests = opts.saved } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ns.Data.QuestTargets = { [6] = "7a", [103] = "6A", [200] = "7a 6A" }
  ctl.Fire("ADDON_LOADED", "Nestie")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local t = { s = s, ns = ns, ctl = ctl, env = env, Markers = ns.UI.NameplateMarkers, Marks = ns.Modules.Quests.Marks }
  -- Shows a nameplate for an NPC; blizzard = false: an addon hid Blizzard's unit frame.
  function t.plate(unit, npcID, blizzard)
    local frame = env.CreateFrame("Frame", nil, env.UIParent)
    local uf = env.CreateFrame("Frame", nil, frame)
    frame.UnitFrame, uf.unit = uf, unit
    uf.name = uf:CreateFontString()
    uf.healthBar = env.CreateFrame("StatusBar", nil, uf)
    function uf.healthBar:SetStatusBarColor(r, g, b) self.shown = { r, g, b } end
    function uf.healthBar:GetStatusBarColor() if self.shown then return unpack(self.shown) end end
    if blizzard == false then uf:Hide() end
    s.plates[unit] = { guid = "Creature-0-1-0-1-" .. npcID .. "-0001", frame = frame }
    s.seen[unit] = frame -- kept after the plate leaves
    env.CompactUnitFrame_UpdateHealthColor(uf) -- Blizzard sets the plate up before addons hear of it
    ctl.Fire("NAME_PLATE_UNIT_ADDED", unit)
    return frame
  end
  -- The colour a nameplate's health bar shows, as "r,g,b" with two decimals.
  function t.bar(unit)
    local c = s.seen[unit].UnitFrame.healthBar.shown
    return c and ("%.2f,%.2f,%.2f"):format(c[1], c[2], c[3])
  end
  function t.unplate(unit)
    s.plates[unit] = nil
    ctl.Fire("NAME_PLATE_UNIT_REMOVED", unit)
  end
  function t.on() ns.DB:Set("modules.Quests.nameplates.enabled", true) end
  function t.logChanged()
    ctl.Fire("QUEST_LOG_UPDATE")
    ctl.Advance(0.2)
  end
  -- "icon:token:text" of a unit's mark, or nil.
  function t.mark(unit)
    local m = t.Markers:Get(unit)
    if not (m and m:IsShown()) then return nil end
    return ("%s:%s:%s"):format(m.glyph, m.icon.nestieToken, m.text:IsShown() and m.text:GetText() or "")
  end
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.NESTIE(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  return t
end

-- Quest 7 wants 10 Kobold Vermin (npc 6), quest 6 an item NPC 103 drops; a fresh log per test.
local function LOG()
  return {
    { id = 7, complete = false, objectives = { { "monster", 3, 10 } } },
    { id = 6, complete = false, objectives = { { "item", 0, 1 } } },
  }
end

describe("QuestLog service", function()
  it("reads the log only while someone needs it, and again after log events", function()
    local t = start({ log = { { id = 7, complete = false, objectives = { { "monster", 3, 10 } } } } })
    local QuestLog = t.ns.Services.QuestLog
    local heard = 0
    t.ns.Bus:Listen("NESTIE_QUESTLOG_CHANGED", function() heard = heard + 1 end, "test")
    expect({ QuestLog:IsLive(), QuestLog:Get() }).toEqual({ false, {} })
    QuestLog:Acquire("test")
    expect(QuestLog:Get()[7]).toEqual({ complete = false, objectives = { { type = "monster", finished = false, have = 3, need = 10 } } })
    t.s.log[1].objectives[1][2] = 10
    t.ctl.Fire("QUEST_LOG_UPDATE")
    t.ctl.Fire("QUEST_LOG_UPDATE")
    t.ctl.Advance(0.2)
    expect({ heard, QuestLog:Get()[7].objectives[1].finished }).toEqual({ 2, true }) -- one read for the burst
    QuestLog:Release("test")
    expect({ QuestLog:IsLive(), QuestLog:Get() }).toEqual({ false, {} })
  end)
end)

describe("Nameplate quest marks", function()
  it("start off: nothing listens, no marks", function()
    local t = start({ log = LOG() })
    t.plate("nameplate1", 6)
    expect({ t.mark("nameplate1"), t.Marks:IsRunning(), t.ns.Services.QuestLog:IsLive() }).toEqual({ nil, false, false })
  end)

  it("mark kill targets with a sword and loot targets with a bag, with the number left", function()
    local t = start({ log = LOG() })
    t.plate("nameplate1", 6)
    t.on()
    t.plate("nameplate2", 103)
    t.plate("nameplate3", 99) -- no quest wants it
    expect({ t.mark("nameplate1"), t.mark("nameplate2"), t.mark("nameplate3") })
      .toEqual({ "sword:quest.kill:7", "bag:quest.loot:1", nil })
    expect(t.Markers:Get("nameplate1"):GetParent()).toBe(t.s.plates.nameplate1.frame)
  end)

  it("follow the quest log: fewer left, then gone", function()
    local t = start({ log = LOG() })
    t.on()
    t.plate("nameplate1", 6)
    t.s.log[1].objectives[1][2] = 9
    t.logChanged()
    expect(t.mark("nameplate1")).toBe("sword:quest.kill:1")
    t.s.log[1].objectives[1][2] = 10
    t.logChanged()
    expect(t.mark("nameplate1")).toBeNil()
  end)

  it("follow the settings: kinds, the number, the place", function()
    local t = start({ log = LOG() })
    t.on()
    local plate = t.plate("nameplate1", 200)
    expect(t.mark("nameplate1")).toBe("sword:quest.kill:7")
    t.ns.DB:Set("modules.Quests.nameplates.kill", false)
    expect(t.mark("nameplate1")).toBe("bag:quest.loot:1")
    t.ns.DB:Set("modules.Quests.nameplates.count", false)
    expect(t.mark("nameplate1")).toBe("bag:quest.loot:")
    t.ns.DB:Set("modules.Quests.nameplates.position", "top")
    local point, anchor, relPoint = t.Markers:Get("nameplate1"):GetPoint(1)
    expect({ point, anchor, relPoint }).toEqual({ "BOTTOM", plate.UnitFrame.name, "TOP" })
  end)

  it("keep a gap to the nameplate and put the number on the far side of the glyph", function()
    local t = start({ log = LOG() })
    t.on()
    t.plate("nameplate1", 6)
    local m = t.Markers:Get("nameplate1")
    local gap = 8
    expect({ select(4, m:GetPoint(1)) }).toEqual({ -gap, 0 }) -- left of the name, not touching it
    t.ns.DB:Set("modules.Quests.nameplates.offset", 14)
    m = t.Markers:Get("nameplate1")
    expect({ select(4, m:GetPoint(1)) }).toEqual({ -14, 0 }) -- the player's distance
    t.ns.DB:Set("modules.Quests.nameplates.offset", gap)
    m = t.Markers:Get("nameplate1")
    expect({ m.icon:GetPoint(1) }).toEqual({ "RIGHT", m, "RIGHT", 0, 0 }) -- the glyph next to the nameplate
    local point, anchor, relPoint = m.text:GetPoint(1)
    expect({ point, anchor, relPoint }).toEqual({ "RIGHT", m.icon, "LEFT" }) -- the number outside
    t.ns.DB:Set("modules.Quests.nameplates.position", "right")
    expect({ select(4, m:GetPoint(1)) }).toEqual({ gap, 0 })
    point, anchor, relPoint = m.text:GetPoint(1)
    expect({ point, anchor, relPoint }).toEqual({ "LEFT", m.icon, "RIGHT" })
  end)

  it("anchor to the nameplate when an addon hid Blizzard's unit frame", function()
    local t = start({ log = LOG() })
    t.on()
    local plate = t.plate("nameplate1", 6, false)
    local point, anchor, relPoint = t.Markers:Get("nameplate1"):GetPoint(1)
    expect({ point, anchor, relPoint }).toEqual({ "RIGHT", plate, "LEFT" })
  end)

  it("tint the health bar of quest targets orange when asked, and give Blizzard's colour back", function()
    local t = start({ log = LOG() })
    local ORANGE, RED, GREY = "1.00,0.65,0.30", "1.00,0.00,0.00", "0.50,0.50,0.50"
    t.on()
    t.plate("nameplate1", 6)
    t.plate("nameplate2", 99) -- no quest wants it
    expect({ t.bar("nameplate1"), t.bar("nameplate2") }).toEqual({ RED, RED }) -- off by default
    t.ns.DB:Set("modules.Quests.nameplates.tint", true)
    t.plate("nameplate3", 103)
    expect({ t.bar("nameplate1"), t.bar("nameplate2"), t.bar("nameplate3") }).toEqual({ ORANGE, RED, ORANGE })
    -- Blizzard's own colour pass runs again: the tint stays, a tagged creature turns grey.
    local uf = t.s.plates.nameplate1.frame.UnitFrame
    t.env.CompactUnitFrame_UpdateHealthColor(uf)
    expect(t.bar("nameplate1")).toBe(ORANGE)
    t.s.plates.nameplate1.tapped = true
    t.env.CompactUnitFrame_UpdateHealthColor(uf)
    expect(t.bar("nameplate1")).toBe(GREY)
    -- The quest is done: Blizzard's colour comes back; the plate leaving untints it too.
    t.s.log[2].objectives[1][2] = 1
    t.logChanged()
    expect({ t.mark("nameplate3"), t.bar("nameplate3") }).toEqual({ nil, RED })
    t.unplate("nameplate1")
    expect({ t.bar("nameplate1"), t.Markers:TintOf(uf) }).toEqual({ GREY, nil })
    t.ns.DB:Set("modules.Quests.nameplates.tint", false)
    t.plate("nameplate4", 6)
    expect(t.bar("nameplate4")).toBe(RED)
    expect(t.ctl.errors).toEqual({})
  end)

  it("leave a nameplate another addon draws as it is: the mark shows, its colour stays", function()
    local t = start({ log = LOG(), saved = { nameplates = { enabled = true, tint = true } } })
    local plate = t.plate("nameplate1", 6, false)
    expect({ t.mark("nameplate1"), t.Markers:TintOf(plate.UnitFrame), t.bar("nameplate1") })
      .toEqual({ "sword:quest.kill:7", nil, "1.00,0.00,0.00" })
  end)

  it("leave a mob as it dies, also when its corpse's nameplate stays (user report, 2026-11-05)", function()
    local t = start({ log = LOG() })
    t.on()
    t.plate("nameplate1", 6)
    t.plate("nameplate2", 6)
    expect({ t.mark("nameplate1"), t.mark("nameplate2") }).toEqual({ "sword:quest.kill:7", "sword:quest.kill:7" })
    t.s.plates.nameplate1.dead = true
    t.ctl.Fire("UNIT_HEALTH", "nameplate1")
    expect({ t.mark("nameplate1"), t.mark("nameplate2") }).toEqual({ nil, "sword:quest.kill:7" })
    t.s.log[1].objectives[1][2] = 4 -- the kill counted: the living one shows one fewer, the corpse nothing
    t.logChanged()
    expect({ t.mark("nameplate1"), t.mark("nameplate2") }).toEqual({ nil, "sword:quest.kill:6" })
    t.plate("nameplate3", 6) -- a corpse's nameplate that appears later
    t.s.plates.nameplate3.dead = true
    t.logChanged()
    expect(t.mark("nameplate3")).toBeNil()
    expect(t.ctl.errors).toEqual({})
  end)

  it("keep a mark while death is hidden in combat, and drop it after the fight", function()
    local t = start({ log = LOG() })
    t.on()
    t.plate("nameplate1", 6)
    t.s.combat, t.s.deadSecret = true, true
    t.s.plates.nameplate1.dead = true
    t.ctl.Fire("UNIT_HEALTH", "nameplate1")
    expect(t.mark("nameplate1")).toBe("sword:quest.kill:7")
    t.s.combat = false
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(t.mark("nameplate1")).toBeNil()
    expect(t.ctl.errors).toEqual({})
  end)

  it("skip nameplates whose GUID is secret in combat, and catch up after it", function()
    local t = start({ log = LOG() })
    t.on()
    t.plate("nameplate1", 6)
    t.s.combat = true
    t.plate("nameplate2", 103)
    expect({ t.mark("nameplate1"), t.mark("nameplate2") }).toEqual({ "sword:quest.kill:7", nil })
    t.s.combat = false
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(t.mark("nameplate2")).toBe("bag:quest.loot:1")
    expect(t.ctl.errors).toEqual({})
  end)

  it("leave with their nameplate, and all go with the module, the switch or safe mode", function()
    local t = start({ log = LOG() })
    t.on()
    t.plate("nameplate1", 6)
    t.plate("nameplate2", 103)
    t.unplate("nameplate1")
    expect({ t.mark("nameplate1"), t.Markers:Count() }).toEqual({ nil, 1 })
    t.ns.Integrations:SetSafeMode(true)
    expect({ t.Markers:Count(), t.Marks:IsRunning() }).toEqual({ 0, false })
    t.ns.Integrations:SetSafeMode(false)
    expect(t.Markers:Count()).toBe(1)
    t.ns.ModuleManager:SetEnabled("Quests", false)
    expect({ t.Markers:Count(), t.ns.Services.QuestLog:IsLive() }).toEqual({ 0, false })
  end)

  it("are explained by /nestie debug quests <npcID>", function()
    local t = start({ log = LOG() })
    local out = t.run("debug quests 200")
    expect(out).toContain("NPC 200 is a target of: quest 7 (kill objective 1), quest 6 (item objective 1)")
    expect(out).toContain("Mark now: kill · left: 7")
    expect(t.run("debug quests 99")).toContain("NPC 99 is no quest's target in the data.")
    expect(t.run("debug quests")).toContain("nameplate marks: off (0 shown)")
  end)
end)
