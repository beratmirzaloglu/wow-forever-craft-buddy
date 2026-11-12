-- Services/Upgrades (docs/24-FEATURE-PROFESSIONS.md §Yükseltmeler, docs/12-COMPATIBILITY.md §3, ADR-068): whose
-- word an upgrade is. A fake Pawn and a fake ForeverGear, each with the public contract its own source documents:
-- Pawn's PawnShouldItemLinkHaveUpgradeArrow(link, checkLevel) -> true | false | nil (it complains when asked before
-- PawnIsInitialized; registering as a bag addon would switch its bag arrows off), ForeverGear's ForeverGearAPI
-- (IsReady, IsUpgrade, RegisterCallback, UnregisterCallback).

local function link(id) return "|cff1eff00|Hitem:" .. id .. "::::|h[Item " .. id .. "]|h|r" end
local function idOf(l) return tonumber(tostring(l):match("item:(%d+)")) end

local function start(opts)
  opts = opts or {}
  local s = { pawnAsked = {}, pawnBags = 0, fgCallbacks = {}, fgUnregistered = 0, pawnReady = opts.pawnReady ~= false }
  local globals = { UISpecialFrames = {} }
  if opts.pawn then
    globals.PawnIsInitialized = s.pawnReady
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
  local env, ctl = T.WoW.NewEnv({ globals = globals })
  if opts.pawn then ctl.loadedAddons.Pawn = true end
  if opts.forevergear then ctl.loadedAddons.ForeverGear = true end
  env.NestieDB = { modules = { Gear = { enabled = opts.gear == true } } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "Nestie")
  ctl.Fire("PLAYER_LOGIN")
  local t = { s = s, ns = ns, env = env, ctl = ctl, U = ns.Services.Upgrades, changes = 0 }
  ns.Bus:Listen(t.U.MESSAGE, function() t.changes = t.changes + 1 end, "test")
  return t
end

describe("Upgrades.Pick", function()
  it("takes the chosen source when it is there, else the first one there", function()
    local Pick = start().U.Pick
    local order = { "forevergear", "pawn", "nestie" }
    local there = { pawn = true, nestie = true }
    local function isThere(id) return there[id] == true end
    expect({ Pick("nestie", order, isThere), Pick("auto", order, isThere), Pick("forevergear", order, isThere),
      Pick(nil, order, isThere), Pick("auto", order, function() return false end) })
      .toEqual({ "nestie", "pawn", "pawn", "pawn", nil })
  end)
end)

describe("Upgrades from Pawn", function()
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
    t.env.PawnIsInitialized = true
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
    t.s.fgCallbacks.Nestie("profile")
    expect(t.changes).toBe(before + 1)
    t.ns.Integrations:SetEnabled("forevergear", false)
    expect({ t.U:Resolve("auto"), t.s.fgCallbacks.Nestie, t.s.fgUnregistered }).toEqual({ "pawn", nil, 1 })
  end)

  it("has nothing in safe mode, and nothing without any source", function()
    local t = start({ forevergear = { [10] = true } })
    t.ns.Integrations:SetSafeMode(true)
    expect({ t.U:Resolve("auto"), t.U:Check(link(10), "forevergear") }).toEqual({ nil, nil })
    local none = start()
    expect({ none.U:Resolve("auto"), #none.U:List(), none.ns.Integrations:GetState("pawn") })
      .toEqual({ nil, 3, "not_detected" })
  end)
end)
