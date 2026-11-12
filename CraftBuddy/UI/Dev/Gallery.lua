-- /craftbuddy debug gallery: every widget in every state, side by side, to compare with
-- docs/ui-mockup.html in game (P6-6). A main-window-sized panel with four sections behind a
-- Segmented: controls, lists (sortable, item drop), cards and states, media (colors, fonts,
-- textures: what /craftbuddy debug textures showed before). The language switch in the header shows every text
-- following the language without a reload; "Reduce motion" turns the animations off.
--
-- Debug only: nothing here is part of the addon's normal UI. Variant and token names ("primary",
-- "bg.window") are code identifiers and drawn as they are; every other text comes from L. Sample
-- place and font names are proper nouns. Hover and pressed samples are frozen in their state
-- (mouse off) so they can be compared at rest.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type, setmetatable = ipairs, pairs, type, setmetatable
local math_max, math_min, math_floor, math_pi = math.max, math.min, math.floor, math.pi
local table_sort, table_concat = table.sort, table.concat

local Gallery = {}
UI.Gallery = Gallery

Gallery.SECTIONS = { "controls", "lists", "cards", "media" }
local SECTION_KEYS = {
  controls = "GALLERY_SECTION_CONTROLS", lists = "GALLERY_SECTION_LISTS",
  cards = "GALLERY_SECTION_CARDS", media = "GALLERY_SECTION_MEDIA",
}
local STATES = { "normal", "hover", "pressed", "disabled" }
local STATE_KEYS = {
  normal = "GALLERY_STATE_NORMAL", hover = "GALLERY_STATE_HOVER",
  pressed = "GALLERY_STATE_PRESSED", disabled = "GALLERY_STATE_DISABLED",
}

local NAME = "CraftBuddyGallery"
local LABEL_WIDTH = 96 -- the identifier column in front of a row of samples
local WHEEL_STEP = 40
local SWATCH, SWATCH_COLUMNS = 20, 4
local TEXTURE_SIZE = 32
local MINIMAP_PIN, MINIMAP_ARROW, ARROW_TURNS = 18, 14, 8 -- as the waypoint pin on the minimap (04 §4.2)
local FONT_FILE_SIZE = 13
-- The font files themselves: every Inter weight, then ARIALN for comparison (V28).
local FONT_FILES = {
  { name = "Inter Regular", weight = "regular" },
  { name = "Inter Medium", weight = "medium" },
  { name = "Inter SemiBold", weight = "semibold" },
  { name = "ARIALN" },
}
local FONT_TOKENS = { "title", "heading", "body", "caption", "overline", "numeric", "wordmark", "button", "label" }
-- Empty state variants (their names are code identifiers): the window's placeholder and the search's "nothing found".
local EMPTY_STATES = {
  { value = "neutral", variant = "neutral", icon = "logo", titleKey = "WINDOW_EMPTY_TITLE", bodyKey = "WINDOW_EMPTY_BODY" },
  { value = "accent", variant = "accent", icon = "search", titleKey = "SEARCH_EMPTY", titleArgs = { query = "CraftBuddy" } },
  { value = "success", variant = "success", icon = "check", titleKey = "WINDOW_EMPTY_TITLE" },
  { value = "warning", variant = "warning", icon = "compass", titleKey = "WINDOW_EMPTY_TITLE" },
}

local window
local pages = {}
local current = "controls"
-- Sample values the controls read and write.
local samples = { provider = "auto", scale = 100, toggles = { false, true, false, true }, empty = "neutral" }

local function clicked()
  Util.Print(L.GALLERY_CLICKED)
end

local function contentWidth()
  return Theme.size.windowWidth - 2 * Theme.size.contentPadding
end

---------------------------------------------------------------------------
-- Page layout: a scrolling page and a top-down stack of rows
---------------------------------------------------------------------------

local function newPage(body)
  local page = CreateFrame("ScrollFrame", nil, body)
  page:SetAllPoints(body)
  page.child = CreateFrame("Frame", nil, page)
  page.child:SetWidth(contentWidth())
  page.child:SetHeight(1)
  page:SetScrollChild(page.child)
  page:EnableMouseWheel(true)
  page:SetScript("OnMouseWheel", function(self, delta)
    local range = self:GetVerticalScrollRange() or 0
    local y = (self:GetVerticalScroll() or 0) - delta * WHEEL_STEP
    self:SetVerticalScroll(math_max(0, math_min(range, y)))
  end)
  return page
end

local Stack = {}
Stack.__index = Stack

local function stack(child)
  return setmetatable({ child = child, y = 0 }, Stack)
end

function Stack:Header(key, count)
  if self.y > 0 then self.y = self.y + Theme.space[3] end
  local header = UI.SectionHeader:Create(self.child, { textKey = key, count = count })
  header:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -self.y)
  header:SetPoint("RIGHT", self.child, "RIGHT", 0, 0)
  self.y = self.y + header:GetHeight() + Theme.space[2]
  return header
end

-- Widgets left to right on one line, after an optional identifier in the label column.
function Stack:Row(widgets, label, height)
  height = height or Theme.size.control
  local cy = -(self.y + height / 2)
  local x = 0
  if label then
    local fs = self.child:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(Theme.font("caption"))
    Widgets.TextColor(fs, "text.muted")
    fs:SetText(label)
    fs:SetPoint("LEFT", self.child, "TOPLEFT", 0, cy)
    x = LABEL_WIDTH
  end
  local prev
  for _, widget in ipairs(widgets) do
    widget:ClearAllPoints()
    if prev then
      widget:SetPoint("LEFT", prev, "RIGHT", Theme.space[2], 0)
    else
      widget:SetPoint("LEFT", self.child, "TOPLEFT", x, cy)
    end
    prev = widget
  end
  self.y = self.y + height + Theme.space[2]
end

-- A frame across the page; its own height unless one is given.
function Stack:Block(frame, height)
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -self.y)
  frame:SetPoint("RIGHT", self.child, "RIGHT", 0, 0)
  if height then frame:SetHeight(height) end
  self.y = self.y + (height or frame:GetHeight()) + Theme.space[2]
end

function Stack:Done(extra)
  self.child:SetHeight(math_max(1, self.y + (extra or 0)))
end

-- A sample held in one state: hover and pressed keep it by taking the mouse away.
local function frozen(widget, state)
  if state == "disabled" then
    widget:SetEnabled(false)
  elseif state ~= "normal" then
    widget:SetState(state)
    widget:EnableMouse(false)
  end
  widget.galleryState = state
  return widget
end

---------------------------------------------------------------------------
-- Sample data
---------------------------------------------------------------------------

local function professionIcon(key)
  local p = ns.Data.ProfessionByKey[key]
  return p and p.iconFallback
end

local function coins(copper)
  return ns.Compat.CoinText(copper) or Util.FormatNumber(copper)
end

local function providerOptions()
  return {
    { value = "auto", textKey = "SETTING_PROVIDER_AUTO" },
    { value = "tomtom", text = "TomTom", disabled = true, tooltip = "SETTING_TOMTOM_MISSING" },
    { value = "blizzard", text = "Blizzard" },
    { value = "off", textKey = "SETTING_PROVIDER_OFF" },
  }
end

-- The waypoint pin's tooltip (04 §6).
local function tooltipSample()
  local Display = ns.Services.Display
  return {
    { "Goldshire", "text.primary" },
    { L.PIN_WAYPOINT, "accent" },
    { L:F("PLACE", { map = "Elwynn Forest", coords = Util.FormatCoords(0.421, 0.670) }), "text.secondary" },
    { L:F("PIN_DISTANCE", { distance = Display.Distance(1240), direction = Display.Direction(0.7) }), "text.primary" },
    { spacer = true },
    { L.PIN_WAYPOINT_HINT, "text.muted" },
  }
end

local function professionItems()
  local function prof(key, extra)
    local item = { text = L:Term("PROF_" .. key), icon = professionIcon(key), onClick = clicked }
    for k, v in pairs(extra or {}) do item[k] = v end
    return item
  end
  return {
    { isHeader = true, textKey = "SECTION_YOUR_PROFESSIONS" },
    prof("MINING", { rightText = "62/75" }),
    prof("BLACKSMITHING", { rightText = "58/75", checked = true }),
    { isSeparator = true },
    { isHeader = true, textKey = "PROF_GROUP_PRIMARY" },
    prof("ALCHEMY"),
    prof("ENCHANTING"),
    prof("ENGINEERING", { disabled = true, tooltip = "LOCK_TALENT" }),
  }
end

-- A highlight card: a place to fish, its distance and the way there.
local function bestStop()
  return {
    icon = professionIcon("FISHING"), title = "Lake Everstill · Redridge Mountains",
    subtitle = L:Term("PROF_FISHING"),
    distance = 2900, bearing = 0.35,
    action = { textKey = "ACTION_DIRECTIONS", icon = "waypoint", onClick = clicked },
  }
end

local PLAIN_CARD = { icon = "waypoint", title = "Goldshire", subtitle = "Elwynn Forest", distance = 220, bearing = 2.0 }

---------------------------------------------------------------------------
-- Sections
---------------------------------------------------------------------------

local builders = {}

function builders.controls(page)
  local child, s = page.child, stack(page.child)
  page.buttons, page.iconButtons, page.toggles = {}, {}, {}

  s:Header("GALLERY_BUTTONS")
  for _, variant in ipairs({ "primary", "secondary", "ghost", "danger" }) do
    local row = {}
    page.buttons[variant] = {}
    for _, state in ipairs(STATES) do
      local b = frozen(UI.Button:Create(child, { variant = variant, textKey = STATE_KEYS[state], onClick = clicked }), state)
      page.buttons[variant][state] = b
      row[#row + 1] = b
    end
    s:Row(row, variant)
  end
  s:Row({
    UI.Button:Create(child, { variant = "primary", icon = "waypoint", textKey = "ACTION_DIRECTIONS", onClick = clicked }),
    UI.Button:Create(child, { textKey = "ACTION_WAYPOINT", width = 160, onClick = clicked }),
  }, "icon")

  s:Header("GALLERY_ICON_BUTTONS")
  for _, kind in ipairs({ "plain", "filled" }) do
    local row = {}
    page.iconButtons[kind] = {}
    for _, state in ipairs(STATES) do
      local b = frozen(UI.IconButton:Create(child, {
        icon = kind == "filled" and "waypoint" or "close", filled = kind == "filled",
        tooltipKey = STATE_KEYS[state], onClick = clicked,
      }), state)
      page.iconButtons[kind][state] = b
      row[#row + 1] = b
    end
    s:Row(row, kind)
  end

  s:Header("GALLERY_TOGGLES")
  local row = {}
  for i = 1, 4 do
    local t = UI.Toggle:Create(child, {
      labelKey = i <= 2 and "GALLERY_STATE_NORMAL" or "GALLERY_STATE_DISABLED", disabled = i > 2,
      get = function() return samples.toggles[i] end,
      set = function(v) samples.toggles[i] = v end,
    })
    page.toggles[i] = t
    row[i] = t
  end
  s:Row(row)

  s:Header("GALLERY_BADGES")
  page.badges = {
    UI.Badge:Create(child, { variant = "neutral", text = "62/75" }),
    UI.Badge:Create(child, { variant = "accent", textKey = "BADGE_NEAREST" }),
    UI.Badge:Create(child, { variant = "success", textKey = "STATUS_ACTIVE" }),
    UI.Badge:Create(child, { variant = "warning", textKey = "LOCK_LEVEL", textArgs = { level = 20 } }),
    UI.Badge:Create(child, { variant = "danger", textKey = "LOCK_TALENT" }),
  }
  s:Row(page.badges, nil, Theme.size.badge)

  s:Header("GALLERY_HEADERS")
  page.headers = {
    UI.SectionHeader:Create(child, { textKey = "FEATURES_SECTION_CRAFTING", count = 5 }),
    UI.SectionHeader:Create(child, { textKey = "SECTION_YOUR_PROFESSIONS", count = 1234, collapsible = true, collapsed = true }),
  }
  for _, header in ipairs(page.headers) do s:Block(header) end

  s:Header("GALLERY_INPUTS")
  -- The segmented control and the dropdown share one value and keep each other in step.
  page.segmented = UI.Segmented:Create(child, {
    options = providerOptions(),
    get = function() return samples.provider end,
    set = function(v)
      samples.provider = v
      if page.dropdown then page.dropdown:Refresh() end
    end,
  })
  s:Row({ page.segmented }, "segmented")
  -- With marks: the skill-up guide's tabs (a colour dot and its count, a tinted glyph; P35).
  page.marked = UI.Segmented:Create(child, {
    options = {
      { value = "all", textKey = "GUIDE_FILTER_ALL" }, { value = "optimal", dot = "skill.optimal", text = "3" },
      { value = "medium", dot = "skill.medium", text = "12" }, { value = "easy", dot = "skill.easy", text = "0" },
      { value = "upgrades", icon = "upgrade", iconColor = "gear.up", text = "2" },
    },
    get = function() return samples.filter or "all" end, set = function(v) samples.filter = v end,
  })
  s:Row({ page.marked }, "segmented ●")
  page.dropdown = UI.Dropdown:Create(child, {
    options = providerOptions(), bounds = window,
    get = function() return samples.provider end,
    set = function(v)
      samples.provider = v
      page.segmented:Refresh()
    end,
  })
  s:Row({ page.dropdown }, "dropdown")
  page.slider = UI.Slider:Create(child, {
    min = 80, max = 130, step = 5, format = UI.Slider.Percent,
    get = function() return samples.scale end, set = function(v) samples.scale = v end,
  })
  s:Row({ page.slider }, "slider")
  -- Tabs (the hubs, Settings) and the header's search field.
  page.tabs = UI.Tabs:Create(child, {
    tabs = { { value = "general", textKey = "SETTINGS_TAB_GENERAL", count = 8 }, { value = "map", textKey = "SETTINGS_TAB_MAP", count = 38 },
      { value = "about", textKey = "SETTINGS_TAB_ABOUT" } },
    get = function() return samples.tab or "general" end, set = function(v) samples.tab = v end,
  })
  s:Row({ page.tabs }, "tabs", Theme.size.tabs)
  page.search = UI.SearchBox:Create(child, { placeholderKey = "SEARCH_PLACEHOLDER" })
  s:Row({ page.search }, "search")
  page.flyout = UI.Flyout:Create()
  page.flyoutButton = UI.Button:Create(child, { textKey = "GALLERY_FLYOUT_OPEN" })
  page.flyoutButton.onClick = function(button)
    page.flyout:SetItems(professionItems())
    page.flyout:Toggle(button, { side = "RIGHT", bounds = window })
  end
  page.tooltipButton = UI.Button:Create(child, { variant = "ghost", textKey = "GALLERY_TOOLTIP_SAMPLE" })
  UI.Tooltip:Attach(page.tooltipButton, tooltipSample)
  page.toastButton = UI.Button:Create(child, { variant = "ghost", textKey = "GALLERY_TOAST_SHOW",
    onClick = function()
      UI.Toast:Show({ key = "gallery", icon = "food", title = L.CONV_FOOD_TITLE, text = L.CONV_FOOD_DESC,
        action = { textKey = "ACTION_DIRECTIONS", onClick = function() Util.Print(L.GALLERY_CLICKED) end } })
    end })
  s:Row({ page.flyoutButton, page.tooltipButton, page.toastButton }, "flyout")
  -- Read-only text to copy, as the copy window shows it (a few rows more than fit: it scrolls).
  page.textArea = UI.TextArea:Create(child, { readOnly = true })
  s:Block(page.textArea, Theme.size.control * 3)
  local lines = { "-- textarea: read-only, selected on focus, scrolls" }
  for i = 1, 8 do lines[#lines + 1] = L:F("GALLERY_ROW_N", { n = Util.FormatNumber(i) }) end
  local sample = table_concat(lines, "\n")
  page.textArea:SetText(sample)
  s:Done()
end

function builders.lists(page)
  local child, s = page.child, stack(page.child)
  -- Switch entries on and off and put them in order, as the Info Bar's elements are.
  s:Header("GALLERY_SORTABLE_LIST")
  page.sortEntries = {
    { id = "coords", icon = "compass", textKey = "INFOBAR_ELEMENT_COORDS", on = true },
    { id = "money", icon = "coin", textKey = "INFOBAR_ELEMENT_MONEY", on = true },
    { id = "bags", icon = "bag", textKey = "INFOBAR_ELEMENT_BAGS", on = false },
    { id = "clock", icon = "clock", textKey = "INFOBAR_ELEMENT_CLOCK", on = true },
  }
  page.sortable = UI.SortableList:Create(child, {
    onToggle = function(id, on)
      for _, e in ipairs(page.sortEntries) do
        if e.id == id then e.on = on end
      end
      page.sortable:SetEntries(page.sortEntries)
    end,
    onMove = function(id, delta)
      local entries = page.sortEntries
      for i, e in ipairs(entries) do
        if e.id == id and entries[i + delta] then
          entries[i], entries[i + delta] = entries[i + delta], entries[i]
          break
        end
      end
      page.sortable:SetEntries(entries)
    end,
  })
  page.sortable:SetEntries(page.sortEntries)
  s:Block(page.sortable)

  -- Drag items from the bags onto the box; ✕ takes them out. 4242 stays an unknown item.
  s:Header("GALLERY_ITEM_LIST")
  local top = s.y
  local function setItems(items)
    page.itemIDs = items
    page.itemList:SetItems(items)
    child:SetHeight(top + page.itemList:GetHeight() + Theme.space[2])
  end
  -- Spells dragged out of the spellbook are taken too (V53); they are kept as { kind, id }.
  local function same(entry, id, kind)
    if type(entry) == "table" then return entry.kind == kind and entry.id == id end
    return kind == "item" and entry == id
  end
  page.itemList = UI.ItemDropList:Create(child, {
    spells = true,
    onDrop = function(id, _, kind)
      for _, entry in ipairs(page.itemIDs) do
        if same(entry, id, kind) then return end
      end
      local items = { unpack(page.itemIDs) }
      items[#items + 1] = kind == "spell" and { kind = "spell", id = id } or id
      setItems(items)
    end,
    onRemove = function(id, kind)
      local items = {}
      for _, entry in ipairs(page.itemIDs) do
        if not same(entry, id, kind) then items[#items + 1] = entry end
      end
      setItems(items)
    end,
  })
  s:Block(page.itemList)
  setItems({ 6948, 2589, 4242 })
end

function builders.cards(page)
  local child, s = page.child, stack(page.child)
  s:Header("GALLERY_CARDS")
  page.card = UI.Card:Create(child, { variant = "highlight", overlineKey = "PIN_WAYPOINT" })
  page.card:Bind(bestStop())
  s:Block(page.card)
  page.plainCard = UI.Card:Create(child)
  page.plainCard:Bind(PLAIN_CARD)
  s:Block(page.plainCard)
  -- A settings card with a header switch (SettingRows): switched off, its rows dim and lock.
  local sample = { on = true, sounds = true }
  page.settingsCard = UI.SettingRows:CreateCard(child, {
    id = "gallery", titleKey = "GALLERY_SETTINGS_CARD",
    switch = { get = function() return sample.on end, set = function(on)
      sample.on = on
      UI.SettingRows:LayoutCard(page.settingsCard)
    end },
    rows = {
      { type = "toggle", labelKey = "SETTING_SOUNDS", descKey = "SETTING_SOUNDS_DESC",
        get = function() return sample.sounds end, set = function(on) sample.sounds = on end },
    },
  })
  UI.SettingRows:LayoutCard(page.settingsCard)
  s:Block(page.settingsCard)
  -- A feature card (P23-2): icon, name and description; folded while off. Inside: the band that says
  -- another addon does the same (notice) and a link to a reminder (link).
  local feature = { on = true }
  page.featureCard = UI.SettingRows:CreateCard(child, {
    id = "feature", titleKey = "CONV_REPAIR_TITLE", descKey = "CONV_REPAIR_DESC", icon = "hammer",
    switch = { get = function() return feature.on end, set = function(on)
      feature.on = on
      UI.SettingRows:LayoutCard(page.featureCard)
    end },
    rows = {
      { type = "notice", labelKey = "CONV_OTHER_ADDON", buttonKey = "ACTION_TURN_OFF_HERE", onClick = clicked,
        desc = function() return L:F("CONV_OTHER_REPAIR", { addons = "Scrap" }) end },
      { type = "link", icon = "bell", linkKey = "REMINDER_LINK_GO", labelKey = "CONV_FOOD_TITLE",
        desc = function() return L:F("REMINDER_LINK", { state = L.TRACK_STATE_ON }) end, onClick = clicked },
    },
  })
  UI.SettingRows:LayoutCard(page.featureCard)
  s:Block(page.featureCard)

  s:Header("GALLERY_EMPTY_STATES")
  local options = {}
  for i, e in ipairs(EMPTY_STATES) do options[i] = { value = e.value, text = e.value } end
  local function emptyOpts(value)
    for _, e in ipairs(EMPTY_STATES) do
      if e.value == value then
        return { variant = e.variant, icon = e.icon, titleKey = e.titleKey, titleArgs = e.titleArgs, bodyKey = e.bodyKey }
      end
    end
  end
  page.emptyChooser = UI.Dropdown:Create(child, {
    options = options, bounds = window,
    get = function() return samples.empty end,
    set = function(value)
      samples.empty = value
      page.empty:Set(emptyOpts(value))
    end,
  })
  s:Row({ page.emptyChooser })
  page.empty = UI.EmptyState:Create(child, emptyOpts(samples.empty))
  page.empty:SetPoint("TOP", child, "TOP", 0, -(s.y + Theme.space[4]))
  s:Done(Theme.space[4] + page.empty:GetHeight() + Theme.space[6] * 2)
end

local function texture(parent, file, size, token)
  local tex = parent:CreateTexture(nil, "ARTWORK")
  tex:SetTexture(Theme.texture(file))
  tex:SetSize(size, size)
  Widgets.Paint(tex, token)
  return tex
end

function builders.media(page)
  local child, s = page.child, stack(page.child)

  s:Header("GALLERY_COLORS")
  local tokens = {}
  for token in pairs(Theme.colors) do tokens[#tokens + 1] = token end
  table_sort(tokens)
  page.swatches = {}
  local cell = math_floor(contentWidth() / SWATCH_COLUMNS)
  for i, token in ipairs(tokens) do
    local col, line = (i - 1) % SWATCH_COLUMNS, math_floor((i - 1) / SWATCH_COLUMNS)
    local y = -(s.y + line * (SWATCH + Theme.space[1]))
    local rim = child:CreateTexture(nil, "BORDER")
    rim:SetColorTexture(1, 1, 1, 1)
    Widgets.Paint(rim, "border.strong")
    rim:SetSize(SWATCH + 2, SWATCH + 2)
    rim:SetPoint("TOPLEFT", child, "TOPLEFT", col * cell, y)
    local swatch = child:CreateTexture(nil, "ARTWORK")
    swatch:SetColorTexture(1, 1, 1, 1)
    Widgets.Paint(swatch, token)
    swatch:SetSize(SWATCH, SWATCH)
    swatch:SetPoint("CENTER", rim, "CENTER", 0, 0)
    local name = child:CreateFontString(nil, "OVERLAY")
    name:SetFontObject(Theme.font("caption"))
    Widgets.TextColor(name, "text.secondary")
    name:SetText(token)
    name:SetPoint("LEFT", rim, "RIGHT", Theme.space[2], 0)
    page.swatches[i] = swatch
  end
  s.y = s.y + math_floor((#tokens + SWATCH_COLUMNS - 1) / SWATCH_COLUMNS) * (SWATCH + Theme.space[1])

  s:Header("GALLERY_FONTS")
  page.fonts = {}
  for _, token in ipairs(FONT_TOKENS) do
    local sample = child:CreateFontString(nil, "OVERLAY")
    sample:SetFontObject(Theme.font(token))
    ns.UI.Text.Set(sample, "GALLERY_FONT_SAMPLE")
    page.fonts[#page.fonts + 1] = sample
    s:Row({ sample }, token, Theme.space[6] - Theme.space[1])
  end
  -- The files themselves (V28): a weight that fails to load is named in chat.
  local failed = {}
  for _, file in ipairs(FONT_FILES) do
    local fs = child:CreateFontString(nil, "OVERLAY")
    local path = file.weight and Theme.FONT_FILES[file.weight] or Theme.FONT_FILE
    if fs:SetFont(path, FONT_FILE_SIZE, "") == false then
      failed[#failed + 1] = file.name
      fs:SetFont(Theme.FONT_FILE, FONT_FILE_SIZE, "")
    end
    Widgets.TextColor(fs, "text.primary")
    fs:SetText(L:F("DEBUG_FONT_SAMPLE", { font = file.name }))
    page.fonts[#page.fonts + 1] = fs
    s:Row({ fs }, nil, Theme.space[6] - Theme.space[1])
  end
  for _, name in ipairs(failed) do Util.Print(L:F("DEBUG_FONT_FAILED", { font = name })) end

  s:Header("GALLERY_TEXTURES")
  page.textures = {}
  for _, name in ipairs(Theme.TEXTURES) do
    page.textures[#page.textures + 1] = texture(child, name, TEXTURE_SIZE, name == "logo" and "accent" or "text.primary")
  end
  s:Row(page.textures, nil, TEXTURE_SIZE)
  -- Minimap sizes: the waypoint pin, the edge arrow turned all the way round, a 9-slice panel.
  local row = {}
  local disc = texture(child, "pin", MINIMAP_PIN, "bg.raised")
  local ring = texture(child, "pin-ring", MINIMAP_PIN, "accent")
  ring:SetPoint("CENTER", disc, "CENTER", 0, 0)
  local mark = texture(child, "waypoint", MINIMAP_PIN - 6, "accent")
  mark:SetPoint("CENTER", disc, "CENTER", 0, 0)
  row[#row + 1] = disc
  for i = 0, ARROW_TURNS - 1 do
    local arrow = texture(child, "edge-arrow", MINIMAP_ARROW, "accent")
    arrow:SetRotation(i * 2 * math_pi / ARROW_TURNS)
    row[#row + 1] = arrow
  end
  local panel = UI.Panel:Create(child, { variant = "raised" })
  panel:SetSize(LABEL_WIDTH + Theme.space[6], TEXTURE_SIZE)
  row[#row + 1] = panel
  s:Row(row, nil, TEXTURE_SIZE)
  -- The skinnable corpse mark (UI.NameplateBeacons) as it hangs under a nameplate: ready, and too low (P31).
  local G = UI.NameplateBeacons.GLOW
  page.beacons = {}
  for _, look in ipairs({ { "skin.ready", "skin.glow", G.rest }, { "skin.low", "skin.low", G.calm } }) do
    local glow = texture(child, "glow", Theme.size.beaconGlow, look[2])
    glow:SetBlendMode("ADD")
    glow:SetAlpha(look[3])
    local hide = texture(child, "pelt", Theme.size.beaconGlyph, look[1])
    hide:SetDrawLayer("OVERLAY")
    hide:SetPoint("CENTER", glow, "CENTER", 0, 0)
    page.beacons[#page.beacons + 1] = glow
  end
  s:Row(page.beacons, nil, Theme.size.beaconGlow)
  s:Done()
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local function buildPage(section)
  local page = newPage(window.body)
  page.section = section
  builders[section](page)
  return page
end

local function buildWindow()
  window = UI.Panel:Create(UIParent, { variant = "window", name = NAME })
  window:SetSize(Theme.size.windowWidth, Theme.size.windowHeight)
  window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  window:SetFrameStrata("HIGH") -- flyouts open above it (DIALOG)
  window:SetToplevel(true)
  window:SetMovable(true)
  window:SetClampedToScreen(true)
  window:EnableMouse(true)

  local pad = Theme.size.contentPadding
  local header = CreateFrame("Frame", nil, window)
  header:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)
  header:SetPoint("TOPRIGHT", window, "TOPRIGHT", 0, 0)
  header:SetHeight(Theme.size.header)
  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function() window:StartMoving() end)
  header:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
  window.header = header

  local logo = texture(header, "logo", Theme.icon.category, "accent")
  logo:SetPoint("LEFT", header, "LEFT", pad, 0)
  local wordmark = header:CreateFontString(nil, "OVERLAY")
  wordmark:SetFontObject(Theme.font("wordmark"))
  Widgets.TextColor(wordmark, "text.primary")
  wordmark:SetText("CraftBuddy")
  wordmark:SetPoint("LEFT", logo, "RIGHT", Theme.space[2], 0)
  window.title = header:CreateFontString(nil, "OVERLAY")
  window.title:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(window.title, "text.secondary")
  ns.UI.Text.Set(window.title, "GALLERY_TITLE")
  window.title:SetPoint("LEFT", wordmark, "RIGHT", Theme.space[2], 0)

  window.close = UI.IconButton:Create(header, { icon = "close", tooltipKey = "ACTION_CLOSE", onClick = function() window:Hide() end })
  window.close:SetPoint("RIGHT", header, "RIGHT", -Theme.space[2], 0)
  local languages = {}
  for i, lang in ipairs(ns.Locale:GetLanguages()) do
    languages[i] = { value = lang, text = ns.Locale:GetLanguageName(lang) } -- each in its own language
  end
  window.language = UI.Segmented:Create(header, {
    options = languages,
    get = function() return ns.Locale:Get() end,
    set = function(lang) ns.Locale:Set(lang) end,
  })
  window.language:SetPoint("RIGHT", window.close, "LEFT", -Theme.space[2], 0)
  local line = Widgets.Line(header, "ARTWORK", "border.subtle")
  line:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
  line:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)

  local options = {}
  for i, section in ipairs(Gallery.SECTIONS) do options[i] = { value = section, textKey = SECTION_KEYS[section] } end
  window.tabs = UI.Segmented:Create(window, {
    options = options,
    get = function() return current end,
    set = function(section) Gallery:Select(section) end,
  })
  window.tabs:SetPoint("TOPLEFT", window, "TOPLEFT", pad, -(Theme.size.header + Theme.space[3]))
  window.motion = UI.Toggle:Create(window, {
    labelKey = "SETTING_REDUCE_MOTION",
    get = function() return ns.DB:IsReady() and ns.DB:Get("settings.reduceMotion") == true end,
    set = function(v) if ns.DB:IsReady() then ns.DB:Set("settings.reduceMotion", v) end end,
  })
  window.motion:SetPoint("RIGHT", window, "TOPRIGHT", -pad, -(Theme.size.header + Theme.space[3] + Theme.size.control / 2))

  window.body = CreateFrame("Frame", nil, window)
  window.body:SetPoint("TOPLEFT", window, "TOPLEFT", pad, -(Theme.size.header + 2 * Theme.space[3] + Theme.size.control))
  window.body:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -pad, pad)

  if type(UISpecialFrames) == "table" then UISpecialFrames[#UISpecialFrames + 1] = NAME end -- ESC closes it
  window:Hide()
end

-- Shows a section (built the first time it is shown).
function Gallery:Select(section)
  if not SECTION_KEYS[section] then section = "controls" end
  current = section
  for name, page in pairs(pages) do page:SetShown(name == section) end
  if not pages[section] then pages[section] = buildPage(section) end
  pages[section]:Show()
  window.tabs:Refresh()
end

-- Opens the gallery on a section, or closes it when it is already open there (or no section is
-- named). Returns true when it is now shown.
function Gallery:Toggle(section)
  if window and window:IsShown() and (section == nil or section == current) then
    window:Hide()
    return false
  end
  if not window then buildWindow() end
  window:Show()
  window:Raise()
  self:Select(section or current)
  return true
end

function Gallery:IsShown()
  return window ~= nil and window:IsShown() == true
end

function Gallery:GetWindow()
  return window
end

-- A built section's page with its samples (tests, debugging); nil before it was shown.
function Gallery:GetPage(section)
  return pages[section]
end

-- Texts drawn from data (game terms, sample rows, cards) are rebuilt in the new language; keyed
-- texts follow by themselves.
ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", function()
  local cards = pages.cards
  if cards then
    cards.card:Bind(bestStop())
    cards.plainCard:Bind(PLAIN_CARD)
    UI.SettingRows:LayoutCard(cards.settingsCard)
  end
end, "UI.Gallery")

local function parseSection(arg)
  arg = arg and arg:lower() or ""
  if SECTION_KEYS[arg] then return arg end
end

ns.Slash:RegisterDebug("gallery", function(arg)
  if Gallery:Toggle(parseSection(arg)) then Util.Print(L.DEBUG_GALLERY_SHOWN) end
end)

-- The media section took over the texture and font preview (P4-3, P6-1; 09 §0 9g).
ns.Slash:RegisterDebug("textures", function()
  if Gallery:Toggle("media") then Util.Print(L.DEBUG_TEXTURES_SHOWN) end
end)
