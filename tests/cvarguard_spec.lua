-- Services/CVarGuard (ADR-041, docs/24-FEATURE-PROFESSIONS.md §CVarGuard): temporary game options,
-- put back by their owner, after a crash, at logout and in safe mode; the player's own change wins;
-- a write refused in combat waits for its end.

-- A fake client with a few CVars. s.refuse[name] = true refuses writes of that CVar; s.lockdown is
-- combat lockdown (s.refuseInCombat: every write is refused then). Each write fires CVAR_UPDATE.
local function start(opts)
  opts = opts or {}
  local s = { cvars = { Sound_MusicVolume = "0.4", Sound_SFXVolume = "0.6", SoftTargetInteract = "1" }, refuse = {},
    writes = {} }
  for k, v in pairs(opts.cvars or {}) do s.cvars[k] = v end
  local ctl
  local env
  env, ctl = T.WoW.NewEnv({ globals = {
    UISpecialFrames = {},
    InCombatLockdown = function() return s.lockdown == true end,
    C_CVar = {
      GetCVar = function(name) return s.cvars[name] end,
      SetCVar = function(name, value)
        if s.refuse[name] or (s.lockdown and s.refuseInCombat) then return false end
        s.cvars[name] = tostring(value)
        s.writes[#s.writes + 1] = name .. "=" .. tostring(value)
        if ctl then ctl.Fire("CVAR_UPDATE", name, tostring(value)) end
        return true
      end,
    },
  } })
  env.CraftBuddyDB = opts.saved
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  -- the player (or another addon) changes an option
  function s.player(name, value)
    s.cvars[name] = value
    ctl.Fire("CVAR_UPDATE", name, value)
  end
  return { s = s, ns = ns, ctl = ctl, env = env, Guard = ns.Services.CVarGuard }
end

describe("CVarGuard", function()
  it("compares values as the client writes them", function()
    local Guard = start().Guard
    expect({ Guard.Same("1", "1.0"), Guard.Same("0.80", "0.8"), Guard.Same("1", "0"), Guard.Same("a", "a"), Guard.Same(nil, "0") })
      .toEqual({ true, true, false, true, false })
  end)

  it("writes an owner's values, keeps the originals and puts them back on release", function()
    local t = start()
    local n = t.Guard:Apply("sound", { Sound_MusicVolume = "0", Sound_SFXVolume = 1, Missing_CVar = "1" })
    expect({ n, t.s.cvars.Sound_MusicVolume, t.s.cvars.Sound_SFXVolume, t.Guard:IsHeld("sound") }).toEqual({ 2, "0", "1", true })
    expect(t.env.CraftBuddyDB.cvarGuard.Sound_MusicVolume).toEqual({ original = "0.4", value = "0", owner = "sound" })
    t.Guard:Release("sound")
    expect({ t.s.cvars.Sound_MusicVolume, t.s.cvars.Sound_SFXVolume, t.Guard:IsHeld("sound") }).toEqual({ "0.4", "0.6", false })
    expect(next(t.env.CraftBuddyDB.cvarGuard)).toBeNil()
  end)

  it("still puts back what it holds after /craftbuddy reset wiped CraftBuddyDB", function()
    local t = start()
    t.Guard:Apply("sound", { Sound_MusicVolume = "0" })
    t.ns.DB:Reset()
    expect(t.Guard:IsHeld("sound")).toBe(true)
    t.Guard:Release("sound")
    expect({ t.s.cvars.Sound_MusicVolume, t.Guard:IsHeld("sound") }).toEqual({ "0.4", false })
  end)

  it("keeps the first original when another owner takes a CVar over", function()
    local t = start()
    t.Guard:Apply("a", { Sound_MusicVolume = "0.2" })
    t.Guard:Apply("b", { Sound_MusicVolume = "0" })
    t.Guard:Release("a") -- no longer a's
    expect(t.s.cvars.Sound_MusicVolume).toBe("0")
    t.Guard:Release("b")
    expect(t.s.cvars.Sound_MusicVolume).toBe("0.4")
  end)

  it("puts a CVar two owners hold back only once both let go (P31)", function()
    local t = start()
    t.Guard:Apply("skinning", { SoftTargetInteract = "3" })
    t.Guard:Apply("fishing", { SoftTargetInteract = "3" })
    t.Guard:Release("fishing")
    expect({ t.s.cvars.SoftTargetInteract, t.Guard:IsHeld("skinning"), t.Guard:IsHeld("fishing") }).toEqual({ "3", true, false })
    t.Guard:Release("skinning")
    expect({ t.s.cvars.SoftTargetInteract, t.Guard:IsHeld("skinning"), next(t.env.CraftBuddyDB.cvarGuard) }).toEqual({ "1", false, nil })
  end)

  it("hands a CVar to the owner still holding it, with that owner's value", function()
    local t = start()
    t.Guard:Apply("a", { Sound_MusicVolume = "0.2" })
    t.Guard:Apply("b", { Sound_MusicVolume = "0" })
    expect({ t.Guard:IsHeld("a"), t.Guard:IsHeld("b") }).toEqual({ true, true })
    t.Guard:Release("b")
    expect({ t.s.cvars.Sound_MusicVolume, t.Guard:IsHeld("a"), t.Guard:IsHeld("b") }).toEqual({ "0.2", true, false })
    t.Guard:Apply("b", { Sound_MusicVolume = "0" })
    t.s.player("Sound_MusicVolume", "0.9") -- the player wins over both
    t.Guard:Release("a")
    t.Guard:Release("b")
    expect({ t.s.cvars.Sound_MusicVolume, t.Guard:IsHeld("a"), t.Guard:IsHeld("b") }).toEqual({ "0.9", false, false })
  end)

  it("lets go of a CVar the player changes and never writes it back", function()
    local t = start()
    t.Guard:Apply("sound", { Sound_MusicVolume = "0", Sound_SFXVolume = "1" })
    t.s.player("Sound_MusicVolume", "0.9")
    t.Guard:Release("sound")
    expect({ t.s.cvars.Sound_MusicVolume, t.s.cvars.Sound_SFXVolume }).toEqual({ "0.9", "0.6" })
  end)

  it("skips a CVar the client refuses, with nothing to put back", function()
    local t = start()
    t.s.refuse.SoftTargetInteract = true
    expect(t.Guard:Apply("reach", { SoftTargetInteract = "3" })).toBe(0)
    expect({ t.s.cvars.SoftTargetInteract, t.Guard:IsHeld("reach") }).toEqual({ "1", false })
  end)

  it("puts back at the next login what a crash left held, unless the player changed it since", function()
    local t = start({
      cvars = { Sound_MusicVolume = "0", Sound_SFXVolume = "0.3" },
      saved = { cvarGuard = {
        Sound_MusicVolume = { original = "0.4", value = "0", owner = "Professions.sound" },
        Sound_SFXVolume = { original = "0.6", value = "1", owner = "Professions.sound" },
      } },
    })
    expect({ t.s.cvars.Sound_MusicVolume, t.s.cvars.Sound_SFXVolume }).toEqual({ "0.4", "0.3" })
    expect(next(t.env.CraftBuddyDB.cvarGuard)).toBeNil()
  end)

  it("puts everything back at logout and when safe mode goes on, and holds nothing in safe mode", function()
    local t = start()
    t.Guard:Apply("sound", { Sound_MusicVolume = "0" })
    t.ctl.Fire("PLAYER_LOGOUT")
    expect(t.s.cvars.Sound_MusicVolume).toBe("0.4")
    t.Guard:Apply("sound", { Sound_MusicVolume = "0" })
    t.ns.Integrations:SetSafeMode(true)
    expect({ t.s.cvars.Sound_MusicVolume, t.Guard:Apply("sound", { Sound_MusicVolume = "0" }), t.s.cvars.Sound_MusicVolume })
      .toEqual({ "0.4", 0, "0.4" })
  end)

  it("waits for the end of combat when the client refuses a write back in combat", function()
    local t = start()
    t.Guard:Apply("reach", { SoftTargetInteract = "3" })
    t.s.lockdown, t.s.refuseInCombat = true, true
    t.Guard:Release("reach")
    expect({ t.s.cvars.SoftTargetInteract, t.Guard:IsHeld("reach"), t.env.CraftBuddyDB.cvarGuard.SoftTargetInteract.owner })
      .toEqual({ "3", false, nil })
    t.s.lockdown = false
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect({ t.s.cvars.SoftTargetInteract, next(t.env.CraftBuddyDB.cvarGuard) }).toEqual({ "1", nil })
  end)

  it("at the end of combat puts back only what was let go, not what an owner holds again", function()
    local t = start()
    t.Guard:Apply("glows", { SoftTargetInteract = "3" })
    t.Guard:Apply("sound", { Sound_MusicVolume = "0" })
    t.s.lockdown, t.s.refuseInCombat = true, true
    t.Guard:Release("glows") -- refused in combat: waits
    t.s.lockdown = false
    t.Guard:Apply("glows", { SoftTargetInteract = "3" }) -- the owner holds it again as the fight ends
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect({ t.s.cvars.SoftTargetInteract, t.Guard:IsHeld("glows"), t.s.cvars.Sound_MusicVolume, t.Guard:IsHeld("sound") })
      .toEqual({ "3", true, "0", true })
  end)

  it("lists what it holds for /craftbuddy debug cvars", function()
    local t = start()
    t.env.SlashCmdList.CRAFTBUDDY("debug cvars")
    expect(t.ctl.ChatText()).toContain("CraftBuddy holds no game options.")
    t.Guard:Apply("sound", { Sound_MusicVolume = "0" })
    t.env.SlashCmdList.CRAFTBUDDY("debug cvars")
    expect(t.ctl.ChatText()).toContain("Sound_MusicVolume: sound · was 0.4 · set 0 · now 0")
  end)
end)
