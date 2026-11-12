-- Locale API behaviour, enUS/trTR parity and the hard-coded text scan (docs/11-LOCALIZATION.md §8).

local CORE = {
  "Core/Init.lua", "Core/Util.lua", "Core/Events.lua", "Core/Bus.lua",
  "Core/Locale.lua", "Locales/enUS.lua", "Locales/trTR.lua", "Core/DB.lua",
}

local function setup(saved)
  local env, ctl = T.WoW.NewEnv()
  env.NestieDB = saved
  local ns = T.WoW.Load(env, CORE)
  ns.DB:Init()
  ns.Locale:Init()
  return ns, env, ctl
end

local function placeholders(value)
  local set = {}
  local forms = type(value) == "table" and value or { value }
  for _, text in pairs(forms) do
    for name in text:gmatch("{([%w_]+)}") do set[name] = true end
  end
  local list = {}
  for name in pairs(set) do list[#list + 1] = name end
  table.sort(list)
  return list
end

describe("Locale parity", function()
  local ns = setup()
  local en = ns.Locale:GetDictionary("enUS")
  local tr = ns.Locale:GetDictionary("trTR")

  it("has the same key set in enUS and trTR", function()
    local onlyEn, onlyTr = {}, {}
    for key in pairs(en) do if tr[key] == nil then onlyEn[#onlyEn + 1] = key end end
    for key in pairs(tr) do if en[key] == nil then onlyTr[#onlyTr + 1] = key end end
    table.sort(onlyEn)
    table.sort(onlyTr)
    expect(onlyEn).toEqual({})
    expect(onlyTr).toEqual({})
  end)

  it("uses the same placeholder names in both languages", function()
    local mismatched = {}
    for key, value in pairs(en) do
      if tr[key] ~= nil and not T.deepEqual(placeholders(value), placeholders(tr[key])) then
        mismatched[#mismatched + 1] = key
      end
    end
    table.sort(mismatched)
    expect(mismatched).toEqual({})
  end)

  it("uses the same value shape (text or plural table) in both languages", function()
    local mismatched = {}
    for key, value in pairs(en) do
      if tr[key] ~= nil and type(value) ~= type(tr[key]) then mismatched[#mismatched + 1] = key end
    end
    expect(mismatched).toEqual({})
  end)

  it("gives every plural an 'other' form, and English a 'one' form", function()
    local broken = {}
    for lang, dict in pairs({ enUS = en, trTR = tr }) do
      for key, value in pairs(dict) do
        if type(value) == "table" then
          if type(value.other) ~= "string" then broken[#broken + 1] = lang .. ":" .. key .. " (other)" end
          if lang == "enUS" and type(value.one) ~= "string" then broken[#broken + 1] = lang .. ":" .. key .. " (one)" end
        end
      end
    end
    expect(broken).toEqual({})
  end)

  it("has no empty texts", function()
    local empty = {}
    for lang, dict in pairs({ enUS = en, trTR = tr }) do
      for key, value in pairs(dict) do
        if value == "" then empty[#empty + 1] = lang .. ":" .. key end
      end
    end
    expect(empty).toEqual({})
  end)
end)

describe("Locale API", function()
  it("defaults to English while no language is chosen", function()
    local ns = setup()
    expect(ns.Locale:Get()).toBe("enUS")
    expect(ns.L.ACTION_CLOSE).toBe("Close")
  end)

  it("applies the saved language at startup", function()
    local ns = setup({ settings = { language = "trTR" } })
    expect(ns.Locale:Get()).toBe("trTR")
    expect(ns.L.ACTION_CLOSE).toBe("Kapat")
  end)

  it("fills named placeholders", function()
    local ns = setup()
    expect(ns.L:F("LOCK_LEVEL", { level = 20 })).toBe("Level 20")
    ns.Locale:Set("trTR")
    expect(ns.L:F("LOCK_LEVEL", { level = 20 })).toBe("Seviye 20")
    expect(ns.L:F("LOCK_LEVEL")).toBe("Seviye {level}")
  end)

  it("picks plural forms per language", function()
    local ns = setup()
    expect(ns.L:P("SESSION_ITEMS", 1)).toBe("1 item")
    expect(ns.L:P("SESSION_ITEMS", 9)).toBe("9 items")
    expect(ns.L:P("SESSION_ITEMS", 1234)).toBe("1,234 items")
    ns.Locale:Set("tr")
    expect(ns.L:P("SESSION_ITEMS", 1)).toBe("1 eşya")
    expect(ns.L:P("SESSION_ITEMS", 9)).toBe("9 eşya")
    expect(ns.L:P("SESSION_ITEMS", 1234)).toBe("1.234 eşya")
  end)

  it("shows game terms translated or original", function()
    local ns = setup()
    expect(ns.L:Term("WEAPON_SWORD_2H")).toBe("Two-Handed Swords")
    ns.Locale:Set("trTR")
    expect(ns.L:Term("WEAPON_SWORD_2H")).toBe("İki El Kılıç")
    ns.Locale:SetGameTerms("original")
    expect(ns.L:Term("WEAPON_SWORD_2H")).toBe("Two-Handed Swords")
    expect(ns.L.ACTION_CLOSE).toBe("Kapat") -- interface texts stay Turkish
    expect(ns.L:Original("PROF_MINING")).toBe("Mining")
    expect(ns.DB:Get("settings.gameTerms")).toBe("original")
  end)

  it("fills placeholders in game terms in the term's own language", function()
    local ns = setup()
    local L = ns.L
    ns.Locale:Register("enUS", { TEST_TRAINER = "{class} Trainer" })
    ns.Locale:Register("trTR", { TEST_TRAINER = "{class} Eğitmeni" })
    local function title() return L:Term("TEST_TRAINER", { class = L:Term("CLASS_MAGE") }) end
    expect(title()).toBe("Mage Trainer")
    ns.Locale:Set("trTR")
    expect(title()).toBe("Büyücü Eğitmeni")
    expect(L:Original("TEST_TRAINER", { class = L:Original("CLASS_MAGE") })).toBe("Mage Trainer")
    ns.Locale:SetGameTerms("original")
    expect(title()).toBe("Mage Trainer")
  end)

  it("switches instantly, including references taken earlier", function()
    local ns, env = setup()
    local L = ns.L
    expect(L.NAV_SETTINGS).toBe("Settings")
    ns.Locale:Set("trTR")
    expect(L.NAV_SETTINGS).toBe("Ayarlar")
    expect(ns.DB:Get("settings.language")).toBe("trTR")
    expect(env.BINDING_NAME_NESTIE_TOGGLE).toBe("Nestie'yi aç veya kapat")
  end)

  it("announces a language change on the bus and in chat", function()
    local ns, _, ctl = setup()
    local got
    ns.Bus:Listen("NESTIE_LANGUAGE_CHANGED", function(lang, terms) got = lang .. "/" .. terms end)
    expect(ns.Locale:Set("trTR")).toBe(true)
    expect(got).toBe("trTR/translated")
    expect(ctl.ChatText()).toContain("Dil Türkçe olarak ayarlandı.")
  end)

  it("rejects unknown languages", function()
    local ns = setup()
    expect(ns.Locale:Set("deDE")).toBe(false)
    expect(ns.Locale:Get()).toBe("enUS")
    expect(ns.DB:Get("settings.language")).toBeNil()
  end)

  it("falls back to English for a key missing in Turkish, and to the key itself", function()
    local ns = setup()
    ns.Locale:Register("enUS", { TEST_ONLY_EN = "English only" })
    ns.Locale:Set("trTR")
    expect(ns.L.TEST_ONLY_EN).toBe("English only")
    expect(ns.L.NO_SUCH_KEY).toBe("NO_SUCH_KEY")
    expect(ns.Locale:Report().missing.trTR).toEqual({ "TEST_ONLY_EN" })
  end)

  it("warns about missing keys once, in debug mode only", function()
    local ns, _, ctl = setup({ settings = { debug = true } })
    ns.Locale:Register("enUS", { TEST_ONLY_EN = "English only" })
    ns.Locale:Set("trTR")
    local before = #ctl.chat
    local _ = ns.L.TEST_ONLY_EN .. ns.L.TEST_ONLY_EN
    expect(#ctl.chat).toBe(before + 1)
    expect(ctl.chat[#ctl.chat]).toContain("Eksik metin: TEST_ONLY_EN (trTR)")
  end)

  it("is read-only", function()
    local ns = setup()
    expect(function() ns.L.NEW_KEY = "x" end).toThrow("read%-only")
  end)

  it("names each language in its own language", function()
    local ns = setup()
    expect(ns.Locale:GetLanguageName("trTR")).toBe("Türkçe")
    expect(ns.Locale:GetLanguageName("enUS")).toBe("English")
    expect(ns.Locale:GetLanguages()).toEqual({ "enUS", "trTR" })
  end)
end)

describe("Hard-coded text scan", function()
  -- Calls that put text on screen or in chat. Their string literals must not contain words;
  -- user-facing text comes from L. Colour codes and the brand name are allowed.
  local CALLS = { "SetText", "SetFormattedText", "AddLine", "AddDoubleLine", "AddMessage", "Print", "print" }

  local function isWording(literal)
    if literal:match("^[%u%d_]+$") then return false end -- an L key such as "LOCK_LEVEL"
    local stripped = literal:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      :gsub("{[%w_]+}", ""):gsub("Nestie", "")
    return stripped:match("%a") ~= nil
  end

  local function offendingLiteral(argText)
    for literal in argText:gmatch('"([^"]*)"') do
      if isWording(literal) then return literal end
    end
    for literal in argText:gmatch("'([^']*)'") do
      if isWording(literal) then return literal end
    end
  end

  it("finds no user-facing literals outside Locales/", function()
    local files = T.ListFiles("Nestie", "%.lua$")
    expect(#files).toBeGreaterThan(0)
    local offenders = {}
    for _, rel in ipairs(files) do
      if not rel:match("^Nestie/Locales/") then
        local fh = assert(io.open(T.root .. rel, "r"))
        local lineNo = 0
        for line in fh:lines() do
          lineNo = lineNo + 1
          local code = line:gsub("%-%-.*$", "")
          for _, call in ipairs(CALLS) do
            local args = code:match("[%.:]" .. call .. "%s*(%b())") or code:match("^%s*" .. call .. "%s*(%b())")
              or code:match("[^%w_]" .. call .. "%s*(%b())")
            local literal = args and offendingLiteral(args)
            if literal then offenders[#offenders + 1] = rel .. ":" .. lineNo .. "  " .. literal end
          end
        end
        fh:close()
      end
    end
    expect(offenders).toEqual({})
  end)
end)

describe("Pseudo-localization", function()
  it("lengthens a text by 35% and wraps it in markers", function()
    local ns = setup()
    local P = ns.Locale.PseudoText
    expect(P("Silah Eğitmenleri")).toBe("[!! Silah Eğitmenleri ~~~~~~ !!]") -- 17 characters, not bytes
    expect(P("Repair")).toBe("[!! Repair ~~~ !!]")
    expect(P("A")).toBe("[!! A ~ !!]")
  end)

  it("counts only what a reader sees", function()
    local P = setup().Locale.PseudoText
    expect(P("Level {level}")).toBe("[!! Level {level} ~~~ !!]")
    expect(P("|cffe8a84aRepair|r")).toBe("[!! |cffe8a84aRepair|r ~~~ !!]")
    expect(P("|Tpath:16|t Repair")).toBe("[!! |Tpath:16|t Repair ~~~ !!]")
  end)

  it("leaves texts without letters alone", function()
    local P = setup().Locale.PseudoText
    expect(P(" · ")).toBe(" · ")
    expect(P("{count}")).toBe("{count}")
    expect(P("{name} ({id})")).toBe("{name} ({id})")
    expect(P("")).toBe("")
  end)

  it("applies to every L access and keeps placeholders, plurals and terms working", function()
    local ns = setup()
    local L = ns.L
    expect(ns.Locale:SetPseudo(true)).toBe(true)
    expect(ns.Locale:IsPseudo()).toBe(true)
    expect(L.ACTION_CLOSE).toBe("[!! Close ~~ !!]")
    expect(L:F("LOCK_LEVEL", { level = 20 })).toBe("[!! Level 20 ~~~ !!]")
    expect(L:P("SESSION_ITEMS", 1)).toBe("[!! 1 item ~~ !!]")
    expect(L:P("SESSION_ITEMS", 1234)).toBe("[!! 1,234 items ~~~ !!]")
    expect(L:Term("WEAPON_SWORD_2H")).toBe("[!! Two-Handed Swords ~~~~~~ !!]")
    expect(L:Original("PROF_MINING")).toBe("[!! Mining ~~~ !!]")
    ns.Locale:Set("trTR")
    expect(L:P("SESSION_ITEMS", 9)).toBe("[!! 9 eşya ~~ !!]")
    expect(L:Term("WEAPON_SWORD_2H")).toBe("[!! İki El Kılıç ~~~~~ !!]")
    ns.Locale:SetGameTerms("original")
    expect(L:Term("WEAPON_SWORD_2H")).toBe("[!! Two-Handed Swords ~~~~~~ !!]")
    ns.Locale:Register("enUS", { TEST_TRAINER = "{class} Trainer" })
    ns.Locale:Register("trTR", { TEST_TRAINER = "{class} Eğitmeni" })
    expect(L:Term("TEST_TRAINER", { class = L:Term("CLASS_MAGE") }))
      .toBe("[!! [!! Mage ~~ !!] Trainer ~~~ !!]")
  end)

  it("switches on and off instantly through the language change event, without saving", function()
    local ns, env = setup()
    local events = {}
    ns.Bus:Listen("NESTIE_LANGUAGE_CHANGED", function(lang, terms) events[#events + 1] = lang .. "/" .. terms end)
    ns.Locale:SetPseudo(true)
    expect(events).toEqual({ "enUS/translated" })
    expect(env.BINDING_NAME_NESTIE_TOGGLE).toContain("[!! ")
    expect(ns.Locale:SetPseudo(true)).toBe(false)
    expect(#events).toBe(1)
    ns.Locale:SetPseudo(false)
    expect(#events).toBe(2)
    expect(ns.L.ACTION_CLOSE).toBe("Close")
    expect(env.BINDING_NAME_NESTIE_TOGGLE).toBe("Open or close Nestie")
    expect(ns.DB:Get("settings.pseudo")).toBeNil()
  end)
end)
