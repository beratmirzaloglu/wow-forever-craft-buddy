-- /craftbuddy debug perf: the pure per-frame aggregation, the Util profiling hook and the command.

local function load()
  local env, ctl = T.WoW.NewEnv()
  local ns = T.WoW.Load(env, { "Core/Init.lua", "Core/Util.lua", "Services/Perf.lua" })
  return ns, ctl
end

describe("Perf sampler", function()
  it("averages per frame and keeps the worst frame", function()
    local Pure = load().Services.Perf.Pure
    local s = Pure.NewSampler()
    s:Add("minimappins:update", 0.04)
    s:Add("position.tick", 0.02)
    s:EndFrame()
    s:EndFrame() -- a frame without CraftBuddy work
    s:Add("minimappins:update", 0.09)
    s:EndFrame()
    local r = s:Result()
    expect(r.frames).toBe(3)
    expect(r.totalMs).toBeCloseTo(0.15)
    expect(r.avgMs).toBeCloseTo(0.05)
    expect(r.worstMs).toBeCloseTo(0.09)
  end)

  it("lists the busiest sources first, per frame, up to a limit", function()
    local Pure = load().Services.Perf.Pure
    local s = Pure.NewSampler()
    s:Add("b", 0.01)
    s:Add("a", 0.01)
    s:Add(nil, 0.03)
    s:Add("c", 0.05)
    s:EndFrame()
    s:Add("c", 0.05)
    s:EndFrame()
    local top = s:Result(3).top
    expect(#top).toBe(3)
    expect({ top[1].name, top[2].name, top[3].name }).toEqual({ "c", "", "a" }) -- ties by name
    expect(top[1].calls).toBe(2)
    expect(top[1].perFrame).toBeCloseTo(0.05)
    expect(#s:Result().top).toBe(4)
  end)

  it("gives zeros without frames", function()
    local Pure = load().Services.Perf.Pure
    local r = Pure.NewSampler():Result()
    expect({ r.frames, r.avgMs, r.worstMs, #r.top }).toEqual({ 0, 0, 0, 0 })
  end)

  it("checks the 0.1 ms/frame budget", function()
    local Perf = load().Services.Perf
    expect(Perf.BUDGET_MS).toBe(0.1)
    expect(Perf.Pure.WithinBudget({ frames = 3600, avgMs = 0.04 })).toBe(true)
    expect(Perf.Pure.WithinBudget({ frames = 3600, avgMs = 0.1 })).toBe(false)
    expect(Perf.Pure.WithinBudget({ frames = 0, avgMs = 0 })).toBe(false)
    expect(Perf.Pure.WithinBudget({ frames = 10, avgMs = 0.3 }, 0.5)).toBe(true)
  end)
end)

describe("Util profiling hook", function()
  local function setup()
    local ns, ctl = load()
    local got = {}
    ns.Util.SetProfiler(function(source, ms) got[#got + 1] = { source or "-", ms } end, function() return ctl.now * 1000 end)
    local function work(ms) ctl.now = ctl.now + ms / 1000 end
    return ns.Util, got, work, ctl
  end

  it("times each outermost protected call, nested calls once", function()
    local Util, got, work = setup()
    Util.SafeCallAs("outer", function()
      work(0.2)
      Util.SafeCallAs("inner", work, 0.1)
      Util.SafeCall(work, 0.1)
    end)
    Util.SafeCall(work, 0.05)
    expect(#got).toBe(2)
    expect(got[1][1]).toBe("outer")
    expect(got[1][2]).toBeCloseTo(0.4)
    expect(got[2][1]).toBe("-")
    expect(got[2][2]).toBeCloseTo(0.05)
  end)

  it("keeps results and error handling unchanged", function()
    local Util, got, _, ctl = setup()
    expect({ Util.SafeCallAs("sum", function(a, b) return a + b, "x" end, 1, 2) }).toEqual({ true, 3, "x" })
    local ok = Util.SafeCallAs("broken", function() error("boom") end)
    expect(ok).toBe(false)
    expect(Util.IsDisabled("broken")).toBe(true)
    expect(#ctl.errors).toBe(1)
    expect(#got).toBe(2)
    Util.SafeCall(function() end) -- the depth is balanced again after the error
    expect(#got).toBe(3)
  end)

  it("records nothing once the profiler is cleared, even mid-call", function()
    local Util, got = setup()
    Util.SafeCall(function() Util.SetProfiler(nil) end)
    Util.SafeCall(function() end)
    expect(#got).toBe(0)
  end)
end)

describe("/craftbuddy debug perf", function()
  local function start()
    local env, ctl = T.WoW.NewEnv()
    local ns = T.WoW.Load(env, T.WoW.ReadToc())
    ctl.Fire("ADDON_LOADED", "CraftBuddy")
    ctl.Fire("PLAYER_LOGIN")
    local driver -- the frame the first measurement creates
    local function run(msg)
      local before, frames = #ctl.chat, #ctl.frames
      env.SlashCmdList.CRAFTBUDDY(msg)
      if not driver and ns.Services.Perf:IsRunning() then driver = ctl.frames[frames + 1] end
      return table.concat(ctl.chat, "\n", before + 1)
    end
    -- One game frame: optional CraftBuddy work, then the driver's OnUpdate.
    local function frame(elapsed, workMs)
      if workMs then ns.Util.SafeCallAs("test:work", function() ctl.now = ctl.now + workMs / 1000 end) end
      local before = #ctl.chat
      driver:GetScript("OnUpdate")(driver, elapsed)
      return table.concat(ctl.chat, "\n", before + 1)
    end
    return run, frame, ns, ctl
  end

  it("measures for the given time and reports average, worst, budget and busiest sources", function()
    local run, frame, ns = start()
    local out = run("debug perf 1")
    expect(out).toContain("Measuring CraftBuddy's work per frame for 1 s.")
    expect(out).toContain("Window closed")
    expect(ns.Services.Perf:IsRunning()).toBe(true)
    expect(run("debug perf")).toContain("A measurement is running, 1 s left.")
    expect(frame(0.4, 0.3)).toBe("")
    expect(frame(0.4)).toBe("")
    local report = frame(0.4, 0.15)
    expect(report).toContain("Performance over 1 s (3 frames): average 0.150 ms per frame, worst 0.300 ms")
    expect(report).toContain("Over budget: 0.100 ms per frame on average")
    expect(report).toContain("Busiest: test:work 0.150 ms/frame (2x)")
    expect(ns.Services.Perf:IsRunning()).toBe(false)
    expect(run("debug perf stop")).toContain("No measurement is running.")
  end)

  it("stops early on request, in the chosen language", function()
    local run, frame, ns = start()
    ns.UI.MainFrame:Open()
    run("lang tr")
    expect(run("debug perf")).toContain("Pencere açık")
    frame(0.016, 0.01)
    local report = run("debug perf stop")
    expect(report).toContain("sn performans (1 frame): frame başına ortalama 0,010 ms, en kötü 0,010 ms")
    expect(report).toContain("Bütçe içinde")
    expect(ns.Services.Perf:IsRunning()).toBe(false)
  end)

  it("says when nothing was measured and explains its arguments", function()
    local run = start()
    run("debug perf")
    expect(run("debug perf stop")).toContain("Measurement too short: no frames counted.")
    expect(run("debug perf soon")).toContain("Usage: /craftbuddy debug perf [seconds | stop]")
  end)
end)
