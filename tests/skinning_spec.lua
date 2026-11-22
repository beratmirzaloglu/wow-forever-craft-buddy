-- Skinnable corpse mark (P31, docs/24-FEATURE-PROFESSIONS.md §Deri yüzülebilir ceset, ADR-065): the skill a
-- corpse needs, the game's skinning cursors, the verdict, and the mark against a fake client: the nameplate
-- option and the interact key's soft targeting held while the mark runs (out of combat); the corpse in reach
-- and every corpse the game leaves a nameplate on get CraftBuddy's beacon; loot, a skill too low, combat,
-- learning Skinning, the switch, the module, safe mode, the player's own options and one-key fishing holding
-- the same option.

local Logic
do
  local env = T.WoW.NewEnv()
  Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.Professions.Logic
end

describe("Professions.Logic: skinning", function()
  it("asks the classic skill for a corpse's level, at least 1, nothing for a boss", function()
    expect({ Logic.SkinningRequired(5, 1), Logic.SkinningRequired(15, 40), Logic.SkinningRequired(20, 99),
      Logic.SkinningRequired(20, 100), Logic.SkinningRequired(60, 300), Logic.SkinningRequired(-1, 50),
      Logic.SkinningRequired(nil, 50) }).toEqual({ 1, 50, 100, 100, 300, nil, nil })
  end)

  it("knows the game's skinning cursors, not the engineering or battleground ones", function()
    expect({ Logic.CursorKind(131035), Logic.CursorKind(131062), Logic.CursorKind(131025),
      Logic.CursorKind("Interface\\Cursor\\UnableSkin"), Logic.CursorKind("Interface\\Cursor\\Skin.blp"),
      Logic.CursorKind("Interface\\Cursor\\EngineerSkin"), Logic.CursorKind("Interface\\Cursor\\SkinHorde"),
      Logic.CursorKind("Cursor_Mine_64"), Logic.CursorKind(nil) })
      .toEqual({ "skin", "unable", nil, "unable", "skin", nil, nil, nil, nil })
  end)

  it("marks a dead beast the tooltip calls Skinnable, ready or too low by its level", function()
    local corpse = { dead = true, player = false, line = "leather", level = 15 }
    expect({ Logic.SkinVerdict(corpse, 50), Logic.SkinVerdict(corpse, 49), Logic.SkinVerdict(corpse, nil) })
      .toEqual({ "ready", "low", nil })
  end)

  it("leaves out the living, players, other professions' corpses and corpses with nothing to skin", function()
    expect({
      Logic.SkinVerdict({ dead = false, player = false, line = "leather", level = 5 }, 100),
      Logic.SkinVerdict({ dead = true, player = true, line = "leather", level = 5 }, 100),
      Logic.SkinVerdict({ dead = true, player = false, line = "herb", level = 5, cursor = "skin" }, 100),
      Logic.SkinVerdict({ dead = true, player = false, level = 5 }, 100),
    }).toEqual({ nil, nil, nil, nil })
  end)

  it("takes the cursor without a tooltip line, and its grey for a boss's unknown level", function()
    expect({
      Logic.SkinVerdict({ dead = true, player = false, level = 12, cursor = "skin" }, 30),
      Logic.SkinVerdict({ dead = true, player = false, level = 12, cursor = "unable" }, 10),
      Logic.SkinVerdict({ dead = true, player = false, line = "leather", level = -1, cursor = "unable" }, 300),
      Logic.SkinVerdict({ dead = true, player = false, line = "leather", level = -1, cursor = "skin" }, 300),
      Logic.SkinVerdict({ dead = true, player = false, line = "leather", level = -1 }, 300),
    }).toEqual({ "ready", "low", "low", "ready", "ready" })
  end)

  it("holds the interact key's soft targeting only when the player's own does not find the corpse", function()
    expect({ Logic.InteractReach("0"), Logic.InteractReach("1"), Logic.InteractReach("2"), Logic.InteractReach("3"),
      Logic.InteractReach(nil) }).toEqual({ "3", "3", nil, nil, nil })
  end)
end)

---------------------------------------------------------------------------
-- A fake client: units by id, the soft interact target (s.soft names a unit), and the nameplates the game
-- gives while SoftTargetNameplateInteract is 1: the soft target's, and with opts.keep every corpse's (what
-- Forever Loot Sparkles saw, V130). s.extra[id] = true: a nameplate for another reason (the player's options).
---------------------------------------------------------------------------

local function start(opts)
  opts = opts or {}
  local s = { cvars = { SoftTargetInteract = opts.interact or "0", SoftTargetNameplateInteract = opts.plates or "0" },
    skill = opts.skill, units = {}, soft = nil, plates = {}, tokenOf = {}, extra = {}, lockdown = false, n = 0 }
  local ctl, env
  local function unitOf(token)
    if token == "softinteract" then return s.soft and s.units[s.soft] end
    if s.plates[token] then return s.units[s.plates[token].unit] end
    return s.units[token]
  end
  local function sync()
    local want = {}
    for id in pairs(s.extra) do want[id] = true end
    if s.cvars.SoftTargetNameplateInteract == "1" then
      if s.soft and s.units[s.soft] then want[s.soft] = true end
      if opts.keep then
        for id, u in pairs(s.units) do if u.dead then want[id] = true end end
      end
    end
    for id, token in pairs(s.tokenOf) do
      if not want[id] then
        s.tokenOf[id], s.plates[token] = nil, nil
        ctl.Fire("NAME_PLATE_UNIT_REMOVED", token)
      end
    end
    local ids = {}
    for id in pairs(want) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
      if not s.tokenOf[id] then
        s.n = s.n + 1
        local token = "nameplate" .. s.n
        local frame = env.CreateFrame("Frame", nil, env.UIParent)
        frame.UnitFrame = env.CreateFrame("Frame", nil, frame) -- Blizzard's own unit frame, with its soft target icon
        frame.UnitFrame.SoftTargetFrame = env.CreateFrame("Frame", nil, frame.UnitFrame)
        s.tokenOf[id], s.plates[token] = token, { unit = id, frame = frame }
        ctl.Fire("NAME_PLATE_UNIT_ADDED", token)
      end
    end
  end
  s.sync = sync
  env, ctl = T.WoW.NewEnv({ globals = {
    UISpecialFrames = {},
    InCombatLockdown = function() return s.lockdown end,
    issecretvalue = function(v) return v == "SECRET" end,
    UNIT_SKINNABLE_LEATHER = "Skinnable",
    CompactUnitFrame_UpdateCenterStatusIcon = function(frame) frame:SetAlpha(1) end, -- the game's range alpha
    UNIT_SKINNABLE_HERB = "Requires Herbalism",
    C_SkillInfo = { GetSkillLineInfoByID = function(id)
      if id == 393 and s.skill then return { name = "Skinning", rank = s.skill, maxRank = 150 } end
    end },
    C_CVar = {
      GetCVar = function(name) return s.cvars[name] end,
      SetCVar = function(name, value)
        if s.lockdown and name:find("^SoftTarget") then return false end
        s.cvars[name] = tostring(value)
        if ctl then ctl.Fire("CVAR_UPDATE", name, tostring(value)) end
        sync()
        return true
      end,
    },
    C_NamePlate = { GetNamePlateForUnit = function(token)
      if token == "softinteract" then
        local own = s.soft and s.tokenOf[s.soft]
        return own and s.plates[own].frame
      end
      return s.plates[token] and s.plates[token].frame
    end },
    UnitExists = function(token) return unitOf(token) ~= nil end,
    UnitGUID = function(token) local u = unitOf(token) return u and u.guid end,
    UnitIsDead = function(token) local u = unitOf(token) return u ~= nil and u.dead == true end,
    UnitIsPlayer = function(token) local u = unitOf(token) return u ~= nil and u.player == true end,
    UnitLevel = function(token) local u = unitOf(token) return u and u.level end,
    C_TooltipInfo = { GetUnit = function(token)
      local u = unitOf(token)
      if not u then return nil end
      local lines = { { leftText = u.name or "Plainstrider" } }
      if u.line then lines[2] = { leftText = u.line } end
      return { lines = lines }
    end },
    SetUnitCursorTexture = function(texture, token)
      local u = unitOf(token)
      if not (u and u.cursor) then return false end
      local file = u.cursor
      local atlas = type(file) == "string" and not file:find("\\", 1, true) and file or nil -- Forever's cursors are atlases ("Crosshair_Skin_64")
      texture.GetTexture = function() return file end
      texture.GetAtlas = function() return atlas end
      return true
    end,
  } })
  env.CraftBuddyDB = { modules = { Professions = opts.saved } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local t = { s = s, ns = ns, ctl = ctl, env = env, Beacons = ns.UI.NameplateBeacons,
    Skinning = ns.Modules.Professions.Skinning, M = ns.Modules.Professions.Module }
  function t.on(value) ns.DB:Set("modules.Professions.skinning.enabled", value ~= false) ctl.Advance(0) end
  -- A corpse (or a living mob) the test can put in reach.
  function t.corpse(id, fields)
    local u = { guid = "Creature-0-1-0-1-2955-000" .. id, dead = true, player = false, level = 12, line = "Skinnable" }
    for k, v in pairs(fields or {}) do u[k] = v end
    s.units[id] = u
    sync()
    return u
  end
  -- The player turns to a unit (nil: nothing in reach).
  function t.face(id)
    s.soft = id
    sync()
    ctl.Fire("PLAYER_SOFT_INTERACT_CHANGED", nil, id and s.units[id] and s.units[id].guid)
  end
  -- The beacon on a unit's nameplate (the one in reach by default), nil without one.
  function t.mark(id)
    local token = s.tokenOf[id or s.soft or ""]
    return token and t.Beacons:Get(token) or nil
  end
  return t
end

describe("Skinnable corpse mark", function()
  it("is off by default: nothing held, nothing watched", function()
    local t = start({ skill = 50 })
    t.corpse("wolf")
    t.face("wolf")
    expect({ t.Skinning:IsRunning(), t.s.cvars.SoftTargetInteract, t.s.cvars.SoftTargetNameplateInteract, t.mark() })
      .toEqual({ false, "0", "0", nil })
    expect(t.ns.Events:Has("PLAYER_SOFT_INTERACT_CHANGED")).toBe(false)
  end)

  it("holds the interact options while it runs and lights the corpse in reach, gone when the player turns away", function()
    local t = start({ skill = 50 })
    t.on()
    expect({ t.Skinning:IsRunning(), t.s.cvars.SoftTargetInteract, t.s.cvars.SoftTargetNameplateInteract })
      .toEqual({ true, "3", "0" }) -- the nameplate option only while a corpse to skin is in front
    t.corpse("wolf")
    t.face("wolf")
    local b = t.mark()
    -- the game's coloured hide where its soft target icon sits, the nameplate's own frame see-through (2026-11-22)
    local uf = t.s.plates[t.s.tokenOf.wolf].frame.UnitFrame
    expect({ b ~= nil, b and b.icon, b and b.calm, b and b.file, b and b.glow.craftbuddyToken, uf:GetAlpha() })
      .toEqual({ true, "pelt", false, 131035, "skin.glow", 0 })
    t.face(nil)
    expect({ t.s.cvars.SoftTargetNameplateInteract, t.Beacons:Count(), uf:GetAlpha() }).toEqual({ "0", 0, 1 })
    expect(t.ctl.errors).toEqual({})
  end)

  it("copies the game's hide: grey and still from afar, coloured and glowing in reach (user request 2026-11-22)", function()
    local t = start({ skill = 50 })
    t.on()
    local wolf = t.corpse("wolf", { cursor = "Interface\\Cursor\\UnableSkin" }) -- the game greys it from afar
    t.face("wolf")
    local b = t.mark()
    expect({ b.cursor, b.glowless, b.glow:IsShown(), b.calm }).toEqual({ true, true, false, true })
    wolf.cursor = "Interface\\Cursor\\Skin" -- in reach
    t.ctl.Advance(t.Skinning.TICK)
    b = t.mark()
    expect({ b.cursor, b.glowless, b.glow:IsShown(), b.calm, b.glyph:GetWidth() })
      .toEqual({ true, false, true, false, t.ns.UI.Theme.size.beaconFile })
    expect(t.ctl.errors).toEqual({})
  end)

  it("lights three corpses at once when the game leaves each its nameplate (P31-7)", function()
    local t = start({ skill = 50, keep = true })
    t.on()
    t.corpse("wolf1")
    t.corpse("wolf2")
    t.corpse("wolf3", { level = 15 }) -- needs 50: still ready
    t.corpse("boar", { dead = false })
    t.face("wolf1")
    expect({ t.Beacons:Count(), t.mark("wolf1") ~= nil, t.mark("wolf2") ~= nil, t.mark("wolf3") ~= nil })
      .toEqual({ 3, true, true, true })
    t.s.units.wolf2.line = false -- skinned
    t.ctl.Advance(t.Skinning.TICK)
    expect({ t.Beacons:Count(), t.mark("wolf2") }).toEqual({ 2, nil })
  end)

  it("waits for the loot: a corpse turns skinnable once the loot window closes", function()
    local t = start({ skill = 50 })
    t.on()
    local wolf = t.corpse("wolf", { line = false })
    t.face("wolf")
    -- a lootable corpse gets no nameplate from CraftBuddy (user report 2026-11-14: its health bar showed)
    expect({ t.mark(), t.Skinning:State().ticking, t.s.cvars.SoftTargetNameplateInteract }).toEqual({ nil, true, "0" })
    wolf.line = "Skinnable"
    t.ctl.Fire("LOOT_CLOSED")
    t.ctl.Advance(t.Skinning.LOOT_DELAY)
    expect(t.mark() ~= nil).toBe(true)
  end)

  it("catches a corpse someone else looted with the slow look, and lets it go once skinned", function()
    local t = start({ skill = 50 })
    t.on()
    local wolf = t.corpse("wolf", { line = false })
    t.face("wolf")
    wolf.line = "Skinnable"
    t.ctl.Advance(t.Skinning.TICK)
    expect(t.mark() ~= nil).toBe(true)
    wolf.line = false -- skinned: the flag is gone
    t.ctl.Advance(t.Skinning.TICK)
    expect(t.mark()).toBeNil()
  end)

  it("marks a corpse the skill is too low for in grey and still, or not at all when asked", function()
    local t = start({ skill = 40 })
    t.on()
    t.corpse("wolf", { level = 15 }) -- needs 50
    t.face("wolf")
    local b = t.mark()
    expect({ b ~= nil, b and b.calm, b and b.file }).toEqual({ true, true, 131062 })
    t.ns.DB:Set("modules.Professions.skinning.low", false)
    t.ctl.Advance(0)
    expect(t.mark()).toBeNil()
  end)

  it("leaves living mobs, players and herb corpses alone", function()
    local t = start({ skill = 300, keep = true })
    t.on()
    t.corpse("boar", { dead = false })
    t.face("boar")
    t.corpse("rogue", { player = true })
    t.face("rogue")
    t.corpse("treant", { line = "Requires Herbalism" })
    t.face("treant")
    expect(t.Beacons:Count()).toBe(0)
  end)

  it("reads a boss by the cursor: greyed means the skill is too low", function()
    local t = start({ skill = 280 })
    t.on()
    t.corpse("boss", { level = -1, cursor = 131062 })
    t.face("boss")
    expect(t.mark() and t.mark().calm).toBe(true)
    t.s.units.boss.cursor = 131035
    t.ctl.Advance(t.Skinning.TICK)
    expect(t.mark() and t.mark().calm).toBe(false)
  end)

  it("marks a corpse's nameplate the player's own options keep up", function()
    local t = start({ skill = 50 })
    t.on()
    t.corpse("wolf")
    t.s.extra.wolf = true
    t.s.sync()
    expect(t.mark("wolf") ~= nil).toBe(true)
    t.s.extra.wolf = nil
    t.s.sync()
    expect(t.Beacons:Count()).toBe(0)
  end)

  it("hangs the mark on the soft target's own nameplate when the game names no nameplate unit for it", function()
    local t = start({ skill = 50 })
    t.on()
    t.corpse("wolf")
    local frame = t.env.CreateFrame("Frame", nil, t.env.UIParent)
    t.env.C_NamePlate.GetNamePlateForUnit = function(token)
      if token == "softinteract" and t.s.soft then return frame end
    end
    t.face("wolf")
    expect({ t.Beacons:Get("softinteract") ~= nil, t.Beacons:Get("softinteract").plate == frame }).toEqual({ true, true })
    t.face(nil)
    expect(t.Beacons:Get("softinteract")).toBeNil()
  end)

  it("lets the nameplates go when combat starts and holds them again after it", function()
    local t = start({ skill = 50, keep = true })
    t.on()
    t.corpse("wolf1")
    t.corpse("wolf2")
    t.face("wolf1")
    t.ctl.Fire("PLAYER_REGEN_DISABLED")
    t.s.lockdown = true
    expect({ t.s.cvars.SoftTargetNameplateInteract, t.Beacons:Count(), t.Skinning:State().ticking }).toEqual({ "0", 0, false })
    t.ctl.Advance(1)
    expect(t.Beacons:Count()).toBe(0)
    t.s.lockdown = false
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect({ t.s.cvars.SoftTargetNameplateInteract, t.Beacons:Count() }).toEqual({ "1", 2 })
  end)

  it("gives the nameplate's own frame its look back when combat starts and when the game takes the nameplate back", function()
    local t = start({ skill = 50 })
    t.on()
    t.corpse("wolf")
    t.s.extra.wolf = true -- the player's own options keep its nameplate through the fight
    t.face("wolf")
    local frame = t.s.plates[t.s.tokenOf.wolf].frame
    expect(frame.UnitFrame:GetAlpha()).toBe(0)
    t.env.CompactUnitFrame_UpdateCenterStatusIcon(frame.UnitFrame) -- the game's status update puts its alpha back
    expect(frame.UnitFrame:GetAlpha()).toBe(0)
    t.ctl.Fire("PLAYER_REGEN_DISABLED")
    expect(frame.UnitFrame:GetAlpha()).toBe(1)
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(frame.UnitFrame:GetAlpha()).toBe(0)
    t.s.extra.wolf = nil
    t.face(nil) -- the nameplate goes back to the game's pool: seen again on another unit, it must show
    expect({ frame.UnitFrame:GetAlpha(), t.Beacons:Count() }).toEqual({ 1, 0 })
    expect(t.ctl.errors).toEqual({})
  end)

  it("leaves a nameplate addon's frames alone: Platynator took the game's unit frame (user report 2026-11-22)", function()
    local t = start({ skill = 50 })
    t.on()
    t.corpse("wolf")
    t.face("wolf")
    local frame = t.s.plates[t.s.tokenOf.wolf].frame
    t.face(nil)
    -- Platynator parents the game's unit frame to a hidden frame of its own and draws its nameplate itself
    local hidden = t.env.CreateFrame("Frame")
    frame.UnitFrame:SetParent(hidden)
    t.face("wolf")
    expect({ t.mark() ~= nil, frame.UnitFrame:GetAlpha() }).toEqual({ true, 1 }) -- the hide still shows; theirs untouched
    t.face(nil)
    expect(frame.UnitFrame:GetAlpha()).toBe(1)
    expect(t.ctl.errors).toEqual({})
  end)

  it("only glows behind a nameplate addon's own hide, and shows its own when there is none (user request 2026-11-22)", function()
    local t = start({ skill = 50 })
    t.on()
    t.corpse("wolf", { cursor = "Crosshair_Skin_64" }) -- Forever's skinning cursor, in reach
    t.face("wolf")
    local b = t.mark()
    expect({ b.other, b.glyph:IsShown(), b.glow:IsShown() }).toEqual({ false, true, true }) -- no other icon: ours
    -- Platynator draws the cursor's icon as a texture of the nameplate itself
    local frame = t.s.plates[t.s.tokenOf.wolf].frame
    local theirs = frame:CreateTexture()
    theirs.GetAtlas = function() return "Crosshair_Skin_64" end
    theirs:Show()
    t.ctl.Advance(t.Skinning.TICK)
    b = t.mark()
    expect({ b.other == theirs, b.glyph:IsShown(), b.glow:IsShown() }).toEqual({ true, false, true }) -- only the glow
    theirs:Hide() -- the addon hides its icon: ours again
    t.ctl.Advance(t.Skinning.TICK)
    expect({ t.mark().other, t.mark().glyph:IsShown() }).toEqual({ false, true })
    -- a newer Platynator: the icon on its own frame on the nameplate
    local display = t.env.CreateFrame("Frame", nil, frame)
    local onDisplay = display:CreateTexture()
    onDisplay.GetAtlas = function() return "Crosshair_Skin_64" end
    onDisplay:Show()
    t.ctl.Advance(t.Skinning.TICK)
    expect({ t.mark().other == onDisplay, t.mark().glyph:IsShown() }).toEqual({ true, false })
    expect(t.ctl.errors).toEqual({})
  end)

  it("waits until Skinning is learned, then starts by itself", function()
    local t = start()
    t.on()
    expect({ t.Skinning:IsRunning(), t.Skinning:Knows(), t.s.cvars.SoftTargetInteract, t.s.cvars.SoftTargetNameplateInteract })
      .toEqual({ false, false, "0", "0" })
    t.s.skill = 1
    t.ctl.Fire("SKILL_LINES_CHANGED")
    t.ctl.Advance(0)
    expect({ t.Skinning:IsRunning(), t.s.cvars.SoftTargetInteract, t.s.cvars.SoftTargetNameplateInteract })
      .toEqual({ true, "3", "0" })
  end)

  it("puts the player's options back when switched off, when the module goes off and in safe mode", function()
    local t = start({ skill = 50 })
    t.on()
    t.corpse("wolf")
    t.face("wolf")
    t.on(false)
    expect({ t.s.cvars.SoftTargetInteract, t.s.cvars.SoftTargetNameplateInteract, t.Beacons:Count(), t.Skinning:IsRunning() })
      .toEqual({ "0", "0", 0, false })
    expect(t.ns.Events:Has("PLAYER_SOFT_INTERACT_CHANGED")).toBe(false)
    t.on()
    t.face("wolf")
    t.ns.ModuleManager:SetEnabled("Professions", false)
    expect({ t.s.cvars.SoftTargetInteract, t.s.cvars.SoftTargetNameplateInteract, t.Beacons:Count() }).toEqual({ "0", "0", 0 })
    t.ns.ModuleManager:SetEnabled("Professions", true)
    t.ctl.Advance(0)
    t.face("wolf")
    expect(t.mark() ~= nil).toBe(true)
    t.ns.Integrations:SetSafeMode(true)
    expect({ t.s.cvars.SoftTargetInteract, t.s.cvars.SoftTargetNameplateInteract, t.Beacons:Count() }).toEqual({ "0", "0", 0 })
    expect(t.ctl.errors).toEqual({})
  end)

  it("keeps the player's own options, and says so when the player turns them off", function()
    local t = start({ skill = 50, interact = "2", plates = "1" })
    t.on()
    expect({ t.s.cvars.SoftTargetInteract, t.Skinning:ReachOff(), t.Skinning:PlatesOff() }).toEqual({ "2", false, false })
    t.s.cvars.SoftTargetInteract = "0"
    t.ctl.Fire("CVAR_UPDATE", "SoftTargetInteract", "0")
    expect(t.Skinning:ReachOff()).toBe(true)
    t.on(false)
    expect(t.s.cvars.SoftTargetNameplateInteract).toBe("1") -- it was the player's own
    t.on()
    expect({ t.s.cvars.SoftTargetInteract, t.Skinning:ReachOff() }).toEqual({ "3", false })
  end)

  it("does not write the nameplate option again once the player turned it off, not even after combat", function()
    local t = start({ skill = 50 })
    t.on()
    t.corpse("wolf")
    t.face("wolf")
    t.s.cvars.SoftTargetNameplateInteract = "0"
    t.ctl.Fire("CVAR_UPDATE", "SoftTargetNameplateInteract", "0")
    t.s.sync()
    t.ctl.Advance(t.Skinning.TICK * 2)
    t.ctl.Fire("PLAYER_REGEN_DISABLED")
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect({ t.s.cvars.SoftTargetNameplateInteract, t.mark(), t.Skinning:PlatesOff() }).toEqual({ "0", nil, true })
    t.on(false)
    t.on()
    expect({ t.s.cvars.SoftTargetNameplateInteract, t.Skinning:PlatesOff() }).toEqual({ "1", false })
  end)

  it("keeps the interact key on through a fishing cast, which holds the same option", function()
    local t = start({ skill = 50 })
    t.on()
    local Guard, Fishing = t.ns.Services.CVarGuard, t.ns.Modules.Professions.Fishing
    Guard:Apply(Fishing.INTERACT_OWNER, t.ns.Modules.Professions.Logic.INTERACT_CVARS)
    Guard:Release(Fishing.INTERACT_OWNER)
    expect({ t.s.cvars.SoftTargetInteract, Guard:IsHeld(t.Skinning.REACH_OWNER) }).toEqual({ "3", true })
    t.on(false)
    expect(t.s.cvars.SoftTargetInteract).toBe("0")
  end)

  it("tells /craftbuddy debug skinning what it sees", function()
    local t = start({ skill = 50 })
    t.on()
    t.corpse("wolf")
    t.face("wolf")
    t.env.SlashCmdList.CRAFTBUDDY("debug skinning")
    local text = t.ctl.ChatText()
    expect(text).toContain("Skinning mark: running yes · skill 50")
    expect(text).toContain("tooltip leather")
    expect(text).toContain("verdict ready")
    expect(t.ctl.errors).toEqual({})
  end)

  it("has its card on the page, with a note while Skinning is not learned", function()
    local t = start()
    local Page = t.ns.Modules.Professions.Page
    local card
    for _, g in ipairs(Page.Groups()) do if g.id == "skinning" then card = g end end
    local notKnown
    for _, row in ipairs(card.rows) do if row.labelKey == "SKINNING_NOT_KNOWN" then notKnown = row end end
    expect({ card.section, card.icon, card.switch.get(), notKnown.visible() }).toEqual({ "PROF_SECTION_SESSIONS", "pelt", false, true })
    t.s.skill = 10
    expect(notKnown.visible()).toBe(false)
  end)
  it("makes the skinning key interact only while a corpse it may skin is in front (user request 2026-11-22)", function()
    local t = start({ skill = 50 })
    local C, overrides = t.ns.Compat, {}
    C.SetOverrideAction = function(_, key, action) overrides[key] = action return true end
    C.ClearOverrideBindings = function() overrides = {} return true end
    expect(t.M.defaults.skinning.key).toBe(false)
    t.on()
    t.Skinning:SetKey("G")
    t.corpse("wolf")
    t.corpse("bear", { level = 30 }) -- needs 150: grey
    t.face("wolf")
    expect({ t.Skinning:GetKeyBinding(), overrides.G }).toEqual({ "G", "INTERACTTARGET" })
    t.face("bear")
    expect({ t.Skinning:GetKeyBinding(), overrides.G }).toEqual({ nil, nil })
    t.face("wolf")
    t.ctl.Fire("PLAYER_REGEN_DISABLED") -- a fight: let go before the lockdown
    expect(t.Skinning:GetKeyBinding()).toBeNil()
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(t.Skinning:GetKeyBinding()).toBe("G")
    t.face(nil)
    expect(t.Skinning:GetKeyBinding()).toBeNil()
    t.face("wolf")
    t.on(false) -- the mark off: the key is the player's again
    expect({ t.Skinning:GetKeyBinding(), overrides.G }).toEqual({ nil, nil })
    t.on()
    t.Skinning:SetKey(nil)
    expect({ t.Skinning:GetKeyBinding(), t.ns.DB:Get("modules.Professions.skinning.key") }).toEqual({ nil, false })
    expect(t.ctl.errors).toEqual({})
  end)
end)
