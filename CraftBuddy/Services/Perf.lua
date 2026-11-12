-- Per-frame cost of CraftBuddy's own code (docs/02-ARCHITECTURE.md "Performans bütçesi", roadmap
-- P10-2). While a measurement runs, Util times every outermost protected call (event handlers,
-- Bus listeners, OnUpdate drivers, timers, widget callbacks) with debugprofilestop, and a driver
-- frame closes one game frame per OnUpdate. /craftbuddy debug perf (UI/Dev/Diagnostics.lua) reports it.
--
--   ns.Services.Perf:Start(60, function(result) ... end)   -- false while one already runs
--   ns.Services.Perf:Stop()                                  -- ends early; onDone gets the result
local ADDON_NAME, ns = ...

local Util = ns.Util
local pairs, setmetatable = pairs, setmetatable
local math_min, math_max, table_sort = math.min, math.max, table.sort

local Perf = {}
ns.Services.Perf = Perf

Perf.DURATION = 60 -- seconds (docs/09-TESTING.md §4)
Perf.BUDGET_MS = 0.1 -- average ms per frame with the window open (00-VISION)

---------------------------------------------------------------------------
-- Pure aggregation (no WoW API; tests/perf_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
Perf.Pure = Pure

local Sampler = {}
Sampler.__index = Sampler

function Pure.NewSampler()
  return setmetatable({ frames = 0, total = 0, worst = 0, current = 0, sources = {} }, Sampler)
end

-- ms of work by `source` (nil: unnamed, kept as "") in the frame that is still open.
function Sampler:Add(source, ms)
  source = source or ""
  self.current = self.current + ms
  local s = self.sources[source]
  if not s then
    s = { name = source, ms = 0, calls = 0 }
    self.sources[source] = s
  end
  s.ms = s.ms + ms
  s.calls = s.calls + 1
end

-- Closes the open frame, with or without work in it.
function Sampler:EndFrame()
  self.frames = self.frames + 1
  self.total = self.total + self.current
  if self.current > self.worst then self.worst = self.current end
  self.current = 0
end

-- { frames, totalMs, avgMs, worstMs, top } over the closed frames. top: the `limit` sources
-- with the most time, most first, each { name, ms, calls, perFrame }.
function Sampler:Result(limit)
  local list = {}
  for _, s in pairs(self.sources) do list[#list + 1] = s end
  table_sort(list, function(a, b)
    if a.ms ~= b.ms then return a.ms > b.ms end
    return a.name < b.name
  end)
  local frames = self.frames
  local top = {}
  for i = 1, math_min(limit or #list, #list) do
    local s = list[i]
    top[i] = { name = s.name, ms = s.ms, calls = s.calls, perFrame = frames > 0 and s.ms / frames or 0 }
  end
  return {
    frames = frames, totalMs = self.total, worstMs = self.worst,
    avgMs = frames > 0 and self.total / frames or 0, top = top,
  }
end

-- true when the average stays under the budget; false without frames.
function Pure.WithinBudget(result, budget)
  return result.frames > 0 and result.avgMs < (budget or Perf.BUDGET_MS)
end

---------------------------------------------------------------------------
-- Service
---------------------------------------------------------------------------

Perf.TOP = 3 -- sources in a result

local sampler, driver, duration, remaining, onDone

local function onUpdate(_, elapsed)
  sampler:EndFrame()
  remaining = remaining - (elapsed or 0)
  if remaining <= 0 then Util.SafeCall(Perf.Stop, Perf) end
end

function Perf:IsRunning()
  return sampler ~= nil
end

-- Seconds left of the running measurement, or nil.
function Perf:GetRemaining()
  return sampler and math_max(remaining, 0) or nil
end

-- Measures for `seconds` (default DURATION), then calls done(result) with the Result fields plus
-- `seconds` (how long it ran). false while a measurement already runs.
function Perf:Start(seconds, done)
  if sampler then return false end
  local s = Pure.NewSampler()
  sampler, duration, onDone = s, seconds or self.DURATION, done
  remaining = duration
  if not driver then driver = CreateFrame("Frame") end
  driver:SetScript("OnUpdate", onUpdate)
  driver:Show()
  Util.SetProfiler(function(source, ms) s:Add(source, ms) end, debugprofilestop)
  return true
end

-- Ends the running measurement and hands its result to the Start callback; nil when none runs.
function Perf:Stop()
  if not sampler then return nil end
  Util.SetProfiler(nil)
  driver:SetScript("OnUpdate", nil)
  local s, done = sampler, onDone
  sampler, onDone = nil, nil
  if s.current > 0 then s:EndFrame() end -- work after the last OnUpdate
  local result = s:Result(self.TOP)
  result.seconds = duration - math_max(remaining, 0)
  if done then done(result) end
  return result
end
