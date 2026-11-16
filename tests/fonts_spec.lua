-- Media/Fonts: the packaged fonts are real TrueType fonts with a glyph for every Turkish letter
-- (ADR-007, ADR-014): Inter for the addon's own text. Its OFL license ships next to it. Reads the font's cmap table.

local FONTS = {
  "Inter-Regular.ttf", "Inter-Medium.ttf", "Inter-SemiBold.ttf",
}
-- { license file, the authors it names }
local LICENSES = {
  { "Inter-OFL.txt", "The Inter Project Authors" },
}
local DIR = T.root .. "CraftBuddy/Media/Fonts/"

local function readFile(path)
  local fh = io.open(path, "rb")
  if not fh then return nil end
  local data = fh:read("*a")
  fh:close()
  return data
end

local function u16(s, at) local a, b = s:byte(at, at + 1) return a * 256 + b end
local function u32(s, at) return u16(s, at) * 65536 + u16(s, at + 2) end

-- Glyph id of a codepoint from a format 4 (BMP) cmap subtable at byte `base` (1-based), or 0.
local function glyphFormat4(s, base, cp)
  local segX2 = u16(s, base + 6)
  local ends = base + 14
  local starts = ends + segX2 + 2
  local deltas = starts + segX2
  local ranges = deltas + segX2
  for i = 0, segX2 / 2 - 1 do
    local finish, start = u16(s, ends + i * 2), u16(s, starts + i * 2)
    if cp <= finish then
      if cp < start then return 0 end
      local delta, range = u16(s, deltas + i * 2), u16(s, ranges + i * 2)
      if range == 0 then return (cp + delta) % 65536 end
      local glyph = u16(s, ranges + i * 2 + range + (cp - start) * 2)
      if glyph == 0 then return 0 end
      return (glyph + delta) % 65536
    end
  end
  return 0
end

-- { cp -> glyph id } lookup for a font, using its Windows Unicode BMP cmap (3, 1).
local function cmapOf(s)
  local numTables = u16(s, 5)
  local cmap
  for i = 0, numTables - 1 do
    local rec = 13 + i * 16
    if s:sub(rec, rec + 3) == "cmap" then cmap = u32(s, rec + 8) + 1 end
  end
  assert(cmap, "no cmap table")
  for i = 0, u16(s, cmap + 2) - 1 do
    local rec = cmap + 4 + i * 8
    if u16(s, rec) == 3 and u16(s, rec + 2) == 1 then
      local sub = cmap + u32(s, rec + 4)
      assert(u16(s, sub) == 4, "unexpected cmap format")
      return function(cp) return glyphFormat4(s, sub, cp) end
    end
  end
  error("no (3, 1) cmap subtable")
end

-- ğ Ğ ş Ş ı İ ö Ö ü Ü ç Ç and the ASCII letters
local TURKISH = { 0x11F, 0x11E, 0x15F, 0x15E, 0x131, 0x130, 0xF6, 0xD6, 0xFC, 0xDC, 0xE7, 0xC7, 0x41, 0x7A }

describe("Packaged fonts", function()
  for _, name in ipairs(FONTS) do
    it(name .. " is TrueType and draws every Turkish letter", function()
      local data = readFile(DIR .. name)
      expect(data ~= nil).toBe(true)
      expect({ data:byte(1, 4) }).toEqual({ 0, 1, 0, 0 })
      local glyph = cmapOf(data)
      for _, cp in ipairs(TURKISH) do
        expect(glyph(cp) > 0).toBe(true)
      end
      expect(glyph(0x4E00)).toBe(0) -- a CJK ideograph: in none of them, so the reader can say no
    end)
  end

  for _, entry in ipairs(LICENSES) do
    local name, authors = entry[1], entry[2]
    it("ships the SIL Open Font License next to the fonts: " .. name, function()
      local license = readFile(DIR .. name)
      expect(license ~= nil).toBe(true)
      expect(license).toContain("SIL Open Font License, Version 1.1")
      expect(license).toContain(authors)
    end)
  end
end)

-- Codepoints of a UTF-8 string.
local function codepoints(s)
  local out, i = {}, 1
  while i <= #s do
    local c = s:byte(i)
    local n = c < 0x80 and 1 or c < 0xE0 and 2 or c < 0xF0 and 3 or 4
    local cp = n == 1 and c or c % (2 ^ (7 - n))
    for k = 1, n - 1 do cp = cp * 64 + s:byte(i + k) % 64 end
    out[#out + 1] = cp
    i = i + n
  end
  return out
end

-- Drawn as a box in the game although Inter has the glyph (0.2.0-test.8: "47 → 300" in the
-- guide's summary at body size, while the caption size drew it). Ranges are "47-300", paths "A > B".
local BANNED = { [0x2192] = "→", [0x2190] = "←" }

describe("Locale text and the fonts", function()
  local fonts = {}
  for _, name in ipairs(FONTS) do fonts[#fonts + 1] = cmapOf(readFile(DIR .. name)) end
  for _, file in ipairs({ "enUS.lua", "trTR.lua" }) do
    it(file .. " only uses characters every Inter weight draws, and no arrows", function()
      local data = readFile(T.root .. "CraftBuddy/Locales/" .. file)
      expect(data ~= nil).toBe(true)
      local missing = {}
      for line in data:gmatch("[^\n]+") do
        local text = line:match("^%s*%-%-") and "" or line
        for _, cp in ipairs(codepoints(text)) do
          if cp >= 0x80 then
            if BANNED[cp] then missing[#missing + 1] = BANNED[cp] .. " in: " .. line end
            for _, glyph in ipairs(fonts) do
              if glyph(cp) == 0 then missing[#missing + 1] = string.format("U+%04X in: %s", cp, line) break end
            end
          end
        end
      end
      expect(missing).toEqual({})
    end)
  end
end)

-- Symbols the game's fonts (Classic theme, chat) do not have: they draw as an empty box (2026-11-16 user report: the
-- guide's reagent marks ✓ and ●). Code draws them as CraftBuddy textures instead (Theme.iconMarkup).
local BOXES = { [0x2713] = "✓", [0x2714] = "✔", [0x2717] = "✗", [0x2718] = "✘", [0x25CF] = "●", [0x25CB] = "○",
  [0x25BE] = "▾", [0x2192] = "→", [0x2190] = "←", [0x2605] = "★" }

describe("Code text and the game's fonts", function()
  it("puts no symbol the game draws as a box in a string", function()
    local found = {}
    for _, rel in ipairs(T.ListFiles("CraftBuddy", "%.lua$")) do
      local fh = assert(io.open(T.root .. rel, "r"))
      local n = 0
      for line in fh:lines() do
        n = n + 1
        local code = line:gsub("%-%-.*$", "")
        for literal in code:gmatch('"([^"]*)"') do
          for _, cp in ipairs(codepoints(literal)) do
            if BOXES[cp] then found[#found + 1] = rel .. ":" .. n .. " " .. BOXES[cp] end
          end
        end
      end
      fh:close()
    end
    expect(found).toEqual({})
  end)
end)
