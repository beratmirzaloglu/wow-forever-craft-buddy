-- Card (04 §3): a raised surface for the smart suggestion ("BEST STOP").
--   default    bg.raised, border.subtle, overline muted
--   highlight  bg.raised washed with accent.soft, accent.rim border, overline in accent
--
--   ┌──────────────────────────────────────────────────────┐
--   │ BEST STOP                                             │
--   │ [icon 36]  Title (heading)                 2.9k yd ↗  │
--   │            Subtitle (body, secondary)   [⌖ Directions] │
--   └──────────────────────────────────────────────────────┘
--
--   local card = ns.UI.Card:Create(parent, { variant = "highlight", overlineKey = "CARD_BEST_STOP" })
--   card:SetPoint("TOPLEFT", ...); card:SetPoint("TOPRIGHT", ...)   -- the height follows the content
--   card:Bind({ icon = 135321, title = "…", subtitle = "…", distance = 2900, bearing = 0.3,
--               action = { textKey = "ACTION_DIRECTIONS", icon = "waypoint", onClick = fn(data) } })
--
-- card.body is the area under the overline; a caller that does not Bind can put its own content
-- there and call card:SetBodyHeight(h). The action's icon is fixed by the first Bind.
-- card:SetHeaderControl(toggle) puts a control at the right of the overline line (SettingRows).
--
-- Feature header (P23-2, 25 §4.1): with opts.titleKey the card has no overline but a header made of a
-- 20 px icon (opts.icon, optional), the title (heading, primary) and a description of up to two lines
-- (card:SetDescription(text); nil hides it), the header control centred on them. While the body is
-- empty (a switched-off feature) the card is only that header; otherwise a line parts it from the body.
--
--   ┌──────────────────────────────────────────────────────┐
--   │ [20]  Auto-repair (heading)                     [●]  │
--   │       Repairs your gear when you open a vendor       │
--   │ ──────────────────────────────────────────────────── │
--   │ body …                                               │
--   └──────────────────────────────────────────────────────┘
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local math_max = math.max

local Card = {}
ns.UI.Card = Card

Card.VARIANTS = {
  default = { fill = "bg.raised", border = "border.subtle", overline = "text.muted" },
  highlight = { fill = "bg.raised", wash = "accent.soft", border = "accent.rim", overline = "accent" },
}
local DISTANCE_LINE = 16 -- the distance + arrow line in the summary's right column

local Methods = {}

function Methods:SetVariant(variant)
  self.variant = Card.VARIANTS[variant] and variant or "default"
  local v = Card.VARIANTS[self.variant]
  Widgets.SetSurface(self, v.fill, v.border)
  Widgets.PaintOrHide(self.wash, v.wash)
  Widgets.TextColor(self.overline, v.overline)
end

-- Overline text in upper case (follows the language); nil hides it.
function Methods:SetOverline(key)
  if key then
    ns.UI.Text.SetUpper(self.overline, key)
    self.overline:Show()
  else
    ns.UI.Text.Clear(self.overline)
    self.overline:Hide()
  end
  self:Layout()
end

function Methods:SetBodyHeight(height)
  self.bodyHeight = height
  self:Layout()
end

-- A control at the right end of the overline's line (a Toggle that switches the card's subject
-- on and off); nil removes it. The line grows to the control's height, the overline centred on it.
function Methods:SetHeaderControl(control)
  if self.headerControl and self.headerControl ~= control then self.headerControl:Hide() end
  self.headerControl = control
  if control then
    control:SetParent(self)
    control:Show()
  end
  self:Layout()
end

-- The feature header: icon, title and description on the left, the header control on the right, all
-- centred on the taller of them. Returns the header's bottom, from the card's top.
local function layoutFeatureHeader(self, pad)
  local control = self.headerControl
  local left = pad
  if self.headIcon:IsShown() then left = pad + Theme.icon.category + Theme.space[3] end
  local right = pad
  if control then right = pad + (control.fitWidth or control:GetWidth() or 0) + Theme.space[3] end
  self.headTitle:ClearAllPoints()
  self.headTitle:SetPoint("TOPLEFT", self, "TOPLEFT", left, -pad)
  self.headTitle:SetPoint("TOPRIGHT", self, "TOPRIGHT", -right, -pad)
  local textHeight = Widgets.TextHeight(self.headTitle)
  if self.headDesc:IsShown() then
    self.headDesc:ClearAllPoints()
    self.headDesc:SetPoint("TOPLEFT", self.headTitle, "BOTTOMLEFT", 0, -2)
    self.headDesc:SetPoint("TOPRIGHT", self.headTitle, "BOTTOMRIGHT", 0, -2)
    textHeight = textHeight + 2 + Widgets.TextHeight(self.headDesc)
  end
  local block = math_max(textHeight, self.headIcon:IsShown() and Theme.icon.category or 0, control and control:GetHeight() or 0)
  local shift = math.floor((block - textHeight) / 2 + 0.5)
  if shift > 0 then
    self.headTitle:SetPoint("TOPLEFT", self, "TOPLEFT", left, -(pad + shift))
    self.headTitle:SetPoint("TOPRIGHT", self, "TOPRIGHT", -right, -(pad + shift))
  end
  local middle = -(pad + math.floor(block / 2 + 0.5))
  if self.headIcon:IsShown() then
    self.headIcon:ClearAllPoints()
    self.headIcon:SetPoint("LEFT", self, "TOPLEFT", pad, middle)
  end
  if control then
    control:ClearAllPoints()
    control:SetPoint("RIGHT", self, "TOPRIGHT", -pad, middle)
  end
  return pad + block
end

-- Places the body under the overline (and header control) and sizes the card around it.
function Methods:Layout()
  local pad = Theme.space[3]
  local top = pad
  local control = self.headerControl
  if self.headTitle then
    local bottom = layoutFeatureHeader(self, pad)
    local open = (self.bodyHeight or 0) > 0
    self.divider:SetShown(open)
    if not open then
      self.body:ClearAllPoints()
      self.body:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -bottom)
      self.body:SetPoint("TOPRIGHT", self, "TOPRIGHT", -pad, -bottom)
      self.body:SetHeight(0)
      self:SetHeight(bottom + pad)
      return
    end
    self.divider:ClearAllPoints()
    local gap = Theme.space[2]
    self.divider:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -(bottom + gap))
    self.divider:SetPoint("TOPRIGHT", self, "TOPRIGHT", -pad, -(bottom + gap))
    top = bottom + gap + 1
  elseif control then
    local line = math_max(self.overline:IsShown() and Widgets.TextHeight(self.overline) or 0, control:GetHeight() or 0)
    local middle = -(pad + math.floor(line / 2 + 0.5))
    self.overline:ClearAllPoints()
    self.overline:SetPoint("LEFT", self, "TOPLEFT", pad, middle)
    control:ClearAllPoints()
    control:SetPoint("RIGHT", self, "TOPRIGHT", -pad, middle)
    self.overlineCentred = true
    top = top + line + Theme.space[2]
  else
    if self.overlineCentred then -- the header control was removed: back to the plain overline
      self.overline:ClearAllPoints()
      self.overline:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -pad)
      self.overlineCentred = nil
    end
    if self.overline:IsShown() then top = top + Widgets.TextHeight(self.overline) + Theme.space[2] end
  end
  self.body:ClearAllPoints()
  self.body:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -top)
  self.body:SetPoint("TOPRIGHT", self, "TOPRIGHT", -pad, -top)
  self.body:SetHeight(self.bodyHeight)
  self:SetHeight(top + self.bodyHeight + pad)
end

-- The feature header's description (up to two lines); nil or "" hides it.
function Methods:SetDescription(text)
  if not self.headDesc then return end
  local shown = type(text) == "string" and text ~= ""
  self.headDesc:SetText(shown and text or "")
  self.headDesc:SetShown(shown)
  self:Layout()
end

-- The feature header's icon: a Theme glyph (tinted secondary) or a game icon; nil hides it.
function Methods:SetHeaderIcon(icon)
  if not self.headIcon then return end
  self.headIcon:SetIcon(icon)
  self.headIcon:SetShown(icon ~= nil)
  self:Layout()
end

---------------------------------------------------------------------------
-- Summary layout (Bind)
---------------------------------------------------------------------------

local function fontString(card, token, colorToken)
  local fs = card.body:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  Widgets.TextColor(fs, colorToken)
  return fs
end

local function createSummary(card)
  local body = card.body
  card.tile = Widgets.IconTile(body, Theme.icon.card)
  card.tile:SetPoint("LEFT", body, "LEFT", 0, 0)
  card.title = fontString(card, "heading", "text.primary")
  card.subtitle = fontString(card, "body", "text.secondary")
  card.arrow = ns.UI.DirectionArrow:Create(body)
  card.arrow:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -(DISTANCE_LINE - Theme.size.arrow) / 2)
  card.distance = fontString(card, "numeric", "text.primary")
  card.distance:SetJustifyH("RIGHT")
end

local function createAction(card, action)
  card.action = ns.UI.Button:Create(card.body, {
    variant = action.variant or "primary", textKey = action.textKey, icon = action.icon,
    onClick = function()
      local a = card.data and card.data.action
      if a and a.onClick then Util.SafeCallKeep("widgets:card", a.onClick, card.data) end
    end,
  })
  card.action:SetPoint("BOTTOMRIGHT", card.body, "BOTTOMRIGHT", 0, 0)
end

-- Distance or continent at the top right; returns the pixels it takes from the right edge.
local function bindDistance(card, data)
  local bearing = (data.distance and not data.otherContinent) and data.bearing or nil
  card.arrow:SetBearing(bearing)
  card.arrow:SetShown(bearing ~= nil)
  local inset = bearing and (Theme.size.arrow + Theme.space[1]) or 0
  card.distance:ClearAllPoints()
  if bearing then
    card.distance:SetPoint("RIGHT", card.arrow, "LEFT", -Theme.space[1], 0)
  else
    card.distance:SetPoint("TOPRIGHT", card.body, "TOPRIGHT", 0, 0)
  end
  if data.otherContinent then
    card.distance:SetFontObject(Theme.font("caption"))
    Widgets.TextColor(card.distance, "text.muted")
    card.distance:SetText(data.otherContinent)
  elseif data.distance then
    card.distance:SetFontObject(Theme.font("numeric"))
    Widgets.TextColor(card.distance, "text.primary")
    card.distance:SetText(ns.Services.Display.Distance(data.distance))
  else
    card.distance:SetText("")
  end
  local shown = data.otherContinent ~= nil or data.distance ~= nil
  card.distance:SetShown(shown)
  if shown then inset = inset + Widgets.TextWidth(card.distance) end
  return inset
end

function Methods:Bind(data)
  self.data = data
  if not self.tile then createSummary(self) end
  if data.action and not self.action then createAction(self, data.action) end

  self.tile:SetShown(data.icon ~= nil)
  self.tile:SetIcon(data.icon, data.iconDesaturated)
  self.title:SetText(data.title or "")
  self.subtitle:SetText(data.subtitle or "")
  self.subtitle:SetShown(data.subtitle ~= nil)

  local topInset = bindDistance(self, data)
  local bottomInset = 0
  if self.action then
    if data.action then
      self.action:SetTextKey(data.action.textKey, data.action.textArgs)
      self.action:Show()
      bottomInset = self.action.fitWidth or 0
    else
      self.action:Hide()
    end
  end

  local gap = Theme.space[3]
  local left, leftPoint, leftX = self.tile, "RIGHT", gap
  if not self.tile:IsShown() then left, leftPoint, leftX = self.body, "LEFT", 0 end
  self.titleInset = topInset > 0 and topInset + gap or 0
  self.subtitleInset = bottomInset > 0 and bottomInset + gap or 0
  self.title:ClearAllPoints()
  self.title:SetPoint("BOTTOMLEFT", left, leftPoint, leftX, 1)
  self.title:SetPoint("BOTTOMRIGHT", self.body, "RIGHT", -self.titleInset, 1)
  self.subtitle:ClearAllPoints()
  self.subtitle:SetPoint("TOPLEFT", left, leftPoint, leftX, -1)
  self.subtitle:SetPoint("TOPRIGHT", self.body, "RIGHT", -self.subtitleInset, -1)

  local column = DISTANCE_LINE
  if data.action then column = DISTANCE_LINE + Theme.space[1] + Theme.size.control end
  self:SetBodyHeight(math_max(Theme.icon.card, column))
end

-- After a language change: the distance, the button and the insets are measured again.
function Methods:Relayout()
  if self.data then
    self:Bind(self.data)
  else
    self:Layout()
  end
end

-- opts: variant ("default" | "highlight"), overlineKey, or titleKey (+ icon) for a feature header
function Card:Create(parent, opts)
  opts = opts or {}
  local card = CreateFrame("Frame", nil, parent)
  Widgets.Mix(card, Methods)
  Widgets.Surface(card, "card")
  card.skinKind = "inset" -- classic theme: the game's inset panel (ADR-081, UI/Widgets/Skin.lua)
  card.wash = Widgets.RoundedTexture(card, "BACKGROUND", "card", 1, 2)
  card.overline = card:CreateFontString(nil, "OVERLAY")
  card.overline:SetFontObject(Theme.font("overline"))
  card.overline:SetPoint("TOPLEFT", card, "TOPLEFT", Theme.space[3], -Theme.space[3])
  card.body = CreateFrame("Frame", nil, card)
  card.bodyHeight = 0
  if opts.titleKey then
    card.headTitle = card:CreateFontString(nil, "OVERLAY")
    card.headTitle:SetFontObject(Theme.font("heading"))
    card.headTitle:SetJustifyH("LEFT")
    card.headTitle:SetWordWrap(false)
    Widgets.TextColor(card.headTitle, "text.primary")
    ns.UI.Text.Set(card.headTitle, opts.titleKey)
    card.headDesc = card:CreateFontString(nil, "OVERLAY")
    card.headDesc:SetFontObject(Theme.font("caption"))
    card.headDesc:SetJustifyH("LEFT")
    card.headDesc:SetJustifyV("TOP")
    card.headDesc:SetWordWrap(true)
    if card.headDesc.SetMaxLines then card.headDesc:SetMaxLines(2) end
    Widgets.TextColor(card.headDesc, "text.secondary")
    card.headDesc:Hide()
    card.headIcon = Widgets.IconTile(card, Theme.icon.category)
    card.headIcon:SetShown(opts.icon ~= nil)
    if opts.icon then card.headIcon:SetIcon(opts.icon) end
    card.divider = Widgets.Line(card, "ARTWORK", "border.subtle")
    card.divider:Hide()
  end
  card:SetVariant(opts.variant)
  card:SetOverline(not opts.titleKey and opts.overlineKey or nil)
  Widgets.FollowLanguage(card)
  return card
end
