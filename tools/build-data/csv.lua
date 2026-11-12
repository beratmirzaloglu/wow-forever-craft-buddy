-- The client table dumps (tools/build-data/forever/*.csv, written by forever-art.js): a header row, then one record
-- per line; quoted fields may hold commas and doubled quotes. Pure Lua 5.1.
--
--   local CSV = dofile("tools/build-data/csv.lua")
--   CSV.Parse("ID,Name\n1,\"A, b\"\n")   --> { { ID = "1", Name = "A, b" } }
--   CSV.Read("tools/build-data/forever/Map.csv")

local CSV = {}

function CSV.ParseLine(line)
  local out, i, n = {}, 1, #line
  while i <= n + 1 do
    if line:sub(i, i) == '"' then
      local buf, j = {}, i + 1
      while j <= n do
        local c = line:sub(j, j)
        if c == '"' then
          if line:sub(j + 1, j + 1) == '"' then buf[#buf + 1] = '"'; j = j + 2 else j = j + 1; break end
        else
          buf[#buf + 1] = c; j = j + 1
        end
      end
      out[#out + 1] = table.concat(buf)
      i = j + 1
    else
      local j = line:find(",", i, true) or (n + 1)
      out[#out + 1] = line:sub(i, j - 1)
      i = j + 1
    end
  end
  return out
end

-- Records keyed by the header's column names (values stay strings).
function CSV.Parse(text)
  local rows, header = {}, nil
  for line in text:gmatch("[^\r\n]+") do
    local f = CSV.ParseLine(line)
    if not header then
      header = f
    else
      local r = {}
      for k, col in ipairs(header) do r[col] = f[k] end
      rows[#rows + 1] = r
    end
  end
  return rows
end

function CSV.Read(path)
  local fh = assert(io.open(path, "rb"), "cannot open " .. path)
  local text = fh:read("*a")
  fh:close()
  return CSV.Parse(text)
end

return CSV
