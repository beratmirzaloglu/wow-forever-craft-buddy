-- Flyout (04 §3, §4.6): a panel that opens beside its anchor: the profession picker, Dropdown menus.
-- bg.raised with a strong rim and a shadow, 6 px padding. It closes on ESC (only the flyout: the
-- window under it stays open), on a click anywhere outside it, after an item is chosen and when its
-- anchor hides. One CraftBuddy flyout is open at a time. It opens with alpha 0→1 and x +6→0 (120 ms)
-- unless motion is reduced.
--
--   local fly = ns.UI.Flyout:Create({ width = 240 })
--   fly:SetItems({
--     { isHeader = true, textKey = "SECTION_YOUR_PROFESSIONS" },          -- overline, upper case
--     { text = "Mining", icon = 136248, rightText = "62/75", onClick = fn(item) },
--     { isSeparator = true },
--     { textKey = "PROF_ALCHEMY", checked = true },                       -- check on the right
--     { textKey = "…", disabled = true, tooltip = "WHY_KEY" },            -- tooltip: Tooltip:Attach source
--     { text = "Repair", selected = true },                               -- lit as if hovered (the search's ↑ ↓)
--   })
--   fly:Open(anchor, { side = "RIGHT", bounds = window })   -- RIGHT (default), LEFT or BOTTOM
--   fly:Toggle(anchor, opts); fly:Close(); fly:IsOpen()
--
-- opts: width, parent (UIParent), onClose(), build(content, fly) -> height (custom content
-- instead of items, called at every Open). The flyout takes its anchor's scale when it opens, so it
-- matches a scaled main window.
--
-- ESC needs the keyboard, which CraftBuddy only takes out of combat (SetPropagateKeyboardInput, V37):
-- in combat ESC goes to the game as usual. Outside clicks come from GLOBAL_MOUSE_DOWN; if the
-- client lacks it, the flyout still closes by ESC, by choosing, or by clicking its anchor again.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local ipairs, pairs, type = ipairs, pairs, type
local math_max, math_min = math.max, math.min

local Flyout = {}
ns.UI.Flyout = Flyout

local Pure = {}
Flyout.Pure = Pure

local OWNER = "UI.Flyout"
local current -- the open flyout

---------------------------------------------------------------------------
-- Pure: placement
---------------------------------------------------------------------------

-- Pixels to move a flyout up so that, opening down from anchorTop, it stays above
-- boundsBottom + pad; never so far that its top passes boundsTop - pad. Nil inputs: 0.
function Pure.ShiftUp(anchorTop, height, boundsTop, boundsBottom, pad)
  if not (anchorTop and boundsTop and boundsBottom) then return 0 end
  local need = (boundsBottom + pad) - (anchorTop - height)
  if need <= 0 then return 0 end
  return math_max(0, math_min(need, (boundsTop - pad) - anchorTop))
end

-- true when a menu of `height` opening under anchorBottom would leave the bounds, but fits above.
function Pure.OpensUp(anchorBottom, anchorTop, height, gap, boundsTop, boundsBottom)
  if not (anchorBottom and anchorTop and boundsTop and boundsBottom) then return false end
  local below = anchorBottom - gap - height >= boundsBottom
  local above = anchorTop + gap + height <= boundsTop
  return not below and above
end

-- Height of the item list: padding, then each item by kind.
function Pure.ItemsHeight(items)
  local size = Theme.size
  local h = 2 * size.flyoutPadding
  for _, item in ipairs(items) do
    if item.isSeparator then
      h = h + size.flyoutSeparator
    elseif item.isHeader then
      h = h + size.flyoutHeader
    else
      h = h + size.flyoutItem
    end
  end
  return h
end

---------------------------------------------------------------------------
-- Rows (pooled per kind)
---------------------------------------------------------------------------

local function call(fn, ...)
  if fn then Util.SafeCallKeep("widgets:flyout", fn, ...) end
end

local function paintItem(row)
  local item = row.item
  local on = (row.hovered or item.selected) and not item.disabled
  Widgets.PaintOrHide(row.bg, on and "bg.hover" or nil)
end

local function onItemEnter(row)
  row.hovered = true
  paintItem(row)
end

local function onItemLeave(row)
  row.hovered = false
  paintItem(row)
end

local function onItemClick(row, mouseButton)
  local item, fly = row.item, row.flyout
  if not item or item.disabled then return end
  if not item.keepOpen then fly:Close() end
  call(item.onClick, item, mouseButton)
end

local function newItemRow(fly)
  local row = CreateFrame("Button", nil, fly.content)
  row.flyout = fly
  row:SetHeight(Theme.size.flyoutItem)
  row.bg = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  row.bg:Hide()
  row.tile = Widgets.IconTile(row, Theme.icon.inline)
  row.tile:SetPoint("LEFT", row, "LEFT", Theme.space[2], 0)
  row.label = row:CreateFontString(nil, "OVERLAY")
  row.label:SetFontObject(Theme.font("body"))
  row.label:SetJustifyH("LEFT")
  row.label:SetWordWrap(false)
  row.right = row:CreateFontString(nil, "OVERLAY")
  row.right:SetFontObject(Theme.font("caption"))
  row.right:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
  Widgets.TextColor(row.right, "text.muted")
  row.check = row:CreateTexture(nil, "ARTWORK")
  row.check:SetTexture(Theme.texture("check"))
  row.check:SetSize(Theme.size.chevron + 2, Theme.size.chevron + 2)
  row.check:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
  Widgets.Paint(row.check, "accent")
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnEnter", onItemEnter)
  row:SetScript("OnLeave", onItemLeave)
  row:SetScript("OnClick", onItemClick)
  return row
end

local function bindItem(row, item)
  row.item = item
  row.hovered = false
  local hasIcon = item.icon ~= nil
  row.tile:SetShown(hasIcon)
  row.tile:SetIcon(item.icon)
  if item.textKey then
    ns.UI.Text.Set(row.label, item.textKey, item.textArgs)
  else
    ns.UI.Text.Clear(row.label)
    row.label:SetText(item.text or "")
  end
  Widgets.TextColor(row.label, item.checked and "accent" or "text.primary")
  row.check:SetShown(item.checked == true)
  row.right:SetText(item.rightText or "")
  row.right:SetShown(item.rightText ~= nil and not item.checked)

  local inset = Theme.space[2]
  if row.check:IsShown() then
    inset = inset + row.check:GetWidth() + Theme.space[2]
  elseif row.right:IsShown() then
    inset = inset + Widgets.TextWidth(row.right) + Theme.space[2]
  end
  row.labelInset = inset
  row.label:ClearAllPoints()
  if hasIcon then
    row.label:SetPoint("LEFT", row.tile, "RIGHT", Theme.space[2], 0)
  else
    row.label:SetPoint("LEFT", row, "LEFT", Theme.space[2], 0)
  end
  row.label:SetPoint("RIGHT", row, "RIGHT", -inset, 0)
  row:SetAlpha(item.disabled and Theme.alpha.disabled or 1)
  ns.UI.Tooltip:Attach(row, item.tooltip)
  paintItem(row)
end

local function newHeaderRow(fly)
  local row = CreateFrame("Frame", nil, fly.content)
  row:SetHeight(Theme.size.flyoutHeader)
  row.label = row:CreateFontString(nil, "OVERLAY")
  row.label:SetFontObject(Theme.font("overline"))
  row.label:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", Theme.space[2], Theme.space[1])
  Widgets.TextColor(row.label, "text.muted")
  return row
end

local function bindHeader(row, item)
  row.item = item
  if item.textKey then
    ns.UI.Text.SetUpper(row.label, item.textKey, item.textArgs)
  else
    ns.UI.Text.Clear(row.label)
    row.label:SetText(Util.Upper(item.text or ""))
  end
end

local function newSeparatorRow(fly)
  local row = CreateFrame("Frame", nil, fly.content)
  row:SetHeight(Theme.size.flyoutSeparator)
  row.line = Widgets.Line(row, "ARTWORK", "border.subtle")
  row.line:SetPoint("LEFT", row, "LEFT", Theme.size.flyoutPadding, 0)
  row.line:SetPoint("RIGHT", row, "RIGHT", -Theme.size.flyoutPadding, 0)
  return row
end

local KINDS = {
  item = { new = newItemRow, bind = bindItem },
  header = { new = newHeaderRow, bind = bindHeader },
  separator = { new = newSeparatorRow, bind = function(row, item) row.item = item end },
}

local function kindOf(item)
  if item.isSeparator then return "separator" end
  if item.isHeader then return "header" end
  return "item"
end

---------------------------------------------------------------------------
-- Opening and closing
---------------------------------------------------------------------------

local function onGlobalMouseDown()
  local fly = current
  if not fly or not fly.open then return end
  if fly:IsMouseOver() then return end
  local anchor = fly.anchor
  if anchor and anchor.IsMouseOver and anchor:IsMouseOver() then return end -- the anchor toggles it
  fly:Close()
end

local function onKeyDown(self, key)
  if InCombatLockdown() then return end
  if key == "ESCAPE" then
    self:SetPropagateKeyboardInput(false)
    self:Close()
  else
    self:SetPropagateKeyboardInput(true)
  end
end

local function takeKeyboard(fly, take)
  if take and InCombatLockdown() then take = false end
  if take then
    fly:EnableKeyboard(true)
    fly:SetPropagateKeyboardInput(true)
  else
    fly:EnableKeyboard(false)
  end
  fly.keyboard = take
end

local function onAnchorHide(anchor)
  if current and current.anchor == anchor then current:Close() end
end

local Methods = {}

function Methods:SetItems(items)
  self.items = items or {}
  for _, pool in pairs(self.pools) do
    for _, row in ipairs(pool) do row:Hide() end
    pool.used = 0
  end
  local y = Theme.size.flyoutPadding
  for _, item in ipairs(self.items) do
    local kind = kindOf(item)
    local pool = self.pools[kind]
    pool.used = pool.used + 1
    local row = pool[pool.used]
    if not row then
      row = KINDS[kind].new(self)
      pool[pool.used] = row
    end
    KINDS[kind].bind(row, item)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self.content, "TOPLEFT", Theme.size.flyoutPadding, -y)
    row:SetPoint("RIGHT", self.content, "RIGHT", -Theme.size.flyoutPadding, 0)
    row:Show()
    y = y + row:GetHeight()
  end
  self.contentHeight = Pure.ItemsHeight(self.items)
  self:SetHeight(self.contentHeight)
end

-- Item rows in order (tests, debugging).
function Methods:GetItemRows()
  local rows = {}
  for i = 1, self.pools.item.used do rows[i] = self.pools.item[i] end
  return rows
end

-- Anchors the flyout dx px from its final place (the open animation slides from there).
function Methods:Place(dx)
  local anchor, side, gap = self.anchor, self.side, Theme.space[2]
  self:ClearAllPoints()
  if side == "BOTTOM" then
    if self.opensUp then
      self:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, Theme.space[1])
    else
      self:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -Theme.space[1])
    end
  elseif side == "LEFT" then
    self:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -gap + dx, self.shift)
  else
    self:SetPoint("TOPLEFT", anchor, "TOPRIGHT", gap + dx, self.shift)
  end
end

local function animate(fly)
  local offset = 0
  if fly.side ~= "BOTTOM" then offset = Theme.motion.flyoutOffset * (fly.side == "LEFT" and -1 or 1) end
  if not Theme.motion.enabled then
    fly:Place(0)
    return
  end
  local group = fly.openAnim
  if group == nil then
    group = fly.CreateAnimationGroup and fly:CreateAnimationGroup() or false
    if group then
      group.alpha = group:CreateAnimation("Alpha")
      group.alpha:SetFromAlpha(0)
      group.alpha:SetToAlpha(1)
      group.move = group:CreateAnimation("Translation")
      group:SetScript("OnFinished", function() if fly.open then fly:Place(0) end end)
    end
    fly.openAnim = group
  end
  if not group then
    fly:Place(0)
    return
  end
  group:Stop()
  fly:Place(offset)
  group.move:SetOffset(-offset, 0)
  group.alpha:SetDuration(Theme.motion.flyout)
  group.move:SetDuration(Theme.motion.flyout)
  group:Play()
end

-- opts: side ("RIGHT" | "LEFT" | "BOTTOM"), bounds (frame the flyout stays inside; UIParent)
function Methods:Open(anchor, opts)
  opts = opts or {}
  if current and current ~= self then current:Close() end
  current = self
  self.anchor, self.side = anchor, opts.side or "RIGHT"
  self.open = true

  local scale = anchor.GetEffectiveScale and anchor:GetEffectiveScale()
  local base = self:GetParent() and self:GetParent().GetEffectiveScale and self:GetParent():GetEffectiveScale()
  if type(scale) == "number" and type(base) == "number" and base > 0 then self:SetScale(scale / base) end

  if self.build then
    local ok, height = Util.SafeCallKeep("widgets:flyout", self.build, self.content, self)
    if ok and type(height) == "number" then
      self.contentHeight = height
      self:SetHeight(height)
    end
  end

  local bounds = opts.bounds or UIParent
  local height, pad = self:GetHeight(), Theme.space[2]
  self.shift, self.opensUp = 0, false
  if self.side == "BOTTOM" then
    self.opensUp = Pure.OpensUp(anchor:GetBottom(), anchor:GetTop(), height, Theme.space[1],
      bounds:GetTop(), bounds:GetBottom())
  else
    self.shift = Pure.ShiftUp(anchor:GetTop(), height, bounds:GetTop(), bounds:GetBottom(), pad)
  end

  if not anchor.craftbuddyFlyoutHooked then
    anchor.craftbuddyFlyoutHooked = true
    anchor:HookScript("OnHide", onAnchorHide)
  end
  self:Show()
  self:Raise() -- also over the secure buttons that sit one strata above CraftBuddy's window (Button.MacroLayer)
  ns.Events:On("GLOBAL_MOUSE_DOWN", onGlobalMouseDown, OWNER)
  takeKeyboard(self, true)
  animate(self)
end

function Methods:Close()
  if not self.open then return end
  self.open = false
  if current == self then current = nil end
  if self.openAnim then self.openAnim:Stop() end
  ns.Events:Off("GLOBAL_MOUSE_DOWN", OWNER)
  takeKeyboard(self, false)
  self:Hide()
  if self.onClose then call(self.onClose, self) end
end

function Methods:Toggle(anchor, opts)
  if self.open and self.anchor == anchor then
    self:Close()
  else
    self:Open(anchor, opts)
  end
end

function Methods:IsOpen()
  return self.open == true
end

-- The open CraftBuddy flyout, if any.
function Flyout.Current()
  return current
end

function Flyout:Create(opts)
  opts = opts or {}
  local fly = CreateFrame("Frame", nil, opts.parent or UIParent)
  Widgets.Mix(fly, Methods)
  fly:SetWidth(opts.width or Theme.size.flyoutWidth)
  fly:SetFrameStrata("DIALOG")
  fly:SetToplevel(true)
  fly:SetClampedToScreen(true)
  fly:EnableMouse(true) -- clicks on the panel do not reach what is under it
  fly.build, fly.onClose = opts.build, opts.onClose

  fly.shadow = Widgets.RoundedTexture(fly, "BACKGROUND", "window", 0, -1)
  fly.shadow:ClearAllPoints()
  fly.shadow:SetPoint("TOPLEFT", fly, "TOPLEFT", -Theme.space[1], -Theme.space[1] / 2)
  fly.shadow:SetPoint("BOTTOMRIGHT", fly, "BOTTOMRIGHT", Theme.space[1], -Theme.space[3])
  Widgets.Paint(fly.shadow, "shadow")
  Widgets.Surface(fly, "card")
  fly.skinKind = "menu" -- classic theme: the game's dropdown menu (ADR-081, UI/Widgets/Skin.lua)
  fly.skinModernOnly = { fly.shadow }
  Widgets.SetSurface(fly, "bg.raised", "border.strong")

  fly.content = CreateFrame("Frame", nil, fly)
  fly.content:SetAllPoints(fly)
  fly.pools = { item = { used = 0 }, header = { used = 0 }, separator = { used = 0 } }
  fly.items = {}
  fly.contentHeight = 2 * Theme.size.flyoutPadding
  fly:SetHeight(fly.contentHeight)

  fly:SetScript("OnKeyDown", onKeyDown)
  fly:SetScript("OnHide", function(self) if self.open then self:Close() end end)
  fly:Hide()
  return fly
end
