-- Toggle (04 §3): a 28 × 16 switch, accent while on, with an optional label to its right. The state
-- lives with the caller (get/set), so the switch always shows the truth (e.g. a setting the quick
-- menu changed too); call Refresh after outside changes.
--
--   ns.UI.Toggle:Create(parent, { labelKey = "ACTION_SHOW_ON_MINIMAP",
--     get = function() return Tracking:IsEnabled(id) end, set = function(on) Tracking:SetEnabled(id, on) end })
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

-- Repaints from get().
function Methods:Refresh()
  local on = self:GetChecked()
  local size = Theme.size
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
  local width = Theme.size.toggleWidth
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
  self:Refresh()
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
  t:SetEnabled(t.enabled)
  t:Fit()
  Widgets.FollowLanguage(t)
  return t
end
