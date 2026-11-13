-- Services/Waypoints.lua: provider order (TomTom → Blizzard → CraftBuddy → chat), replacing and
-- removing only CraftBuddy's own waypoint, arrival, CRAFTBUDDY_WAYPOINT_CHANGED, the TomTom integration
-- and /craftbuddy debug waypoint (docs/14-FEATURE-NAVIGATION.md, docs/12-COMPATIBILITY.md §3).

local function vector(x, y)
  return { GetXY = function() return x, y end }
end

local Pure
do
  local env = T.WoW.NewEnv()
  Pure = T.WoW.Load(env, T.WoW.ReadToc()).Services.Waypoints.Pure
end

describe("Waypoints.Pure.Order", function()
  it("prefers TomTom, then the Blizzard waypoint, then CraftBuddy's own, then chat", function()
    expect(Pure.Order("auto", true, true, true)).toEqual({ "TomTom", "Blizzard", "CraftBuddy", "None" })
    expect(Pure.Order("auto", false, true, true)).toEqual({ "Blizzard", "CraftBuddy", "None" })
    expect(Pure.Order("auto", false, false, true)).toEqual({ "CraftBuddy", "None" })
    expect(Pure.Order("auto", false, false, false)).toEqual({ "None" })
  end)

  it("offers CraftBuddy's own only on a client with world positions", function()
    expect(Pure.Order("auto", true, true, false)).toEqual({ "TomTom", "Blizzard", "None" })
    expect(Pure.Order("craftbuddy", true, true, false)).toEqual({ "None" })
  end)

  it("follows the provider setting", function()
    expect(Pure.Order("tomtom", true, true, true)).toEqual({ "TomTom", "Blizzard", "CraftBuddy", "None" })
    expect(Pure.Order("tomtom", false, true, true)).toEqual({ "Blizzard", "CraftBuddy", "None" })
    expect(Pure.Order("blizzard", true, true, true)).toEqual({ "Blizzard", "CraftBuddy", "None" })
    expect(Pure.Order("craftbuddy", true, true, true)).toEqual({ "CraftBuddy", "None" })
    expect(Pure.Order("none", true, true, true)).toEqual({ "None" })
    expect(Pure.Order(nil, true, false, true)).toEqual({ "TomTom", "CraftBuddy", "None" })
    expect(Pure.Order("bogus", true, true, true)).toEqual({ "TomTom", "Blizzard", "CraftBuddy", "None" })
  end)
end)

describe("Waypoints.Pure.Arrived", function()
  local target = { c = 0, wx = 100, wy = 100 }
  local function at(wx, opts)
    opts = opts or {}
    return { continentID = opts.c or 0, wx = wx, wy = 100, live = opts.live ~= false }
  end

  it("arrives within the distance on the same continent", function()
    expect(Pure.Arrived(at(110), target, 10)).toBe(true)
    expect(Pure.Arrived(at(110.5), target, 10)).toBe(false)
  end)

  it("never arrives from a stale position, another continent or nowhere", function()
    expect(Pure.Arrived(at(100, { live = false }), target, 10)).toBe(false)
    expect(Pure.Arrived(at(100, { c = 1 }), target, 10)).toBe(false)
    expect(Pure.Arrived(nil, target, 10)).toBe(false)
    expect(Pure.Arrived(at(100), { m = 1453 }, 10)).toBe(false)
  end)
end)

describe("Waypoints.Pure.SamePoint", function()
  local w = { m = 1453, x = 0.5, y = 0.5, c = 0, wx = 500, wy = 500 }

  it("knows its point by the world position, also on another map or a hair off", function()
    expect(Pure.SamePoint(w, 1415, 0.05, 0.05, 0, 500, 500)).toBe(true)
    expect(Pure.SamePoint(w, 1453, 0.5003, 0.5, 0, 500.3, 500)).toBe(true)
    expect(Pure.SamePoint(w, 1415, 0.06, 0.05, 0, 600, 500)).toBe(false)
    expect(Pure.SamePoint(w, 1453, 0.5, 0.5, 1, 500, 500)).toBe(false)
  end)

  it("compares map positions when a world position is missing", function()
    local noWorld = { m = 1454, x = 0.5, y = 0.5 }
    expect(Pure.SamePoint(noWorld, 1454, 0.50005, 0.5)).toBe(true)
    expect(Pure.SamePoint(noWorld, 1454, 0.6, 0.5)).toBe(false)
    expect(Pure.SamePoint(noWorld, 1415, 0.5, 0.5)).toBe(false)
    expect(Pure.SamePoint(w, 1453, 0.5, 0.5, nil)).toBe(true)
  end)
end)

---------------------------------------------------------------------------
-- Service against a fake client: one 1000 x 1000 yard map (Stormwind, 1453), optional TomTom.
---------------------------------------------------------------------------

local SPAWN = { m = 1453, x = 0.5, y = 0.5 }

local function fakeTomTom(log)
  local tt = { points = {} }
  function tt:AddWaypoint(m, x, y, opts)
    if tt.fail then error("TomTom broke") end
    local uid = { m, x, y, title = opts and opts.title }
    tt.points[uid] = opts or {}
    log[#log + 1] = "add"
    return uid
  end
  function tt:RemoveWaypoint(uid)
    tt.points[uid] = nil
    log[#log + 1] = "remove"
  end
  function tt:IsValidWaypoint(uid)
    return tt.points[uid] ~= nil
  end
  function tt.Count()
    local n = 0
    for _ in pairs(tt.points) do n = n + 1 end
    return n
  end
  return tt
end

-- state: player x, y on 1453; tomtom = fake or nil; blocked[m] = true for maps without user
-- waypoints; faction; saved CraftBuddyDB. Only 1453 has a world position, and the continent 1415
-- (10 000 yards, 1453 in its corner) with state.continent. state.store(point) -> the point the
-- client keeps for a SetUserWaypoint.
-- state.msgs records CRAFTBUDDY_WAYPOINT_CHANGED as { reason, active title, previous title } (false: none).
local function start(state)
  state.sounds = 0
  state.msgs = {}
  state.x, state.y = state.x or 0.9, state.y or 0.9
  local env, ctl = T.WoW.NewEnv({ globals = {
    UnitFactionGroup = function() return state.faction or "Alliance" end,
    UnitClass = function() return "Localized", "WARRIOR" end,
    TomTom = state.tomtom,
    SOUNDKIT = { MAP_PING = 3175 },
    PlaySound = function() state.sounds = state.sounds + 1 end,
    UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = vector(x, y) } end },
    C_Map = {
      GetBestMapForUnit = function() return 1453 end,
      GetPlayerMapPosition = function() return vector(state.x, state.y) end,
      GetWorldPosFromMapPos = function(mapID, p)
        if mapID == 1453 then return 0, vector(p.x * 1000, p.y * 1000) end
        if mapID == 1415 and state.continent then return 0, vector(p.x * 10000, p.y * 10000) end
      end,
      GetMapInfo = function(mapID) if mapID == 1453 then return { name = "Stormwind City", mapType = 3 } end end,
      CanSetUserWaypointOnMap = function(m) return not (state.blocked and state.blocked[m]) end,
      SetUserWaypoint = function(point) state.user = state.store and state.store(point) or point end,
      HasUserWaypoint = function() return state.user ~= nil end,
      GetUserWaypoint = function() return state.user end,
      ClearUserWaypoint = function() state.user = nil end,
    },
  } })
  env.CraftBuddyDB = state.saved
  if state.tomtom then ctl.loadedAddons.TomTom = true end
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
  ns.Bus:Listen("CRAFTBUDDY_WAYPOINT_CHANGED", function(active, reason, previous)
    state.msgs[#state.msgs + 1] = { reason, active and active.title or false, previous and previous.title or false }
  end, "test")
  local function run(msg)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  -- Moves the player and lets Position read it.
  local function move(x, y)
    state.x, state.y = x, y
    ns.Services.Position:Update()
  end
  return ns.Services.Waypoints, ns, ctl, run, move
end

local function userWaypoint(state)
  if not state.user then return nil end
  local x, y = state.user.position:GetXY()
  return { state.user.uiMapID, x, y }
end

describe("Waypoints with TomTom", function()
  it("places the waypoint in TomTom and nowhere else", function()
    local log = {}
    local state = { tomtom = fakeTomTom(log) }
    local Waypoints, ns, _, run = start(state)
    expect(ns.Integrations:GetState("tomtom")).toBe("active")
    expect(Waypoints:GetProviderName()).toBe("TomTom")
    expect(Waypoints:Set(SPAWN, "Woo Ping")).toBe("TomTom")
    expect(state.tomtom.Count()).toBe(1)
    local uid, opts = next(state.tomtom.points)
    expect({ uid[1], uid[2], uid[3] }).toEqual({ 1453, 0.5, 0.5 })
    expect({ opts.title, opts.from, opts.persistent, opts.minimap, opts.world, opts.crazy })
      .toEqual({ "Woo Ping", "CraftBuddy", false, true, true, true })
    expect(state.user).toBeNil()
    expect(state.sounds).toBe(1)
    expect(run("debug addons")).toContain("TomTom: active")
  end)

  it("replaces and removes its own waypoint, never the user's", function()
    local log = {}
    local state = { tomtom = fakeTomTom(log) }
    local Waypoints = start(state)
    local mine = state.tomtom:AddWaypoint(1453, 0.1, 0.1, { title = "user's own" })
    Waypoints:Set(SPAWN, "First")
    Waypoints:Set({ m = 1453, x = 0.2, y = 0.2 }, "Second")
    expect(state.tomtom.Count()).toBe(2)
    expect(Waypoints:GetActive().title).toBe("Second")
    expect(Waypoints:Clear()).toBe(true)
    expect(state.tomtom.Count()).toBe(1)
    expect(state.tomtom.points[mine] ~= nil).toBe(true)
    expect(Waypoints:Clear()).toBe(false)
  end)

  it("lets go of a waypoint TomTom removed by itself", function()
    local log = {}
    local state = { tomtom = fakeTomTom(log) }
    local Waypoints, ns, _, _, move = start(state)
    Waypoints:Set(SPAWN, "Woo Ping")
    local uid = next(state.tomtom.points)
    state.tomtom:RemoveWaypoint(uid)
    move(0.8, 0.8)
    expect(Waypoints:GetActive()).toBeNil()
    expect(ns.Services.Position:GetUsers()).toEqual({})
    expect(log).toEqual({ "add", "remove" })
  end)

  it("stops using TomTom when the user switches the integration off", function()
    local state = { tomtom = fakeTomTom({}) }
    local Waypoints, ns = start(state)
    Waypoints:Set(SPAWN, "Woo Ping")
    ns.Integrations:SetEnabled("tomtom", false)
    expect(state.tomtom.Count()).toBe(0)
    expect(Waypoints:GetActive()).toBeNil()
    expect(Waypoints:GetProviderName()).toBe("Blizzard")
    expect(Waypoints:Set(SPAWN, "Woo Ping")).toBe("Blizzard")
  end)

  it("turns TomTom off after an error and uses the Blizzard waypoint", function()
    local state = { tomtom = fakeTomTom({}) }
    local Waypoints, _, ctl = start(state)
    state.tomtom.fail = true
    expect(Waypoints:Set(SPAWN, "Woo Ping")).toBe("Blizzard")
    expect(#ctl.errors).toBe(1)
    expect(Waypoints:GetProviderName()).toBe("Blizzard")
    state.tomtom.fail = false
    expect(Waypoints:Set(SPAWN, "Woo Ping")).toBe("Blizzard")
  end)

  it("follows the provider setting", function()
    local state = { tomtom = fakeTomTom({}), saved = { settings = { waypointProvider = "blizzard" } } }
    local Waypoints = start(state)
    expect(Waypoints:Set(SPAWN, "Woo Ping")).toBe("Blizzard")
    expect(state.tomtom.Count()).toBe(0)
  end)
end)

describe("Waypoints without TomTom", function()
  it("places the Blizzard user waypoint and removes it again", function()
    local state = {}
    local Waypoints, ns = start(state)
    expect(ns.Integrations:GetState("tomtom")).toBe("not_detected")
    expect(Waypoints:Set(SPAWN, "Woo Ping")).toBe("Blizzard")
    expect(userWaypoint(state)).toEqual({ 1453, 0.5, 0.5 })
    expect(Waypoints:Clear()).toBe(true)
    expect(state.user).toBeNil()
  end)

  it("leaves a waypoint the user put in its place", function()
    local state = {}
    local Waypoints, ns, ctl = start(state)
    Waypoints:Set(SPAWN, "Woo Ping")
    state.user = { uiMapID = 1453, position = vector(0.3, 0.3) }
    ctl.Fire("USER_WAYPOINT_UPDATED")
    expect(Waypoints:GetActive()).toBeNil()
    expect(ns.Services.Position:GetUsers()).toEqual({})
    expect(Waypoints:Clear()).toBe(false)
    expect(userWaypoint(state)).toEqual({ 1453, 0.3, 0.3 })
  end)

  -- In game the waypoint and the Nav Pill went away at the first step while the Blizzard pin
  -- stayed on the minimap: the client hands the point back unlike CraftBuddy set it.
  it("keeps its waypoint when the client hands it back on another map", function()
    local state = { x = 0.6, y = 0.5, continent = true, store = function(point)
      local x, y = point.position:GetXY()
      return { uiMapID = 1415, position = vector(x / 10, y / 10) }
    end }
    local Waypoints, ns, ctl, _, move = start(state)
    expect(Waypoints:Set(SPAWN, "Woo Ping")).toBe("Blizzard")
    ctl.Fire("USER_WAYPOINT_UPDATED")
    move(0.58, 0.5)
    move(0.56, 0.5)
    expect(Waypoints:GetActive() ~= nil).toBe(true)
    expect(ns.UI.NavPill:IsShown()).toBe(true)
    expect(state.msgs).toEqual({ { "set", "Woo Ping", false } })
    move(0.509, 0.5)
    expect(state.msgs[2]).toEqual({ "arrived", false, "Woo Ping" })
    expect(state.user).toBeNil()
  end)

  it("keeps its waypoint a hair off, also as a plain vector, and shows what the client reports", function()
    local state = { x = 0.6, y = 0.5, store = function(point)
      local x, y = point.position:GetXY()
      return { uiMapID = 1453, position = { x = x + 3e-4, y = y - 3e-4 } }
    end }
    local Waypoints, _, ctl, run, move = start(state)
    Waypoints:Set(SPAWN, "Woo Ping")
    ctl.Fire("USER_WAYPOINT_UPDATED")
    move(0.58, 0.5)
    expect(Waypoints:GetActive() ~= nil).toBe(true)
    expect(run("debug waypoint")).toContain("Blizzard map pin, as the client reports it: Stormwind City (1453) 50.0, 50.0")
    expect(Waypoints:Clear()).toBe(true)
    expect(state.user).toBeNil()
    expect(run("debug waypoint")).toContain("The client has no Blizzard map pin.")
  end)

  -- In game (2026-10-23) ✕ on the Nav Pill left the Blizzard pin on the map: the client handed
  -- the point back where neither its map nor a world position matched.
  it("removes its pin when the client hands it back on a map without a world position", function()
    local state = { x = 0.6, y = 0.5, store = function(point)
      local x, y = point.position:GetXY()
      return { uiMapID = 1415, position = vector(x / 10, y / 10) } -- no state.continent: no world position
    end }
    local Waypoints, ns, ctl = start(state)
    expect(Waypoints:Set(SPAWN, "Woo Ping")).toBe("Blizzard")
    ctl.Fire("USER_WAYPOINT_UPDATED")
    expect(Waypoints:GetActive() ~= nil).toBe(true) -- the same answer as right after it was set
    ns.UI.NavPill:GetFrame().close:GetScript("OnClick")(ns.UI.NavPill:GetFrame().close, "LeftButton")
    expect({ Waypoints:GetActive(), state.user }).toEqual({ nil, nil })
    -- The user's own pin there is still not CraftBuddy's.
    Waypoints:Set(SPAWN, "Woo Ping")
    state.user = { uiMapID = 1415, position = vector(0.02, 0.02) }
    ctl.Fire("USER_WAYPOINT_UPDATED")
    expect(Waypoints:GetActive()).toBeNil()
  end)

  it("keeps a waypoint the client has but cannot read", function()
    local state = { store = function() return { uiMapID = 1453 } end }
    local Waypoints, _, ctl = start(state)
    Waypoints:Set(SPAWN, "Woo Ping")
    ctl.Fire("USER_WAYPOINT_UPDATED")
    expect(Waypoints:GetActive() ~= nil).toBe(true)
  end)

  it("checks the Blizzard waypoint when it changes, not at every step", function()
    local state = { x = 0.6, y = 0.5, continent = true }
    local Waypoints, _, ctl, _, move = start(state)
    Waypoints:Set(SPAWN, "Woo Ping")
    state.user = { uiMapID = 1415, position = vector(0.2, 0.2) } -- the user's own, elsewhere
    move(0.58, 0.5)
    expect(Waypoints:GetActive() ~= nil).toBe(true)
    ctl.Fire("USER_WAYPOINT_UPDATED")
    expect(Waypoints:GetActive()).toBeNil()
    expect(state.msgs[2]).toEqual({ "replaced", false, "Woo Ping" })
    expect(userWaypoint(state)).toEqual({ 1415, 0.2, 0.2 })
  end)

  it("falls back to CraftBuddy's own waypoint on a map without user waypoints", function()
    local state = { blocked = { [1453] = true } }
    local Waypoints, ns, ctl = start(state)
    expect(Waypoints:Set({ m = 1453, x = 0.6388, y = 0.6909 }, "Woo Ping")).toBe("CraftBuddy")
    expect(state.user).toBeNil()
    expect(ctl.ChatText()).never.toContain("Can't set")
    expect({ Waypoints:GetActive().provider, Waypoints:GetActive().c }).toEqual({ "CraftBuddy", 0 })
    expect(ns.Services.Position:GetUsers()).toEqual({ "UI.NavPill", "UI.RouteTrail", "Waypoints" }) -- the Nav Pill and the route dots show it too
    expect(state.sounds).toBe(1)
  end)

  it("writes coordinates to chat on a map without user waypoints or a world position", function()
    local state = { blocked = { [1454] = true } }
    local Waypoints, _, ctl = start(state)
    expect(Waypoints:Set({ m = 1454, x = 0.6388, y = 0.6909 }, "Woo Ping")).toBe("None")
    expect(ctl.ChatText()).toContain("CraftBuddy|r: Can't set a waypoint on this map. Woo Ping — 1454 63.9, 69.1")
    expect(Waypoints:GetActive()).toBeNil()
    expect(state.sounds).toBe(0)
  end)

  it("only writes to chat when the setting is none", function()
    local state = { saved = { settings = { waypointProvider = "none" } } }
    local Waypoints, _, ctl, run = start(state)
    expect(run("debug waypoint")).toContain("Waypoints go to: chat coordinates (setting: none)")
    expect(Waypoints:Set({ m = 1453, x = 0.6388, y = 0.6909 }, "Woo Ping")).toBe("None")
    expect(ctl.ChatText()).toContain("Woo Ping — Stormwind City 63.9, 69.1")
    expect(ctl.ChatText()).never.toContain("Can't set")
    expect(state.user).toBeNil()
  end)

  it("stays silent with sounds off and ignores spawns without a place", function()
    local state = { saved = { settings = { sounds = false } } }
    local Waypoints = start(state)
    expect(Waypoints:Set(SPAWN, "Woo Ping")).toBe("Blizzard")
    expect(state.sounds).toBe(0)
    expect(Waypoints:Set(nil, "x")).toBeNil()
    expect(Waypoints:Set({ m = 1453 }, "x")).toBeNil()
    expect(Waypoints:GetActive().title).toBe("Woo Ping") -- an invalid Set keeps the waypoint
  end)
end)

describe("Waypoints with the CraftBuddy provider", function()
  it("keeps the waypoint in CraftBuddy only: no TomTom, no Blizzard map pin", function()
    local state = { tomtom = fakeTomTom({}), saved = { settings = { waypointProvider = "craftbuddy" } } }
    local Waypoints, _, _, run = start(state)
    expect(Waypoints:GetProviderName()).toBe("CraftBuddy")
    expect(run("debug waypoint")).toContain("Waypoints go to: CraftBuddy (setting: craftbuddy)")
    expect(Waypoints:Set(SPAWN, "Woo Ping")).toBe("CraftBuddy")
    expect({ state.tomtom.Count(), state.user, state.sounds }).toEqual({ 0, nil, 1 })
    expect(run("debug waypoint")).toContain("CraftBuddy waypoint: Woo Ping — Stormwind City 50.0, 50.0 (CraftBuddy)")
    expect(Waypoints:Clear()).toBe(true)
    expect(Waypoints:Clear()).toBe(false)
  end)

  it("arrives like the others", function()
    local state = { x = 0.6, y = 0.5, saved = { settings = { waypointProvider = "craftbuddy" } } }
    local Waypoints, ns, _, _, move = start(state)
    Waypoints:Set(SPAWN, "Woo Ping")
    move(0.509, 0.5)
    expect(Waypoints:GetActive()).toBeNil()
    expect(ns.Services.Position:GetUsers()).toEqual({})
  end)

  it("writes to chat for a map without a world position", function()
    local state = { saved = { settings = { waypointProvider = "craftbuddy" } } }
    local Waypoints, _, ctl = start(state)
    expect(Waypoints:Set({ m = 1454, x = 0.5, y = 0.5 }, "Somewhere")).toBe("None")
    expect(ctl.ChatText()).toContain("Can't set a waypoint on this map. Somewhere")
    expect(state.user).toBeNil()
  end)
end)

describe("CRAFTBUDDY_WAYPOINT_CHANGED", function()
  it("tells set, replaced by a new Set (one message) and cleared", function()
    local state = {}
    local Waypoints = start(state)
    Waypoints:Set(SPAWN, "First")
    Waypoints:Set({ m = 1453, x = 0.2, y = 0.2 }, "Second")
    Waypoints:Clear()
    Waypoints:Clear()
    Waypoints:Set(nil, "x")
    expect(state.msgs).toEqual({
      { "set", "First", false }, { "set", "Second", "First" }, { "cleared", false, "Second" },
    })
  end)

  it("tells cleared when a new Set could only write to chat", function()
    local state = { blocked = { [1454] = true } }
    local Waypoints = start(state)
    Waypoints:Set(SPAWN, "First")
    expect(Waypoints:Set({ m = 1454, x = 0.5, y = 0.5 }, "Nowhere")).toBe("None")
    expect(state.msgs).toEqual({ { "set", "First", false }, { "cleared", false, "First" } })
  end)

  it("tells arrived", function()
    local state = { x = 0.6, y = 0.5 }
    local Waypoints, _, _, _, move = start(state)
    Waypoints:Set(SPAWN, "Woo Ping")
    move(0.509, 0.5)
    expect(state.msgs[2]).toEqual({ "arrived", false, "Woo Ping" })
  end)

  it("tells replaced when the user puts their own Blizzard waypoint in its place", function()
    local state = {}
    local Waypoints, _, ctl = start(state)
    Waypoints:Set(SPAWN, "Woo Ping")
    state.user = { uiMapID = 1453, position = vector(0.3, 0.3) }
    ctl.Fire("USER_WAYPOINT_UPDATED")
    expect(state.msgs[2]).toEqual({ "replaced", false, "Woo Ping" })
  end)

  it("tells replaced when the user removes it in TomTom, arrived when TomTom cleared it on arrival", function()
    local state = { tomtom = fakeTomTom({}), x = 0.6, y = 0.5 }
    local Waypoints, _, _, _, move = start(state)
    Waypoints:Set(SPAWN, "Far")
    state.tomtom:RemoveWaypoint((next(state.tomtom.points)))
    move(0.59, 0.5)
    expect(state.msgs[2]).toEqual({ "replaced", false, "Far" })
    Waypoints:Set(SPAWN, "Near")
    state.tomtom:RemoveWaypoint((next(state.tomtom.points))) -- TomTom saw the player arrive first
    move(0.505, 0.5)
    expect(state.msgs[4]).toEqual({ "arrived", false, "Near" })
  end)

  it("tells cleared when the TomTom integration is switched off", function()
    local state = { tomtom = fakeTomTom({}) }
    local Waypoints, ns = start(state)
    Waypoints:Set(SPAWN, "Woo Ping")
    ns.Integrations:SetEnabled("tomtom", false)
    expect(state.msgs[2]).toEqual({ "cleared", false, "Woo Ping" })
  end)
end)

describe("Waypoints arrival", function()
  it("removes the waypoint within 10 yards and stops live position updates", function()
    local state = { x = 0.6, y = 0.5 }
    local Waypoints, ns, _, _, move = start(state)
    Waypoints:Set(SPAWN, "Woo Ping")
    expect(ns.Services.Position:GetUsers()).toEqual({ "UI.NavPill", "UI.RouteTrail", "Waypoints" })
    move(0.511, 0.5) -- 11 yards
    expect(Waypoints:GetActive() ~= nil).toBe(true)
    move(0.509, 0.5) -- 9 yards
    expect(Waypoints:GetActive()).toBeNil()
    expect(state.user).toBeNil()
    expect(ns.Services.Position:GetUsers()).toEqual({})
  end)

  it("does not watch a waypoint without a world position", function()
    local state = {}
    local Waypoints, ns = start(state)
    expect(Waypoints:Set({ m = 1454, x = 0.5, y = 0.5 }, "Somewhere")).toBe("Blizzard")
    expect(ns.Services.Position:GetUsers()).toEqual({})
    expect(Waypoints:Clear()).toBe(true)
  end)
end)

describe("/craftbuddy debug waypoint", function()
  it("shows the provider and the waypoint, and clears it", function()
    local state = { x = 0.6, y = 0.69 }
    local Waypoints, _, _, run = start(state)
    local out = run("debug waypoint")
    expect(out).toContain("Waypoints go to: Blizzard map pin (setting: auto)")
    expect(out).toContain("No CraftBuddy waypoint.")
    Waypoints:Set({ m = 1453, x = 0.6388, y = 0.6909 }, "Woo Ping")
    expect(run("debug waypoint")).toContain("CraftBuddy waypoint: Woo Ping — Stormwind City 63.9, 69.1 (Blizzard map pin)")
    expect(run("debug waypoint clear")).toContain("CraftBuddy waypoint removed.")
    expect(run("debug waypoint clear")).toContain("No CraftBuddy waypoint.")
  end)

  it("explains its usage and speaks Turkish", function()
    local _, _, _, run = start({})
    expect(run("debug waypoint nonsense")).toContain("Usage: /craftbuddy debug waypoint [clear]")
    run("lang tr")
    expect(run("debug waypoint")).toContain("Waypoint hedefi: Blizzard harita işareti (ayar: auto)")
    expect(run("debug waypoint nonsense")).toContain("Kullanım: /craftbuddy debug waypoint [clear]")
  end)
end)
