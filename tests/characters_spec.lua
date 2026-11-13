-- Modules/Characters (C5-1): every character with its professions and cooldowns.

local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  GetProfessions = function() return 1 end,
  GetProfessionInfo = function() return "Tailoring", nil, 150, 150, 0, 0, 197 end,
} })
local C = ns.Modules.Characters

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
