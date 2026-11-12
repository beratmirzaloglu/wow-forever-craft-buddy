-- UI/Widgets set 3 against stub frames (docs/04-UI-UX.md §3, §4.6, §4.7, §6): Flyout, Segmented,
-- Dropdown, Slider and the CraftBuddyTooltip helper. The stub GameTooltip records its owner and lines
-- ("left | right" for double lines); stub strings are 6 px per byte.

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

local env, ctl, ns = T.WoW.Boot({ globals = { CreateFont = font } })
local UI = ns.UI
local parent = env.UIParent

local function tr() ns.Locale:Set("trTR") end
local function en() ns.Locale:Set("enUS") end

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function tooltipLines()
  local tt = UI.Tooltip:Get()
  return tt:IsShown() and tt.__lines or {}
end

describe("Tooltip helper", function()
  it("writes spacers, double lines and skips empty lines", function()
    local owner = env.CreateFrame("Frame")
    UI.Tooltip:Show(owner, "ANCHOR_RIGHT", {
      { "Woo Ping", "text.primary" }, { nil, "text.secondary" }, { spacer = true },
      { "Mining", "text.primary", right = "62/75", rightToken = "text.muted" },
    })
    expect(tooltipLines()).toEqual({ "Woo Ping", " ", "Mining | 62/75" })
    expect(UI.Tooltip:IsOwnedBy(owner)).toBe(true)
    UI.Tooltip:HideFor(env.CreateFrame("Frame")) -- someone else's: stays
    expect(UI.Tooltip:IsOwnedBy(owner)).toBe(true)
    UI.Tooltip:HideFor(owner)
    expect(UI.Tooltip:IsOwnedBy(owner)).toBe(false)
  end)

  it("attaches a source that is read at every hover, in the current language", function()
    local f = env.CreateFrame("Button")
    local ownEnter = 0
    f:SetScript("OnEnter", function() ownEnter = ownEnter + 1 end)
    UI.Tooltip:Attach(f, "ACTION_WAYPOINT", "ANCHOR_TOP")
    fire(f, "OnEnter")
    expect({ tooltipLines(), ownEnter, UI.Tooltip:Get().__anchor }).toEqual({ { "Set waypoint" }, 1, "ANCHOR_TOP" })
    tr()
    fire(f, "OnEnter")
    expect(tooltipLines()).toEqual({ "Waypoint kur" })
    en()
    fire(f, "OnLeave")
    expect(UI.Tooltip:IsOwnedBy(f)).toBe(false)
    UI.Tooltip:Attach(f, function() return UI.Tooltip.Simple("WINDOW_EMPTY_TITLE", "WINDOW_EMPTY_BODY") end)
    fire(f, "OnEnter")
    expect(tooltipLines()).toEqual({ "Nothing here yet.", "This page arrives in a later version of CraftBuddy." })
    UI.Tooltip:Attach(f, nil)
    UI.Tooltip:Hide()
    fire(f, "OnEnter")
    expect(UI.Tooltip:Get():IsShown()).toBe(false)
  end)

  it("explains disabled icon buttons too", function()
    local b = UI.IconButton:Create(parent, { icon = "close", tooltipKey = "ACTION_WAYPOINT", disabled = true })
    fire(b, "OnEnter")
    expect({ tooltipLines(), b.state }).toEqual({ { "Set waypoint" }, "normal" })
    fire(b, "OnLeave")
  end)
end)

describe("Flyout.Pure", function()
  local Pure = UI.Flyout.Pure

  it("moves a flyout up only as far as it must", function()
    expect(Pure.ShiftUp(400, 200, 500, 150, 8)).toBe(0) -- fits
    expect(Pure.ShiftUp(300, 200, 500, 150, 8)).toBe(58) -- bottom at 100, must end at 158
    expect(Pure.ShiftUp(300, 400, 500, 150, 8)).toBe(192) -- taller than the room: top at the bounds' top
    expect(Pure.ShiftUp(nil, 200, 500, 150, 8)).toBe(0)
  end)

  it("opens a menu upwards only when it fits there and not below", function()
    expect(Pure.OpensUp(100, 128, 150, 4, 500, 0)).toBe(true)
    expect(Pure.OpensUp(300, 328, 150, 4, 500, 0)).toBe(false)
    expect(Pure.OpensUp(100, 128, 600, 4, 500, 0)).toBe(false) -- fits nowhere: stays below
  end)

  it("adds up item heights", function()
    expect(Pure.ItemsHeight({ { isHeader = true }, {}, {}, { isSeparator = true } })).toBe(6 * 2 + 24 + 28 * 2 + 9)
  end)
end)

describe("Flyout", function()
  local picked
  local function items()
    return {
      { isHeader = true, textKey = "SECTION_YOUR_PROFESSIONS" },
      { text = "Mining", icon = 136248, rightText = "62/75", onClick = function(item) picked = item.text end },
      { isSeparator = true },
      { textKey = "ACTION_CLOSE", checked = true, onClick = function(item) picked = item.textKey end },
      { text = "Locked", disabled = true, tooltip = "ACTION_WAYPOINT", onClick = function() picked = "locked" end },
    }
  end

  it("draws headers, items, separators, checks and disabled items", function()
    local fly = UI.Flyout:Create()
    fly:SetItems(items())
    local rows = fly:GetItemRows()
    expect({ fly:GetWidth(), fly:GetHeight(), #rows }).toEqual({ 240, 12 + 24 + 3 * 28 + 9, 3 })
    expect(fly.pools.header[1].label:GetText()).toBe("YOUR PROFESSIONS")
    expect({ rows[1].label:GetText(), rows[1].right:GetText(), rows[1].right:IsShown(), rows[1].tile:IsShown() })
      .toEqual({ "Mining", "62/75", true, true })
    expect({ rows[2].label:GetText(), rows[2].label.craftbuddyToken, rows[2].check:IsShown(), rows[2].tile:IsShown() })
      .toEqual({ "Close", "accent", true, false })
    expect({ rows[3]:GetAlpha(), fly.fill.craftbuddyToken, fly.border.craftbuddyToken, fly.shadow.craftbuddyToken })
      .toEqual({ 0.4, "bg.raised", "border.strong", "shadow" })
    fire(rows[1], "OnEnter")
    expect(rows[1].bg.craftbuddyToken).toBe("bg.hover")
    fire(rows[3], "OnEnter")
    expect({ rows[3].bg:IsShown(), tooltipLines() }).toEqual({ false, { "Set waypoint" } })
    tr()
    expect({ fly.pools.header[1].label:GetText(), rows[2].label:GetText() }).toEqual({ "SENİN MESLEKLERİN", "Kapat" })
    en()
  end)

  it("closes after a choice; disabled items do nothing", function()
    picked = nil
    local closed = 0
    local fly = UI.Flyout:Create({ onClose = function() closed = closed + 1 end })
    local anchor = env.CreateFrame("Button")
    fly:SetItems(items())
    fly:Open(anchor)
    expect({ fly:IsOpen(), fly:IsShown(), UI.Flyout.Current() == fly }).toEqual({ true, true, true })
    fire(fly:GetItemRows()[3], "OnClick", "LeftButton")
    expect({ picked, fly:IsOpen() }).toEqual({ nil, true })
    fire(fly:GetItemRows()[1], "OnClick", "LeftButton")
    expect({ picked, fly:IsOpen(), fly:IsShown(), closed, UI.Flyout.Current() }).toEqual({ "Mining", false, false, 1, nil })
  end)

  it("closes on a click outside it, but not on itself or its anchor", function()
    local fly = UI.Flyout:Create()
    local anchor = env.CreateFrame("Button")
    fly:Open(anchor, { side = "RIGHT" })
    expect(ns.Events:Has("GLOBAL_MOUSE_DOWN")).toBe(true)
    fly.IsMouseOver = function() return true end
    ctl.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    fly.IsMouseOver = nil
    anchor.IsMouseOver = function() return true end
    ctl.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    expect(fly:IsOpen()).toBe(true)
    anchor.IsMouseOver = nil
    ctl.Fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    expect({ fly:IsOpen(), ns.Events:Has("GLOBAL_MOUSE_DOWN") }).toEqual({ false, false })
  end)

  it("closes on ESC and lets every other key through, out of combat", function()
    local fly = UI.Flyout:Create()
    local propagate = {}
    fly.SetPropagateKeyboardInput = function(_, p) propagate[#propagate + 1] = p end
    fly:Open(env.CreateFrame("Button"))
    expect(fly.keyboard).toBe(true)
    fire(fly, "OnKeyDown", "W")
    expect(fly:IsOpen()).toBe(true)
    fire(fly, "OnKeyDown", "ESCAPE")
    expect({ fly:IsOpen(), propagate }).toEqual({ false, { true, true, false } })
    ctl.inCombat = true
    fly:Open(env.CreateFrame("Button"))
    fire(fly, "OnKeyDown", "ESCAPE") -- in combat ESC goes to the game
    expect({ fly.keyboard, fly:IsOpen(), #propagate }).toEqual({ false, true, 3 })
    ctl.inCombat = false
    fly:Close()
  end)

  it("keeps one flyout open, toggles on its anchor and closes when the anchor hides", function()
    local a, b = UI.Flyout:Create(), UI.Flyout:Create()
    local anchor = env.CreateFrame("Button")
    a:Open(anchor)
    b:Open(env.CreateFrame("Button"))
    expect({ a:IsOpen(), b:IsOpen() }).toEqual({ false, true })
    b:Close()
    a:Toggle(anchor)
    expect(a:IsOpen()).toBe(true)
    a:Toggle(anchor)
    expect(a:IsOpen()).toBe(false)
    a:Open(anchor)
    fire(anchor, "OnHide")
    expect(a:IsOpen()).toBe(false)
  end)

  it("draws custom content with build", function()
    local built = 0
    local fly = UI.Flyout:Create({ build = function(content, f)
      built = built + 1
      return 80
    end })
    fly:Open(env.CreateFrame("Button"))
    expect({ built, fly:GetHeight() }).toEqual({ 1, 80 })
    fly:Close()
  end)
end)

describe("Segmented", function()
  local function languages(value)
    local state = { value = value or "enUS", sets = {} }
    local seg = UI.Segmented:Create(parent, {
      options = { { value = "trTR", text = "Türkçe" }, { value = "enUS", text = "English" } },
      get = function() return state.value end,
      set = function(v) state.value = v; state.sets[#state.sets + 1] = v end,
    })
    return seg, state
  end

  it("measures each choice and paints the active one", function()
    local seg = languages()
    local tr, en = seg.segments[1], seg.segments[2]
    -- "Türkçe" is 8 bytes in UTF-8 (ü, ç take two): 48 + 2 × 10; well: 2 + 68 + 2 + 62 + 2
    expect({ tr:GetWidth(), en:GetWidth(), seg:GetWidth(), seg:GetHeight(), tr:GetHeight() }).toEqual({ 68, 62, 136, 28, 24 })
    expect({ seg.fill.craftbuddyToken, seg.border.craftbuddyToken }).toEqual({ "bg.raised", "border.strong" })
    expect({ en.fill.craftbuddyToken, en.border.craftbuddyToken, en.label.craftbuddyToken }).toEqual({ "bg.selected", "border.strong", "text.primary" })
    expect({ tr.fill:IsShown(), tr.label.craftbuddyToken }).toEqual({ false, "text.secondary" })
    fire(tr, "OnEnter")
    expect(tr.label.craftbuddyToken).toBe("text.primary")
    fire(tr, "OnLeave")
  end)

  it("sets the value on click and ignores the active and disabled choices", function()
    local seg, state = languages()
    fire(seg.segments[2], "OnClick")
    fire(seg.segments[1], "OnClick")
    expect({ state.sets, seg.segments[1].active, seg.segments[2].active }).toEqual({ { "trTR" }, true, false })
    seg:SetOptionEnabled("enUS", false, "ACTION_WAYPOINT")
    fire(seg.segments[2], "OnClick")
    fire(seg.segments[2], "OnEnter")
    expect({ state.sets, seg.segments[2]:GetAlpha(), seg.segments[2].label.craftbuddyToken, tooltipLines() })
      .toEqual({ { "trTR" }, 0.4, "text.secondary", { "Set waypoint" } })
    fire(seg.segments[2], "OnLeave")
    seg:SetOptionEnabled("enUS", true)
    fire(seg.segments[2], "OnClick")
    expect(state.sets).toEqual({ "trTR", "enUS" })
    state.value = "trTR" -- changed elsewhere
    seg:Refresh()
    expect(seg.segments[1].active).toBe(true)
  end)

  it("leads a choice with a colour dot or a tinted glyph and fits it to its count", function()
    local seg = UI.Segmented:Create(parent, {
      options = { { value = "all", text = "All" }, { value = "orange", dot = "skill.optimal", text = "12" },
        { value = "up", icon = "upgrade", iconColor = "gear.up", text = "" } },
      get = function() return "all" end, set = function() end,
    })
    local dot, up = seg.segments[2], seg.segments[3]
    -- the dot 8 + 4 + "12" (2 × 6) + 2 × 10; the glyph 12 alone + 2 × 10
    expect({ dot:GetWidth(), up:GetWidth(), dot.mark:GetWidth(), up.mark:GetWidth() }).toEqual({ 44, 32, 8, 12 })
    expect({ dot.mark.texture.craftbuddyToken, up.mark.texture.craftbuddyToken, seg.segments[1].mark == nil })
      .toEqual({ "skill.optimal", "gear.up", true })
    seg:SetOptionTexts({ orange = "3", up = "1" })
    expect({ dot.label:GetText(), dot:GetWidth(), up.label:GetText(), up:GetWidth() }).toEqual({ "3", 38, "1", 42 })
    seg:SetOptionText("up", "")
    expect(up:GetWidth()).toBe(32)
  end)

  it("re-measures keyed choices after a language change", function()
    local seg = UI.Segmented:Create(parent, {
      options = { { value = "a", textKey = "ACTION_CLOSE" }, { value = "b", textKey = "NAV_SETTINGS" } },
      get = function() return "a" end, set = function() end,
    })
    expect({ seg.segments[1].label:GetText(), seg.segments[1]:GetWidth() }).toEqual({ "Close", 5 * 6 + 20 })
    tr()
    expect({ seg.segments[1].label:GetText(), seg.segments[1]:GetWidth() }).toEqual({ "Kapat", 5 * 6 + 20 })
    en()
  end)
end)

describe("Dropdown", function()
  local function provider(value)
    local state = { value = value, sets = {} }
    local dd = UI.Dropdown:Create(parent, {
      options = {
        { value = "auto", textKey = "ACTION_CLOSE" },
        { value = "tomtom", text = "TomTom", disabled = true, tooltip = "ACTION_WAYPOINT" },
        { value = "blizzard", textKey = "WAYPOINT_PROVIDER_BLIZZARD" },
      },
      get = function() return state.value end,
      set = function(v) state.value = v; state.sets[#state.sets + 1] = v end,
    })
    return dd, state
  end

  it("shows the current choice, or asks to choose", function()
    local dd = provider("blizzard")
    expect({ dd.label:GetText(), dd.label.craftbuddyToken, dd:GetHeight(), dd.chevronRotation }).toEqual({ "Blizzard map pin", "text.primary", 28, math.pi })
    -- the longest choice ("Blizzard map pin", 16 bytes) + 12 + 12 + chevron 10 + 8
    expect(dd:GetWidth()).toBe(160)
    local none = provider(nil)
    expect({ none.label:GetText(), none.label.craftbuddyToken }).toEqual({ "Choose…", "text.muted" })
  end)

  it("opens its choices under it with the current one checked, and sets the picked one", function()
    local dd, state = provider("auto")
    fire(dd, "OnClick", "LeftButton")
    local menu = dd.menu
    local rows = menu:GetItemRows()
    expect({ menu:IsOpen(), menu.side, dd.chevronRotation, #rows }).toEqual({ true, "BOTTOM", 0, 3 })
    expect({ rows[1].check:IsShown(), rows[2]:GetAlpha(), rows[3].check:IsShown() }).toEqual({ true, 0.4, false })
    fire(rows[2], "OnClick", "LeftButton") -- TomTom missing
    expect({ state.sets, menu:IsOpen() }).toEqual({ {}, true })
    fire(rows[3], "OnClick", "LeftButton")
    expect({ state.sets, menu:IsOpen(), dd.label:GetText(), dd.chevronRotation }).toEqual({ { "blizzard" }, false, "Blizzard map pin", math.pi })
    fire(dd, "OnClick", "LeftButton")
    fire(dd, "OnClick", "LeftButton")
    expect(menu:IsOpen()).toBe(false)
  end)

  it("switches a choice on and off, also while its menu is open", function()
    local dd, state = provider("auto")
    dd:SetOptionEnabled("tomtom", true)
    fire(dd, "OnClick", "LeftButton")
    fire(dd.menu:GetItemRows()[2], "OnClick", "LeftButton")
    expect(state.sets).toEqual({ "tomtom" })
    fire(dd, "OnClick", "LeftButton")
    dd:SetOptionEnabled("blizzard", false, "ACTION_WAYPOINT")
    local row = dd.menu:GetItemRows()[3]
    expect({ row.item.disabled, row.item.tooltip, row:GetAlpha() }).toEqual({ true, "ACTION_WAYPOINT", 0.4 })
  end)

  it("follows the language and can be disabled", function()
    local dd = provider("auto")
    tr()
    expect(dd.label:GetText()).toBe("Kapat")
    en()
    dd:SetEnabled(false)
    fire(dd, "OnClick", "LeftButton")
    expect({ dd.menu, dd:GetAlpha() }).toEqual({ nil, 0.4 })
  end)
end)

describe("Slider", function()
  it("snaps values to the step inside the range", function()
    local Snap = UI.Slider.Pure.Snap
    expect({ Snap(117, 80, 130, 5), Snap(131, 80, 130, 5), Snap(79, 80, 130, 5), Snap(82.4, 80, 130, 5), Snap(82.5, 80, 130, 5) })
      .toEqual({ 115, 130, 80, 80, 85 })
  end)

  local function scale()
    local state = { value = 100, sets = {} }
    local s = UI.Slider:Create(parent, { min = 80, max = 130, step = 5, format = UI.Slider.Percent,
      get = function() return state.value end,
      set = function(v) state.value = v; state.sets[#state.sets + 1] = v end })
    return s, state
  end

  it("shows the value with a percent sign on the language's side", function()
    local s = scale()
    -- track 160 + 12 + the widest value ("130%", 4 bytes)
    expect({ s.valueText:GetText(), s:GetWidth(), s.slider.fill.craftbuddyToken, s.slider.thumb.craftbuddyToken })
      .toEqual({ "100%", 160 + 12 + 24, "accent", "text.primary" })
    tr()
    expect(s.valueText:GetText()).toBe("%100")
    en()
  end)

  it("commits clicks at once and drags on release, never on a refresh", function()
    local s, state = scale()
    fire(s.slider, "OnValueChanged", 117)
    expect({ state.sets, s.valueText:GetText() }).toEqual({ { 115 }, "115%" })
    fire(s.slider, "OnMouseDown")
    fire(s.slider, "OnValueChanged", 100)
    fire(s.slider, "OnValueChanged", 106)
    expect({ state.sets, s.valueText:GetText() }).toEqual({ { 115 }, "105%" })
    fire(s.slider, "OnMouseUp")
    expect(state.sets).toEqual({ 115, 105 })
    state.value = 90
    s:Refresh()
    expect({ state.sets, s.valueText:GetText() }).toEqual({ { 115, 105 }, "90%" })
    s:SetEnabled(false)
    fire(s.slider, "OnValueChanged", 125)
    expect({ #state.sets, s:GetAlpha() }).toEqual({ 2, 0.4 })
    expect(#ctl.errors).toBe(0)
  end)
end)
