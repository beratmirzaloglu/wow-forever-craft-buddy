-- ModuleManager lifecycle. Modules are registered after every TOC file is loaded but before the
-- startup events fire, exactly like real module files (they load before Core\Bootstrap.lua).

local function start(register, saved)
  local env, ctl = T.WoW.NewEnv()
  env.CraftBuddyDB = saved
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  if register then register(ns) end
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  return ns, ctl, env
end

-- Names of the test's own modules (CraftBuddy's shipped modules are registered too).
local function own(modules)
  local names = {}
  for _, m in ipairs(modules) do
    local shipped = false
    for _, s in ipairs(T.WoW.SHIPPED_MODULES) do
      if m.name == s then shipped = true end
    end
    if not shipped then names[#names + 1] = m.name end
  end
  return names
end

local function testModule(ns, name, def, log)
  local M = ns.ModuleManager:Register(name, def or {})
  function M:OnInitialize() log[#log + 1] = name .. ":init" end
  function M:OnEnable()
    log[#log + 1] = name .. ":enable"
    self:On("PLAYER_MONEY", function() log[#log + 1] = name .. ":money" end)
    self:Listen("CRAFTBUDDY_DATA_UPDATED", function() log[#log + 1] = name .. ":data" end)
  end
  function M:OnDisable() log[#log + 1] = name .. ":disable" end
  return M
end

describe("ModuleManager", function()
  it("runs init and enable, with db slices ready", function()
    local log, M = {}
    local ns, _, env = start(function(ns) M = testModule(ns, "Empty", { defaults = { showKnown = false } }, log) end)
    expect(log).toEqual({ "Empty:init", "Empty:enable" })
    expect(M:IsEnabled()).toBe(true)
    expect(M.db.enabled).toBe(true)
    expect(M.db.showKnown).toBe(false)
    expect(env.CraftBuddyDB.modules.Empty).toBe(M.db)
    expect(env.CraftBuddyCharDB.modules.Empty).toBe(M.charDb)
  end)

  it("can be switched off and on; while off it receives nothing", function()
    local log = {}
    local ns, ctl = start(function(ns) testModule(ns, "Empty", nil, log) end)
    ctl.Fire("PLAYER_MONEY")
    ns.ModuleManager:SetEnabled("Empty", false)
    ctl.Fire("PLAYER_MONEY")
    ns.Bus:Send("CRAFTBUDDY_DATA_UPDATED")
    expect(log).toEqual({ "Empty:init", "Empty:enable", "Empty:money", "Empty:disable" })
    expect(ns.DB:Get("modules.Empty.enabled")).toBe(false)

    ns.ModuleManager:SetEnabled("Empty", true)
    ctl.Fire("PLAYER_MONEY")
    expect(log[#log - 1]).toBe("Empty:enable")
    expect(log[#log]).toBe("Empty:money")
  end)

  it("broadcasts the switch so the sidebar and menus can follow", function()
    local ns = start(function(ns) testModule(ns, "Empty", nil, {}) end)
    local seen
    ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path, value) seen = path .. "=" .. tostring(value) end)
    ns.ModuleManager:SetEnabled("Empty", false)
    expect(seen).toBe("modules.Empty.enabled=false")
  end)

  it("keeps a module the user switched off disabled at login", function()
    local log = {}
    start(function(ns) testModule(ns, "Off", nil, log) end, { modules = { Off = { enabled = false } } })
    expect(log).toEqual({ "Off:init" })
  end)

  it("rolls back a module whose OnEnable fails, without stopping the others", function()
    local log = {}
    local ns, ctl = start(function(ns)
      local Broken = ns.ModuleManager:Register("Broken", { order = 1 })
      function Broken:OnEnable()
        self:On("PLAYER_MONEY", function() log[#log + 1] = "broken:money" end)
        error("half-way")
      end
      testModule(ns, "Fine", { order = 2 }, log)
    end)
    ctl.Fire("PLAYER_MONEY")
    expect(ns.ModuleManager:Get("Broken"):IsEnabled()).toBe(false)
    expect(log).toEqual({ "Fine:init", "Fine:enable", "Fine:money" })
    expect(#ctl.errors).toBe(1)
  end)

  it("sorts modules and groups them in GROUP_ORDER", function()
    local ns = start(function(ns)
      ns.ModuleManager:Register("B", { order = 20, group = "utility" })
      ns.ModuleManager:Register("A", { order = 10, group = "explore" })
      ns.ModuleManager:Register("C", { order = 5, group = "zzz" })
      ns.ModuleManager:Register("D", { order = 30, group = "explore" })
      ns.ModuleManager:Register("E", { order = 40, group = "character" })
    end)
    expect(own(ns.ModuleManager:List())).toEqual({ "C", "A", "B", "D", "E" })
    local groups = ns.ModuleManager:GetGroups()
    expect(groups[1].id).toBe("explore")
    expect(groups[1].titleKey).toBe("GROUP_EXPLORE")
    expect(own(groups[1].modules)).toEqual({ "A", "D" })
    expect(groups[2].id).toBe("character") -- P23-7: explore, character, utility
    expect(groups[3].id).toBe("utility")
    expect(groups[4].id).toBe("social") -- Layers (ADR-082)
    expect(groups[5].id).toBe("zzz")
  end)

  it("leaves disabled modules out of the sidebar groups", function()
    local ns = start(function(ns) ns.ModuleManager:Register("A", { group = "social" }) end)
    ns.ModuleManager:SetEnabled("A", false)
    for _, g in ipairs(ns.ModuleManager:GetGroups()) do expect(own(g.modules)).toEqual({}) end
    local all = ns.ModuleManager:GetGroups(true)
    expect(all[#all].id).toBe("social")
    expect(own(all[#all].modules)).toEqual({ "A" })
  end)

  it("catches up a module registered after startup", function()
    local ns, ctl = start()
    local log = {}
    testModule(ns, "Late", nil, log)
    expect(log).toEqual({})
    ctl.Advance(0)
    expect(log).toEqual({ "Late:init", "Late:enable" })
  end)

  it("refuses duplicate names", function()
    local ns = start()
    ns.ModuleManager:Register("Once", {})
    expect(function() ns.ModuleManager:Register("Once", {}) end).toThrow("already registered")
  end)
end)
