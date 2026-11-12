-- Static data (Nestie/Data): integrity, locale keys, and a sync check against the tables in
-- docs/03-DATA.md, which are the source of truth (P2-1 acceptance: "03 tablolarıyla birebir").

local FILES = {
  "Core/Init.lua", "Core/Util.lua", "Core/Events.lua", "Core/Bus.lua",
  "Core/Locale.lua", "Locales/enUS.lua", "Locales/trTR.lua", "Core/DB.lua",
  "Data/Enums.lua", "Data/WeaponSkills.lua", "Data/WeaponRules.lua", "Data/Professions.lua",
}

local function load()
  local env = T.WoW.NewEnv()
  local ns = T.WoW.Load(env, FILES)
  ns.DB:Init()
  ns.Locale:Init()
  return ns
end

local function sorted(list)
  local copy = {}
  for i, v in ipairs(list) do copy[i] = v end
  table.sort(copy)
  return copy
end

local function keys(map)
  local list = {}
  for k in pairs(map) do list[#list + 1] = k end
  table.sort(list)
  return list
end

---------------------------------------------------------------------------
-- docs/03-DATA.md table reader
---------------------------------------------------------------------------

local function readDoc()
  local fh = assert(io.open(T.root .. "docs/03-DATA.md", "r"))
  local lines = {}
  for line in fh:lines() do lines[#lines + 1] = (line:gsub("\r$", "")) end
  fh:close()
  return lines
end

-- Table rows between the heading that matches `from` and the next heading of `until`.
local function rows(lines, from, upto)
  local out, inside = {}, false
  for _, line in ipairs(lines) do
    if line:find(from, 1, true) then
      inside = true
    elseif inside and line:find(upto, 1, true) then
      break
    elseif inside and line:match("^|") and not line:match("^|%-") then
      local cells = {}
      for cell in line:sub(2, -2):gmatch("([^|]*)|?") do
        cells[#cells + 1] = (cell:gsub("^%s+", ""):gsub("%s+$", ""):gsub("[`*]", ""))
      end
      if cells[#cells] == "" then cells[#cells] = nil end
      out[#out + 1] = cells
    end
  end
  return out
end

local function splitList(text)
  local list = {}
  for item in text:gmatch("[%u%d_]+") do list[#list + 1] = item end
  return list
end

local function copper(text) -- "10s" / "1g" / "50c"
  local amount, unit = text:match("^(%d+)([gsc])$")
  assert(amount, "bad cost in 03: " .. text)
  return tonumber(amount) * ({ g = 10000, s = 100, c = 1 })[unit]
end

---------------------------------------------------------------------------

describe("Data integrity", function()
  local ns = load()
  local D = ns.Data
  local E = D.Enums
  local en = ns.Locale:GetDictionary("enUS")
  local tr = ns.Locale:GetDictionary("trTR")

  local function hasKey(key) return en[key] ~= nil and tr[key] ~= nil end

  it("lists every weapon skill exactly once", function()
    expect(sorted(E.WEAPONS)).toEqual(keys(D.WeaponSkills))
    local spells = {}
    for key, skill in pairs(D.WeaponSkills) do
      expect(spells[skill.spell]).toBeNil()
      spells[skill.spell] = key
      expect(type(skill.skillLine)).toBe("number")
      expect(type(skill.cost)).toBe("number")
      expect(skill.minLevel >= 1).toBe(true)
      expect(skill.iconFallback).toMatch("^Interface\\Icons\\")
    end
  end)

  it("names weapons, professions, classes and lock reasons in both languages", function()
    local missing = {}
    for _, skill in pairs(D.WeaponSkills) do
      if not hasKey(skill.nameKey) then missing[#missing + 1] = skill.nameKey end
    end
    for _, prof in ipairs(D.Professions) do
      if not hasKey(prof.nameKey) then missing[#missing + 1] = prof.nameKey end
    end
    for _, token in ipairs(E.CLASSES) do
      if not hasKey("CLASS_" .. token) then missing[#missing + 1] = "CLASS_" .. token end
    end
    for _, reason in pairs(E.LOCK_REASON) do
      if not hasKey("LOCK_" .. reason) then missing[#missing + 1] = "LOCK_" .. reason end
    end
    expect(missing).toEqual({})
  end)

  it("has rules for every class and only known weapons in them", function()
    expect(keys(D.WeaponRules)).toEqual(sorted(E.CLASSES))
    local bad = {}
    for class, rules in pairs(D.WeaponRules) do
      for weapon, rule in pairs(rules) do
        if not D.WeaponSkills[weapon] then bad[#bad + 1] = class .. "." .. weapon end
        if type(rule) == "table" then
          if type(rule.requiresSpell) ~= "number" or not E.LOCK_REASON[rule.reason] then
            bad[#bad + 1] = class .. "." .. weapon .. " (condition)"
          end
        elseif rule ~= true then
          bad[#bad + 1] = class .. "." .. weapon .. " (value)"
        end
      end
    end
    expect(bad).toEqual({})
  end)

  it("lets some class learn every weapon", function()
    local learnable = {}
    for _, rules in pairs(D.WeaponRules) do
      for weapon in pairs(rules) do learnable[weapon] = true end
    end
    expect(keys(learnable)).toEqual(sorted(E.WEAPONS))
  end)

  it("indexes professions by key and skill line", function()
    local list = {}
    for _, prof in ipairs(D.Professions) do
      list[#list + 1] = prof.key
      expect(D.ProfessionByKey[prof.key]).toBe(prof)
      expect(D.ProfessionBySkillLine[prof.skillLine]).toBe(prof)
      expect(prof.group == "primary" or prof.group == "gathering" or prof.group == "secondary").toBe(true)
    end
    expect(list).toEqual(E.PROFESSIONS)
    expect(#keys(D.ProfessionBySkillLine)).toBe(#E.PROFESSIONS)
  end)

  it("codes factions", function()
    expect(E.FACTION_CODE.Horde).toBe("H")
    expect(E.FACTION_CODE.Neutral).toBeNil()
  end)
end)

describe("Data matches docs/03-DATA.md", function()
  local ns = load()
  local D = ns.Data
  local en = ns.Locale:GetDictionary("enUS")
  local doc = readDoc()

  it("§3.1 weapon skills", function()
    local docRows = rows(doc, "### 3.1", "### 3.2")
    local order = {}
    for _, c in ipairs(docRows) do
      local key = c[1]
      if key:match("^[%u%d_]+$") then
        order[#order + 1] = key
        local skill = D.WeaponSkills[key]
        expect({ key, skill and skill.spell, skill and skill.skillLine, skill and skill.cost, skill and skill.minLevel })
          .toEqual({ key, tonumber(c[2]), tonumber(c[3]), copper(c[5]), tonumber(c[6]) })
        expect(en[skill.nameKey]).toBe(c[4])
      end
    end
    expect(order).toEqual(D.Enums.WEAPONS)
  end)

  it("§3.2 class rules", function()
    local docRows = rows(doc, "### 3.2", "## 4.")
    local classes = {}
    for _, c in ipairs(docRows) do
      local class = c[1]
      if class:match("^%u+$") then
        classes[#classes + 1] = class
        local plain, conditional = c[2]:match("^(.-)·(.*)$")
        plain = plain or c[2]
        local expected = {}
        for _, weapon in ipairs(splitList(plain)) do expected[weapon] = true end
        if conditional then
          local spell = tonumber(conditional:match("spell (%d+)"))
          for _, weapon in ipairs(splitList(conditional:match("^(.-):"))) do
            expected[weapon] = { requiresSpell = spell, reason = "TALENT" }
          end
        end
        expect(D.WeaponRules[class]).toEqual(expected)
      end
    end
    expect(classes).toEqual(D.Enums.CLASSES)
  end)

  it("§4 professions", function()
    local docRows = rows(doc, "## 4.", "## 5.")
    local fromDoc = {}
    for _, c in ipairs(docRows) do
      if c[1]:match("^[%u_]+$") and c[2] ~= "Grup" then
        fromDoc[#fromDoc + 1] = { key = c[1], group = c[2], spell = tonumber(c[3]),
          skillLine = tonumber(c[4]), iconFallback = "Interface\\Icons\\" .. c[5] }
      end
    end
    local fromData = {}
    for i, p in ipairs(D.Professions) do
      fromData[i] = { key = p.key, group = p.group, spell = p.spell, skillLine = p.skillLine, iconFallback = p.iconFallback }
    end
    expect(#fromDoc).toBe(12)
    expect(fromData).toEqual(fromDoc)
  end)
end)
