-- tools/build-data/questtargets.lua (P12-12, docs/15-FEATURE-QUESTS.md §Veri): kill and loot targets
-- from QuestieDB objectives (real rows decoded), world drops left out, the packed format both
-- ways, and the generated Nestie/Data/Quests/Generated.lua.

local HERE = T.root .. "tools/build-data/"
local QuestTargets = dofile(HERE .. "questtargets.lua")
local decode = dofile(HERE .. "decode.lua")
local KILL, LOOT = QuestTargets.KILL, QuestTargets.LOOT

describe("QuestTargets.Build", function()
  it("reads real QuestieDB objective rows: a kill and an item objective", function()
    local rows = {
      [7] = decode.value("gYGDBvYA"), -- Kobold Camp Cleanup: kill Kobold Vermin (6)
      [6] = decode.value("oQOBgxi29gA="), -- Bounty on Garrick Padfoot: his head (182)
    }
    local targets, stats = QuestTargets.Build({ 6, 7 }, function(id) return rows[id] end,
      function(itemID) return itemID == 182 and { 103 } or {} end)
    expect(targets).toEqual({ [6] = { { 7, KILL, 1 } }, [103] = { { 6, LOOT, 1 } } })
    expect({ stats.quests, stats.kills, stats.loots }).toEqual({ 2, 1, 1 })
  end)

  it("numbers kill objectives creatures first, then kill-credit groups; items on their own", function()
    local objectives = {
      [1] = { { 100 }, { 101 } }, -- creatures
      [3] = { { 500 }, { 501 } }, -- items
      [5] = { { { 200, 201 }, 299 } }, -- a kill-credit group and its credit NPC
    }
    local targets = QuestTargets.Build({ 42 }, function() return objectives end, function(itemID)
      return itemID == 500 and { 300, 100 } or { 301 }
    end)
    expect(targets[101]).toEqual({ { 42, KILL, 2 } })
    expect({ targets[200], targets[201], targets[299] }).toEqual({ { { 42, KILL, 3 } }, { { 42, KILL, 3 } }, { { 42, KILL, 3 } } })
    expect(targets[100]).toEqual({ { 42, KILL, 1 }, { 42, LOOT, 1 } }) -- killed and looted
    expect({ targets[300], targets[301] }).toEqual({ { { 42, LOOT, 1 } }, { { 42, LOOT, 2 } } })
  end)

  it("leaves out items that drop from more than DROP_LIMIT NPCs, and quests without objectives", function()
    local many = {}
    for i = 1, QuestTargets.DROP_LIMIT + 1 do many[i] = 1000 + i end
    local targets, stats = QuestTargets.Build({ 1, 2 }, function(id)
      if id == 1 then return { [3] = { { 13446 } } } end
    end, function() return many end)
    expect(next(targets)).toBeNil()
    expect({ stats.quests, stats.skipped }).toEqual({ 0, { { 13446, 1, QuestTargets.DROP_LIMIT + 1 } } })
  end)
end)

describe("QuestTargets.Pack / Unpack", function()
  it("writes a quest ID and an objective letter, and reads them back", function()
    local list = { { 7, KILL, 1 }, { 783, KILL, 3 }, { 92909, LOOT, 1 }, { 92909, LOOT, 2 } }
    expect(QuestTargets.Pack(list)).toBe("7a 783c 92909A 92909B")
    expect(QuestTargets.Unpack("7a 783c 92909A 92909B")).toEqual(list)
  end)

  it("unpacks the same way in the addon", function()
    local env = T.WoW.NewEnv()
    local Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.Quests.Logic
    expect(Logic.UnpackTargets("7a 92909B")).toEqual({ { 7, KILL, 1 }, { 92909, LOOT, 2 } })
  end)
end)

describe("Nestie/Data/Quests/Generated.lua", function()
  local ns = { Data = {} }
  assert(loadfile(T.root .. "Nestie/Data/Quests/Generated.lua"))("Nestie", ns)

  it("loads, says where it came from and stays under its budget", function()
    local meta = ns.Data.QuestTargetsMeta
    expect(meta.quests > 1000).toBe(true)
    local count = 0
    for _ in pairs(ns.Data.QuestTargets) do count = count + 1 end
    expect(count).toBe(meta.npcs)
    local fh = assert(io.open(T.root .. "Nestie/Data/Quests/Generated.lua", "rb"))
    local size = #fh:read("*a")
    fh:close()
    expect(size < 300 * 1024).toBe(true)
  end)

  it("marks Kobold Vermin for Kobold Camp Cleanup", function()
    expect(ns.Data.QuestTargets[6]).toContain("7a")
  end)
end)
