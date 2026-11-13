-- Tabs (04 §3): a row of tabs over a content area. Each tab is a label and an optional count in a small
-- pill; the current tab's label is primary with a 2 px accent line under it, the others secondary (primary on
-- hover). Tabs are as wide as their text and 24 px apart.
--
--   local tabs = ns.UI.Tabs:Create(parent, {
--     tabs = { { value = "general", textKey = "SETTINGS_TAB_GENERAL" }, { value = "map", textKey = "…" } },
--     get = function() return current end, set = function(value) … end,
--   })
--   tabs:SetCount("general", 8)    -- nil hides the pill
--   tabs:Refresh()                 -- after the value changed elsewhere
--   tabs:SetTabs({ … })            -- other tabs (a profession page's, which follow the profession)
-- opts.line draws a 1 px border.subtle line under the whole row (tabbed pages).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local ipairs, math_max = ipairs, math.max

local Tabs = {}
ns.UI.Tabs = Tabs

local UNDERLINE = 2
local PILL_PAD = 6 -- a count pill's side padding
local PILL_HEIGHT = 16

local Methods = {}

function Methods:GetValue()
  local ok, value = Util.SafeCall(self.get)
  if ok then return value end
end

local function paint(tab)
  local on = tab.active or tab.hovered
  Widgets.TextColor(tab.label, on and "text.primary" or "text.secondary")
  tab.underline:SetShown(tab.active == true)
end

function Methods:Refresh()
  local value = self:GetValue()
  local folded = false -- the current tab is in "More"
  for i, tab in ipairs(self.tabs) do
    tab.active = tab.def.value == value
    paint(tab)
    if tab.active and self.shown and i > self.shown then folded = true end
  end
  if self.more then
    self.more.active = folded
    self.more.underline:SetShown(folded)
    self.more:Paint(folded and "text.primary" or "text.secondary")
  end
end

-- The tabs that fit a width (pure): widths of the tabs, the width there is, the gap at its widest and narrowest, the
-- "More" tab's width. -> gap, shown (how many fit; #widths when all do).
function Tabs.Fit(widths, available, gapMax, gapMin, moreWidth)
  local n = #widths
  local function total(count, gap, more)
    local x = 0
    for i = 1, count do x = x + widths[i] end
    local items = count + (more and 1 or 0)
    x = x + math_max(0, items - 1) * gap + (more and moreWidth or 0)
    return x
  end
  if not available or available <= 0 or total(n, gapMax) <= available then return gapMax, n end
  -- narrower gaps first, as wide as still fits
  for gap = gapMax, gapMin, -2 do
    if total(n, gap) <= available then return gap, n end
  end
  -- then fold the last tabs into "More"
  for count = n - 1, 1, -1 do
    if total(count, gapMin, true) <= available then return gapMin, count end
  end
  return gapMin, 1
end

local function newMore(row)
  local more = CreateFrame("Button", nil, row)
  more.label = more:CreateFontString(nil, "OVERLAY")
  more.label:SetFontObject(Theme.font("strong"))
  more.label:SetPoint("LEFT", more, "LEFT", 0, 0)
  -- a drawn chevron, not a "▾" in the text: Inter has no glyph for it (the game drew a box)
  more.chevron = more:CreateTexture(nil, "ARTWORK")
  more.chevron:SetTexture(Theme.texture("edge-arrow"))
  more.chevron:SetSize(Theme.size.chevron, Theme.size.chevron)
  more.chevron:SetRotation(math.pi) -- the edge arrow points up; turned it points down
  more.chevron:SetPoint("LEFT", more.label, "RIGHT", Theme.space[1], 0)
  function more:Paint(token)
    Widgets.TextColor(self.label, token)
    Widgets.Paint(self.chevron, token)
  end
  more:Paint("text.secondary")
  more.underline = more:CreateTexture(nil, "OVERLAY")
  more.underline:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(more.underline, "accent")
  more.underline:SetHeight(UNDERLINE)
  more.underline:SetPoint("BOTTOMLEFT", more, "BOTTOMLEFT", 0, 0)
  more.underline:SetPoint("BOTTOMRIGHT", more, "BOTTOMRIGHT", 0, 0)
  more:RegisterForClicks("LeftButtonUp")
  more:SetScript("OnEnter", function(self) self:Paint("text.primary") end)
  more:SetScript("OnLeave", function(self) self:Paint(self.active and "text.primary" or "text.secondary") end)
  more:SetScript("OnClick", function(self)
    if not row.flyout then row.flyout = ns.UI.Flyout:Create({ width = 200 }) end
    local items, value = {}, row:GetValue()
    for i = row.shown + 1, #row.tabs do
      local tab = row.tabs[i]
      items[#items + 1] = { textKey = tab.def.textKey, checked = tab.def.value == value, onClick = function()
        Util.SafeCall(row.set, tab.def.value)
        row:Refresh()
      end }
    end
    row.flyout:SetItems(items)
    row.flyout:Toggle(self, { side = "BOTTOM" })
  end)
  return more
end

-- Measures every tab for the current language and lays the row out. When the row is too narrow the gaps shrink, then
-- the last tabs go into a "More" menu (0.2.0-test.7: Settings' tabs ran past the window).
function Methods:Relayout()
  local widths = {}
  for i, tab in ipairs(self.tabs) do
    tab.label:SetText(L:F(tab.def.textKey))
    local w = Widgets.TextWidth(tab.label)
    local count = tab.def.count
    tab.pill:SetShown(count ~= nil)
    if count ~= nil then
      tab.count:SetText(Util.FormatNumber(count))
      local pw = Widgets.TextWidth(tab.count) + 2 * PILL_PAD
      tab.pill:SetWidth(pw)
      w = w + Theme.space[2] - 2 + pw
    end
    widths[i] = w
  end
  self.more = self.more or newMore(self)
  self.more.label:SetText(L.TABS_MORE)
  local moreWidth = Widgets.TextWidth(self.more.label) + Theme.space[1] + Theme.size.chevron
  local gap, shown = Tabs.Fit(widths, self:GetWidth() or 0, Theme.space[6], Theme.space[3], moreWidth)
  self.shown = shown
  local x = 0
  for i, tab in ipairs(self.tabs) do
    tab:SetShown(i <= shown)
    if i <= shown then
      tab:SetWidth(widths[i])
      tab:ClearAllPoints()
      tab:SetPoint("TOPLEFT", self, "TOPLEFT", x, 0)
      tab:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", x, 0)
      x = x + widths[i] + (i < #self.tabs and gap or 0)
    end
  end
  self.more:SetShown(shown < #self.tabs)
  if shown < #self.tabs then
    self.more:SetWidth(moreWidth)
    self.more:ClearAllPoints()
    self.more:SetPoint("TOPLEFT", self, "TOPLEFT", x, 0)
    self.more:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", x, 0)
    x = x + moreWidth
  end
  self.fitWidth = x
  self:Refresh()
end

function Methods:SetCount(value, count)
  for _, tab in ipairs(self.tabs) do
    if tab.def.value == value then tab.def.count = count end
  end
  self:Relayout()
end

function Methods:GetTab(value)
  for _, tab in ipairs(self.tabs) do
    if tab.def.value == value then return tab end
  end
end

local function onEnter(tab) tab.hovered = true; paint(tab) end
local function onLeave(tab) tab.hovered = false; paint(tab) end

local function onClick(tab)
  if tab.active then return end
  Util.SafeCall(tab.owner.set, tab.def.value) -- an error is reported; the tabs keep working
  tab.owner:Refresh()
end

local function newTab(row)
  local tab = CreateFrame("Button", nil, row)
  tab.owner = row
  tab.label = tab:CreateFontString(nil, "OVERLAY")
  tab.label:SetFontObject(Theme.font("strong"))
  tab.label:SetPoint("LEFT", tab, "LEFT", 0, 0)
  tab.pill = CreateFrame("Frame", nil, tab)
  tab.pill:SetHeight(PILL_HEIGHT)
  tab.pill:SetPoint("LEFT", tab.label, "RIGHT", Theme.space[2] - 2, 0)
  Widgets.Surface(tab.pill, "card")
  Widgets.SetSurface(tab.pill, "bg.selected", nil)
  tab.count = tab.pill:CreateFontString(nil, "OVERLAY")
  tab.count:SetFontObject(Theme.font("overline"))
  Widgets.TextColor(tab.count, "text.muted")
  tab.count:SetPoint("CENTER", tab.pill, "CENTER", 0, 0)
  tab.underline = tab:CreateTexture(nil, "OVERLAY")
  tab.underline:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(tab.underline, "accent")
  tab.underline:SetHeight(UNDERLINE)
  tab.underline:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 0, 0)
  tab.underline:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", 0, 0)
  tab:RegisterForClicks("LeftButtonUp")
  tab:SetScript("OnEnter", onEnter)
  tab:SetScript("OnLeave", onLeave)
  tab:SetScript("OnClick", onClick)
  return tab
end

-- Puts these tabs ({ value, textKey, count }) in the row, reusing the buttons it has.
function Methods:SetTabs(defs)
  self.pool = self.pool or {}
  for _, tab in ipairs(self.tabs or {}) do
    tab:Hide()
    self.pool[#self.pool + 1] = tab
  end
  self.tabs = {}
  for i, def in ipairs(defs or {}) do
    local tab = table.remove(self.pool) or newTab(self)
    tab.def = { value = def.value, textKey = def.textKey, count = def.count }
    tab.hovered = false
    tab:Show()
    self.tabs[i] = tab
  end
  self:Relayout()
end

-- opts: tabs ({ value, textKey, count }), get(), set(value), line
function Tabs:Create(parent, opts)
  local row = CreateFrame("Frame", nil, parent)
  Widgets.Mix(row, Methods)
  row.get, row.set = opts.get, opts.set
  row:SetHeight(Theme.size.tabs)
  if opts.line then
    row.line = Widgets.Line(row, "BACKGROUND", "border.subtle")
    row.line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
  end
  row.tabs = {}
  row:SetTabs(opts.tabs)
  row:SetScript("OnSizeChanged", function(self) self:Relayout() end) -- a narrower window folds tabs into "More"
  Widgets.FollowLanguage(row)
  return row
end
