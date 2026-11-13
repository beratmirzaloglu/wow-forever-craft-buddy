-- UI/Nav/NavPill.lua (P11-8, docs/14-FEATURE-NAVIGATION.md §Nav Pill): the visibility rule and
-- the text states, then the pill against stub frames: waypoint messages, distance, other
-- continent, no position, arrival, drag, lock, ✕, the menu, the tooltip, scale, the DirectionArrow
-- "hud" size and the Settings → Waypoint row.

local function vector(x, y)
  return { GetXY = function() return x, y end }
end

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

---------------------------------------------------------------------------
-- A fake client: Stormwind (1453, Eastern Kingdoms, continent 0) and Orgrimmar (1454, Kalimdor,
-- continent 1), both 1000 × 1000 yd; the player stands on 1453 at state.x, state.y.
---------------------------------------------------------------------------

local MAPS = {
  [1453] = { name = "Stormwind City", mapType = 3, parentMapID = 1415 },
  [1415] = { name = "Eastern Kingdoms", mapType = 2 },
  [1454] = { name = "Orgrimmar", mapType = 3, parentMapID = 1414 },
  [1414] = { name = "Kalimdor", mapType = 2 },
}
local CONTINENT = { [1453] = 0, [1454] = 1 }
local SOUND = { MAP_PING = 1, IG_QUEST_LIST_COMPLETE = 2 }
local WOO_PING = { m = 1453, x = 0.6388, y = 0.6909 } -- 39 yd north of the player
local FAR = { m = 1454, x = 0.5, y = 0.5 }

local function fakeTomTom()
  local tt = { points = {} }
  function tt:AddWaypoint(m, x, y, opts) local uid = { m, x, y } tt.points[uid] = opts or {} return uid end
  function tt:RemoveWaypoint(uid) tt.points[uid] = nil end
  function tt:IsValidWaypoint(uid) return tt.points[uid] ~= nil end
  return tt
end

-- opts: saved (CraftBuddyDB), tomtom (true: a fake TomTom), speed (yards a second: the client has GetUnitSpeed)
local function start(opts)
  opts = opts or {}
  local state = { x = 0.6, y = 0.69, instance = false, facing = 0, sounds = {}, maps = {}, speed = opts.speed, run = 7 }
  local tomtom = opts.tomtom and fakeTomTom() or nil
  local env, ctl = T.WoW.NewEnv({ globals = {
    UnitFactionGroup = function() return "Alliance" end,
    UnitClass = function() return "Localized", "WARRIOR" end,
    IsInInstance = function() return state.instance, state.instance and "party" or "none" end,
    GetPlayerFacing = function() return state.facing end,
    GetUnitSpeed = opts.speed and function() return state.speed, state.run, 7, 4.72 end or nil,
    UnitOnTaxi = function() return state.taxi == true end,
    UISpecialFrames = {},
    TomTom = tomtom,
    SOUNDKIT = SOUND,
    PlaySound = function(id) state.sounds[#state.sounds + 1] = id end,
    OpenWorldMap = function(m) state.maps[#state.maps + 1] = m end,
    MenuUtil = { CreateContextMenu = function(owner, generator) state.menu = { owner = owner, generator = generator } end },
    UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = vector(x, y) } end },
    C_Map = {
      GetBestMapForUnit = function() return 1453 end,
      GetPlayerMapPosition = function() return vector(state.x, state.y) end,
      GetWorldPosFromMapPos = function(mapID, p)
        local c = CONTINENT[mapID]
        if c then return c, vector(p.x * 1000, p.y * 1000) end
      end,
      GetMapInfo = function(mapID) return MAPS[mapID] end,
      CanSetUserWaypointOnMap = function() return true end,
      SetUserWaypoint = function(point) state.user = point end,
      HasUserWaypoint = function() return state.user ~= nil end,
      GetUserWaypoint = function() return state.user end,
      ClearUserWaypoint = function() state.user = nil end,
    },
  } })
  -- plain waypoints unless a test turns routes on: the fake maps' yards are not the travel data's
  local saved = opts.saved or {}
  saved.settings = saved.settings or {}
  if saved.settings.routes == nil then saved.settings.routes = { auto = false } end
  env.CraftBuddyDB = saved
  if tomtom then ctl.loadedAddons.TomTom = true end
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
  ctl.Advance(0)

  local t = { state = state, env = env, ctl = ctl, ns = ns, Pill = ns.UI.NavPill, Waypoints = ns.Services.Waypoints }
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  function t.move(x, y)
    state.x, state.y = x, y
    ns.Services.Position:Update()
  end
  function t.texts()
    local f = t.Pill:GetFrame()
    return { f.name:GetText(), f.detail:GetText() }
  end
  -- The right-click menu as "kind:text" lines, and its items.
  function t.menu()
    local f = t.Pill:GetFrame()
    fire(f, "OnMouseUp", "RightButton")
    local items, texts = {}, {}
    local root = {}
    local function add(kind)
      return function(_, text, fn)
        items[#items + 1] = { text = text, onClick = fn }
        texts[#texts + 1] = kind .. ":" .. tostring(text)
        return { AddInitializer = function() end }
      end
    end
    root.CreateTitle, root.CreateButton = add("title"), add("button")
    state.menu.generator(f, root)
    return texts, items
  end
  return t
end

---------------------------------------------------------------------------
-- Pure rules
---------------------------------------------------------------------------

describe("NavPill.Pure.Visible", function()
  local Pure = start().Pill.Pure

  it("shows every placed waypoint but TomTom's in auto", function()
    expect({ Pure.Visible("auto", "Blizzard"), Pure.Visible("auto", "CraftBuddy"), Pure.Visible("auto", "TomTom") })
      .toEqual({ true, true, false })
    expect({ Pure.Visible("bogus", "Blizzard"), Pure.Visible(nil, "TomTom") }).toEqual({ true, false })
  end)

  it("shows TomTom's too with always, nothing with off, never chat coordinates", function()
    expect({ Pure.Visible("always", "TomTom"), Pure.Visible("always", "Blizzard"), Pure.Visible("always", "CraftBuddy") })
      .toEqual({ true, true, true })
    expect({ Pure.Visible("off", "Blizzard"), Pure.Visible("off", "CraftBuddy"), Pure.Visible("off", "TomTom") })
      .toEqual({ false, false, false })
    expect({ Pure.Visible("always", "None"), Pure.Visible("auto", nil) }).toEqual({ false, false })
  end)
end)

describe("NavPill.Pure.TooltipLines on a route", function()
  it("says the step the pill shows in full, then the route", function()
    local Pure = start().Pill.Pure
    local route = { goal = { title = "Theramore" }, seconds = 600 }
    local lines = Pure.TooltipLines({}, {}, nil, false, route,
      { "2/3 · Boat: Theramore", "Wait for the boat to dock · every ~6 min · in ~45 s" })
    expect({ lines[1][1], lines[2][1], lines[3][1], lines[3].wrap }).toEqual({ "Theramore", "2/3 · Boat: Theramore",
      "Wait for the boat to dock · every ~6 min · in ~45 s", true })
  end)
end)

describe("NavPill.Pure.State and Lines", function()
  local t = start()
  local Pure = t.Pill.Pure
  local w = { title = "Woo Ping", m = 1453, x = 0.5, y = 0.5, c = 0, wx = 500, wy = 500 }
  local names = { zone = "Stormwind City", continent = "Eastern Kingdoms" }
  local function lines(state, target, n) return { Pure.Lines(state, target or w, n or names) } end

  it("tells distance and zone on the same continent", function()
    local state = Pure.State(w, { live = true, continentID = 0, wx = -700, wy = 500 })
    expect({ state.kind, state.distance, state.bearing }).toEqual({ "near", 1200, 0 })
    expect(lines(state)).toEqual({ "Woo Ping", "1.2k yd · Stormwind City" })
    expect(lines(state, w, {})).toEqual({ "Woo Ping", "1.2k yd" })
  end)

  it("names the other continent, and has no position without a live one", function()
    local far = Pure.State(w, { live = true, continentID = 1, wx = 0, wy = 0 })
    expect({ far.kind, lines(far)[2] }).toEqual({ "far", "Other continent · Eastern Kingdoms" })
    local lost = Pure.State(w, { live = false, continentID = 0, wx = 0, wy = 0 })
    expect({ lost.kind, lines(lost)[2], Pure.State(w, nil).kind }).toEqual({ "lost", "No position · last known position", "lost" })
  end)

  it("shows the zone for a waypoint without a world position, and the arrival", function()
    local place = Pure.State({ title = "Deep", m = 1453, x = 0.5, y = 0.5 }, { live = true, continentID = 0, wx = 0, wy = 0 })
    expect({ place.kind, lines(place)[2], lines(place, w, {})[2] }).toEqual({ "place", "Stormwind City", "50.0, 50.0" })
    expect(lines({ kind = "arrived" })).toEqual({ "You've arrived", "Woo Ping" })
  end)

  it("adds the arrival time at the player's speed", function()
    local here = { live = true, continentID = 0, wx = -700, wy = 500 }
    local state = Pure.State(w, here, 7)
    expect({ math.floor(state.seconds), lines(state)[2] }).toEqual({ 171, "1.2k yd · ~3 min · Stormwind City" })
    expect(lines(Pure.State(w, here, 40), w, {})[2]).toBe("1.2k yd · ~30 s")
    expect({ Pure.State(w, here, 0).seconds, Pure.State(w, here).seconds }).toEqual({ nil, nil })
    expect({ Pure.Eta(2), Pure.Eta(31), Pure.Eta(57), Pure.Eta(58), Pure.Eta(3600) })
      .toEqual({ "~5 s", "~30 s", "~55 s", "~1 min", "~60 min" })
  end)

  it("speaks Turkish", function()
    t.run("lang tr")
    expect(lines(Pure.State(w, { live = true, continentID = 0, wx = -700, wy = 500 }))[2]).toBe("1,2k yd · Stormwind City")
    expect(lines(Pure.State(w, { live = true, continentID = 0, wx = -700, wy = 500 }, 7))[2])
      .toBe("1,2k yd · ~3 dk · Stormwind City")
    expect(Pure.Eta(31)).toBe("~30 sn")
    expect(lines({ kind = "far" })[2]).toBe("Diğer kıta · Eastern Kingdoms")
    expect(lines({ kind = "lost" })[2]).toBe("Konum yok · son bilinen konum")
    expect(lines({ kind = "arrived" })[1]).toBe("Vardın")
    t.run("lang en")
  end)
end)

---------------------------------------------------------------------------
-- The pill
---------------------------------------------------------------------------

describe("Nav Pill", function()
  it("stays unbuilt and quiet without a waypoint", function()
    local t = start()
    expect({ t.Pill:GetFrame(), t.Pill:IsShown(), (t.Pill:IsLive()) }).toEqual({ nil, false, false })
    expect(t.ns.Services.Position:GetUsers()).toEqual({})
    expect(t.ns.UI.DirectionArrow.IsRunning()).toBe(false)
  end)

  it("shows the waypoint with a 24 px arrow, its distance and zone, and follows the player", function()
    local t = start()
    expect(t.Waypoints:Set(WOO_PING, "Woo Ping")).toBe("Blizzard")
    local f = t.Pill:GetFrame()
    expect({ t.Pill:IsShown(), f, f:GetParent(), f:GetWidth(), f:GetHeight() })
      .toEqual({ true, t.env.CraftBuddyNavPill, t.env.UIParent, 260, 36 })
    expect(t.texts()).toEqual({ "Woo Ping", "39 yd · Stormwind City" })
    expect({ f.arrow:GetWidth(), f.arrow:GetBearing() ~= nil, f.check:IsShown() }).toEqual({ 24, true, false })
    expect({ t.Pill:IsLive() }).toEqual({ true, true })
    expect(t.ns.Services.Position:GetUsers()).toEqual({ "UI.NavPill", "UI.RouteTrail", "Waypoints" })
    t.move(0.62, 0.69)
    expect(t.texts()[2]).toBe("19 yd · Stormwind City")
  end)

  it("tells the arrival time at the player's speed once switched on, the run speed standing still, none on a flight", function()
    local t = start({ speed = 14 })
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    local f = t.Pill:GetFrame()
    expect(t.texts()[2]).toBe("39 yd · Stormwind City") -- off by default
    t.ns.DB:Set("settings.navEta", true)
    expect(t.texts()[2]).toBe("39 yd · ~5 s · Stormwind City")
    t.state.speed = 0
    t.move(0.5, 0.69) -- 139 yd at the run speed (7)
    expect(t.texts()[2]).toBe("139 yd · ~20 s · Stormwind City")
    local tip = f.craftbuddyTooltip(f)
    expect(tip[4][1]).toBe("Arrival at this speed: ~20 s")
    t.state.taxi = true
    t.move(0.6, 0.69)
    expect(t.texts()[2]).toBe("39 yd · Stormwind City")
  end)

  it("hides the arrow for another continent and without a position", function()
    local t = start()
    t.Waypoints:Set(FAR, "Thrall")
    local f = t.Pill:GetFrame()
    expect({ t.texts()[2], f.arrow:GetBearing() }).toEqual({ "Other continent · Kalimdor", nil })
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    t.state.instance = true
    t.move(0.6, 0.69)
    expect({ t.texts()[2], f.arrow:GetBearing() }).toEqual({ "No position · last known position", nil })
    expect(#t.ctl.errors).toBe(0)
  end)

  it("goes away with the waypoint and stops listening", function()
    local t = start()
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    t.Waypoints:Clear()
    expect({ t.Pill:IsShown(), (t.Pill:IsLive()) }).toEqual({ false, false })
    expect(t.ns.Services.Position:GetUsers()).toEqual({})
  end)

  it("follows settings.navPill and the provider, and hides in safe mode", function()
    local t = start({ tomtom = true })
    expect(t.Waypoints:Set(WOO_PING, "Woo Ping")).toBe("TomTom")
    expect(t.Pill:IsShown()).toBe(false) -- auto: TomTom has its own arrow
    t.ns.DB:Set("settings.navPill", "always")
    expect(t.Pill:IsShown()).toBe(true)
    t.ns.DB:Set("settings.navPill", "off")
    expect({ t.Pill:IsShown(), (t.Pill:IsLive()) }).toEqual({ false, false })
    t.ns.DB:Set("settings.navPill", "auto")
    t.ns.DB:Set("settings.waypointProvider", "craftbuddy")
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    expect(t.Pill:IsShown()).toBe(true)
    t.ns.Integrations:SetSafeMode(true)
    expect(t.Pill:IsShown()).toBe(false)
    t.ns.Integrations:SetSafeMode(false)
    expect(t.Pill:IsShown()).toBe(true)
  end)

  it("says you've arrived with a check and a sound, then goes", function()
    local t = start()
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    t.move(0.6385, 0.69) -- 1 yd
    local f = t.Pill:GetFrame()
    expect({ t.Pill:IsArriving(), t.Pill:IsShown(), f.check:IsShown(), f.arrow:IsShown() }).toEqual({ true, true, true, false })
    expect(t.texts()).toEqual({ "You've arrived", "Woo Ping" })
    expect(t.state.sounds).toEqual({ SOUND.MAP_PING, SOUND.IG_QUEST_LIST_COMPLETE })
    expect({ t.Pill:IsLive() }).toEqual({ true, false }) -- no position updates while it says so
    expect(t.ns.Services.Position:GetUsers()).toEqual({})
    t.ctl.Advance(1.4)
    expect(t.Pill:IsShown()).toBe(true)
    t.ctl.Advance(0.1)
    expect({ t.Pill:IsShown(), t.Pill:IsArriving(), (t.Pill:IsLive()) }).toEqual({ false, false, false })
  end)

  it("gives way to a new waypoint, stays silent with sounds off and skips TomTom's arrival", function()
    local t = start({ saved = { settings = { sounds = false } } })
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    t.move(0.6385, 0.69)
    expect(t.state.sounds).toEqual({})
    t.Waypoints:Set(FAR, "Thrall")
    expect({ t.Pill:IsArriving(), t.texts()[1] }).toEqual({ false, "Thrall" })
    t.ctl.Advance(2)
    expect(t.Pill:IsShown()).toBe(true) -- the old arrival's timer does nothing

    local tt = start({ tomtom = true })
    tt.Waypoints:Set(WOO_PING, "Woo Ping")
    tt.move(0.6385, 0.69)
    expect({ tt.Pill:IsShown(), tt.Pill:IsArriving() }).toEqual({ false, false })
  end)

  it("starts at the top centre, is dragged and keeps its place", function()
    local t = start()
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    local f = t.Pill:GetFrame()
    expect({ f:GetPoint(1) }).toEqual({ "TOP", t.env.UIParent, "TOP", 0, -80 })
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", t.env.UIParent, "BOTTOMLEFT", 100.4, 700.6) -- where StartMoving left it
    fire(f, "OnDragStart")
    fire(f, "OnDragStop")
    local db = t.env.CraftBuddyDB.navPill
    expect({ db.point, db.relPoint, db.x, db.y }).toEqual({ "TOPLEFT", "BOTTOMLEFT", 100, 701 })

    local again = start({ saved = { navPill = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 100, y = 701 } } })
    again.Waypoints:Set(WOO_PING, "Woo Ping")
    expect({ again.Pill:GetFrame():GetPoint(1) }).toEqual({ "TOPLEFT", again.env.UIParent, "BOTTOMLEFT", 100, 701 })
  end)

  it("offers remove, show on map and lock on right-click", function()
    local t = start()
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    local f = t.Pill:GetFrame()
    local texts, items = t.menu()
    expect(texts).toEqual({ "title:Woo Ping", "button:Remove waypoint", "button:Show on map", "button:Lock" })
    items[3].onClick()
    expect(t.state.maps).toEqual({ 1453 })
    items[4].onClick()
    expect(t.env.CraftBuddyDB.navPill.locked).toBe(true)
    fire(f, "OnDragStart")
    expect(f.moving).toBeNil() -- locked: no dragging
    texts, items = t.menu()
    expect(texts[4]).toBe("button:Unlock")
    items[2].onClick()
    expect({ t.Waypoints:GetActive(), t.Pill:IsShown() }).toEqual({ nil, false })
  end)

  it("removes the waypoint with ✕", function()
    local t = start()
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    local f = t.Pill:GetFrame()
    fire(f.close, "OnClick", "LeftButton")
    expect({ t.Waypoints:GetActive(), t.Pill:IsShown() }).toEqual({ nil, false })
  end)

  it("shows the details on hover, in both languages", function()
    local t = start()
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    local f = t.Pill:GetFrame()
    local function hover()
      local out = {}
      for i, line in ipairs(f.craftbuddyTooltip(f)) do out[i] = line[1] end
      return out
    end
    expect(hover()).toEqual({ "Woo Ping", "Stormwind City · 63.9, 69.1", "39 yd · north (straight line)", "Drag: move · Right-click: more" })
    t.run("lang tr")
    expect(hover()[4]).toBe("Sürükle: taşı · Sağ tık: diğer")
    expect(t.texts()).toEqual({ "Woo Ping", "39 yd · Stormwind City" })
    t.Waypoints:Set(FAR, "Thrall")
    expect(t.texts()[2]).toBe("Diğer kıta · Kalimdor")
  end)

  it("takes the interface scale", function()
    local t = start({ saved = { settings = { uiScale = 1.2 } } })
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    expect(t.Pill:GetFrame():GetScale()).toBe(1.2)
    t.ns.DB:Set("settings.uiScale", 0.9)
    expect(t.Pill:GetFrame():GetScale()).toBe(0.9)
  end)
end)

describe("DirectionArrow hud size", function()
  it("is 24 px", function()
    local t = start()
    local UI = t.ns.UI
    expect({
      UI.DirectionArrow:Create(t.env.UIParent, { size = "hud" }):GetWidth(),
      UI.DirectionArrow:Create(t.env.UIParent, { size = "large" }):GetWidth(),
      UI.DirectionArrow:Create(t.env.UIParent):GetWidth(),
    }).toEqual({ 24, 16, 12 })
  end)
end)

describe("Navigation → Waypoint arrow", function()
  it("is a segmented row that switches the pill at once", function()
    local t = start()
    t.Waypoints:Set(WOO_PING, "Woo Ping")
    t.ns.UI.MainFrame:Open("Navigation")
    local row = t.ns.Modules.Navigation:GetFrame():FindRow("pill", "SETTING_NAV_PILL")
    local seg = row.control
    local labels = {}
    for i, s in ipairs(seg.segments) do labels[i] = s.label:GetText() end
    expect({ row.label:GetText(), labels, seg.segments[1].active })
      .toEqual({ "Waypoint arrow", { "Without TomTom", "Always", "Off" }, true })
    fire(seg.segments[3], "OnClick")
    expect({ t.ns.DB:Get("settings.navPill"), t.Pill:IsShown() }).toEqual({ "off", false })
    fire(seg.segments[2], "OnClick")
    expect({ t.ns.DB:Get("settings.navPill"), t.Pill:IsShown() }).toEqual({ "always", true })
  end)
end)
