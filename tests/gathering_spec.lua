-- C3-6, C3-8, C4-1 … C4-4: gold per hour by place, node memory, the glows' reading of the game's cursor, catch
-- alerts, disenchant's list and macro, and the tooltips' lines. Each listens only while its switch is on.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {}, IsFishingLoot = function() return true end } })
local P = ns.Modules.Professions
local Logic = P.Logic
local CG = ns.Modules.Conveniences.Glows -- the glows moved to Conveniences (2026-11-24)

describe("Analysis and node memory", function()
  it("sums gold per hour by place, the best first, from a minute on", function()
    local history = {
      { kind = "mining", zone = "Redridge", duration = 1800, value = 3000, money = 0 },
      { kind = "mining", zone = "Redridge", duration = 1800, value = 1000, money = 0 },
      { kind = "mining", zone = "Wetlands", duration = 3600, value = 9000, money = 0 },
      { kind = "herbalism", zone = "Wetlands", duration = 3600, value = 1, money = 0 },
      { kind = "mining", zone = "Duskwood", duration = 30, value = 99999, money = 0 },
    }
    local rates = Logic.ZoneRates(history, "mining")
    expect({ #rates, rates[1].zone, rates[1].perHour, rates[2].zone, rates[2].perHour, rates[2].sessions })
      .toEqual({ 2, "Wetlands", 9000, "Redridge", 4000, 2 })
  end)

  it("remembers a node once, counting it again when close, and finds the nearest", function()
    local nodes = {}
    Logic.RememberNode(nodes, 0.5, 0.5, "mining", 1)
    Logic.RememberNode(nodes, 0.502, 0.501, "mining", 2)
    Logic.RememberNode(nodes, 0.7, 0.7, "mining", 3)
    Logic.RememberNode(nodes, 0.5, 0.5, "herbalism", 4)
    expect({ #nodes, nodes[1].seen }).toEqual({ 3, 2 })
    expect(Logic.NearestNode(nodes, 0.68, 0.69, "mining").x).toBe(0.7)
    expect(P.Nodes:IsListening()).toBe(false)
    ns.DB:Set("modules.Professions.nodes.enabled", true)
    expect(P.Nodes:IsListening()).toBe(true)
    ns.DB:Set("modules.Professions.nodes.enabled", false)
    expect(P.Nodes:IsListening()).toBe(false)
  end)
end)

describe("Glows", function()
  it("reads what an object is from the game's cursor over it", function()
    local K = CG.KindOf
    expect({ K("Interface\\Cursor\\Mine") }).toEqual({ "ore", false })
    expect({ K("Interface\\Cursor\\UnableGatherHerbs") }).toEqual({ "herb", true })
    expect({ K("questinteract") }).toEqual({ "quest", false })
    expect({ K("Interface\\Cursor\\Pickup") }).toEqual({ "chest", false })
    expect(K("Interface\\Cursor\\Point")).toBeNil()
    -- Forever gives file IDs (interface/cursor/*.blp)
    expect({ K(131025) }).toEqual({ "ore", false })
    expect({ K(131052) }).toEqual({ "ore", true })
    expect({ K(131018) }).toEqual({ "herb", false })
    expect({ K(1006596) }).toEqual({ "quest", false })
    expect({ K(131027) }).toEqual({ "chest", false })
    expect({ K(131035), (K("uicursorgather2x")) }).toEqual({ nil, "herb" }) -- the skinning knife is no node
  end)

  it("hangs a big, strong beacon on the vein in front", function()
    local B = ns.UI.NameplateBeacons
    local plate = env.CreateFrame("Frame", nil, env.UIParent)
    local getPlate = ns.Compat.GetNamePlate
    ns.Compat.GetNamePlate = function() return plate end
    expect(B:Set("softinteract", CG.LOOK.ore)).toBe(true)
    local b = B:Get("softinteract")
    expect({ b:GetScale(), b.halo:IsShown(), b.strong }).toEqual({ CG.SCALE, true, true })
    B:Set("softinteract", CG.LOOK.low)
    expect({ b.halo:IsShown(), b.strong }).toEqual({ false, false })
    B:Clear("softinteract")
    ns.Compat.GetNamePlate = getPlate
  end)

  it("finds the object's nameplate by its GUID when the soft target's token has none", function()
    local C = ns.Compat
    local plate = env.CreateFrame("Frame", nil, env.UIParent)
    plate.namePlateUnitToken = "nameplate4"
    env.C_NamePlate = env.C_NamePlate or {}
    local getPlates, unitGUID = env.C_NamePlate.GetNamePlates, C.UnitGUID
    env.C_NamePlate.GetNamePlates = function() return { plate } end
    C.UnitGUID = function(unit) return unit == "nameplate4" and "GameObject-0-1-2-3-1731-ABC" or nil end
    expect({ C.GetNamePlateByGUID("GameObject-0-1-2-3-1731-ABC") }).toEqual({ plate, "nameplate4" })
    expect({ C.GetNamePlateByGUID("GameObject-other"), C.CountNamePlates() }).toEqual({ nil, 1 })
    env.C_NamePlate.GetNamePlates, C.UnitGUID = getPlates, unitGUID
  end)

  it("lists the client's nameplate and soft target options for /craftbuddy debug nameplates", function()
    env.C_Console = { GetAllCommands = function()
      return { { command = "nameplateMaxDistance", commandType = 0 }, { command = "SoftTargetIconGameObject", commandType = 0 },
        { command = "graphicsOutlineMode", commandType = 0 }, { command = "nameplateToggle", commandType = 1 },
        { command = "farclip", commandType = 0 } }
    end }
    expect(ns.Compat.FindCVars(CG.DEBUG_WORDS)).toEqual({ "SoftTargetIconGameObject", "graphicsOutlineMode", "nameplateMaxDistance" })
    env.C_Console = nil
    expect(ns.Compat.FindCVars(CG.DEBUG_WORDS)).toEqual({})
  end)

  it("looks all around with Wide angle, only ahead without it", function()
    local G = CG
    expect({ G.Options(true).SoftTargetInteractArc, G.Options(false).SoftTargetInteractArc, G.Options(true).SoftTargetInteractRange })
      .toEqual({ "2", nil, "60" })
    expect(ns.Modules.Conveniences.Module.defaults.glows.wide).toBe(true)
  end)

  it("makes the gather key interact only while a vein it may gather is in front", function()
    local G, C = CG, ns.Compat
    local look, overrides = G.Look, {}
    local set, clear = C.SetOverrideAction, C.ClearOverrideBindings
    C.SetOverrideAction = function(_, key, action) overrides[key] = action return true end
    C.ClearOverrideBindings = function() overrides = {} return true end
    ns.DB:Set("modules.Conveniences.glows.enabled", true)
    G.SetKey(G, "F")
    G.Look = function() return G.LOOK.ore, "ore" end
    G:Evaluate()
    expect({ G:GetKeyBinding(), overrides.F }).toEqual({ "F", "INTERACTTARGET" })
    G.Look = function() return G.LOOK.low, "ore" end -- the skill is too low
    G:Evaluate()
    expect({ G:GetKeyBinding(), overrides.F }).toEqual({ nil, nil })
    G.Look = function() return G.LOOK.herb, "herb" end
    G:Evaluate()
    ctl.Fire("PLAYER_REGEN_DISABLED") -- a fight: let go before the lockdown
    expect(G:GetKeyBinding()).toBeNil()
    ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(G:GetKeyBinding()).toBe("F")
    G:SetKey(nil)
    expect({ G:GetKeyBinding(), ns.DB:Get("modules.Conveniences.glows.key") }).toEqual({ nil, false })
    ns.DB:Set("modules.Conveniences.glows.enabled", false)
    G.Look, C.SetOverrideAction, C.ClearOverrideBindings = look, set, clear
  end)

  it("stays through a fight with Show in combat, while the gather key never gathers in one", function()
    local G, C = CG, ns.Compat
    local look, overrides, combat = G.Look, {}, false
    local set, clear, inCombat = C.SetOverrideAction, C.ClearOverrideBindings, C.InCombat
    C.SetOverrideAction = function(_, key, action) overrides[key] = action return true end
    C.ClearOverrideBindings = function() overrides = {} return true end
    C.InCombat = function() return combat end
    ns.DB:Set("modules.Conveniences.glows.enabled", true)
    ns.DB:Set("modules.Conveniences.glows.combat", true)
    G:SetKey("F")
    G.Look = function() return G.LOOK.ore, "ore" end
    G:Evaluate()
    expect(G:GetKeyBinding()).toBe("F")
    local released = {}
    local release = ns.Services.CVarGuard.Release
    ns.Services.CVarGuard.Release = function(self, owner) released[#released + 1] = owner return release(self, owner) end
    ctl.Fire("PLAYER_REGEN_DISABLED")
    combat = true
    G:Evaluate()
    expect({ G:GetKeyBinding(), released }).toEqual({ nil, {} }) -- the key let go, the options kept
    ns.Services.CVarGuard.Release = release
    combat = false
    ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(G:GetKeyBinding()).toBe("F")
    G:SetKey(nil)
    ns.DB:Set("modules.Conveniences.glows.combat", false)
    ns.DB:Set("modules.Conveniences.glows.enabled", false)
    G.Look, C.SetOverrideAction, C.ClearOverrideBindings, C.InCombat = look, set, clear, inCombat
  end)

  it("shows the game's icon only over a kind switched on", function()
    local G, C, Guard = CG, ns.Compat, ns.Services.CVarGuard
    local guidOf, cursorOf, apply, release = C.GetSoftInteractGUID, C.UnitCursorTexture, Guard.Apply, Guard.Release
    local guid, cursor, calls = "GameObject-0-1-2-3-1617-ABC", 131018, {} -- a herb in front
    C.GetSoftInteractGUID = function() return guid end
    C.UnitCursorTexture = function() return cursor end
    Guard.Apply = function(self, owner, v) if owner == G.ICON_OWNER then calls[#calls + 1] = "on" end return apply(self, owner, v) end
    Guard.Release = function(self, owner) if owner == G.ICON_OWNER then calls[#calls + 1] = "off" end return release(self, owner) end
    ns.DB:Set("modules.Conveniences.glows.enabled", true)
    expect(calls).toEqual({ "on" })
    ns.DB:Set("modules.Conveniences.glows.herb", false) -- user report 2026-11-14: herbs off, the flower still showed
    expect(calls).toEqual({ "on", "off" })
    ns.DB:Set("modules.Conveniences.glows.herb", true)
    guid = "Creature-0-1-2-3-299-ABC" -- not an object
    G:Evaluate()
    expect(calls).toEqual({ "on", "off", "on", "off" })
    ns.DB:Set("modules.Conveniences.glows.enabled", false)
    expect(calls).toEqual({ "on", "off", "on", "off" })
    C.GetSoftInteractGUID, C.UnitCursorTexture, Guard.Apply, Guard.Release = guidOf, cursorOf, apply, release
  end)

  it("hides the game's icon above the object while the beacon marks it, and gives it back", function()
    local G, C = CG, ns.Compat
    env.NamePlateDriverFrame = { UpdateSoftTargetIconInternal = function() end } -- Forever's nameplate driver
    local guidOf, cursorOf, getPlate = C.GetSoftInteractGUID, C.UnitCursorTexture, C.GetNamePlate
    local plate = env.CreateFrame("Frame", nil, env.UIParent)
    plate.UnitFrame = env.CreateFrame("Frame", nil, plate)
    plate.UnitFrame.SoftTargetFrame = env.CreateFrame("Frame", nil, plate.UnitFrame)
    local icon = plate.UnitFrame.SoftTargetFrame
    icon.Icon = icon:CreateTexture() -- the game drew the pick before the option went off
    local shown = plate
    C.GetSoftInteractGUID = function() return "GameObject-0-1-2-3-1617-ABC" end
    C.UnitCursorTexture = function() return 131025 end -- a vein
    C.GetNamePlate = function() return shown end
    local Guard = ns.Services.CVarGuard
    local apply = Guard.Apply
    local interact = {}
    Guard.Apply = function(self, owner, v)
      if owner == G.ICON_OWNER then interact[#interact + 1] = v.SoftTargetIconInteract .. "/" .. v.SoftTargetIconGameObject end
      return apply(self, owner, v)
    end
    ns.DB:Set("modules.Conveniences.glows.enabled", true)
    -- user request 2026-11-16: the beacon in the middle, not the game's icon above it too
    expect({ ns.UI.NameplateBeacons:Get("softinteract") ~= nil, icon:GetAlpha(), G:IconQuieted() }).toEqual({ true, 0, true })
    -- user request 2026-11-21: the cog stayed; its option goes off, the object keeps its nameplate
    expect({ interact, icon.Icon:IsShown() }).toEqual({ { "0/1" }, false }) -- hidden now, not on the game's next redraw
    -- the game draws its icon again on that nameplate (an option value it had not heard of yet): it goes after it
    icon.Icon:Show()
    env.NamePlateDriverFrame.UpdateSoftTargetIconInternal(env.NamePlateDriverFrame, plate)
    expect(icon.Icon:IsShown()).toBe(false)
    Guard.Apply = apply
    ctl.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1") -- the nameplate goes back to the pool: its icon first
    expect(icon:GetAlpha()).toBe(1)
    shown = nil
    ctl.Advance(0.01)
    expect({ ns.UI.NameplateBeacons:Get("softinteract"), G:IconQuieted() }).toEqual({ nil, false })
    shown = plate
    G:Evaluate()
    expect(icon:GetAlpha()).toBe(0)
    ns.DB:Set("modules.Conveniences.glows.enabled", false)
    expect({ icon:GetAlpha(), G:IconQuieted() }).toEqual({ 1, false })
    C.GetSoftInteractGUID, C.UnitCursorTexture, C.GetNamePlate = guidOf, cursorOf, getPlate
  end)

  it("holds the icon option off from the start with Platynator, which reads it only when the nameplate comes", function()
    local G, C = CG, ns.Compat
    local guidOf, cursorOf, getPlate = C.GetSoftInteractGUID, C.UnitCursorTexture, C.GetNamePlate
    C.GetSoftInteractGUID = function() return "GameObject-0-1-2-3-1617-ABC" end
    C.UnitCursorTexture = function() return 131025 end -- a vein
    C.GetNamePlate = function() return nil end -- no nameplate yet: the game's icon would mark it
    local Guard = ns.Services.CVarGuard
    local apply = Guard.Apply
    local interact = {}
    Guard.Apply = function(self, owner, v)
      if owner == G.ICON_OWNER then interact[#interact + 1] = v.SoftTargetIconInteract end
      return apply(self, owner, v)
    end
    ctl.loadedAddons.Platynator = true
    ns.DB:Set("modules.Conveniences.glows.enabled", true)
    expect({ G.AddonDrawsIcon(), interact }).toEqual({ true, { "0" } })
    ns.DB:Set("modules.Conveniences.glows.enabled", false)
    ctl.loadedAddons.Platynator = nil
    Guard.Apply = apply
    C.GetSoftInteractGUID, C.UnitCursorTexture, C.GetNamePlate = guidOf, cursorOf, getPlate
  end)

  it("keeps a node the skill allows bright under the game's unable cursor (from afar)", function()
    local G, C, Player = CG, ns.Compat, ns.Services.Player
    local nodes = ns.Data.GatherNodes
    local ranks = { [186] = 151 }
    local function skillOf(kind) return ranks[G.SKILL_LINE[kind]] end
    expect({ G.SkillAllows("ore", "Iron Deposit", nodes, skillOf), G.SkillAllows("ore", "Mithril Deposit", nodes, skillOf),
      G.SkillAllows("ore", "Forever's Own Vein", nodes, skillOf), G.SkillAllows("herb", "Peacebloom", nodes, skillOf) })
      .toEqual({ true, false, false, false }) -- 125 ≤ 151 < 175; not listed; no Herbalism
    local guidOf, cursorOf, nameOf, rankOf = C.GetSoftInteractGUID, C.UnitCursorTexture, C.GetUnitName, Player.GetSkillRank
    C.GetSoftInteractGUID = function() return "GameObject-0-1-2-3-1735-ABC" end
    C.UnitCursorTexture = function() return 131052 end -- unablemine
    Player.GetSkillRank = function(_, line) return ranks[line] end
    ns.DB:Set("modules.Conveniences.glows.ore", true)
    C.GetUnitName = function() return "Iron Deposit" end
    local look, kind, far = G:Look()
    expect({ kind, look.calm, look.token, far, look.strong, look.scale < G.SCALE })
      .toEqual({ "ore", true, "glow.ore", true, nil, true }) -- its colour, not grey; dim, still and smaller
    C.UnitCursorTexture = function() return 131025 end -- in reach: the mine cursor
    look, kind, far = G:Look()
    expect({ kind, far, look.strong, look.scale }).toEqual({ "ore", nil, true, G.SCALE }) -- grows, a second halo
    C.UnitCursorTexture = function() return 131052 end
    C.GetUnitName = function() return "Mithril Deposit" end
    look = G:Look()
    expect({ look.calm, look.token }).toEqual({ true, "skin.low" }) -- the skill is too low indeed: grey
    C.GetSoftInteractGUID, C.UnitCursorTexture, C.GetUnitName, Player.GetSkillRank = guidOf, cursorOf, nameOf, rankOf
    ns.DB:Set("modules.Conveniences.glows.ore", "auto")
  end)

  it("tells a quest object by its name in the quest log, whatever the cursor", function()
    local Q = CG.IsQuestObject
    local log = { "Gnoll Paw: 3/8", "0/6 Bundle of Wood", "Kill Murlocs: 2/10" }
    expect({ Q("Gnoll Paw", log), Q("Bundle of Wood", log), Q("Dusty Bundle of Wood", log), Q("Copper Vein", log),
      Q("", log), Q(nil, log), Q("Gnoll Paw", {}) }).toEqual({ true, true, true, false, false, false, false })
    local G, C = CG, ns.Compat
    local guidOf, cursorOf, nameOf, texts = C.GetSoftInteractGUID, C.UnitCursorTexture, C.GetUnitName, C.GetQuestObjectiveTexts
    C.GetSoftInteractGUID = function() return "GameObject-0-1-2-3-3726-ABC" end
    C.UnitCursorTexture = function() return 131027 end -- the hand that picks up: a chest by the cursor
    C.GetUnitName = function() return "Gnoll Paw" end
    C.GetQuestObjectiveTexts = function() return log end
    ns.DB:Set("modules.Conveniences.glows.enabled", true)
    expect({ select(2, G:Look()) }).toEqual({ "quest" }) -- user report 2026-11-14: no icon on quest objects
    C.GetUnitName = function() return "Battered Chest" end
    expect(G:Look()).toBeNil() -- a chest, and chests are off
    ns.DB:Set("modules.Conveniences.glows.enabled", false)
    C.GetSoftInteractGUID, C.UnitCursorTexture, C.GetUnitName, C.GetQuestObjectiveTexts = guidOf, cursorOf, nameOf, texts
  end)

  it("learns a quest object's kind from its loot and from the quest log (user report 2026-11-24)", function()
    local G, C = CG, ns.Compat
    -- pure parts
    expect({ G.ObjectID("GameObject-0-9069-0-4189375-621767-2637C5359F"), G.ObjectID("Creature-0-1-2-3-299-AB"), G.ObjectID(nil) })
      .toEqual({ 621767, nil, nil })
    expect({ G.ObjectiveThing("Wood Bundle: 3/8"), G.ObjectiveThing("0/5 Soil sampled"), G.ObjectiveThing("2/2") })
      .toEqual({ "Wood Bundle", "Soil sampled", nil })
    local list = {}
    expect({ G.Learn(list, 7, "Wood Bundle", 1), G.Learn(list, 7, "wood bundle", 2), G.Learn(list, 7, "Bark", 3) })
      .toEqual({ true, false, true })
    expect({ list[7][1], list[7][2], list[7].at }).toEqual({ "Wood Bundle", "Bark", 3 })
    expect({ G.IsLearnedQuest(list[7], { "Wood Bundle: 1/8" }), G.IsLearnedQuest(list[7], { "Gnoll Paw: 1/8" }) })
      .toEqual({ true, false })
    local max = G.LEARN_MAX
    G.LEARN_MAX = 2
    G.Learn(list, 8, "A", 4)
    G.Learn(list, 9, "B", 5) -- full: the oldest learned (7) goes
    expect({ list[7], list[8] ~= nil, list[9] ~= nil }).toEqual({ nil, true, true })
    G.LEARN_MAX = max

    -- in game: the plain interact cursor, a name no objective has
    local saved = {}
    for _, k in ipairs({ "GetSoftInteractGUID", "UnitCursorTexture", "GetUnitName", "GetQuestObjectives", "GetLootSources" }) do
      saved[k] = C[k]
    end
    local objectives = { { key = "100:1", text = "Wood Bundle: 3/8", type = "item", have = 3, need = 8 },
      { key = "101:1", text = "Soil sampled: 0/5", type = "object", have = 0, need = 5 },
      { key = "102:1", text = "Kobold slain: 0/5", type = "monster", have = 0, need = 5 } }
    local guid = "GameObject-0-9069-0-4189375-621767-2637C5359F"
    C.GetQuestObjectives = function() return objectives end
    C.GetSoftInteractGUID = function() return guid end
    C.UnitCursorTexture = function() return "Crosshair_Interact_64" end
    C.GetUnitName = function() return "Pile of Wood" end
    ns.DB:Set("questObjects", {})
    ns.DB:Set("modules.Conveniences.glows.enabled", true)
    expect(G:Look()).toBeNil() -- not known yet
    -- looting one: "Wood Bundle" came from object 621767
    C.GetLootSources = function() return { { name = "Wood Bundle", quest = true, guids = { guid } },
      { name = "Linen Cloth", quest = false, guids = { "Creature-0-1-2-3-299-AB" } } } end
    ctl.Fire("LOOT_OPENED")
    expect(ns.DB:Get("questObjects")[621767][1]).toBe("Wood Bundle")
    ctl.Fire("QUEST_LOG_UPDATE")
    expect({ select(2, G:Look()) }).toEqual({ "quest" }) -- every other pile now glows
    expect(G:LearnedFor(guid)).toBe("Wood Bundle")
    objectives[1].finished = true -- the quest has its eight: the piles go quiet
    ctl.Fire("QUEST_LOG_UPDATE")
    expect(G:Look()).toBeNil()

    -- using one: "Soil sampled" moved on while Loamy Soil (object 4711) was in front
    guid = "GameObject-0-9069-0-4189375-4711-ABCDEF"
    C.GetUnitName = function() return "Loamy Soil" end
    ctl.Fire("PLAYER_SOFT_INTERACT_CHANGED")
    objectives[2].have, objectives[2].text = 1, "Soil sampled: 1/5"
    objectives[3].have, objectives[3].text = 1, "Kobold slain: 1/5" -- a kill near it teaches nothing
    ctl.Fire("QUEST_LOG_UPDATE")
    expect(ns.DB:Get("questObjects")[4711]).toEqual({ "Soil sampled", at = ns.DB:Get("questObjects")[4711].at })
    expect({ select(2, G:Look()) }).toEqual({ "quest" })
    -- long after it left, an objective moving on is not its
    guid = nil
    ctl.Fire("PLAYER_SOFT_INTERACT_CHANGED")
    ctl.Advance(5) -- LEARN_SECONDS is 3
    objectives[4] = { key = "103:1", text = "Seeds planted: 0/3", type = "event", have = 0, need = 3 }
    ctl.Fire("QUEST_LOG_UPDATE")
    objectives[4].have = 1
    ctl.Fire("QUEST_LOG_UPDATE")
    expect(#ns.DB:Get("questObjects")[4711]).toBe(1)

    ns.DB:Set("modules.Conveniences.glows.enabled", false)
    for k, f in pairs(saved) do C[k] = f end
  end)

  it("reads the game's own tooltip of the object in front, and learns a kind from the mouse's tooltip (Stolen Tools)", function()
    local G, C = CG, ns.Compat
    local saved = {}
    for _, k in ipairs({ "GetSoftInteractGUID", "UnitCursorTexture", "GetUnitName", "GetQuestObjectives" }) do saved[k] = C[k] end
    local oldEnum, oldProc, oldInfo = env.Enum, env.TooltipDataProcessor, env.C_TooltipInfo
    env.Enum = { TooltipDataLineType = { QuestObjective = 8, QuestTitle = 17 }, TooltipDataType = { Item = 0, Object = 33 } }
    local hooks = {}
    env.TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) hooks[kind] = fn end }
    local softTip -- what C_TooltipInfo.GetUnit("softinteract") gives
    env.C_TooltipInfo = { GetUnit = function(unit) return unit == "softinteract" and softTip or nil end }
    local function tip(name, title, objective)
      local lines = { { leftText = name, type = 2 } }
      if title then lines[#lines + 1] = { leftText = title, type = 17 } end
      if objective then lines[#lines + 1] = { leftText = objective, type = 8 } end
      return { lines = lines }
    end
    -- pure
    expect({ C.QuestLinesOf(tip("Stolen Tools", "Stolen Saws", "1/8 Saw Blade")) }).toEqual({ "Stolen Saws", { "1/8 Saw Blade" } })
    expect({ C.QuestLinesOf(tip("Crate")) }).toEqual({ nil, {} })
    expect({ G.TooltipSaysQuest("Stolen Saws", { "1/8 Saw Blade" }, { "Saw Blade: 1/8" }),
      G.TooltipSaysQuest("Stolen Saws", { "8/8 Saw Blade" }, { "Gnoll Paw: 1/8" }), G.TooltipSaysQuest("Stolen Saws", {}, {}),
      G.TooltipSaysQuest(nil, {}, {}) }).toEqual({ true, false, true, false })

    local objectives = { { key = "200:1", text = "Saw Blade: 1/8", type = "item", have = 1, need = 8 } }
    local guid = "GameObject-0-47322-0-9925218-624265-78C1D903D1"
    C.GetQuestObjectives = function() return objectives end
    C.GetSoftInteractGUID = function() return guid end
    C.UnitCursorTexture = function() return "Crosshair_Interact_64" end
    C.GetUnitName = function() return "Stolen Tools" end
    ns.DB:Set("questObjects", {})
    ns.DB:Set("modules.Conveniences.glows.enabled", false)
    ns.DB:Set("modules.Conveniences.glows.enabled", true)
    expect(type(hooks[33])).toBe("function") -- the object tooltip hook, installed once the glows run
    expect(G:Look()).toBeNil() -- no tooltip, no name match, nothing learned
    -- 1. the game's tooltip of the object in front has the quest rows
    softTip = tip("Stolen Tools", "Stolen Saws", "1/8 Saw Blade")
    expect({ select(2, G:Look()) }).toEqual({ "quest" })
    expect(G:LearnedFor(guid)).toBe("Saw Blade") -- and its kind is remembered
    -- 2. without it: the mouse over one opened its tooltip
    softTip = nil
    ns.DB:Set("questObjects", {})
    expect(G:Look()).toBeNil()
    hooks[33](env.GameTooltip, tip("Stolen Tools", "Stolen Saws", "1/8 Saw Blade"))
    expect({ select(2, G:Look()) }).toEqual({ "quest" }) -- every Stolen Tools, by name
    hooks[33](env.GameTooltip, tip("Crate")) -- no quest rows: nothing
    objectives[1].finished = true
    ctl.Fire("QUEST_LOG_UPDATE")
    expect(G:Look()).toBeNil() -- eight blades: quiet again
    expect(ctl.errors).toEqual({})

    ns.DB:Set("modules.Conveniences.glows.enabled", false)
    for k, f in pairs(saved) do C[k] = f end
    env.Enum, env.TooltipDataProcessor, env.C_TooltipInfo = oldEnum, oldProc, oldInfo
  end)

  it("says in /craftbuddy debug glows what was learned and what the game's tooltip says", function()
    local C = ns.Compat
    local guidOf, nameOf = C.GetSoftInteractGUID, C.GetUnitName
    C.GetSoftInteractGUID = function() return "GameObject-0-47322-0-9925218-624265-78C1D903D1" end
    C.GetUnitName = function() return "Stolen Tools" end
    ns.DB:Set("questObjects", { [624265] = { "Saw Blade", at = 1 } })
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY("debug glows")
    local said = table.concat(ctl.chat, "\n", before + 1)
    expect(said).toContain("learned Saw Blade")
    expect(said).toContain("game tooltip no")
    expect(ctl.errors).toEqual({})
    C.GetSoftInteractGUID, C.GetUnitName = guidOf, nameOf
  end)

  it("gathers veins, herbs and chests with the gather key, never a quest object", function()
    local G = CG
    ns.DB:Set("modules.Conveniences.glows.key", "F")
    -- user decision 2026-11-14: a fight or a skill may be needed around a quest object
    expect({ G.KeyFor("ore"), G.KeyFor("herb"), G.KeyFor("chest"), G.KeyFor("quest"), G.KeyFor(nil) })
      .toEqual({ "F", "F", "F", nil, nil })
    ns.DB:Set("modules.Conveniences.glows.key", false)
    expect(G.KeyFor("ore")).toBeNil()
  end)

  it("runs only while switched on", function()
    expect(CG:IsRunning()).toBe(false)
    ns.DB:Set("modules.Conveniences.glows.enabled", true)
    expect(CG:IsRunning()).toBe(true)
    ns.DB:Set("modules.Conveniences.glows.enabled", false)
    expect(CG:IsRunning()).toBe(false)
  end)
end)

describe("Catch alerts", function()
  it("plays the catch alert on fishing loot, once", function()
    local played = {}
    ns.Compat.PlaySound = function(kit) played[#played + 1] = kit end
    ns.DB:Set("modules.Professions.fishAlerts.enabled", true)
    expect(P.FishAlerts:IsRunning()).toBe(true)
    ctl.Advance(5)
    ctl.Fire("LOOT_READY")
    ctl.Fire("LOOT_OPENED")
    expect(played).toEqual({ "IG_QUEST_LIST_COMPLETE" })
    ns.DB:Set("modules.Professions.fishAlerts.catch", false)
    P.FishAlerts:Alert("catch")
    expect(#played).toBe(1)
    ns.DB:Set("modules.Professions.fishAlerts.enabled", false)
    expect(P.FishAlerts:IsRunning()).toBe(false)
  end)
end)

describe("Disenchant", function()
  it("lists green to purple weapons and armor that are not locked or ignored, and makes the macro", function()
    local class = { [1] = 2, [2] = 4, [3] = 15, [4] = 4, [5] = 2 }
    local items = { { itemID = 1, quality = 2, bag = 0, slot = 1 }, { itemID = 2, quality = 1 }, { itemID = 3, quality = 3 },
      { itemID = 4, quality = 4, locked = true }, { itemID = 5, quality = 3, bag = 1, slot = 4 } }
    local list = P.Disenchant.List(items, function(id) return class[id] end, { [1] = true })
    expect({ #list, list[1].itemID }).toEqual({ 1, 5 })
    expect(P.Disenchant.Macro(list[1], "Disenchant")).toBe("/cast Disenchant\n/use 1 4")
    expect(P.Disenchant.Macro(nil, "Disenchant")).toBe("")
  end)
end)

describe("Tooltips", function()
  it("hooks once when switched on and says who knows a recipe item", function()
    expect(P.Tooltips:IsHooked()).toBe(false)
    ns.DB:Set("modules.Professions.tooltips.enabled", true)
    -- a recipe item from the data
    local itemID, spell
    for _, r in ipairs(P.Module:RecipesFor(197)) do if r.recipeItem then itemID, spell = r.recipeItem, r.spell; break end end
    local lines = P.Tooltips.Lines(itemID)
    expect(lines[#lines]).toBe("Not known by your characters")
    ns.DB:Set("modules.Professions.tooltips.enabled", false)
    expect(ctl.errors).toEqual({})
  end)
end)

describe("Tooltips: the ore a needed bar comes from", function()
  it("carries a guide's bar need to the ore, two smelting steps deep", function()
    local smelt = { [2840] = { made = 1, reagents = { { itemID = 2770, count = 1 } } }, -- Copper Bar <- Copper Ore
      [2841] = { made = 2, reagents = { { itemID = 2840, count = 1 }, { itemID = 3576, count = 1 } } }, -- Bronze Bar
      [3576] = { made = 1, reagents = { { itemID = 2771, count = 1 } } } } -- Tin Bar <- Tin Ore
    local needs = P.Tooltips.AddSmelting({ [2840] = { { key = "BLACKSMITHING", n = 900 } },
      [2841] = { { key = "BLACKSMITHING", n = 10 } } }, smelt)
    table.sort(needs[2770], function(x, y) return x.via < y.via end) -- the queue follows pairs()
    expect(needs[2770]).toEqual({ { key = "BLACKSMITHING", n = 900, via = 2840, count = 900 },
      { key = "BLACKSMITHING", n = 10, via = 2841, count = 5 } }) -- 10 bronze: 5 smelts, 5 copper bars, 5 ore
    expect(needs[2771]).toEqual({ { key = "BLACKSMITHING", n = 10, via = 2841, count = 5 } })
    expect(P.Tooltips.SmeltRecipes()[2840].reagents).toEqual({ { itemID = 2770, count = 1 } }) -- the shipped Smelt Copper
  end)
end)

describe("Disenchant value on tooltips", function()
  it("is there for green to purple weapons and armor with priced materials, and for nothing else", function()
    local C, D = ns.Compat, P.Disenchant
    local display, class, value = C.GetItemDisplay, C.GetItemClass, D.Value
    local items = { [1] = { 2, 4 }, [2] = { 1, 2 }, [3] = { 3, 7 }, [4] = { 3, 2 } } -- quality, class
    C.GetItemDisplay = function(id) return "x", items[id] and items[id][1] end
    C.GetItemClass = function(id) return items[id] and items[id][2] end
    D.Value = function(id) return id ~= 4 and 1850 or nil end -- 4: no price for its materials
    -- a green chest piece; a white weapon (the Mining Pick); a blue trade good; a blue weapon without prices
    expect({ P.Tooltips.DisenchantValue(1), P.Tooltips.DisenchantValue(2), P.Tooltips.DisenchantValue(3),
      P.Tooltips.DisenchantValue(4) }).toEqual({ 1850 })
    expect(#P.Tooltips.Lines(1)).toBe(0) -- its own switch, off by default (user request 2026-11-14)
    ns.DB:Set("modules.Professions.disenchantTip.enabled", true)
    local lines = P.Tooltips.Lines(1)
    expect(#lines).toBe(1)
    expect(lines[1]).toContain("Disenchant: ≈ 18")
    expect(#P.Tooltips.Lines(1, true)).toBe(0) -- Alt + click's line says it already
    ns.DB:Set("modules.Professions.disenchantTip.enabled", false)
    -- the Lesser Magic Wand: green, a weapon, but the game does not disenchant it
    items[11287] = { 2, 2 }
    expect({ ns.Data.NoDisenchant[11287], P.Tooltips.DisenchantValue(11287), D.CanDisenchant(1) }).toEqual({ true, nil, true })
    expect(#D.List({ { itemID = 11287, quality = 2 }, { itemID = 1, quality = 2 } }, C.GetItemClass)).toBe(1)
    C.GetItemDisplay, C.GetItemClass, D.Value = display, class, value
  end)
end)

describe("Disenchant yield", function()
  it("gives dust and essence for green armor, the shard for blue, Nexus Crystal for high purple", function()
    local y = Logic.DisenchantYield(28, 2, false)
    expect({ y[1].itemID, y[1].chance, y[2].itemID, y[3].itemID }).toEqual({ 11083, 0.75, 11082, 11084 })
    expect(Logic.DisenchantYield(28, 2, true)[2].chance).toBe(0.75)
    expect(Logic.DisenchantYield(42, 3, false)[1].itemID).toBe(11177)
    expect(Logic.DisenchantYield(60, 4, false)[1].itemID).toBe(20725)
    expect(#Logic.DisenchantYield(30, 1, false)).toBe(0)
    expect(Logic.DisenchantValue({ { itemID = 1, chance = 0.5, count = 2 } }, function() return 100 end)).toBe(100)
    expect(Logic.DisenchantValue({ { itemID = 1, chance = 1, count = 1 } }, function() return nil end)).toBeNil()
  end)

  it("knows the bag slot of a bag item button, and nothing else", function()
    expect({ ns.Compat.BagSlotOf({ GetBagID = function() return 2 end, GetID = function() return 7 end }) }).toEqual({ 2, 7 })
    expect(ns.Compat.BagSlotOf({})).toBeNil()
  end)
end)

describe("Guides without recipes", function()
  local G = P.GatherGuide
  it("finds the gathering step a skill is on", function()
    local steps = ns.Data.Guides.Gathering.MINING
    expect({ G.StepAt(steps, 1), G.StepAt(steps, 64), G.StepAt(steps, 65), G.StepAt(steps, 300) }).toEqual({ 1, 1, 2, #steps })
    for _, key in ipairs({ "MINING", "HERBALISM", "SKINNING" }) do
      local list = ns.Data.Guides.Gathering[key]
      expect({ list[1].from, list[#list].to }).toEqual({ 1, 300 })
      for i = 2, #list do expect(list[i].from).toBe(list[i - 1].to) end
    end
  end)

  it("says which lockboxes a rogue can open and the cap at a level", function()
    local boxes, cap = G.Lockboxes(ns.Data.Guides.Lockboxes, 80, 20)
    expect({ cap, boxes[1].open, boxes[3].open, boxes[4].open }).toEqual({ 100, true, true, false })
  end)

  it("puts Guide first on gathering pages, Camping on Cooking and a guide on Lockpicking", function()
    local PP = P.ProfPage
    expect({ PP.PartsFor("MINING")[1].id, PP.PartsFor("LOCKPICKING")[1].id, PP.PartsFor("COOKING")[#PP.PartsFor("COOKING")].id })
      .toEqual({ "gather", "lockpicking", "camping" })
    -- 4.0: the guide is the Path tab's first part; gathering pages have Path and Sessions only
    local mining = PP.TabsFor("MINING")
    expect({ #mining, mining[1].id, mining[1].parts[1].id, mining[2].id }).toEqual({ 2, "path", "gather", "sessions" })
  end)
end)

describe("Minimap gathering route", function()
  it("makes a short loop through nodes", function()
    local pts = { { x = 0, y = 0 }, { x = 10, y = 10 }, { x = 10, y = 0 }, { x = 0, y = 10 } }
    local order = Logic.NodeRoute(pts)
    expect(#order).toBe(4)
    expect(Logic.RouteLength(pts, order)).toBe(40)
    expect(Logic.NodeRoute({})).toEqual({})
  end)

  it("runs only while switched on, and turns node memory on with it", function()
    local T2 = ns.UI.MinimapTrail
    ns.DB:Set("modules.Professions.minimapRoute.enabled", true)
    expect(P.Nodes:IsListening()).toBe(true)
    ns.DB:Set("modules.Professions.minimapRoute.enabled", false)
    expect(P.Nodes:IsListening()).toBe(false)
    expect(ctl.errors).toEqual({})
  end)
end)

describe("Fishing: where to level", function()
  it("puts clean waters first, then the ones that catch most; one per map; nothing below the water's base", function()
    local areas = { [1] = { 10, -20, {} }, [2] = { 20, 55, {} }, [3] = { 30, 130, {} }, [4] = { 10, -70, {} }, [5] = { 40, 205, {} },
      [6] = { 50, 102, {} } }
    local w = Logic.LevelWaters(areas, 100)
    local maps = {}
    for i, r in ipairs(w) do maps[i] = r.map .. ":" .. (r.clean and "clean" or r.chance) end
    -- base 102 would say 3 % by the formula, but the server catches nothing below the base (CMaNGOS)
    expect(maps).toEqual({ "10:clean", "20:50" })
    expect(Logic.NextCleanSkill(areas, 100)).toBe(150)
    expect(P.ProfPage.PartsFor("FISHING")[2].id).toBe("fishlevel")
  end)

  it("levels as fast in any clean water: the nearest first, the better fish when as near", function()
    local areas = { [1] = { 10, -70, {} }, [2] = { 20, -20, {} }, [3] = { 30, 55, {} }, [4] = { 40, 55, {} } }
    local yards = { [10] = 300, [20] = 5000, [30] = 450, [40] = nil } -- 40: another continent
    local w = Logic.LevelWaters(areas, 160, 8, function(map) return yards[map] end)
    local maps = {}
    for i, r in ipairs(w) do maps[i] = r.map end
    expect(maps).toEqual({ 30, 10, 20, 40 }) -- 300 and 450 yards are as near: base 55 first; far ones after
  end)

  it("counts a lure for catching: more clean waters, marked as clean only with it", function()
    local areas = { [1] = { 10, -20, {} }, [2] = { 20, 130, {} }, [3] = { 30, 205, {} } }
    local without = Logic.LevelWaters(areas, 194)
    expect({ #without, without[1].map, without[2].map, without[2].chance }).toEqual({ 2, 10, 20, 69 })
    local with = Logic.LevelWaters(areas, 194 + 75, 8, nil, 194)
    local rows = {}
    for i, r in ipairs(with) do rows[i] = { r.map, r.clean, r.lure, r.chance } end
    expect(rows).toEqual({ { 20, true, true, 100 }, { 10, true, false, 100 }, { 30, false, false, 69 } })
    expect(Logic.NextCleanSkill(areas, 269)).toBe(300)
  end)

  it("says about how many catches a point takes", function()
    expect({ Logic.FishingCatchesPerPoint(10), Logic.FishingCatchesPerPoint(74), Logic.FishingCatchesPerPoint(194),
      Logic.FishingCatchesPerPoint(300), Logic.FishingCatchesPerPoint(310) }).toEqual({ 1, 1, 4, 6, 10 })
  end)
end)

describe("Alt + click to disenchant: its tooltip line", function()
  it("says the value only while Disenchant value on tooltips is on", function()
    local C, D, Player = ns.Compat, P.Disenchant, ns.Services.Player
    local saved = { C.AddItemTooltipCall, C.BagSlotOf, C.GetBagSlot, C.IsAltKeyDown, D.Value, Player.GetProfession, C.GetItemClass }
    local hook
    C.AddItemTooltipCall = function(fn) hook = hook or fn return true end -- the Alt + click one, the first asked
    C.BagSlotOf = function() return 0, 1 end
    C.GetBagSlot = function() return { itemID = 1, quality = 2, bag = 0, slot = 1 } end
    C.GetItemClass = function() return 4 end
    C.IsAltKeyDown = function() return false end
    D.Value = function() return 1850 end
    Player.GetProfession = function(_, key) return key == "ENCHANTING" and { rank = 100 } or nil end
    ns.DB:Set("modules.Professions.altDisenchant.enabled", true)
    local lines = {}
    local tip = { GetOwner = function() return {} end, AddLine = function(_, text) lines[#lines + 1] = text end }
    hook(tip, 1)
    expect(lines).toEqual({ "Alt + click: disenchant" }) -- user report 2026-11-14: the value stayed
    ns.DB:Set("modules.Professions.disenchantTip.enabled", true)
    lines = {}
    hook(tip, 1)
    expect(lines[1]).toContain("Alt + click: disenchant · ≈ 18")
    ns.DB:Set("modules.Professions.disenchantTip.enabled", false)
    ns.DB:Set("modules.Professions.altDisenchant.enabled", false)
    C.AddItemTooltipCall, C.BagSlotOf, C.GetBagSlot, C.IsAltKeyDown, D.Value, Player.GetProfession, C.GetItemClass = unpack(saved)
  end)

  it("puts a Disenchant button over the bag slot while Alt is held (user report 2026-11-26: Alt + click did nothing)", function()
    local C, D, Player = ns.Compat, P.Disenchant, ns.Services.Player
    local saved = { C.AddItemTooltipCall, C.BagSlotOf, C.GetBagSlot, C.IsAltKeyDown, D.Value, Player.GetProfession, C.GetItemClass }
    local hook = P.AltDisenchant.OnTooltip
    C.AddItemTooltipCall = function() return true end
    C.BagSlotOf = function() return 2, 7 end
    C.GetBagSlot = function() return { itemID = 1, quality = 2, bag = 2, slot = 7 } end
    C.GetItemClass = function() return 4 end
    local alt = true
    C.IsAltKeyDown = function() return alt end
    D.Value = function() return 1850 end
    Player.GetProfession = function(_, key) return key == "ENCHANTING" and { rank = 100 } or nil end
    ns.DB:Set("modules.Professions.altDisenchant.enabled", true)
    local slot = ctl.CreateFrame("Button")
    slot:Show()
    local tip = { GetOwner = function() return slot end, AddLine = function() end }
    hook(tip, 1)
    local b = P.AltDisenchant:GetButton()
    expect({ b:IsShown(), b.target == slot, b.strata, b:GetNumPoints() == 0 or select(2, b:GetPoint(1)) ~= slot })
      .toEqual({ true, true, "TOOLTIP", true }) -- placed over the slot, never anchored to it
    expect({ b:GetAttribute("type"), b:GetAttribute("spell"), b:GetAttribute("target-bag"), b:GetAttribute("target-slot") })
      .toEqual({ "spell", "Disenchant", 2, 7 })
    alt = false
    ctl.Fire("MODIFIER_STATE_CHANGED", "LALT", 0)
    expect(b:IsShown()).toBe(false)
    ns.DB:Set("modules.Professions.altDisenchant.enabled", false)
    C.AddItemTooltipCall, C.BagSlotOf, C.GetBagSlot, C.IsAltKeyDown, D.Value, Player.GetProfession, C.GetItemClass = unpack(saved)
  end)
end)
