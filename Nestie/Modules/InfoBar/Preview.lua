-- Info Bar preview (25 §9, B5, P23-16): the page's first card shows the bar as it is, with live values.
--
--   ┌──────────────────────────────────────────────┐
--   │ ⌖ 28.7, 70.6   ◎ 2g 2s   ⛨ 87%   ▮ 158 ms    │   the shown elements, in bar order: drag one to
--   └──────────────────────────────────────────────┘   a new place (a thin accent line marks it), click
--   [+ Bags] [+ Clock] [+ Supplies]                     to hide it; the hidden ones below, click to show
--   Drag to reorder · click to hide or show
--
-- The elements card's list stays (gamepad and keyboard). Values are read with Bar.Read when the page
-- lays the card out and once a second while the page shows (Page.lua's ticker).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local UI = ns.UI
local ipairs, pairs, math_abs, math_max = ipairs, pairs, math.abs, math.max

local InfoBar = ns.Modules.InfoBar
local Logic = InfoBar.Logic

local Preview = {}
InfoBar.Preview = Preview

local Pure = {}
Preview.Pure = Pure

-- Where a drop lands among the other shown chips: centers = { { x, y }, … } in order, rowHeight the
-- strip's line height (chips wrap). -> 1 … #centers + 1 (Logic.PlaceShown's index).
function Pure.DropIndex(centers, x, y, rowHeight)
  local half = (rowHeight or 0) / 2
  for i, c in ipairs(centers) do
    if y and c.y < y - half then return i end -- the first chip of a line under the cursor's
    if (not y or math_abs(c.y - y) <= half) and x < c.x then return i end
  end
  return #centers + 1
end

local function M() return InfoBar.Module end

local function nameKey(id)
  return "INFOBAR_ELEMENT_" .. id:upper()
end

---------------------------------------------------------------------------
-- Chips
---------------------------------------------------------------------------

local Methods = {}

local function cursorPoint(self)
  local x, y = GetCursorPosition()
  local scale = self:GetEffectiveScale() or 1
  if not x or scale == 0 then return nil end
  return x / scale, y / scale
end

-- The other shown chips' centres, in order.
local function otherCenters(self, id)
  local out = {}
  for _, other in ipairs(self.order) do
    if other ~= id then
      local cx, cy = self.chips[other]:GetCenter()
      if cx then out[#out + 1] = { x = cx, y = cy, id = other } end
    end
  end
  return out
end

-- Where the dragged chip would land now; the accent line goes there.
function Methods:DropTarget()
  local x, y = cursorPoint(self)
  local centers = otherCenters(self, self.dragging)
  local index = x and Pure.DropIndex(centers, x, y, Theme.size.infoBarHeight) or nil
  return index, centers
end

local function track(self)
  local index, centers = self:DropTarget()
  local line = self.indicator
  if not index then
    line:Hide()
    return
  end
  line:ClearAllPoints()
  local before = centers[index] and self.chips[centers[index].id]
  local after = not before and centers[#centers] and self.chips[centers[#centers].id]
  if before then
    line:SetPoint("RIGHT", before, "LEFT", -Theme.space[1], 0)
    line:Show()
  elseif after then
    line:SetPoint("LEFT", after, "RIGHT", Theme.space[1], 0)
    line:Show()
  else
    line:Hide()
  end
end

local function onDragStart(chip)
  local self = chip.preview
  if self.locked then return end
  self.dragging = chip.id
  chip:SetAlpha(0.4)
  self:SetScript("OnUpdate", track)
end

local function onDragStop(chip)
  local self = chip.preview
  if self.dragging ~= chip.id then return end
  local index = self:DropTarget()
  self.dragging = nil
  self:SetScript("OnUpdate", nil)
  self.indicator:Hide()
  chip:SetAlpha(1)
  chip.skipClick = true -- the button may still hear the click of this drop
  C_Timer.After(0, function() chip.skipClick = nil end)
  if index then M():PlaceElement(chip.id, index) end
end

local function chipTooltip(chip)
  return { { L[nameKey(chip.id)], "text.primary" }, { L.INFOBAR_PREVIEW_CHIP_TIP, "text.muted" } }
end

local function newChip(self, id)
  local size = Theme.size
  local chip = CreateFrame("Button", nil, self.strip)
  chip.id, chip.preview = id, self
  chip:SetHeight(size.infoBarHeight)
  chip:RegisterForClicks("LeftButtonUp")
  chip:RegisterForDrag("LeftButton")
  chip.icon = chip:CreateTexture(nil, "ARTWORK")
  chip.icon:SetTexture(Theme.texture(InfoBar.Bar.ELEMENTS[id].icon))
  chip.icon:SetSize(size.infoBarIcon, size.infoBarIcon)
  chip.icon:SetPoint("LEFT", chip, "LEFT", 0, 0)
  Widgets.Paint(chip.icon, "text.secondary")
  chip.value = chip:CreateFontString(nil, "OVERLAY")
  chip.value:SetFontObject(Theme.font("numeric"))
  chip.value:SetJustifyH("LEFT")
  chip.value:SetWordWrap(false)
  chip.value:SetPoint("LEFT", chip.icon, "RIGHT", Theme.space[1], 0)
  chip:SetScript("OnClick", function(c)
    if c.skipClick or self.locked then return end
    M():SetShown(c.id, false)
  end)
  chip:SetScript("OnDragStart", function(c) Util.SafeCallAs("infobar:preview:drag", onDragStart, c) end)
  chip:SetScript("OnDragStop", function(c) Util.SafeCallAs("infobar:preview:drop", onDragStop, c) end)
  UI.Tooltip:Attach(chip, chipTooltip, "ANCHOR_TOP")
  return chip
end

local function newOff(self, id)
  local off = CreateFrame("Button", nil, self)
  off.id = id
  off:SetHeight(Theme.size.badge + 2 * Theme.space[1])
  off:RegisterForClicks("LeftButtonUp")
  Widgets.Surface(off, "control")
  Widgets.SetSurface(off, nil, "border.subtle")
  off.label = off:CreateFontString(nil, "OVERLAY")
  off.label:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(off.label, "text.secondary")
  off.label:SetPoint("CENTER", off, "CENTER", 0, 0)
  off:SetScript("OnClick", function(o)
    if not self.locked then M():SetShown(o.id, true) end
  end)
  off:SetScript("OnEnter", function(o) if not self.locked then Widgets.SetSurface(o, "bg.hover", "border.strong") end end)
  off:SetScript("OnLeave", function(o) Widgets.SetSurface(o, nil, "border.subtle") end)
  return off
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------

-- Reads the shown chips' values; true when one changed.
function Methods:ReadValues()
  local changed = false
  for _, id in ipairs(self.order) do
    local chip = self.chips[id]
    local text, token = InfoBar.Bar.Read(id)
    if token ~= chip.token then
      chip.token = token
      Widgets.TextColor(chip.value, token)
    end
    if text ~= chip.text then
      chip.text = text
      chip.value:SetText(text)
      changed = true
    end
  end
  return changed
end

-- Lays the chips out in lines as wide as the card; -> the height.
function Methods:Layout()
  local space, size = Theme.space, Theme.size
  local width = self:GetWidth() or 0
  if width <= 0 then width = math.huge end
  local pad, gap = space[2], space[3]
  local x, line = pad, 0
  for _, id in ipairs(self.order) do
    local chip = self.chips[id]
    local w = size.infoBarIcon + space[1] + Widgets.TextWidth(chip.value)
    if x > pad and x + w + pad > width then
      x, line = pad, line + 1
    end
    chip:SetWidth(w)
    chip:ClearAllPoints()
    chip:SetPoint("TOPLEFT", self.strip, "TOPLEFT", x, -line * size.infoBarHeight)
    x = x + w + gap
  end
  local lines = #self.order > 0 and line + 1 or 1
  local stripHeight = lines * size.infoBarHeight
  self.strip:SetHeight(stripHeight)
  self.empty:SetShown(#self.order == 0)
  -- the hidden elements under the strip
  local y = stripHeight + space[2]
  x = 0
  local offHeight = size.badge + 2 * space[1]
  local any = false
  for _, id in ipairs(self.hidden) do
    local off = self.offs[id]
    local w = Widgets.TextWidth(off.label) + 2 * space[2]
    if x > 0 and x + w > width then
      x, y = 0, y + offHeight + space[1]
    end
    off:SetWidth(w)
    off:ClearAllPoints()
    off:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
    x = x + w + space[1]
    any = true
  end
  if any then y = y + offHeight + space[2] end
  self.hint:ClearAllPoints()
  self.hint:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
  y = y + Widgets.TextHeight(self.hint)
  self:SetHeight(y)
  return y
end

-- Takes the order and the switches again; locked: the bar is off (dimmed, nothing moves).
function Methods:Refresh(locked)
  self.locked = locked == true
  local m = M()
  local shown = m.db.elements.shown
  self.order, self.hidden = {}, {}
  for _, id in ipairs(Logic.NormalizeOrder(m.db.elements.order)) do
    if shown[id] then self.order[#self.order + 1] = id else self.hidden[#self.hidden + 1] = id end
  end
  local wanted = {}
  for _, id in ipairs(self.order) do
    wanted[id] = true
    self.chips[id] = self.chips[id] or newChip(self, id)
    self.chips[id]:Show()
  end
  for id, chip in pairs(self.chips) do
    if not wanted[id] then
      chip:Hide()
      chip.text = nil
    end
  end
  wanted = {}
  for _, id in ipairs(self.hidden) do
    wanted[id] = true
    self.offs[id] = self.offs[id] or newOff(self, id)
    self.offs[id].label:SetText(L:F("INFOBAR_PREVIEW_ADD", { name = L[nameKey(id)] }))
    self.offs[id]:Show()
  end
  for id, off in pairs(self.offs) do
    if not wanted[id] then off:Hide() end
  end
  self:ReadValues()
  self:SetAlpha(self.locked and Theme.alpha.locked or 1)
  return self:Layout()
end

-- Once a second while the page shows; true when the height changed (the page lays out again).
function Methods:Tick()
  if not self:ReadValues() then return false end
  local before = self:GetHeight()
  return self:Layout() ~= before
end

function Methods:GetChip(id)
  return self.chips[id]
end

function Methods:GetOff(id)
  return self.offs[id]
end

function Preview.Create(parent)
  local self = CreateFrame("Frame", nil, parent)
  Widgets.Mix(self, Methods)
  self.chips, self.offs, self.order, self.hidden = {}, {}, {}, {}
  self.strip = CreateFrame("Frame", nil, self)
  self.strip:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
  self.strip:SetPoint("RIGHT", self, "RIGHT", 0, 0)
  Widgets.Surface(self.strip, "control")
  Widgets.SetSurface(self.strip, "bg.window", "border.strong")
  self.empty = self.strip:CreateFontString(nil, "OVERLAY")
  self.empty:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(self.empty, "text.muted")
  self.empty:SetPoint("CENTER", self.strip, "CENTER", 0, 0)
  UI.Text.Set(self.empty, "INFOBAR_PREVIEW_EMPTY")
  self.indicator = self.strip:CreateTexture(nil, "OVERLAY")
  self.indicator:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(self.indicator, "accent")
  self.indicator:SetSize(2, math_max(1, Theme.size.infoBarHeight - Theme.space[1]))
  self.indicator:Hide()
  self.hint = self:CreateFontString(nil, "OVERLAY")
  self.hint:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(self.hint, "text.muted")
  UI.Text.Set(self.hint, "INFOBAR_PREVIEW_HINT")
  return self
end
