-- TextArea (04 §3): a scrolling, multi-line text field on a raised surface. Read-only areas show
-- text to copy (the Support page's links and addresses): the whole text is selected when the field takes focus, typing
-- puts the text back, and ESC lets go of the keyboard.
--
--   local area = ns.UI.TextArea:Create(parent, { readOnly = true, onEscape = fn })
--   area:SetPoint(...)                -- size it with anchors or SetSize
--   area:SetText(text)                -- scrolls back to the top
--   area:SelectAll()                  -- focus + select everything (Ctrl+C copies)
--
-- opts: readOnly (false), font ("caption"), color ("text.secondary"), onEscape()
local ADDON_NAME, ns = ...

local Theme, Widgets = ns.UI.Theme, ns.UI.Widgets
local math_max, math_min, math_floor = math.max, math.min, math.floor

local TextArea = {}
ns.UI.TextArea = TextArea

TextArea.WHEEL_LINES = 3 -- lines per mouse wheel step
TextArea.LINE_HEIGHT = 14
TextArea.THUMB_WIDTH = 3

local Methods = {}

-- Scroll offset within 0 .. range.
local function clampScroll(value, range)
  return math_max(0, math_min(value, math_max(0, range or 0)))
end
TextArea.ClampScroll = clampScroll

function Methods:UpdateThumb()
  local scroll = self.scroll
  local range = scroll:GetVerticalScrollRange() or 0
  local height = scroll:GetHeight() or 0
  local scrolls = range > 0 and height > 0
  self.thumb:SetShown(scrolls)
  if not scrolls then return end
  local total = height + range
  local thumbHeight = math_max(Theme.space[4], math_floor(height * height / total))
  local y = math_floor((scroll:GetVerticalScroll() or 0) / range * (height - thumbHeight))
  self.thumb:ClearAllPoints()
  self.thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", Theme.space[1] + TextArea.THUMB_WIDTH, -y)
  self.thumb:SetHeight(thumbHeight)
end

function Methods:ScrollTo(offset)
  local scroll = self.scroll
  scroll:SetVerticalScroll(clampScroll(offset, scroll:GetVerticalScrollRange()))
  self:UpdateThumb()
end

function Methods:SetText(text)
  self.text = text or ""
  self.edit:SetText(self.text)
  self.edit:SetCursorPosition(0)
  self:ScrollTo(0)
end

function Methods:GetText()
  return self.text
end

function Methods:SelectAll()
  self.edit:SetFocus()
  self.edit:HighlightText()
end

-- The text field's width follows the area (minus padding and the scroll thumb).
local function fitWidth(area)
  local width = (area:GetWidth() or 0) - 2 * Theme.space[2] - Theme.space[2]
  if width > 0 then area.edit:SetWidth(width) end
  area:UpdateThumb()
end

function TextArea:Create(parent, opts)
  opts = opts or {}
  local area = CreateFrame("Frame", nil, parent)
  Widgets.Mix(area, Methods)
  Widgets.Surface(area, "control")
  area.skinKind = "inset" -- classic theme: the game's inset panel (ADR-081, UI/Widgets/Skin.lua)
  Widgets.SetSurface(area, "bg.raised", "border.subtle")
  area.readOnly = opts.readOnly == true
  area.text = ""

  local pad = Theme.space[2]
  local scroll = CreateFrame("ScrollFrame", nil, area)
  scroll:SetPoint("TOPLEFT", area, "TOPLEFT", pad, -pad)
  scroll:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -(pad + Theme.space[2]), pad)
  area.scroll = scroll

  local edit = CreateFrame("EditBox", nil, scroll)
  edit:SetMultiLine(true)
  edit:SetAutoFocus(false)
  edit:SetMaxLetters(0) -- no limit: an export can be long
  edit:SetMaxBytes(0)
  edit:SetFontObject(Theme.font(opts.font or "caption"))
  Widgets.TextColor(edit, opts.color or "text.secondary")
  -- No anchors: the scroll frame places its child. Width comes from fitWidth; a multi-line box
  -- grows to its text's height, which gives the scroll range.
  scroll:SetScrollChild(edit)
  area.edit = edit

  area.thumb = area:CreateTexture(nil, "OVERLAY")
  area.thumb:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(area.thumb, "border.strong")
  area.thumb:SetWidth(TextArea.THUMB_WIDTH)
  area.thumb:Hide()

  -- Wheel scrolling and keeping the cursor in view while moving through the text.
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(_, delta)
    area:ScrollTo((scroll:GetVerticalScroll() or 0) - delta * TextArea.WHEEL_LINES * TextArea.LINE_HEIGHT)
  end)
  scroll:SetScript("OnScrollRangeChanged", function() area:UpdateThumb() end)
  edit:SetScript("OnCursorChanged", function(_, _, y, _, h)
    local top, view, offset = -(y or 0), scroll:GetHeight() or 0, scroll:GetVerticalScroll() or 0
    if top < offset then
      area:ScrollTo(top)
    elseif top + (h or 0) > offset + view then
      area:ScrollTo(top + (h or 0) - view)
    end
  end)

  -- A click anywhere in the field gives it the keyboard.
  area:EnableMouse(true)
  area:SetScript("OnMouseDown", function() edit:SetFocus() end)

  edit:SetScript("OnEscapePressed", function(self)
    self:ClearFocus()
    if opts.onEscape then opts.onEscape() end
  end)
  if area.readOnly then
    edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    edit:SetScript("OnTextChanged", function(self, userInput)
      if userInput then
        self:SetText(area.text)
        self:HighlightText()
      end
    end)
  end

  area:SetScript("OnSizeChanged", fitWidth)
  return area
end
