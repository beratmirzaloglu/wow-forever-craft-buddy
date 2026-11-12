local function setup()
  local env, ctl = T.WoW.NewEnv()
  local ns = T.WoW.Load(env, { "Core/Init.lua", "Core/Util.lua", "Core/Events.lua", "Core/Bus.lua" })
  return ns, ctl
end

-- The single hidden frame Events.lua creates.
local function eventFrame(ctl)
  for frame in pairs(ctl.eventFrames) do return frame end
end

describe("Events", function()
  it("keeps a second listener running after the first is removed", function()
    local ns, ctl = setup()
    local hits = {}
    ns.Events:On("PLAYER_LEVEL_UP", function(level) hits[#hits + 1] = "a" .. level end, "A")
    ns.Events:On("PLAYER_LEVEL_UP", function(level) hits[#hits + 1] = "b" .. level end, "B")
    ctl.Fire("PLAYER_LEVEL_UP", 10)
    ns.Events:Off("PLAYER_LEVEL_UP", "A")
    ctl.Fire("PLAYER_LEVEL_UP", 11)
    expect(hits).toEqual({ "a10", "b10", "b11" })
  end)

  it("removes every listener of an owner at once", function()
    local ns, ctl = setup()
    local hits = 0
    local owner = { name = "Module" }
    ns.Events:On("PLAYER_MONEY", function() hits = hits + 1 end, owner)
    ns.Events:On("PLAYER_LEVEL_UP", function() hits = hits + 1 end, owner)
    ns.Events:OffAll(owner)
    ctl.Fire("PLAYER_MONEY")
    ctl.Fire("PLAYER_LEVEL_UP")
    expect(hits).toBe(0)
    expect(ns.Events:Has("PLAYER_MONEY")).toBe(false)
  end)

  it("unregisters the frame event when the last listener leaves", function()
    local ns, ctl = setup()
    ns.Events:On("ZONE_CHANGED", function() end, "A")
    local frame = eventFrame(ctl)
    expect(frame:IsEventRegistered("ZONE_CHANGED")).toBe(true)
    ns.Events:Off("ZONE_CHANGED", "A")
    expect(frame:IsEventRegistered("ZONE_CHANGED")).toBe(false)
  end)

  it("can remove a listener by its function", function()
    local ns, ctl = setup()
    local hits = 0
    local function fn() hits = hits + 1 end
    ns.Events:On("PLAYER_MONEY", fn)
    ns.Events:Off("PLAYER_MONEY", fn)
    ctl.Fire("PLAYER_MONEY")
    expect(hits).toBe(0)
  end)

  it("returns false for events the client does not know, without erroring", function()
    local ns, ctl = setup()
    ctl.unknownEvents.NOT_IN_FOREVER = true -- the client errors on registering and on unregistering it
    expect(ns.Events:On("NOT_IN_FOREVER", function() end, "A")).toBe(false)
    expect(ns.Events:Has("NOT_IN_FOREVER")).toBe(false)
    expect(ns.Events:On("PLAYER_MONEY", function() end, "A")).toBe(true)
    expect(ns.Events:On("NOT_IN_FOREVER", function() end, "A")).toBe(false) -- again: still no error
    ns.Events:OffAll("A")
    expect({ ns.Events:Has("PLAYER_MONEY"), ns.Events:Has("NOT_IN_FOREVER") }).toEqual({ false, false })
  end)

  it("filters unit events by unit", function()
    local ns, ctl = setup()
    local units = {}
    ns.Events:OnUnit("UNIT_LEVEL", "player", function(unit) units[#units + 1] = unit end, "A")
    ctl.Fire("UNIT_LEVEL", "target")
    ctl.Fire("UNIT_LEVEL", "player")
    expect(units).toEqual({ "player" })
  end)

  it("keeps dispatching when a listener errors, and disables only that listener", function()
    local ns, ctl = setup()
    local good, bad = 0, 0
    ns.Events:On("PLAYER_MONEY", function() bad = bad + 1; error("oops") end, "Broken")
    ns.Events:On("PLAYER_MONEY", function() good = good + 1 end, "Fine")
    ctl.Fire("PLAYER_MONEY")
    ctl.Fire("PLAYER_MONEY")
    expect(good).toBe(2)
    expect(bad).toBe(1)
    expect(ns.Util.IsDisabled("event:PLAYER_MONEY:Broken")).toBe(true)
    expect(#ctl.errors).toBe(1)
  end)

  it("tolerates listeners that unsubscribe or subscribe during dispatch", function()
    local ns, ctl = setup()
    local hits = {}
    ns.Events:On("PLAYER_LOGIN", function()
      hits[#hits + 1] = "self-removing"
      ns.Events:Off("PLAYER_LOGIN", "A")
      ns.Events:On("PLAYER_LOGIN", function() hits[#hits + 1] = "late" end, "C")
    end, "A")
    ns.Events:On("PLAYER_LOGIN", function() hits[#hits + 1] = "b" end, "B")
    ctl.Fire("PLAYER_LOGIN")
    ctl.Fire("PLAYER_LOGIN")
    expect(hits).toEqual({ "self-removing", "b", "b", "late" })
  end)
end)

describe("Bus", function()
  it("delivers messages with their payload", function()
    local ns = setup()
    local got
    ns.Bus:Listen("CRAFTBUDDY_ZONE_CHANGED", function(mapID) got = mapID end, "A")
    ns.Bus:Send("CRAFTBUDDY_ZONE_CHANGED", 1453)
    expect(got).toBe(1453)
  end)

  it("supports per-owner removal", function()
    local ns = setup()
    local hits = {}
    ns.Bus:Listen("CRAFTBUDDY_DATA_UPDATED", function() hits[#hits + 1] = "a" end, "A")
    ns.Bus:Listen("CRAFTBUDDY_DATA_UPDATED", function() hits[#hits + 1] = "b" end, "B")
    ns.Bus:Listen("CRAFTBUDDY_ZONE_CHANGED", function() hits[#hits + 1] = "a-zone" end, "A")
    ns.Bus:Unlisten("CRAFTBUDDY_DATA_UPDATED", "B")
    ns.Bus:Send("CRAFTBUDDY_DATA_UPDATED")
    ns.Bus:UnlistenAll("A")
    ns.Bus:Send("CRAFTBUDDY_DATA_UPDATED")
    ns.Bus:Send("CRAFTBUDDY_ZONE_CHANGED")
    expect(hits).toEqual({ "a" })
  end)

  it("ignores messages nobody listens to", function()
    local ns = setup()
    expect(function() ns.Bus:Send("CRAFTBUDDY_NOTHING") end).never.toThrow()
  end)
end)
