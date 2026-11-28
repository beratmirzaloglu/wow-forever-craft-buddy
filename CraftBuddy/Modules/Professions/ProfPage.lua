-- Profession pages (docs/26 §4.2–4.3, ui-mockup-v4.html §2 and §4, C1-4): one page per profession, "Prof:<KEY>",
-- listed in the sidebar for the professions the character has.
--
--   [icon]  Tailoring  [JOURNEYMAN]                         142 / 150
--           ████████████████░░░░│░░░░░░░░│░░░░░░░░          the skill out of 300, a tick at every rank's cap
--           75          150          225          300
--   ┌ ⚠ At your cap: learn the next rank from a trainer. ┐   while the skill sits at its rank's cap (C5-2)
--   Path   List   Profit                        [⚙ Settings]  the same few tabs on every page (4.0, ADR-095)
--   ─────────────────────────────────────────────────
--   [Steps|Recipes to learn]                                a switch when a tab holds more than one part
--   (the part: its cards, or its own view)
--
-- Other files register parts (ProfPage.TABS / CRAFT_TABS / EXTRA / AddTab, the tabs of 3.x); ProfPage.LAYOUT puts
-- them in tabs. A part is either cards from the Professions page (Page.Groups(), by id) or a view registered with
-- ProfPage:RegisterView(id, { create = fn(parent, key) -> frame, onShow = fn(frame, key), onHide = fn(frame) }).
-- The setting cards sit behind "⚙ Settings" at the end of the tab row, in a panel over the page (ProfPage.SETTINGS). Nothing listens while no profession
-- page is shown.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type, tostring, tonumber = ipairs, pairs, type, tostring, tonumber
local math_max, math_min = math.max, math.min

local Professions = ns.Modules.Professions
local ProfPage = {}
Professions.ProfPage = ProfPage

ProfPage.PREFIX = UI.Sidebar.PROF_PREFIX
ProfPage.CAPS = { 75, 150, 225, 300 } -- Apprentice, Journeyman, Expert, Artisan
ProfPage.RANKS = { [75] = "RANK_APPRENTICE", [150] = "RANK_JOURNEYMAN", [225] = "RANK_EXPERT", [300] = "RANK_ARTISAN" }
ProfPage.MAX = 300

-- Tabs by profession: cards = the Professions page's card ids; view = a registered view.
local SESSION = { id = "session", labelKey = "PROFPAGE_TAB_SESSION", cards = { "session", "history" } }
ProfPage.TABS = {
  FISHING = {
    { id = "fishing", labelKey = "PROFPAGE_TAB_FISHING", cards = { "oneKey", "sound", "fishAlerts", "lure", "outfit" } },
    { id = "where", labelKey = "PROFPAGE_TAB_WHERE", cards = { "where" } },
    SESSION,
  },
  MINING = { SESSION, { id = "tracking", labelKey = "PROFPAGE_TAB_TRACKING", cards = { "tracking" } } },
  HERBALISM = { SESSION, { id = "tracking", labelKey = "PROFPAGE_TAB_TRACKING", cards = { "tracking" } } },
  SKINNING = { SESSION, { id = "corpses", labelKey = "PROFPAGE_TAB_CORPSES", cards = { "skinning" } } },
}
ProfPage.CRAFT_TABS = {
  { id = "guide", labelKey = "PROFPAGE_TAB_GUIDE", cards = { "guide" } },
}

local views = {} -- id -> { create, onShow, onHide }
local pages = {} -- key -> built page
local shownKey -- the profession page on screen, nil when none
local OWNER = "Professions.ProfPage"

---------------------------------------------------------------------------
-- Pure
---------------------------------------------------------------------------

function ProfPage.PageId(key) return ProfPage.PREFIX .. key end

function ProfPage.KeyOf(pageId)
  if type(pageId) ~= "string" then return nil end
  return pageId:match("^" .. ProfPage.PREFIX:gsub("%p", "%%%0") .. "(.+)$")
end

-- A crafting profession's own tabs after the crafting ones (Cooking: Camping; Enchanting: Settings, Disenchant), so a
-- crafting tab added later reaches them too.
ProfPage.EXTRA = {}

-- The parts a profession has (the tabs other files register above), in their order.
function ProfPage.PartsFor(key)
  if ProfPage.TABS[key] then return ProfPage.TABS[key] end
  local extra = ProfPage.EXTRA[key]
  if not extra then return ProfPage.CRAFT_TABS end
  local out = {}
  for i, t in ipairs(ProfPage.CRAFT_TABS) do out[i] = t end
  for _, t in ipairs(extra) do out[#out + 1] = t end
  return out
end

-- 4.0 (ADR-095, the friend's "too confusing"): every profession page has the same few tabs, in the same order:
-- the way up first, then the work, then what it earns. A tab holds one or more parts; with more than one a small
-- switch over them picks which (Fishing went from eight tabs to three). The setting cards are no tab at all: they
-- live behind the ⚙ at the page's top right (ProfPage.SETTINGS). labels: a part's name inside its tab.
ProfPage.LAYOUT = {
  craft = {
    { id = "path", labelKey = "PROFPAGE_TAB_PATH", parts = { "guide", "missing", "fishcook", "camping" },
      labels = { guide = "PROFPAGE_PART_STEPS", missing = "PROFPAGE_PART_RECIPES" } },
    { id = "list", labelKey = "PROFPAGE_TAB_LIST", parts = { "queue", "shopping" },
      labels = { queue = "PROFPAGE_PART_MINE", shopping = "PROFPAGE_PART_ALL" } },
    { id = "profit", labelKey = "PROFPAGE_TAB_PROFIT", parts = { "profit" } },
    { id = "upgrades", labelKey = "PROFPAGE_TAB_UPGRADES", parts = { "upgrades" } },
    { id = "disenchant", labelKey = "PROFPAGE_TAB_DISENCHANT", parts = { "disenchant" } },
  },
  FISHING = {
    { id = "path", labelKey = "PROFPAGE_TAB_PATH", parts = { "fishlevel", "fishcook", "missing", "items" },
      labels = { fishlevel = "PROFPAGE_PART_WHERE_LEVEL" } },
    { id = "fish", labelKey = "PROFPAGE_TAB_FISH", parts = { "where" } },
    { id = "sessions", labelKey = "PROFPAGE_TAB_SESSION", parts = { "session", "analysis" },
      labels = { session = "PROFPAGE_PART_HISTORY" } },
  },
  gather = {
    { id = "path", labelKey = "PROFPAGE_TAB_PATH", parts = { "gather", "lockpicking", "items" },
      labels = { gather = "PROFPAGE_PART_WHERE_LEVEL" } },
    { id = "sessions", labelKey = "PROFPAGE_TAB_SESSION", parts = { "session", "analysis" },
      labels = { session = "PROFPAGE_PART_HISTORY" } },
  },
}
ProfPage.GATHER = { MINING = true, HERBALISM = true, SKINNING = true, LOCKPICKING = true }

-- The setting cards behind ⚙, by profession (craft: every crafting profession). These parts are left out of the tabs.
ProfPage.SETTINGS = {
  craft = { "guide" },
  ENCHANTING = { "guide", "enchantKey", "altDisenchant", "deWindow" },
  FISHING = { "oneKey", "sound", "lure", "fishAlerts", "outfit" },
  MINING = { "tracking" }, -- the glows went to Conveniences (2026-11-24)
  HERBALISM = { "tracking" },
  SKINNING = { "skinning" },
}
-- The registered parts that were setting cards (they move behind ⚙).
ProfPage.SETTING_PARTS = { fishing = true, tracking = true, corpses = true, settings = true }

local function layoutKind(key)
  if ProfPage.LAYOUT[key] then return key end
  if ProfPage.GATHER[key] then return "gather" end
  return "craft"
end

-- The setting card ids behind ⚙ for a profession ({} when none).
function ProfPage.SettingsFor(key)
  return ProfPage.SETTINGS[key] or (layoutKind(key) == "craft" and ProfPage.SETTINGS.craft) or {}
end

-- The tabs of a profession's page: { { id, labelKey, parts = { part, … } }, … }, each part a registered part
-- ({ id, labelKey, view | cards }) with labelKey as its tab names it. A tab whose parts are all missing is left out; a
-- registered part no tab names gets its own tab at the end, so nothing registered goes missing.
function ProfPage.TabsFor(key)
  local registered, byId = ProfPage.PartsFor(key), {}
  for _, p in ipairs(registered) do byId[p.id] = p end
  local used, out = {}, {}
  for _, tab in ipairs(ProfPage.LAYOUT[layoutKind(key)]) do
    local parts = {}
    for _, id in ipairs(tab.parts) do
      local p = byId[id]
      if p and not used[id] then
        used[id] = true
        local label = tab.labels and tab.labels[id] or p.labelKey
        parts[#parts + 1] = { id = p.id, labelKey = label, view = p.view, cards = p.cards }
      end
    end
    if #parts > 0 then out[#out + 1] = { id = tab.id, labelKey = tab.labelKey, parts = parts } end
  end
  for _, p in ipairs(registered) do
    if not used[p.id] and not ProfPage.SETTING_PARTS[p.id] then
      out[#out + 1] = { id = p.id, labelKey = p.labelKey, parts = { p } }
    end
  end
  return out
end

-- The tab that holds a part (or is that id), and the part: tab, part (nil, nil when neither).
function ProfPage.Find(key, id)
  for _, tab in ipairs(ProfPage.TabsFor(key)) do
    if tab.id == id then return tab, nil end
    for _, p in ipairs(tab.parts) do
      if p.id == id then return tab, p end
    end
  end
end

-- The rank name key for a cap (75 -> RANK_APPRENTICE), nil for an unknown cap.
function ProfPage.RankKey(max)
  return ProfPage.RANKS[tonumber(max) or 0]
end

-- Whether a skill sits at its rank's cap and a higher rank exists.
function ProfPage.AtCap(rank, max)
  rank, max = tonumber(rank), tonumber(max)
  return rank ~= nil and max ~= nil and rank >= max and max < ProfPage.MAX
end

-- The share (0–1) of the bar a skill fills.
function ProfPage.Share(rank)
  return math_max(0, math_min(1, (tonumber(rank) or 0) / ProfPage.MAX))
end

---------------------------------------------------------------------------
-- Views other files register
---------------------------------------------------------------------------

function ProfPage:RegisterView(id, def)
  views[id] = def
end

-- Adds a tab to every profession of a kind ("craft" for the crafting ones, or a key), after the given tab id.
function ProfPage:AddTab(kind, tab, after)
  local function add(list)
    local at = #list + 1
    for i, t in ipairs(list) do
      if t.id == tab.id then return end
      if after and t.id == after then at = i + 1 end
    end
    table.insert(list, at, tab)
  end
  if kind == "craft" then add(ProfPage.CRAFT_TABS) else
    ProfPage.TABS[kind] = ProfPage.TABS[kind] or {}
    add(ProfPage.TABS[kind])
  end
end

---------------------------------------------------------------------------
-- Building a page
---------------------------------------------------------------------------

local function fontString(parent, font, color)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(font))
  fs:SetJustifyH("LEFT")
  Widgets.TextColor(fs, color)
  return fs
end

local function groupsFor(cards)
  local want = {}
  for _, id in ipairs(cards) do want[id] = true end
  local out = {}
  for _, g in ipairs(Professions.Page.Groups()) do
    if want[g.id] then out[#out + 1] = g end
  end
  return out
end

-- A part's frame in a holder: its registered view, else its setting cards.
local function buildPart(page, part, holder)
  local frame
  if part.view and views[part.view] then
    local ok, made = Util.SafeCall(views[part.view].create, holder, page.key)
    frame = ok and made or nil
  else
    frame = UI.CardPage:Create(holder, { groups = groupsFor(part.cards or {}) })
  end
  if not frame then return nil end
  frame:SetParent(holder)
  frame:ClearAllPoints()
  frame:SetAllPoints(holder)
  frame:Hide()
  return frame
end

-- A card page starts or stops following what its cards show.
local function cardsShown(page, frame, shown, owner)
  if not frame.Listen then return end
  if shown then
    frame:Listen(owner, { "UPDATE_BINDINGS", "SPELLS_CHANGED", "ADDON_LOADED", "SKILL_LINES_CHANGED" })
    ns.Bus:Listen(Professions.Sessions.MESSAGE, function() frame:Schedule() end, owner)
    ns.Bus:Listen("CRAFTBUDDY_ZONE_CHANGED", function() frame:Schedule() end, owner)
    ns.Bus:Listen(ns.Services.Upgrades.MESSAGE, function() frame:Schedule() end, owner)
    frame:Relayout()
  else
    frame:Unlisten(owner)
    ns.Bus:UnlistenAll(owner)
  end
end

local function partShown(page, part, shown)
  local frame = part and page.built[part.id]
  if not frame then return end
  if part.view and views[part.view] then
    local fn = shown and views[part.view].onShow or views[part.view].onHide
    if fn then Util.SafeCall(fn, frame, page.key) end
  else
    cardsShown(page, frame, shown, OWNER .. page.key)
  end
end

local function partOf(tab, id)
  for _, p in ipairs(tab.parts) do if p.id == id then return p end end
end

-- A tab's frame: the part alone, or a switch over its parts with the chosen part under it.
local function buildTab(page, tab)
  local holder = CreateFrame("Frame", nil, page.content)
  holder:SetAllPoints(page.content)
  holder:Hide()
  holder.tab = tab
  holder.body = holder
  holder.craftbuddyEmbedded = true
  if #tab.parts > 1 then
    local options = {}
    for i, p in ipairs(tab.parts) do options[i] = { value = p.id, textKey = p.labelKey } end
    holder.switch = UI.Segmented:Create(holder, { options = options,
      get = function() return page.parts[tab.id] end,
      set = function(value) page:SelectTab(value) end })
    holder.switch:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    holder.body = CreateFrame("Frame", nil, holder)
    holder.body:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(Theme.size.control + Theme.space[3]))
    holder.body:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)
    holder.body.craftbuddyEmbedded = true
  end
  return holder
end

local Methods = {}

-- id: a tab, or a part (its tab is chosen with it; old remembered tabs were parts). Unknown: the first tab.
function Methods:SelectTab(id)
  local tabs = ProfPage.TabsFor(self.key)
  local chosen, part = ProfPage.Find(self.key, id)
  chosen = chosen or tabs[1]
  if not chosen then return end
  local remembered = ns.DB:Get("window")
  remembered.profParts = remembered.profParts or {}
  remembered.profParts[self.key] = remembered.profParts[self.key] or {}
  local saved = remembered.profParts[self.key]
  part = part or partOf(chosen, saved[chosen.id] or "") or chosen.parts[1]
  -- what was showing goes
  local oldTab = self.current and self.tabFrames[self.current]
  local oldPart = self.current and self.parts[self.current]
  if self.current ~= chosen.id or oldPart ~= part.id then
    if oldTab and oldPart then
      local old = partOf(oldTab.tab, oldPart)
      partShown(self, old, false)
      if self.built[oldPart] then self.built[oldPart]:Hide() end
    end
    if oldTab and self.current ~= chosen.id then oldTab:Hide() end
  end
  self.current = chosen.id
  self.parts[chosen.id] = part.id
  saved[chosen.id] = part.id
  remembered.profTabs = remembered.profTabs or {}
  remembered.profTabs[self.key] = chosen.id
  local holder = self.tabFrames[chosen.id]
  if not holder then
    holder = buildTab(self, chosen)
    self.tabFrames[chosen.id] = holder
  end
  holder:Show()
  if holder.switch then holder.switch:Refresh() end
  if not self.built[part.id] then self.built[part.id] = buildPart(self, part, holder.body) end
  local frame = self.built[part.id]
  if frame then
    frame:Show()
    if self.visible then partShown(self, part, true) end
  end
  self.tabs:Refresh()
end

function Methods:GetTab() return self.current end
function Methods:GetPart() return self.current and self.parts[self.current] end
-- A part's frame (a tab id gives its chosen part's).
function Methods:GetTabFrame(id)
  if self.built[id] then return self.built[id] end
  local part = self.parts[id]
  return part and self.built[part] or nil
end

---------------------------------------------------------------------------
-- ⚙: the profession's setting cards in a panel over the page
---------------------------------------------------------------------------

ProfPage.DRAWER_WIDTH = 360

function Methods:IsSettingsShown() return self.drawer ~= nil and self.drawer:IsShown() end

function Methods:ShowSettings(shown)
  local cards = ProfPage.SettingsFor(self.key)
  if shown and #cards == 0 then return end
  if shown and not self.drawer then
    local drawer = CreateFrame("Frame", nil, self)
    drawer:SetFrameLevel((self:GetFrameLevel() or 1) + 20)
    drawer:SetPoint("TOPRIGHT", self.content, "TOPRIGHT", 0, 0)
    drawer:SetPoint("BOTTOMRIGHT", self.content, "BOTTOMRIGHT", 0, 0)
    drawer:SetWidth(ProfPage.DRAWER_WIDTH)
    drawer:EnableMouse(true)
    drawer.skinKind = "dialog"
    Widgets.Surface(drawer, "card")
    Widgets.SetSurface(drawer, "bg.window", "border.strong")
    drawer.title = fontString(drawer, "heading", "text.primary")
    drawer.title:SetPoint("TOPLEFT", drawer, "TOPLEFT", Theme.space[4], -Theme.space[4])
    drawer.close = UI.IconButton:Create(drawer, { icon = "close", tooltipKey = "ACTION_CLOSE",
      onClick = function() self:ShowSettings(false) end })
    drawer.close:SetPoint("TOPRIGHT", drawer, "TOPRIGHT", -Theme.space[2], -Theme.space[2])
    drawer.note = fontString(drawer, "caption", "text.secondary")
    drawer.note:SetWordWrap(true)
    drawer.note:SetPoint("TOPLEFT", drawer.title, "BOTTOMLEFT", 0, -Theme.space[1])
    drawer.note:SetPoint("RIGHT", drawer, "RIGHT", -Theme.space[4], 0)
    drawer.body = CreateFrame("Frame", nil, drawer)
    drawer.body.craftbuddyEmbedded = true
    drawer.cards = UI.CardPage:Create(drawer.body, { groups = groupsFor(cards) })
    drawer.cards:SetAllPoints(drawer.body)
    self.drawer = drawer
  end
  local drawer = self.drawer
  if not drawer then return end
  if shown then
    drawer.title:SetText(L:F("PROFPAGE_SETTINGS_TITLE", { profession = L:Term("PROF_" .. self.key) }))
    UI.Text.Set(drawer.note, self.key == "FISHING" and "PROFPAGE_SETTINGS_NOTE_FISHING" or "PROFPAGE_SETTINGS_NOTE")
    drawer.body:ClearAllPoints()
    drawer.body:SetPoint("TOPLEFT", drawer, "TOPLEFT", Theme.space[3],
      -(Theme.space[4] + Widgets.TextHeight(drawer.title) + Theme.space[1] + Widgets.TextHeight(drawer.note) + Theme.space[3]))
    drawer.body:SetPoint("BOTTOMRIGHT", drawer, "BOTTOMRIGHT", -Theme.space[2], Theme.space[2])
    drawer:Show()
    cardsShown(self, drawer.cards, true, OWNER .. self.key .. ".settings")
  else
    if drawer:IsShown() then cardsShown(self, drawer.cards, false, OWNER .. self.key .. ".settings") end
    drawer:Hide()
  end
end

-- Skill, rank, the bar and the cap band again.
function Methods:Refresh()
  local entry = ns.Services.Player:GetProfession(self.key)
  local rank, max = entry and entry.rank, entry and entry.max
  local maxText = Theme.wrap("text.muted", tostring(max or ProfPage.MAX))
  self.skill:SetText(rank and L:F("PROFPAGE_SKILL", { rank = rank, max = maxText }) or "")
  local rankKey = entry and ProfPage.RankKey(max)
  if rankKey then
    self.rank:SetTextKey(rankKey)
    self.rank:Show()
  elseif not entry then
    self.rank:SetTextKey("PROFPAGE_NOT_LEARNED")
    self.rank:Show()
  else
    self.rank:Hide()
  end
  local width = self.track:GetWidth() or 0
  if width <= 0 then width = 400 end
  self.fill:SetWidth(math_max(1, width * ProfPage.Share(rank)))
  for i, cap in ipairs(ProfPage.CAPS) do
    local x = width * cap / ProfPage.MAX
    self.ticks[i]:ClearAllPoints()
    self.ticks[i]:SetPoint("CENTER", self.track, "LEFT", x, 0)
    self.tickLabels[i]:ClearAllPoints()
    if i == #ProfPage.CAPS then
      self.tickLabels[i]:SetPoint("TOPRIGHT", self.track, "BOTTOMRIGHT", 0, -Theme.space[1])
    else
      self.tickLabels[i]:SetPoint("TOP", self.track, "BOTTOMLEFT", x, -Theme.space[1])
    end
    self.ticks[i]:SetShown(i < #ProfPage.CAPS)
  end
  local atCap = entry and ProfPage.AtCap(rank, max)
  self.cap:SetShown(atCap == true)
  if atCap then
    -- Expert and Artisan: who teaches it and where (only some trainers do, user report 2026-11-17)
    local prof = ns.Data.ProfessionByKey[self.key]
    local CV = ns.Modules.Professions.CraftViews
    local text = prof and CV and CV.AtCapText(prof.skillLine, max)
    self.cap.text:SetText(text or L.PROFPAGE_AT_CAP)
    self.cap.text:SetWidth(math_max(60, (self:GetWidth() or 400) - Theme.icon.inline - 3 * Theme.space[3]))
    self.cap:SetHeight(math_max(Theme.size.control, Widgets.TextHeight(self.cap.text)) + Theme.space[2])
  end
  self:Relayout()
end

function Methods:Relayout()
  local y = Theme.size.pageIcon + Theme.space[4]
  if self.cap:IsShown() then
    self.cap:ClearAllPoints()
    self.cap:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
    self.cap:SetPoint("RIGHT", self, "RIGHT", 0, 0)
    y = y + self.cap:GetHeight() + Theme.space[3]
  end
  self.tabs:ClearAllPoints()
  self.tabs:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
  if self.gear then
    self.gear:ClearAllPoints()
    self.gear:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -(y + math.floor((Theme.size.tabs - Theme.size.control) / 2) - Theme.space[1]))
    self.tabs:SetPoint("RIGHT", self.gear, "LEFT", -Theme.space[3], 0)
  else
    self.tabs:SetPoint("RIGHT", self, "RIGHT", 0, 0)
  end
  self.tabs:Relayout()
  y = y + Theme.size.tabs + Theme.space[3]
  self.content:ClearAllPoints()
  self.content:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
  self.content:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
end

function Methods:SetWindowShown(shown)
  self.visible = shown
  local holder = self.current and self.tabFrames[self.current]
  if holder then partShown(self, partOf(holder.tab, self.parts[self.current] or ""), shown) end
  if not shown then self:ShowSettings(false) end
end

local function build(key, parent)
  local prof = ns.Data.ProfessionByKey[key]
  local page = CreateFrame("Frame", nil, parent)
  Widgets.Mix(page, Methods)
  page.key, page.built, page.tabFrames, page.parts = key, {}, {}, {}

  page.icon = Widgets.IconTile(page, Theme.size.pageIcon)
  page.icon:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
  page.icon:SetIcon(Compat.GetSpellIcon(prof.spell) or prof.iconFallback)
  Widgets.Paint(page.icon.rim, "prof." .. key)

  local right = Theme.size.pageIcon + Theme.space[4]
  page.name = fontString(page, "title", "text.primary")
  page.name:SetPoint("TOPLEFT", page, "TOPLEFT", right, -2)
  UI.Text.SetTerm(page.name, "PROF_" .. key)
  page.rank = UI.Badge:Create(page, { variant = "neutral" })
  page.rank:SetPoint("LEFT", page.name, "RIGHT", Theme.space[2], 0)
  page.skill = fontString(page, "heading", "text.primary")
  page.skill:SetJustifyH("RIGHT")
  page.skill:SetPoint("TOPRIGHT", page, "TOPRIGHT", -(Theme.size.iconButton + Theme.space[3]), -4)

  -- ⚙ Settings: the profession's settings (ProfPage.SETTINGS), where the setting tabs used to be. A labelled button at
  -- the end of the tab row (alpha.2 feedback: a bare gear by the window's ✕ was too hidden).
  if #ProfPage.SettingsFor(key) > 0 then
    page.gear = UI.Button:Create(page, { variant = "secondary", icon = "gear", textKey = "PROFPAGE_SETTINGS_BUTTON",
      onClick = function() page:ShowSettings(not page:IsSettingsShown()) end })
    UI.Tooltip:Attach(page.gear, "PROFPAGE_SETTINGS_TIP", "ANCHOR_TOP")
  end

  page.track = page:CreateTexture(nil, "ARTWORK")
  page.track:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(page.track, "bg.selected")
  page.track:SetHeight(Theme.size.skillBar)
  page.track:SetPoint("TOPLEFT", page, "TOPLEFT", right, -(Widgets.TextHeight(page.name) + Theme.space[2] + 2))
  page.track:SetPoint("RIGHT", page.skill, "RIGHT", 0, 0)
  page.fill = page:CreateTexture(nil, "ARTWORK", nil, 1)
  page.fill:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(page.fill, "prof." .. key)
  page.fill:SetHeight(Theme.size.skillBar)
  page.fill:SetPoint("LEFT", page.track, "LEFT", 0, 0)
  page.ticks, page.tickLabels = {}, {}
  for i, cap in ipairs(ProfPage.CAPS) do
    local tick = page:CreateTexture(nil, "ARTWORK", nil, 2)
    tick:SetColorTexture(1, 1, 1, 1)
    Widgets.Paint(tick, "bg.window")
    tick:SetSize(2, Theme.size.skillBar + 4)
    page.ticks[i] = tick
    local label = fontString(page, "caption", "text.muted")
    label:SetText(tostring(cap))
    page.tickLabels[i] = label
  end

  page.cap = CreateFrame("Frame", nil, page)
  Widgets.Surface(page.cap, "control")
  Widgets.SetSurface(page.cap, "warning.soft", "warning.rim")
  page.cap.icon = page.cap:CreateTexture(nil, "ARTWORK")
  page.cap.icon:SetTexture(Theme.texture("alert"))
  Widgets.Paint(page.cap.icon, "warning")
  page.cap.icon:SetSize(Theme.icon.inline, Theme.icon.inline)
  page.cap.icon:SetPoint("LEFT", page.cap, "LEFT", Theme.space[3], 0)
  page.cap.text = fontString(page.cap, "body", "text.primary")
  page.cap.text:SetPoint("LEFT", page.cap.icon, "RIGHT", Theme.space[2], 0)
  page.cap.text:SetPoint("RIGHT", page.cap, "RIGHT", -Theme.space[3], 0)
  page.cap.text:SetWordWrap(true)
  page.cap:SetHeight(Theme.size.control + Theme.space[2])
  page.cap:Hide()

  page.tabs = UI.Tabs:Create(page, { tabs = {}, line = true,
    get = function() return page.current end,
    set = function(value) page:SelectTab(value) end })
  local defs = {}
  for i, t in ipairs(ProfPage.TabsFor(key)) do defs[i] = { value = t.id, textKey = t.labelKey } end
  page.tabs:SetTabs(defs)
  page.content = CreateFrame("Frame", nil, page)
  page.content.craftbuddyEmbedded = true

  page:SetScript("OnSizeChanged", function() page:Refresh() end)
  Widgets.FollowLanguage(page)
  local remembered = (ns.DB:Get("window").profTabs or {})[key]
  page:Refresh()
  page:SelectTab(remembered)
  pages[key] = page
  return page
end

function ProfPage:GetPage(key) return pages[key] end
function ProfPage:GetShown() return shownKey end

---------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------

local function listen()
  ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", function(field)
    if field == "professions" and shownKey and pages[shownKey] then pages[shownKey]:Refresh() end
  end, OWNER)
end

for _, prof in ipairs(ns.Data.Professions) do
  local key = prof.key
  UI.MainFrame:RegisterPage(ProfPage.PageId(key), {
    create = function(parent) return build(key, parent) end,
    onShow = function()
      shownKey = key
      listen()
      if pages[key] then
        pages[key]:Refresh()
        pages[key]:SetWindowShown(true)
      end
    end,
    onHide = function()
      if pages[key] then pages[key]:SetWindowShown(false) end
      if shownKey == key then shownKey = nil end
      ns.Bus:UnlistenAll(OWNER)
      Professions.Tracking:SetEditing(false)
    end,
  })
end
