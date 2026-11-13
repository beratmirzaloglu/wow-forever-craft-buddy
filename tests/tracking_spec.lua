-- Professions/Tracking.lua (docs/24 §Takip hatırlatıcısı): an icon while Find Herbs or Find Minerals is off, a click on
-- it casts it (a secure spell button over the icon), gone before a fight locks the secure button.

local tracking = { { name = "Find Minerals", type = "spell", spellID = 2580, active = false },
  { name = "Find Herbs", type = "spell", spellID = 2383, active = true } }
local combat = false
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  InCombatLockdown = function() return combat end,
  C_Minimap = {
    GetNumTrackingTypes = function() return #tracking end,
    GetTrackingInfo = function(i) return tracking[i] end,
  },
}, savedVariables = { CraftBuddyDB = { modules = { Professions = { tracking = { enabled = true } } } } } })
local Tracking = ns.Modules.Professions.Tracking

describe("Tracking reminder", function()
  it("lists only the gathering abilities that are off", function()
    local missing = Tracking.Missing({ { spellID = 2580, active = false }, { spellID = 2383, active = true },
      { spellID = 1, active = false } })
    expect(#missing).toBe(1)
    expect(missing[1].spellID).toBe(2580)
  end)

  it("shows Find Minerals with a secure button over it that casts it", function()
    ctl.Fire("PLAYER_ENTERING_WORLD", false, false)
    ctl.Advance(0.5)
    local shown = Tracking:GetShown()
    expect(#shown).toBe(1)
    local cast = shown[1].cast
    expect({ cast:GetAttribute("type"), cast:GetAttribute("spell"), cast:IsShown(), cast:IsMouseEnabled() })
      .toEqual({ "spell", 2580, true, true }) -- the spell's name when the client gives one, here its ID
  end)

  it("goes away at once when a fight starts, and comes back after it", function()
    ctl.Fire("PLAYER_REGEN_DISABLED")
    expect({ #Tracking:GetShown(), Tracking:GetFrame():IsShown() }).toEqual({ 0, false })
    combat = true
    ctl.Advance(0.5)
    expect(#Tracking:GetShown()).toBe(0)
    combat = false
    ctl.Fire("PLAYER_REGEN_ENABLED")
    ctl.Advance(0.5)
    expect(#Tracking:GetShown()).toBe(1)
  end)

  it("hides once it is turned on, and lets the mouse through while being moved", function()
    tracking[1].active = true
    ctl.Fire("MINIMAP_UPDATE_TRACKING")
    ctl.Advance(0.5)
    expect(#Tracking:GetShown()).toBe(0)
    Tracking:SetEditing(true)
    local tile = Tracking:GetShown()[1]
    expect(tile.cast:IsMouseEnabled()).toBe(false)
    Tracking:SetEditing(false)
    expect(ctl.errors).toEqual({})
  end)
end)
