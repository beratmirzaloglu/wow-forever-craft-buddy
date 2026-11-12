-- Setting rows and cards (docs/04-UI-UX.md §4.7), shared by the Settings page and module pages
-- that are made of settings (Conveniences, docs/13-FEATURE-CONVENIENCES.md §Sayfa). A row is a
-- label, an optional description (up to two lines, P23-4) and a control on the right; a card is a
-- Card with an overline, its rows and, optionally, a switch in its header.
--
-- Row definitions:
--   { type = "toggle",    labelKey, descKey | desc(), get, set, enabled() }
--   { type = "range",     labelKey, descKey, min, max, step, format, get, set }
--   { type = "segmented", labelKey, descKey, options, get, set, optionEnabled(value) -> ok, tooltip }
--   { type = "select",    labelKey, descKey, options, get, set, optionEnabled(value) -> ok, tooltip }  -- a Dropdown
--   { type = "button",    labelKey, descKey, buttonKey, variant, onClick(button) }
--   { type = "value",     labelKey, value() }                               -- text on the right
--   { type = "info",      labelKey, descKey | desc() }                      -- words only
--   { type = "notice",    labelKey, descKey | desc(), buttonKey, onClick }  -- a warning band (P23-5): another
--                         addon does the same; the button turns CraftBuddy's side off
--   { type = "link",      labelKey | label(), desc(), icon, linkKey, onClick }  -- goes to another page (P23-5,
--                         a reminder that now lives on the Reminders page): the whole row is a button
--   { type = "custom",    create(row) -> frame, layout(frame, locked) -> height }  -- anything else,
--                         across the whole row (an item list); no label, no control
--   visible() hides a row; badge() -> variant, textKey adds a badge.
--   label() in place of labelKey: a text that is not translated (a spell name from the client);
--   icon() -> game icon or Theme glyph shows a small icon left of the label (the buff rows, P12-11).
--
-- Card groups: { id, titleKey, rows = { def, ... }, visible(), switch = { get, set }, locked() }
--   switch puts a Toggle in the card's header; while it is off every row is dimmed and locked.
--   locked() dims and locks the rows the same way, for a card that depends on another card's
--   switch (the Info Bar's elements while the bar is off).
--   Like a row's set, switch.set only writes the setting: the page lays the card out again when
--   it hears the change (CRAFTBUDDY_SETTINGS_CHANGED).
--   Feature card (P23-2, 25 §4.1): a group with icon and/or descKey | desc() gets the Card's feature
--   header (icon, title, description) instead of the overline. While its switch is off it folds to
--   that header: the rows are hidden, not dimmed. section = "KEY" groups cards under a heading
--   (CardPage).
--
--   local card = ns.UI.SettingRows:CreateCard(parent, group)
--   if ns.UI.SettingRows:LayoutCard(card) then card:SetPoint(...) end   -- reads every value again
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local UI = ns.UI
local ipairs, math_max, math_ceil = ipairs, math.max, math.ceil

local SettingRows = {}
UI.SettingRows = SettingRows

SettingRows.DESC_LINES = 2 -- a description wraps to two lines, then ends in "…" (P23-4)
local NOTICE_ICON = 14

local function fontString(parent, token, colorToken)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  Widgets.TextColor(fs, colorToken)
  return fs
end

-- A description: wraps to DESC_LINES lines.
local function wrapping(parent, token, colorToken)
  local fs = fontString(parent, token, colorToken)
  fs:SetJustifyV("TOP")
  fs:SetWordWrap(true)
  if fs.SetMaxLines then fs:SetMaxLines(SettingRows.DESC_LINES) end
  return fs
end

-- Calls a row's callback; a failing one is reported once and then left out (Util.SafeCallAs).
local function call(fn, ...)
  if fn then
    local ok, a, b = Util.SafeCallKeep("settings:row", fn, ...)
    if ok then return a, b end
  end
end
SettingRows.Call = call

local function createControl(row, def)
  local t = def.type
  if t == "toggle" then
    return UI.Toggle:Create(row, { get = def.get, set = def.set })
  elseif t == "range" then
    return UI.Slider:Create(row, { min = def.min, max = def.max, step = def.step, format = def.format,
      get = def.get, set = def.set })
  elseif t == "segmented" then
    return UI.Segmented:Create(row, { options = def.options, get = def.get, set = def.set })
  elseif t == "select" then
    return UI.Dropdown:Create(row, { options = def.options, get = def.get, set = def.set,
      bounds = UI.MainFrame:GetWindow() })
  elseif t == "button" or (t == "notice" and def.buttonKey) then
    return UI.Button:Create(row, { variant = def.variant or "secondary", textKey = def.buttonKey, onClick = def.onClick })
  elseif t == "value" then
    return fontString(row, "numeric", "text.secondary")
  end
end

---------------------------------------------------------------------------
-- Notice band (another addon does the same) and link row (to another page)
---------------------------------------------------------------------------

local function createNotice(row)
  row.band = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  Widgets.Paint(row.band, "warning.rim")
  row.bandFill = Widgets.RoundedTexture(row, "BACKGROUND", "control", 1, 1)
  Widgets.Paint(row.bandFill, "warning.soft")
  row.glyph = row:CreateTexture(nil, "ARTWORK")
  row.glyph:SetTexture(Theme.texture("alert"))
  row.glyph:SetSize(NOTICE_ICON, NOTICE_ICON)
  Widgets.Paint(row.glyph, "warning")
end

local function onLinkEnter(row) Widgets.PaintOrHide(row.hover, "bg.hover") end
local function onLinkLeave(row) Widgets.PaintOrHide(row.hover, nil) end
local function onLinkClick(row)
  if row.def.onClick then Util.SafeCallKeep("settings:link", row.def.onClick, row.def) end
end

local function createLink(row, def)
  row.hover = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  Widgets.PaintOrHide(row.hover, nil)
  row.glyph = row:CreateTexture(nil, "ARTWORK")
  row.glyph:SetTexture(Theme.texture(def.icon or "bell"))
  row.glyph:SetSize(Theme.icon.inline, Theme.icon.inline)
  row.glyph:SetPoint("LEFT", row, "LEFT", 0, 0)
  Widgets.Paint(row.glyph, "text.secondary")
  row.arrow = row:CreateTexture(nil, "ARTWORK")
  row.arrow:SetTexture(Theme.texture("next"))
  row.arrow:SetSize(Theme.size.chevron + 2, Theme.size.chevron + 2)
  row.arrow:SetPoint("RIGHT", row, "RIGHT", -Theme.space[1], 0)
  Widgets.Paint(row.arrow, "accent")
  row.go = fontString(row, "button", "accent")
  row.go:SetJustifyH("RIGHT")
  row.go:SetPoint("RIGHT", row.arrow, "LEFT", -Theme.space[1], 0)
  ns.UI.Text.Set(row.go, def.linkKey or "ACTION_OPEN")
  row:RegisterForClicks("LeftButtonUp")
  row:SetScript("OnEnter", onLinkEnter)
  row:SetScript("OnLeave", onLinkLeave)
  row:SetScript("OnClick", onLinkClick)
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------

local onRowSize -- below: a row that got a new width lays its page out again

function SettingRows:CreateRow(parent, def)
  local row = CreateFrame(def.type == "link" and "Button" or "Frame", nil, parent)
  row:SetScript("OnSizeChanged", onRowSize)
  row.def = def
  row.line = Widgets.Line(row, "ARTWORK", "border.subtle")
  row.line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
  row.line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
  if def.type == "custom" then
    row.custom = call(def.create, row)
    if row.custom then
      row.custom:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -Theme.space[2])
      row.custom:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    end
    return row
  end
  if def.type == "notice" then createNotice(row) end
  if def.type == "link" then createLink(row, def) end
  row.label = fontString(row, "strong", "text.primary")
  if def.labelKey then ns.UI.Text.Set(row.label, def.labelKey) end
  if def.icon and def.type ~= "link" then
    row.icon = Widgets.IconTile(row, Theme.icon.inline)
    row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
  end
  if def.descKey or def.desc then
    row.desc = wrapping(row, "caption", def.type == "notice" and "text.secondary" or "text.muted")
    if def.descKey then ns.UI.Text.Set(row.desc, def.descKey) end
  end
  row.control = createControl(row, def)
  if row.control then
    local inset = def.type == "notice" and -Theme.space[2] or 0
    row.control:SetPoint("RIGHT", row, "RIGHT", inset, 0)
  end
  if def.badge then
    row.badge = UI.Badge:Create(row, { text = "" })
    row.badge:SetPoint("RIGHT", row.control or row, row.control and "LEFT" or "RIGHT", -Theme.space[2], 0)
  end
  if def.type ~= "link" then
    -- A description cut short ("…") shows in full on hover.
    row:EnableMouse(true)
    UI.Tooltip:Attach(row, function()
      if row.desc and row.desc.IsTruncated and row.desc:IsTruncated() then
        return { { row.label:GetText(), "text.primary" }, { row.desc:GetText(), "text.secondary", wrap = true } }
      end
    end)
  end
  return row
end

local function controlWidth(row)
  local c = row.control
  if not c then return 0 end
  if row.def.type == "value" then return Widgets.TextWidth(c) end
  return c.fitWidth or c:GetWidth() or 0
end

-- Height of a row's label and description, laid out from `top`; the label and description are
-- anchored there, `left` and `inset` from the sides.
-- The row's width before the client has laid it out: its own, else its card's (less the card's padding).
local function rowWidth(row)
  local w = row:GetWidth() or 0
  if w > 0 then return w end
  local parent = row:GetParent()
  w = parent and parent:GetWidth() or 0
  return w > 0 and (w - 2 * Theme.space[4]) or 0
end

-- The text is placed at an explicit width (one anchor and SetWidth): a wrapped string measured with two anchors
-- before the client resolved them reads as one line, and the row came out too short (0.2.0-test.4).
-- While the row's width is not known yet (the page is still being laid out: 0.2.0-test.8 cut the labels to "Sho…"),
-- the text hangs on two anchors as before, and the page lays out again once the row has its width (the row's
-- OnSizeChanged below).
SettingRows.MIN_TEXT = 80
local function placeText(row, top, left, inset)
  local known = rowWidth(row) - left - inset
  local width = known >= SettingRows.MIN_TEXT and known or nil
  row.measuredFor = width and row:GetWidth() or nil
  row.label:ClearAllPoints()
  row.label:SetPoint("TOPLEFT", row, "TOPLEFT", left, -top)
  if width then row.label:SetWidth(width) else
    row.label:SetWidth(0)
    row.label:SetPoint("TOPRIGHT", row, "TOPRIGHT", -inset, -top)
  end
  local height = Widgets.TextHeight(row.label)
  if row.desc then
    row.desc:ClearAllPoints()
    row.desc:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -2)
    if width then row.desc:SetWidth(width) else
      row.desc:SetWidth(0)
      row.desc:SetPoint("TOPRIGHT", row.label, "BOTTOMRIGHT", 0, -2)
    end
    if (row.desc:GetText() or "") ~= "" then height = height + 2 + Widgets.TextHeight(row.desc) end
  end
  return height
end

-- A row that got a width it was not measured for asks the page around it to lay out again.
onRowSize = function(row, w)
  if not w or w <= 0 or (row.measuredFor and math.abs(w - row.measuredFor) < 2) then return end
  local p = row:GetParent()
  while p do
    if type(p.Schedule) == "function" then p:Schedule(); return end
    p = p:GetParent()
  end
end

-- Lays out a row's text block centred in a row at least `minHeight` tall; returns the height.
local function layoutText(row, left, inset, minHeight)
  local textHeight = placeText(row, 0, left, inset)
  local height = math_max(minHeight, math_ceil(textHeight + 2 * Theme.space[2]))
  placeText(row, math.floor((height - textHeight) / 2 + 0.5), left, inset)
  return height
end

-- Reads every value again and lays the row out for the current language. locked: the card's
-- switch is off, so the row is dimmed and its control takes no input. Returns the row's height.
function SettingRows:RefreshRow(row, locked)
  local def = row.def
  if def.type == "custom" then
    local height = row.custom and call(def.layout, row.custom, locked) or 0
    height = height + 2 * Theme.space[2]
    row:SetHeight(height)
    return height
  end
  local enabled = not locked
  if enabled and def.enabled then enabled = call(def.enabled) ~= false end
  local c, t = row.control, def.type
  local wasLocked = row.locked
  row.locked = locked or nil
  if def.label then row.label:SetText(call(def.label) or "") end
  if row.icon then
    row.icon:SetIcon(call(def.icon))
    row.icon:SetAlpha(enabled and 1 or Theme.alpha.disabled)
  end
  if row.desc and def.desc then row.desc:SetText(call(def.desc) or "") end
  -- Controls are measured here too: the language may have changed their width.
  if (t == "segmented" or t == "select") and (def.optionEnabled or locked or wasLocked) then
    for _, option in ipairs(def.options) do
      local ok, tooltip = true, nil
      if def.optionEnabled then ok, tooltip = call(def.optionEnabled, option.value) end
      local optionOk = not locked and ok ~= false
      c:SetOptionEnabled(option.value, optionOk, (not locked and ok == false) and tooltip or nil)
    end
  end
  if t == "toggle" then
    c:SetEnabled(enabled)
  elseif t == "range" or t == "select" then
    c:SetEnabled(enabled)
    c:Relayout()
  elseif t == "segmented" then
    c:Relayout()
  elseif t == "button" or (t == "notice" and c) then
    if locked or wasLocked then c:SetEnabled(not locked) end
    c:Fit()
  elseif t == "value" then
    c:SetText(call(def.value) or "")
  end
  Widgets.TextColor(row.label, enabled and "text.primary" or "text.muted")

  local inset = 0
  if c then inset = controlWidth(row) + Theme.space[3] end
  if row.badge then
    local variant, key = call(def.badge)
    if key then
      row.badge:SetVariant(variant)
      row.badge:SetTextKey(key)
      row.badge:Show()
      inset = inset + (row.badge.fitWidth or 0) + Theme.space[2]
    else
      ns.UI.Text.Clear(row.badge.label)
      row.badge:Hide()
    end
  end

  local left = row.icon and (Theme.icon.inline + Theme.space[2]) or 0
  local height
  if t == "notice" then
    -- The band sits inside the row with a little room above and below; text starts after the glyph.
    local gap = Theme.space[2]
    left = gap + NOTICE_ICON + Theme.space[2]
    inset = inset + gap
    local textHeight = placeText(row, gap + Theme.space[2], left, inset)
    height = math_max(Theme.size.settingRow, math_ceil(textHeight + 2 * Theme.space[2] + 2 * gap))
    row.band:ClearAllPoints()
    row.band:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -gap)
    row.band:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, gap)
    row.bandFill:ClearAllPoints()
    row.bandFill:SetPoint("TOPLEFT", row.band, "TOPLEFT", 1, -1)
    row.bandFill:SetPoint("BOTTOMRIGHT", row.band, "BOTTOMRIGHT", -1, 1)
    row.glyph:ClearAllPoints()
    row.glyph:SetPoint("TOPLEFT", row, "TOPLEFT", gap, -(gap + Theme.space[2]))
  elseif t == "link" then
    inset = Widgets.TextWidth(row.go) + Theme.space[1] + Theme.size.chevron + 2 + Theme.space[3]
    left = Theme.icon.inline + Theme.space[2]
    height = layoutText(row, left, inset, Theme.size.settingRow)
    row.hover:ClearAllPoints()
    row.hover:SetPoint("TOPLEFT", row, "TOPLEFT", -Theme.space[1], -2)
    row.hover:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", Theme.space[1], 2)
  else
    height = layoutText(row, left, inset, row.desc and Theme.size.rowHeight or Theme.size.settingRow)
  end
  row.textInset = inset
  row:SetHeight(height)
  return height
end

---------------------------------------------------------------------------
-- Cards
---------------------------------------------------------------------------

-- The notice that another addon does the same (P23-5): shown while one is loaded. names() lists them;
-- textKey has {addons}; turnOff (optional) switches CraftBuddy's side off from the band's button.
function SettingRows.OtherAddons(names, textKey, turnOff)
  return { type = "notice", labelKey = "CONV_OTHER_ADDON",
    desc = function() return ns.L:F(textKey, { addons = table.concat(names(), ns.L.LIST_COMMA) }) end,
    visible = function() return #names() > 0 end,
    buttonKey = turnOff and "ACTION_TURN_OFF_HERE" or nil,
    onClick = turnOff and function() turnOff() end or nil }
end

local function isFeature(group)
  return group.icon ~= nil or group.descKey ~= nil or group.desc ~= nil
end
SettingRows.IsFeature = isFeature

-- A Card for a group: overline (or the feature header), rows and (group.switch) a Toggle in the header.
function SettingRows:CreateCard(parent, group)
  local card
  if isFeature(group) then
    card = UI.Card:Create(parent, { titleKey = group.titleKey, icon = group.icon })
    card.feature = true
  else
    -- a plain card that is its section's only card does not repeat the section's name
    local overline = group.titleKey
    if group.section and group.section == group.titleKey then overline = nil end
    card = UI.Card:Create(parent, { overlineKey = overline })
  end
  card.group, card.rows = group, {}
  for i, def in ipairs(group.rows or {}) do card.rows[i] = self:CreateRow(card.body, def) end
  if group.switch then
    card.switch = UI.Toggle:Create(card, { get = group.switch.get, set = group.switch.set })
    card:SetHeaderControl(card.switch)
  end
  return card
end

-- Shows the card's visible rows, stacked, and sizes the card. Returns true when the card is
-- shown: group.visible() allows it and it has a visible row (a feature card is shown without one:
-- its header is the card). A switched-off feature card folds to its header. The caller places it.
function SettingRows:LayoutCard(card)
  local group = card.group
  local shown = group.visible == nil or call(group.visible) ~= false
  local locked = false
  if card.switch then
    card.switch:Refresh()
    locked = not card.switch:GetChecked()
  end
  local folded = card.feature and card.switch ~= nil and locked
  if not locked and group.locked then locked = call(group.locked) == true end
  if card.feature then
    local desc = group.desc and call(group.desc) or (group.descKey and ns.L[group.descKey]) or nil
    card:SetDescription(desc)
  end
  local bodyHeight, last = 0, nil
  for _, row in ipairs(card.rows) do
    local visible = shown and (row.def.visible == nil or call(row.def.visible) ~= false)
    if visible and folded then
      self:RefreshRow(row, true) -- folded away, but its controls are locked like a dimmed card's
      visible = false
    end
    row:SetShown(visible)
    if visible then
      local h = self:RefreshRow(row, locked)
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, -bodyHeight)
      row:SetPoint("RIGHT", card.body, "RIGHT", 0, 0)
      row.line:Show()
      bodyHeight = bodyHeight + h
      last = row
    end
  end
  if last then last.line:Hide() end
  card.folded = folded or nil
  card:SetShown(shown and (last ~= nil or card.feature == true))
  if card:IsShown() then card:SetBodyHeight(bodyHeight) end
  return card:IsShown()
end
