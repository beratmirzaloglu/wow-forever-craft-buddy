-- UI/Nav/MapClick.lua (P17-6, docs/22-FEATURE-ROUTES.md §Haritada kısayol, ADR-033): Shift + right-click on the
-- world map places a CraftBuddy waypoint there, through a click catcher of CraftBuddy's own that shows only while the map
-- is open and Shift alone is held; the setting, safe mode and a map that loads after login.

local function vector(x, y)
  return { GetXY = function() return x, y end }
end

local Pure
do
  local env = T.WoW.NewEnv()
  Pure = T.WoW.Load(env, T.WoW.ReadToc()).UI.MapClick.Pure
end

describe("MapClick.Pure", function()
  it("wants Shift alone, with the setting on", function()
    expect(Pure.Wanted(true, false, false, true)).toBe(true)
    expect(Pure.Wanted(true, true, false, true)).toBe(false)
    expect(Pure.Wanted(true, false, true, true)).toBe(false)
    expect(Pure.Wanted(false, false, false, true)).toBe(false)
    expect(Pure.Wanted(true, false, false, false)).toBe(false)
  end)

  it("makes a spot of a click on the map, nothing off it", function()
    expect(Pure.Spot(1436, 0.425, 0.717)).toEqual({ m = 1436, x = 0.425, y = 0.717 })
    expect(Pure.Spot(1436, 1.2, 0.5)).toBeNil()
    expect(Pure.Spot(0, 0.5, 0.5)).toBeNil()
    expect(Pure.Spot(nil, 0.5, 0.5)).toBeNil()
  end)
end)

-- A world map on Westfall (1436, 10 000 yards); the player in it, far from the click (routes off: a plain waypoint).
-- opts: saved (CraftBuddyDB), late (the map loads after login)
local function start(opts)
  opts = opts or {}
  local state = { shift = false, ctrl = false, alt = false, cursor = { 0.425, 0.717 } }
  local env, ctl = T.WoW.NewEnv({ globals = {
    UnitFactionGroup = function() return "Alliance" end,
    UnitClass = function() return "Localized", "WARRIOR" end,
    IsShiftKeyDown = function() return state.shift end,
    IsControlKeyDown = function() return state.ctrl end,
    IsAltKeyDown = function() return state.alt end,
    C_Map = {
      GetBestMapForUnit = function() return 1436 end,
      GetPlayerMapPosition = function() return vector(0.1, 0.1) end,
      GetWorldPosFromMapPos = function(mapID, p)
        if mapID == 1436 then return 0, vector(p.x * 10000, p.y * 10000) end
      end,
      GetMapInfo = function(mapID) if mapID == 1436 then return { name = "Westfall", mapType = 3 } end end,
    },
  } })
  local saved = opts.saved or {}
  saved.settings = saved.settings or {}
  saved.settings.routes = saved.settings.routes or {}
  if saved.settings.routes.auto == nil then saved.settings.routes.auto = false end
  env.CraftBuddyDB = saved
  local function makeMap()
    local map = ctl.CreateFrame("Frame", "WorldMapFrame")
    map:Hide()
    map.ScrollContainer = ctl.CreateFrame("Frame", nil, map)
    map.ScrollContainer:SetFrameLevel(5)
    function map:GetMapID() return 1436 end
    function map:GetNormalizedCursorPosition() return state.cursor[1], state.cursor[2] end
    return map
  end
  if not opts.late then makeMap() end
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
  local t = { state = state, env = env, ctl = ctl, ns = ns, MapClick = ns.UI.MapClick }
  function t.map() return env.WorldMapFrame end
  function t.load()
    makeMap()
    ctl.Fire("ADDON_LOADED", "Blizzard_WorldMap")
  end
  function t.shift(down)
    state.shift = down
    ctl.Fire("MODIFIER_STATE_CHANGED", "LSHIFT", down and 1 or 0)
  end
  function t.shown()
    local c = t.MapClick:GetCatcher()
    return c ~= nil and c:IsShown() == true
  end
  return t
end

describe("MapClick", function()
  it("shows its catcher only while the map is open and Shift is held", function()
    local t = start()
    t.shift(true)
    expect(t.shown()).toBe(false) -- the map is closed: nothing listens
    t.map():Show()
    expect(t.shown()).toBe(true)
    local c = t.MapClick:GetCatcher()
    expect({ c:GetParent(), c:GetFrameLevel(), c.passing }).toEqual({ t.map().ScrollContainer, 5 + t.MapClick.LEVEL, true })
    -- one strata over the map, so a map icon under the cursor never takes the right click (and zooms out)
    t.map().GetFrameStrata = function() return "HIGH" end
    c.SetFrameStrata = function(self, strata) self.strata = strata end
    t.shift(false)
    t.shift(true)
    expect(c.strata).toBe("DIALOG")
    expect({ t.MapClick.Pure.StrataAbove("HIGH"), t.MapClick.Pure.StrataAbove("FULLSCREEN_DIALOG"),
      t.MapClick.Pure.StrataAbove("TOOLTIP") }).toEqual({ "DIALOG", "FULLSCREEN_DIALOG", "DIALOG" })
    t.shift(false)
    expect(t.shown()).toBe(false)
    t.state.ctrl = true
    t.shift(true)
    expect(t.shown()).toBe(false) -- Ctrl + Shift is someone else's
    t.state.ctrl = false
    t.shift(true)
    t.map():Hide()
    expect(t.shown()).toBe(false)
    t.shift(false)
    t.shift(true)
    expect(t.shown()).toBe(false)
  end)

  it("places a waypoint at the right-clicked spot", function()
    local t = start()
    t.map():Show()
    t.shift(true)
    local c = t.MapClick:GetCatcher()
    c:GetScript("OnMouseUp")(c, "LeftButton")
    expect(t.ns.Services.Waypoints:GetActive()).toBeNil()
    c:GetScript("OnMouseUp")(c, "RightButton")
    local w = t.ns.Services.Waypoints:GetActive()
    expect({ w.m, w.x, w.y, w.title }).toEqual({ 1436, 0.425, 0.717, "Map · Westfall 42.5, 71.7" })
    t.state.cursor = { 1.5, 0.5 } -- off the map
    c:GetScript("OnMouseUp")(c, "RightButton")
    expect(t.ns.Services.Waypoints:GetActive().title).toBe("Map · Westfall 42.5, 71.7")
  end)

  it("stays away with the setting off and in safe mode", function()
    local t = start({ saved = { settings = { routes = { mapClick = false } } } })
    t.map():Show()
    t.shift(true)
    expect(t.shown()).toBe(false)
    t.ns.DB:Set("settings.routes.mapClick", true)
    expect(t.shown()).toBe(true)
    t.ns.Integrations:SetSafeMode(true)
    expect(t.shown()).toBe(false)
  end)

  it("waits for a world map that loads after login", function()
    local t = start({ late = true })
    t.load()
    t.map():Show()
    t.shift(true)
    expect(t.shown()).toBe(true)
  end)
end)

describe("MapClick on OpenMap's seamless map (ADR-064)", function()
  -- OpenMap 1.3's API on a seamless map: world (u, v) is the cursor; Westfall (1436) holds it, as x = u, y = v.
  local function openMap(t, opts)
    opts = opts or {}
    local om = { major = 1, version = opts.version or 3, stitched = true, cursor = { 0.3, 0.4 }, sea = false }
    t.env.OpenMapAPI = {
      major = om.major, version = om.version,
      IsStitched = function() return om.stitched end,
      CursorPosition = function() return om.cursor[1], om.cursor[2] end,
      MapAt = function() if not om.sea then return 1436 end end,
      MapFromWorld = function(_, u, v) return u, v end,
    }
    t.ctl.loadedAddons.OpenMap = true
    t.ctl.Fire("ADDON_LOADED", "OpenMap") -- detected the way a late-loading addon is
    return om
  end

  it("places the waypoint on the map under the cursor while OpenMap draws it seamless", function()
    local t = start()
    local om = openMap(t)
    expect(t.ns.Integrations:GetState("openmap")).toBe("active")
    t.map():Show()
    t.shift(true)
    t.state.cursor = { 0.9, 0.9 } -- the map underneath: not where the cursor is on the seamless map
    local c = t.MapClick:GetCatcher()
    c:GetScript("OnMouseUp")(c, "RightButton")
    local w = t.ns.Services.Waypoints:GetActive()
    expect({ w.m, w.x, w.y, w.title }).toEqual({ 1436, 0.3, 0.4, "Map · Westfall 30.0, 40.0" })
    om.sea = true -- over the sea between zones: nothing
    om.cursor = { 0.5, 0.5 }
    c:GetScript("OnMouseUp")(c, "RightButton")
    expect(t.ns.Services.Waypoints:GetActive().x).toBe(0.3)
    om.stitched, om.sea = false, false -- OpenMap's flat view: the map underneath
    c:GetScript("OnMouseUp")(c, "RightButton")
    expect(t.ns.Services.Waypoints:GetActive().x).toBe(0.9)
    expect(t.ctl.errors).toEqual({})
  end)

  it("sets nothing on the seamless map with the integration off, an older API or a failing one", function()
    local t = start()
    openMap(t)
    t.map():Show()
    t.shift(true)
    local c = t.MapClick:GetCatcher()
    t.ns.Integrations:SetEnabled("openmap", false)
    c:GetScript("OnMouseUp")(c, "RightButton")
    expect(t.ns.Services.Waypoints:GetActive()).toBeNil()
    t.ns.Integrations:SetEnabled("openmap", true)
    t.env.OpenMapAPI.CursorPosition = function() error("broken") end
    c:GetScript("OnMouseUp")(c, "RightButton")
    expect(t.ns.Services.Waypoints:GetActive()).toBeNil()
    t.env.OpenMapAPI.version = 2 -- no CursorPosition before version 3
    expect(t.MapClick.OpenMapAPI()).toBeNil()
    t.env.OpenMapAPI = { IsStitched = function() error("broken") end } -- a failing API is not stitched
    expect(t.MapClick.StitchedByOther()).toBe(false)
    expect(t.ctl.errors).toEqual({})
  end)
end)
