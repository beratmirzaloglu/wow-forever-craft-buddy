-- UI/Shell/SettingRows (P11-4, P23-2 … P23-5, docs/04-UI-UX.md §4.7, 25 §4): the rows and cards the
-- Settings page is made of, shared with module pages, the card header switch that dims and locks a
-- card's rows, feature cards that fold while off, two-line descriptions, the notice band and the link
-- row. The Settings page itself keeps its behaviour (tests/settings_spec.lua).

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local Rows, Theme = ns.UI.SettingRows, ns.UI.Theme

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function parent()
  return env.CreateFrame("Frame", nil, env.UIParent)
end

-- A settings-like group: a switch in the header, a toggle, a segmented with one option ruled out,
-- a button and a value. state holds every value.
local function group(state, extra)
  local g = {
    id = "demo", titleKey = "CONV_REPAIR_TITLE",
    switch = { get = function() return state.on end, set = function(on) state.on = on end },
    rows = {
      { type = "toggle", labelKey = "CONV_SUMMARY", get = function() return state.summary end, set = function(v) state.summary = v end },
      { type = "segmented", labelKey = "CONV_REPAIR_SOURCE",
        options = { { value = "a", text = "A" }, { value = "b", text = "B" }, { value = "c", text = "C" } },
        get = function() return state.source end, set = function(v) state.source = v end,
        optionEnabled = function(value)
          if value == "c" then return false, "SETTING_TOMTOM_MISSING" end
          return true
        end },
      { type = "segmented", labelKey = "SETTING_PINS_COUNT",
        options = { { value = 1, text = "1" }, { value = 2, text = "2" } },
        get = function() return 1 end, set = function() end },
      { type = "button", labelKey = "SETTING_EXPORT", buttonKey = "ACTION_EXPORT", onClick = function() state.clicked = true end },
      { type = "value", labelKey = "SETTING_VERSION", value = function() return "1.0" end },
    },
  }
  for k, v in pairs(extra or {}) do g[k] = v end
  return g
end

local function disabledOptions(row)
  local out = {}
  for _, seg in ipairs(row.control.segments) do out[#out + 1] = seg.option.disabled == true end
  return out
end

describe("SettingRows cards", function()
  it("builds a plain card like the Settings page always had", function()
    local card = Rows:CreateCard(parent(), { id = "plain", titleKey = "SETTINGS_ABOUT", rows = {
      { type = "value", labelKey = "SETTING_VERSION", value = function() return ns.version end },
    } })
    expect(Rows:LayoutCard(card)).toBe(true)
    local pad = Theme.space[3]
    expect({ card.switch, card.overline:GetText(), card:GetHeight() })
      .toEqual({ nil, "ABOUT", pad + 12 + Theme.space[2] + Theme.size.settingRow + pad })
    expect({ card.overline:GetPoint(1) }).toEqual({ "TOPLEFT", card, "TOPLEFT", pad, -pad })
    expect(card.rows[1].control:GetText()).toBe(ns.version)
  end)

  it("puts a switch in the header, the overline centred on the taller line", function()
    local state = { on = true, source = "a" }
    local card = Rows:CreateCard(parent(), group(state))
    Rows:LayoutCard(card)
    local pad, line = Theme.space[3], Theme.size.toggleHeight
    local middle = -(pad + line / 2)
    expect({ card.switch:GetParent(), card.switch:GetChecked() }).toEqual({ card, true })
    expect({ card.switch:GetPoint(1) }).toEqual({ "RIGHT", card, "TOPRIGHT", -pad, middle })
    expect({ card.overline:GetPoint(1) }).toEqual({ "LEFT", card, "TOPLEFT", pad, middle })
    expect({ card.body:GetPoint(1) }).toEqual({ "TOPLEFT", card, "TOPLEFT", pad, -(pad + line + Theme.space[2]) })
  end)

  it("dims and locks every row while the switch is off, and gives them back when it is on", function()
    local state = { on = true, summary = true, source = "a" }
    local card = Rows:CreateCard(parent(), group(state))
    Rows:LayoutCard(card)
    local toggle, source, count, button = card.rows[1], card.rows[2], card.rows[3], card.rows[4]
    expect({ toggle.control:IsEnabled(), toggle.label.craftbuddyToken, disabledOptions(source), disabledOptions(count), button.control:IsEnabled() })
      .toEqual({ true, "text.primary", { false, false, true }, { false, false }, true })

    card.switch:SetChecked(false)
    Rows:LayoutCard(card)
    expect(state.on).toBe(false)
    expect({ toggle.control:IsEnabled(), toggle.label.craftbuddyToken, disabledOptions(source), disabledOptions(count), button.control:IsEnabled() })
      .toEqual({ false, "text.muted", { true, true, true }, { true, true }, false })
    expect(source.control.segments[3].option.tooltip).toBeNil() -- locked: no "why" tooltip
    fire(source.control.segments[2], "OnClick")
    expect(state.source).toBe("a")

    card.switch:SetChecked(true)
    Rows:LayoutCard(card)
    expect({ toggle.control:IsEnabled(), toggle.label.craftbuddyToken, disabledOptions(source), disabledOptions(count), button.control:IsEnabled() })
      .toEqual({ true, "text.primary", { false, false, true }, { false, false }, true })
    expect(source.control.segments[3].option.tooltip).toBe("SETTING_TOMTOM_MISSING")
    fire(source.control.segments[2], "OnClick")
    expect(state.source).toBe("b")
    expect(ctl.errors).toEqual({})
  end)

  it("hides a card whose group is not visible or that has no visible row", function()
    local state = { on = true }
    local hidden = Rows:CreateCard(parent(), group(state, { visible = function() return false end }))
    expect({ Rows:LayoutCard(hidden), hidden:IsShown() }).toEqual({ false, false })
    local empty = Rows:CreateCard(parent(), { id = "empty", titleKey = "SETTINGS_DATA", rows = {
      { type = "info", labelKey = "SETTING_CREDITS", visible = function() return false end },
    } })
    expect(Rows:LayoutCard(empty)).toBe(false)
  end)

  it("takes the header control away again", function()
    local card = Rows:CreateCard(parent(), group({ on = true }))
    Rows:LayoutCard(card)
    local switch = card.switch
    card:SetHeaderControl(nil)
    local pad = Theme.space[3]
    expect({ switch:IsShown(), { card.overline:GetPoint(1) } }).toEqual({ false, { "TOPLEFT", card, "TOPLEFT", pad, -pad } })
  end)

  it("draws a feature card: icon, title and description in the header, folded while off", function()
    local state = { on = false, summary = true, source = "a" }
    local card = Rows:CreateCard(parent(), group(state, { icon = "hammer", descKey = "CONV_REPAIR_DESC" }))
    expect(Rows:LayoutCard(card)).toBe(true)
    local pad = Theme.space[3]
    expect({ card.feature, card.overline:IsShown(), card.headTitle:GetText(), card.headDesc:GetText(), card.headIcon.icon })
      .toEqual({ true, false, "Auto-repair", "Repairs your gear when you open a vendor.", "hammer" })
    -- title 12 + 2 + description 12 = 26 is the tallest of the header's parts
    expect({ card.folded, card.rows[1]:IsShown(), card.divider:IsShown(), card:GetHeight() }).toEqual({ true, false, false, pad + 26 + pad })
    expect({ card.rows[1].control:IsEnabled(), card.rows[4].control:IsEnabled() }).toEqual({ false, false }) -- locked while folded
    expect({ card.switch:GetPoint(1) }).toEqual({ "RIGHT", card, "TOPRIGHT", -pad, -(pad + 13) })
    expect({ card.headIcon:GetPoint(1) }).toEqual({ "LEFT", card, "TOPLEFT", pad, -(pad + 13) })

    card.switch:SetChecked(true)
    Rows:LayoutCard(card)
    expect({ card.folded, card.rows[1]:IsShown(), card.divider:IsShown(), card.rows[1].control:IsEnabled() })
      .toEqual({ nil, true, true, true })
    local body = 4 * Theme.size.settingRow + Theme.size.settingRow -- five rows without descriptions
    expect(card:GetHeight()).toBe(pad + 26 + Theme.space[2] + 1 + body + pad)
    expect(ctl.errors).toEqual({})
  end)

  it("shows a feature card without rows, and its description from a function", function()
    local card = Rows:CreateCard(parent(), { id = "duel", titleKey = "CONV_DUEL_TITLE", icon = "sword",
      desc = function() return "Said here." end, switch = { get = function() return true end, set = function() end }, rows = {} })
    expect({ Rows:LayoutCard(card), card:IsShown(), card.headDesc:GetText(), card.divider:IsShown() }).toEqual({ true, true, "Said here.", false })
  end)

  it("wraps a description to two lines and makes the row as tall as its text", function()
    local row = Rows:CreateRow(parent(), { type = "toggle", labelKey = "CONV_SUMMARY", descKey = "CONV_SUMMARY_DESC",
      get = function() return true end, set = function() end })
    expect(Rows:RefreshRow(row)).toBe(Theme.size.rowHeight)
    expect(Rows.DESC_LINES).toBe(2)
    row.desc.GetStringHeight = function() return 24 end -- two lines in the client
    local h = Rows:RefreshRow(row)
    expect(h).toBe(12 + 2 + 24 + 2 * Theme.space[2])
    expect({ row.label:GetPoint(1) }).toEqual({ "TOPLEFT", row, "TOPLEFT", 0, -Theme.space[2] })
    expect({ row.desc:GetPoint(1) }).toEqual({ "TOPLEFT", row.label, "BOTTOMLEFT", 0, -2 })
  end)

  it("draws another addon's notice as a band whose button turns CraftBuddy's side off", function()
    local names, off = {}, nil
    local def = Rows.OtherAddons(function() return names end, "CONV_OTHER_JUNK", function() off = true end)
    local card = Rows:CreateCard(parent(), { id = "x", titleKey = "CONV_JUNK_TITLE", rows = { def,
      { type = "toggle", labelKey = "CONV_SUMMARY", get = function() return true end, set = function() end } } })
    Rows:LayoutCard(card)
    expect(card.rows[1]:IsShown()).toBe(false)
    names = { "Scrap" }
    Rows:LayoutCard(card)
    local band = card.rows[1]
    expect({ band:IsShown(), band.label:GetText(), band.desc:GetText(), band.control.label:GetText() })
      .toEqual({ true, "Another addon does this too",
        "Scrap can sell junk as well. Both together cause no errors, but you may see two messages: turn it off in one.", "Turn off in CraftBuddy" })
    expect({ band.band.craftbuddyToken, band.bandFill.craftbuddyToken, band.glyph.craftbuddyToken, band.desc.craftbuddyToken })
      .toEqual({ "warning.rim", "warning.soft", "warning", "text.secondary" })
    fire(band.control, "OnClick", "LeftButton")
    expect(off).toBe(true)
    local quiet = Rows:CreateRow(parent(), Rows.OtherAddons(function() return names end, "CONV_OTHER_JUNK"))
    expect(quiet.control).toBeNil() -- no switch to turn off: words only
  end)

  it("makes a link row a button that goes where it says", function()
    local went
    local row = Rows:CreateRow(parent(), { type = "link", label = function() return "Lure reminder · on" end, icon = "bell",
      linkKey = "ACTION_OPEN", onClick = function(def) went = def end })
    expect(Rows:RefreshRow(row)).toBe(Theme.size.settingRow)
    expect({ row:GetObjectType(), row.label:GetText(), row.go:GetText(), row.glyph.craftbuddyToken, row.arrow.craftbuddyToken })
      .toEqual({ "Button", "Lure reminder · on", "Open", "text.secondary", "accent" })
    fire(row, "OnEnter")
    expect(row.hover.craftbuddyToken).toBe("bg.hover")
    fire(row, "OnLeave")
    fire(row, "OnClick", "LeftButton")
    expect(went).toBe(row.def)
  end)
end)

