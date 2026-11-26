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

describe("Disenchant tab", function()
  local C = ns.Compat
  local saved = {}
  local function stub(name, fn) saved[name] = saved[name] or C[name]; C[name] = fn end
  local BAG = { { itemID = 11, quality = 2, bag = 0, slot = 3 }, { itemID = 12, quality = 2, bag = 1, slot = 5 } }

  it("lists the bag's gear, puts a right-clicked one under the rest and back, and shows the bag item's tooltip", function()
    stub("GetBagItems", function() return BAG end)
    stub("GetItemClass", function() return 4 end)
    stub("GetItemDisplay", function(id) return "Item " .. id, 2, 134400 end)
    stub("InCombat", function() return false end)
    MF:Open("Prof:ENCHANTING")
    ctl.Advance(1)
    local page = P.ProfPage:GetPage("ENCHANTING")
    page:SelectTab("disenchant")
    ctl.Advance(1)
    local view = page:GetTabFrame("disenchant")
    view:Relayout()
    expect({ #view.list, #view.ignoredList, view.ignoredTitle:IsShown() }).toEqual({ 2, 0, false })
    -- the secure button sits over the whole window, in its strata (user report 2026-11-26: under it, a click did nothing)
    local window = view
    while window:GetParent() and window:GetParent() ~= env.UIParent do window = window:GetParent() end
    -- it casts Disenchant on the next item's bag slot (type spell with a target, user report 2026-11-26)
    expect({ view.button:GetAttribute("type"), view.button:GetAttribute("target-bag"), view.button:GetAttribute("target-slot") })
      .toEqual({ "spell", 0, 3 })
    -- drawn by CraftBuddy's own button (the secure one drawn itself showed dim in game), the secure one over it
    expect({ view.button.target == view.go, view.go.label:GetText(), view.button:GetNumPoints() })
      .toEqual({ true, "Disenchant Item 11", 0 })
    view.button:GetScript("OnUpdate")(view.button, 0)
    expect({ view.button:GetFrameStrata() == window:GetFrameStrata(),
      view.button:GetFrameLevel() >= window:GetFrameLevel() + 100 }).toEqual({ true, true })
    -- a row: a left click disenchants it (user request 2026-11-26), a right click keeps it out
    local row = view.rows[1]
    local secure = row.secure
    expect({ secure.target == row, secure:GetAttribute("type1"), secure:GetAttribute("type"), secure:GetAttribute("target-bag"),
      secure:GetAttribute("target-slot"), secure.clip == view.area }).toEqual({ true, "spell", nil, 0, 3, true })
    expect(view.rows[2].secure:GetAttribute("target-slot")).toBe(5)
    -- right-click: kept out, listed under the rest, dimmed
    secure:GetScript("PostClick")(secure, "RightButton", false)
    expect({ #view.list, view.list[1].itemID, #view.ignoredList, view.ignoredList[1].itemID, view.ignoredTitle:IsShown() })
      .toEqual({ 1, 12, 1, 11, true })
    expect(view.ignoredTitle:GetText()).toBe("KEPT OUT · 1")
    local kept = view.rows[2]
    expect({ kept.ignored, kept:IsShown(), kept:GetAlpha() < 1, kept.secure == nil or kept.secure.target == nil })
      .toEqual({ true, true, true, true }) -- a kept-out row has no secure button over it: its own right-click puts it back
    -- the hover: the game's tooltip of that bag slot under CraftBuddy's
    local shown
    local real = ns.UI.Tooltip.ShowItemUnder
    ns.UI.Tooltip.ShowItemUnder = function(_, id, _, at) shown = { id, at and at.bag, at and at.slot } end
    kept:GetScript("OnEnter")(kept)
    ns.UI.Tooltip.ShowItemUnder = real
    expect(shown).toEqual({ 11, 0, 3 })
    -- right-click again: back in the list
    kept:GetScript("OnClick")(kept, "RightButton")
    expect({ #view.list, #view.ignoredList, view.ignoredTitle:IsShown() }).toEqual({ 2, 0, false })
    for name, fn in pairs(saved) do C[name] = fn end
  end)
end)
