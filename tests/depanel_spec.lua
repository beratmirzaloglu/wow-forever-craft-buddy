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
    expect({ secure:GetAttribute("type1"), secure:GetAttribute("type"), secure:GetAttribute("spell"), secure:GetAttribute("target-bag"),
      secure:GetAttribute("target-slot"), secure:GetAttribute("macrotext") }).toEqual({ "spell", nil, "Disenchant", 0, 3, nil })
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

  it("puts a button over a window that raises itself one strata up (user report 2026-11-27: the tab took no click)", function()
    local win = ctl.CreateFrame("Frame", nil, env.UIParent)
    win.GetFrameStrata = function() return "HIGH" end
    local inner = ctl.CreateFrame("Frame", nil, ctl.CreateFrame("Frame", nil, win))
    expect({ B.MacroLayer(inner) }).toEqual({ "HIGH", 101 }) -- a plain window: its strata, over its levels
    win.IsToplevel = function() return true end
    expect({ B.MacroLayer(inner) }).toEqual({ "DIALOG", 1 }) -- CraftBuddy's window raises itself when clicked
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

describe("Upgrades on the disenchant lists (user request 2026-11-26)", function()
  local U = ns.Services.Upgrades
  local saved = { Resolve = U.Resolve, Amount = U.Amount, Ask = U.Ask, Name = U.Name }
  local answers = {}

  it("marks Pawn's upgrades, puts them last, and lets only Shift + click disenchant them", function()
    U.Resolve = function() return "pawn" end
    U.Name = function() return "Pawn" end
    U.Amount = function(_, _, link) return answers[link] and answers[link].pct or 0 end
    U.Ask = function(_, _, link) if answers[link] then return answers[link].up end return false end
    for i, item in ipairs(BAG) do item.link = "link" .. i end
    answers.link1 = { up = true, pct = 12 }
    answers.link2 = { up = nil, pct = nil } -- Pawn has not answered yet
    ns.DB:Set("modules.Professions.deWindow.enabled", true)
    ctl.Advance(1)
    openWindow()
    local list = D:GetList()
    expect({ list[1].itemID, list[1].up, list[#list - 1].itemID, list[#list].itemID }).toEqual({ 103, false, 101, 102 })
    expect({ list[#list - 1].up, list[#list - 1].pct, list[#list].up }).toEqual({ true, 12, nil })
    -- a plain item: a click; an upgrade (or no answer yet) is only shown when it fits, so check the arming itself
    local rows = D:GetRows()
    expect({ rows[1].secure:GetAttribute("type1"), rows[1].secure:GetAttribute("shift-type1") }).toEqual({ "spell", nil })
    local probe = ctl.CreateFrame("Button")
    P.Disenchant.Arm(probe, list[#list - 1], true)
    expect({ probe:GetAttribute("type1"), probe:GetAttribute("shift-type1"), probe:GetAttribute("target-bag") }).toEqual({ nil, "spell", 0 })
    P.Disenchant.Arm(probe, list[#list], true)
    expect(probe:GetAttribute("shift-type1")).toBe("spell")
    -- the words: green "upgrade +12%" after the name, and the tooltip says Shift
    expect(P.Disenchant.UpgradeText(list[#list - 1])).toContain("upgrade +12%")
    expect(P.Disenchant.UpgradeTip(list[#list - 1])[1]).toBe("Pawn calls it an upgrade: only Shift + click disenchants it.")
    expect(P.Disenchant.NextSafe(list).itemID).toBe(103) -- the tab's big button never takes an upgrade
    for k, v in pairs(saved) do U[k] = v end
    for _, item in ipairs(BAG) do item.link = nil end
    window:Hide()
    ctl.Advance(1)
    ns.DB:Set("modules.Professions.deWindow.enabled", false)
    ctl.Advance(1)
  end)

  it("marks nothing when there is no upgrade source", function()
    local list = { { itemID = 1, bag = 0, slot = 1 } }
    P.Disenchant.MarkUpgrades(list, P.Disenchant.UpgradeOf)
    expect({ list[1].up, P.Disenchant.NextSafe(list).itemID }).toEqual({ false, 1 })
  end)
end)
