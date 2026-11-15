-- Flight times at the flight master (docs/22-FEATURE-ROUTES.md §Uçuş süreleri, ADR-066): a trip's time (measured,
-- the hops' flight paths, rough from the straight line), the clock, the rows in order, and the window against a
-- fake flight map: off by default, beside the flight map, the game's own route and its stops, measured flights,
-- the tooltip, Turkish, closing, safe mode and other flight time addons.

local Pure
do
  local env = T.WoW.NewEnv()
  Pure = T.WoW.Load(env, T.WoW.ReadToc()).UI.FlightTimes.Pure
end

-- [TaxiNodes ID] = { name, continent, world X, world Y, uiMapID, x, y, f }
local FLIGHTS = {
  [2] = { "Stormwind, Elwynn", 0, 0, 0, 1453, 50, 50, f = "A" },
  [4] = { "Sentinel Hill, Westfall", 0, -1800, 500, 1436, 56, 52, f = "A" },
  [5] = { "Lakeshire, Redridge", 0, 0, -2700, 1433, 25, 59, f = "A" },
  [12] = { "Darkshire, Duskwood", 0, -1700, -1700, 1430, 17, 38, f = "A" },
  [40] = { "Astranaar, Ashenvale", 1, 0, 0, 1440, 34, 48, f = "A" },
}
local LINKS = { [2] = { [4] = 73, [5] = 90 }, [5] = { [12] = 70 } }

describe("FlightTimes.Pure", function()
  it("takes a whole flight timed before over the sum of its hops", function()
    expect({ Pure.Trip(2, 12, { { 2, 5 }, { 5, 12 } }, LINKS, FLIGHTS, { ["2:12"] = 150 }) }).toEqual({ 150, "measured" })
    expect({ Pure.Trip(2, 12, { { 2, 5 }, { 5, 12 } }, LINKS, FLIGHTS, {}) }).toEqual({ 160, "path" })
    expect({ Pure.Trip(2, 4, {}, LINKS, FLIGHTS, nil) }).toEqual({ 73, "path" })
  end)

  it("estimates a hop the data lacks from the straight line, and gives up across continents or unknown places", function()
    local s, source = Pure.Trip(4, 12, {}, LINKS, FLIGHTS, {})
    expect({ math.floor(s + 0.5), source }).toEqual({ math.floor(math.sqrt(100 ^ 2 + 2200 ^ 2) * Pure.CURVE / Pure.FLY_SPEED + 0.5), "rough" })
    expect(Pure.Trip(2, 40, {}, LINKS, FLIGHTS, {})).toBeNil()
    expect(Pure.Trip(2, 77, {}, LINKS, FLIGHTS, {})).toBeNil()
  end)

  it("shows a measured time to the second and an estimate to five seconds, at least one", function()
    expect({ { Pure.Clock(73, false) }, { Pure.Clock(73, true) }, { Pure.Clock(0.2, false) }, { Pure.Clock(125.4, true) } })
      .toEqual({ { 1, 13 }, { 1, 15 }, { 0, 1 }, { 2, 5 } })
  end)

  it("lists the reachable flights from here, the fastest first, unknown times last", function()
    local nodes = {
      { id = 2, slot = 1, state = "current", name = "Stormwind, Elwynn" },
      { id = 12, slot = 4, state = "reachable" },
      { id = 4, slot = 2, state = "reachable" },
      { id = 5, slot = 3, state = "reachable" },
      { id = 30, slot = 5, state = "unreachable" },
      { id = 31, slot = 6, state = "reachable" },
    }
    local hops = { [2] = { { 1, 2 } }, [3] = { { 1, 3 } }, [4] = { { 1, 3 }, { 3, 4 } }, [6] = { { 1, 6 } } }
    local rows = Pure.Rows(2, nodes, function(slot) return hops[slot] end, function(slot) return slot * 100 end,
      LINKS, FLIGHTS, {})
    local out = {}
    for i, r in ipairs(rows) do out[i] = { r.id, r.seconds, r.stops, r.cost } end
    expect(out).toEqual({ { 4, 73, 0, 200 }, { 5, 90, 0, 300 }, { 12, 160, 1, 400 }, { 31, nil, 0, 600 } })
  end)
end)

---------------------------------------------------------------------------
-- A fake flight map: nodes by slot, the game's route to each, the costs and a shown flight map frame.
---------------------------------------------------------------------------

local NODES = {
  { nodeID = 2, slotIndex = 1, state = 0, name = "Stormwind, Elwynn" },
  { nodeID = 4, slotIndex = 2, state = 1, name = "Sentinel Hill, Westfall" },
  { nodeID = 5, slotIndex = 3, state = 1, name = "Lakeshire, Redridge" },
  { nodeID = 12, slotIndex = 4, state = 1, name = "Darkshire, Duskwood" },
  { nodeID = 30, slotIndex = 5, state = 2, name = "Hidden, Nowhere" },
}
local HOPS = { [2] = { { 1, 2 } }, [3] = { { 1, 3 } }, [4] = { { 1, 3 }, { 3, 4 } } }

local function start(opts)
  opts = opts or {}
  local env, ctl = T.WoW.NewEnv({ globals = {
    UISpecialFrames = {},
    Enum = { FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 } },
    GetTaxiMapID = function() return 1415 end,
    C_TaxiMap = { GetAllTaxiNodes = function() return NODES end },
    GetNumRoutes = function(slot) return HOPS[slot] and #HOPS[slot] or 0 end,
    TaxiGetNodeSlot = function(slot, i, source) local h = HOPS[slot][i] return source and h[1] or h[2] end,
    TaxiNodeCost = function(slot) return slot == 4 and 1250 or 0 end,
  } })
  env.CraftBuddyDB = opts.saved
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ns.Data.LoadTravel = function()
    local links = {}
    for a, to in pairs(LINKS) do links[a] = {} for b, s in pairs(to) do links[a][b] = s end end
    return { flights = FLIGHTS, links = links, transports = {} }
  end
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local map = env.CreateFrame("Frame", "FlightMapFrame", env.UIParent)
  env.GameTooltip = env.GameTooltip or env.CreateFrame("GameTooltip", "GameTooltip", env.UIParent)
  local t = { ns = ns, ctl = ctl, env = env, FT = ns.UI.FlightTimes, map = map }
  function t.open()
    ctl.Fire("TAXIMAP_OPENED")
    ctl.Advance(0)
  end
  -- A flight point's tooltip as the flight map shows it: owned by its pin, the game's line, then shown.
  function t.hover(nodeID)
    local pin = env.CreateFrame("Frame", nil, map)
    pin.taxiNodeData = { nodeID = nodeID }
    local tip = env.GameTooltip
    tip:Hide()
    tip:SetOwner(pin, "ANCHOR_RIGHT")
    tip:ClearLines()
    tip:AddLine("the game's line")
    tip:Show()
    local out = {}
    for i = 2, tip:NumLines() do out[#out + 1] = tip.__lines[i] end
    return out
  end
  return t
end

local ON = { settings = { routes = { flightTimes = true } } }

describe("Flight times in the flight points' tooltips", function()
  it("is off by default: the flight map's tooltips stay the game's", function()
    local t = start()
    t.open() -- (Routes hears TAXIMAP_OPENED for itself: the known flight points)
    expect(t.hover(4)).toEqual({})
    expect(t.ns.DB:Get("settings.routes.flightTimes")).toBe(false)
  end)

  it("adds how long the flight takes, the game's stops and its route", function()
    local t = start({ saved = ON })
    t.open()
    expect(t.hover(4)).toEqual({ "CraftBuddy · Flight: ~1 min 15 s" })
    expect(t.hover(12)).toEqual({ "CraftBuddy · Flight: ~2 min 40 s · 1 stop", "Stormwind > Lakeshire > Darkshire" })
    expect(t.hover(2)).toEqual({}) -- here
    expect(t.hover(30)).toEqual({}) -- not reachable
    expect(t.ctl.errors).toEqual({})
  end)

  it("shows a flight timed before to the second", function()
    local t = start({ saved = { settings = { routes = { flightTimes = true } }, routes = { measured = { ["2:4"] = 71 } } } })
    t.open()
    expect(t.hover(4)).toEqual({ "CraftBuddy · Flight: 1 min 11 s" })
    expect(t.FT:GetRows()[4].source).toBe("measured")
  end)

  it("speaks Turkish, stops with the flight map and stays away in safe mode", function()
    local t = start({ saved = ON })
    t.ns.Locale:Set("trTR")
    t.open()
    -- the game's line font (FRIZQT) has no ş: CraftBuddy's line gets a Turkish-capable copy until the tooltip hides
    -- (user report 2026-11-15: "Uçu□:")
    local line = { font = "GAME" }
    function line:SetFontObject(f) self.font = f end
    function line:GetFontObject() return self.font end
    function line:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
    t.env.GameTooltipTextLeft2 = line
    expect(t.hover(12)[1]).toBe("CraftBuddy · Uçuş: ~2 dk 40 sn · 1 aktarma")
    expect(line.font ~= "GAME" and line.font ~= nil).toBe(true)
    t.env.GameTooltip:Hide()
    expect(line.font).toBe("GAME")
    expect({ t.ns.UI.Tooltip.NeedsTurkishFont("Uçuş"), t.ns.UI.Tooltip.NeedsTurkishFont("İç"),
      t.ns.UI.Tooltip.NeedsTurkishFont("CraftBuddy · Flight: ~1 min"), t.ns.UI.Tooltip.NeedsTurkishFont("Üç çöp") })
      .toEqual({ true, true, false, false })
    t.ctl.Fire("TAXIMAP_CLOSED")
    expect(t.hover(12)).toEqual({})
    t.ns.Integrations:SetSafeMode(true)
    t.open()
    expect(t.hover(12)).toEqual({})
    t.ns.Locale:Set("enUS")
  end)

  it("follows its setting and names other flight time addons", function()
    local t = start()
    t.ns.DB:Set("settings.routes.flightTimes", true)
    t.open()
    expect(#t.hover(4)).toBe(1)
    t.ns.DB:Set("settings.routes.flightTimes", false)
    expect(t.hover(4)).toEqual({})
    expect(t.FT:OtherAddons()).toEqual({})
    t.ctl.loadedAddons.ForeverFlightPath = true
    expect(t.FT:OtherAddons()).toEqual({ "ForeverFlightPath" })
  end)
end)
