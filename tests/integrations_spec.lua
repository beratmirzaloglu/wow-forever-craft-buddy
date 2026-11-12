-- Soft integrations and safe mode (docs/12-COMPATIBILITY.md §3, §5).

local function fakeIntegration(log, opts)
  opts = opts or {}
  return {
    id = opts.id or "fake",
    labelKey = "COMPAT_FAKE",
    detect = opts.detect or function() return true end,
    enable = function() log[#log + 1] = "enable" end,
    disable = function() log[#log + 1] = "disable" end,
  }
end

-- Loads the addon, lets `register` add integrations at file-load time, then logs in.
local function start(register, saved)
  local env, ctl = T.WoW.NewEnv()
  env.CraftBuddyDB = saved
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  if register then register(ns, ctl) end
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  return ns, ctl
end

describe("Integrations", function()
  it("detects and enables an integration at login", function()
    local log = {}
    local ns = start(function(ns) ns.Integrations:Register(fakeIntegration(log)) end)
    expect(log).toEqual({ "enable" })
    expect(ns.Integrations:GetState("fake")).toBe("active")
  end)

  it("waits for load-on-demand addons", function()
    local log = {}
    local ns, ctl = start(function(ns, ctl)
      ns.Integrations:Register(fakeIntegration(log, { detect = function() return ctl.loadedAddons.LateAddon == true end }))
    end)
    expect(ns.Integrations:GetState("fake")).toBe("not_detected")
    ctl.loadedAddons.LateAddon = true
    ctl.Fire("ADDON_LOADED", "LateAddon")
    expect(ns.Integrations:GetState("fake")).toBe("active")
    expect(log).toEqual({ "enable" })
  end)

  it("can be switched off and back on by the user", function()
    local log = {}
    local ns = start(function(ns) ns.Integrations:Register(fakeIntegration(log)) end)
    ns.Integrations:SetEnabled("fake", false)
    expect(ns.Integrations:GetState("fake")).toBe("user_disabled")
    expect(ns.DB:Get("settings.integrations.fake")).toBe(false)
    ns.Integrations:SetEnabled("fake", true)
    expect(log).toEqual({ "enable", "disable", "enable" })
  end)

  it("stays off at login when the user switched it off", function()
    local log = {}
    local ns = start(function(ns) ns.Integrations:Register(fakeIntegration(log)) end,
      { settings = { integrations = { fake = false } } })
    expect(log).toEqual({})
    expect(ns.Integrations:GetState("fake")).toBe("user_disabled")
  end)

  it("isolates a failing detect", function()
    local ns, ctl = start(function(ns)
      ns.Integrations:Register(fakeIntegration({}, { id = "broken", detect = function() error("nope") end }))
      ns.Integrations:Register(fakeIntegration({}, { id = "fine" }))
    end)
    expect(ns.Integrations:GetState("broken")).toBe("error")
    expect(ns.Integrations:GetState("fine")).toBe("active")
    expect(#ctl.errors).toBe(1)
  end)

  it("evaluates integrations registered after login right away", function()
    local log = {}
    local ns = start()
    ns.Integrations:Register(fakeIntegration(log))
    expect(log).toEqual({ "enable" })
  end)

  it("lists integrations with their states", function()
    local ns = start(function(ns) ns.Integrations:Register(fakeIntegration({})) end)
    local list = ns.Integrations:List()
    -- CraftBuddy's own integrations (TomTom, tracking menu, ...) come first, in load order.
    expect(list[1]).toEqual({ id = "tomtom", labelKey = "COMPAT_TOMTOM", state = "not_detected" })
    expect(list[#list]).toEqual({ id = "fake", labelKey = "COMPAT_FAKE", state = "active" })
  end)

  it("names the popular addons that are loaded", function()
    local ns, ctl = start()
    ctl.loadedAddons.Questie = true
    expect(ns.Integrations:LoadedKnownAddons()).toEqual({ "Questie" })
  end)
end)

describe("Safe mode", function()
  it("installs nothing at login and says so", function()
    local log = {}
    local ns, ctl = start(function(ns) ns.Integrations:Register(fakeIntegration(log)) end, { safeMode = true })
    expect(log).toEqual({})
    expect(ns.Integrations:IsSafeMode()).toBe(true)
    expect(ns.Integrations:GetState("fake")).toBe("safe_mode")
    expect(ctl.ChatText()).toContain("Safe mode is on")
  end)

  it("switches active integrations off and back on at runtime", function()
    local log = {}
    local ns, ctl = start(function(ns) ns.Integrations:Register(fakeIntegration(log)) end)
    local messages = {}
    ns.Bus:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", function(on) messages[#messages + 1] = on end)
    expect(ns.Integrations:SetSafeMode(true)).toBe(true)
    expect(ns.Integrations:GetState("fake")).toBe("safe_mode")
    expect(ns.DB:Get("safeMode")).toBe(true)
    expect(ns.Integrations:SetSafeMode(true)).toBe(false) -- already on
    ns.Integrations:SetSafeMode(false)
    expect(log).toEqual({ "enable", "disable", "enable" })
    expect(messages).toEqual({ true, false })
    expect(ctl.ChatText()).toContain("Safe mode off.")
  end)
end)
