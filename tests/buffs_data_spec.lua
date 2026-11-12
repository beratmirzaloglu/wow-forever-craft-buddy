-- Data/Buffs.lua (P12-9, P30-6, docs/17-FEATURE-SKILLS.md §Veri): every entry is well formed and no spell
-- belongs to two entries.

local ns
do
  local env = T.WoW.NewEnv()
  ns = T.WoW.Load(env, T.WoW.ReadToc())
end
local Buffs = ns.Data.Buffs

local CLASSES = {}
for _, c in ipairs(ns.Data.Enums.CLASSES) do CLASSES[c] = true end

describe("Data.Buffs", function()
  it("has an id, a class (or none: tracking for every class) and at least one kind for every entry", function()
    local ids = {}
    for _, b in ipairs(Buffs) do
      expect(type(b.id)).toBe("string")
      expect(ids[b.id]).toBeNil()
      ids[b.id] = true
      expect(b.class == nil and b.track == true or CLASSES[b.class] == true).toBe(true)
      expect((b.self or b.group or b.weapon or b.track) and true or false).toBe(true)
      expect(#b.spells > 0).toBe(true)
      if b.weapon then
        expect(b.hands == "both" or b.hands == "main").toBe(true)
        expect(type(b.icon)).toBe("string")
        expect(b.self or b.group).toBeNil()
      end
      if b.track then expect(b.self or b.group or b.weapon).toBeNil() end
    end
  end)

  it("lists every spell ID once", function()
    local seen = {}
    for _, b in ipairs(Buffs) do
      for _, list in ipairs({ b.spells, b.also or {} }) do
        for _, id in ipairs(list) do
          expect(type(id)).toBe("number")
          expect(seen[id]).toBeNil()
          seen[id] = b.id
        end
      end
    end
  end)

  it("has buffs for every class", function()
    local byClass = {}
    for _, b in ipairs(Buffs) do
      if b.class then byClass[b.class] = true end
    end
    expect(byClass).toEqual(CLASSES)
  end)

  it("knows the gathering and treasure tracking for every class, on by default (P30-6)", function()
    local any = {}
    for _, b in ipairs(Buffs) do
      if b.track and not b.class then any[#any + 1] = b.id .. (b.off and " (off)" or "") end
    end
    expect(any).toEqual({ "FIND_HERBS", "FIND_MINERALS", "FIND_TREASURE" })
  end)
end)
