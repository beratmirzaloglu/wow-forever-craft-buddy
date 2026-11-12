-- Media/Fonts: the packaged fonts are real TrueType fonts with a glyph for every Turkish letter
-- (ADR-007, ADR-014): Inter for Nestie's own text, and the Combat Text module's damage number fonts
-- (P19, ADR-039). Each family's OFL license ships next to it. Reads the font's cmap table.

local FONTS = {
  "Inter-Regular.ttf", "Inter-Medium.ttf", "Inter-SemiBold.ttf",
  "Anton-Regular.ttf", "RussoOne-Regular.ttf", "Bangers-Regular.ttf", "ArchivoBlack-Regular.ttf",
}
-- { license file, the authors it names }
local LICENSES = {
  { "Inter-OFL.txt", "The Inter Project Authors" },
  { "Anton-OFL.txt", "The Anton Project Authors" },
  { "RussoOne-OFL.txt", "Jovanny Lemonad" },
  { "Bangers-OFL.txt", "The Bangers Project Authors" },
  { "ArchivoBlack-OFL.txt", "The Archivo Black Project Authors" },
}
local DIR = T.root .. "Nestie/Media/Fonts/"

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

  it("ships every font the Combat Text module offers", function()
    local env = T.WoW.NewEnv()
    local Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.CombatText.Logic
    for _, font in ipairs(Logic.FONTS) do
      expect(readFile(DIR .. font.file) ~= nil and font.file or nil).toBe(font.file)
    end
  end)
end)
