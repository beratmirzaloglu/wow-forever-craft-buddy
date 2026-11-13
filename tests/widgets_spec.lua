-- UI/Widgets set 1 against stub frames (docs/04-UI-UX.md §3): Panel, Button, IconButton, Toggle,
-- Badge, SectionHeader — variants, states, measured widths and language changes. Colors are
-- checked through the token each region was painted with (craftbuddyToken). Stub strings are 6 px
-- per byte.

local function font()
  local f = {}
  function f:SetFont(file, size) self.file, self.size = file, size end
  function f:GetFont() return self.file, self.size end
  function f:SetShadowOffset() end
  function f:SetShadowColor() end
  function f:SetTextColor() end
  function f:CopyFontObject() end
  return f
end

local function boot()
  local env, ctl, ns = T.WoW.Boot({ globals = { CreateFont = font } })
  return ns, env, ctl
end

local ns, env, ctl = boot()
local UI = ns.UI
local parent = env.UIParent

local function tr()
  ns.Locale:Set("trTR")
end
local function en()
  ns.Locale:Set("enUS")
end

describe("Panel", function()
  it("paints each variant from its tokens", function()
    local window = UI.Panel:Create(parent, { variant = "window" })
    expect({ window.fill.craftbuddyToken, window.border.craftbuddyToken }).toEqual({ "bg.window", "border.strong" })
    local raised = UI.Panel:Create(parent)
    expect({ raised.variant, raised.fill.craftbuddyToken, raised.border.craftbuddyToken }).toEqual({ "raised", "bg.raised", "border.subtle" })
    local flat = UI.Panel:Create(parent, { variant = "flat" })
    expect({ flat.fill:IsShown(), flat.border.craftbuddyToken }).toEqual({ false, "border.subtle" })
  end)
end)

describe("Button", function()
  it("sizes itself to its text, 28 px high, and follows the language", function()
    local b = UI.Button:Create(parent, { variant = "primary", textKey = "ACTION_CLOSE" })
    expect({ b.label:GetText(), b:GetHeight(), b:GetWidth() }).toEqual({ "Close", 28, 5 * 6 + 24 })
    tr()
    expect({ b.label:GetText(), b:GetWidth() }).toEqual({ "Kapat", 5 * 6 + 24 })
    en()
    local wide = UI.Button:Create(parent, { textKey = "ACTION_CLOSE", width = 120 })
    expect(wide:GetWidth()).toBe(120)
  end)

  it("stays within a cap: a longer label is cut, a shorter one fits again", function()
    local b = UI.Button:Create(parent, { variant = "primary", text = "Craft Enchant Chest - Minor Absorption x9" })
    b:SetMaxWidth(100)
    expect({ b:GetWidth(), b.label:GetWidth() }).toEqual({ 100, 100 - 24 })
    b:SetTextKey("ACTION_CLOSE")
    expect({ b:GetWidth(), b.capped }).toEqual({ 5 * 6 + 24, false })
  end)

  it("shows hover and pressed on filled variants with overlays", function()
    local b = UI.Button:Create(parent, { variant = "primary", textKey = "ACTION_CLOSE" })
    expect({ b.fill.craftbuddyToken, b.label.craftbuddyToken, b.overlay:IsShown() }).toEqual({ "accent", "text.onAccent", false })
    b:GetScript("OnEnter")(b)
    expect(b.overlay.craftbuddyToken).toBe("state.hover")
    b:GetScript("OnMouseDown")(b)
    expect(b.overlay.craftbuddyToken).toBe("state.pressed")
    b:GetScript("OnMouseUp")(b) -- the stub mouse is never over the button
    expect({ b.state, b.overlay:IsShown() }).toEqual({ "normal", false })
  end)

  it("paints secondary with a rim and ghost only on hover", function()
    local s = UI.Button:Create(parent, { textKey = "ACTION_CLOSE" })
    expect({ s.variant, s.fill.craftbuddyToken, s.border.craftbuddyToken }).toEqual({ "secondary", "bg.selected", "border.strong" })
    local g = UI.Button:Create(parent, { variant = "ghost", textKey = "ACTION_CLOSE" })
    expect({ g.fill:IsShown(), g.label.craftbuddyToken }).toEqual({ false, "text.secondary" })
    g:GetScript("OnEnter")(g)
    expect({ g.fill.craftbuddyToken, g.label.craftbuddyToken }).toEqual({ "bg.hover", "text.primary" })
    g:GetScript("OnMouseDown")(g)
    expect(g.fill.craftbuddyToken).toBe("bg.selected")
  end)

  it("clicks only while enabled and dims when disabled", function()
    local clicks = 0
    local b = UI.Button:Create(parent, { textKey = "ACTION_CLOSE", onClick = function() clicks = clicks + 1 end })
    b:GetScript("OnClick")(b, "LeftButton")
    b:SetEnabled(false)
    b:GetScript("OnClick")(b, "LeftButton")
    b:GetScript("OnEnter")(b)
    expect({ clicks, b:GetAlpha(), b.overlay:IsShown() }).toEqual({ 1, 0.4, false })
    b:SetEnabled(true)
    expect(b:GetAlpha()).toBe(1)
  end)

  it("keeps a dynamic label through language changes", function()
    local b = UI.Button:Create(parent, { textKey = "ACTION_CLOSE" })
    b:SetLabel("Woo Ping")
    tr()
    expect(b.label:GetText()).toBe("Woo Ping")
    en()
  end)
end)

describe("IconButton", function()
  it("needs a tooltip", function()
    local ok = pcall(UI.IconButton.Create, UI.IconButton, parent, { icon = "close" })
    expect(ok).toBe(false)
  end)

  it("is 24 px, tints its icon by state and shows a fill only when hovered", function()
    local b = UI.IconButton:Create(parent, { icon = "close", tooltipKey = "ACTION_WAYPOINT" })
    expect({ b:GetWidth(), b.icon:GetWidth(), b.icon.craftbuddyToken, b.fill:IsShown() })
      .toEqual({ 24, 16, "text.secondary", false })
    b:GetScript("OnEnter")(b)
    expect({ b.icon.craftbuddyToken, b.fill.craftbuddyToken }).toEqual({ "text.primary", "bg.hover" })
    b:GetScript("OnLeave")(b)
    expect(b.fill:IsShown()).toBe(false)
    local game = UI.IconButton:Create(parent, { icon = 135321, tooltipKey = "ACTION_WAYPOINT" })
    expect(game.icon.craftbuddyToken).toBeNil() -- game icons keep their colors
  end)
end)

describe("Toggle", function()
  it("shows and changes the caller's state", function()
    local on = false
    local t = UI.Toggle:Create(parent, { labelKey = "ACTION_CLOSE", get = function() return on end, set = function(v) on = v end })
    expect({ t.thumbOffset, t.track.fill.craftbuddyToken, t.thumb.craftbuddyToken }).toEqual({ 2, "bg.selected", "text.muted" })
    t:GetScript("OnClick")(t)
    expect({ on, t.thumbOffset, t.track.fill.craftbuddyToken, t.thumb.craftbuddyToken }).toEqual({ true, 16, "accent", "text.onAccent" })
    on = false -- changed elsewhere (the quick menu)
    t:Refresh()
    expect(t.thumbOffset).toBe(2)
    expect(t:GetWidth()).toBe(28 + 8 + 5 * 6)
  end)

  it("does nothing while disabled", function()
    local on = false
    local t = UI.Toggle:Create(parent, { get = function() return on end, set = function(v) on = v end, disabled = true })
    t:GetScript("OnClick")(t)
    expect({ on, t:GetAlpha(), t:GetWidth() }).toEqual({ false, 0.4, 28 })
  end)
end)

describe("Badge", function()
  it("paints each variant and fits its text", function()
    local expected = {
      neutral = { "bg.selected", "text.secondary" }, accent = { "accent.soft", "accent" },
      success = { "success.soft", "success" }, warning = { "warning.soft", "warning" }, danger = { "danger.soft", "danger" },
    }
    for variant, tokens in pairs(expected) do
      local b = UI.Badge:Create(parent, { variant = variant, text = "10s" })
      expect({ b.fill.craftbuddyToken, b.label.craftbuddyToken }).toEqual(tokens)
      expect({ b:GetHeight(), b:GetWidth() }).toEqual({ 16, 3 * 6 + 12 })
    end
  end)

  it("follows the language for keyed text", function()
    local b = UI.Badge:Create(parent, { variant = "warning", textKey = "LOCK_LEVEL", textArgs = { level = 20 } })
    expect(b.label:GetText()).toBe("Level 20")
    tr()
    expect({ b.label:GetText(), b:GetWidth() }).toEqual({ "Seviye 20", 9 * 6 + 12 })
    en()
  end)
end)

describe("SectionHeader", function()
  it("writes the label in upper case with its count, per language", function()
    local h = UI.SectionHeader:Create(parent, { textKey = "SETTINGS_TAB_FEATURES", count = 5 })
    expect(h.label:GetText()).toBe("FEATURES · 5")
    tr()
    expect(h.label:GetText()).toBe("ÖZELLİKLER · 5")
    h:SetCount(1234)
    expect(h.label:GetText()).toBe("ÖZELLİKLER · 1.234")
    en()
    local plain = UI.SectionHeader:Create(parent, { textKey = "SECTION_YOUR_PROFESSIONS" })
    expect(plain.label:GetText()).toBe("YOUR PROFESSIONS")
    expect(plain.line.craftbuddyToken).toBe("border.subtle")
  end)

  it("collapses and opens on click when collapsible", function()
    local seen = {}
    local h = UI.SectionHeader:Create(parent, { textKey = "SETTINGS_TAB_FEATURES", count = 3, collapsible = true, collapsed = true,
      onToggle = function(collapsed) seen[#seen + 1] = collapsed end })
    expect(h.chevronRotation).toBe(UI.SectionHeader.ROTATION_COLLAPSED)
    h:GetScript("OnClick")(h)
    expect({ h:IsCollapsed(), h.chevronRotation }).toEqual({ false, UI.SectionHeader.ROTATION_OPEN })
    h:GetScript("OnClick")(h)
    expect(seen).toEqual({ false, true })
    expect(#ctl.errors).toBe(0)
  end)
end)

describe("Tabs.Fit", function()
  local Fit = ns.UI.Tabs.Fit
  it("keeps the wide gap when all fit, narrows it, then folds the last tabs into More", function()
    local w = { 60, 60, 60, 60 }
    expect({ Fit(w, 400, 24, 12, 40) }).toEqual({ 24, 4 })
    expect({ Fit(w, 280, 24, 12, 40) }).toEqual({ 12, 4 }) -- 240 + 3 gaps of 12
    expect({ Fit(w, 250, 24, 12, 40) }).toEqual({ 12, 2 }) -- 2 tabs + More = 120 + 40 + 2 gaps
    expect({ Fit(w, 0, 24, 12, 40) }).toEqual({ 24, 4 }) -- not laid out yet
  end)
end)
