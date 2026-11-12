-- ScrollArea: a frame whose child scrolls with the wheel, with the thin scroll indicator (04 §3). The owner lays
-- its content out in area.child and says how tall it is.
--
--   local area = ns.UI.ScrollArea:Create(parent)
--   area:SetAllPoints(parent)
--   area.child:SetWidth(area:GetWidth())   -- the owner sizes the child's width
--   area:SetContentHeight(420)             -- after laying out
--   area:ScrollBy(-40) · area:ScrollTo(0) · area:GetOffset()
--   area:Wheel(frame)                      -- a child frame that eats the wheel passes it on
local ADDON_NAME, ns = ...

local Widgets = ns.UI.Widgets
local math_max, math_min = math.max, math.min

local ScrollArea = {}
ns.UI.ScrollArea = ScrollArea
ScrollArea.STEP = 40

local Methods = {}

function Methods:ScrollTo(offset)
  local max = math_max(0, (self.contentHeight or 0) - (self.scroll:GetHeight() or 0))
  self.offset = math_max(0, math_min(max, offset or 0))
  self.scroll:SetVerticalScroll(self.offset)
  self.indicator:Update(self.offset, max, self.scroll:GetHeight() or 0)
end

function Methods:ScrollBy(delta)
  self:ScrollTo((self.offset or 0) + delta)
end

function Methods:GetOffset()
  return self.offset or 0
end

function Methods:SetContentHeight(height)
  self.contentHeight = height
  self.child:SetHeight(math_max(1, height))
  self:ScrollTo(self.offset)
end

function Methods:Wheel(frame)
  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta) self:ScrollBy(-delta * ScrollArea.STEP) end)
end

function ScrollArea:Create(parent)
  local area = CreateFrame("Frame", nil, parent)
  Widgets.Mix(area, Methods)
  area.scroll = CreateFrame("ScrollFrame", nil, area)
  area.scroll:SetAllPoints(area)
  area.child = CreateFrame("Frame", nil, area.scroll)
  area.child:SetSize(1, 1)
  area.scroll:SetScrollChild(area.child)
  area.indicator = Widgets.ScrollIndicator(area)
  area:Wheel(area.scroll)
  area:SetScript("OnSizeChanged", function() area:ScrollTo(area.offset) end)
  return area
end
