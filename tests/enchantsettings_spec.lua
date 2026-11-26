-- Alt + click to disenchant (Modules/Professions/AltDisenchant.lua; user request 2026-11-26): its switch is in the
-- Enchanting page's ⚙ Settings only, not in Settings → Features; the search still finds it.

local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  GetProfessions = function() return 1 end,
  GetProfessionInfo = function() return "Enchanting", nil, 120, 150, 0, 0, 333 end,
} })
local MF, Features = ns.UI.MainFrame, ns.Services.Features
local P = ns.Modules.Professions

describe("Alt + click disenchant switch", function()
  it("sits in the Enchanting page's settings and switches the feature", function()
    MF:Open("Prof:ENCHANTING")
    ctl.Advance(1)
    local page = P.ProfPage:GetPage("ENCHANTING")
    page.gear:GetScript("OnClick")(page.gear, "LeftButton")
    ctl.Advance(1)
    local card = page.drawer.cards:GetCard("altDisenchant")
    expect({ card ~= nil, card and card:IsShown() }).toEqual({ true, true })
    expect(card.switch:GetChecked()).toBe(false) -- every feature starts off in the specs (WoW.QUIET)
    card.switch:GetScript("OnClick")(card.switch, "LeftButton")
    ctl.Advance(1)
    expect({ P.Module:Switch("altDisenchant.enabled"), Features:IsOn("professions.altDisenchant") }).toEqual({ true, true })
    card.switch:GetScript("OnClick")(card.switch, "LeftButton")
    ctl.Advance(1)
    expect(Features:IsOn("professions.altDisenchant")).toBe(false)
  end)

  it("is not one of Settings → Features' switches", function()
    MF:Open("Settings")
    ctl.Advance(1)
    local settings = ns.UI.SettingsPage:GetPage()
    settings:SelectTab("features")
    ctl.Advance(1)
    local view = settings:TabPage("features")
    local found, listed = false, 0
    for _, f in ipairs(Features:List()) do
      if f.id == "professions.altDisenchant" then found = true end
    end
    expect(found).toBe(true) -- still registered: the search and "Turn everything off" reach it
    do
      for _, s in ipairs(view.sections) do
        for _, cell in ipairs(s.cells) do
          if cell:IsShown() then
            listed = listed + 1
            expect(cell.id ~= "professions.altDisenchant").toBe(true)
          end
        end
      end
      expect(listed > 0).toBe(true)
    end
  end)
end)
