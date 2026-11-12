local function loadUtil()
  local env, ctl = T.WoW.NewEnv()
  local ns = T.WoW.Load(env, { "Core/Init.lua", "Core/Util.lua" })
  return ns.Util, ctl, ns
end

describe("Util casing", function()
  local Util = loadUtil()

  it("upper-cases Turkish correctly", function()
    expect(Util.UpperTR("silah eğitmeni")).toBe("SİLAH EĞİTMENİ")
    expect(Util.UpperTR("ıiğüşöç")).toBe("IİĞÜŞÖÇ")
    expect(Util.UpperTR("âîû")).toBe("ÂÎÛ")
  end)

  it("lower-cases Turkish correctly", function()
    expect(Util.LowerTR("IİĞÜŞÖÇ")).toBe("ıiğüşöç")
    expect(Util.LowerTR("DİYARBAKIR")).toBe("diyarbakır")
  end)

  it("Upper follows the language", function()
    expect(Util.Upper("istanbul", "trTR")).toBe("İSTANBUL")
    expect(Util.Upper("istanbul", "enUS")).toBe(string.upper("istanbul"))
    expect(Util.Upper("Weapon trainers", "enUS")).toBe("WEAPON TRAINERS")
    expect(Util.Lower("ILIK", "trTR")).toBe("ılık")
    expect(Util.Lower("ILIK", "enUS")).toBe("ilik")
  end)

  it("defaults to English when no language is active", function()
    expect(Util.Upper("i")).toBe("I")
  end)

  it("keeps the client's escape sequences as they are", function()
    local coin = "|Tinterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
    expect(Util.Upper("route to 75 · ≈ 39" .. coin, "enUS")).toBe("ROUTE TO 75 · ≈ 39" .. coin)
    expect(Util.Upper("75 için yol · ≈ 39" .. coin, "trTR")).toBe("75 İÇİN YOL · ≈ 39" .. coin)
    expect(Util.Upper("|cffe8a84acraftbuddy|r and |Hitem:6256|h[pole]|h", "enUS")).toBe("|cffe8a84aCRAFTBUDDY|r AND |Hitem:6256|h[POLE]|h")
    expect(Util.Lower("|TInterface\\Icons\\X:0|t FISH", "enUS")).toBe("|TInterface\\Icons\\X:0|t fish")
    expect({ Util.Upper("a || b", "enUS"), Util.Upper("end|", "enUS") }).toEqual({ "A || B", "END|" })
  end)
end)

describe("Util.Compare", function()
  local Util = loadUtil()
  local function before(a, b, lang)
    expect(Util.Compare(a, b, lang)).toBe(true)
    expect(Util.Compare(b, a, lang)).toBe(false)
  end

  it("uses Turkish letter order in Turkish", function()
    before("çanta", "dağ", "trTR")
    before("ılık", "inci", "trTR")
    before("şeker", "tuz", "trTR")
    before("Çanta", "dağ", "trTR")
    before("Ilık", "İnci", "trTR")
    before("ödev", "pasta", "trTR")
  end)

  it("is a strict weak ordering usable with table.sort", function()
    expect(Util.Compare("aynı", "aynı", "trTR")).toBe(false)
    local list = { "Terzilik", "Simya", "Deri Yüzme", "Aşçılık", "Çanta", "İlk Yardım", "Balıkçılık" }
    table.sort(list, function(a, b) return Util.Compare(a, b, "trTR") end)
    expect(list).toEqual({ "Aşçılık", "Balıkçılık", "Çanta", "Deri Yüzme", "İlk Yardım", "Simya", "Terzilik" })
  end)

  it("compares case-insensitively in English", function()
    before("alchemy", "Blacksmithing", "enUS")
    expect(Util.Compare("Same", "Same", "enUS")).toBe(false)
  end)
end)

describe("Util formatting", function()
  local Util = loadUtil()

  it("formats numbers per language", function()
    expect(Util.FormatNumber(1234, 0, "trTR")).toBe("1.234")
    expect(Util.FormatNumber(1234, 0, "enUS")).toBe("1,234")
    expect(Util.FormatNumber(1234567.891, 2, "trTR")).toBe("1.234.567,89")
    expect(Util.FormatNumber(1234567.891, 2, "enUS")).toBe("1,234,567.89")
    expect(Util.FormatNumber(123456, 0, "enUS")).toBe("123,456")
    expect(Util.FormatNumber(999, 0, "trTR")).toBe("999")
    expect(Util.FormatNumber(1.26, 1, "trTR")).toBe("1,3")
    expect(Util.FormatNumber(-1234, 0, "trTR")).toBe("-1.234")
    expect(Util.FormatNumber(-0.4, 0, "enUS")).toBe("0")
    expect(Util.FormatNumber(0)).toBe("0")
  end)

  it("splits money into gold, silver and copper", function()
    expect({ Util.SplitMoney(132) }).toEqual({ 0, 1, 32 })
    expect({ Util.SplitMoney(1234567) }).toEqual({ 123, 45, 67 })
    expect({ Util.SplitMoney(-250) }).toEqual({ 0, 2, 50 })
    expect({ Util.SplitMoney(nil) }).toEqual({ 0, 0, 0 })
  end)

  it("formats money with a coin after each part and leaves empty parts out", function()
    local icons = { gold = "g", silver = "s", copper = "c" }
    expect(Util.FormatMoney(132, icons, "enUS")).toBe("1s 32c")
    expect(Util.FormatMoney(20000, icons, "enUS")).toBe("2g")
    expect(Util.FormatMoney(12340005, icons, "trTR")).toBe("1.234g 5c")
    expect(Util.FormatMoney(12340005, icons, "enUS")).toBe("1,234g 5c")
    expect(Util.FormatMoney(0, icons, "enUS")).toBe("0c")
  end)

  it("formats coordinates with a dot in every language", function()
    expect(Util.FormatCoords(0.572, 0.576)).toBe("57.2, 57.6")
    expect(Util.FormatCoords(nil, 0.5)).toBeNil()
  end)

  it("trims whitespace", function()
    expect(Util.Trim("  lang tr \n")).toBe("lang tr")
  end)
end)

describe("Util tables", function()
  local Util = loadUtil()

  it("CopyDefaults fills missing keys without overwriting", function()
    local defaults = { a = 1, nested = { x = true, y = 2 }, list = { 1, 2 } }
    local dst = { a = 5, nested = { x = false } }
    Util.CopyDefaults(dst, defaults)
    expect(dst).toEqual({ a = 5, nested = { x = false, y = 2 }, list = { 1, 2 } })
    dst.list[1] = 99
    expect(defaults.list[1]).toBe(1)
  end)

  it("Merge overwrites with source values", function()
    local dst = { a = 1, nested = { x = 1, y = 2 } }
    Util.Merge(dst, { a = 2, nested = { y = 3 } })
    expect(dst).toEqual({ a = 2, nested = { x = 1, y = 3 } })
  end)

  it("reads and writes dotted paths", function()
    local t = {}
    Util.SetPath(t, "settings.pins.minimap", false)
    expect(t.settings.pins.minimap).toBe(false)
    expect(Util.GetPath(t, "settings.pins.minimap")).toBe(false)
    expect(Util.GetPath(t, "settings.missing.deep")).toBeNil()
  end)

  it("counts and lists keys", function()
    expect(Util.Count({ a = 1, b = 2 })).toBe(2)
    expect(Util.Keys({ b = 1, a = 2 })).toEqual({ "a", "b" })
  end)
end)

describe("Util.SafeCall", function()
  it("returns results of successful calls", function()
    local Util = loadUtil()
    local ok, a, b = Util.SafeCall(function(x) return x, x * 2 end, 21)
    expect(ok).toBe(true)
    expect(a).toBe(21)
    expect(b).toBe(42)
  end)

  it("catches errors, records them and forwards the first one to the error handler", function()
    local Util, ctl = loadUtil()
    local function bad() error("first") end
    local ok = Util.SafeCall(bad)
    Util.SafeCall(bad)
    expect(ok).toBe(false)
    expect(#Util.GetErrors()).toBe(1)
    expect(Util.GetErrors()[1].count).toBe(2)
    expect(#ctl.errors).toBe(1)
    expect(ctl.errors[1]).toContain("first")
  end)

  it("disables a named source after its first failure", function()
    local Util = loadUtil()
    local calls = 0
    local function bad() calls = calls + 1; error("broken") end
    Util.SafeCallAs("pins.update", bad)
    Util.SafeCallAs("pins.update", bad)
    expect(calls).toBe(1)
    expect(Util.IsDisabled("pins.update")).toBe(true)
    Util.ResetErrors()
    expect(Util.IsDisabled("pins.update")).toBe(false)
    expect(#Util.GetErrors()).toBe(0)
  end)

  it("keeps other sources running when one fails", function()
    local Util = loadUtil()
    Util.SafeCallAs("a", function() error("x") end)
    local ok, v = Util.SafeCallAs("b", function() return "fine" end)
    expect(ok).toBe(true)
    expect(v).toBe("fine")
  end)
end)
