-- SavedVariables: defaults, schema migrations, per-module slices, reset.
-- CraftBuddyDB (account) and CraftBuddyCharDB (character) exist only from ADDON_LOADED on; DB:Init()
-- runs there (Core/Bootstrap.lua). Layout: docs/02-ARCHITECTURE.md "SavedVariables".
--
--   ns.DB:Get("settings.pins.minimap")
--   ns.DB:Set("settings.pins.minimap", false)    -> CRAFTBUDDY_SETTINGS_CHANGED("settings.pins.minimap", false)
--   ns.DB:Slice("global", "Conveniences", defaults) -> CraftBuddyDB.modules.Conveniences
local ADDON_NAME, ns = ...

local Util = ns.Util

local DB = {}
ns.DB = DB

DB.SCHEMA = 5
DB.CHAR_SCHEMA = 4

-- migrations[n](db) upgrades a schema n-1 table to schema n. Never edit a shipped migration.
DB.migrations = {}
DB.charMigrations = {}

-- Modules 3.0 took out (ADR-060): the weapon trainers, the service finder, the dungeon journal, the seamless
-- map, the auction house and the training list. Their saved data goes with them.
DB.REMOVED_MODULES = { "WeaponTrainers", "Services", "Dungeons", "Map", "Auction", "Training" }

local function dropRemovedModules(root)
  if type(root.modules) ~= "table" then return end
  for _, name in ipairs(DB.REMOVED_MODULES) do root.modules[name] = nil end
end

-- 3.0 (ADR-060): the account data of the removed features (the price book, the learned NPCs, the map
-- layers and pin styles, the tracking menu's and the map's integrations).
DB.migrations[2] = function(db)
  dropRemovedModules(db)
  db.auction, db.learned = nil, nil
  local s = type(db.settings) == "table" and db.settings or nil
  if s then
    s.mapLayers, s.mapIcons, s.collector = nil, nil, nil
    if type(s.pins) == "table" then s.pins = { minimap = s.pins.minimap } end
    if type(s.integrations) == "table" then
      s.integrations.trackingmenu, s.integrations.worldmapmenu, s.integrations.openmap = nil, nil, nil
    end
  end
  if type(db.hints) == "table" then -- the tracking menu hint became the "how to open CraftBuddy" one
    db.hints.welcome, db.hints.trackingMenu = db.hints.trackingMenu, nil
  end
  if type(db.window) == "table" then
    for _, name in ipairs(DB.REMOVED_MODULES) do
      if db.window.page == name then db.window.page = nil end
    end
  end
end

-- 3.0 (ADR-060): the character's tracked services and the removed modules' character data.
DB.charMigrations[2] = function(db)
  dropRemovedModules(db)
  db.tracking = nil
end

-- After 3.0.0 (ADR-062): the mailbox's "Take all" went; its settings go with it.
DB.migrations[3] = function(db)
  local conv = type(db.modules) == "table" and db.modules.Conveniences
  if type(conv) == "table" then conv.mail = nil end
end

-- 0.2.2 (ADR-078): the Reminders page and its toasts went: the toast's place and time, and the cooldown and rank cap
-- toasts' switches.
DB.migrations[4] = function(db)
  local s = type(db.settings) == "table" and db.settings or nil
  if s then s.toast, s.toastPlace = nil, nil end
  local prof = type(db.modules) == "table" and db.modules.Professions
  if type(prof) == "table" then prof.cooldowns, prof.rankCap = nil, nil end
end

-- After 3.0.0 (ADR-062): the same in a character's own copy of the Conveniences settings.
DB.charMigrations[3] = function(db)
  local conv = type(db.modules) == "table" and db.modules.Conveniences
  if type(conv) == "table" and type(conv.settings) == "table" then conv.settings.mail = nil end
end

-- 1.1.0 (ADR-092): the Layers module went; its saved data, its Info Bar element and a window left on its page go too.
DB.migrations[5] = function(db)
  if type(db.modules) == "table" then
    db.modules.Layers = nil
    local bar = type(db.modules.InfoBar) == "table" and db.modules.InfoBar.elements
    if type(bar) == "table" then
      if type(bar.shown) == "table" then
        bar.shown.layer = nil
        -- the new defaults show the clock and bag space (ADR-092): a bar set up before keeps what it showed
        if bar.shown.clock == nil then bar.shown.clock = false end
        if bar.shown.bags == nil then bar.shown.bags = false end
      end
      if type(bar.order) == "table" then
        for i = #bar.order, 1, -1 do if bar.order[i] == "layer" then table.remove(bar.order, i) end end
      else -- and its order: the one before
        bar.order = { "coords", "money", "durability", "bags", "latency", "fps", "clock", "xp", "supply", "hearth",
          "profession", "cooldown" }
      end
    end
  end
  if type(db.window) == "table" and db.window.page == "Layers" then db.window.page = nil end
end

DB.charMigrations[4] = function(db)
  if type(db.modules) == "table" then db.modules.Layers = nil end
end

DB.defaults = {
  settings = {
    language = nil, -- nil until the user picks one (docs/11-LOCALIZATION.md §2)
    gameTerms = "translated", -- "translated" | "original" (only meaningful in trTR)
    uiScale = 1.0,
    theme = "modern", -- "modern" | "classic" (the game's own look, ADR-081); asked on the first login, where a first
    -- install starts on Classic (UI/Shell/WelcomeDialog.lua, ADR-092)
    reduceMotion = false,
    hideInCombat = true, -- the main window hides when combat starts and returns after it
    gamepad = false, -- controller navigation in the main window (UI/Shell/GamepadNav.lua, P22-7)
    waypointProvider = "auto", -- "auto" | "tomtom" | "blizzard" | "craftbuddy" | "none"
    navPill = "auto", -- "auto" (unless TomTom has the waypoint) | "always" | "off"
    navEta = true, -- the Nav Pill's arrival time at the player's speed (docs/14 §Varış süresi)
    -- step-by-step routes (docs/22-FEATURE-ROUTES.md): flights "known" | "all" (of the faction)
    -- flightTimes: the flight times window beside the flight map (22 §Uçuş süreleri, off by default: ADR-044)
    routes = { auto = true, flights = "known", mapClick = true, chat = false, flightTimes = true, trail = true, learnFlights = true },
    minimapButton = { hide = false, minimapPos = 215 }, -- minimapPos: degrees, LibDBIcon's format
    layoutGrid = false, -- the layout mode's grid (P23-15): a drop snaps to 32 px from the screen's centre
    pins = { minimap = true }, -- the CraftBuddy waypoint's pin on the minimap (UI/Pins/MinimapPins.lua)
    sounds = true,
    showSupport = true, -- the Support page in the sidebar (ADR-035); /craftbuddy support opens it either way
    debug = false,
    integrations = { tomtom = true, libdbicon = true, databroker = true, compartment = true },
    buttonBin = { enabled = true, pos = 250 }, -- UI/Integrations/ButtonBin.lua (ADR-076)
  },
  window = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0, w = 720, h = 520 },
  -- Nav Pill: top centre, under the zone widgets and above the error messages; locked: no dragging
  navPill = { point = "TOP", relPoint = "TOP", x = 0, y = -80, locked = false },
  modules = {},
  hints = { languagePrompt = 0, welcome = false, conveniences = false, routes = false },
  safeMode = false, -- /craftbuddy safe; persists until turned off (ADR-013)
  characters = {}, -- Services/Characters: every character's professions, recipes and cooldowns
  vendorPrices = {}, -- Services/Prices: [itemID] = { price, seen } read at open vendors (unlimited stock only)
  nodes = {}, -- Modules/Professions/Nodes: [uiMapID] = { { x, y, kind, seen, last } } (node memory, off by default)
  queue = {}, -- Modules/Professions/Queue: { { spell, count, line, name } } crafts waiting, account-wide
}

DB.charDefaults = {
  lastPosition = nil,
  routes = { known = {} }, -- TaxiNodes ID -> true: flight points this character knows (Services/Routes)
  modules = {},
}

-- Registered module slices: slices[scope][name] = { tbl = <table>, defaults = <table> }
local slices = { global = {}, char = {} }

local function migrate(db, list, target)
  local from = tonumber(db.schema) or 0
  for version = from + 1, target do
    local fn = list[version]
    if fn then fn(db) end
    db.schema = version
  end
end

-- Returns a usable root table: the saved one, or a fresh one stamped with the current schema.
local function prepare(saved, schema, migrations)
  if type(saved) ~= "table" then
    return { schema = schema }
  end
  migrate(saved, migrations, schema)
  return saved
end

function DB:Init()
  CraftBuddyDB = prepare(CraftBuddyDB, self.SCHEMA, self.migrations)
  CraftBuddyCharDB = prepare(CraftBuddyCharDB, self.CHAR_SCHEMA, self.charMigrations)
  self.global = CraftBuddyDB
  self.char = CraftBuddyCharDB
  Util.CopyDefaults(self.global, self.defaults)
  Util.CopyDefaults(self.char, self.charDefaults)
  for name, slice in pairs(slices.global) do self.global.modules[name] = slice.tbl end
  for name, slice in pairs(slices.char) do self.char.modules[name] = slice.tbl end
  self.ready = true
end

function DB:IsReady()
  return self.ready == true
end

---------------------------------------------------------------------------
-- Access (account scope paths are relative to CraftBuddyDB)
---------------------------------------------------------------------------

function DB:Get(path)
  return Util.GetPath(self.global, path)
end

function DB:Set(path, value)
  local old = Util.GetPath(self.global, path)
  if old == value and type(value) ~= "table" then return end
  Util.SetPath(self.global, path, value)
  ns.Bus:Send("CRAFTBUDDY_SETTINGS_CHANGED", path, value)
end

function DB:GetChar(path)
  return Util.GetPath(self.char, path)
end

function DB:SetChar(path, value)
  Util.SetPath(self.char, path, value)
end

-- A module's own table under CraftBuddyDB.modules (scope "global") or CraftBuddyCharDB.modules ("char"),
-- merged with its defaults. The same table is returned for the whole session, even after Reset.
function DB:Slice(scope, name, defaults)
  local registry = slices[scope]
  assert(registry, "DB:Slice scope must be 'global' or 'char'")
  local root = (scope == "global") and self.global or self.char
  local entry = registry[name]
  if not entry then
    entry = { tbl = root.modules[name] or {}, defaults = defaults or {} }
    registry[name] = entry
  end
  Util.CopyDefaults(entry.tbl, entry.defaults)
  root.modules[name] = entry.tbl
  return entry.tbl
end

---------------------------------------------------------------------------
-- Reset: wipes tables in place so every reference held elsewhere stays valid.
---------------------------------------------------------------------------

local function resetRoot(root, defaults, schema, registry)
  Util.Wipe(root)
  Util.CopyDefaults(root, defaults)
  root.schema = schema
  for name, slice in pairs(registry) do
    Util.Wipe(slice.tbl)
    Util.CopyDefaults(slice.tbl, slice.defaults)
    root.modules[name] = slice.tbl
  end
end

-- scope: "all" (default) | "global" | "char"
function DB:Reset(scope)
  scope = scope or "all"
  if scope == "all" or scope == "global" then
    resetRoot(self.global, self.defaults, self.SCHEMA, slices.global)
  end
  if scope == "all" or scope == "char" then
    resetRoot(self.char, self.charDefaults, self.CHAR_SCHEMA, slices.char)
  end
  ns.Bus:Send("CRAFTBUDDY_SETTINGS_CHANGED", "*", nil)
end
