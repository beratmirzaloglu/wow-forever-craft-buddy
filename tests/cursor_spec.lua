-- Modules/Conveniences/Cursor.lua (docs/13 §Fare halkası): a ring around the mouse pointer, its size, color and
-- opacity, only in combat when asked, clear while the camera turns, nothing made while off.

local mx, my, looking, combat = 300, 200, false, false
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  GetCursorPosition = function() return mx, my end,
  IsMouselooking = function() return looking end,
  InCombatLockdown = function() return combat end,
  UnitClass = function() return "Mage", "MAGE" end,
  RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } },
} })
local Cursor = ns.Modules.Conveniences.Cursor
local function set(key, value) ns.ModuleManager:Get("Conveniences"):Write("cursor." .. key, value) end

describe("Mouse circle", function()
  it("follows its rules: on, only in combat when asked, the size kept in bounds", function()
    expect({ Cursor.Shown({ enabled = true }, false), Cursor.Shown({ enabled = false }, true),
      Cursor.Shown({ enabled = true, combat = true }, false), Cursor.Shown({ enabled = true, combat = true }, true) })
      .toEqual({ true, false, false, true })
    expect({ Cursor.Size(10), Cursor.Size(48), Cursor.Size(500), Cursor.Size(nil) }).toEqual({ 24, 48, 96, 48 })
    expect({ Cursor.Color("white") }).toEqual({ 1, 1, 1, Cursor.ALPHA })
    expect({ Cursor.Color("class", 0.25, 0.78, 0.92) }).toEqual({ 0.25, 0.78, 0.92, Cursor.ALPHA })
  end)

  it("makes nothing while off", function()
    expect(Cursor:GetFrame()).toBeNil()
  end)

  it("puts a ring on the pointer, in the player's size and color", function()
    set("enabled", true)
    local f = Cursor:GetFrame()
    expect({ f:IsShown(), f:GetWidth(), f:IsMouseEnabled() }).toEqual({ true, 48, false })
    mx, my = 640, 360
    f:GetScript("OnUpdate")(f, 0.016)
    local point, _, rel, x, y = f:GetPoint(1)
    expect({ point, rel, x, y }).toEqual({ "CENTER", "BOTTOMLEFT", 640, 360 })
    local color
    f.ring.SetVertexColor = function(_, ...) color = { ... } end
    set("size", 64)
    set("color", "class")
    expect({ f:GetWidth(), color }).toEqual({ 64, { 0.25, 0.78, 0.92, Cursor.ALPHA } })
  end)

  it("is clear while the camera turns with the mouse", function()
    local f = Cursor:GetFrame()
    looking = true
    f:GetScript("OnUpdate")(f, 0.016)
    expect(f.ring:GetAlpha()).toBe(0)
    looking = false
    f:GetScript("OnUpdate")(f, 0.016)
    expect(f.ring:GetAlpha()).toBe(1)
  end)

  it("shows only in a fight when asked, and goes when switched off", function()
    local f = Cursor:GetFrame()
    set("combat", true)
    expect(f:IsShown()).toBe(false)
    ctl.Fire("PLAYER_REGEN_DISABLED")
    expect(f:IsShown()).toBe(true)
    ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(f:IsShown()).toBe(false)
    set("combat", false)
    set("enabled", false)
    expect(f:IsShown()).toBe(false)
    expect(ctl.errors).toEqual({})
  end)
end)
