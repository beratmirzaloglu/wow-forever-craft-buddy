-- Toggle (04 §3): a 28 × 16 switch, accent while on, with an optional label to its right. The state
-- lives with the caller (get/set), so the switch always shows the truth (e.g. a setting the quick
-- menu changed too); call Refresh after outside changes.
--
--   ns.UI.Toggle:Create(parent, { labelKey = "ACTION_SHOW_ON_MINIMAP",
--     get = function() return Tracking:IsEnabled(id) end, set = function(on) Tracking:SetEnabled(id, on) end })
--
-- Classic theme (ADR-081): the game's check box (UICheckButtonTemplate, UI/Widgets/Skin.lua), 26 × 26, its label
-- gold and white on hover.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets

local Toggle = {}
ns.UI.Toggle = Toggle

local THUMB_MARGIN = 2 -- 04: the thumb sits 2 px inside the track

local Methods = {}

function Methods:GetChecked()
  local ok, on = Util.SafeCallKeep("widgets:toggle:get", self.get)
  return ok and on == true
end

-- The switch's size for the theme in use: the 28 × 16 switch, or the 26 × 26 check box.
local function boxSize()
  if ns.UI.Skin.Controls() then return ns.UI.Skin.CHECK_SIZE, ns.UI.Skin.CHECK_SIZE end
  return Theme.size.toggleWidth, Theme.size.toggleHeight
end

-- Repaints from get().
function Methods:Refresh()
  local on = self:GetChecked()
  local size = Theme.size
  local Skin = ns.UI.Skin
  local w, h = boxSize()
  if self.track:GetWidth() ~= w or self.track:GetHeight() ~= h then
    self.track:SetSize(w, h)
    self:SetHeight(h)
    if self.fitWidth then self:Fit() end
  end
  if Skin.Controls() then
    Widgets.SetSurface(self.track, nil, nil)
    self.thumb:Hide()
    Skin.CheckBox(self.track, true, on, self.hovered == true, self.pressed == true, self.enabled)
    if self.label then
      Widgets.TextColor(self.label, (self.enabled and self.hovered) and "text.primary" or "text.heading")
    end
    self:SetAlpha(self.enabled and 1 or Theme.alpha.disabled)
    return
  end
  Skin.CheckBox(self.track, false)
  self.thumb:Show()
  Widgets.SetSurface(self.track, on and "accent" or "bg.selected", on and "accent" or "border.strong")
  Widgets.Paint(self.thumb, on and "text.onAccent" or "text.muted")
  self.thumbOffset = on and (size.toggleWidth - THUMB_MARGIN - size.toggleThumb) or THUMB_MARGIN
  self.thumb:ClearAllPoints()
  self.thumb:SetPoint("LEFT", self.track, "LEFT", self.thumbOffset, 0)
  if self.label then
    Widgets.TextColor(self.label, (self.enabled and self.hovered) and "text.primary" or "text.secondary")
  end
  self:SetAlpha(self.enabled and 1 or Theme.alpha.disabled)
end

function Methods:SetChecked(on)
  if not self.enabled then return end
  Util.SafeCallKeep("widgets:toggle:set", self.set, on and true or false)
  self:Refresh()
end

function Methods:SetEnabled(enabled)
  self.enabled = enabled and true or false
  if self.enabled then self:Enable() else self:Disable() end
  self:Refresh()
end

function Methods:IsEnabled()
  return self.enabled
end

-- Width = switch + gap + label.
function Methods:Fit()
  local width = boxSize()
  if self.label then width = width + Theme.space[2] + Widgets.TextWidth(self.label) end
  self:SetWidth(width)
  self.fitWidth = width
end
Methods.Relayout = Methods.Fit

local function onClick(self)
  if self.enabled then self:SetChecked(not self:GetChecked()) end
end
local function onEnter(self)
  self.hovered = true
  self:Refresh()
end
local function onLeave(self)
  self.hovered = false
  self.pressed = false
  self:Refresh()
end
local function onMouseDown(self)
  self.pressed = true
  if ns.UI.Skin.Controls() then self:Refresh() end
end
local function onMouseUp(self)
  self.pressed = false
  if ns.UI.Skin.Controls() then self:Refresh() end
end

-- opts: get() -> bool, set(bool), labelKey (optional), disabled
function Toggle:Create(parent, opts)
  assert(type(opts) == "table" and type(opts.get) == "function" and type(opts.set) == "function",
    "Toggle needs get and set")
  local size = Theme.size
  local t = CreateFrame("Button", nil, parent)
  Widgets.Mix(t, Methods)
  t.get, t.set, t.enabled = opts.get, opts.set, opts.disabled ~= true
  t:SetHeight(size.toggleHeight)

  t.track = CreateFrame("Frame", nil, t)
  t.track:SetSize(size.toggleWidth, size.toggleHeight)
  t.track:SetPoint("LEFT", t, "LEFT", 0, 0)
  Widgets.Surface(t.track, size.toggleHeight / 2) -- a pill: radius = half the height
  t.thumb = t.track:CreateTexture(nil, "ARTWORK")
  t.thumb:SetTexture(Theme.texture("pin"))
  t.thumb:SetSize(size.toggleThumb, size.toggleThumb)

  if opts.labelKey then
    t.label = t:CreateFontString(nil, "OVERLAY")
    t.label:SetFontObject(Theme.font("caption"))
    t.label:SetPoint("LEFT", t.track, "RIGHT", Theme.space[2], 0)
    ns.UI.Text.Set(t.label, opts.labelKey, opts.labelArgs)
  end

  t:RegisterForClicks("LeftButtonUp")
  t:SetScript("OnClick", onClick)
  t:SetScript("OnEnter", onEnter)
  t:SetScript("OnLeave", onLeave)
  t:SetScript("OnMouseDown", onMouseDown)
  t:SetScript("OnMouseUp", onMouseUp)
  t:SetEnabled(t.enabled)
  t:Fit()
  Widgets.FollowLanguage(t)
  Widgets.FollowTheme(t, "Refresh")
  return t
end
