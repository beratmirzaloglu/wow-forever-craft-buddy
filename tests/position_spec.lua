-- Services/Position.lua, booted with the whole addon against a fake world whose map position,
-- facing and instance state the tests change, with the ticker driven by ctl.Advance.

local function vector(x, y)
  return { GetXY = function() return x, y end }
end

-- state: map, x, y, facing, instance; reads counts GetPlayerMapPosition calls.
local function start(state, charDB)
  state.reads = 0
  local env, ctl = T.WoW.NewEnv({ globals = {
    IsInInstance = function() return state.instance == true, state.instance and "party" or "none" end,
    GetPlayerFacing = function() return state.facing end,
    C_Map = {
      GetBestMapForUnit = function() return state.map end,
      GetPlayerMapPosition = function()
        state.reads = state.reads + 1
        if state.x then return vector(state.x, state.y) end
      end,
      GetWorldPosFromMapPos = function(mapID, p) return 1, vector(p.x * 1000, p.y * 1000) end,
      GetMapInfo = function(mapID) return { name = mapID == 1454 and "Orgrimmar" or "Durotar" } end,
    },
  } })
  env.CraftBuddyCharDB = charDB
  local ns = T.WoW.Load(env, T.WoW.ReadToc())

  local sent = {}
  for _, message in ipairs({ "CRAFTBUDDY_POSITION_CHANGED", "CRAFTBUDDY_ZONE_CHANGED", "CRAFTBUDDY_LOCATION_UNAVAILABLE" }) do
    sent[message] = {}
    ns.Bus:Listen(message, function(payload) table.insert(sent[message], payload) end, "test")
  end

  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  local function run(msg)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  return ns.Services.Position, sent, env, ctl, run
end

describe("Position at login", function()
  it("reads the open-world position, announces the zone and saves it", function()
    local state = { map = 1411, x = 0.5, y = 0.75, facing = 1 }
    local Position, sent, env = start(state)
    local pos = Position:Get()
    expect({ pos.uiMapID, pos.x, pos.y, pos.continentID, pos.wx, pos.wy, pos.facing, pos.live })
      .toEqual({ 1411, 0.5, 0.75, 1, 500, 750, 1, true })
    expect(sent.CRAFTBUDDY_ZONE_CHANGED).toEqual({ 1411 })
    expect(#sent.CRAFTBUDDY_POSITION_CHANGED).toBe(1)
    expect(env.CraftBuddyCharDB.lastPosition).toEqual({ uiMapID = 1411, x = 0.5, y = 0.75 })
    expect(Position:GetUnavailableReason()).toBeNil()
  end)

  it("starts from the saved position, not live, when the game gives none", function()
    local state = { map = nil }
    local Position, sent = start(state, { schema = 1, lastPosition = { uiMapID = 1454, x = 0.52, y = 0.81 } })
    local pos = Position:Get()
    expect({ pos.uiMapID, pos.x, pos.y, pos.wx, pos.live }).toEqual({ 1454, 0.52, 0.81, 520, false })
    expect(sent.CRAFTBUDDY_LOCATION_UNAVAILABLE).toEqual({ "unknown" })
    expect(sent.CRAFTBUDDY_ZONE_CHANGED).toEqual({})
  end)
end)

describe("Position in instances", function()
  it("keeps the last open-world position, not live, and announces the instance once", function()
    local state = { map = 1411, x = 0.5, y = 0.75, facing = 1 }
    local Position, sent, env, ctl = start(state)
    state.instance, state.map, state.x = true, 9999, 0.1
    ctl.Fire("ZONE_CHANGED_NEW_AREA")
    ctl.Fire("ZONE_CHANGED")
    local pos = Position:Get()
    expect({ pos.uiMapID, pos.x, pos.live }).toEqual({ 1411, 0.5, false })
    expect(sent.CRAFTBUDDY_LOCATION_UNAVAILABLE).toEqual({ "instance" })
    expect(#sent.CRAFTBUDDY_POSITION_CHANGED).toBe(2) -- login, then the switch to not live
    expect(env.CraftBuddyCharDB.lastPosition.uiMapID).toBe(1411)
  end)

  it("goes live again on leaving and re-announces the zone", function()
    local state = { map = 1411, x = 0.5, y = 0.75 }
    local Position, sent, _, ctl = start(state)
    state.instance = true
    ctl.Fire("ZONE_CHANGED_NEW_AREA")
    state.instance = false
    ctl.Fire("PLAYER_ENTERING_WORLD")
    expect(Position:Get().live).toBe(true)
    expect(Position:GetUnavailableReason()).toBeNil()
    expect(sent.CRAFTBUDDY_ZONE_CHANGED).toEqual({ 1411, 1411 })
  end)
end)

describe("Position updates", function()
  it("announces a zone only when the map changes", function()
    local state = { map = 1411, x = 0.5, y = 0.75 }
    local _, sent, _, ctl = start(state)
    state.x = 0.51
    ctl.Fire("ZONE_CHANGED")
    state.map, state.x = 1454, 0.2
    ctl.Fire("ZONE_CHANGED_NEW_AREA")
    expect(sent.CRAFTBUDDY_ZONE_CHANGED).toEqual({ 1411, 1454 })
    expect(#sent.CRAFTBUDDY_POSITION_CHANGED).toBe(3)
  end)

  it("does not tick without users", function()
    local state = { map = 1411, x = 0.5, y = 0.75 }
    local Position, _, _, ctl = start(state)
    local before = state.reads
    ctl.Advance(5)
    expect(state.reads).toBe(before)
    expect(Position:IsLive()).toBe(false)
  end)

  it("ticks 4 times a second while moving, for as long as someone needs it", function()
    local state = { map = 1411, x = 0.5, y = 0.75, facing = 0 }
    local Position, sent, _, ctl = start(state)
    Position:Acquire("pins")
    Position:Acquire("window")
    ctl.Fire("PLAYER_STARTED_MOVING")
    local changes = #sent.CRAFTBUDDY_POSITION_CHANGED
    for _ = 1, 4 do
      state.x = state.x + 0.001
      ctl.Advance(0.25)
    end
    expect(#sent.CRAFTBUDDY_POSITION_CHANGED - changes).toBe(4)

    Position:Release("pins")
    expect(Position:IsLive()).toBe(true)
    Position:Release("window")
    expect(Position:IsLive()).toBe(false)
    local reads = state.reads
    ctl.Advance(2)
    expect(state.reads).toBe(reads)
  end)

  it("skips idle ticks, except to follow turning and a read every 2 seconds", function()
    local state = { map = 1411, x = 0.5, y = 0.75, facing = 0 }
    local Position, sent, _, ctl = start(state)
    Position:Acquire("pins")
    ctl.Advance(1.75) -- 7 idle ticks
    local reads = state.reads
    expect(reads).toBe(1) -- only the login read
    ctl.Advance(0.25) -- 8th tick is forced
    expect(state.reads).toBe(2)
    local changes = #sent.CRAFTBUDDY_POSITION_CHANGED
    expect(changes).toBe(1) -- the forced read found nothing new

    state.facing = 1.5
    ctl.Advance(0.25)
    expect(state.reads).toBe(3)
    expect(#sent.CRAFTBUDDY_POSITION_CHANGED).toBe(2)
    expect(Position:Get().facing).toBe(1.5)
  end)

  it("stops ticking reads after the player stops moving", function()
    local state = { map = 1411, x = 0.5, y = 0.75, facing = 0 }
    local Position, _, _, ctl = start(state)
    Position:Acquire("pins")
    ctl.Fire("PLAYER_STARTED_MOVING")
    ctl.Advance(0.5)
    ctl.Fire("PLAYER_STOPPED_MOVING")
    local reads = state.reads
    ctl.Advance(1.0) -- ticks 3 to 6: idle, none forced
    expect(state.reads).toBe(reads)
  end)
end)

describe("/craftbuddy debug pos", function()
  it("prints the live position, world position and who needs updates", function()
    local state = { map = 1454, x = 0.5228, y = 0.814, facing = math.pi }
    local Position, _, _, _, run = start(state)
    Position:Acquire("pins")
    local out = run("debug pos")
    expect(out).toContain("Live position: Orgrimmar (1454) 52.3, 81.4")
    expect(out).toContain("Continent 1, world 522.8, 814.0, facing 180°")
    expect(out).toContain("Live updates on for 1 user: pins")
  end)

  it("prints the last known position and the reason in an instance, in Turkish too", function()
    local state = { map = 1411, x = 0.5, y = 0.75 }
    local Position, _, _, ctl, run = start(state)
    state.instance = true
    run("lang tr")
    local out = run("debug pos")
    expect(out).toContain("Son bilinen konum: Durotar (1411) 50.0, 75.0")
    expect(out).toContain("Canlı değil: zindan, raid veya savaş alanındasın")
    expect(out).toContain("Canlı güncelleme kapalı")
    expect(Position:Get().live).toBe(false)
  end)

  it("says when no position is known", function()
    local _, _, _, _, run = start({})
    expect(run("debug pos")).toContain("No position known yet.")
  end)
end)
