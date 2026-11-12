-- Offline test runner for CraftBuddy. Lua 5.1, no dependencies.
--
-- Usage (from the repo root):
--   lua5.1 tests/run.lua              run every tests/*_spec.lua
--   lua5.1 tests/run.lua util locale  run only specs whose file name contains a filter
--
-- Spec files get a small busted/jest-like API as globals:
--   describe(name, fn)   it(name, fn)   beforeEach(fn)   expect(value).toBe(x) ...
--   T.root               repo root path (with trailing separator)
--   T.WoW                the stub WoW environment factory (tests/stubs/wow.lua)

local DIR_SEP = package.config:sub(1, 1)
local IS_WINDOWS = DIR_SEP == "\\"

-- Resolve paths relative to this file so the runner works from any cwd.
local scriptPath = (arg and arg[0]) or "tests/run.lua"
local testsDir = scriptPath:match("^(.*)[/\\][^/\\]+$")
local root
if testsDir then
  root = testsDir:match("^(.*)[/\\][^/\\]+$") or "."
else
  testsDir, root = ".", ".."
end
local function join(...)
  return table.concat({ ... }, "/")
end
local ROOT = root .. "/"

---------------------------------------------------------------------------
-- Value formatting and deep equality
---------------------------------------------------------------------------

local function fmt(v, depth)
  depth = depth or 0
  local t = type(v)
  if t == "string" then return string.format("%q", v) end
  if t ~= "table" then return tostring(v) end
  if depth > 2 then return "{...}" end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for i, k in ipairs(keys) do
    if i > 12 then parts[#parts + 1] = "..."; break end
    local key = type(k) == "string" and k:match("^[%a_][%w_]*$") and k or ("[" .. fmt(k) .. "]")
    parts[#parts + 1] = key .. " = " .. fmt(v[k], depth + 1)
  end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local function deepEqual(a, b, seen)
  if a == b then return true end
  if type(a) ~= "table" or type(b) ~= "table" then return false end
  seen = seen or {}
  if seen[a] == b then return true end
  seen[a] = b
  for k, v in pairs(a) do
    if not deepEqual(v, b[k], seen) then return false end
  end
  for k in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

---------------------------------------------------------------------------
-- expect()
---------------------------------------------------------------------------

local AssertionFailed = {}

local function fail(msg)
  error(setmetatable({ msg = msg }, AssertionFailed), 3)
end

local matchers = {}

function matchers.toBe(actual, expected)
  return actual == expected, "expected " .. fmt(actual) .. " to be " .. fmt(expected)
end

function matchers.toEqual(actual, expected)
  return deepEqual(actual, expected), "expected " .. fmt(actual) .. " to deep-equal " .. fmt(expected)
end

function matchers.toBeNil(actual)
  return actual == nil, "expected " .. fmt(actual) .. " to be nil"
end

function matchers.toBeTruthy(actual)
  return not not actual, "expected " .. fmt(actual) .. " to be truthy"
end

function matchers.toBeFalsy(actual)
  return not actual, "expected " .. fmt(actual) .. " to be falsy"
end

function matchers.toBeCloseTo(actual, expected, eps)
  eps = eps or 1e-6
  return type(actual) == "number" and math.abs(actual - expected) <= eps,
    "expected " .. fmt(actual) .. " to be within " .. eps .. " of " .. fmt(expected)
end

function matchers.toBeGreaterThan(actual, expected)
  return type(actual) == "number" and actual > expected, "expected " .. fmt(actual) .. " > " .. fmt(expected)
end

function matchers.toBeLessThan(actual, expected)
  return type(actual) == "number" and actual < expected, "expected " .. fmt(actual) .. " < " .. fmt(expected)
end

function matchers.toContain(actual, needle)
  if type(actual) == "string" then
    return actual:find(needle, 1, true) ~= nil, "expected " .. fmt(actual) .. " to contain " .. fmt(needle)
  elseif type(actual) == "table" then
    for _, v in pairs(actual) do
      if deepEqual(v, needle) then return true end
    end
    return false, "expected " .. fmt(actual) .. " to contain " .. fmt(needle)
  end
  return false, "expected a string or table, got " .. type(actual)
end

function matchers.toMatch(actual, pattern)
  return type(actual) == "string" and actual:match(pattern) ~= nil,
    "expected " .. fmt(actual) .. " to match pattern " .. fmt(pattern)
end

function matchers.toHaveLength(actual, n)
  local len = (type(actual) == "table" or type(actual) == "string") and #actual or nil
  return len == n, "expected length " .. tostring(len) .. " to be " .. tostring(n)
end

function matchers.toThrow(actual, pattern)
  if type(actual) ~= "function" then return false, "expected a function" end
  local ok, err = pcall(actual)
  if ok then return false, "expected function to throw" end
  if pattern and not tostring(err):match(pattern) then
    return false, "expected error " .. fmt(tostring(err)) .. " to match " .. fmt(pattern)
  end
  return true, "expected function not to throw, but it threw " .. fmt(tostring(err))
end

local function expect(actual)
  local function build(negate)
    local api = {}
    for name, matcher in pairs(matchers) do
      api[name] = function(...)
        local ok, msg = matcher(actual, ...)
        if negate then
          if ok then fail("(never) " .. msg) end
        elseif not ok then
          fail(msg)
        end
      end
    end
    return api
  end
  local api = build(false)
  api.never = build(true)
  return api
end

---------------------------------------------------------------------------
-- describe / it
---------------------------------------------------------------------------

local results = { passed = 0, failed = 0, failures = {} }
local suiteStack = {}

local function currentHooks()
  local hooks = {}
  for _, suite in ipairs(suiteStack) do
    for _, h in ipairs(suite.beforeEach) do hooks[#hooks + 1] = h end
  end
  return hooks
end

local function suiteName()
  local names = {}
  for _, suite in ipairs(suiteStack) do names[#names + 1] = suite.name end
  return table.concat(names, " > ")
end

local function describe(name, fn)
  suiteStack[#suiteStack + 1] = { name = name, beforeEach = {} }
  local depth = #suiteStack
  print(string.rep("  ", depth - 1) .. name)
  local ok, err = pcall(fn)
  if not ok then
    results.failed = results.failed + 1
    results.failures[#results.failures + 1] = { name = suiteName() .. " (describe block)", msg = tostring(err) }
    print(string.rep("  ", depth) .. "FAIL describe block: " .. tostring(err))
  end
  suiteStack[#suiteStack] = nil
end

local function beforeEach(fn)
  local suite = suiteStack[#suiteStack]
  assert(suite, "beforeEach must be called inside describe")
  suite.beforeEach[#suite.beforeEach + 1] = fn
end

-- Finds the first stack frame inside a spec file, for a useful failure location.
local function specLocation(trace)
  for line in trace:gmatch("[^\n]+") do
    local loc = line:match("([^%s]*_spec%.lua:%d+)")
    if loc then return loc end
  end
end

local function it(name, fn)
  local indent = string.rep("  ", #suiteStack)
  local trace
  local ok, err = xpcall(function()
    for _, hook in ipairs(currentHooks()) do hook() end
    fn()
  end, function(e)
    trace = debug.traceback("", 2)
    return e
  end)
  if ok then
    results.passed = results.passed + 1
    print(indent .. "ok   " .. name)
  else
    results.failed = results.failed + 1
    local msg = getmetatable(err) == AssertionFailed and err.msg or tostring(err)
    local loc = trace and specLocation(trace)
    if loc then msg = msg .. "  (" .. loc .. ")" end
    results.failures[#results.failures + 1] = { name = suiteName() .. " > " .. name, msg = msg }
    print(indent .. "FAIL " .. name)
    print(indent .. "     " .. msg)
  end
end

---------------------------------------------------------------------------
-- Spec discovery and execution
---------------------------------------------------------------------------

local function listSpecs()
  local cmd
  if IS_WINDOWS then
    cmd = 'dir /b "' .. testsDir:gsub("/", "\\") .. '"'
  else
    cmd = 'ls -1 "' .. testsDir .. '"'
  end
  local files = {}
  local pipe = io.popen(cmd)
  if pipe then
    for line in pipe:lines() do
      line = line:gsub("%s+$", "")
      if line:match("_spec%.lua$") then files[#files + 1] = line end
    end
    pipe:close()
  end
  table.sort(files)
  return files
end

local WoW = assert(loadfile(join(testsDir, "stubs", "wow.lua")))(ROOT)

-- Recursively lists files under `dir` (relative to the repo root) whose path matches `pattern`.
-- Returns repo-relative paths with forward slashes, sorted.
local function listFiles(dir, pattern)
  local cmd
  if IS_WINDOWS then
    cmd = 'dir /s /b "' .. (ROOT .. dir):gsub("/", "\\") .. '"'
  else
    cmd = 'find "' .. ROOT .. dir .. '" -type f'
  end
  local files = {}
  local pipe = io.popen(cmd)
  if pipe then
    for line in pipe:lines() do
      line = line:gsub("\\", "/"):gsub("%s+$", "")
      local rel = line:match("(" .. dir:gsub("%p", "%%%0") .. "/.*)$")
      if rel and (not pattern or rel:match(pattern)) then files[#files + 1] = rel end
    end
    pipe:close()
  end
  table.sort(files)
  return files
end

local T = { root = ROOT, WoW = WoW, deepEqual = deepEqual, fmt = fmt, ListFiles = listFiles }

local specEnv = setmetatable({
  describe = describe,
  it = it,
  beforeEach = beforeEach,
  expect = expect,
  T = T,
}, { __index = _G })

local filters = {}
for i = 1, (arg and #arg or 0) do filters[#filters + 1] = arg[i] end

local function selected(file)
  if #filters == 0 then return true end
  for _, f in ipairs(filters) do
    if file:find(f, 1, true) then return true end
  end
  return false
end

local specs = listSpecs()
if #specs == 0 then
  print("No *_spec.lua files found in " .. testsDir)
  os.exit(1)
end

for _, file in ipairs(specs) do
  if selected(file) then
    print("\n[" .. file .. "]")
    local chunk, loadErr = loadfile(join(testsDir, file))
    if not chunk then
      results.failed = results.failed + 1
      results.failures[#results.failures + 1] = { name = file, msg = loadErr }
      print("  FAIL could not load: " .. loadErr)
    else
      setfenv(chunk, specEnv)
      local ok, err = pcall(chunk)
      if not ok then
        results.failed = results.failed + 1
        results.failures[#results.failures + 1] = { name = file, msg = tostring(err) }
        print("  FAIL " .. tostring(err))
      end
    end
  end
end

print(string.format("\n%d passed, %d failed", results.passed, results.failed))
if results.failed > 0 then
  print("\nFailures:")
  for _, f in ipairs(results.failures) do
    print("  - " .. f.name .. "\n      " .. f.msg)
  end
  os.exit(1)
end
os.exit(0)
