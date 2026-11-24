local CORE = { "Core/Init.lua", "Core/Util.lua", "Core/Events.lua", "Core/Bus.lua", "Core/DB.lua" }

local function setup(saved, charSaved)
  local env, ctl = T.WoW.NewEnv()
  env.CraftBuddyDB, env.CraftBuddyCharDB = saved, charSaved
  local ns = T.WoW.Load(env, CORE)
  return ns, env, ctl
end

describe("DB", function()
  it("creates defaults on a fresh install", function()
    local ns, env = setup(nil, nil)
    ns.DB:Init()
    expect(env.CraftBuddyDB.schema).toBe(ns.DB.SCHEMA)
    expect(env.CraftBuddyDB.settings.language).toBeNil()
    expect(env.CraftBuddyDB.settings.gameTerms).toBe("translated")
    expect(env.CraftBuddyDB.settings.pins.minimap).toBe(true)
    expect(env.CraftBuddyDB.hints.languagePrompt).toBe(0)
    expect(env.CraftBuddyCharDB.schema).toBe(ns.DB.CHAR_SCHEMA)
    expect(env.CraftBuddyCharDB.routes.known).toEqual({})
    expect(ns.DB:IsReady()).toBe(true)
  end)

  it("keeps existing values and fills in missing ones", function()
    local saved = { schema = 2, settings = { language = "trTR", gameTerms = "original", pins = { minimap = false } } }
    local ns, env = setup(saved, { schema = 2, routes = { known = { [2] = true } } })
    ns.DB:Init()
    expect(env.CraftBuddyDB).toBe(saved)
    expect(saved.settings.language).toBe("trTR")
    expect(saved.settings.gameTerms).toBe("original")
    expect(saved.settings.pins.minimap).toBe(false)
    expect(saved.settings.sounds).toBe(true)
    expect(env.CraftBuddyCharDB.routes.known[2]).toBe(true)
  end)

  it("replaces a corrupt saved value", function()
    local ns, env = setup("garbage", 42)
    ns.DB:Init()
    expect(type(env.CraftBuddyDB.settings)).toBe("table")
    expect(type(env.CraftBuddyCharDB.routes)).toBe("table")
  end)

  it("runs each migration exactly once", function()
    local ns0 = setup(nil, nil)
    local next = ns0.DB.SCHEMA + 1
    local saved = { schema = next - 1, settings = { oldName = true } }
    local ns, env = setup(saved, nil)
    local runs = 0
    ns.DB.SCHEMA = next
    ns.DB.migrations[next] = function(db)
      runs = runs + 1
      db.settings.newName = db.settings.oldName
      db.settings.oldName = nil
    end
    ns.DB:Init()
    expect(runs).toBe(1)
    expect(env.CraftBuddyDB.schema).toBe(next)
    expect(env.CraftBuddyDB.settings.newName).toBe(true)
    ns.DB:Init() -- next session: same table, already migrated
    expect(runs).toBe(1)
  end)

  it("does not migrate a fresh install", function()
    local ns = setup(nil, nil)
    local runs = 0
    local next = ns.DB.SCHEMA + 1
    ns.DB.SCHEMA = next
    ns.DB.migrations[next] = function() runs = runs + 1 end
    ns.DB:Init()
    expect(runs).toBe(0)
  end)

  it("broadcasts setting changes once, and only real changes", function()
    local ns = setup(nil, nil)
    ns.DB:Init()
    local seen = {}
    ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path, value) seen[#seen + 1] = path .. "=" .. tostring(value) end)
    ns.DB:Set("settings.pins.minimap", false)
    ns.DB:Set("settings.pins.minimap", false)
    expect(seen).toEqual({ "settings.pins.minimap=false" })
    expect(ns.DB:Get("settings.pins.minimap")).toBe(false)
  end)

  it("gives modules persistent slices with defaults", function()
    local saved = { schema = 2, modules = { Conveniences = { summary = false } } }
    local ns, env = setup(saved, nil)
    ns.DB:Init()
    local slice = ns.DB:Slice("global", "Conveniences", { enabled = true, summary = true })
    expect(slice.summary).toBe(false)
    expect(slice.enabled).toBe(true)
    expect(env.CraftBuddyDB.modules.Conveniences).toBe(slice)
    local charSlice = ns.DB:Slice("char", "Conveniences", { seen = {} })
    expect(env.CraftBuddyCharDB.modules.Conveniences).toBe(charSlice)
  end)

  it("resets to defaults in place, keeping table identities", function()
    local saved = { schema = 2, settings = { language = "trTR" } }
    local ns, env = setup(saved, nil)
    ns.DB:Init()
    local slice = ns.DB:Slice("global", "Quests", { enabled = true })
    slice.enabled = false
    local charRoot = env.CraftBuddyCharDB
    charRoot.routes.known[5] = true
    ns.DB:Reset()
    expect(env.CraftBuddyDB).toBe(saved)
    expect(saved.settings.language).toBeNil()
    expect(slice.enabled).toBe(true)
    expect(saved.modules.Quests).toBe(slice)
    expect(env.CraftBuddyCharDB).toBe(charRoot)
    expect(charRoot.routes.known).toEqual({})
  end)

  it("drops the saved data of the features 3.0 took out (schema 2, ADR-060)", function()
    local saved = {
      schema = 1,
      settings = { language = "trTR", collector = true, mapLayers = { flights = true }, mapIcons = { scale = 1.2 },
        pins = { minimap = false, worldMap = true, edgeArrows = true, perTrackable = 2, allCandidates = true },
        integrations = { tomtom = false, trackingmenu = true, worldmapmenu = true, openmap = false } },
      window = { page = "WeaponTrainers", w = 800 },
      modules = { WeaponTrainers = { showKnown = true }, Services = {}, Dungeons = {}, Map = { seamless = true },
        Auction = {}, Training = {}, Quests = { enabled = false } },
      auction = { realms = {} }, learned = { npcs = { [1] = {} } },
      hints = { trackingMenu = true, routes = true },
    }
    local char = { schema = 1, tracking = { ["services.repair"] = true },
      modules = { Map = { view = {} }, Training = {}, Professions = { session = {} } } }
    local ns, env = setup(saved, char)
    ns.DB:Init()
    expect({ saved.schema, char.schema }).toEqual({ ns.DB.SCHEMA, ns.DB.CHAR_SCHEMA })
    expect({ saved.auction, saved.learned, saved.settings.collector, saved.settings.mapLayers, saved.settings.mapIcons })
      .toEqual({})
    expect(saved.settings.pins).toEqual({ minimap = false })
    expect(saved.settings.integrations).toEqual({ tomtom = false, libdbicon = true, databroker = true, compartment = true })
    expect({ saved.window.page, saved.window.w, saved.settings.language }).toEqual({ nil, 800, "trTR" })
    local modules = {}
    for name in pairs(saved.modules) do modules[#modules + 1] = name end
    expect(modules).toEqual({ "Quests" })
    expect({ saved.hints.welcome, saved.hints.trackingMenu, saved.hints.routes }).toEqual({ true, nil, true })
    expect(char.tracking).toBeNil()
    local charModules = {}
    for name in pairs(char.modules) do charModules[#charModules + 1] = name end
    expect(charModules).toEqual({ "Professions" })
    expect(env.CraftBuddyDB).toBe(saved)
  end)

  it("drops the mailbox's Take all settings, the account's and a character's own (schema 3, ADR-062)", function()
    local saved = { schema = 2, modules = { Conveniences = { repair = { enabled = true },
      mail = { button = true, auto = true, what = "money" } } } }
    local char = { schema = 2, modules = { Conveniences = { own = true,
      settings = { loot = { enabled = true }, mail = { auto = true } } } } }
    local ns = setup(saved, char)
    ns.DB:Init()
    expect({ saved.schema, char.schema }).toEqual({ ns.DB.SCHEMA, ns.DB.CHAR_SCHEMA })
    -- the character's own settings became its own profile (ADR-093): the account's wait in Default
    local default = saved.profiles.Default.modules.Conveniences
    expect({ default.mail, default.repair, saved.profile }).toEqual({ nil, { enabled = true }, ns.DB.CharKey() })
    expect({ saved.modules.Conveniences.mail, saved.modules.Conveniences.loot }).toEqual({ nil, { enabled = true } })
    expect({ char.modules.Conveniences.own, char.modules.Conveniences.settings }).toEqual({ nil, nil })
  end)

  it("drops the toasts' place and time and the cooldown and rank cap toasts (schema 4, ADR-078)", function()
    local saved = { schema = 3, settings = { toast = { duration = 12 }, toastPlace = { x = 1 }, uiScale = 1.1 },
      modules = { Professions = { cooldowns = { enabled = true }, rankCap = { enabled = true, told = {} },
        guide = { enabled = true } } } }
    local ns = setup(saved, nil)
    ns.DB:Init()
    expect({ saved.schema, saved.settings.toast, saved.settings.toastPlace, saved.settings.uiScale }).toEqual({ ns.DB.SCHEMA, nil, nil, 1.1 })
    expect({ saved.modules.Professions.cooldowns, saved.modules.Professions.rankCap, saved.modules.Professions.guide.enabled })
      .toEqual({ nil, nil, true })
  end)

  it("drops the Layers module and keeps an Info Bar set up before as it was (schema 5, ADR-092)", function()
    local saved = { schema = 4, window = { page = "Layers" }, modules = { Layers = { share = { enabled = true } },
      InfoBar = { elements = { shown = { coords = true, layer = true } } } } }
    local char = { schema = 3, modules = { Layers = { seen = {} } } }
    local ns = setup(saved, char)
    ns.DB:Init()
    local bar = saved.modules.InfoBar.elements
    expect({ saved.schema, char.schema, saved.modules.Layers, char.modules.Layers, saved.window.page })
      .toEqual({ ns.DB.SCHEMA, 4, nil, nil, nil })
    expect({ bar.shown, bar.order[1], bar.order[4] }).toEqual({ { coords = true, clock = false, bags = false }, "coords", "bags" })
  end)

  it("moves the glows' settings from Professions to Conveniences, in every profile (schema 6)", function()
    local glows = { enabled = true, ore = false, herb = "auto", quest = true, chest = false, key = "F" }
    local raid = { enabled = false }
    local saved = { schema = 5, modules = { Professions = { glows = glows, guide = { enabled = true } } },
      profiles = { Raid = { modules = { Professions = { glows = raid }, Conveniences = { repair = { enabled = true } } } },
        Empty = {} } }
    local ns = setup(saved, nil)
    ns.DB:Init()
    expect({ saved.schema, saved.modules.Professions.glows, saved.modules.Conveniences.glows, saved.modules.Professions.guide.enabled })
      .toEqual({ 6, nil, glows, true })
    local other = saved.profiles.Raid.modules
    expect({ other.Professions.glows, other.Conveniences.glows, other.Conveniences.repair.enabled }).toEqual({ nil, raid, true })
  end)
end)
