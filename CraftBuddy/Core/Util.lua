-- Shared helpers: protected calls and error registry, chat output, Turkish-aware casing and
-- collation, language-aware number/coordinate formatting, table utilities.
-- Pure Lua apart from chat/error-handler access, so it is tested offline (tests/util_spec.lua).
local ADDON_NAME, ns = ...

local Util = {}
ns.Util = Util

local type, pairs, ipairs, tostring, tonumber, select, pcall = type, pairs, ipairs, tostring, tonumber, select, pcall
local string_format, string_upper, string_lower, string_char = string.format, string.upper, string.lower, string.char
local math_abs, math_min, math_floor, table_concat = math.abs, math.min, math.floor, table.concat

-- Language for language-aware helpers: explicit argument, else the active CraftBuddy language.
local function currentLang(lang)
  if lang then return lang end
  local Locale = ns.Locale
  return (Locale and Locale.Get and Locale:Get()) or "enUS"
end

---------------------------------------------------------------------------
-- Chat
---------------------------------------------------------------------------

function Util.Print(msg)
  local line = ns.CHAT_PREFIX .. tostring(msg)
  local frame = DEFAULT_CHAT_FRAME
  if frame and frame.AddMessage then
    frame:AddMessage(line)
  else
    print(line)
  end
end

---------------------------------------------------------------------------
-- Protected calls and the error registry (/craftbuddy debug errors)
--
-- SafeCall(fn, ...)           protected call; errors are recorded and reported, nothing is disabled.
-- SafeCallAs(source, fn, ...) same, but a source that fails once is disabled for the session, so a
--                             broken event handler or OnUpdate cannot spam errors every frame.
-- Both return ok, ...results. The first failure of each source is printed once and handed to the
-- client's error handler, so BugGrabber/BugSack show it like any other Lua error.
---------------------------------------------------------------------------

local errors, errorOrder = {}, {}

local function now()
  return (time and time()) or 0
end

local function report(source, err, disable)
  local message = tostring(err)
  local entry = errors[source]
  if not entry then
    entry = { source = source, count = 0, first = now() }
    errors[source] = entry
    errorOrder[#errorOrder + 1] = entry
  end
  entry.count = entry.count + 1
  entry.last = now()
  entry.message = message
  if disable then entry.disabled = true end
  if entry.count > 1 then return end

  local L = ns.L
  if L then
    Util.Print(L:F(disable and "ERROR_DISABLED" or "ERROR_CAUGHT", { source = source }))
  end
  local handler = geterrorhandler and geterrorhandler()
  if handler then pcall(handler, message) end
end

local function finish(source, disable, ok, ...)
  if ok then return true, ... end
  local err = ...
  if not source then
    -- Group anonymous failures by their file:line.
    source = tostring(err):match("([%w_]+%.lua:%d+)") or "?"
  end
  report(source, err, disable)
  return false, err
end

-- Profiling (/craftbuddy debug perf, Services/Perf.lua). Every callback CraftBuddy gets from the client
-- runs through SafeCall/SafeCallAs, so while a recorder is set the time of each outermost
-- protected call is passed to it: record(source, ms), source nil for SafeCall. Nested calls count
-- once, inside the outer one.
local profileRecord, profileClock
local profileDepth = 0

local function measured(source, t0, ...)
  profileDepth = profileDepth - 1
  if profileDepth == 0 and profileRecord then profileRecord(source, profileClock() - t0) end
  return ...
end

local function measure(source, disable, fn, ...)
  profileDepth = profileDepth + 1
  local t0 = profileDepth == 1 and profileClock() or 0
  return measured(source, t0, finish(source, disable, pcall(fn, ...)))
end

-- Like SafeCallAs, but a failure is only reported, never switches the source off. For the widgets' callbacks:
-- one failing button must not leave every button of the addon dead for the session (0.2.0-test.4).
function Util.SafeCallKeep(source, fn, ...)
  if profileRecord then return measure(source, false, fn, ...) end
  return finish(source, false, pcall(fn, ...))
end

function Util.SafeCall(fn, ...)
  if profileRecord then return measure(nil, false, fn, ...) end
  return finish(nil, false, pcall(fn, ...))
end

function Util.SafeCallAs(source, fn, ...)
  local entry = errors[source]
  if entry and entry.disabled then return false end
  if profileRecord then return measure(source, true, fn, ...) end
  return finish(source, true, pcall(fn, ...))
end

-- record(source, ms) and clock() -> ms (debugprofilestop) while profiling; nil, nil to stop.
function Util.SetProfiler(record, clock)
  profileRecord, profileClock = record, record and clock or nil
end

function Util.IsDisabled(source)
  local entry = errors[source]
  return entry ~= nil and entry.disabled == true
end

-- Array of { source, count, first, last, message, disabled }, oldest first.
function Util.GetErrors()
  return errorOrder
end

-- Forgets recorded errors and re-enables every disabled source.
function Util.ResetErrors()
  for k in pairs(errors) do errors[k] = nil end
  for i = #errorOrder, 1, -1 do errorOrder[i] = nil end
end

---------------------------------------------------------------------------
-- Text: casing (UTF-8, byte-wise; WoW's string.upper only changes ASCII)
---------------------------------------------------------------------------

-- Latin-1 Supplement: U+00E0..U+00FE (except ÷) <-> U+00C0..U+00DE (except ×) differ by 0x20.
local function latin1Upper(b)
  local c = b:byte()
  if c == 0xB7 then return "\195" .. b end
  return "\195" .. string_char(c - 0x20)
end

local function latin1Lower(b)
  local c = b:byte()
  if c == 0x97 then return "\195" .. b end
  return "\195" .. string_char(c + 0x20)
end

-- Turkish upper case: i -> İ, ı -> I, ğ -> Ğ, ş -> Ş, plus Latin-1 letters (ç ö ü â î û ...).
function Util.UpperTR(s)
  s = tostring(s):gsub("i", "\196\176") -- i -> İ, before string.upper turns it into I
  s = string_upper(s)
  s = s:gsub("\195([\160-\190])", latin1Upper)
  s = s:gsub("\196\177", "I") -- ı -> I
  s = s:gsub("\196\159", "\196\158") -- ğ -> Ğ
  s = s:gsub("\197\159", "\197\158") -- ş -> Ş
  return s
end

-- Turkish lower case: I -> ı, İ -> i, Ğ -> ğ, Ş -> ş, plus Latin-1 letters.
function Util.LowerTR(s)
  s = tostring(s):gsub("I", "\196\177") -- I -> ı, before string.lower turns it into i
  s = s:gsub("\196\176", "i") -- İ -> i
  s = string_lower(s)
  s = s:gsub("\195([\128-\158])", latin1Lower)
  s = s:gsub("\196\158", "\196\159") -- Ğ -> ğ
  s = s:gsub("\197\158", "\197\159") -- Ş -> ş
  return s
end

-- The client's escape sequences that end with a closing code: |T…|t (texture, e.g. a coin icon), |A…|a
-- (atlas), |H…|h (link data), |K…|k. Others are |cAARRGGBB (9 bytes) and two bytes (|r, |n, ||, …).
local ESCAPE_CLOSE = { T = "|t", A = "|a", H = "|h", K = "|k" }

-- Applies change to the text of s and keeps its escape sequences as they are: upper-casing
-- "|Tinterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t" would make the closing |t a |T and show the raw code.
local function changeText(s, change)
  s = tostring(s)
  if not s:find("|", 1, true) then return change(s) end
  local out, pos, n = {}, 1, #s
  while pos <= n do
    local bar = s:find("|", pos, true)
    if not bar then
      out[#out + 1] = change(s:sub(pos))
      break
    end
    if bar > pos then out[#out + 1] = change(s:sub(pos, bar - 1)) end
    local kind = s:sub(bar + 1, bar + 1)
    local stop
    if ESCAPE_CLOSE[kind] then
      local _, last = s:find(ESCAPE_CLOSE[kind], bar + 2, true)
      stop = last or n
    elseif kind == "c" then
      stop = math_min(bar + 9, n)
    else
      stop = math_min(bar + 1, n)
    end
    out[#out + 1] = s:sub(bar, stop)
    pos = stop + 1
  end
  return table_concat(out)
end

function Util.Upper(s, lang)
  if currentLang(lang) == "trTR" then return changeText(s, Util.UpperTR) end
  return changeText(s, string_upper)
end

function Util.Lower(s, lang)
  if currentLang(lang) == "trTR" then return changeText(s, Util.LowerTR) end
  return changeText(s, string_lower)
end

function Util.Trim(s)
  return (tostring(s):gsub("^%s+", ""):gsub("%s+$", ""))
end

---------------------------------------------------------------------------
-- Text: collation. Util.Compare(a, b) is a table.sort comparator.
---------------------------------------------------------------------------

-- Turkish alphabet, with q, w, x placed where English readers expect them.
local TR_ALPHABET = {
  "a", "b", "c", "ç", "d", "e", "f", "g", "ğ", "h", "ı", "i", "j", "k", "l", "m",
  "n", "o", "ö", "p", "q", "r", "s", "ş", "t", "u", "ü", "v", "w", "x", "y", "z",
}
-- Letters that sort as another letter at the primary level.
local TR_EQUIVALENTS = { ["â"] = "a", ["î"] = "i", ["û"] = "u", ["é"] = "e", ["è"] = "e", ["ê"] = "e" }

local trRank = {}
for i, ch in ipairs(TR_ALPHABET) do
  trRank[ch] = 1000 + i
  trRank[Util.UpperTR(ch)] = 1000 + i
end
for ch, base in pairs(TR_EQUIVALENTS) do
  trRank[ch] = trRank[base]
  trRank[Util.UpperTR(ch)] = trRank[base]
end

local function codepoint(ch)
  local b1, b2, b3, b4 = ch:byte(1, 4)
  if not b2 then return b1 end
  if not b3 then return (b1 % 32) * 64 + b2 % 64 end
  if not b4 then return (b1 % 16) * 4096 + (b2 % 64) * 64 + b3 % 64 end
  return (b1 % 8) * 262144 + (b2 % 64) * 4096 + (b3 % 64) * 64 + b4 % 64
end

-- Primary sort weights: space < punctuation < digits < letters < other scripts.
local function trWeights(s)
  local weights = {}
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    local w = trRank[ch]
    if not w then
      local b = ch:byte()
      if #ch > 1 then
        w = 100000 + codepoint(ch)
      elseif b >= 48 and b <= 57 then
        w = 500 + b
      elseif b == 32 then
        w = 100
      else
        w = 200 + b
      end
    end
    weights[#weights + 1] = w
  end
  return weights
end

function Util.Compare(a, b, lang)
  a, b = tostring(a), tostring(b)
  if currentLang(lang) == "trTR" then
    local wa, wb = trWeights(a), trWeights(b)
    for i = 1, math_min(#wa, #wb) do
      if wa[i] ~= wb[i] then return wa[i] < wb[i] end
    end
    if #wa ~= #wb then return #wa < #wb end
    return a < b
  end
  local la, lb = string_lower(a), string_lower(b)
  if la ~= lb then return la < lb end
  return a < b
end

---------------------------------------------------------------------------
-- Numbers and coordinates
---------------------------------------------------------------------------

-- FormatNumber(1234.5, 1) -> TR "1.234,5", EN "1,234.5"
function Util.FormatNumber(n, decimals, lang)
  n = tonumber(n) or 0
  decimals = decimals or 0
  local tr = currentLang(lang) == "trTR"
  local thousands, point = tr and "." or ",", tr and "," or "."

  local s = string_format("%." .. decimals .. "f", math_abs(n))
  local int, frac = s:match("^(%d+)%.?(%d*)$")
  int = int:reverse():gsub("(%d%d%d)", "%1" .. thousands):reverse()
  if int:sub(1, 1) == thousands then int = int:sub(2) end

  local sign = (n < 0 and tonumber(s) ~= 0) and "-" or ""
  if frac ~= "" then return sign .. int .. point .. frac end
  return sign .. int
end

-- gold, silver, copper of an amount of copper (negative amounts as their size).
function Util.SplitMoney(copper)
  copper = math_floor(math_abs(tonumber(copper) or 0))
  return math_floor(copper / 10000), math_floor(copper / 100) % 100, copper % 100
end

-- Money with a coin after each part, empty parts left out: "1.234[g] 5[s]", "32[c]", "0[c]".
-- icons = { gold = markup, silver = markup, copper = markup } (Compat.CoinText passes the
-- client's coin textures); the gold part takes the language's thousands separator.
function Util.FormatMoney(copper, icons, lang)
  local g, s, c = Util.SplitMoney(copper)
  local parts = {}
  if g > 0 then parts[#parts + 1] = Util.FormatNumber(g, 0, lang) .. icons.gold end
  if s > 0 then parts[#parts + 1] = s .. icons.silver end
  if c > 0 or #parts == 0 then parts[#parts + 1] = c .. icons.copper end
  return table_concat(parts, " ")
end

-- Map coordinates (0–1) as percent with one decimal. Dot in every language, like the game and
-- other addons show them (docs/11-LOCALIZATION.md §7).
function Util.FormatCoords(x, y)
  if not x or not y then return nil end
  return string_format("%.1f, %.1f", x * 100, y * 100)
end

---------------------------------------------------------------------------
-- Tables
---------------------------------------------------------------------------

function Util.DeepCopy(value)
  if type(value) ~= "table" then return value end
  local copy = {}
  for k, v in pairs(value) do copy[k] = Util.DeepCopy(v) end
  return copy
end

-- Fills keys missing in dst from defaults (recursively). Never overwrites existing values.
function Util.CopyDefaults(dst, defaults)
  if type(defaults) ~= "table" then return dst end
  for k, v in pairs(defaults) do
    local current = dst[k]
    if current == nil then
      dst[k] = Util.DeepCopy(v)
    elseif type(current) == "table" and type(v) == "table" then
      Util.CopyDefaults(current, v)
    end
  end
  return dst
end

-- Deep-merges src into dst; values from src win.
function Util.Merge(dst, src)
  if type(src) ~= "table" then return dst end
  for k, v in pairs(src) do
    if type(v) == "table" and type(dst[k]) == "table" then
      Util.Merge(dst[k], v)
    else
      dst[k] = Util.DeepCopy(v)
    end
  end
  return dst
end

function Util.Wipe(t)
  for k in pairs(t) do t[k] = nil end
  return t
end

function Util.Count(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n
end

-- Sorted list of a table's keys.
function Util.Keys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  return keys
end

-- GetPath(t, "settings.pins.minimap")
function Util.GetPath(t, path)
  for part in tostring(path):gmatch("[^%.]+") do
    if type(t) ~= "table" then return nil end
    t = t[part]
  end
  return t
end

-- SetPath(t, "settings.pins.minimap", false); creates intermediate tables.
function Util.SetPath(t, path, value)
  local parts = {}
  for part in tostring(path):gmatch("[^%.]+") do parts[#parts + 1] = part end
  for i = 1, #parts - 1 do
    local nextT = t[parts[i]]
    if type(nextT) ~= "table" then
      nextT = {}
      t[parts[i]] = nextT
    end
    t = nextT
  end
  t[parts[#parts]] = value
end
