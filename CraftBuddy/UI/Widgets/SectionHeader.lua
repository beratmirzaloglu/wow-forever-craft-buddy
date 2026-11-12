-- SectionHeader (04 §3): "ÖĞRENEBİLİRSİN · 5" in overline type, muted, followed by a 1 px line to
-- the right edge. Upper case comes from Util.Upper, so Turkish i/ı stay right. Collapsible headers
-- show a chevron (right = collapsed, down = open) and toggle on click.
--
--   local header = ns.UI.SectionHeader:Create(parent, {
--     textKey = "SECTION_LEARNABLE", count = 5,
--     collapsible = true, collapsed = false, onToggle = function(collapsed) end,
--   })
--   header:SetPoint("TOPLEFT", ...); header:SetPoint("TOPRIGHT", ...)   -- width from its anchors
--
-- header:SetText(text, count) takes a text that is not translated (a profession's name from the client).
--
-- Inside a List the row owns the click: the header is created plain and SetCollapsible only shows
-- the chevron.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local math_pi = math.pi

local SectionHeader = {}
ns.UI.SectionHeader = SectionHeader

local HEIGHT = 16
local CHEVRON_SIZE = 10
-- The edge-arrow texture points up; these turn it right (collapsed) and down (open).
SectionHeader.ROTATION_COLLAPSED = -math_pi / 2
SectionHeader.ROTATION_OPEN = math_pi

local Methods = {}

-- Fills the label for the current language, count and state.
function Methods:Relayout()
  local label = Util.Upper(self.text or L[self.textKey])
  if self.count ~= nil then
    -- a number is formatted; a text ("3/18 on", Overview) is written as it is, in upper case
    local count = type(self.count) == "number" and Util.FormatNumber(self.count) or Util.Upper(tostring(self.count))
    label = L:F("SECTION_WITH_COUNT", { label = label, count = count })
  end
  self.label:SetText(label)
  if self.collapsible then
    self.chevronRotation = self.collapsed and SectionHeader.ROTATION_COLLAPSED or SectionHeader.ROTATION_OPEN
    self.chevron:SetRotation(self.chevronRotation)
  end
end

function Methods:SetTextKey(key, count)
  self.textKey, self.text, self.count = key, nil, count
  self:Relayout()
end

function Methods:SetText(text, count)
  self.text, self.count = text, count
  self:Relayout()
end

function Methods:SetCount(count)
  self.count = count
  self:Relayout()
end

function Methods:SetCollapsed(collapsed)
  self.collapsed = collapsed and true or false
  self:Relayout()
end

function Methods:IsCollapsed()
  return self.collapsed == true
end

-- Shows or hides the chevron; the label moves next to it.
function Methods:SetCollapsible(collapsible)
  self.collapsible = collapsible and true or false
  if self.collapsible and not self.chevron then
    self.chevron = self:CreateTexture(nil, "ARTWORK")
    self.chevron:SetTexture(Theme.texture("edge-arrow"))
    self.chevron:SetSize(CHEVRON_SIZE, CHEVRON_SIZE)
    self.chevron:SetPoint("LEFT", self, "LEFT", 0, 0)
    Widgets.Paint(self.chevron, "text.muted")
  end
  if self.chevron then self.chevron:SetShown(self.collapsible) end
  self.label:ClearAllPoints()
  if self.collapsible then
    self.label:SetPoint("LEFT", self.chevron, "RIGHT", Theme.space[1], 0)
  else
    self.label:SetPoint("LEFT", self, "LEFT", 0, 0)
  end
  self:Relayout()
end

local function onClick(self)
  self:SetCollapsed(not self.collapsed)
  if self.onToggle then Util.SafeCallKeep("widgets:sectionheader", self.onToggle, self.collapsed) end
end

function SectionHeader:Create(parent, opts)
  local header = CreateFrame(opts.collapsible and "Button" or "Frame", nil, parent)
  Widgets.Mix(header, Methods)
  header.textKey, header.count = opts.textKey, opts.count
  header.collapsed = opts.collapsed == true
  header.onToggle = opts.onToggle
  header:SetHeight(HEIGHT)

  header.label = header:CreateFontString(nil, "OVERLAY")
  header.label:SetFontObject(Theme.font("overline"))
  Widgets.TextColor(header.label, "text.muted")

  header.line = Widgets.Line(header, "ARTWORK", "border.subtle")
  header.line:SetPoint("LEFT", header.label, "RIGHT", Theme.space[2], 0)
  header.line:SetPoint("RIGHT", header, "RIGHT", 0, 0)

  if opts.collapsible then header:SetScript("OnClick", onClick) end
  header:SetCollapsible(opts.collapsible)
  Widgets.FollowLanguage(header)
  return header
end
