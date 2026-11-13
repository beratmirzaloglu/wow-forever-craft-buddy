-- Loads the whole addon in TOC order against the WoW stubs and runs the login sequence.

-- Globals the addon may own (docs/12-COMPATIBILITY.md §2).
local ALLOWED_GLOBALS = {
  "^CraftBuddy$", "^CraftBuddyDB$", "^CraftBuddyCharDB$", "^SLASH_CRAFTBUDDY%d+$",
  "^BINDING_HEADER_CRAFTBUDDY", "^BINDING_NAME_CRAFTBUDDY", "^BINDING_NAME_CLICK CraftBuddy%u", "^CraftBuddy_OnAddonCompartment",
  "^CraftBuddy%u", -- CraftBuddy-prefixed frame and font object names (CraftBuddyTooltip, CraftBuddyFontBody ...)
}

local function isAllowed(name)
  for _, pattern in ipairs(ALLOWED_GLOBALS) do
    if tostring(name):match(pattern) then return true end
  end
  return false
end

describe("Addon boot", function()
  it("lists only files that exist, in a valid TOC", function()
    local files = T.WoW.ReadToc()
    expect(#files).toBeGreaterThan(1)
    expect(files[1]).toBe("Core\\Init.lua")
    expect(files[#files]).toBe("Core\\Bootstrap.lua")
    for _, rel in ipairs(files) do
      local fh = io.open(T.root .. "CraftBuddy/" .. rel:gsub("\\", "/"), "r")
      expect(fh ~= nil and rel or nil).toBe(rel)
      if fh then fh:close() end
    end
  end)

  it("loads and logs in without errors and announces itself once", function()
    local env, ctl = T.WoW.Boot()
    expect(ctl.errors).toEqual({})
    local loaded = 0
    for _, line in ipairs(ctl.chat) do
      if line:find("v0.0.1", 1, true) then loaded = loaded + 1 end
    end
    expect(loaded).toBe(1)
    expect(type(env.CraftBuddy)).toBe("table")
    expect(env.CraftBuddy.version).toBe("0.0.1")
  end)

  it("greets in the saved language", function()
    local _, ctl = T.WoW.Boot({ savedVariables = { CraftBuddyDB = { settings = { language = "trTR" } } } })
    expect(ctl.ChatText()).toContain("v0.0.1 yüklendi.")
  end)

  it("reports caught errors in the active language", function()
    local _, ctl, ns = T.WoW.Boot()
    ns.Util.SafeCallAs("test.source", function() error("boom") end)
    expect(ctl.ChatText()).toContain("Something went wrong (test.source)")
    expect(ctl.errors[1]).toContain("boom")
  end)

  it("uses the packaged version when the TOC has a real one", function()
    local env = T.WoW.NewEnv()
    -- Simulate a packaged build: metadata no longer holds the @project-version@ token.
    env.C_AddOns.GetAddOnMetadata = function() return "1.2.3" end
    local ns = T.WoW.Load(env, { "Core/Init.lua" })
    expect(ns.version).toBe("1.2.3")
  end)

  it("public API calls are safe no-ops before features register", function()
    local env, ctl = T.WoW.Boot()
    expect(function()
      env.CraftBuddy:Toggle()
      env.CraftBuddy:Open("Conveniences")
      env.CraftBuddy:FishingKey()
      env.CraftBuddy:ToggleSession()
    end).never.toThrow()
    expect(ctl.errors).toEqual({})
  end)

  it("writes no globals outside the allowed list", function()
    local env = T.WoW.Boot()
    local offenders = {}
    for name in pairs(env) do
      if not isAllowed(name) then offenders[#offenders + 1] = tostring(name) end
    end
    table.sort(offenders)
    expect(offenders).toEqual({})
  end)
end)

describe("Addon startup isolation", function()
  it("keeps starting modules when an earlier login step fails", function()
    local env, ctl = T.WoW.NewEnv()
    local ns = T.WoW.Load(env, T.WoW.ReadToc())
    local enabled = false
    local M = ns.ModuleManager:Register("Probe", {})
    function M:OnEnable() enabled = true end
    ns.Integrations.Init = function() error("integrations exploded") end
    ctl.Fire("ADDON_LOADED", "CraftBuddy")
    ctl.Fire("PLAYER_LOGIN")
    expect(enabled).toBe(true)
    expect(ns.Util.IsDisabled("startup:integrations")).toBe(true)
    expect(ctl.ChatText()).toContain("v0.0.1 loaded.")
  end)
end)
