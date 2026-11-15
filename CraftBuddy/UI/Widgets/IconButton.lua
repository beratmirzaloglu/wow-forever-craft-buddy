-- IconButton (04 §3): 24 × 24 with a 16 px icon, no fill until hovered. Every icon-only button has
-- a tooltip (04 §4, ui rules), so tooltipKey is required.
--
--   ns.UI.IconButton:Create(parent, { icon = "close", tooltipKey = "ACTION_CLOSE", onClick = fn })
--   icon: a Theme texture name ("gear", "close", ...) tinted by state, or a game icon fileID (untinted)
--   filled = true: always on a bg.selected fill with a strong rim (the list row's waypoint button);
--   hover and pressed then lay the state overlays on top, like Button.
--   button:SetIcon(icon) swaps the icon; Tooltip:Attach(button, key) swaps the tooltip.
-- Classic theme (ADR-081): the close button is the game's red close button (RedButton-Exit, UI/Widgets/Skin.lua);
-- the others keep their glyph in the classic colours.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local type = type

local IconButton = {}
ns.UI.IconButton = IconButton

local Methods = {}

function Methods:Paint()
  local state = self.enabled and self.state or "normal"
  local Skin = ns.UI.Skin
  local closeArt = self.role == "close" and Skin.Controls() and Skin.CloseButton(self, true, state, self.enabled)
  if not closeArt and self.role == "close" then Skin.CloseButton(self, false) end
  self.icon:SetShown(not closeArt)
  if closeArt then
    Widgets.SetSurface(self, nil, nil)
    self:SetAlpha(1)
    return
  end
  if self.filled then
    Widgets.SetSurface(self, "bg.selected", "border.strong")
    Widgets.PaintOrHide(self.overlay, (state == "pressed" and "state.pressed") or (state == "hover" and "state.hover") or nil)
  else
    local fill = (state == "pressed" and "bg.selected") or (state == "hover" and "bg.hover") or nil
    Widgets.SetSurface(self, fill, nil)
  end
  if self.tinted then Widgets.Paint(self.icon, state == "normal" and "text.secondary" or "text.primary") end
  self:SetAlpha(self.enabled and 1 or Theme.alpha.disabled)
end

function Methods:SetState(state)
  self.state = state
  self:Paint()
end

function Methods:SetEnabled(enabled)
  self.enabled = enabled and true or false
  if self.enabled then self:Enable() else self:Disable() end
  self:Paint()
end

function Methods:IsEnabled()
  return self.enabled
end

-- Another icon (a Theme texture name or a game icon), e.g. pause turning into play.
function Methods:SetIcon(icon)
  self.tinted = type(icon) == "string"
  self.icon:SetTexture(self.tinted and Theme.texture(icon) or icon)
  if not self.tinted then
    self.icon:SetVertexColor(1, 1, 1, 1)
    self.icon.craftbuddyToken = nil -- a game icon keeps its colours (a theme change leaves it alone)
  end
  self:Paint()
end

local function onEnter(self)
  if self.enabled then self:SetState("hover") end
end

local function onLeave(self)
  self:SetState("normal")
end

local function onMouseDown(self) if self.enabled then self:SetState("pressed") end end
local function onMouseUp(self) self:SetState(self:IsMouseOver() and "hover" or "normal") end
local function onClick(self, mouseButton)
  if self.enabled and self.onClick then Util.SafeCallKeep("widgets:iconbutton", self.onClick, self, mouseButton) end
end

function IconButton:Create(parent, opts)
  assert(type(opts) == "table" and opts.tooltipKey, "IconButton needs a tooltipKey")
  local b = CreateFrame("Button", nil, parent)
  Widgets.Mix(b, Methods)
  b.tooltipKey, b.onClick, b.filled = opts.tooltipKey, opts.onClick, opts.filled == true
  b.role = opts.icon == "close" and "close" or nil
  b.state, b.enabled = "normal", opts.disabled ~= true
  b:SetSize(Theme.size.iconButton, Theme.size.iconButton)
  Widgets.Surface(b, "control")
  if b.filled then b.overlay = Widgets.RoundedTexture(b, "BORDER", "control", 0) end

  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(Theme.icon.inline, Theme.icon.inline)
  b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.tinted = type(opts.icon) == "string"
  b.icon:SetTexture(b.tinted and Theme.texture(opts.icon) or opts.icon)

  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", onEnter)
  b:SetScript("OnLeave", onLeave)
  b:SetScript("OnMouseDown", onMouseDown)
  b:SetScript("OnMouseUp", onMouseUp)
  b:SetScript("OnClick", onClick)
  b:SetMotionScriptsWhileDisabled(true) -- the tooltip still explains a disabled button
  ns.UI.Tooltip:Attach(b, b.tooltipKey, "ANCHOR_TOP")
  b:SetEnabled(b.enabled)
  Widgets.FollowTheme(b, "Paint")
  return b
end
