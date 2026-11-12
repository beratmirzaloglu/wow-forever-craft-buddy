-- Compact Lua literals for the generated data files (tools/build-data/build-travel.lua): arrays inline, keyed tables
-- with sorted keys, so a rebuild that changes nothing writes the same bytes.
--
--   local Literal = assert(loadfile(here .. "literal.lua"))()
--   Literal.Of({ 1, 2, x = 3 }, indent, wrap)   -> '{ 1, 2, x = 3 }'
local Literal = {}

local function isArray(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n == #t
end

local function num(v)
  if v == math.floor(v) then return string.format("%.0f", v) end
  return string.format("%.1f", v)
end

local KEYWORD = { ["and"] = true, ["end"] = true, ["for"] = true, ["if"] = true, ["in"] = true, ["nil"] = true,
  ["not"] = true, ["or"] = true, ["then"] = true, ["true"] = true, ["false"] = true, ["next"] = false }

-- Nested deeper than `wrap` levels on one line.
function Literal.Of(v, indent, wrap)
  indent = indent or ""
  local t = type(v)
  if t == "number" then return num(v) end
  if t == "string" then return string.format("%q", v) end
  if t == "boolean" then return tostring(v) end
  if t ~= "table" then error("cannot write " .. t) end
  if isArray(v) then
    local parts = {}
    for i, x in ipairs(v) do parts[i] = Literal.Of(x, indent, 0) end
    return "{ " .. table.concat(parts, ", ") .. (#parts > 0 and " }" or "}")
  end
  local keys = {}
  local n = #v
  for k in pairs(v) do
    if not (type(k) == "number" and k >= 1 and k <= n and k == math.floor(k)) then keys[#keys + 1] = k end
  end
  table.sort(keys, function(a, b)
    if type(a) == type(b) then return a < b end
    return type(a) == "number"
  end)
  local parts = {}
  for i = 1, n do parts[i] = Literal.Of(v[i], indent .. "  ", 0) end -- the array part, by position
  for _, k in ipairs(keys) do
    local key
    if type(k) == "number" then
      key = "[" .. num(k) .. "]"
    elseif k:match("^[%a_][%w_]*$") and not KEYWORD[k] then
      key = k
    else
      key = "[" .. string.format("%q", k) .. "]"
    end
    parts[#parts + 1] = key .. " = " .. Literal.Of(v[k], indent .. "  ", (wrap or 0) - 1)
  end
  if (wrap or 0) > 0 then
    return "{\n" .. indent .. "  " .. table.concat(parts, ",\n" .. indent .. "  ") .. ",\n" .. indent .. "}"
  end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

return Literal
