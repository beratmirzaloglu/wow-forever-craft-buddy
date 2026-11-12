-- Modules/InfoBar/Page (P12-8, docs/16-FEATURE-INFOBAR.md "Sayfa"): the bar card's switch shows the
-- bar and unlocks the other cards; elements switched and ordered in the sortable list; lock, scale,
-- background, reset position, element options and both languages.

local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  GetMoney = function() return 12345 end,
  GetCoinTextureString = function(c) return c .. "c" end,
  GetInventoryItemDurability = function(slot) if slot == 1 then return 30, 40 end end,
  GetNetStats = function() return 0, 0, 45, 158 end,
  GetFramerate = function() return 60 end,
} })
local MF = ns.UI.MainFrame
local InfoBar = ns.Modules.InfoBar
local M, Bar = InfoBar.Module, InfoBar.Bar

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function settle() ctl.Advance(0) end

local function row(card, labelKey)
  for _, r in ipairs(card.rows) do
    if r.def.labelKey == labelKey then return r end
  end
end

local function list(page)
  return page:GetCard("elements").rows[1].custom
end

describe("Info Bar page", function()
  local page, barCard, options

  it("is a UTILITY page: three cards, the bar off, its elements and options locked", function()
    MF:Open("InfoBar")
    page = InfoBar.Page:GetFrame()
    barCard, options = page:GetCard("bar"), page:GetCard("options")
    expect({ page.title:GetText(), page.subtitle:GetText() })
      .toEqual({ "Info Bar", "Coordinates, gold, durability, latency and FPS in one line" })
    expect({ barCard.headTitle:GetText(), barCard.headDesc:GetText(), page:GetCard("elements").overline:GetText(), options.overline:GetText() })
      .toEqual({ "Bar", "Coordinates, gold, durability, latency and FPS in one line on your screen.", "ELEMENTS", "ELEMENT OPTIONS" })
    expect({ barCard.switch:GetChecked(), Bar:IsShown(), list(page):IsEnabled(), InfoBar.Page:GetPreview().locked })
      .toEqual({ false, false, false, true })
    expect(row(options, "INFOBAR_GOLD_ONLY").label.craftbuddyToken).toBe("text.muted")
    expect(ns.UI.Sidebar:GetSelected()).toBe("InfoBar")
  end)

  it("shows the bar with its switch and unlocks the other cards", function()
    barCard.switch:SetChecked(true)
    settle()
    expect({ M.db.bar.enabled, Bar:IsShown(), list(page):IsEnabled() }).toEqual({ true, true, true })
    expect(row(options, "INFOBAR_GOLD_ONLY").label.craftbuddyToken).toBe("text.primary")
  end)

  it("switches and orders the elements in the list, and the bar follows", function()
    local l = list(page)
    local labels = {}
    for i, r in ipairs(l.rows) do if r:IsShown() then labels[i] = r.label:GetText() end end
    expect(labels).toEqual({ "Coordinates", "Gold", "Durability", "Bag space", "Latency", "FPS", "Clock", "Experience", "Supplies", "Hearthstone", "Profession", "Next cooldown" })
    fire(l:GetRow("coords").toggle, "OnClick")
    fire(l:GetRow("fps").up, "OnClick", "LeftButton")
    settle()
    expect(M:ShownElements()).toEqual({ "money", "durability", "fps", "latency", "xp" })
    expect(Bar:GetElement("coords"):IsShown()).toBe(false)
    expect({ l:GetRow("coords").toggle:GetChecked(), l:GetRow("fps").up:IsEnabled() }).toEqual({ false, true })
  end)

  it("previews the bar on top: live values, drag to reorder, click to hide, + to show (P23-16)", function()
    local p = InfoBar.Page:GetPreview()
    local function chips()
      local out = {}
      for i, id in ipairs(p.order) do out[i] = id .. "=" .. p:GetChip(id).value:GetText() end
      return out
    end
    local function offs()
      local out = {}
      for i, id in ipairs(p.hidden) do out[i] = p:GetOff(id).label:GetText() end
      return out
    end
    expect({ page:GetCard("preview").overline:GetText(), p.locked, p.hint:GetText() })
      .toEqual({ "PREVIEW", false, "Drag to reorder · click to hide or show" })
    expect(chips()).toEqual({ "money=12345c", "durability=75%", "fps=60 fps", "latency=158 ms", "xp=" .. p:GetChip("xp").value:GetText() })
    expect(offs()).toEqual({ "+ Coordinates", "+ Bag space", "+ Clock", "+ Supplies", "+ Hearthstone", "+ Profession", "+ Next cooldown" })
    local tip = p:GetChip("fps").craftbuddyTooltip(p:GetChip("fps"))
    expect({ tip[1][1], tip[2][1] }).toEqual({ "FPS", "Drag: move · Click: hide" })
    -- drag Experience in front of Gold
    for i, id in ipairs({ "money", "durability", "fps", "latency" }) do
      local chip = p:GetChip(id)
      chip.GetCenter = function() return i * 50, 300 end
    end
    p.GetEffectiveScale = function() return 1 end
    env.GetCursorPosition = function() return 20, 302 end
    fire(p:GetChip("xp"), "OnDragStart")
    expect({ p.dragging, p:GetChip("xp"):GetAlpha() }).toEqual({ "xp", 0.4 })
    p:GetScript("OnUpdate")(p, 0)
    expect({ p.indicator:IsShown(), select(2, p.indicator:GetPoint(1)) == p:GetChip("money") }).toEqual({ true, true })
    fire(p:GetChip("xp"), "OnDragStop")
    fire(p:GetChip("xp"), "OnClick", "LeftButton") -- the drop's own click does nothing
    settle()
    expect(M:ShownElements()).toEqual({ "xp", "money", "durability", "fps", "latency" })
    expect({ p.order[1], p.indicator:IsShown(), p:GetScript("OnUpdate") }).toEqual({ "xp", false, nil })
    expect(Bar:GetElement("xp"):IsShown()).toBe(true)
    -- click hides, + shows
    fire(p:GetChip("fps"), "OnClick", "LeftButton")
    fire(p:GetOff("bags"), "OnClick", "LeftButton")
    settle()
    expect(M:ShownElements()).toEqual({ "xp", "money", "durability", "bags", "latency" })
    expect(list(page):GetRow("fps").toggle:GetChecked()).toBe(false)
    expect(InfoBar.Page:IsTicking()).toBe(true)
    MF:Open("Quests")
    expect(InfoBar.Page:IsTicking()).toBe(false)
    MF:Open("InfoBar")
    expect(InfoBar.Page:IsTicking()).toBe(true)
  end)

  it("writes lock, scale, background, combat and the element options", function()
    fire(row(barCard, "INFOBAR_LOCK").control, "OnClick")
    fire(row(barCard, "INFOBAR_SCALE").control.slider, "OnValueChanged", 121)
    fire(row(barCard, "INFOBAR_BACKGROUND").control.slider, "OnValueChanged", 40)
    fire(row(barCard, "INFOBAR_HIDE_IN_COMBAT").control, "OnClick")
    fire(row(options, "INFOBAR_ELEMENT_DURABILITY").control.segments[2], "OnClick")
    fire(row(options, "INFOBAR_GOLD_ONLY").control, "OnClick")
    fire(row(options, "INFOBAR_CLOCK_24").control, "OnClick")
    settle()
    expect({ M.db.place.locked, M.db.bar.scale, M.db.bar.background, M.db.bar.hideInCombat })
      .toEqual({ true, 1.2, 40, true })
    expect({ M.db.durabilityMode, M.db.moneyGoldOnly, M.db.clock24 }).toEqual({ "lowest", true, false })
    expect({ Bar:GetFrame():GetScale(), Bar:GetElement("durability").value:GetText() }).toEqual({ 1.2, "75%" })
  end)

  it("puts the bar back at the top centre", function()
    local frame = Bar:GetFrame()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", env.UIParent, "BOTTOMLEFT", 10, 20)
    fire(frame, "OnDragStop")
    M.db.place.x, M.db.place.y = 10, 20
    fire(row(barCard, "INFOBAR_RESET_PLACE").control, "OnClick", "LeftButton")
    expect({ M.db.place.point, M.db.place.x, M.db.place.y, M.db.place.locked }).toEqual({ "TOP", 0, -4, true })
    expect({ frame:GetPoint(1) }).toEqual({ "TOP", env.UIParent, "TOP", 0, -4 })
  end)

  it("names an addon with a similar bar, once it is loaded", function()
    local other = row(barCard, "CONV_OTHER_ADDON")
    expect(other:IsShown()).toBe(false)
    ctl.loadedAddons.EllesmereUIDataBars = true
    ctl.Fire("ADDON_LOADED", "EllesmereUIDataBars")
    settle()
    expect({ other:IsShown(), other.desc:GetText() }).toEqual({ true,
      "EllesmereUI Data Bars shows a similar bar. Both work side by side: hide one if you see the same values twice." })
    ctl.loadedAddons.EllesmereUIDataBars = nil
    ctl.Fire("ADDON_LOADED", "Other")
    settle()
  end)

  it("writes everything in Turkish at once", function()
    ns.Locale:Set("trTR")
    settle()
    expect({ page.title:GetText(), barCard.headTitle:GetText(), options.overline:GetText(), list(page):GetRow("money").label:GetText() })
      .toEqual({ "Bilgi çubuğu", "Çubuk", "ÖĞE SEÇENEKLERİ", "Para" })
    ns.Locale:Set("enUS")
    settle()
    expect(ctl.errors).toEqual({})
  end)
end)
