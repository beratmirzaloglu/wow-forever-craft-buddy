-- Services/Display.lua: distances, directions and places across the TR/EN × game term mode
-- matrix (docs/11-LOCALIZATION.md §7; docs/04-UI-UX.md §6).

local PI = math.pi

local function boot()
  local env, ctl, ns = T.WoW.Boot({ globals = {
    C_Map = {
      GetMapInfo = function(mapID) if mapID == 1453 then return { name = "Stormwind City" } end end,
    },
  } })
  return ns.Services.Display, ns
end

local Display, ns = boot()

-- mode: "en" | "tr" (translated terms) | "tr-original"
local function mode(m)
  ns.Locale:Set(m == "en" and "enUS" or "trTR")
  ns.Locale:SetGameTerms(m == "tr-original" and "original" or "translated")
end

-- Runs fn in each mode and returns { en = ..., tr = ..., ["tr-original"] = ... }.
local function matrix(fn)
  local out = {}
  for _, m in ipairs({ "en", "tr", "tr-original" }) do
    mode(m)
    out[m] = fn()
  end
  mode("en")
  return out
end

describe("Display.Distance", function()
  it("shows yards below 1000 and thousands with one decimal", function()
    local en = matrix(function()
      return { Display.Distance(412.4), Display.Distance(999.4), Display.Distance(999.6),
        Display.Distance(1234), Display.Distance(12000), Display.Distance(0) }
    end)
    expect(en.en).toEqual({ "412 yd", "999 yd", "1k yd", "1.2k yd", "12k yd", "0 yd" })
    expect(en.tr).toEqual({ "412 yd", "999 yd", "1k yd", "1,2k yd", "12k yd", "0 yd" })
    expect(Display.Distance(nil)).toBeNil()
  end)
end)

describe("Display.Direction", function()
  it("turns a bearing into one of eight compass points", function()
    local cases = {
      { 0, "north" }, { PI / 4, "northwest" }, { PI / 2, "west" }, { 3 * PI / 4, "southwest" },
      { PI, "south" }, { 5 * PI / 4, "southeast" }, { 3 * PI / 2, "east" }, { 7 * PI / 4, "northeast" },
      { 0.39, "north" }, { 0.40, "northwest" }, { 2 * PI - 0.1, "north" }, { -PI / 2, "east" },
    }
    for _, c in ipairs(cases) do
      expect(Display.Direction(c[1])).toBe(c[2])
    end
    expect(Display.Direction(nil)).toBeNil()
  end)

  it("speaks Turkish", function()
    expect(matrix(function() return Display.Direction(7 * PI / 4) end).tr).toBe("kuzeydoğu")
  end)
end)

describe("Display.Place", function()
  it("joins the client's map name and the coordinates, in both languages alike", function()
    local places = matrix(function() return Display.Place({ m = 1453, x = 0.572, y = 0.576 }) end)
    expect(places).toEqual({
      en = "Stormwind City · 57.2, 57.6", tr = "Stormwind City · 57.2, 57.6", ["tr-original"] = "Stormwind City · 57.2, 57.6",
    })
    expect(Display.Place({ m = 9999, x = 0.1, y = 0.25 })).toBe("10.0, 25.0")
  end)
end)
