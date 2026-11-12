-- The "where to fish" data (P21-3, docs/24-FEATURE-PROFESSIONS.md §Nerede tutulur, ADR-042): the extract from
-- CMaNGOS (tools/build-data/cmangos/fishing.lua) and the generated CraftBuddy/Data/Fishing/Generated.lua.

local function has(loot, item)
  for i = 1, #loot, 2 do
    if loot[i] == item then return loot[i + 1] end
  end
end

describe("tools/build-data/cmangos/fishing.lua", function()
  local raw = dofile(T.root .. "tools/build-data/cmangos/fishing.lua")

  it("holds areas with their loot, base skills, fishing holes with world spots, and item names", function()
    expect(raw.source:match("^CMaNGOS classic%-db")).toBeTruthy()
    expect({ has(raw.areas[12], 6291) ~= nil, raw.skills[33], raw.items[6358] }).toEqual({ true, 130, "Oily Blackmouth" })
    local blackmouth = 0
    for _, h in pairs(raw.holes) do
      if h.name == "Oily Blackmouth School" then blackmouth = blackmouth + #h.spots end
    end
    expect(blackmouth).toBeGreaterThan(100)
  end)
end)

describe("CraftBuddy/Data/Fishing/Generated.lua", function()
  local ns = { Data = {} }
  assert(loadfile(T.root .. "CraftBuddy/Data/Fishing/Generated.lua"))("CraftBuddy", ns)
  local data = ns.Data.LoadFishing()

  it("stays under its budget and builds fresh tables", function()
    local fh = assert(io.open(T.root .. "CraftBuddy/Data/Fishing/Generated.lua", "rb"))
    local size = #fh:read("*a")
    fh:close()
    expect(size <= 48 * 1024).toBe(true)
    expect(ns.Data.LoadFishing() ~= data).toBe(true)
    expect(data.meta.areas).toBeGreaterThan(100)
  end)

  it("puts the areas on Forever's maps with their base skill", function()
    expect({ data.areas[12][1], data.areas[12][2], has(data.areas[12][3], 6291) }).toEqual({ 1429, -70, 58.8 })
    expect({ data.areas[2][1], data.areas[33][2] }).toEqual({ 1436, 130 }) -- Longshore on Westfall; Stranglethorn
    for area, a in pairs(data.areas) do
      if type(a[1]) ~= "number" or #a[3] % 2 ~= 0 then error("bad area " .. area) end
    end
  end)

  it("gives the fishing holes map positions and names every item", function()
    local blackmouth
    for _, h in ipairs(data.holes) do
      if h[1] == "Oily Blackmouth School" then blackmouth = h end
      for item = 1, #h[2], 2 do expect(data.items[h[2][item]] ~= nil).toBe(true) end
      for _, spots in pairs(h[3]) do
        expect(#spots % 2).toBe(0)
        for _, v in ipairs(spots) do
          if v < 0 or v > 100 then error(h[1] .. ": a spot off its map") end
        end
      end
    end
    expect(has(blackmouth[2], 6358)).toBe(85)
    expect(blackmouth[3][1436] ~= nil).toBe(true) -- Westfall's coast
  end)
end)
