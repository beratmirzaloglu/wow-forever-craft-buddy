-- Segmented (04 §3, §4.7): 2–5 choices side by side in a bg.raised well with a strong rim (2 px
-- padding and gaps). The active choice sits on bg.selected with a rim; the others are secondary
-- text that turns primary on hover. A disabled choice is dimmed, cannot be picked and explains why
-- in a tooltip (TomTom missing). Each choice is as wide as its text + 10 px a side.
-- A choice can lead with a mark (P35, the skill-up guide's filters): dot = a colour token (an 8 px dot),
-- or icon = a Theme glyph tinted with iconColor (text.primary when not given). Its text may then be
-- short (a count) or empty; tooltip (a key, lines or a function) says what it is.
--
--   local seg = ns.UI.Segmented:Create(parent, {
--     options = {
--       { value = "trTR", text = "Türkçe" }, { value = "enUS", text = "English" },   -- own language
--       { value = "none", textKey = "WAYPOINT_OFF", disabled = true, tooltip = "WHY_KEY" },
--     },
--     get = function() return value end, set = function(value) … end,
--   })
--   seg:Refresh()                       -- after the value changed elsewhere
--   seg:SetOptionEnabled("tomtom", false, "WHY_KEY")   -- the tooltip as given (nil: none)
--   seg:SetOptionText("optimal", "12")  -- a choice's own text (a count); "" leaves only its mark
--   seg:SetOptionTexts({ optimal = "12", easy = "3" })   -- several, laid out once
--
-- Classic theme (ADR-081): each choice is a red panel button, the chosen one pressed in with white text, the others
-- gold (UI/Widgets/Skin.lua); the well is not drawn.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local ipairs = ipairs

local Segmented = {}
ns.UI.Segmented = Segmented

local INSET = 2 -- the well's padding and the gap between choices (mockup)

local Methods = {}

function Methods:GetValue()
  local ok, value = Util.SafeCallKeep("widgets:segmented", self.get)
  if ok then return value end
end

local function paintSegment(seg, active)
  local option = seg.option
  local hover = seg.hovered and not option.disabled
  local Skin = ns.UI.Skin
  if Skin.Controls() then
    Widgets.SetSurface(seg, nil, nil)
    local state = (active and "pressed") or (hover and "hover") or "normal"
    local token = Skin.PanelButton(seg, true, state, not option.disabled)
    Widgets.TextColor(seg.label, active and "text.primary" or token)
    seg:SetAlpha(1)
    return
  end
  Skin.PanelButton(seg, false)
  Widgets.SetSurface(seg, active and "bg.selected" or nil, active and "border.strong" or nil)
  Widgets.TextColor(seg.label, (active or hover) and "text.primary" or "text.secondary")
  seg:SetAlpha(option.disabled and Theme.alpha.disabled or 1)
end

-- Repaints every choice for the current value.
function Methods:Refresh()
  local value = self:GetValue()
  if ns.UI.Skin.Controls() then
    Widgets.SetSurface(self, nil, nil)
  else
    Widgets.SetSurface(self, "bg.raised", "border.strong")
  end
  for _, seg in ipairs(self.segments) do
    seg.active = seg.option.value == value
    paintSegment(seg, seg.active)
  end
end

-- Measures the choices for the current language and lays them out.
function Methods:Relayout()
  local x = INSET
  for i, seg in ipairs(self.segments) do
    local option = seg.option
    local text
    if option.textKey then
      text = L:F(option.textKey, option.textArgs)
    else
      text = option.text or ""
    end
    seg.label:SetText(text)
    local width = text ~= "" and Widgets.TextWidth(seg.label) or 0
    if seg.mark then
      local gap = width > 0 and Theme.space[1] or 0
      seg.mark:ClearAllPoints()
      seg.mark:SetPoint("LEFT", seg, "LEFT", Theme.size.segmentPadding, 0)
      seg.label:ClearAllPoints()
      seg.label:SetPoint("LEFT", seg.mark, "RIGHT", gap, 0)
      width = width + gap + seg.mark:GetWidth()
    end
    seg.fitWidth = width + 2 * Theme.size.segmentPadding
    seg:SetWidth(seg.fitWidth)
    seg:ClearAllPoints()
    seg:SetPoint("LEFT", self, "LEFT", x, 0)
    x = x + seg.fitWidth + (i < #self.segments and INSET or 0)
  end
  self.fitWidth = x + INSET
  self:SetWidth(self.fitWidth)
  self:Refresh()
end

-- Choices' own texts ({ [value] = text }), laid out once.
function Methods:SetOptionTexts(texts)
  for _, seg in ipairs(self.segments) do
    local text = texts[seg.option.value]
    if text ~= nil then seg.option.text, seg.option.textKey = text, nil end
  end
  self:Relayout()
end

function Methods:SetOptionText(value, text)
  self:SetOptionTexts({ [value] = text or "" })
end

-- A choice's mark: a dot in a colour, or a tinted glyph.
local function newMark(seg, option)
  local size = option.dot and Theme.size.segmentDot or Theme.size.segmentGlyph
  local mark = CreateFrame("Frame", nil, seg)
  mark:SetSize(size, size)
  if option.dot then
    mark.texture = Widgets.RoundedTexture(mark, "OVERLAY", "badge", 0) -- 8 px with a 4 px radius: a dot
    Widgets.Paint(mark.texture, option.dot)
  else
    mark.texture = mark:CreateTexture(nil, "OVERLAY")
    mark.texture:SetAllPoints(mark)
    mark.texture:SetTexture(Theme.texture(option.icon))
    Widgets.Paint(mark.texture, option.iconColor or "text.primary")
  end
  return mark
end

function Methods:SetOptionEnabled(value, enabled, tooltip)
  for _, seg in ipairs(self.segments) do
    if seg.option.value == value then
      seg.option.disabled = not enabled
      seg.option.tooltip = tooltip
      ns.UI.Tooltip:Attach(seg, tooltip, "ANCHOR_TOP")
    end
  end
  self:Refresh()
end

local function onEnter(seg) seg.hovered = true; paintSegment(seg, seg.active) end
local function onLeave(seg) seg.hovered = false; paintSegment(seg, seg.active) end

local function onClick(seg)
  local owner, option = seg.owner, seg.option
  if option.disabled or seg.active then return end
  Util.SafeCallKeep("widgets:segmented", owner.set, option.value)
  owner:Refresh()
end

-- opts: options (2–5: value, textKey | text, dot | icon + iconColor, disabled, tooltip), get(), set(value)
function Segmented:Create(parent, opts)
  local well = CreateFrame("Frame", nil, parent)
  Widgets.Mix(well, Methods)
  well.get, well.set = opts.get, opts.set
  well:SetHeight(Theme.size.control)
  Widgets.Surface(well, "control")
  Widgets.SetSurface(well, "bg.raised", "border.strong")

  well.segments = {}
  for i, option in ipairs(opts.options or {}) do
    local seg = CreateFrame("Button", nil, well)
    seg.owner, seg.option = well, option
    seg:SetHeight(Theme.size.segment)
    Widgets.Surface(seg, "badge")
    seg.label = seg:CreateFontString(nil, "OVERLAY")
    seg.label:SetFontObject(Theme.font("label"))
    seg.label:SetPoint("CENTER", seg, "CENTER", 0, 0)
    if option.dot or option.icon then seg.mark = newMark(seg, option) end
    seg:RegisterForClicks("LeftButtonUp")
    seg:SetScript("OnEnter", onEnter)
    seg:SetScript("OnLeave", onLeave)
    seg:SetScript("OnClick", onClick)
    ns.UI.Tooltip:Attach(seg, option.tooltip, "ANCHOR_TOP")
    well.segments[i] = seg
  end
  well:Relayout()
  Widgets.FollowLanguage(well)
  Widgets.FollowTheme(well, "Refresh")
  return well
end
