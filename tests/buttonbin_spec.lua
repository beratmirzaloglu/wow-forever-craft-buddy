-- UI/Integrations/ButtonBin (ADR-076): one minimap button holds the LibDBIcon buttons; theirs are only hidden while it
-- is on and shown again after, unless their own setting hides them; nothing runs while it is off.

local function fakeButton(name, hide)
  local b = { shown = true, db = { hide = hide }, dataObject = { icon = "Interface\\Icons\\" .. name, OnClick = function() end } }
  function b:Hide() self.shown = false end
  function b:Show() self.shown = true end
  function b:IsShown() return self.shown end
  function b:HookScript(_, fn) self.onShow = fn end
  return b
end

local objects = { Bagnon = fakeButton("Bagnon"), Questie = fakeButton("Questie"), Hidden = fakeButton("Hidden", true) }
-- LibDBIcon's Hide and Show as the library has them (an addon hides its own button from its settings).
local lib = { objects = objects }
function lib:Hide(name) if self.objects[name] then self.objects[name]:Hide() end end
function lib:Show(name)
  local b = self.objects[name]
  if b then
    b:Show()
    if b.onShow then b.onShow(b) end
  end
end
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

describe("ButtonBin: choosing the buttons", function()
  local function shownNames()
    local out = {}
    for _, c in ipairs(Bin:GetFlyout().cells) do if c:IsShown() then out[#out + 1] = c.entry.name end end
    return out
  end

  it("keeps a chosen button on the minimap and the rest in the group", function()
    ns.DB:Set("settings.buttonBin.enabled", true)
    Bin:Choose(true)
    expect({ Bin:IsChoosing(), Bin:GetFlyout():IsShown() }).toEqual({ true, true })
    local names = shownNames()
    expect(names[#names]).toBe("Questie")
    local questie
    for _, c in ipairs(Bin:GetFlyout().cells) do if c:IsShown() and c.entry.name == "Questie" then questie = c end end
    questie:GetScript("OnClick")(questie, "LeftButton")
    expect({ Bin.Holds("Questie"), objects.Questie.shown, objects.Bagnon.shown }).toEqual({ false, true, false })
    expect({ Bin:IsChoosing(), Bin:GetFlyout():IsShown(), questie.check:IsShown() }).toEqual({ true, true, false })
    Bin:Choose(false)
    local after = shownNames()
    for _, n in ipairs(after) do expect(n ~= "Questie").toBe(true) end
    Bin:Close()
    expect(Bin:IsChoosing()).toBe(false)
  end)

  it("puts it back in the group, and gives every button back when turned off", function()
    Bin:SetHeld("Questie", true)
    expect({ Bin.Holds("Questie"), objects.Questie.shown }).toEqual({ true, false })
    Bin:SetHeld("Questie", false)
    ns.DB:Set("settings.buttonBin.enabled", false)
    expect({ objects.Questie.shown, objects.Bagnon.shown }).toEqual({ true, true })
    expect(ctl.errors).toEqual({})
  end)
end)

describe("ButtonBin: buttons their own addon hides", function()
  local function shownNames()
    local out = {}
    for _, c in ipairs(Bin:GetFlyout().cells) do if c:IsShown() then out[#out + 1] = c.entry.name end end
    return table.concat(out, ",")
  end

  it("leaves a LibDBIcon button its addon hides out of the grid at once, and takes it back when shown", function()
    Bin:SetHeld("Questie", true)
    ns.DB:Set("settings.buttonBin.enabled", true)
    Bin:Open()
    expect(shownNames()).toBe("CraftBuddy,Bagnon,Questie")
    lib:Hide("Bagnon") -- the addon's own setting, the grid open
    ctl.Advance(0)
    expect(shownNames()).toBe("CraftBuddy,Questie")
    lib:Show("Bagnon")
    ctl.Advance(0)
    expect({ shownNames(), objects.Bagnon.shown }).toEqual({ "CraftBuddy,Bagnon,Questie", false })
    objects.Questie.db.hide = true -- an addon that only writes its setting: the grid's next draw leaves it out
    Bin:Close()
    Bin:Open()
    expect(shownNames()).toBe("CraftBuddy,Bagnon")
    objects.Questie.db.hide = nil
    Bin:Close()
    ns.DB:Set("settings.buttonBin.enabled", false)
    expect({ objects.Bagnon.shown, objects.Questie.shown }).toEqual({ true, true })
    expect(ctl.errors).toEqual({})
  end)

  it("does not show a LibDBIcon button its addon hid while it was in the group when the group is turned off", function()
    ns.DB:Set("settings.buttonBin.enabled", true)
    lib:Hide("Bagnon")
    ns.DB:Set("settings.buttonBin.enabled", false)
    expect({ objects.Bagnon.shown, objects.Questie.shown }).toEqual({ false, true })
    objects.Bagnon:Show()
    expect(ctl.errors).toEqual({})
  end)
end)

describe("ButtonBin: other addons' own buttons", function()
  it("tells an addon's own minimap button from Blizzard's parts and map pins", function()
    local B = Bin
    expect({ B.IsLoose("BuffGlowMinimapButton", 31, 31, true), B.IsLoose("GearQuest_MinimapButton", 32, 32, true),
      B.IsLoose("MiniMapTrackingButton", 32, 32, true), B.IsLoose("GameTimeFrame", 32, 32, true),
      B.IsLoose("GatherMatePin12", 12, 12, true), B.IsLoose("QuestieFrame42", 16, 16, true),
      B.IsLoose("SomeAddonButton", 31, 31, false), B.IsLoose("BigFrame", 200, 200, true), B.IsLoose(nil, 31, 31, true) })
      .toEqual({ true, true, false, false, false, false, false, false, false })
    expect({ B.LooseName("BuffGlowMinimapButton"), B.LooseName("GearQuest_MinimapButton"), B.LooseName("Foo-Button"),
      B.LooseName("Button") }).toEqual({ "BuffGlow", "GearQuest", "Foo", "Button" })
  end)

  it("holds them too, clicks them as their own, and gives them back", function()
    local own = ctl.CreateFrame("Button", "BuffGlowMinimapButton", minimap)
    own:SetSize(31, 31)
    local clicked
    own:SetScript("OnClick", function(_, b) clicked = b end)
    own.Click = function(self, b) self:GetScript("OnClick")(self, b) end
    own:Show()
    ns.DB:Set("settings.buttonBin.enabled", true)
    expect(own:IsShown()).toBe(false)
    Bin:Open()
    local cell
    for _, c in ipairs(Bin:GetFlyout().cells) do if c:IsShown() and c.entry.name == "BuffGlow" then cell = c end end
    cell:GetScript("OnClick")(cell, "RightButton")
    expect(clicked).toBe("RightButton")
    Bin:SetHeld("BuffGlowMinimapButton", false)
    expect(own:IsShown()).toBe(true)
    Bin:SetHeld("BuffGlowMinimapButton", true)
    expect(own:IsShown()).toBe(false)
    -- Its addon hides it (its own setting): out of the open grid at once, and still hidden when the bin is off.
    Bin:Open()
    own:Hide()
    ctl.Advance(0)
    local names = {}
    for _, c in ipairs(Bin:GetFlyout().cells) do if c:IsShown() then names[#names + 1] = c.entry.name end end
    for _, n in ipairs(names) do expect(n ~= "BuffGlow").toBe(true) end
    Bin:Close()
    ns.DB:Set("settings.buttonBin.enabled", false)
    expect(own:IsShown()).toBe(false)
    own:Show()
    expect(ctl.errors).toEqual({})
  end)
end)
