-- tools/build-data/travel.lua (P17-2, docs/22-FEATURE-ROUTES.md §Veri, ADR-033): map positions from world
-- positions, flight points and their factions, direct flights, the boats' and zeppelins' stops and times, and the
-- generated CraftBuddy/Data/Travel/Generated.lua.

local HERE = T.root .. "tools/build-data/"
local Travel = dofile(HERE .. "travel.lua")
local manual = dofile(HERE .. "travel_manual.lua")

describe("Travel.MapPos", function()
  -- Westfall's box and a bigger one around it (a continent-sized zone); the second map is a city
  local assignments = {
    { UiMapID = "1436", MapID = "0", Region_0 = "-11733.33", Region_1 = "-483.33", Region_3 = "-9400", Region_4 = "3016.67" },
    { UiMapID = "1", MapID = "0", Region_0 = "-20000", Region_1 = "-5000", Region_3 = "0", Region_4 = "5000" },
    { UiMapID = "2", MapID = "0", Region_0 = "-10700", Region_1 = "1000", Region_3 = "-10600", Region_4 = "1100" },
  }
  local types = { [1436] = 3, [1] = 3, [2] = 3 }

  it("turns world X (north) and Y (west) into the zone's x and y", function()
    local ui, x, y = Travel.MapPos(assignments, types, 0, -10628.9, 1036.7) -- Sentinel Hill's flight master
    expect(ui).toBe(2) -- the smallest box holding it
    ui, x, y = Travel.MapPos({ assignments[1], assignments[2] }, types, 0, -10628.9, 1036.7)
    expect(ui).toBe(1436)
    expect(x).toBe(56.6)
    expect(y).toBe(52.7)
  end)

  it("uses the map it is told to, even when the point is off its box", function()
    local ui, x = Travel.MapPos(assignments, types, 0, -10628.9, 3100, 1436)
    expect(ui).toBe(1436)
    expect(x < 0).toBe(true)
  end)

  it("leaves out continents and other continents' maps", function()
    expect(Travel.MapPos(assignments, { [1436] = 2, [1] = 2, [2] = 2 }, 0, -10628.9, 1036.7)).toBeNil()
    expect(Travel.MapPos(assignments, types, 1, -10628.9, 1036.7)).toBeNil()
  end)
end)

describe("Travel.Flights", function()
  local nodes = {
    { ID = "2", Name_lang = "Stormwind, Elwynn", ContinentID = "0", Pos_0 = "-8832.8", Pos_1 = "478.6", MountCreatureID_0 = "0", MountCreatureID_1 = "541" },
    { ID = "11", Name_lang = "Undercity, Tirisfal", ContinentID = "0", Pos_0 = "1568.6", Pos_1 = "268", MountCreatureID_0 = "2224", MountCreatureID_1 = "0" },
    { ID = "19", Name_lang = "Booty Bay, Stranglethorn", ContinentID = "0", Pos_0 = "-14444", Pos_1 = "509", MountCreatureID_0 = "2224", MountCreatureID_1 = "541" },
    { ID = "30", Name_lang = "Quest Path 5", ContinentID = "0", Pos_0 = "0", Pos_1 = "0", MountCreatureID_0 = "2224", MountCreatureID_1 = "0" },
    { ID = "31", Name_lang = "Transport, Grom'gol", ContinentID = "0", Pos_0 = "0", Pos_1 = "0", MountCreatureID_0 = "0", MountCreatureID_1 = "0" },
    { ID = "59", Name_lang = "Dun Baldar, Alterac Valley", ContinentID = "0", Pos_0 = "0", Pos_1 = "0", MountCreatureID_0 = "0", MountCreatureID_1 = "541" },
  }

  it("knows the faction from the mounts: Horde's first, Alliance's second", function()
    local f = Travel.Flights(nodes, { [59] = "Alterac Valley" })
    expect(f[2].f).toBe("A")
    expect(f[11].f).toBe("H")
    expect(f[19].f).toBe("AH")
    expect(f[2].wx).toBe(-8832.8)
    expect(f[2].continent).toBe(0)
  end)

  it("leaves out quest paths, transports' ends and skipped nodes", function()
    local f = Travel.Flights(nodes, { [59] = "Alterac Valley" })
    expect(f[30]).toBeNil()
    expect(f[31]).toBeNil()
    expect(f[59]).toBeNil()
  end)
end)

-- a path along the X axis: points every 320 yards
local function line(pathID, from, count, extra)
  local rows = {}
  for i = 0, count - 1 do
    local r = { PathID = tostring(pathID), NodeIndex = tostring(i), ContinentID = "0", Flags = "0",
      Loc_0 = tostring(from + i * 320), Loc_1 = "0", Delay = "0" }
    for k, v in pairs(extra and extra[i] or {}) do r[k] = v end
    rows[#rows + 1] = r
  end
  return rows
end

describe("Travel.PathPoints and Travel.Links", function()
  it("orders each path's points and reads teleports", function()
    local rows = line(6, 0, 3, { [1] = { Flags = "9" } })
    rows[1], rows[3] = rows[3], rows[1]
    local p = Travel.PathPoints(rows)[6]
    expect(#p).toBe(3)
    expect(p[1].x).toBe(0)
    expect(p[3].x).toBe(640)
    expect(p[2].teleport).toBe(true)
    expect(p[1].teleport).toBeNil()
  end)

  it("times a flight by its length at flight speed", function()
    local points = Travel.PathPoints(line(6, 0, 11))
    local flights = { [2] = {}, [4] = {} }
    local links = Travel.Links({ { ID = "6", FromTaxiNode = "2", ToTaxiNode = "4" }, { ID = "7", FromTaxiNode = "2", ToTaxiNode = "99" } },
      points, flights)
    expect(links[2][4]).toBe(math.floor(3200 / Travel.FLIGHT_SPEED + 0.5))
    expect(links[2][99]).toBeNil() -- not a flight point
  end)
end)

describe("Travel.Transport", function()
  it("finds two docks and times both ways around the loop", function()
    -- dock at 0, sail 3200 yards, dock, sail back to 320 yards off (the loop's end teleports to its start)
    local rows = line(292, 0, 11, { [0] = { Delay = "60" }, [10] = { Delay = "30" } })
    for i = 1, 9 do
      rows[#rows + 1] = { PathID = "292", NodeIndex = tostring(10 + i), ContinentID = "0", Flags = "0",
        Loc_0 = tostring(3200 - i * 320), Loc_1 = "0", Delay = "0" }
    end
    local t = Travel.Transport(Travel.PathPoints(rows)[292])
    expect(#t.stops).toBe(2)
    expect(t.stops[1].wx).toBe(0)
    expect(t.stops[2].wx).toBe(3200)
    expect(t.legs).toEqual({ 128, 115 }) -- 3200 / 25; back: 2880 yards, then the teleport to the dock
    expect(t.cycle).toBe(128 + 115 + 90)
  end)

  it("counts a loading screen when the transport changes continents and skips teleports", function()
    -- 0 -> 1 sails, 1 -> 2 teleports, 2 -> 3 changes continents, 3 -> 4 sails
    local rows = line(285, 0, 5, { [0] = { Delay = "60" }, [1] = { Flags = "1" }, [4] = { Delay = "60" } })
    rows[4].ContinentID, rows[5].ContinentID = "1", "1"
    local t = Travel.Transport(Travel.PathPoints(rows)[285])
    expect(t.legs[1]).toBe(math.floor(640 / Travel.TRANSPORT_SPEED + Travel.LOADING + 0.5))
    expect(t.legs[2]).toBe(Travel.LOADING) -- the loop back to the first continent
  end)

  it("makes one stop of waits in a row at one dock and of the loop's last and first", function()
    -- Feathermoon: wait, leave, wait at the coast, come back, wait twice at the same dock
    local rows = line(303, 0, 6, { [1] = { Delay = "30" }, [3] = { Delay = "60" }, [5] = { Delay = "30" } })
    rows[6].Loc_0 = rows[2].Loc_0
    rows[#rows + 1] = { PathID = "303", NodeIndex = "6", ContinentID = "0", Flags = "0", Loc_0 = "325", Loc_1 = "0", Delay = "10" }
    local t = Travel.Transport(Travel.PathPoints(rows)[303])
    expect(#t.stops).toBe(2)
    expect(t.stops[1].wx).toBe(320) -- where it leaves from
    expect(t.legs).toEqual({ 26, 51 }) -- 320 -> 960; 960 -> 1600, then to the dock at 320
  end)

  it("is no transport with fewer than two docks", function()
    expect(Travel.Transport(Travel.PathPoints(line(1, 0, 4, { [0] = { Delay = "60" } }))[1])).toBeNil()
  end)
end)

describe("Travel zones for walking", function()
  local assignments = {
    -- the client's boxes (UiMapAssignment, wowf 1.60.1.70753)
    { UiMapID = "1431", MapID = "0", Region_0 = "-11516.667", Region_1 = "-1866.667", Region_3 = "-9716.667", Region_4 = "833.333" },
    { UiMapID = "1430", MapID = "0", Region_0 = "-11533.333", Region_1 = "-3333.333", Region_3 = "-9866.666", Region_4 = "-833.333" },
    { UiMapID = "1453", MapID = "0", Region_0 = "-9154.17", Region_1 = "-14.584", Region_3 = "-7995.83", Region_4 = "1722.92" },
    { UiMapID = "1429", MapID = "0", Region_0 = "-10254.166", Region_1 = "-1935.417", Region_3 = "-7939.583", Region_4 = "1535.417" },
  }
  local types = { [1431] = 3, [1430] = 3, [1453] = 3, [1429] = 3 }
  local names = { [1431] = "Duskwood", [1430] = "Deadwind Pass", [1453] = "Stormwind City", [1429] = "Elwynn Forest" }
  local zones, byName = Travel.Zones(assignments, types, names, { ["Stormwind City"] = "Elwynn Forest" })

  it("keeps the zones' boxes, the cities left to their zone", function()
    expect({ zones[1453], byName["Duskwood"], zones[1431][6] }).toEqual({ nil, 1431, "Duskwood" })
  end)

  it("puts a point in the zone it is nearest the middle of, where boxes overlap", function()
    expect(Travel.ZoneAt(zones, 0, -10515.5, -1261.7)).toBe(1431) -- Darkshire: on Deadwind Pass' edge, in Duskwood
    expect(Travel.ZoneAt(zones, 1, -10515.5, -1261.7)).toBeNil()
  end)

  it("knows a flight point's zone from its name, a short one too", function()
    expect(Travel.FlightZone(zones, byName, "Darkshire, Duskwood", 0, 0, 0)).toBe(1431)
    expect(Travel.FlightZone(zones, byName, "Stormwind, Elwynn", 0, 0, 0)).toBe(1429)
    expect(Travel.FlightZone(zones, byName, "Somewhere", 0, -10515.5, -1261.7)).toBe(1431)
  end)

  it("turns a map position back into the world", function()
    local c, wx, wy = Travel.WorldPos(zones[1431], 77.6, 44.4)
    -- Darkshire's flight master (-10515.5, -1261.7); the map position is rounded to a tenth
    expect({ c, math.abs(wx + 10515.5) < 3, math.abs(wy + 1261.7) < 3 }).toEqual({ 0, true, true })
    expect(Travel.InBox(zones[1431], wx, wy)).toBe(true)
  end)
end)

describe("tools/build-data/travel_manual.lua", function()
  it("joins zones by gates: two zones, a map position or a world one", function()
    for _, g in ipairs(manual.walk.gates) do
      expect({ type(g[1]), type(g[2]), g[1] ~= g[2] }).toEqual({ "string", "string", true })
      expect(g[3] == "world" or g[3] == g[1] or g[3] == g[2]).toBe(true)
      expect({ type(g[4]), type(g[5]) }).toEqual({ "number", "number" })
    end
  end)

  it("gives every transport a kind and a known faction", function()
    local kinds = { boat = true, zeppelin = true, airship = true }
    for id, t in pairs(manual.transports) do
      expect(type(id)).toBe("number")
      expect(kinds[t.kind]).toBe(true)
      expect(t.f == nil or t.f == "A" or t.f == "H").toBe(true)
    end
  end)
end)

describe("CraftBuddy/Data/Travel/Generated.lua", function()
  local ns = { Data = {} }
  assert(loadfile(T.root .. "CraftBuddy/Data/Travel/Generated.lua"))("CraftBuddy", ns)
  local data = ns.Data.LoadTravel()
  local function named(prefix)
    for id, f in pairs(data.flights) do
      if f[1]:sub(1, #prefix) == prefix then return id, f end
    end
  end

  it("stays under its budget and builds fresh tables", function()
    local fh = assert(io.open(T.root .. "CraftBuddy/Data/Travel/Generated.lua", "rb"))
    local size = #fh:read("*a")
    fh:close()
    expect(size <= 40 * 1024).toBe(true)
    expect(ns.Data.LoadTravel() ~= data).toBe(true)
  end)

  it("places the flight points on their zones", function()
    local _, westfall = named("Sentinel Hill")
    expect(westfall[5]).toBe(1436)
    expect(westfall[6]).toBe(56.6)
    expect(westfall[7]).toBe(52.7)
    local count = 0
    for _, f in pairs(data.flights) do
      count = count + 1
      expect(f.f == "A" or f.f == "H" or f.f == "AH").toBe(true)
    end
    expect(count).toBe(data.meta.flights)
  end)

  it("knows each flight point's and dock's zone and the gates between zones", function()
    local _, menethil = named("Menethil Harbor")
    expect(menethil.z).toBe(1437)
    for _, f in pairs(data.flights) do expect(type(f.z)).toBe("number") end
    for _, t in ipairs(data.transports) do
      for _, s in ipairs(t.stops) do expect(type(s[8])).toBe("number") end
    end
    expect(#data.walk.gates >= 30).toBe(true)
    for _, g in ipairs(data.walk.gates) do
      expect({ data.walk.zones[g[1]] ~= nil, data.walk.zones[g[2]] ~= nil }).toEqual({ true, true })
    end
    expect({ data.walk.islands[1438], data.walk.merge[1453] }).toEqual({ true, 1429 }) -- Teldrassil; Stormwind City
  end)

  it("flies from Ironforge to Menethil Harbor, only between flight points", function()
    local ironforge, menethil = named("Ironforge"), named("Menethil Harbor")
    expect(data.links[ironforge][menethil] > 0).toBe(true)
    for from, to in pairs(data.links) do
      expect(data.flights[from] ~= nil).toBe(true)
      for id in pairs(to) do expect(data.flights[id] ~= nil).toBe(true) end
    end
  end)

  it("sails from Menethil Harbor to Theramore and names every dock", function()
    local boat
    for _, t in ipairs(data.transports) do
      if t.id == 292 then boat = t end
      expect(#t.legs).toBe(#t.stops)
      for _, s in ipairs(t.stops) do expect(type(s[7])).toBe("string") end
    end
    expect(boat.kind).toBe("boat")
    expect(boat.f).toBe("A")
    expect(boat.stops[1][7]).toBe("Menethil Harbor")
    expect(boat.stops[2][4]).toBe(1445)
    expect(boat.stops[2][7]).toBe("Theramore")
    expect(#data.transports).toBe(data.meta.transports)
  end)
end)
