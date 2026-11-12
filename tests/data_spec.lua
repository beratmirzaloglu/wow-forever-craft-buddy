-- Static data (CraftBuddy/Data): integrity, locale keys, and a sync check against the tables in
-- docs/03-DATA.md, which are the source of truth (P2-1 acceptance: "03 tablolarıyla birebir").

local FILES = {
  "Core/Init.lua", "Core/Util.lua", "Core/Events.lua", "Core/Bus.lua",
  "Core/Locale.lua", "Locales/enUS.lua", "Locales/trTR.lua", "Core/DB.lua",
  "Data/Enums.lua", "Data/Professions.lua",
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

---------------------------------------------------------------------------

describe("Data integrity", function()
  local ns = load()
  local D = ns.Data
  local E = D.Enums
  local en = ns.Locale:GetDictionary("enUS")
  local tr = ns.Locale:GetDictionary("trTR")

  local function hasKey(key) return en[key] ~= nil and tr[key] ~= nil end

  it("names professions and classes in both languages", function()
    local missing = {}
    for _, prof in ipairs(D.Professions) do
      if not hasKey(prof.nameKey) then missing[#missing + 1] = prof.nameKey end
    end
    for _, token in ipairs(E.CLASSES) do
      if not hasKey("CLASS_" .. token) then missing[#missing + 1] = "CLASS_" .. token end
    end
    expect(missing).toEqual({})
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
  local doc = readDoc()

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
