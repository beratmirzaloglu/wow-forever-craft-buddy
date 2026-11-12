-- UI/Shell/CardPage (P23-2, P23-3, 25 §4.1, §4.2): a page of setting cards under a header that stays put,
-- section headings and chips, the thumb, the title left out inside a hub, and Reveal for the search.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local CardPage, Theme = ns.UI.CardPage, ns.UI.Theme

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function group(id, section, extra)
  local g = { id = id, titleKey = "CONV_REPAIR_TITLE", section = section, rows = {
    { type = "toggle", labelKey = "CONV_SUMMARY", get = function() return true end, set = function() end },
  } }
  for k, v in pairs(extra or {}) do g[k] = v end
  return g
end

local function page(groups, parent)
  parent = parent or env.CreateFrame("Frame", nil, env.UIParent)
  return CardPage:Create(parent, { titleKey = "MODULE_CONVENIENCES_TITLE", subtitleKey = "CONV_SUBTITLE", groups = groups })
end

describe("CardPage", function()
  it("keeps the title and subtitle in a header above the scrolling cards", function()
    local p = page({ group("a"), group("b") })
    expect({ p.title:GetText(), p.title:IsShown(), p.subtitle:GetText(), p.scroll:GetObjectType() })
      .toEqual({ "Conveniences", true, "CraftBuddy handles it at vendors, when you loot and when someone asks", "ScrollFrame" })
    expect({ p.header:GetHeight(), select(5, p.scroll:GetPoint(1)) }).toEqual({ 12 + Theme.space[1] + 12, -(28 + Theme.space[4]) })
    expect({ p.chips, #p.sectionTops }).toEqual({ nil, 0 }) -- no sections, no chips
    expect({ select(5, p:GetCard("b"):GetPoint(1)) }).toEqual({ -(p:GetCard("a"):GetHeight() + Theme.space[3]) })
  end)

  it("puts a heading over each section's first card and a chip per section", function()
    local p = page({ group("a", "CONV_SECTION_VENDOR"), group("b", "CONV_SECTION_VENDOR"), group("c", "CONV_SECTION_LOOT") })
    local vendor, loot = p.sectionHeaders.CONV_SECTION_VENDOR, p.sectionHeaders.CONV_SECTION_LOOT
    expect({ vendor.label:GetText(), loot.label:GetText(), #p.sectionTops, p.sectionTops[1].top }).toEqual({ "AT VENDORS", "LOOT", 2, 0 })
    local heading = Theme.size.listHeader + Theme.space[1]
    expect({ select(5, p:GetCard("a"):GetPoint(1)) }).toEqual({ -heading })
    local cardH = p:GetCard("a"):GetHeight()
    local lootTop = heading + 2 * (cardH + Theme.space[3]) + Theme.space[1]
    expect({ p.sectionTops[2].top, select(5, p:GetCard("c"):GetPoint(1)) }).toEqual({ lootTop, -(lootTop + heading) })
    expect({ p.chips:IsShown(), #p.chips.segments, p.chips.segments[2].label:GetText(), p.currentSection })
      .toEqual({ true, 2, "Loot", "CONV_SECTION_VENDOR" })
    expect(p.header:GetHeight()).toBe(12 + Theme.space[1] + 12 + Theme.space[3] + p.chips:GetHeight())
  end)

  it("follows the scrolling with its chips, and a clicked chip stays chosen until the wheel turns", function()
    local p = page({ group("a", "CONV_SECTION_VENDOR"), group("c", "CONV_SECTION_LOOT") })
    local offset, range = 0, 500
    p.scroll.GetVerticalScroll = function() return offset end
    p.scroll.GetVerticalScrollRange = function() return range end
    p.scroll.SetVerticalScroll = function(_, y) offset = y end
    p.scroll.GetHeight = function() return 300 end
    fire(p.chips.segments[2], "OnClick")
    expect({ offset, p.currentSection, p.shade:IsShown(), p.indicator.thumb:IsShown() })
      .toEqual({ p.sectionTops[2].top, "CONV_SECTION_LOOT", true, true })
    fire(p.scroll, "OnMouseWheel", 1) -- up 40 px: back in the first section
    expect({ offset, p.currentSection }).toEqual({ p.sectionTops[2].top - 40, "CONV_SECTION_VENDOR" })
    fire(p.scroll, "OnMouseWheel", 100)
    expect({ offset, p.shade:IsShown() }).toEqual({ 0, false })
  end)

  it("leaves the title out inside a hub", function()
    local parent = env.CreateFrame("Frame", nil, env.UIParent)
    parent.craftbuddyEmbedded = true
    local p = page({ group("a") }, parent)
    expect({ p.embedded, p.title:IsShown(), p.title:GetText(), p.header:GetHeight() }).toEqual({ true, false, "Conveniences", 12 })
  end)

  it("reveals a row for the search: scrolls to its card and lights the row up for a moment", function()
    local p = page({ group("a", "CONV_SECTION_VENDOR"), group("c", "CONV_SECTION_LOOT") })
    local offset = 0
    p.scroll.GetVerticalScrollRange = function() return 1000 end
    p.scroll.SetVerticalScroll = function(_, y) offset = y end
    expect(p:Reveal("c", "CONV_SUMMARY")).toBe(true)
    local row = p:GetCard("c").rows[1]
    expect({ offset, row.craftbuddyFlash:IsShown(), row.craftbuddyFlash.craftbuddyToken })
      .toEqual({ -select(5, p:GetCard("c"):GetPoint(1)) - Theme.space[2], true, "accent.soft" })
    ctl.Advance(CardPage.FLASH + 1)
    expect(row.craftbuddyFlash:IsShown()).toBe(false)
    expect({ p:Reveal("nope"), p:FindRow("a"), p:FindRow("a", "NOPE") }).toEqual({ false, p:GetCard("a"), p:GetCard("a") })
    expect(ctl.errors).toEqual({})
  end)
end)

describe("Widgets.ScrollIndicator", function()
  it("sizes and places a thumb for the part shown, hidden while everything fits", function()
    local frame = env.CreateFrame("Frame", nil, env.UIParent)
    local ind = ns.UI.Widgets.ScrollIndicator(frame)
    ind:Update(0, 0, 300)
    expect(ind.thumb:IsShown()).toBe(false)
    ind:Update(150, 300, 300) -- half way through twice the height
    expect({ ind.thumb:IsShown(), ind.thumb:GetHeight(), select(5, ind.thumb:GetPoint(1)) }).toEqual({ true, 150, -75 })
  end)
end)
