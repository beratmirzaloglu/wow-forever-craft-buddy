-- SearchBox (04 §3): a one-line search field on a raised surface: a magnifier, the text (a muted hint
-- while empty) and a clear button once something is typed. Typing calls onChange after a short pause (one timer,
-- restarted by each key); Enter lets go of the keyboard, ESC clears the text first and lets go the second time.
-- The rim turns accent while the field has the keyboard.
--
--   local box = ns.UI.SearchBox:Create(parent, { placeholderKey = "WHERE_SEARCH", onChange = fn(text) })
--   box:SetWidth(220)
--   box:GetText()   box:SetText("barb")   box:Clear()
--   box.onArrow = fn(key)        -- "UP" / "DOWN" (a result list under the box, P23-17)
--   box.onEnter = fn() -> true   -- true: handled, the box keeps the keyboard
--   box.onEscape = fn() -> true  -- true: handled (a list closed), the text stays
--   box.onFocus = fn()           -- the box took the keyboard
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets

local SearchBox = {}
ns.UI.SearchBox = SearchBox

SearchBox.DELAY = 0.15 -- seconds after the last key before onChange

local GLYPH = 14

local Methods = {}

local function changed(box)
  if box.timer then box.timer:Cancel() end
  box.timer = C_Timer.NewTimer(SearchBox.DELAY, function()
    box.timer = nil
    if box.onChange then Util.SafeCallKeep("widgets:searchbox", box.onChange, box:GetText()) end
  end)
end

local function paint(box)
  local text = box:GetText()
  box.hint:SetShown(text == "")
  box.clear:SetShown(text ~= "")
  Widgets.SetSurface(box, "bg.raised", box.focused and "accent.rim" or "border.strong")
  Widgets.Paint(box.glyph, box.focused and "text.secondary" or "text.muted")
end

function Methods:GetText()
  return self.edit:GetText() or ""
end

-- Sets the text and tells onChange at once (no pause).
function Methods:SetText(text)
  self.edit:SetText(text or "")
  paint(self)
  if self.timer then self.timer:Cancel(); self.timer = nil end
  if self.onChange then Util.SafeCallKeep("widgets:searchbox", self.onChange, self:GetText()) end
end

function Methods:Clear()
  self:SetText("")
end

function Methods:Relayout()
  ns.UI.Text.Set(self.hint, self.placeholderKey)
end

-- opts: placeholderKey, onChange(text), width (Theme.size.search), plain (no magnifier: a box to type a name in)
function SearchBox:Create(parent, opts)
  opts = opts or {}
  local box = CreateFrame("Frame", nil, parent)
  Widgets.Mix(box, Methods)
  box.onChange, box.placeholderKey = opts.onChange, opts.placeholderKey
  box:SetSize(opts.width or Theme.size.search, Theme.size.control)
  Widgets.Surface(box, "control")
  box.skinKind = "input" -- classic theme: the game's text box (ADR-081, UI/Widgets/Skin.lua)

  box.glyph = box:CreateTexture(nil, "ARTWORK")
  box.glyph:SetTexture(Theme.texture("search"))
  box.glyph:SetSize(GLYPH, GLYPH)
  box.glyph:SetPoint("LEFT", box, "LEFT", Theme.space[2] + 2, 0)
  if opts.plain then -- the text starts where the magnifier would
    box.glyph:SetSize(1, GLYPH)
    box.glyph:SetAlpha(0)
    box.glyph:ClearAllPoints()
    box.glyph:SetPoint("LEFT", box, "LEFT", Theme.space[1], 0)
  end

  box.clear = ns.UI.IconButton:Create(box, { icon = "close", tooltipKey = "ACTION_CLEAR_SEARCH",
    onClick = function() box:Clear() end })
  box.clear:SetSize(Theme.size.control - Theme.space[1], Theme.size.control - Theme.space[1])
  box.clear:SetPoint("RIGHT", box, "RIGHT", -2, 0)

  local edit = CreateFrame("EditBox", nil, box)
  edit:SetFontObject(Theme.font("body"))
  edit:SetTextColor(Theme.color("text.primary"))
  edit:SetAutoFocus(false)
  edit:SetMaxLetters(60)
  edit:SetPoint("LEFT", box.glyph, "RIGHT", Theme.space[2] - 2, 0)
  edit:SetPoint("RIGHT", box.clear, "LEFT", -Theme.space[1], 0)
  edit:SetHeight(Theme.size.control)
  edit:SetScript("OnTextChanged", function(_, userInput)
    paint(box)
    if userInput then changed(box) end
  end)
  edit:SetScript("OnEditFocusGained", function()
    box.focused = true
    paint(box)
    if box.onFocus then Util.SafeCallKeep("widgets:searchbox", box.onFocus) end
  end)
  edit:SetScript("OnEditFocusLost", function() box.focused = false; paint(box) end)
  edit:SetScript("OnArrowPressed", function(_, key)
    if box.onArrow then Util.SafeCallKeep("widgets:searchbox", box.onArrow, key) end
  end)
  edit:SetScript("OnEnterPressed", function(self)
    if box.onEnter then
      local ok, handled = Util.SafeCallKeep("widgets:searchbox", box.onEnter)
      if ok and handled then return end
    end
    self:ClearFocus()
  end)
  edit:SetScript("OnEscapePressed", function(self)
    if box.onEscape then
      local ok, handled = Util.SafeCallKeep("widgets:searchbox", box.onEscape)
      if ok and handled then return end
    end
    if box:GetText() ~= "" then box:Clear() else self:ClearFocus() end
  end)
  box.edit = edit

  box.hint = box:CreateFontString(nil, "OVERLAY")
  box.hint:SetFontObject(Theme.font("body"))
  Widgets.TextColor(box.hint, "text.muted")
  box.hint:SetPoint("LEFT", edit, "LEFT", 0, 0)
  box.hint:SetPoint("RIGHT", edit, "RIGHT", 0, 0)
  box.hint:SetJustifyH("LEFT")
  box.hint:SetWordWrap(false)

  -- A click anywhere on the box gives it the keyboard.
  box:EnableMouse(true)
  box:SetScript("OnMouseDown", function() edit:SetFocus() end)

  box:Relayout()
  paint(box)
  return box
end
