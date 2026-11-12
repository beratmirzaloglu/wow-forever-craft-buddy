-- /craftbuddy debug gallery (P6-6, docs/04-UI-UX.md §3): every section builds, samples sit in their
-- states and every text follows the language without a reload. What it looks like is checked in game against docs/ui-mockup.html.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local Gallery = ns.UI.Gallery

local function slash(text)
  local before = #ctl.chat
  env.SlashCmdList.CRAFTBUDDY(text)
  return table.concat(ctl.chat, "\n", before + 1)
end

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

describe("Widget gallery", function()
  it("opens with /craftbuddy debug gallery, builds only the shown section and closes on ESC", function()
    expect(slash("debug gallery")).toContain("Widget gallery")
    local window = Gallery:GetWindow()
    expect({ Gallery:IsShown(), window:GetWidth(), window:GetHeight(), window.title:GetText() })
      .toEqual({ true, 840, 580, "Widget gallery" })
    expect({ Gallery:GetPage("controls") ~= nil, Gallery:GetPage("lists") }).toEqual({ true, nil })
    expect(env.UISpecialFrames).toContain("CraftBuddyGallery")
    expect(env.CraftBuddyGallery).toBe(window)
    slash("debug gallery")
    expect(Gallery:IsShown()).toBe(false)
    slash("debug gallery lists")
    expect({ Gallery:IsShown(), Gallery:GetPage("lists"):IsShown(), Gallery:GetPage("controls"):IsShown() })
      .toEqual({ true, true, false })
  end)

  it("switches sections with its tabs", function()
    local window = Gallery:GetWindow()
    for i, section in ipairs(Gallery.SECTIONS) do
      fire(window.tabs.segments[i], "OnClick")
      expect({ Gallery:GetPage(section):IsShown(), window.tabs.segments[i].active }).toEqual({ true, true })
    end
    expect(#ctl.errors).toBe(0)
  end)

  it("holds the controls in their states", function()
    Gallery:Select("controls")
    local page = Gallery:GetPage("controls")
    local primary = page.buttons.primary
    expect({ primary.normal.state, primary.hover.state, primary.pressed.state, primary.disabled:IsEnabled() })
      .toEqual({ "normal", "hover", "pressed", false })
    expect({ primary.hover.overlay.craftbuddyToken, primary.pressed.overlay.craftbuddyToken, primary.disabled:GetAlpha() })
      .toEqual({ "state.hover", "state.pressed", 0.4 })
    expect({ primary.normal.label:GetText(), page.buttons.ghost.hover.fill.craftbuddyToken }).toEqual({ "Normal", "bg.hover" })
    expect({ page.iconButtons.filled.hover.overlay.craftbuddyToken, page.iconButtons.plain.disabled:GetAlpha() })
      .toEqual({ "state.hover", 0.4 })
    expect({ page.toggles[2].thumbOffset, page.toggles[3]:GetAlpha() }).toEqual({ 16, 0.4 })
    expect(#page.badges).toBe(5)
    expect(page.headers[2].label:GetText()).toBe("YOUR PROFESSIONS · 1,234")
  end)

  it("keeps the sample choices in step and opens the profession flyout", function()
    local page = Gallery:GetPage("controls")
    fire(page.segmented.segments[3], "OnClick") -- Blizzard
    expect(page.dropdown.label:GetText()).toBe("Blizzard")
    fire(page.segmented.segments[2], "OnClick") -- TomTom is not installed
    expect(page.segmented.segments[3].active).toBe(true)
    fire(page.flyoutButton, "OnClick", "LeftButton")
    local rows = page.flyout:GetItemRows()
    expect({ page.flyout:IsOpen(), rows[1].label:GetText(), rows[1].right:GetText(), rows[2].check:IsShown(), rows[5]:GetAlpha() })
      .toEqual({ true, "Mining", "62/75", true, 0.4 })
    fire(page.flyout, "OnKeyDown", "ESCAPE")
    expect(page.flyout:IsOpen()).toBe(false)
    fire(page.tooltipButton, "OnEnter")
    local lines = ns.UI.Tooltip:Get().__lines
    expect({ lines[1], lines[2], lines[5], lines[6] }).toEqual({ "Goldshire", "CraftBuddy waypoint", " ", "Right-click: remove waypoint" })
    fire(page.tooltipButton, "OnLeave")
  end)

  it("keeps a sample item list that takes drops and removals", function()
    local page = Gallery:GetPage("lists")
    expect({ page.itemIDs, page.itemList:GetRow(4242).name:GetText() }).toEqual({ { 6948, 2589, 4242 }, "item 4242" })
    fire(page.itemList:GetRow(2589).remove, "OnClick", "LeftButton")
    expect(page.itemList:GetItems()).toEqual({ 6948, 4242 })
    env.GetCursorInfo = function() return "item", 2589, "link" end
    fire(page.itemList.box, "OnReceiveDrag")
    fire(page.itemList.box, "OnReceiveDrag") -- already there: kept once
    env.GetCursorInfo = nil
    expect(page.itemList:GetItems()).toEqual({ 6948, 4242, 2589 })
  end)

  it("binds the cards and switches empty states", function()
    Gallery:Select("cards")
    local page = Gallery:GetPage("cards")
    expect({ page.card.overline:GetText(), page.card.distance:GetText(), page.card.action.label:GetText() })
      .toEqual({ "CRAFTBUDDY WAYPOINT", "2.9k yd", "Directions" })
    local settings = page.settingsCard
    expect({ settings.overline:GetText(), settings.switch:GetChecked(), settings.rows[1].label.craftbuddyToken })
      .toEqual({ "SETTINGS CARD WITH A SWITCH", true, "text.primary" })
    settings.switch:SetChecked(false)
    expect({ settings.rows[1].control:IsEnabled(), settings.rows[1].label.craftbuddyToken }).toEqual({ false, "text.muted" })
    settings.switch:SetChecked(true)
    expect(page.empty.title:GetText()).toBe("Nothing here yet.")
    fire(page.emptyChooser, "OnClick", "LeftButton")
    fire(page.emptyChooser.menu:GetItemRows()[4], "OnClick", "LeftButton")
    expect({ page.empty.title:GetText(), page.empty.disc.craftbuddyToken, page.emptyChooser.label:GetText() })
      .toEqual({ "Nothing here yet.", "warning.soft", "warning" })
    fire(page.emptyChooser, "OnClick", "LeftButton")
    fire(page.emptyChooser.menu:GetItemRows()[2], "OnClick", "LeftButton")
    expect(page.empty.title:GetText()).toBe("Nothing found for “CraftBuddy”")
    fire(page.emptyChooser, "OnClick", "LeftButton")
    fire(page.emptyChooser.menu:GetItemRows()[1], "OnClick", "LeftButton")
  end)

  it("lays out every color, font and texture", function()
    Gallery:Select("media")
    local page = Gallery:GetPage("media")
    local colors = 0
    for _ in pairs(ns.UI.Theme.colors) do colors = colors + 1 end
    expect({ #page.swatches, #page.fonts, #page.textures }).toEqual({ colors, 9 + 4, #ns.UI.Theme.TEXTURES })
    expect(page.fonts[1]:GetText()).toBe("Nearest trainer 1,234 yd · ğ Ğ ş Ş ı İ ö ü ç")
  end)

  it("follows the language switch in its header without a reload", function()
    local window = Gallery:GetWindow()
    fire(window.language.segments[2], "OnClick") -- Türkçe
    expect(ns.Locale:Get()).toBe("trTR")
    local controls, cards, media = Gallery:GetPage("controls"), Gallery:GetPage("cards"), Gallery:GetPage("media")
    expect({ window.title:GetText(), window.tabs.segments[1].label:GetText(), window.motion.label:GetText() })
      .toEqual({ "Bileşen galerisi", "Kontroller", "Animasyonları azalt" })
    expect({ controls.buttons.primary.pressed.label:GetText(), controls.headers[2].label:GetText(), controls.slider.valueText:GetText() })
      .toEqual({ "Basılı", "SENİN MESLEKLERİN · 1.234", "%100" })
    expect({ cards.card.subtitle:GetText(), cards.card.overline:GetText(), cards.card.distance:GetText() })
      .toEqual({ "Balıkçılık", "CRAFTBUDDY WAYPOİNT'İ", "2,9k yd" })
    expect({ cards.empty.title:GetText(), media.fonts[1]:GetText() })
      .toEqual({ "Burada henüz bir şey yok.", "En yakın eğitmen 1.234 yd · ğ Ğ ş Ş ı İ ö ü ç" })
    fire(window.language.segments[1], "OnClick")
    expect({ ns.Locale:Get(), window.title:GetText() }).toEqual({ "enUS", "Widget gallery" })
    expect(#ctl.errors).toBe(0)
  end)

  it("turns animations off with its reduce motion toggle", function()
    local window = Gallery:GetWindow()
    expect(ns.UI.Theme.motion.enabled).toBe(true)
    fire(window.motion, "OnClick")
    expect({ ns.DB:Get("settings.reduceMotion"), ns.UI.Theme.motion.enabled }).toEqual({ true, false })
    fire(window.motion, "OnClick")
    expect(ns.UI.Theme.motion.enabled).toBe(true)
  end)

  it("lays out a feature card that folds (P23)", function()
    Gallery:Select("cards")
    local card = Gallery:GetPage("cards").featureCard
    expect({ card.headTitle:GetText(), card.folded == true }).toEqual({ "Auto-repair", false })
    card.switch:SetChecked(false)
    expect(card.folded).toBe(true)
    card.switch:SetChecked(true)
    expect(#ctl.errors).toBe(0)
  end)
end)
