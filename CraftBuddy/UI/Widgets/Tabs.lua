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
--   tabs:SetTabs({ … })            -- other tabs (a hub whose modules came and went, P23-8)
-- opts.line draws a 1 px border.subtle line under the whole row (hub pages).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local ipairs = ipairs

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
  for _, tab in ipairs(self.tabs) do
    tab.active = tab.def.value == value
    paint(tab)
  end
end

-- Measures every tab for the current language and lays the row out.
function Methods:Relayout()
  local x = 0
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
    tab:SetWidth(w)
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", self, "TOPLEFT", x, 0)
    tab:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", x, 0)
    x = x + w + (i < #self.tabs and Theme.space[6] or 0)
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
  Widgets.FollowLanguage(row)
  return row
end
