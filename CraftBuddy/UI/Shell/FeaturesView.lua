-- Settings → Features (C1-5, docs/26 §3, §4.3 #8, ui-mockup-v4.html §8): every feature switch in one list.
--
--   ┌ No feature is on                                          [Turn on recommended] ┐   success band while
--   │ CraftBuddy listens to no event and draws nothing right now.                     │   nothing runs
--   └─────────────────────────────────────────────────────────────────────────────────┘
--   CRAFTING · 0/3 ON ───────────────────────────────────────────────  Turn all on
--   (●) Profession guide              ( ) Shopping list               two columns of switches,
--       Next step in the trade window     What the whole way needs     each with one line of words
--   GATHERING AND FISHING · 1/6 ON ──────────────────────────────────  Turn all on
--   TOOLS · 0/9 ON ──────────────────────────────────────────────────  Turn all on
--
-- A feature says its section when it registers (section = "crafting" | "gathering" | "tools"; tools when it
-- says none). With some on, the band is neutral: "4 of 18 on" and "Turn everything off".
-- It is a tab page of UI/Shell/SettingsPage.lua and offers what that page asks of one (Relayout, GetCard…).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local UI = ns.UI
local ipairs, pairs, math_max, math_floor = ipairs, pairs, math.max, math.floor

local FeaturesView = {}
UI.FeaturesView = FeaturesView

FeaturesView.SECTIONS = {
  { id = "crafting", labelKey = "FEATURES_SECTION_CRAFTING" },
  { id = "gathering", labelKey = "FEATURES_SECTION_GATHERING" },
  { id = "tools", labelKey = "FEATURES_SECTION_TOOLS" },
}
local WHEEL_STEP = 40

local Pure = {}
FeaturesView.Pure = Pure

-- { [section] = { features… } } in Features:List() order; an unknown section counts as tools.
function Pure.BySection(list)
  local known, out = {}, {}
  for _, s in ipairs(FeaturesView.SECTIONS) do known[s.id] = true; out[s.id] = {} end
  for _, f in ipairs(list) do
    local id = known[f.section] and f.section or "tools"
    out[id][#out[id] + 1] = f
  end
  return out
end

-- The ids of a section's features that are off (to turn them all on), or all of them when every one is on.
function Pure.Batch(features, isOn)
  local off = {}
  for _, f in ipairs(features) do if not isOn(f.id) then off[#off + 1] = f.id end end
  return off, #off == 0
end

local Features = function() return ns.Services.Features end

---------------------------------------------------------------------------
-- Cells and sections
---------------------------------------------------------------------------

local function fontString(parent, token, color, wrap)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(wrap == true)
  Widgets.TextColor(fs, color)
  return fs
end

FeaturesView.DESC_LINES = 2
FeaturesView.ONE_COLUMN = 480 -- narrower than this, one column (user report 2026-11-14: a narrow window cramped both)

-- The height of at most `lines` lines of a wrapped font string (pure enough to test): its string height, capped at
-- that many lines of its font. The client measures the whole text even when it shows two lines; the rest was empty
-- space with the two lines in its middle (user report 2026-11-14: "too much padding").
function FeaturesView.CappedHeight(fontString, lines)
  local full = Widgets.TextHeight(fontString)
  local _, size = fontString:GetFont()
  local spacing = fontString.GetSpacing and fontString:GetSpacing() or 0
  if type(size) ~= "number" or size <= 0 then return full end
  return math.min(full, math.ceil(lines * size + (lines - 1) * (spacing or 0) + 2))
end

-- A feature's hover: its name and its whole description (nil without one).
function FeaturesView.TipLines(f)
  if not (f and f.descKey) then return nil end
  return { { L[f.labelKey], "text.primary" }, { L[f.descKey], "text.secondary", wrap = true } }
end

local function newCell(view)
  local cell = CreateFrame("Button", nil, view.child)
  cell.toggle = UI.Toggle:Create(cell, {
    get = function() return cell.id ~= nil and Features():IsOn(cell.id) end,
    set = function(on) if cell.id then Features():Set(cell.id, on); view:Schedule() end end })
  cell.toggle:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, -2)
  cell.label = fontString(cell, "body", "text.primary")
  cell.label:SetJustifyV("TOP")
  cell.label:SetPoint("TOPLEFT", cell, "TOPLEFT", Theme.size.toggleWidth + Theme.space[3], 0)
  -- the feature's own settings (its page), when it has more than the switch
  cell.more = UI.IconButton:Create(cell, { icon = "gear", tooltipKey = "FEATURES_OPEN_SETTINGS",
    onClick = function() if cell.page then UI.MainFrame:Open(cell.page) end end })
  cell.more:SetPoint("TOPRIGHT", cell, "TOPRIGHT", 0, 2)
  cell.label:SetPoint("RIGHT", cell.more, "LEFT", -Theme.space[1], 0)
  -- two lines, then "…"; the whole description on hover (user report 2026-11-13: it was cut at one line)
  cell.desc = fontString(cell, "caption", "text.muted", true)
  cell.desc:SetJustifyV("TOP")
  if cell.desc.SetMaxLines then cell.desc:SetMaxLines(FeaturesView.DESC_LINES) end
  cell.desc:SetPoint("TOPLEFT", cell.label, "BOTTOMLEFT", 0, -2)
  cell.desc:SetPoint("RIGHT", cell.more, "LEFT", -Theme.space[1], 0)
  -- the words switch too
  cell:SetScript("OnClick", function() if cell.toggle:IsEnabled() then cell.toggle:GetScript("OnClick")(cell.toggle, "LeftButton") end end)
  cell:SetScript("OnEnter", function() Widgets.TextColor(cell.label, "accent") end)
  cell:SetScript("OnLeave", function() Widgets.TextColor(cell.label, "text.primary") end)
  cell:SetScript("OnMouseWheel", function(_, delta) view:ScrollBy(-delta * WHEEL_STEP) end)
  UI.Tooltip:Attach(cell, function() return FeaturesView.TipLines(cell.def) end)
  return cell
end

local function newSection(view, def)
  local s = { def = def, cells = {} }
  s.header = UI.SectionHeader:Create(view.child, { textKey = def.labelKey })
  s.button = UI.Button:Create(view.child, { variant = "ghost", textKey = "FEATURES_ALL_ON",
    onClick = function()
      local ids, allOn = Pure.Batch(s.features or {}, function(id) return Features():IsOn(id) end)
      if allOn then
        for _, f in ipairs(s.features or {}) do Features():Set(f.id, false) end
      else
        Features():Apply(ids)
      end
      view:Schedule()
    end })
  return s
end

---------------------------------------------------------------------------
-- The view
---------------------------------------------------------------------------

local Methods = {}

function Methods:ScrollBy(delta)
  local max = math_max(0, (self.contentHeight or 0) - (self.scroll:GetHeight() or 0))
  self.offset = math_max(0, math.min(max, (self.offset or 0) + delta))
  self.scroll:SetVerticalScroll(self.offset)
  self.indicator:Update(self.offset, max, self.scroll:GetHeight() or 0)
end

function Methods:Schedule()
  if self.pending then return end
  self.pending = true
  C_Timer.After(0, function() if self.pending then self:Relayout() end end)
end

local function layoutBand(self, on, total)
  local band = self.band
  local none = on == 0
  Widgets.SetSurface(band, none and "success.soft" or "bg.raised", none and "success.rim" or "border.subtle")
  if none then
    UI.Text.Set(band.title, "FEATURES_NONE_TITLE")
    UI.Text.Set(band.desc, "FEATURES_NONE_DESC")
    band.button:SetTextKey("FEATURES_RECOMMENDED")
    band.button:SetVariant("secondary")
  else
    UI.Text.Set(band.title, "FEATURES_SOME_TITLE", { on = on, total = total })
    UI.Text.Set(band.desc, "FEATURES_SOME_DESC")
    band.button:SetTextKey("FEATURES_ALL_OFF")
    band.button:SetVariant("ghost")
  end
  band.none = none
  local width = band:GetWidth() or 0
  band.desc:SetWidth(math_max(120, width - band.button:GetWidth() - 3 * Theme.space[4]))
  local height = Theme.space[3] * 2 + Widgets.TextHeight(band.title) + 2 + Widgets.TextHeight(band.desc)
  band:SetHeight(math_max(height, Theme.size.control + 2 * Theme.space[3]))
  return band:GetHeight()
end

function Methods:Relayout()
  self.pending = false
  local width = self.scroll:GetWidth() or 0
  if width <= 0 then width = 560 end
  self.child:SetWidth(width)
  local F = Features()
  local list = {}
  for _, f in ipairs(F:List()) do
    if f.listed ~= false then list[#list + 1] = f end -- a switch kept on its own page (Alt + click disenchant)
  end
  local on, total = F:Count()
  local y = layoutBand(self, on, total) + Theme.space[6]
  local by = Pure.BySection(list)
  local gap = Theme.space[6]
  local columns = width < FeaturesView.ONE_COLUMN and 1 or 2
  local colWidth = columns == 1 and width or math_floor((width - gap) / 2)
  for _, s in ipairs(self.sections) do
    local features = by[s.def.id]
    s.features = features
    local shown = #features > 0
    s.header:SetShown(shown)
    s.button:SetShown(shown)
    for _, cell in ipairs(s.cells) do cell:Hide(); cell.id = nil end
    if shown then
      local count = 0
      for _, f in ipairs(features) do if F:IsOn(f.id) then count = count + 1 end end
      s.header:SetCount(L:F("FEATURES_COUNT", { on = count, total = #features }))
      s.button:SetTextKey(count == #features and "FEATURES_ALL_OFF_SECTION" or "FEATURES_ALL_ON")
      -- the button to the child, the header to the child and the button: never back (no anchor loop)
      s.button:ClearAllPoints()
      s.button:SetPoint("TOPRIGHT", self.child, "TOPRIGHT", 0, -y)
      s.header:ClearAllPoints()
      s.header:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -(y + (Theme.size.control - s.header:GetHeight()) / 2))
      s.header:SetPoint("RIGHT", s.button, "LEFT", -Theme.space[2], 0)
      y = y + Theme.size.control + Theme.space[2]
      local rowHeight = 0
      for i, f in ipairs(features) do
        local cell = s.cells[i] or newCell(self)
        s.cells[i] = cell
        cell.id, cell.def = f.id, f
        cell.page = f.page ~= "Settings" and f.page or nil
        cell.more:SetShown(cell.page ~= nil)
        UI.Text.Set(cell.label, f.labelKey)
        if f.descKey then UI.Text.Set(cell.desc, f.descKey) else cell.desc:SetText("") end
        cell.toggle:Refresh()
        local col = (i - 1) % columns
        cell:SetSize(colWidth, 1) -- the width first: the description wraps to it
        local descHeight = f.descKey and FeaturesView.CappedHeight(cell.desc, FeaturesView.DESC_LINES) or 0
        cell.desc:SetHeight(math_max(1, descHeight))
        local height = math_max(Widgets.TextHeight(cell.label), Theme.size.toggleHeight or 0) + 2 + descHeight
        cell:SetSize(colWidth, height)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", self.child, "TOPLEFT", col * (colWidth + gap), -y)
        cell:Show()
        rowHeight = math_max(rowHeight, height)
        if col == columns - 1 or i == #features then
          y = y + rowHeight + Theme.space[4]
          rowHeight = 0
        end
      end
      y = y + Theme.space[3]
    end
  end
  self.contentHeight = y
  self.child:SetHeight(math_max(1, y))
  self:ScrollBy(0)
end

-- What SettingsPage asks of a tab page.
function Methods:GetCard() return nil end
function Methods:Reveal() return false end
function Methods:GetBand() return self.band end

-- Scrolls a feature's switch into view and lights it up (the search).
function Methods:RevealFeature(id)
  self:Relayout()
  for _, s in ipairs(self.sections) do
    for _, cell in ipairs(s.cells) do
      if cell.id == id and cell:IsShown() then
        local _, _, _, _, y = cell:GetPoint(1)
        self:ScrollBy(-(y or 0) - Theme.space[2] - (self.offset or 0))
        Widgets.Flash(cell, UI.CardPage.FLASH)
        return true
      end
    end
  end
  return false
end

function Methods:GetCell(id)
  for _, s in ipairs(self.sections) do
    for _, cell in ipairs(s.cells) do if cell.id == id then return cell end end
  end
end
function Methods:GetSection(id)
  for _, s in ipairs(self.sections) do if s.def.id == id then return s end end
end

function FeaturesView:Create(parent)
  local view = CreateFrame("Frame", nil, parent)
  Widgets.Mix(view, Methods)
  view.cards = {}
  view.scroll = CreateFrame("ScrollFrame", nil, view)
  view.scroll:SetAllPoints(view)
  view.child = CreateFrame("Frame", nil, view.scroll)
  view.child:SetSize(1, 1)
  view.scroll:SetScrollChild(view.child)
  view.scroll:EnableMouseWheel(true)
  view.scroll:SetScript("OnMouseWheel", function(_, delta) view:ScrollBy(-delta * WHEEL_STEP) end)
  view.indicator = Widgets.ScrollIndicator(view)

  local band = CreateFrame("Frame", nil, view.child)
  Widgets.Surface(band, "card")
  band:SetPoint("TOPLEFT", view.child, "TOPLEFT", 0, 0)
  band:SetPoint("RIGHT", view.child, "RIGHT", 0, 0)
  band.title = fontString(band, "heading", "text.primary")
  band.title:SetPoint("TOPLEFT", band, "TOPLEFT", Theme.space[4], -Theme.space[3])
  band.desc = fontString(band, "caption", "text.secondary", true)
  band.desc:SetPoint("TOPLEFT", band.title, "BOTTOMLEFT", 0, -2)
  band.button = UI.Button:Create(band, { variant = "secondary", textKey = "FEATURES_RECOMMENDED", onClick = function()
    if band.none then
      Features():Apply(ns.Data.Recommended)
    else
      for _, f in ipairs(Features():List()) do Features():Set(f.id, false) end
    end
    view:Schedule()
  end })
  band.button:SetPoint("RIGHT", band, "RIGHT", -Theme.space[4], 0)
  view.band = band

  view.sections = {}
  for i, def in ipairs(FeaturesView.SECTIONS) do view.sections[i] = newSection(view, def) end
  Widgets.OnResized(view, function() view:Schedule() end)
  ns.Bus:Listen("CRAFTBUDDY_FEATURES_CHANGED", function() view:Schedule() end, "UI.FeaturesView")
  Widgets.FollowLanguage(view)
  view:Relayout()
  return view
end
