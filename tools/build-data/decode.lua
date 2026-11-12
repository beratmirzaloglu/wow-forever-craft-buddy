-- Base64 and CBOR (RFC 8949) decoding in plain Lua 5.1, for the baked QuestieDB metadata store
-- (base64 text holding one CBOR item per value). Pure: no file or WoW access.
--
--   local decode = dofile("tools/build-data/decode.lua")
--   decode.cbor(decode.base64("pgFY..."))  --> Lua value
--
-- Byte and text strings both become Lua strings; maps become tables (integer keys stay numbers);
-- floats of every width become Lua numbers; null and undefined become nil.

local byte, char, sub, concat = string.byte, string.char, string.sub, table.concat
local floor, ldexp, huge = math.floor, math.ldexp, math.huge

local M = {}

---------------------------------------------------------------------------
-- Base64
---------------------------------------------------------------------------

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local b64value = {}
for i = 1, #B64 do b64value[byte(B64, i)] = i - 1 end

function M.base64(text)
  text = text:gsub("[^%w%+/=]", "")
  local out, n = {}, 0
  for i = 1, #text, 4 do
    local a, b, c, d = byte(text, i, i + 3)
    local va, vb = b64value[a], b64value[b]
    if not va or not vb then break end
    local vc, vd = c and b64value[c], d and b64value[d]
    local triple = va * 262144 + vb * 4096 + (vc or 0) * 64 + (vd or 0)
    n = n + 1
    out[n] = char(floor(triple / 65536) % 256)
    if vc then
      n = n + 1
      out[n] = char(floor(triple / 256) % 256)
    end
    if vd then
      n = n + 1
      out[n] = char(triple % 256)
    end
  end
  return concat(out)
end

---------------------------------------------------------------------------
-- CBOR
---------------------------------------------------------------------------

local function half(b1, b2)
  local sign = b1 >= 128 and -1 or 1
  local exponent = floor(b1 / 4) % 32
  local mantissa = (b1 % 4) * 256 + b2
  if exponent == 0 then return sign * ldexp(mantissa, -24) end
  if exponent == 31 then return mantissa == 0 and sign * huge or 0 / 0 end
  return sign * ldexp(mantissa + 1024, exponent - 25)
end

local function single(b1, b2, b3, b4)
  local sign = b1 >= 128 and -1 or 1
  local exponent = (b1 % 128) * 2 + floor(b2 / 128)
  local mantissa = ((b2 % 128) * 256 + b3) * 256 + b4
  if exponent == 0 then return sign * ldexp(mantissa, -149) end
  if exponent == 255 then return mantissa == 0 and sign * huge or 0 / 0 end
  return sign * ldexp(mantissa + 8388608, exponent - 150)
end

local function double(b1, b2, b3, b4, b5, b6, b7, b8)
  local sign = b1 >= 128 and -1 or 1
  local exponent = (b1 % 128) * 16 + floor(b2 / 16)
  local high = (b2 % 16) * 65536 + b3 * 256 + b4 -- top 20 mantissa bits
  local low = ((b5 * 256 + b6) * 256 + b7) * 256 + b8 -- bottom 32 bits
  local mantissa = high * 4294967296 + low
  if exponent == 0 then return sign * ldexp(mantissa, -1074) end
  if exponent == 2047 then return mantissa == 0 and sign * huge or 0 / 0 end
  return sign * ldexp(mantissa + 4503599627370496, exponent - 1075)
end

-- Reads the argument of an initial byte: returns value, next position.
local function argument(data, pos, info)
  if info < 24 then return info, pos end
  if info == 24 then return byte(data, pos), pos + 1 end
  if info == 25 then
    local a, b = byte(data, pos, pos + 1)
    return a * 256 + b, pos + 2
  end
  if info == 26 then
    local a, b, c, d = byte(data, pos, pos + 3)
    return ((a * 256 + b) * 256 + c) * 256 + d, pos + 4
  end
  if info == 27 then
    local value = 0
    for i = pos, pos + 7 do value = value * 256 + byte(data, i) end
    return value, pos + 8
  end
  error(("CBOR: indefinite or reserved length (info %d) at byte %d"):format(info, pos - 1))
end

local item

item = function(data, pos)
  local initial = byte(data, pos)
  if not initial then error("CBOR: unexpected end of data") end
  pos = pos + 1
  local major, info = floor(initial / 32), initial % 32

  if major == 7 then
    if info == 20 then return false, pos end
    if info == 21 then return true, pos end
    if info == 22 or info == 23 then return nil, pos end
    if info == 25 then return half(byte(data, pos, pos + 1)), pos + 2 end
    if info == 26 then return single(byte(data, pos, pos + 3)), pos + 4 end
    if info == 27 then return double(byte(data, pos, pos + 7)), pos + 8 end
    if info < 24 then return info, pos end -- other simple values
    error(("CBOR: unsupported simple value %d at byte %d"):format(info, pos - 1))
  end

  local value
  value, pos = argument(data, pos, info)
  if major == 0 then return value, pos end
  if major == 1 then return -1 - value, pos end
  if major == 2 or major == 3 then return sub(data, pos, pos + value - 1), pos + value end
  if major == 4 then
    local list = {}
    for i = 1, value do list[i], pos = item(data, pos) end
    return list, pos
  end
  if major == 5 then
    local map = {}
    for _ = 1, value do
      local k, v
      k, pos = item(data, pos)
      v, pos = item(data, pos)
      if k ~= nil then map[k] = v end
    end
    return map, pos
  end
  -- major 6: tag; the tagged item is returned as is.
  return item(data, pos)
end

function M.cbor(data)
  local value, pos = item(data, 1)
  if pos <= #data then error(("CBOR: %d trailing bytes"):format(#data - pos + 1)) end
  return value
end

-- base64 text -> Lua value.
function M.value(text)
  return M.cbor(M.base64(text))
end

return M
