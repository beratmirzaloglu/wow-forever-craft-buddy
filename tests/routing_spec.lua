-- Services/Routing.lua (P17-3, docs/22-FEATURE-ROUTES.md §Rota arama, ADR-033): the fastest route over walking,
-- flights and transports; factions, known flight points, flights on through more points as one leg, staying on
-- board, the "walking is as good" rule; and two real routes on the shipped travel data.

local env = T.WoW.NewEnv()
local ns = T.WoW.Load(env, { "Core/Init.lua", "Services/Routing.lua", "Data/Travel/Generated.lua" })
local Routing = ns.Services.Routing
local Pure = Routing.Pure

-- Continent 0: Alpha, Beta, Gamma (Alliance) on a line 6000 yards apart, Horde Post and Neutral Town beside them.
-- An Alliance boat and a Horde zeppelin to continent 1, and a neutral boat with three docks.
local function world()
  return {
    flights = {
      [1] = { "Alpha, Zone", 0, 0, 0, 10, 50, 50, f = "A" },
      [2] = { "Beta, Zone", 0, 6000, 0, 10, 50, 40, f = "A" },
      [3] = { "Gamma, Zone", 0, 12000, 0, 10, 50, 30, f = "A" },
      [4] = { "Horde Post, Zone", 0, 0, 300, 10, 48, 50, f = "H" },
      [5] = { "Neutral Town, Zone", 0, 6000, 300, 10, 48, 40, f = "AH" },
    },
    links = {
      [1] = { [2] = 100 }, [2] = { [1] = 100, [3] = 100 }, [3] = { [2] = 100 },
      [4] = { [5] = 150 }, [5] = { [4] = 150 },
    },
    transports = {
      { id = 9, kind = "boat", f = "A", cycle = 300, legs = { 120, 120 },
        stops = { { 0, 12000, 100, 10, 49, 30, "Dock West" }, { 1, 0, 0, 20, 50, 50, "Dock East" } } },
      { id = 10, kind = "zeppelin", f = "H", cycle = 260, legs = { 100, 100 },
        stops = { { 0, 0, 400, 10, 47, 50, "Tower South" }, { 1, 0, 400, 20, 47, 50, "Tower North" } } },
      { id = 11, kind = "boat", cycle = 300, legs = { 100, 50, 120 },
        stops = { { 0, 6000, 600, 10, 46, 40, "Port A" }, { 1, 3000, 0, 20, 50, 45, "Port B" },
          { 1, 6000, 0, 20, 50, 40, "Port C" } } },
    },
  }
end

local function at(c, wx, wy) return { c = c, wx = wx, wy = wy } end

local function kinds(route)
  local out = {}
  for i, leg in ipairs(route.legs) do out[i] = leg.kind end
  return out
end

local function route(faction, from, to, known, data)
  return Pure.Route(Pure.Places(data or world(), faction, known), from, to, Pure.WALK_SPEED)
end

describe("Routing.Pure basics", function()
  it("walks at a mount's speed from level 40", function()
    expect(Pure.WalkSpeed(39)).toBe(Pure.WALK_SPEED)
    expect(Pure.WalkSpeed(40)).toBe(Pure.MOUNT_SPEED)
    expect(Pure.WalkSpeed(nil)).toBe(Pure.WALK_SPEED)
  end)

  it("drops the zone from a flight point's name", function()
    expect(Pure.PlaceName("Menethil Harbor, Wetlands")).toBe("Menethil Harbor")
    expect(Pure.PlaceName("Rut'theran Village, Teldrassil")).toBe("Rut'theran Village")
    expect(Pure.PlaceName("Ratchet")).toBe("Ratchet")
  end)

  it("lets a faction fly from its own and both factions' points, a neutral player only from both", function()
    expect(Pure.CanFly("A", "A")).toBe(true)
    expect(Pure.CanFly("AH", "H")).toBe(true)
    expect(Pure.CanFly("A", "H")).toBe(false)
    expect(Pure.CanFly("AH", nil)).toBe(true)
    expect(Pure.CanFly("A", nil)).toBe(false)
    expect(Pure.CanBoard(nil, "H")).toBe(true)
    expect(Pure.CanBoard("H", "A")).toBe(false)
    expect(Pure.CanBoard("A", nil)).toBe(false)
  end)

  it("turns map positions into 0-1 and joins docks both ways", function()
    local places = Pure.Places(world(), "A")
    local alpha, dock
    for _, p in ipairs(places) do
      if p.name == "Alpha" then alpha = p end
      if p.name == "Dock West" then dock = p end
    end
    expect(alpha.x).toBe(0.5)
    expect(#alpha.fly).toBe(1)
    expect(#dock.ride).toBe(1)
  end)
end)

describe("Routing.Pure.Route", function()
  it("walks to a target nearby", function()
    local r = route("A", at(0, 0, 50), at(0, 300, 50))
    expect(kinds(r)).toEqual({ "walk" })
    expect(r.walk).toBe(true)
  end)

  it("flies on through more points as one leg and boards once", function()
    local r = route("A", at(0, 0, 50), at(0, 12000, 50))
    expect(kinds(r)).toEqual({ "walk", "fly", "walk" })
    local fly = r.legs[2]
    expect(fly.from.name).toBe("Alpha")
    expect(fly.to.name).toBe("Gamma")
    expect(fly.hops).toBe(2)
    expect(fly.seconds).toBe(Pure.BOARDING + 200)
  end)

  it("flies only between the points the player knows", function()
    local r = route("A", at(0, 0, 50), at(0, 12000, 50), { [1] = true, [2] = true })
    expect(kinds(r)).toEqual({ "walk", "fly", "walk" })
    expect(r.legs[2].to.name).toBe("Beta")
    r = route("A", at(0, 0, 50), at(0, 12000, 50), {})
    expect(kinds(r)).toEqual({ "walk" })
  end)

  it("keeps a faction off the other faction's flight points", function()
    local r = route("H", at(0, 0, 50), at(0, 12000, 50))
    expect(kinds(r)).toEqual({ "walk", "fly", "walk" })
    expect(r.legs[2].from.name).toBe("Horde Post")
    expect(r.legs[2].to.name).toBe("Neutral Town")
  end)

  it("sails to another continent with half a loop's wait", function()
    local r = route("A", at(0, 12000, 50), at(1, 0, 50))
    expect(kinds(r)).toEqual({ "walk", "boat", "walk" })
    local boat = r.legs[2]
    expect(boat.from.name).toBe("Dock West")
    expect(boat.to.name).toBe("Dock East")
    expect(boat.wait).toBe(150)
    expect(boat.seconds).toBe(270)
  end)

  it("keeps the Alliance off the Horde's zeppelin, and drops a walk of a few steps", function()
    local r = route("A", at(0, 0, 400), at(1, 0, 400))
    for _, leg in ipairs(r.legs) do expect(leg.kind ~= "zeppelin").toBe(true) end
    r = route("H", at(0, 0, 400), at(1, 0, 400))
    expect(kinds(r)).toEqual({ "zeppelin" })
    expect(r.legs[1].to.name).toBe("Tower North")
  end)

  it("takes a neutral player only on everyone's transports, staying on board past a dock", function()
    local r = route(nil, at(0, 0, 50), at(1, 6000, 50))
    expect(kinds(r)).toEqual({ "walk", "boat", "walk" })
    expect(r.legs[2].to.name).toBe("Port C")
    expect(r.legs[2].seconds).toBe(150 + 100 + 50)
  end)

  it("has no route to a continent nothing goes to, or from an instance", function()
    expect(route("A", at(0, 0, 0), at(5, 0, 0))).toBeNil()
    expect(route("A", { wx = 0, wy = 0 }, at(0, 0, 0))).toBeNil()
  end)

  it("walks when the route is not clearly faster", function()
    local direct = 6000 * Pure.WALK_FACTOR / Pure.WALK_SPEED -- about 1114 s
    local data = world()
    data.links[1][2] = math.floor(direct * (1 - Pure.MIN_GAIN)) - 20 -- with boarding and the short walks: not 15 % faster
    expect(kinds(route("A", at(0, 0, 50), at(0, 6000, 50), nil, data))).toEqual({ "walk" })
    data.links[1][2] = math.floor(direct * (1 - Pure.MIN_GAIN)) - 60
    expect(kinds(route("A", at(0, 0, 50), at(0, 6000, 50), nil, data))).toEqual({ "walk", "fly", "walk" })
  end)

  it("carries the start's and goal's own fields onto the legs", function()
    local goal = at(1, 0, 50)
    goal.name = "Target"
    local r = route("A", at(0, 12000, 50), goal)
    expect(r.legs[#r.legs].to.name).toBe("Target")
  end)
end)

describe("Routing on the shipped travel data", function()
  local data = Routing:Data()
  local function flight(prefix)
    for _, f in pairs(data.flights) do
      if f[1]:sub(1, #prefix) == prefix then return at(f[2], f[3], f[4]) end
    end
  end

  it("goes from Ironforge to Theramore by flight to Menethil Harbor, then the boat", function()
    local r = Routing:Find(flight("Ironforge"), flight("Theramore"), { faction = "A", key = "A:all" })
    expect(kinds(r)).toEqual({ "fly", "walk", "boat", "walk" })
    expect(r.legs[1].to.name).toBe("Menethil Harbor")
    expect(r.legs[3].t.id).toBe(292)
    expect(r.legs[3].to.name).toBe("Theramore")
  end)

  it("goes from Orgrimmar to Undercity by zeppelin, and not as the Alliance", function()
    local r = Routing:Find(flight("Orgrimmar"), flight("Undercity"), { faction = "H", key = "H:all" })
    expect(kinds(r)).toEqual({ "walk", "zeppelin", "walk" })
    expect(r.legs[2].from.name).toBe("Orgrimmar")
    expect(r.legs[2].to.name).toBe("Undercity")
    r = Routing:Find(flight("Orgrimmar"), flight("Undercity"), { faction = "A", key = "A:all" })
    for _, leg in ipairs(r.legs) do expect(leg.kind ~= "zeppelin").toBe(true) end
  end)

  it("takes the Deeprun Tram from Stormwind to Loch Modan with no flight known, and keeps the Horde off it", function()
    -- user report 2026-11-14: the route walked over the mountains; tram to Ironforge, then on foot
    local r = Routing:Find(flight("Stormwind"), flight("Thelsamar"), { faction = "A", known = {}, key = "A:none", speed = 7 })
    expect(kinds(r)).toEqual({ "walk", "tram", "walk" })
    expect({ r.legs[2].from.name, r.legs[2].to.name, r.legs[2].t.id }).toEqual({ "Stormwind City", "Ironforge", 900001 })
    local walk = Routing:Find(flight("Stormwind"), flight("Thelsamar"), { faction = "H", known = {}, key = "H:none", speed = 7 })
    for _, leg in ipairs(walk and walk.legs or {}) do expect(leg.kind ~= "tram").toBe(true) end
  end)

  it("steps through the Teldrassil portal between Rut'theran Village and Darnassus", function()
    local r = Routing:Find(flight("Rut'theran"), at(1, 9946.3 + 30, 2613 + 30), { faction = "A", key = "A:all", speed = 7 })
    expect(kinds(r)).toEqual({ "walk", "portal", "walk" }) -- from the flight master to the portal, through, a few steps
    expect({ r.legs[2].to.name, r.seconds < 60 }).toEqual({ "Darnassus", true })
  end)
end)
