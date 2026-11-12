-- Modules/Characters and Professions.Reminders (C5-1, C5-2): every character with its professions and cooldowns,
-- the cooldown toast once per ready, the rank cap toast once per rank.

local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  GetProfessions = function() return 1 end,
  GetProfessionInfo = function() return "Tailoring", nil, 150, 150, 0, 0, 197 end,
} })
local C, R = ns.Modules.Characters, ns.Modules.Professions.Reminders

describe("Characters page", function()
  it("says time left the short way", function()
    expect({ C.Left(0), C.Left(59), C.Left(3600 + 5 * 60), C.Left(-3) }).toEqual({ "Ready", "1m", "1h 05m", "Ready" })
  end)

  it("lists this character first with its professions, and an alt with a cooldown", function()
    ns.DB:Get("characters")["Bren - Forever"] = { level = 40, professions = { ALCHEMY = { rank = 200, max = 225 } },
      cooldowns = { [17187] = { ready = 0, name = "Transmute: Arcanite" } }, recipes = {} }
    ns.UI.MainFrame:Open("Characters")
    local page = C:GetPage()
    expect({ page:IsShown(), page.cards[1].name:GetText(), page.cards[1].meta:GetText(), page.cards[2].name:GetText() })
      .toEqual({ true, "Ayla", "this character", "Bren" })
    expect({ page.cards[1].lines[1].label:GetText(), page.cards[1].lines[1].value.craftbuddyToken }).toEqual({ "Tailoring", "warning" })
    expect({ page.cards[2].lines[2].label:GetText(), page.cards[2].lines[2].value:GetText() }).toEqual({ "Transmute: Arcanite", "Ready" })
  end)
end)

describe("Profession reminders", function()
  it("finds ready cooldowns not told yet, and caps not told for that rank", function()
    expect(R.Ready({ [1] = { ready = 10 }, [2] = { ready = 99 }, [3] = { ready = 5, told = 5 } }, 50)).toEqual({ 1 })
    local caps = R.AtCap({ { key = "A", rank = 75, max = 75 }, { key = "B", rank = 70, max = 75 }, { key = "C", rank = 300, max = 300 },
      { key = "D", rank = 150, max = 150 } }, { D = 150 })
    expect({ #caps, caps[1].key }).toEqual({ 1, "A" })
  end)

  it("shows the rank cap toast once when switched on", function()
    local shown = {}
    ns.UI.Toast.Show = function(_, spec) shown[#shown + 1] = spec.title end
    ns.DB:Set("modules.Professions.rankCap.enabled", true)
    expect(shown).toEqual({ "Tailoring is at its cap" })
    ns.Modules.Professions.Reminders:CheckCaps()
    expect(#shown).toBe(1)
    ns.DB:Set("modules.Professions.cooldowns.enabled", true)
    expect(R:State()).toEqual({ ticking = true, caps = true })
    ns.DB:Set("modules.Professions.cooldowns.enabled", false)
    ns.DB:Set("modules.Professions.rankCap.enabled", false)
    expect(R:State()).toEqual({ ticking = false, caps = false })
    expect(ctl.errors).toEqual({})
  end)
end)
