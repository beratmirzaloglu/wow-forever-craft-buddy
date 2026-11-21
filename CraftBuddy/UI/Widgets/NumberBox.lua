-- NumberBox (04 §3): a whole number in a small box, typed or stepped. With arrows: ◀ [ 12 ] ▶ (a click ±1, Shift +
-- click ±10); the wheel over the box steps too. Enter or a click elsewhere keeps what was typed, ESC brings the
-- number back; nonsense brings it back as well. The number stays within min … max.
--
--   local box = ns.UI.NumberBox:Create(parent, { min = 1, max = 9999, value = 1, arrows = true,
--     tooltipKey = "QUEUE_COUNT_TIP", onChange = function(n) end })   -- onChange: a new number, by the player
--   box:GetValue()   box:SetValue(44)   -- SetValue does not call onChange
--   box:HasFocus()                     -- typing in it now (the owner leaves its text alone)
-- Classic theme (ADR-081): the box is the game's text box (skinKind "input", UI/Widgets/Skin.lua).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local math_floor, math_max, math_min, math_pi, tonumber, tostring = math.floor, math.max, math.min, math.pi, tonumber,
  tostring

local NumberBox = {}
ns.UI.NumberBox = NumberBox

NumberBox.WIDTH = 48 -- the box (four digits)
NumberBox.BIG_STEP = 10 -- Shift + click

local Methods = {}

local function clamp(self, n)
  return math_max(self.min, math_min(self.max, math_floor(n)))
end

function Methods:GetValue()
  return self.value
end

-- Shows a number (clamped) without calling onChange.
function Methods:SetValue(n)
  n = tonumber(n)
  if not n then return end
  self.value = clamp(self, n)
  if not self.edit:HasFocus() then self.edit:SetText(tostring(self.value)) end
end

function Methods:HasFocus()
  return self.edit:HasFocus() == true
end

-- A number from the player: kept and told when it changed.
local function take(self, n)
  n = tonumber(n)
  if not n then
    self.edit:SetText(tostring(self.value))
    return
  end
  n = clamp(self, n)
  self.edit:SetText(tostring(n))
  if n == self.value then return end
  self.value = n
  if self.onChange then Util.SafeCallKeep("widgets:numberbox", self.onChange, n) end
end

local function step(self, sign)
  local by = (ns.Compat.IsShiftKeyDown() == true) and NumberBox.BIG_STEP or 1
  take(self, (self.value or self.min) + sign * by)
end

local function paint(self)
  Widgets.SetSurface(self.box, "bg.raised", self.focused and "accent.rim" or "border.strong")
end

-- opts: min (1), max (9999), value (min), arrows, tooltipKey, onChange(n)
function NumberBox:Create(parent, opts)
  opts = opts or {}
  local self = CreateFrame("Frame", nil, parent)
  Widgets.Mix(self, Methods)
  self.min, self.max = opts.min or 1, opts.max or 9999
  self.onChange = opts.onChange
  self.value = clamp(self, opts.value or self.min)

  local box = CreateFrame("Frame", nil, self)
  self.box = box
  box:SetSize(NumberBox.WIDTH, Theme.size.control)
  Widgets.Surface(box, "control")
  box.skinKind = "input"

  local edit = CreateFrame("EditBox", nil, box)
  self.edit = edit
  edit:SetFontObject(Theme.font("numeric"))
  edit:SetTextColor(Theme.color("text.primary"))
  edit:SetAutoFocus(false)
  edit:SetNumeric(true)
  edit:SetMaxLetters(#tostring(self.max))
  edit:SetJustifyH("CENTER")
  edit:SetPoint("LEFT", box, "LEFT", Theme.space[1], 0)
  edit:SetPoint("RIGHT", box, "RIGHT", -Theme.space[1], 0)
  edit:SetHeight(Theme.size.control)
  edit:SetText(tostring(self.value))
  edit:SetScript("OnEnterPressed", function(e) e:ClearFocus() end)
  edit:SetScript("OnEscapePressed", function(e)
    e:SetText(tostring(self.value))
    e:ClearFocus()
  end)
  edit:SetScript("OnEditFocusGained", function(e)
    self.focused = true
    paint(self)
    e:HighlightText()
  end)
  edit:SetScript("OnEditFocusLost", function(e)
    self.focused = false
    paint(self)
    e:HighlightText(0, 0)
    take(self, e:GetText())
  end)
  edit:EnableMouseWheel(true)
  edit:SetScript("OnMouseWheel", function(_, delta) step(self, delta > 0 and 1 or -1) end)
  if opts.tooltipKey then ns.UI.Tooltip:Attach(edit, opts.tooltipKey, "ANCHOR_TOP") end

  local width = NumberBox.WIDTH
  if opts.arrows then
    local size = Theme.size.iconButton
    self.down = ns.UI.IconButton:Create(self, { icon = "edge-arrow", tooltipKey = "NUMBER_LESS",
      onClick = function() step(self, -1) end })
    self.down.icon:SetRotation(math_pi / 2)
    self.down:SetPoint("LEFT", self, "LEFT", 0, 0)
    box:SetPoint("LEFT", self.down, "RIGHT", Theme.space[1], 0)
    self.up = ns.UI.IconButton:Create(self, { icon = "edge-arrow", tooltipKey = "NUMBER_MORE",
      onClick = function() step(self, 1) end })
    self.up.icon:SetRotation(-math_pi / 2)
    self.up:SetPoint("LEFT", box, "RIGHT", Theme.space[1], 0)
    width = width + 2 * (size + Theme.space[1])
  else
    box:SetPoint("LEFT", self, "LEFT", 0, 0)
  end
  self:SetSize(width, Theme.size.control)
  paint(self)
  return self
end
