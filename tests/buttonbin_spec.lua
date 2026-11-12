-- UI/Integrations/ButtonBin (ADR-076): one minimap button holds the LibDBIcon buttons; theirs are only hidden while it
-- is on and shown again after, unless their own setting hides them; nothing runs while it is off.

local function fakeButton(name, hide)
  local b = { shown = true, db = { hide = hide }, dataObject = { icon = "Interface\\Icons\\" .. name, OnClick = function() end } }
  function b:Hide() self.shown = false end
  function b:Show() self.shown = true end
  function b:HookScript() end
  return b
end

local objects = { Bagnon = fakeButton("Bagnon"), Questie = fakeButton("Questie"), Hidden = fakeButton("Hidden", true) }
local lib = { objects = objects }
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  LibStub = setmetatable({}, { __call = function(_, name) if name == "LibDBIcon-1.0" then return lib end end }),
}, stopAfterLoad = true })
local minimap = ctl.CreateFrame("Frame", "Minimap")
minimap:SetSize(140, 140)
minimap.GetCenter = function() return 500, 400 end
ctl.Fire("PLAYER_LOGIN")
ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
local Bin = ns.UI.ButtonBin

describe("ButtonBin", function()
  it("lists LibDBIcon's buttons by name", function()
    local names = {}
    for i, e in ipairs(Bin.Entries(objects)) do names[i] = e.name end
    expect(names).toEqual({ "Bagnon", "Hidden", "Questie" })
  end)

  it("is off by default and touches nothing", function()
    expect({ Bin:IsOn(), objects.Bagnon.shown }).toEqual({ false, true })
  end)

  it("hides the buttons while on, opens a grid, and gives them back after", function()
    ns.DB:Set("settings.buttonBin.enabled", true)
    expect({ Bin:IsOn(), objects.Bagnon.shown, objects.Questie.shown, Bin:GetButton():IsShown() }).toEqual({ true, false, false, true })
    Bin:Open()
    expect(Bin:GetFlyout():IsShown()).toBe(true)
    Bin:Close()
    ns.DB:Set("settings.buttonBin.enabled", false)
    expect({ Bin:IsOn(), objects.Bagnon.shown, objects.Questie.shown, objects.Hidden.shown }).toEqual({ false, true, true, false })
    expect(ctl.errors).toEqual({})
  end)
end)
