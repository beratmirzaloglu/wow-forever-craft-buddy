-- Dropdown (04 §3, §4.7): CraftBuddy's own picker for the settings page (Blizzard menus would draw
-- Turkish text in a font without ğ ş İ, ADR-014). A 28 px control on bg.selected with a strong rim,
-- the current choice and a chevron; the choices open in a Flyout under it (above it when there is
-- no room below), the current one checked. As wide as its longest choice (at least opts.width), and
-- measured again after a language change.
--
--   local dd = ns.UI.Dropdown:Create(parent, {
--     options = {
--       { value = "auto", textKey = "WAYPOINT_AUTO" },
--       { value = "tomtom", text = "TomTom", disabled = true, tooltip = "WHY_KEY" },
--     },
--     get = function() return db.provider end,
--     set = function(value) db.provider = value end,
--   })
--   dd:Refresh()            -- after the value changed elsewhere
--   dd:SetOptions(options)  -- e.g. when an integration appears
--   dd:SetOptionEnabled("tomtom", false, "WHY_KEY")   -- the tooltip as given (nil: none)
--
-- Option texts: textKey (follows the language) or text (given as is: names, language names).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local ipairs, math_max = ipairs, math.max

local Dropdown = {}
ns.UI.Dropdown = Dropdown

local Methods = {}

local function optionText(option)
  if option.textKey then return L:F(option.textKey, option.textArgs) end
  return option.text or ""
end

function Methods:GetValue()
  local ok, value = Util.SafeCallKeep("widgets:dropdown", self.get)
  if ok then return value end
end

function Methods:CurrentOption()
  local value = self:GetValue()
  for _, option in ipairs(self.options) do
    if option.value == value then return option end
  end
end

function Methods:Paint()
  local state = self.enabled and self.state or "normal"
  local open = self.menu ~= nil and self.menu:IsOpen()
  -- classic theme (ADR-081): the game's dropdown box and arrow (UI/Widgets/Skin.lua)
  local Skin = ns.UI.Skin
  if Skin.Controls() and Skin.Dropdown(self, true, state, open, self.enabled) then
    Widgets.SetSurface(self, nil, nil)
    Widgets.PaintOrHide(self.overlay, nil)
    self.chevron:Hide()
    self:SetAlpha(self.enabled and 1 or Theme.alpha.disabled)
    return
  end
  Skin.Dropdown(self, false)
  self.chevron:Show()
  if open and state == "normal" then state = "hover" end
  Widgets.SetSurface(self, "bg.selected", "border.strong")
  Widgets.PaintOrHide(self.overlay, (state == "pressed" and "state.pressed") or (state == "hover" and "state.hover") or nil)
  self:SetAlpha(self.enabled and 1 or Theme.alpha.disabled)
end

-- Width: the longest choice + padding + chevron, at least minWidth.
function Methods:Fit()
  local widest = 0
  for _, option in ipairs(self.options) do
    self.measure:SetText(optionText(option))
    widest = math_max(widest, Widgets.TextWidth(self.measure))
  end
  self.measure:SetText(L.DROPDOWN_CHOOSE)
  widest = math_max(widest, Widgets.TextWidth(self.measure))
  local width = widest + 2 * Theme.space[3] + Theme.size.chevron + Theme.space[2]
  self.fitWidth = math_max(self.minWidth or 0, width)
  self:SetWidth(self.fitWidth)
end

-- Shows the current value (or "Choose…") and the chevron's direction.
function Methods:Refresh()
  local option = self:CurrentOption()
  if option then
    self.label:SetText(optionText(option))
    Widgets.TextColor(self.label, "text.primary")
  else
    self.label:SetText(L.DROPDOWN_CHOOSE)
    Widgets.TextColor(self.label, "text.muted")
  end
  local open = self.menu ~= nil and self.menu:IsOpen()
  self.chevronRotation = open and 0 or math.pi -- the edge arrow points up; turned it points down
  self.chevron:SetRotation(self.chevronRotation)
  self:Paint()
end

function Methods:Relayout()
  self:Fit()
  self:Refresh()
end

function Methods:SetOptions(options)
  self.options = options or {}
  self:Relayout()
end

-- Same as Segmented: a disabled choice is dimmed, cannot be picked and explains why (tooltip).
function Methods:SetOptionEnabled(value, enabled, tooltip)
  for _, option in ipairs(self.options) do
    if option.value == value then
      option.disabled = not enabled
      option.tooltip = tooltip
    end
  end
  if self.menu and self.menu:IsOpen() then self.menu:SetItems(self:MenuItems()) end
end

function Methods:SetEnabled(enabled)
  self.enabled = enabled and true or false
  if not self.enabled and self.menu then self.menu:Close() end
  self:Paint()
end

-- Choices for the menu, the current one checked.
function Methods:MenuItems()
  local value, items = self:GetValue(), {}
  for i, option in ipairs(self.options) do
    items[i] = {
      textKey = option.textKey, textArgs = option.textArgs, text = option.text,
      checked = option.value == value, disabled = option.disabled, tooltip = option.tooltip,
      value = option.value, onClick = self.choose,
    }
  end
  return items
end

function Methods:OpenMenu()
  if not self.menu then
    self.menu = ns.UI.Flyout:Create({ width = self.fitWidth, onClose = function() self:Refresh() end })
  end
  self.menu:SetWidth(math_max(self.fitWidth or 0, self:GetWidth() or 0))
  self.menu:SetItems(self:MenuItems())
  self.menu:Open(self, { side = "BOTTOM", bounds = self.bounds })
  self:Refresh()
end

local function onClick(self)
  if not self.enabled then return end
  if self.menu and self.menu:IsOpen() then
    self.menu:Close()
  else
    self:OpenMenu()
  end
end

local function onEnter(self) if self.enabled then self.state = "hover"; self:Paint() end end
local function onLeave(self) self.state = "normal"; self:Paint() end
local function onMouseDown(self) if self.enabled then self.state = "pressed"; self:Paint() end end
local function onMouseUp(self) self.state = self:IsMouseOver() and "hover" or "normal"; self:Paint() end

-- opts: options, get(), set(value), width (minimum), bounds (frame the menu stays inside),
--       disabled
function Dropdown:Create(parent, opts)
  local dd = CreateFrame("Button", nil, parent)
  Widgets.Mix(dd, Methods)
  dd.get, dd.set, dd.minWidth, dd.bounds = opts.get, opts.set, opts.width or Theme.size.dropdownWidth, opts.bounds
  dd.options = opts.options or {}
  dd.state, dd.enabled = "normal", opts.disabled ~= true
  dd:SetHeight(Theme.size.control)

  Widgets.Surface(dd, "control")
  dd.overlay = Widgets.RoundedTexture(dd, "BORDER", "control", 0)
  dd.chevron = dd:CreateTexture(nil, "ARTWORK")
  dd.chevron:SetTexture(Theme.texture("edge-arrow"))
  dd.chevron:SetSize(Theme.size.chevron, Theme.size.chevron)
  dd.chevron:SetPoint("RIGHT", dd, "RIGHT", -Theme.space[3], 0)
  Widgets.Paint(dd.chevron, "text.secondary")
  dd.label = dd:CreateFontString(nil, "OVERLAY")
  dd.label:SetFontObject(Theme.font("body"))
  dd.label:SetJustifyH("LEFT")
  dd.label:SetWordWrap(false)
  dd.label:SetPoint("LEFT", dd, "LEFT", Theme.space[3], 0)
  dd.label:SetPoint("RIGHT", dd.chevron, "LEFT", -Theme.space[2], 0)
  dd.measure = dd:CreateFontString(nil, "OVERLAY") -- measures choices; never shown
  dd.measure:SetFontObject(Theme.font("body"))
  dd.measure:Hide()

  dd.choose = function(item)
    if item.value ~= dd:GetValue() then Util.SafeCallKeep("widgets:dropdown", dd.set, item.value) end
    dd:Refresh()
  end

  dd:RegisterForClicks("LeftButtonUp")
  dd:SetScript("OnClick", onClick)
  dd:SetScript("OnEnter", onEnter)
  dd:SetScript("OnLeave", onLeave)
  dd:SetScript("OnMouseDown", onMouseDown)
  dd:SetScript("OnMouseUp", onMouseUp)
  dd:Relayout()
  Widgets.FollowLanguage(dd)
  Widgets.FollowTheme(dd, "Refresh")
  return dd
end
