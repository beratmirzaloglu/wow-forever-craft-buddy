-- The disenchant list beside the game's profession window (Modules/Professions/DisenchantPanel.lua; user request
-- 2026-11-26): it shows while Enchanting is open there, each row a secure button that disenchants its bag slot.

local line = 333
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  GetProfessions = function() return 1 end,
  GetProfessionInfo = function() return "Enchanting", nil, 7, 75, 0, 0, 333 end,
} })
local P = ns.Modules.Professions
local D, C = P.DePanel, ns.Compat

local BAG = {}
for i = 1, 12 do BAG[i] = { itemID = 100 + i, quality = 2, bag = 0, slot = i } end
C.GetBagItems = function() return BAG end
C.GetItemClass = function() return 4 end
C.GetItemDisplay = function(id) return "Item " .. id, 2, 134400 end
C.GetTradeSkillLine = function() return line end

local window = ctl.CreateFrame("Frame", "ProfessionsFrame")
window:Hide()

local function openWindow()
  window:Show()
  ctl.Fire("TRADE_SKILL_SHOW")
  ctl.Advance(1)
end

describe("Disenchant list beside the profession window", function()
  it("listens to nothing while its switch is off", function()
    expect({ D:IsWatching(), D:GetFrame() }).toEqual({ false, nil })
    openWindow()
    expect(D:GetFrame()).toBeNil()
    window:Hide()
    ctl.Advance(1)
  end)

  it("lists the bag's gear on Enchanting, each row a disenchant of its bag slot, ten at most", function()
    ns.DB:Set("modules.Professions.deWindow.enabled", true)
    ctl.Advance(1)
    expect(D:IsWatching()).toBe(true)
    openWindow()
    local frame = D:GetFrame()
    expect({ frame:IsShown(), frame.title:GetText(), frame.count:GetText() }).toEqual({ true, "CraftBuddy · Disenchant", "12" })
    local rows = D:GetRows()
    expect({ #rows, rows[1]:IsShown(), rows[1].name:GetText() }).toEqual({ 10, true, "Item 101" })
    -- a click: Disenchant on that bag slot (type spell with a target, not a macro: user report 2026-11-26)
    local secure = rows[3].secure
    expect({ secure:GetAttribute("type"), secure:GetAttribute("spell"), secure:GetAttribute("target-bag"),
      secure:GetAttribute("target-slot"), secure:GetAttribute("macrotext") }).toEqual({ "spell", "Disenchant", 0, 3, nil })
    expect(frame.note:GetText()).toBe("2 more on the Enchanting page's Disenchant tab")
    -- the secure button is placed over its row, never anchored to it (or the panel could not hide in combat)
    expect({ secure.target, secure:GetNumPoints() }).toEqual({ rows[3], 0 })
    -- the hover: CraftBuddy's line and the bag item's own tooltip under it
    local shown
    local real = ns.UI.Tooltip.ShowItemUnder
    ns.UI.Tooltip.ShowItemUnder = function(_, id, _, at) shown = { id, at.bag, at.slot } end
    rows[2].secure:GetScript("OnEnter")(rows[2].secure)
    ns.UI.Tooltip.ShowItemUnder = real
    expect(shown).toEqual({ 102, 0, 2 })
  end)

  it("moves under the skill-up guide when the guide shows after it (user report 2026-11-26: they lay on each other)", function()
    local frame = D:GetFrame()
    expect(select(2, frame:GetPoint(1)) == window).toBe(true) -- beside the window: no guide yet
    local guide = ctl.CreateFrame("Frame")
    local getFrame = P.Guide.GetFrame
    P.Guide.GetFrame = function() return guide end
    guide:Show()
    frame:GetScript("OnUpdate")(frame, 0)
    expect({ frame:GetPoint(1) }).toEqual({ "TOPLEFT", guide, "BOTTOMLEFT", 0, -8 })
    guide:Hide()
    frame:GetScript("OnUpdate")(frame, 0)
    expect(select(2, frame:GetPoint(1)) == window).toBe(true)
    P.Guide.GetFrame = getFrame
  end)

  it("leaves out the tab's kept-out items, and follows the bags", function()
    P.Disenchant.Ignored()[101] = true
    table.remove(BAG, 12)
    ctl.Fire("BAG_UPDATE_DELAYED")
    ctl.Advance(1)
    expect({ D:GetFrame().count:GetText(), D:GetRows()[1].name:GetText() }).toEqual({ "10", "Item 102" })
    expect(D:GetFrame().note:IsShown()).toBe(false)
    P.Disenchant.Ignored()[101] = nil
  end)

  it("puts the rows away when combat starts, and hides on another profession and with the window", function()
    ctl.Fire("PLAYER_REGEN_DISABLED")
    expect({ D:GetRows()[1]:IsShown(), D:GetRows()[1].secure:IsShown() }).toEqual({ false, false })
    ctl.Fire("PLAYER_REGEN_ENABLED")
    ctl.Advance(1)
    expect(D:GetRows()[1]:IsShown()).toBe(true)
    line = 197 -- Tailoring
    ctl.Fire("TRADE_SKILL_LIST_UPDATE")
    ctl.Advance(1)
    expect({ D:GetFrame():IsShown(), D:GetRows()[1]:IsShown() }).toEqual({ false, false })
    line = 333
    ctl.Fire("TRADE_SKILL_LIST_UPDATE")
    ctl.Advance(1)
    expect(D:GetFrame():IsShown()).toBe(true)
    window:Hide()
    ctl.Advance(1)
    expect({ D:GetFrame():IsShown(), D:GetRows()[1]:IsShown() }).toEqual({ false, false })
  end)

  it("stays away after ×, until the window opens again", function()
    openWindow()
    local frame = D:GetFrame()
    frame.close:GetScript("OnClick")(frame.close, "LeftButton")
    ctl.Fire("BAG_UPDATE_DELAYED")
    ctl.Advance(1)
    expect(frame:IsShown()).toBe(false)
    window:Hide()
    openWindow()
    expect(frame:IsShown()).toBe(true)
    ns.DB:Set("modules.Professions.deWindow.enabled", false)
    ctl.Advance(1)
    expect({ D:IsWatching(), frame:IsShown() }).toEqual({ false, false })
    expect(ctl.errors).toEqual({})
  end)
end)

describe("Secure buttons are placed, never anchored (user report 2026-11-26)", function()
  local B = ns.UI.Button

  it("places a button over a region on UIParent, at the region's scale", function()
    local region = ctl.CreateFrame("Frame", nil, env.UIParent)
    region.GetLeft = function() return 100 end
    region.GetTop = function() return 500 end
    region.GetEffectiveScale = function() return 0.8 end
    region:SetSize(200, 30)
    env.UIParent.GetEffectiveScale = function() return 1 end
    local b = B:CreateSecureOver("CraftBuddyTestOver")
    expect(B.PlaceOver(b, region)).toBe(true)
    local point, rel, relPoint, x, y = b:GetPoint(1)
    expect({ point, rel == env.UIParent, relPoint, x, y, b:GetScale(), b:GetWidth() }).toEqual({ "TOPLEFT", true, "BOTTOMLEFT", 100, 500, 0.8, 200 })
    expect(B.PlaceOver(b, ctl.CreateFrame("Frame"))).toBe(false) -- no place on the screen yet
  end)

  it("anchors a macro button's slot, not the button, and puts the buttons away when combat starts", function()
    local owner = ctl.CreateFrame("Frame", nil, env.UIParent)
    owner:Show()
    local b = B:CreateMacro(owner, { name = "CraftBuddyTestMacro", textKey = "DE_BUTTON_NONE" })
    b:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, -10)
    expect({ b:GetNumPoints(), b.slot:GetNumPoints(), select(2, b.slot:GetPoint(1)) == owner }).toEqual({ 0, 1, true })
    b:SetWanted(true)
    expect(b:IsShown()).toBe(true)
    ctl.Fire("PLAYER_REGEN_DISABLED")
    expect(b:IsShown()).toBe(false)
    ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(b:IsShown()).toBe(true)
  end)

  it("lays the panel out beside the window before the skill-up guide was ever made", function()
    window.GetRight = function() return 800 end
    window.GetEffectiveScale = function() return 1 end
    expect(P.Guide:GetFrame()).toBeNil()
    expect(P.Guide.TabsOut(window, ctl.CreateFrame("Frame"))).toBe(0) -- the guide's frame is nil: no error
    window.GetRight = nil
  end)
end)
