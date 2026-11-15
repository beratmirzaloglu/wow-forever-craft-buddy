-- Slider (04 §3, §4.7): a 4 px bg.selected track with an accent fill up to a 12 px thumb, and the
-- value on the right (font.numeric). The label follows the thumb while dragging; the value is
-- committed when the mouse is released, so a UI scale slider does not rescale the window under the
-- cursor. Values snap to the step.
--
--   local s = ns.UI.Slider:Create(parent, {
--     min = 80, max = 130, step = 5,
--     get = function() return db.uiScale * 100 end, set = function(v) db.uiScale = v / 100 end,
--     format = ns.UI.Slider.Percent,   -- "100%" / "%100"; default: the number
--   })
--   s:Refresh()   -- after the value changed elsewhere
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local ipairs, type = ipairs, type
local math_floor, math_max, math_min = math.floor, math.max, math.min

local Slider = {}
ns.UI.Slider = Slider

local Pure = {}
Slider.Pure = Pure

-- Clamps to [min, max] and rounds to the nearest step counted from min.
function Pure.Snap(value, min, max, step)
  value = math_max(min, math_min(max, value))
  if not step or step <= 0 then return value end
  return math_min(max, min + math_floor((value - min) / step + 0.5) * step)
end

-- "100%" in English, "%100" in Turkish.
function Slider.Percent(value)
  return L:F("VALUE_PERCENT", { value = Util.FormatNumber(value) })
end

local function plain(value)
  return Util.FormatNumber(value)
end

local Methods = {}

function Methods:Format(value)
  local ok, text = Util.SafeCallKeep("widgets:slider", self.format, value)
  return ok and text or ""
end

-- Shows a value without committing it.
function Methods:ShowValue(value)
  self.value = value
  self.valueText:SetText(self:Format(value))
end

local function commit(self, value)
  local ok, current = Util.SafeCallKeep("widgets:slider", self.get)
  if ok and current == value then return end
  Util.SafeCallKeep("widgets:slider", self.set, value)
end

function Methods:Refresh()
  local ok, value = Util.SafeCallKeep("widgets:slider", self.get)
  if not ok or type(value) ~= "number" then return end
  value = Pure.Snap(value, self.min, self.max, self.step)
  self.refreshing = true
  self.slider:SetValue(value)
  self.refreshing = false
  self:ShowValue(value)
end

-- The label gets the width of the longest value so the track does not move.
function Methods:Relayout()
  local widest = 0
  for _, v in ipairs({ self.min, self.max }) do
    self.valueText:SetText(self:Format(v))
    widest = math_max(widest, Widgets.TextWidth(self.valueText))
  end
  self.valueWidth = widest
  self.valueText:SetWidth(widest)
  self:SetWidth(self.trackWidth + Theme.space[3] + widest)
  self:Refresh()
end

function Methods:SetEnabled(enabled)
  self.enabled = enabled and true or false
  if self.enabled then self.slider:Enable() else self.slider:Disable() end
  self:SetAlpha(self.enabled and 1 or Theme.alpha.disabled)
end

local function onValueChanged(slider, value)
  local self = slider.owner
  value = Pure.Snap(value, self.min, self.max, self.step)
  self:ShowValue(value)
  if self.refreshing or not self.enabled then return end
  -- A release the slider never heard about (mouse let go elsewhere) ends the drag.
  if self.dragging and IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
    self.dragging, self.pending = false, nil
  end
  if self.dragging then
    self.pending = value
  else
    commit(self, value)
  end
end

local function onMouseDown(slider)
  slider.owner.dragging = true
end

local function onMouseUp(slider)
  local self = slider.owner
  self.dragging = false
  if self.pending ~= nil then
    local value = self.pending
    self.pending = nil
    commit(self, value)
  end
end

-- Classic theme (ADR-081): the game's slider bar and thumb (UISliderTemplate, UI/Widgets/Skin.lua) instead of the
-- thin track; the modern thumb, track and fill come back with the modern theme.
function Methods:ApplyTheme()
  local s = self.slider
  local thumb = ns.UI.Skin.Controls() and ns.UI.Skin.SliderBar(s, true) or nil
  if thumb then
    s.track:Hide()
    s.fill:Hide()
    s.thumb:Hide()
    s:SetHeight(ns.UI.Skin.SLIDER_HEIGHT)
    s:SetThumbTexture(thumb)
    thumb:Show()
  else
    ns.UI.Skin.SliderBar(s, false)
    if s.skinSlider then s.skinSlider.thumb:Hide() end
    s.track:Show()
    s.fill:Show()
    s:SetHeight(Theme.size.sliderThumb)
    s:SetThumbTexture(s.thumb)
    s.thumb:Show()
  end
end

local function onEnter(slider) Widgets.Paint(slider.thumb, slider.owner.enabled and "accent" or "text.primary") end
local function onLeave(slider) Widgets.Paint(slider.thumb, "text.primary") end

-- opts: min, max, step, get(), set(value), format(value) -> text, width (track), disabled
function Slider:Create(parent, opts)
  local w = CreateFrame("Frame", nil, parent)
  Widgets.Mix(w, Methods)
  w.min, w.max, w.step = opts.min or 0, opts.max or 100, opts.step or 1
  w.get, w.set, w.format = opts.get, opts.set, opts.format or plain
  w.trackWidth = opts.width or Theme.size.sliderWidth
  w.enabled = opts.disabled ~= true
  w:SetHeight(Theme.size.control)

  local s = CreateFrame("Slider", nil, w)
  s.owner = w
  w.slider = s
  s:SetOrientation("HORIZONTAL")
  s:SetMinMaxValues(w.min, w.max)
  s:SetValueStep(w.step)
  s:SetObeyStepOnDrag(true)
  s:SetSize(w.trackWidth, Theme.size.sliderThumb)
  s:SetPoint("LEFT", w, "LEFT", 0, 0)
  s:SetHitRectInsets(0, 0, -Theme.space[1], -Theme.space[1])

  s.track = s:CreateTexture(nil, "BACKGROUND")
  s.track:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(s.track, "bg.selected")
  s.track:SetHeight(Theme.size.sliderTrack)
  s.track:SetPoint("LEFT", s, "LEFT", 0, 0)
  s.track:SetPoint("RIGHT", s, "RIGHT", 0, 0)

  s.thumb = s:CreateTexture(nil, "OVERLAY")
  s.thumb:SetTexture(Theme.texture("pin"))
  s.thumb:SetSize(Theme.size.sliderThumb, Theme.size.sliderThumb)
  Widgets.Paint(s.thumb, "text.primary")
  s:SetThumbTexture(s.thumb)

  s.fill = s:CreateTexture(nil, "ARTWORK")
  s.fill:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(s.fill, "accent")
  s.fill:SetHeight(Theme.size.sliderTrack)
  s.fill:SetPoint("LEFT", s.track, "LEFT", 0, 0)
  s.fill:SetPoint("RIGHT", s.thumb, "CENTER", 0, 0)

  w.valueText = w:CreateFontString(nil, "OVERLAY")
  w.valueText:SetFontObject(Theme.font("numeric"))
  w.valueText:SetJustifyH("RIGHT")
  w.valueText:SetPoint("LEFT", s, "RIGHT", Theme.space[3], 0)
  Widgets.TextColor(w.valueText, "text.primary")

  s:SetScript("OnValueChanged", onValueChanged)
  s:SetScript("OnMouseDown", onMouseDown)
  s:SetScript("OnMouseUp", onMouseUp)
  s:SetScript("OnEnter", onEnter)
  s:SetScript("OnLeave", onLeave)

  w:SetEnabled(w.enabled)
  if ns.UI.Skin.Controls() then w:ApplyTheme() end
  w:Relayout()
  Widgets.FollowLanguage(w)
  Widgets.FollowTheme(w, "ApplyTheme")
  return w
end
