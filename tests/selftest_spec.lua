-- /craftbuddy debug selftest (docs/09-TESTING.md §2), booted with the whole addon against a fake
-- client that has (or lacks) map positions and user waypoints.

local function vector(x, y)
  return { GetXY = function() return x, y end }
end

-- opts.bare: a client without C_Map; opts.globals: extra globals; opts.saved: CraftBuddyDB.
local function start(opts)
  opts = opts or {}
  local globals = opts.globals or {}
  if not opts.bare then
    globals.C_Map = {
      GetBestMapForUnit = function() return 1453 end,
      GetPlayerMapPosition = function() return vector(0.572, 0.576) end,
      GetWorldPosFromMapPos = function(_, p) return 0, vector(p.x * 1000, p.y * 1000) end,
      SetUserWaypoint = function() end,
      CanSetUserWaypointOnMap = function() return true end,
    }
  end
  local env, ctl = T.WoW.NewEnv({ globals = globals })
  env.CraftBuddyDB = opts.saved
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  local function run(msg)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  return run, ns, ctl
end

-- Chat output with the icon markup turned into ✓ / ✗ and the chat prefix dropped.
local function plain(out)
  return (out:gsub("|T[^|]-\\check:[^|]*|t", "✓"):gsub("|T[^|]-\\close:[^|]*|t", "✗")
    :gsub("|cffe8a84aCraftBuddy|r: ", ""))
end

describe("/craftbuddy debug selftest", function()
  it("passes every check on a complete client", function()
    local run, ns = start()
    local out = plain(run("debug selftest"))
    expect(out).toContain("CraftBuddy self-test\n")
    expect(out).toContain("  ✓ Interface 16001")
    expect(out).toMatch("  ✓ Compat: %d+/%d+ APIs available")
    expect(out).toContain("  ✓ Position: live (1453, 57.2, 57.6)")
    expect(out).toContain("  ✓ Waypoint: Blizzard map pin")
    expect(out).never.toContain("✗")
    expect(out).never.toContain("NPC")
    expect({ ns.UI.Diagnostics:SelfTest() }).toEqual({ 4, 4 })
  end)

  it("marks what a client lacks", function()
    local run = start({ bare = true })
    local out = plain(run("debug selftest"))
    expect(out).toMatch("  ✗ Compat: %d+/%d+ APIs available %(missing: [^\n]*BestMapForUnit")
    expect(out).toContain("  ✗ Position: not live, the game gives no position here")
    expect(out).toContain("  ✗ Waypoint: chat coordinates")
  end)

  it("accepts chat coordinates when the player chose them", function()
    local run = start({ bare = true, saved = { settings = { waypointProvider = "none" } } })
    expect(plain(run("debug selftest"))).toContain("  ✓ Waypoint: chat coordinates")
  end)

  it("flags another interface version", function()
    local run = start({ globals = { GetBuildInfo = function() return "1.70.0", "71000", "", 16002 end } })
    local out = plain(run("debug selftest"))
    expect(out).toContain("  ✗ Interface 16002, CraftBuddy is made for 16001")
  end)

  it("keeps going when a check fails", function()
    local run, ns = start()
    ns.Services.Waypoints.GetProviderName = function() error("no provider") end
    local out = plain(run("debug selftest"))
    expect(out).toMatch("  ✗ waypoint: error: [^\n]*no provider")
    expect(out).toContain("  ✓ Position: live")
  end)

  it("speaks the chosen language", function()
    local run = start()
    run("lang tr")
    local out = plain(run("debug selftest"))
    expect(out).toContain("CraftBuddy kendi kendine test")
    expect(out).toContain("  ✓ Arayüz 16001")
    expect(out).toContain("  ✓ Konum: canlı (1453, 57.2, 57.6)")
    expect(out).toContain("  ✓ Waypoint: Blizzard harita işareti")
  end)

  it("runs by itself after login in debug mode only", function()
    local _, _, ctl = start({ saved = { settings = { debug = true } } })
    expect(ctl.ChatText()).never.toContain("CraftBuddy self-test")
    ctl.Advance(2)
    expect(ctl.ChatText()).toContain("CraftBuddy self-test")
    local _, _, quiet = start()
    quiet.Advance(5)
    expect(quiet.ChatText()).never.toContain("CraftBuddy self-test")
  end)

  it("expects the interface the TOC declares", function()
    local _, ns = start()
    local fh = assert(io.open(T.root .. "CraftBuddy/CraftBuddy.toc", "r"))
    local toc = fh:read("*a")
    fh:close()
    expect(tonumber(toc:match("## Interface:%s*(%d+)"))).toBe(ns.UI.Diagnostics.INTERFACE)
  end)
end)
