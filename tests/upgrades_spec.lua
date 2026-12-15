-- Services/Upgrades (docs/24-FEATURE-PROFESSIONS.md §Yükseltmeler, docs/12-COMPATIBILITY.md §3, ADR-068): whose
-- word an upgrade is. A fake Pawn and a fake ForeverGear, each with the public contract its own source documents:
-- Pawn's PawnShouldItemLinkHaveUpgradeArrow(link, checkLevel) -> true | false | nil (it complains when asked before
-- PawnIsReady(); registering as a bag addon would switch its bag arrows off), ForeverGear's ForeverGearAPI
-- (IsReady, IsUpgrade, RegisterCallback, UnregisterCallback), Forever Leveling BiS's documented
-- ForeverLevelingBiS_API (GetGain(link, line, opts) -> gain, loading; UPGRADE_GAIN; GetTotals; OnChanged, with no way to
-- take a listener off), and OneForAll's namespace _G.OneForAll, whose own upgrade arrows ask
-- GearValue.Change(itemID, link) -> kind ("up", "down", "new", "same", "worn"), pct.

local function link(id) return "|cff1eff00|Hitem:" .. id .. "::::|h[Item " .. id .. "]|h|r" end
local function idOf(l) return tonumber(tostring(l):match("item:(%d+)")) end

local function start(opts)
  opts = opts or {}
  local s = { pawnAsked = {}, pawnBags = 0, fgCallbacks = {}, fgUnregistered = 0, pawnReady = opts.pawnReady ~= false }
  local globals = { UISpecialFrames = {} }
  if opts.pawn then
    globals.PawnIsReady = function() return s.pawnReady end -- Pawn's own flag is local to Pawn.lua
    globals.PawnShouldItemLinkHaveUpgradeArrow = function(l, checkLevel)
      s.pawnAsked[#s.pawnAsked + 1] = { idOf(l), checkLevel }
      return opts.pawn[idOf(l)]
    end
    globals.PawnRegisterThirdPartyBag = function() s.pawnBags = s.pawnBags + 1 end
  end
  if opts.forevergear then
    globals.ForeverGearAPI = {
      apiVersion = 2,
      IsReady = function(self) return s.fgReady ~= false end,
      IsUpgrade = function(self, l) return opts.forevergear[idOf(l)] == true end,
      RegisterCallback = function(self, owner, fn) s.fgCallbacks[owner] = fn return true end,
      UnregisterCallback = function(self, owner) s.fgCallbacks[owner] = nil s.fgUnregistered = s.fgUnregistered + 1 return true end,
    }
  end
  if opts.oneforall then
    s.ofaAsked = {}
    globals.OneForAll = {
      GearValue = { Change = function(id, l)
        s.ofaAsked[#s.ofaAsked + 1] = { id, l }
        local v = opts.oneforall[id]
        if v == "boom" then error("OneForAll broke") end
        if v then return v[1], v[2] end
      end },
      Who = { Active = function() return s.ofaOther == true end },
    }
  end
  if opts.levelingbis then
    local o = opts.levelingbis
    s.flbAsked, s.flbListeners, s.flbTotals = {}, {}, 0
    globals.ForeverLevelingBiS_API = {
      version = o.version or 7,
      UPGRADE_GAIN = o.threshold, -- nil: an API before version 4
      GetGain = function(l, line, op)
        local later = type(op) == "table" and op.later == true
        s.flbAsked[#s.flbAsked + 1] = { idOf(l), line, later }
        local v = (later and o.later or o.gains)[idOf(l)]
        if v == "boom" then error("Leveling BiS broke") end
        if v == "loading" then return nil, true end
        return v
      end,
      GetTotals = o.worn and function()
        s.flbTotals = s.flbTotals + 1
        return { worn = o.worn, best = o.worn * 1.25 }
      end or nil,
      OnChanged = function(fn) s.flbListeners[#s.flbListeners + 1] = fn end,
    }
  end
  local env, ctl = T.WoW.NewEnv({ globals = globals })
  if opts.pawn then ctl.loadedAddons.Pawn = true end
  if opts.levelingbis then ctl.loadedAddons.ForeverLevelingBiS = true end
  if opts.forevergear then ctl.loadedAddons.ForeverGear = true end
  if opts.oneforall then ctl.loadedAddons.OneForAll = true end
  env.CraftBuddyDB = {}
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  local t = { s = s, ns = ns, env = env, ctl = ctl, U = ns.Services.Upgrades, changes = 0 }
  ns.Bus:Listen(t.U.MESSAGE, function() t.changes = t.changes + 1 end, "test")
  return t
end

describe("Upgrades.Pick", function()
  it("takes the chosen source when it is there, else the first one there", function()
    local Pick = start().U.Pick
    local order = { "forevergear", "pawn" }
    local there = { pawn = true }
    local function isThere(id) return there[id] == true end
    expect({ Pick("pawn", order, isThere), Pick("auto", order, isThere), Pick("forevergear", order, isThere),
      Pick(nil, order, isThere), Pick("auto", order, function() return false end) })
      .toEqual({ "pawn", "pawn", "pawn", "pawn", nil })
  end)
end)

describe("Upgrades from Pawn", function()
  it("reads Pawn's percentage for the chosen scale, Pawn not writing on CraftBuddy's tooltip (user report 2026-11-22)", function()
    local t = start({ pawn = {} })
    local env, U = t.env, t.U
    env.C_Item = env.C_Item or {}
    env.C_Item.GetItemInfo = function(id) return "Item " .. id, link(id), 2, 30, 30, "Armor", "Mail", 1, "INVTYPE_WAIST", 1, 100, 4 end
    env.PawnGetItemData = function(l) return { Link = l, ID = idOf(l) } end
    env.PawnIsItemAnUpgrade = function(item)
      if item.ID == 501 then
        return { { ScaleName = "Ret Dungeon", PercentUpgrade = 0.12 }, { ScaleName = "Ret Leveling", PercentUpgrade = 0.2 } }
      end
    end
    env.PawnGetAllScalesEx = function()
      return { { Name = "Ret Dungeon", LocalizedName = "Ret Dungeon", IsVisible = true },
        { Name = "Ret Leveling", LocalizedName = "Ret Leveling 37-39", IsVisible = true },
        { Name = "Druid: Balance", LocalizedName = "Druid: Balance", IsVisible = false } }
    end
    expect(U.PawnPercent({ { ScaleName = "A", PercentUpgrade = 0.05 }, { ScaleName = "B", PercentUpgrade = 0.3 } }, "best")).toBe(30)
    expect(U.PawnPercent({ { ScaleName = "A", PercentUpgrade = 0.05 } }, "B")).toBe(0)
    expect(U.PawnPercent(nil, "best")).toBe(0)
    local scales = U:PawnScales()
    expect({ #scales, scales[2].label }).toEqual({ 2, "Ret Leveling 37-39" }) -- only the ones Pawn shows
    expect({ U:PawnScale(), U:ItemPercent(501), U:ItemPercent(502) }).toEqual({ "best", 20, nil })
    U:SetPawnScale("Ret Dungeon")
    expect({ U:PawnScale(), U:ItemPercent(501) }).toEqual({ "Ret Dungeon", 12 })
  end)

  it("takes Pawn's item data for a quest reward while its throttled arrow is not sure (user report 2026-11-22)", function()
    local t = start({ pawn = {} }) -- the arrow answers nil for everything: over its budget
    local env, U = t.env, t.U
    local minLevel = { [601] = 5, [602] = 5, [603] = 40 }
    env.C_Item = env.C_Item or {}
    env.C_Item.GetItemInfoInstant = function(l) return idOf(l), "Armor", "Cloth", "INVTYPE_LEGS", 1, 4, 1 end
    env.C_Item.GetItemInfo = function(l) local id = idOf(l) return "Item " .. id, link(id), 2, 10, minLevel[id] end
    env.UnitLevel = function() return 12 end
    env.PawnGetItemData = function(l) return { Link = l, ID = idOf(l) } end
    env.PawnIsItemAnUpgrade = function(item)
      if item.ID ~= 602 then return { { ScaleName = "Druid Leveling", PercentUpgrade = 3.5 } } end
    end
    expect({ U:Ask("pawn", link(601)), U:Ask("pawn", link(602)), U:Ask("pawn", link(603)), U:Amount("pawn", link(601)) })
      .toEqual({ true, false, false, 350 }) -- 603: the character is below its level
    U:SetPawnScale("Druid Dungeon") -- another scale: not an upgrade there
    expect(U:Ask("pawn", link(601))).toBe(false)
  end)

  it("asks Pawn with the level check, says not yet when Pawn does, and never registers as a bag addon", function()
    local t = start({ pawn = { [10] = true, [11] = false } })
    expect({ t.ns.Integrations:GetState("pawn"), t.U:Resolve("auto"), t.U:Name("pawn") }).toEqual({ "active", "pawn", "Pawn" })
    expect({ t.U:Check(link(10), "auto") }).toEqual({ true, "pawn" })
    expect({ t.U:Ask("pawn", link(11)), t.U:Ask("pawn", link(12)) }).toEqual({ false, nil }) -- 12: Pawn not sure yet
    expect(t.s.pawnAsked[1]).toEqual({ 10, true })
    expect(t.s.pawnBags).toBe(0)
  end)

  it("waits for Pawn to initialize, and stays away when the player switches it off", function()
    local t = start({ pawn = { [10] = true }, pawnReady = false })
    expect({ t.U:Ask("pawn", link(10)), #t.s.pawnAsked }).toEqual({ nil, 0 })
    t.s.pawnReady = true
    expect(t.U:Ask("pawn", link(10))).toBe(true)
    local before = t.changes
    t.ns.Integrations:SetEnabled("pawn", false)
    expect({ t.U:IsAvailable("pawn"), t.U:Resolve("pawn"), t.changes > before }).toEqual({ false, nil, true })
    expect(t.U:Check(link(10), "pawn")).toBeNil()
  end)
end)

describe("Upgrades from ForeverGear", function()
  it("comes first on auto, asks its API, and hears its changes while on", function()
    local t = start({ pawn = { [10] = false }, forevergear = { [10] = true } })
    expect({ t.U:Resolve("auto"), t.U:Resolve("pawn"), t.U:Name("forevergear") }).toEqual({ "forevergear", "pawn", "ForeverGear" })
    expect({ t.U:Check(link(10), "auto") }).toEqual({ true, "forevergear" })
    expect({ t.U:Check(link(10), "pawn") }).toEqual({ false, "pawn" })
    expect(t.U:Ask("forevergear", link(11))).toBe(false)
    t.s.fgReady = false -- still starting
    expect(t.U:Ask("forevergear", link(10))).toBeNil()
    t.s.fgReady = true
    local before = t.changes
    t.s.fgCallbacks.CraftBuddy("profile")
    expect(t.changes).toBe(before + 1)
    t.ns.Integrations:SetEnabled("forevergear", false)
    expect({ t.U:Resolve("auto"), t.s.fgCallbacks.CraftBuddy, t.s.fgUnregistered }).toEqual({ "pawn", nil, 1 })
  end)

  it("has nothing in safe mode, and nothing without any source", function()
    local t = start({ forevergear = { [10] = true } })
    t.ns.Integrations:SetSafeMode(true)
    expect({ t.U:Resolve("auto"), t.U:Check(link(10), "forevergear") }).toEqual({ nil, nil })
    local none = start()
    expect({ none.U:Resolve("auto"), #none.U:List(), none.ns.Integrations:GetState("pawn") })
      .toEqual({ nil, 4, "not_detected" })
  end)
end)

describe("Upgrades from Forever Leveling BiS", function()
  local gains = { [10] = 12, [11] = 0.04, [12] = -5, [13] = 0, [14] = nil, [15] = nil, [16] = "loading", [17] = "boom" }

  it("says what its green arrow says: a gain of at least UPGRADE_GAIN, the size a share of the worn gear", function()
    local t = start({ levelingbis = { threshold = 0.05, worn = 400, gains = gains, later = { [14] = 8 } } })
    local U = t.U
    expect({ t.ns.Integrations:GetState("levelingbis"), U:Resolve("auto"), U:Name("levelingbis") })
      .toEqual({ "active", "levelingbis", "Forever Leveling BiS" })
    expect(#t.s.flbListeners).toBe(0) -- nothing given to it before something asks (ADR-072)
    expect({ U:Check(link(10), "auto") }).toEqual({ true, "levelingbis" })
    expect(t.s.flbAsked[1]).toEqual({ 10, nil, false }) -- the link itself (a random suffix counts), the main spec
    expect({ U:Ask("levelingbis", link(11)), U:Ask("levelingbis", link(12)), U:Ask("levelingbis", link(13)),
      U:Ask("levelingbis", link(14)), U:Ask("levelingbis", link(15)), U:Ask("levelingbis", link(16)),
      U:Ask("levelingbis", link(17)) })
      .toEqual({ false, false, false, true, false, nil, false }) -- 14: wearable later; 16: still loading
    expect({ U:Amount("levelingbis", link(10)), U:Amount("levelingbis", link(12)), U:Amount("levelingbis", link(13)),
      U:Amount("levelingbis", link(14)), U:Amount("levelingbis", link(16)) }).toEqual({ 3, -1.25, 0, 2, nil })
    expect({ t.s.flbTotals, #t.s.flbListeners }).toEqual({ 1, 1 }) -- its total read once, one listener
    expect(t.ctl.errors).toEqual({})
  end)

  it("gives its percentage to the lists when no tooltip says one", function()
    local t = start({ levelingbis = { threshold = 0.05, worn = 200, gains = { [20] = 6, [21] = -2 } } })
    local env, U = t.env, t.U
    env.C_Item = env.C_Item or {}
    env.C_Item.GetItemInfoInstant = function(id) return id, "Armor", "Cloth", "INVTYPE_LEGS", 1, 4, 1 end
    env.C_Item.GetItemInfo = function(id) return "Item " .. id, link(id), 2, 10, 5, "Armor", "Cloth", 1, "INVTYPE_LEGS", 1, 100, 4 end
    expect({ U:ItemPercent(20), U:ItemPercent(21) }).toEqual({ 3, nil })
  end)

  it("takes its own threshold; an older API without one uses 0.05, and one without totals tells no size", function()
    local t = start({ levelingbis = { threshold = 2, worn = 100, gains = { [10] = 1.5, [11] = 2 } } })
    expect({ t.U:Ask("levelingbis", link(10)), t.U:Ask("levelingbis", link(11)) }).toEqual({ false, true })
    local old = start({ levelingbis = { version = 2, gains = { [10] = 0.06, [11] = 0.04 } } })
    expect({ old.U:Ask("levelingbis", link(10)), old.U:Ask("levelingbis", link(11)), old.U:Amount("levelingbis", link(10)) })
      .toEqual({ true, false, nil })
  end)

  it("comes after ForeverGear and Pawn on auto, hears its changes once they settle, and only while on", function()
    local t = start({ pawn = { [10] = false }, levelingbis = { threshold = 0.05, worn = 100, gains = { [10] = 3 } } })
    expect({ t.U:Resolve("auto"), t.U:Resolve("levelingbis") }).toEqual({ "pawn", "levelingbis" })
    expect(t.U:Amount("levelingbis", link(10))).toBe(3)
    local before = t.changes
    for _ = 1, 3 do t.s.flbListeners[1]() end -- a burst: gear, then items loading
    expect(t.changes).toBe(before)
    t.ctl.Advance(0.5)
    expect(t.changes).toBe(before + 1)
    expect(t.U:Amount("levelingbis", link(10))).toBe(3)
    expect(t.s.flbTotals).toBe(2) -- the worn total read again after a change
    t.ns.Integrations:SetEnabled("levelingbis", false)
    expect({ t.U:IsAvailable("levelingbis"), t.U:Resolve("levelingbis") }).toEqual({ false, "pawn" })
    before = t.changes
    t.s.flbListeners[1]()
    t.ctl.Advance(1)
    expect({ t.changes, #t.s.flbListeners }).toEqual({ before, 1 })
    t.ns.Integrations:SetEnabled("levelingbis", true)
    expect(t.U:Ask("levelingbis", link(10))).toBe(true)
    expect(#t.s.flbListeners).toBe(1) -- never a second listener
  end)

  it("stays away from a Leveling BiS without GetGain", function()
    local env, ctl = T.WoW.NewEnv({ globals = { UISpecialFrames = {},
      ForeverLevelingBiS_API = { version = 1, IsUpgrade = function() return true end } } })
    ctl.loadedAddons.ForeverLevelingBiS = true
    env.CraftBuddyDB = {}
    local ns = T.WoW.Load(env, T.WoW.ReadToc())
    ctl.Fire("ADDON_LOADED", "CraftBuddy")
    ctl.Fire("PLAYER_LOGIN")
    expect({ ns.Integrations:GetState("levelingbis"), ns.Services.Upgrades:Resolve("auto") }).toEqual({ "not_detected", nil })
  end)
end)

describe("Upgrades from OneForAll", function()
  it("says what OneForAll's own arrows say: up and new are upgrades, with the size", function()
    local t = start({ oneforall = { [10] = { "up", 4.2 }, [11] = { "down", 3 }, [12] = { "new", 7 }, [13] = { "same" },
      [14] = { "worn" }, [15] = "boom" } })
    local U = t.U
    expect({ t.ns.Integrations:GetState("oneforall"), U:Resolve("auto"), U:Name("oneforall") })
      .toEqual({ "active", "oneforall", "OneForAll" })
    expect({ U:Check(link(10), "auto") }).toEqual({ true, "oneforall" })
    expect({ U:Ask("oneforall", link(11)), U:Ask("oneforall", link(12)), U:Ask("oneforall", link(13)),
      U:Ask("oneforall", link(14)), U:Ask("oneforall", link(15)), U:Ask("oneforall", link(16)) })
      .toEqual({ false, true, false, false, false, nil }) -- 16: no item data yet
    expect({ U:Amount("oneforall", link(10)), U:Amount("oneforall", link(11)), U:Amount("oneforall", link(13)),
      U:Amount("oneforall", link(16)) }).toEqual({ 4.2, -3, 0, nil })
    expect(t.s.ofaAsked[1]).toEqual({ 10, link(10) }) -- the link too: a random suffix counts
  end)

  it("gives its percentage to the lists when no tooltip says one", function()
    local t = start({ oneforall = { [20] = { "up", 12 }, [21] = { "down", 2 } } })
    local env, U = t.env, t.U
    env.C_Item = env.C_Item or {}
    env.C_Item.GetItemInfoInstant = function(id) return id, "Armor", "Cloth", "INVTYPE_LEGS", 1, 4, 1 end
    env.C_Item.GetItemInfo = function(id) return "Item " .. id, link(id), 2, 10, 5, "Armor", "Cloth", 1, "INVTYPE_LEGS", 1, 100, 4 end
    expect({ U:ItemPercent(20), U:ItemPercent(21) }).toEqual({ 12, nil })
  end)

  it("comes after the upgrade addons on auto, is silent while it plans for another character, and can be switched off", function()
    local t = start({ pawn = { [10] = false }, oneforall = { [10] = { "up", 5 } } })
    expect({ t.U:Resolve("auto"), t.U:Resolve("oneforall") }).toEqual({ "pawn", "oneforall" })
    t.s.ofaOther = true
    expect(t.U:Ask("oneforall", link(10))).toBeNil()
    t.s.ofaOther = false
    expect(t.U:Ask("oneforall", link(10))).toBe(true)
    local before = t.changes
    t.ns.Integrations:SetEnabled("oneforall", false)
    expect({ t.U:IsAvailable("oneforall"), t.U:Resolve("oneforall"), t.changes > before }).toEqual({ false, "pawn", true })
  end)

  it("stays away from a OneForAll without its Gear Value", function()
    local env, ctl = T.WoW.NewEnv({ globals = { UISpecialFrames = {}, OneForAll = { Msg = function() end } } })
    ctl.loadedAddons.OneForAll = true
    env.CraftBuddyDB = {}
    local ns = T.WoW.Load(env, T.WoW.ReadToc())
    ctl.Fire("ADDON_LOADED", "CraftBuddy")
    ctl.Fire("PLAYER_LOGIN")
    expect({ ns.Integrations:GetState("oneforall"), ns.Services.Upgrades:Resolve("auto") }).toEqual({ "not_detected", nil })
  end)
end)

describe("Upgrade percentages from tooltips", function()
  local function lines(...)
    local out = {}
    for i, v in ipairs({ ... }) do out[i] = type(v) == "table" and v or { left = v } end
    return out
  end

  it("reads the first signed percentage an addon wrote after the game's lines", function()
    local P = start().U.PercentIn
    expect(P(lines("Thick Armor", "+5% chance to hit", "ForeverGear: |cff00ff00+12.4%|r upgrade"), 2)).toBe(12.4)
    expect(P(lines("Gloves", "Pawn", { left = "  Scale", right = "-3 %" }), 1)).toBe(-3)
    expect(P(lines("Gloves", "Score 41 (\226\136\146 2,5%)"), 1)).toBe(-2.5)
    expect(P(lines("Gloves", "Equip: 1% chance", "Score 41"), 1)).toBeNil() -- no signed percentage
    expect(P(lines("+5% chance"), 1)).toBeNil() -- only the game's
  end)

  it("labels a percentage per language, green for a gain and red for a loss", function()
    local t = start()
    local P = t.U.PercentLabel
    expect({ P(4.25) }).toEqual({ "+4.2%", "success" })
    expect({ P(-3) }).toEqual({ "-3%", "danger" })
    expect({ P(0), P(nil) }).toEqual({})
    t.ns.Locale:Set("trTR")
    expect({ P(12.5) }).toEqual({ "+%12,5", "success" })
  end)

  it("asks the tooltip once per weapon or armor until the equipment or a source changes", function()
    local t = start()
    local C, asked = t.ns.Compat, 0
    C.GetItemClass = function(id) return id == 7 and 7 or 4 end
    C.GetItemDisplay = function() return "Item" end
    C.ScanItemTooltip = function() asked = asked + 1 return lines("Item", "+8%"), 1 end
    expect({ t.U:TooltipPercent(1), t.U:TooltipPercent(1), t.U:TooltipPercent(7), asked }).toEqual({ 8, 8, nil, 1 })
    t.U:Forget()
    t.U:TooltipPercent(1)
    t.U:Changed()
    t.U:TooltipPercent(1)
    expect(asked).toBe(3)
    t.ns.Integrations:SetSafeMode(true)
    expect(t.U:TooltipPercent(1)).toBeNil()
  end)
end)
