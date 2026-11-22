-- Card pages (docs/13-FEATURE-CONVENIENCES.md §Sayfa, 15, 16, 17 §Sayfa, 25 §4): a module page made of
-- setting cards (UI/Shell/SettingRows.lua) under a title and a subtitle. Conveniences, Quests, Info
-- Bar, Skills and the others are built this way.
--
--   ┌ Conveniences                                   ┐  the header stays put (P23-3)
--   │ CraftBuddy handles it at vendors, when you loot …  │
--   │ [Vendor|Loot|Social|General]                   │  section chips (two or more sections)
--   ├────────────────────────────────────────────────┤
--   │ VENDOR ─────────────────────────────────────   │  the cards scroll under it, a thin
--   │ ┌ card ┐ ┌ card ┐ …                          ▌ │  thumb on the right when they overflow
--
--   local page = ns.UI.CardPage:Create(parent, {
--     titleKey = "MODULE_QUESTS_TITLE", subtitleKey = "QUESTS_SUBTITLE",
--     groups = Page.Groups(),               -- card groups (SettingRows), in page order
--   })
--   page:Relayout()                         -- reads every value again and stacks the shown cards
--   page:Schedule()                         -- one Relayout next frame, however many changes come first
--   page:GetCard(id)
--   page:Listen(owner, { "PLAYER_GUILD_UPDATE" })  -- while shown: settings, safe mode and these game
--   page:Unlisten(owner)                            -- events lay the page out again
--   page:ScrollToSection(key)   page:Reveal(cardId, labelKey)   -- the search goes to a row (P23-17)
--   page:SetGroups(groups)      -- other cards
--
-- Groups with section = "KEY" get a section heading over their first card; with two or more sections
-- the header shows a chip per section that scrolls to it (and follows the scrolling).
-- opts.tabs (QoL, user request 2026-11-22: "too many settings in one list"): the sections are tabs instead, and only
-- the chosen tab's cards show (no section headings: the tab names them); a group with everyTab = true (General)
-- shows under every tab. page:SelectTab(key), page:GetTab(); Reveal and ScrollToSection go to the card's tab. Inside a tabbed page
-- (parent.craftbuddyEmbedded: Settings, a profession page) the title is not drawn: the tabs name the page.
local ADDON_NAME, ns = ...

local UI = ns.UI
local ipairs, pairs, math_max, math_min = ipairs, pairs, math.max, math.min

local CardPage = {}
UI.CardPage = CardPage

local WHEEL_STEP = 40
CardPage.FLASH = 1.2 -- seconds a revealed row stays lit

local Methods = {}

-- Where each section starts (from the scroll child's top), in page order.
local function placeSection(self, key, y)
  local Theme, Widgets = UI.Theme, UI.Widgets
  local header = self.sectionHeaders[key]
  if not header then
    header = UI.SectionHeader:Create(self.child, { textKey = key })
    self.sectionHeaders[key] = header
  end
  header:ClearAllPoints()
  header:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -y)
  header:SetPoint("RIGHT", self.child, "RIGHT", 0, 0)
  header:Show()
  self.sectionTops[#self.sectionTops + 1] = { key = key, top = y }
  return y + Theme.size.listHeader + Theme.space[1]
end

-- The sections in page order (the tabs of a tabbed page).
local function sectionKeys(self)
  local keys, seen = {}, {}
  for _, card in ipairs(self.cards) do
    local key = card.group.section
    if key and not card.group.everyTab and not seen[key] then
      seen[key] = true
      keys[#keys + 1] = key
    end
  end
  return keys
end

-- Whether a card shows under the chosen tab (always on a page without tabs).
local function inTab(self, card)
  if not self.tabbed or card.group.everyTab then return true end
  return card.group.section == self:GetTab()
end

function Methods:GetTab()
  if not self.tabbed then return nil end
  local keys = sectionKeys(self)
  for _, key in ipairs(keys) do
    if key == self.tab then return key end
  end
  return keys[1]
end

function Methods:SelectTab(key)
  if not self.tabbed then return false end
  for _, k in ipairs(sectionKeys(self)) do
    if k == key then
      self.tab = key
      self.scroll:SetVerticalScroll(0)
      self:Relayout()
      return true
    end
  end
  return false
end

function Methods:Relayout()
  local Theme = UI.Theme
  local child = self.child
  self.sectionTops = {}
  for _, header in pairs(self.sectionHeaders) do header:Hide() end
  local y, section = 0, nil
  for _, card in ipairs(self.cards) do
    if not inTab(self, card) then
      card:Hide()
    elseif UI.SettingRows:LayoutCard(card) then
      local key = card.group.section
      if self.tabbed then
        key = nil -- the tab names the cards
      elseif key and key ~= section then
        if y > 0 then y = y + Theme.space[1] end
        y = placeSection(self, key, y)
      end
      section = key or section
      card:ClearAllPoints()
      card:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
      card:SetPoint("RIGHT", child, "RIGHT", 0, 0)
      y = y + card:GetHeight() + Theme.space[3]
    end
  end
  child:SetHeight(math_max(1, y))
  self:LayoutHeader()
  self:UpdateScroll()
  self.pending = false
end

-- Title, subtitle and (two or more sections) the chips; the scroll area starts under them.
function Methods:LayoutHeader()
  local Theme, Widgets = UI.Theme, UI.Widgets
  local y = 0
  if self.title:IsShown() then y = Widgets.TextHeight(self.title) + Theme.space[1] end
  self.subtitle:ClearAllPoints()
  self.subtitle:SetPoint("TOPLEFT", self.header, "TOPLEFT", 0, -y)
  self.subtitle:SetPoint("RIGHT", self.header, "RIGHT", 0, 0)
  if (self.subtitle:GetText() or "") ~= "" then y = y + Widgets.TextHeight(self.subtitle) end
  if self.tabbed then
    local keys = sectionKeys(self)
    local signature = table.concat(keys, ",")
    if self.tabsSignature ~= signature then
      local tabs = {}
      for i, key in ipairs(keys) do tabs[i] = { value = key, textKey = key } end
      if not self.tabsRow then
        self.tabsRow = UI.Tabs:Create(self.header, { line = true, tabs = tabs,
          get = function() return self:GetTab() end, set = function(key) self:SelectTab(key) end })
      else
        self.tabsRow:SetTabs(tabs)
      end
      self.tabsSignature = signature
    end
    self.tabsRow:ClearAllPoints()
    self.tabsRow:SetPoint("TOPLEFT", self.header, "TOPLEFT", 0, -(y + Theme.space[3]))
    self.tabsRow:SetPoint("RIGHT", self.header, "RIGHT", 0, 0)
    self.tabsRow:Show()
    self.tabsRow:Refresh()
    y = y + Theme.space[3] + Theme.size.tabs
    self.header:SetHeight(y)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(y + Theme.space[3]))
    self.scroll:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
    return
  end
  local keys = {}
  for _, s in ipairs(self.sectionTops) do keys[#keys + 1] = s.key end
  local signature = table.concat(keys, ",")
  if #keys >= 2 then
    if self.chipsSignature ~= signature then
      if self.chips then self.chips:Hide() end
      local options = {}
      for i, key in ipairs(keys) do options[i] = { value = key, textKey = key } end
      self.chips = UI.Segmented:Create(self.header, { options = options,
        get = function() return self.currentSection end,
        set = function(key) self:ScrollToSection(key) end })
      self.chipsSignature = signature
    end
    self.chips:ClearAllPoints()
    self.chips:SetPoint("TOPLEFT", self.header, "TOPLEFT", 0, -(y + Theme.space[3]))
    self.chips:Show()
    self.chips:Relayout()
    y = y + Theme.space[3] + self.chips:GetHeight()
  elseif self.chips then
    self.chips:Hide()
  end
  self.header:SetHeight(y)
  self.scroll:ClearAllPoints()
  self.scroll:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(y > 0 and y + Theme.space[4] or 0))
  self.scroll:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
end

-- The section showing at the top, the chips, the shade under the header and the thumb.
function Methods:UpdateScroll()
  local scroll = self.scroll
  local offset = scroll:GetVerticalScroll() or 0
  -- a chip that was clicked stays chosen (the last sections may not reach the top) until the wheel turns
  local current = self.pinnedSection or (self.sectionTops[1] and self.sectionTops[1].key)
  if not self.pinnedSection then
    for _, s in ipairs(self.sectionTops) do
      if s.top <= offset + 1 then current = s.key end
    end
  end
  if self.currentSection ~= current then
    self.currentSection = current
    if self.chips and self.chips:IsShown() then self.chips:Refresh() end
  end
  self.shade:SetShown(offset > 0)
  self.indicator:Update(offset, scroll:GetVerticalScrollRange() or 0, scroll:GetHeight() or 0)
end

function Methods:ScrollTo(y)
  local range = self.scroll:GetVerticalScrollRange() or 0
  self.scroll:SetVerticalScroll(math_max(0, math_min(range, y)))
  self:UpdateScroll()
end

function Methods:ScrollToSection(key)
  if self.tabbed then return self:SelectTab(key) end
  for _, s in ipairs(self.sectionTops or {}) do
    if s.key == key then
      self.pinnedSection = key
      self:ScrollTo(s.top)
      if self.chips then self.chips:Refresh() end
      return true
    end
  end
  return false
end

-- Several changes in one frame (a drop writes a list and its message) make one relayout.
function Methods:Schedule()
  if self.pending then return end
  self.pending = true
  C_Timer.After(0, function()
    if self.pending then self:Relayout() end
  end)
end

function Methods:GetCard(id)
  for _, card in ipairs(self.cards) do
    if card.group.id == id then return card end
  end
end

-- The row of a card with this label key (nil labelKey: the card itself).
function Methods:FindRow(cardId, labelKey)
  local card = self:GetCard(cardId)
  if not card or not labelKey then return card end
  for _, row in ipairs(card.rows) do
    if row.def.labelKey == labelKey then return row end
  end
  return card
end

-- Scrolls a card (or one of its rows) into view and lights it up for a moment (the search, P23-17).
function Methods:Reveal(cardId, labelKey)
  local card = self:GetCard(cardId)
  if not card then return false end
  if self.tabbed and not card.group.everyTab and card.group.section then self.tab = card.group.section end
  self:Relayout()
  local _, _, _, _, y = card:GetPoint(1)
  self:ScrollTo(-(y or 0) - UI.Theme.space[2])
  local target = self:FindRow(cardId, labelKey)
  if not (target and target:IsShown()) then target = card end
  UI.Widgets.Flash(target, CardPage.FLASH)
  return true
end

function Methods:Listen(owner, events)
  local schedule = function() self:Schedule() end
  for _, msg in ipairs({ "CRAFTBUDDY_SETTINGS_CHANGED", "CRAFTBUDDY_SAFE_MODE_CHANGED" }) do
    ns.Bus:Listen(msg, schedule, owner)
  end
  for _, event in ipairs(events or {}) do ns.Events:On(event, schedule, owner) end
  self:Relayout()
end

function Methods:Unlisten(owner)
  ns.Bus:UnlistenAll(owner)
  ns.Events:OffAll(owner)
end

-- Replaces the cards with new ones for these groups (a list that changes while the page is up).
function Methods:SetGroups(groups)
  for _, card in ipairs(self.cards) do card:Hide() end
  self.cards = {}
  for _, group in ipairs(groups) do
    self.cards[#self.cards + 1] = UI.SettingRows:CreateCard(self.child, group)
  end
  self:Relayout()
end

function CardPage:Create(parent, opts)
  local Theme, Widgets = UI.Theme, UI.Widgets
  local page = CreateFrame("Frame", nil, parent)
  Widgets.Mix(page, Methods)
  page.embedded = parent and parent.craftbuddyEmbedded == true or nil
  page.tabbed = opts.tabs == true or nil

  page.header = CreateFrame("Frame", nil, page)
  page.header:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
  page.header:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
  page.title = page.header:CreateFontString(nil, "OVERLAY")
  page.title:SetFontObject(Theme.font("title"))
  Widgets.TextColor(page.title, "text.primary")
  if opts.titleKey then UI.Text.Set(page.title, opts.titleKey) else page.title:SetText("") end
  page.title:SetPoint("TOPLEFT", page.header, "TOPLEFT", 0, 0)
  page.title:SetShown(not page.embedded)
  page.subtitle = page.header:CreateFontString(nil, "OVERLAY")
  page.subtitle:SetFontObject(Theme.font("body"))
  page.subtitle:SetJustifyH("LEFT")
  Widgets.TextColor(page.subtitle, "text.secondary")
  if opts.subtitleKey then UI.Text.Set(page.subtitle, opts.subtitleKey) else page.subtitle:SetText("") end

  local scroll = CreateFrame("ScrollFrame", nil, page)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetWidth(math_max(1, scroll:GetWidth() or 0))
  child:SetHeight(1)
  scroll:SetScrollChild(child)
  page.scroll, page.child = scroll, child
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(_, delta)
    page.pinnedSection = nil
    page:ScrollTo((scroll:GetVerticalScroll() or 0) - delta * WHEEL_STEP)
  end)
  scroll:SetScript("OnVerticalScroll", function() page:UpdateScroll() end)
  scroll:SetScript("OnSizeChanged", function(_, width)
    -- wrapped descriptions are as tall as the width lets them be: lay out again for a new width
    if width and width ~= page.lastWidth then
      page.lastWidth = width
      child:SetWidth(width)
      page:Schedule()
    end
  end)
  page.shade = Widgets.Line(page, "OVERLAY", "border.subtle")
  page.shade:SetPoint("BOTTOMLEFT", scroll, "TOPLEFT", 0, 0)
  page.shade:SetPoint("BOTTOMRIGHT", scroll, "TOPRIGHT", 0, 0)
  page.shade:Hide()
  page.indicator = Widgets.ScrollIndicator(scroll)

  page.sectionHeaders, page.sectionTops = {}, {}
  page.cards = {}
  for _, group in ipairs(opts.groups) do
    page.cards[#page.cards + 1] = UI.SettingRows:CreateCard(child, group)
  end
  page:Relayout()
  Widgets.FollowLanguage(page)
  return page
end
