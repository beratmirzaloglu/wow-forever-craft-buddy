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
    expect(rows[3]:GetAttribute("macrotext")).toBe("/cast Disenchant\n/use 0 3")
    expect(frame.note:GetText()).toBe("2 more on the Enchanting page's Disenchant tab")
    -- over the panel, in its strata
    expect({ rows[1]:GetFrameStrata() == frame:GetFrameStrata(), rows[1]:GetFrameLevel() >= frame:GetFrameLevel() + 100 }).toEqual({ true, true })
    -- the hover: CraftBuddy's line and the bag item's own tooltip under it
    local shown
    local real = ns.UI.Tooltip.ShowItemUnder
    ns.UI.Tooltip.ShowItemUnder = function(_, id, _, at) shown = { id, at.bag, at.slot } end
    rows[2]:GetScript("OnEnter")(rows[2])
    ns.UI.Tooltip.ShowItemUnder = real
    expect(shown).toEqual({ 102, 0, 2 })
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
    expect(D:GetRows()[1]:IsShown()).toBe(false)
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
