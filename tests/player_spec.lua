-- Services/Player.lua, booted with the whole addon against a fake character.

-- p: class, level, faction, money, profs (GetProfessions indices -> info), profIndices
-- (what GetProfessions returns, nil holes allowed), skills (skillLine -> { rank, max }), known.
local function start(p, extraGlobals)
  local globals = {
    UnitClass = function() return "Localized", p.class end,
    UnitLevel = function() return p.level end,
    UnitFactionGroup = function() return p.faction end,
    GetMoney = function() return p.money end,
    GetProfessions = function() return unpack(p.profIndices or {}, 1, 6) end,
    GetProfessionInfo = function(index)
      local info = p.profs[index]
      return info.name, nil, info.rank, info.max, 0, 0, info.skillLine
    end,
    C_SkillInfo = {
      GetSkillLineInfoByID = function(id)
        local s = (p.skills or {})[id]
        if s then return { name = "skill", rank = s[1], maxRank = s[2], isHeader = s.header == true } end
      end,
    },
    IsPlayerSpell = function(id) return (p.known or {})[id] == true end,
  }
  for k, v in pairs(extraGlobals or {}) do globals[k] = v end
  local env, ctl = T.WoW.NewEnv({ globals = globals })
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  local sent = {}
  ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", function(field) sent[#sent + 1] = field end, "test")
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local function run(msg)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  return ns.Services.Player, sent, ctl, run
end

local function warlock()
  return {
    class = "WARLOCK", level = 6, faction = "Horde", money = 12345,
    profIndices = { 1, nil, nil, nil, 2 }, -- prof1, (prof2, archaeology, fishing missing), cooking slot
    profs = {
      [1] = { name = "Alchemy", skillLine = 171, rank = 1, max = 75 },
      [2] = { name = "Herbalism", skillLine = 182, rank = 18, max = 75 },
    },
    skills = { [171] = { 1, 75 }, [182] = { 18, 75 }, [129] = { 50, 75 }, [173] = { 25, 30 }, [6] = { 0, 0, header = true } },
    known = { [1180] = true },
  }
end

describe("Player at login", function()
  it("reads class, level, faction and money", function()
    local Player, sent = start(warlock())
    expect({ Player:GetClass(), Player:GetLevel(), Player:GetFaction(), Player:GetMoney() })
      .toEqual({ "WARLOCK", 6, "Horde", 12345 })
    expect(Player:GetFactionCode()).toBe("H")
    expect(sent).toEqual({})
  end)

  it("treats a missing or unknown faction as neutral, without a faction code", function()
    local p = warlock()
    p.faction = "Neutral"
    local Player = start(p)
    expect(Player:GetFaction()).toBe("Neutral")
    expect(Player:GetFactionCode()).toBeNil()
    p.faction = nil
    expect(start(p):GetFaction()).toBe("Neutral")
  end)

  it("answers known spells and skill ranks", function()
    local Player = start(warlock())
    expect(Player:KnowsSpell(1180)).toBe(true)
    expect(Player:KnowsSpell(227)).toBe(false)
    expect({ Player:GetSkillRank(173) }).toEqual({ 25, 30 })
    expect(Player:GetSkillRank(201)).toBeNil()
    expect(Player:GetSkillRank(6)).toBeNil() -- header line
  end)
end)

describe("Player professions", function()
  it("combines GetProfessions with the skill list, in data order, each once", function()
    local Player = start(warlock())
    expect(Player:GetProfessions()).toEqual({
      { key = "ALCHEMY", rank = 1, max = 75 },
      { key = "HERBALISM", rank = 18, max = 75 },
      { key = "FIRST_AID", rank = 50, max = 75 }, -- not in GetProfessions: from C_SkillInfo (V15)
    })
    expect(Player:GetProfession("FIRST_AID").rank).toBe(50)
    expect(Player:GetProfession("MINING")).toBeNil()
  end)

  it("returns an empty list without professions", function()
    local Player = start({ class = "MAGE", level = 1, faction = "Alliance", money = 0, profs = {} })
    expect(Player:GetProfessions()).toEqual({})
  end)

  it("rebuilds after a skill change and announces it", function()
    local p = warlock()
    local Player, sent, ctl = start(p)
    expect(#Player:GetProfessions()).toBe(3)
    p.skills[186] = { 1, 75 } -- learned Mining
    ctl.Fire("SKILL_LINES_CHANGED")
    ctl.Advance(0)
    expect(Player:GetProfession("MINING")).toEqual({ key = "MINING", rank = 1, max = 75 })
    expect(sent).toEqual({ "professions" })
  end)
end)

describe("Player change messages", function()
  it("takes the new level from PLAYER_LEVEL_UP before UnitLevel catches up", function()
    local Player, sent, ctl = start(warlock())
    ctl.Fire("PLAYER_LEVEL_UP", 7)
    expect(Player:GetLevel()).toBe(7)
    expect(sent).toEqual({}) -- sent on the next frame
    ctl.Advance(0)
    expect(sent).toEqual({ "level" })
  end)

  it("announces money only when it changes", function()
    local p = warlock()
    local Player, sent, ctl = start(p)
    ctl.Fire("PLAYER_MONEY")
    ctl.Advance(0)
    expect(sent).toEqual({})
    p.money = 20000
    ctl.Fire("PLAYER_MONEY")
    ctl.Advance(0)
    expect(sent).toEqual({ "money" })
    expect(Player:GetMoney()).toBe(20000)
  end)

  it("sends one spells message for a burst of spell events, after level in field order", function()
    local _, sent, ctl = start(warlock())
    ctl.Fire("SPELLS_CHANGED")
    ctl.Fire("LEARNED_SPELL_IN_SKILL_LINE")
    ctl.Fire("SPELLS_CHANGED")
    ctl.Fire("PLAYER_LEVEL_UP", 7)
    ctl.Fire("CHARACTER_POINTS_CHANGED")
    ctl.Advance(0)
    expect(sent).toEqual({ "level", "spells" })
  end)

  it("follows a faction choice and ignores other units", function()
    local p = warlock()
    p.faction = "Neutral"
    local Player, sent, ctl = start(p)
    p.faction = "Alliance"
    ctl.Fire("UNIT_FACTION", "target")
    ctl.Advance(0)
    expect(Player:GetFaction()).toBe("Neutral")
    ctl.Fire("UNIT_FACTION", "player")
    ctl.Advance(0)
    expect(Player:GetFaction()).toBe("Alliance")
    expect(Player:GetFactionCode()).toBe("A")
    p.faction = "Horde"
    ctl.Fire("NEUTRAL_FACTION_SELECT_RESULT")
    ctl.Advance(0)
    expect(sent).toEqual({ "faction", "faction" })
  end)
end)

describe("/craftbuddy debug player", function()
  it("prints class, level, faction, money and professions", function()
    local _, _, _, run = start(warlock(), { GetCoinTextureString = function(c) return c .. " copper" end })
    local out = run("debug player")
    expect(out).toContain("Warlock, level 6, faction Horde (H)")
    expect(out).toContain("Money: 12345 copper")
    expect(out).toContain("Professions: Alchemy 1/75, Herbalism 18/75, First Aid 50/75")
  end)

  it("prints in Turkish with translated terms, and CraftBuddy's own coins without a client helper", function()
    local p = warlock()
    p.faction = "Neutral"
    local _, _, _, run = start(p)
    run("lang tr")
    local out = run("debug player")
    expect(out).toContain("Kara Büyücü, seviye 6, fraksiyon Neutral (-)")
    expect(out).toContain("Para: 1|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t 23|TInterface\\MoneyFrame\\UI-SilverIcon")
    expect(out).toContain("Meslekler: Simya 1/75, Bitki Toplama 18/75, İlk Yardım 50/75")
  end)

  it("says when there are no professions", function()
    local _, _, _, run = start({ class = "MAGE", level = 1, faction = "Alliance", money = 0, profs = {} })
    expect(run("debug player")).toContain("Professions: none")
  end)
end)
