-- The two themes (ADR-081, docs/04-UI-UX.md §2.0): the modern and classic palettes, the classic fonts (FRIZQT in
-- English, ARIALN in Turkish), Theme.Set's live switch (saved, repainted, re-measured), the slash command and the
-- settings row, and the classic art (UI/Widgets/Skin.lua) on a client with the game's nine-slice helper and atlases.
-- How the game's art looks is checked in game (09 §0 9z38).

-- A client with NineSliceUtil and every atlas: the classic art can be drawn.
local layouts = {}
local function gameArt()
  return {
    NineSliceUtil = {
      GetLayout = function(name) layouts[name] = true; return { TopLeftCorner = { atlas = "x" }, Center = { atlas = "y" } } end,
      ApplyLayout = function(container, layout)
        for piece in pairs(layout) do
          if not rawget(container, piece) then container[piece] = container:CreateTexture() end
        end
      end,
    },
    C_Texture = { GetAtlasInfo = function(name)
      if name == "128-RedButton-Left" then return { width = 114, height = 128 } end
      if name == "128-RedButton-Right" then return { width = 292, height = 128 } end
      return { width = 1, height = 1 }
    end },
  }
end

local function boot(saved, globals)
  globals = globals or {}
  globals.UISpecialFrames = globals.UISpecialFrames or {}
  local env, ctl, ns = T.WoW.Boot({ globals = globals,
    savedVariables = { CraftBuddyDB = saved or { settings = { language = "enUS" } } } })
  return env, ctl, ns
end

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

describe("Theme palettes", function()
  local _, _, ns = boot()
  local Theme = ns.UI.Theme

  it("have the same tokens in both themes", function()
    local missing = {}
    for token in pairs(Theme.palettes.modern) do
      if not Theme.palettes.classic[token] then missing[#missing + 1] = "classic:" .. token end
    end
    for token in pairs(Theme.palettes.classic) do
      if not Theme.palettes.modern[token] then missing[#missing + 1] = "modern:" .. token end
    end
    expect(missing).toEqual({})
  end)

  it("give the classic theme the game's colours and keep the game's own ones", function()
    local classic = Theme.palettes.classic
    expect(classic["text.heading"]).toEqual({ 1, 0.824, 0, 1 }) -- NORMAL_FONT_COLOR
    expect(classic["text.primary"]).toEqual({ 1, 1, 1, 1 }) -- HIGHLIGHT_FONT_COLOR
    expect(classic["danger"]).toEqual({ 1, 0.125, 0.125, 1 }) -- RED_FONT_COLOR
    expect(classic["quality.4"]).toBe(Theme.palettes.modern["quality.4"])
    expect(classic["prof.MINING"]).toBe(Theme.palettes.modern["prof.MINING"])
    expect(Theme.palettes.modern["text.heading"]).toEqual(Theme.palettes.modern["text.primary"])
  end)

  it("start modern for a returning user and for unknown names", function()
    expect({ Theme.Current(), Theme.IsClassic(), ns.DB:Get("settings.theme") }).toEqual({ "modern", false, "modern" })
    expect({ Theme.Normalize(" Classic "), Theme.Normalize("MODERN"), Theme.Normalize("retro"), Theme.Normalize(nil) })
      .toEqual({ "classic", "modern", nil, nil })
  end)
end)

describe("Theme.Set", function()
  it("saves the choice, swaps the palette and fonts, repaints and re-measures without a reload", function()
    local _, ctl, ns = boot()
    local Theme, Widgets = ns.UI.Theme, ns.UI.Widgets
    local tex = ns.UI.Panel:Create(UIParent or ns.UI.MainFrame, { variant = "flat" }):CreateTexture()
    local seen = {}
    function tex:SetVertexColor(r, g, b, a) self.rgba = { r, g, b, a } end
    Widgets.Paint(tex, "accent")
    local heading = Theme.font("heading")
    ns.Bus:Listen("CRAFTBUDDY_THEME_CHANGED", function(t) seen[#seen + 1] = "theme:" .. t end, "spec")
    ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", function(l) seen[#seen + 1] = "lang:" .. l end, "spec")
    expect(Theme.Set("classic")).toBe(true)
    expect({ Theme.Current(), ns.DB:Get("settings.theme"), seen }).toEqual({ "classic", "classic", { "theme:classic", "lang:enUS" } })
    expect(tex.rgba).toEqual({ 1, 0.824, 0, 1 })
    expect({ heading:GetFont() }).toEqual({ Theme.FRIZ_FILE, 14, "" })
    expect({ Theme.font("numeric"):GetFont() }).toEqual({ Theme.FONT_FILE, 13, "" })
    expect(Theme.Set("classic")).toBe(true)
    expect(#seen).toBe(2) -- already in use: nothing sent
    expect(Theme.Set("retro")).toBe(false)
    Theme.Set("modern")
    expect({ heading:GetFont() }).toEqual({ Theme.FONT_FILES.semibold, 14, "" })
    expect(tex.rgba).toEqual(Theme.palettes.modern.accent)
    expect(#ctl.errors).toBe(0)
  end)

  it("draws classic Turkish with ARIALN one size up (FRIZQT has no ğ ş İ)", function()
    local _, _, ns = boot({ settings = { language = "trTR", theme = "classic" } })
    local Theme = ns.UI.Theme
    expect({ Theme.Current(), Theme.font("title"):GetFont() }).toEqual({ "classic", Theme.FONT_FILE, 17, "" })
    ns.Locale:Set("enUS")
    expect({ Theme.font("title"):GetFont() }).toEqual({ Theme.FRIZ_FILE, 16, "" })
  end)

  it("makes titles and labels gold in the classic theme only", function()
    local _, _, ns = boot()
    local Theme = ns.UI.Theme
    local title, label, body = Theme.font("title"), Theme.font("label"), Theme.font("body")
    expect({ Theme.textToken("text.primary", title), Theme.textToken("text.secondary", label) })
      .toEqual({ "text.primary", "text.secondary" })
    Theme.Set("classic")
    expect({ Theme.textToken("text.primary", title), Theme.textToken("text.muted", title),
      Theme.textToken("text.secondary", label), Theme.textToken("text.primary", label),
      Theme.textToken("text.secondary", body), Theme.textToken("accent", title) })
      .toEqual({ "text.heading", "text.heading", "text.heading", "text.primary", "text.secondary", "accent" })
  end)

  it("has a slash command and a settings row", function()
    local env, ctl, ns = boot()
    env.SlashCmdList.CRAFTBUDDY("theme classic")
    expect(ns.UI.Theme.Current()).toBe("classic")
    expect(ctl.chat[#ctl.chat]).toContain("Theme set to Classic.")
    env.SlashCmdList.CRAFTBUDDY("theme retro")
    expect(ctl.chat[#ctl.chat]).toContain("Unknown theme: retro")
    env.SlashCmdList.CRAFTBUDDY("theme")
    expect(ctl.chat[#ctl.chat]).toContain("Theme: Classic.")
    expect(ns.L.SETTING_THEME).toBe("Theme")
  end)
end)

describe("Classic art", function()
  it("keeps the modern shapes where the client has no nine-slice helper", function()
    local _, _, ns = boot({ settings = { language = "enUS", theme = "classic" } })
    local panel = ns.UI.Panel:Create(nil, { variant = "window" })
    expect({ ns.UI.Skin.Supports("dialog"), ns.UI.Skin.Applies(panel), panel.border:IsShown() }).toEqual({ false, false, true })
  end)

  it("draws the main window as the game's panel frame, and goes back to modern live", function()
    local env, ctl, ns = boot({ settings = { language = "enUS", theme = "classic" } }, gameArt())
    local Skin, MF = ns.UI.Skin, ns.UI.MainFrame
    MF:Open()
    local w = MF:GetWindow()
    expect({ w.skinKind, Skin.Applies(w), w.border:IsShown(), w.fill:IsShown(), w.shadow:IsShown() })
      .toEqual({ "window", true, false, false, false })
    expect({ w.skinTitleText:GetText(), rawget(w, "TopLeftCorner") ~= nil, layouts.ButtonFrameTemplateNoPortrait }).toEqual({ "CraftBuddy", true, true })
    expect({ w.sidebar.skinKind, w.sidebar.bg:IsShown(), w.close:GetWidth(), ns.UI.Sidebar:GetBrand():IsShown() })
      .toEqual({ "inset", false, Skin.WINDOW.close, false })
    expect({ w.close.skinClose ~= nil, w.close.icon:IsShown() }).toEqual({ true, false })
    ns.UI.Theme.Set("modern")
    expect({ w.border:IsShown(), w.shadow:IsShown(), w.skinTitleText:IsShown(), w.TopLeftCorner:IsShown() })
      .toEqual({ true, true, false, false })
    expect({ w.close:GetWidth(), w.close.icon:IsShown(), w.sidebar.bg:IsShown(), ns.UI.Sidebar:GetBrand():IsShown() })
      .toEqual({ ns.UI.Theme.size.iconButton, true, true, true })
    expect(#ctl.errors).toBe(0)
  end)

  it("turns buttons red, switches into check boxes and choices into pressed buttons", function()
    local _, ctl, ns = boot({ settings = { language = "enUS", theme = "classic" } }, gameArt())
    local UI = ns.UI
    local b = UI.Button:Create(nil, { variant = "primary", text = "OK" })
    expect({ b.border:IsShown(), b.fill:IsShown(), b.label.craftbuddyToken, b:GetAlpha() }).toEqual({ false, false, "text.heading", 1 })
    expect(b.skinButtons[false].left:IsShown()).toBe(true)
    fire(b, "OnEnter")
    expect({ b.label.craftbuddyToken, b.skinButtons[false].highlight:IsShown() }).toEqual({ "text.primary", true })
    b:SetEnabled(false)
    expect(b.label.craftbuddyToken).toBe("text.muted")
    local on = false
    local t = UI.Toggle:Create(nil, { get = function() return on end, set = function(v) on = v end, labelKey = "ACTION_CLOSE" })
    expect({ t.track:GetWidth(), t.track:GetHeight(), t.thumb:IsShown(), t.track.skinCheck.check:IsShown() })
      .toEqual({ UI.Skin.CHECK_SIZE, UI.Skin.CHECK_SIZE, false, false })
    fire(t, "OnClick")
    expect({ on, t.track.skinCheck.check:IsShown() }).toEqual({ true, true })
    local value = "a"
    local seg = UI.Segmented:Create(nil, { options = { { value = "a", text = "A" }, { value = "b", text = "B" } },
      get = function() return value end, set = function(v) value = v end })
    expect({ seg.segments[1].label.craftbuddyToken, seg.segments[2].label.craftbuddyToken, seg.border:IsShown() })
      .toEqual({ "text.primary", "text.heading", false })
    -- a tall button takes the 128-RedButton art, its ends cut to the button's height (ThreeSliceButtonMixin)
    local big = UI.Button:Create(nil, { variant = "secondary", text = "English", width = 150 })
    big:SetHeight(40)
    big:GetScript("OnSizeChanged")(big)
    expect({ big.skinButtons[true] ~= nil, big.skinButtons[false].left:IsShown() }).toEqual({ true, false })
    expect({ math.floor(big.skinButtons[true].left:GetWidth() * 10 + 0.5) / 10, math.floor(big.skinButtons[true].right:GetWidth() + 0.5) })
      .toEqual({ 35.6, 91 })
    big:SetWidth(100)
    big:GetScript("OnSizeChanged")(big)
    expect(math.floor(big.skinButtons[true].right:GetWidth() + 0.5)).toBe(64) -- the bigger end gives up the width
    UI.Theme.Set("modern")
    expect({ b.border:IsShown(), b.skinButtons[false].left:IsShown(), t.track:GetWidth(), t.thumb:IsShown() })
      .toEqual({ false, false, UI.Theme.size.toggleWidth, true }) -- a primary button has no rim
    expect({ b.fill:IsShown(), seg.border:IsShown(), seg.segments[1].label.craftbuddyToken }).toEqual({ true, true, "text.primary" })
    expect(#ctl.errors).toBe(0)
  end)
end)
