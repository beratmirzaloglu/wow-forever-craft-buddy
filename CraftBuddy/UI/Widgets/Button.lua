-- Button (04 §3): 28 px high, as wide as its text plus 12 px each side (Turkish runs longer, so the
-- width is measured, never fixed). States: normal, hover, pressed, disabled.
--   primary    accent fill, dark text          (one per screen: the main action)
--   secondary  bg.selected fill, strong rim    (the default)
--   ghost      no fill; hover bg.hover          (quiet actions)
--   danger     danger fill, dark text          (reset)
--
--   ns.UI.Button:Create(parent, { variant = "primary", textKey = "ACTION_DIRECTIONS", onClick = fn })
--
-- Classic theme (ADR-081): every variant is the game's red panel button (UIPanelButtonTemplate, UI/Widgets/Skin.lua),
-- its label gold, white on hover and grey when disabled, as on the game's own panels.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local math_max, pairs = math.max, pairs

local Button = {}
ns.UI.Button = Button

Button.VARIANTS = {
  primary = { fill = "accent", text = "text.onAccent", overlay = true },
  secondary = { fill = "bg.selected", border = "border.strong", text = "text.primary", overlay = true },
  ghost = { text = "text.secondary", hoverFill = "bg.hover", pressedFill = "bg.selected", hoverText = "text.primary" },
  danger = { fill = "danger", text = "text.onAccent", overlay = true },
}

local Methods = {}

-- Repaints for the variant, state ("normal" | "hover" | "pressed") and enabled flag.
function Methods:Paint()
  local v = Button.VARIANTS[self.variant]
  local state = self.enabled and self.state or "normal"
  local Skin = ns.UI.Skin
  if Skin.Controls() then
    Widgets.SetSurface(self, nil, nil)
    Widgets.PaintOrHide(self.overlay, nil)
    local token = Skin.PanelButton(self, true, state, self.enabled)
    Widgets.TextColor(self.label, token)
    if self.icon then Widgets.Paint(self.icon, token) end
    self:SetAlpha(1)
    return
  end
  Skin.PanelButton(self, false)
  if self.icon then Widgets.Paint(self.icon, v.text) end
  local fill = (state == "pressed" and v.pressedFill) or (state ~= "normal" and v.hoverFill) or v.fill
  Widgets.SetSurface(self, fill, v.border)
  local overlay = v.overlay and ((state == "pressed" and "state.pressed") or (state == "hover" and "state.hover")) or nil
  Widgets.PaintOrHide(self.overlay, overlay)
  Widgets.TextColor(self.label, (state ~= "normal" and v.hoverText) or v.text)
  self:SetAlpha(self.enabled and 1 or Theme.alpha.disabled)
end

function Methods:SetState(state)
  self.state = state
  self:Paint()
end

-- Enables or disables clicks and shows the disabled look.
function Methods:SetEnabled(enabled)
  self.enabled = enabled and true or false
  if self.enabled then self:Enable() else self:Disable() end
  self:Paint()
end

function Methods:IsEnabled()
  return self.enabled
end

-- Another variant (a two-step button turning primary for its second click).
function Methods:SetVariant(variant)
  if not Button.VARIANTS[variant] then return end
  self.variant = variant
  if self.icon then Widgets.Paint(self.icon, Button.VARIANTS[variant].text) end
  self:Paint()
end

-- Width = text + padding, at least opts.width, at most SetMaxWidth's cap: a longer label is cut with "…" (the
-- client cuts a one-line font string that has a width).
function Methods:Fit()
  if self.capped then
    self.label:SetWidth(0) -- measure the whole text again
    self.capped = false
  end
  local text = Widgets.TextWidth(self.label)
  local width = text + 2 * Theme.space[3]
  if self.icon then width = width + Theme.icon.inline + Theme.space[1] + 2 end
  width = math_max(self.minWidth or 0, width)
  if self.maxWidth and width > self.maxWidth then
    self.label:SetWordWrap(false)
    self.label:SetWidth(math_max(0, text - (width - self.maxWidth)))
    self.capped = true
    width = self.maxWidth
  end
  self.fitWidth = width
  self:SetWidth(width)
end
Methods.Relayout = Methods.Fit

-- Caps the width (the room the button has); nil lifts the cap.
function Methods:SetMaxWidth(width)
  self.maxWidth = width
  self:Fit()
end

-- Static label that follows the language.
function Methods:SetTextKey(key, args)
  ns.UI.Text.Set(self.label, key, args)
  self:Fit()
end

-- Dynamic label (not re-translated).
function Methods:SetLabel(text)
  ns.UI.Text.Clear(self.label)
  self.label:SetText(text)
  self:Fit()
end

local function onEnter(self) if self.enabled then self:SetState("hover") end end
local function onLeave(self) self:SetState("normal") end
local function onMouseDown(self) if self.enabled then self:SetState("pressed") end end
local function onMouseUp(self)
  self:SetState(self:IsMouseOver() and "hover" or "normal")
end
local function onClick(self, mouseButton)
  if self.enabled and self.onClick then Util.SafeCallKeep("widgets:button", self.onClick, self, mouseButton) end
end

-- opts: variant, textKey + textArgs | text, onClick(self, mouseButton), width (minimum),
--       icon (Theme texture name, drawn before the text), disabled
function Button:Create(parent, opts)
  opts = opts or {}
  local b = CreateFrame("Button", nil, parent)
  Widgets.Mix(b, Methods)
  b.variant = Button.VARIANTS[opts.variant] and opts.variant or "secondary"
  b.minWidth, b.onClick = opts.width, opts.onClick
  b.state, b.enabled = "normal", opts.disabled ~= true
  b:SetHeight(Theme.size.control)

  Widgets.Surface(b, "control")
  b.overlay = Widgets.RoundedTexture(b, "BORDER", "control", 0)
  b.label = b:CreateFontString(nil, "OVERLAY")
  b.label:SetFontObject(Theme.font("button"))
  if opts.icon then
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexture(Theme.texture(opts.icon))
    b.icon:SetSize(Theme.icon.inline, Theme.icon.inline)
    b.icon:SetPoint("LEFT", b, "LEFT", Theme.space[3], 0)
    b.label:SetPoint("LEFT", b.icon, "RIGHT", Theme.space[1] + 2, 0)
  else
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  end

  if opts.textKey then
    ns.UI.Text.Set(b.label, opts.textKey, opts.textArgs)
  elseif opts.text then
    b.label:SetText(opts.text)
  end

  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", onEnter)
  b:SetScript("OnLeave", onLeave)
  b:SetScript("OnMouseDown", onMouseDown)
  b:SetScript("OnMouseUp", onMouseUp)
  b:SetScript("OnClick", onClick)

  b:SetEnabled(b.enabled)
  if b.icon then Widgets.Paint(b.icon, Button.VARIANTS[b.variant].text) end
  b:Fit()
  Widgets.FollowLanguage(b)
  Widgets.FollowTheme(b, "Paint")
  return b
end

-- A secure macro button that looks like a Button (snippet-less SecureActionButtonTemplate, 01 "Secure snippet"):
-- a click runs its macro text (Compat.SetMacroText). nil in combat, when such buttons cannot be made.
--   ns.UI.Button:CreateMacro(parent, { name = "CraftBuddyEnchant", textKey = "…", variant = "primary" })
-- The button's parent is UIParent, never `owner` (a frame with a secure child turns protected and could no longer
-- hide in combat): it sits over `owner`, on its strata, and shows and hides with it; a change that comes in combat
-- waits for the combat's end.
-- Where a secure macro button sits (it hangs on UIParent, not in its owner): the strata of the window its owner is in
-- (the owner's farthest ancestor under UIParent) and a level over everything in that window: at least MACRO_OVER over
-- the window, and 10 over the owner (user report 2026-11-26: the Disenchant button showed dim through the window and
-- a click reached the window, not the button).
-- A window that raises itself when clicked (SetToplevel: CraftBuddy's main window) climbs over every frame of its
-- strata on each click, a secure button placed over it too (user report 2026-11-27: the Disenchant tab's button and
-- rows took no click while the panel beside the profession window and Alt + click did): a button over such a window
-- sits one strata up, at its lowest level (CraftBuddy's flyouts there raise themselves over it when they open).
Button.MACRO_OVER = 100
Button.STRATA_UP = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG" }
Button.UP_LEVEL = 1
function Button.MacroLayer(owner)
  local top, f = owner, owner
  while f and f ~= UIParent do
    top = f
    f = f:GetParent()
  end
  local strata = top:GetFrameStrata()
  local up = top.IsToplevel and top:IsToplevel() == true and Button.STRATA_UP[strata]
  if up then return up, Button.UP_LEVEL end
  local level = math_max((owner:GetFrameLevel() or 1) + 10, (top:GetFrameLevel() or 1) + Button.MACRO_OVER)
  return strata, level
end

-- A secure button is never anchored to another frame (user report 2026-11-26: in combat the skill-up guide would not
-- close and the game said "Interface action failed because of an AddOn"): a frame that a protected frame is anchored
-- to, directly or through others, turns protected too, and in combat it can no longer hide or move. It is placed on
-- UIParent over its slot's place on the screen, at the slot's scale, again every frame while it shows (outside
-- combat), and put away when combat starts (PLAYER_REGEN_DISABLED comes while that is still allowed).
-- Places b over region (its rectangle on the screen); keepSize: b keeps its own size. false when region has no place.
function Button.PlaceOver(b, region, keepSize)
  local l, t = region:GetLeft(), region:GetTop()
  local rs, ps = region:GetEffectiveScale(), UIParent:GetEffectiveScale()
  if type(l) ~= "number" or type(t) ~= "number" or type(rs) ~= "number" or type(ps) ~= "number" or ps <= 0 then
    return false
  end
  local scale = rs / ps
  if math.abs((b:GetScale() or 1) - scale) > 0.001 then b:SetScale(scale) end
  b.rawClearAllPoints(b)
  b.rawSetPoint(b, "TOPLEFT", UIParent, "BOTTOMLEFT", l, t) -- b's units are the region's now
  if not keepSize then
    local w, h = region:GetWidth(), region:GetHeight()
    if type(w) == "number" and type(h) == "number" then b:SetSize(w, h) end
  end
  return true
end

local secure = {} -- every secure button made here: put away when combat starts
local pendingMacro = {}
local function syncMacro(b)
  if ns.Compat.InCombat() then
    pendingMacro[b] = true
    return
  end
  local strata, level = Button.MacroLayer(b.owner)
  b:SetFrameStrata(strata)
  b:SetFrameLevel(level) -- stays over the owner when the owner was raised
  b:SetShown(b.owner:IsVisible() and b.wanted ~= false)
end

-- Combat starts: every secure button goes away while that is still allowed; it ends: each comes back if wanted.
local function watchCombat()
  if Button.combatWatched then return end
  Button.combatWatched = true
  ns.Events:On("PLAYER_REGEN_DISABLED", function()
    for b in pairs(secure) do
      if b:IsShown() then
        pendingMacro[b] = true
        b:Hide()
      end
    end
  end, "UI.Button.secure")
  ns.Events:On("PLAYER_REGEN_ENABLED", function()
    for b in pairs(pendingMacro) do
      if b.owner then syncMacro(b) elseif b.target then b:SetShown(b.target:IsVisible() and b.wanted ~= false) end
    end
    pendingMacro = {}
  end, "UI.Button.secure")
end

-- A secure button made by CraftBuddy: its own SetPoint, ClearAllPoints and SetAllPoints place its slot (an insecure
-- frame of owner's, when it has one); the button follows the slot (PlaceOver).
local function adopt(b, owner)
  b.rawSetPoint, b.rawClearAllPoints = b.SetPoint, b.ClearAllPoints
  if owner then
    b.slot = CreateFrame("Frame", nil, owner)
    b.SetPoint = function(self, ...) self.slot:SetPoint(...) end
    b.ClearAllPoints = function(self) self.slot:ClearAllPoints() end
    b.SetAllPoints = function(self, ...) self.slot:SetAllPoints(...) end
  end
  secure[b] = true
  watchCombat()
end

-- While it shows, the button follows its owner's strata and level (user report 2026-11-22: the reload button did not
-- show: made before its page sat in the window, it kept a lower strata, and a raised window covers it too) and its
-- slot's place.
local function followOwner(b)
  if ns.Compat.InCombat() then return end
  if not b.owner:IsVisible() then -- its page or card went away without an OnHide reaching the owner
    b:Hide()
    return
  end
  local strata, level = Button.MacroLayer(b.owner)
  if b:GetFrameStrata() ~= strata then b:SetFrameStrata(strata) end
  if b:GetFrameLevel() ~= level then b:SetFrameLevel(level) end
  b.slot:SetSize(b:GetWidth(), b:GetHeight())
  Button.PlaceOver(b, b.slot, true)
end

-- While the owner shows, the button shows when wanted (user report 2026-11-22, again: the reload button stayed away:
-- laid out while its row was still hidden, it was hidden, and no OnShow of the row's own reached its owner).
local function ownerShows(b)
  if ns.Compat.InCombat() then return end
  local want = b.wanted ~= false
  if b:IsShown() ~= want then
    b:SetShown(want)
    if want then followOwner(b) end
  end
end

-- Whether a region lies inside another on the screen (both shown; a pixel of slack). Pure but for the regions.
function Button.Inside(region, clip)
  local rt, rb = region:GetTop(), region:GetBottom()
  local ct, cb = clip:GetTop(), clip:GetBottom()
  local rs, cs = region:GetEffectiveScale(), clip:GetEffectiveScale()
  if type(rt) ~= "number" or type(rb) ~= "number" or type(ct) ~= "number" or type(cb) ~= "number"
    or type(rs) ~= "number" or type(cs) ~= "number" then
    return true
  end
  return rt * rs <= ct * cs + 1 and rb * rs >= cb * cs - 1
end

-- An invisible secure button over a region of CraftBuddy's (a row it draws itself): it follows the region's place,
-- strata and level while the region shows and hides with it (outside combat). nil in combat.
--   local b = Button:CreateSecureOver("CraftBuddyDisenchantRow1"); b:SetTarget(row)
--   b.clip = scrollArea -- optional: a row outside it takes no click
function Button:CreateSecureOver(name)
  local b = ns.Compat.CreateMacroButton(name, UIParent)
  if not b then return nil end
  adopt(b, nil)
  -- over its region now (not a frame later: until placed it has no place to take a click), on the region's window's
  -- strata, or self.strata when set (Alt + click over a bag slot: TOOLTIP, over any bag addon's buttons)
  local function follow(self, region)
    local strata, level = Button.MacroLayer(region)
    strata = self.strata or strata
    if self:GetFrameStrata() ~= strata then self:SetFrameStrata(strata) end
    if self:GetFrameLevel() ~= level then self:SetFrameLevel(level) end
    Button.PlaceOver(self, region)
  end
  b.SetTarget = function(self, region)
    self.target = region
    if ns.Compat.InCombat() then return end
    local show = region ~= nil and region:IsVisible() and self.wanted ~= false
    if show then follow(self, region) end
    self:SetShown(show)
  end
  b:HookScript("OnUpdate", function(self)
    if ns.Compat.InCombat() then return end
    local region = self.target
    if not (region and region:IsVisible()) then
      self:Hide()
      return
    end
    follow(self, region)
    -- in a scrolled list: a row scrolled out of sight takes no click (the button stays, to come back with it)
    local inside = self.clip == nil or Button.Inside(region, self.clip)
    if self:IsMouseEnabled() ~= inside then self:EnableMouse(inside) end
  end)
  b:Hide()
  return b
end

function Button:CreateMacro(owner, opts)
  local b = ns.Compat.CreateMacroButton(opts.name, UIParent)
  if not b then return nil end
  b.owner = owner
  adopt(b, owner)
  b:SetFrameStrata(owner:GetFrameStrata())
  b:SetFrameLevel((owner:GetFrameLevel() or 1) + 10)
  owner:HookScript("OnShow", function() syncMacro(b) end)
  owner:HookScript("OnHide", function() syncMacro(b) end)
  -- SetWanted(false) hides it while the owner shows (outside combat; in combat it waits)
  b.SetWanted = function(self, wanted) self.wanted = wanted ~= false; syncMacro(self) end
  local v = Button.VARIANTS[opts.variant or "primary"] or Button.VARIANTS.primary
  b:SetHeight(Theme.size.control)
  Widgets.Surface(b, "control")
  Widgets.SetSurface(b, v.fill, v.border)
  b.label = b:CreateFontString(nil, "OVERLAY")
  b.label:SetFontObject(Theme.font("button"))
  b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  Widgets.TextColor(b.label, v.text)
  b.SetTextKey = function(self, key, args)
    ns.UI.Text.Set(self.label, key, args)
    self:SetWidth(math_max(Theme.size.control * 3, Widgets.TextWidth(self.label) + 2 * Theme.space[3]))
  end
  b:SetTextKey(opts.textKey, opts.textArgs)
  -- Paint(hovered): the variant's surface, or the red panel button in the classic theme
  b.Paint = function(self, hovered)
    if hovered == nil then hovered = self.hovered end
    self.hovered = hovered == true
    if ns.UI.Skin.Controls() then
      Widgets.SetSurface(self, nil, nil)
      Widgets.TextColor(self.label, ns.UI.Skin.PanelButton(self, true, self.hovered and "hover" or "normal", true))
      return
    end
    ns.UI.Skin.PanelButton(self, false)
    Widgets.SetSurface(self, v.fill, self.hovered and "border.strong" or v.border)
    Widgets.TextColor(self.label, v.text)
  end
  b:HookScript("OnUpdate", followOwner)
  owner:HookScript("OnUpdate", function() ownerShows(b) end)
  b:HookScript("OnEnter", function(self) self:Paint(true) end)
  b:HookScript("OnLeave", function(self) self:Paint(false) end)
  b:Paint(false)
  Widgets.FollowTheme(b, "Paint")
  return b
end
