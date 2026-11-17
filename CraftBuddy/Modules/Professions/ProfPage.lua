-- Profession pages (docs/26 §4.2–4.3, ui-mockup-v4.html §2 and §4, C1-4): one page per profession, "Prof:<KEY>",
-- listed in the sidebar for the professions the character has.
--
--   [icon]  Tailoring  [JOURNEYMAN]                         142 / 150
--           ████████████████░░░░│░░░░░░░░│░░░░░░░░          the skill out of 300, a tick at every rank's cap
--           75          150          225          300
--   ┌ ⚠ At your cap: learn the next rank from a trainer. ┐   while the skill sits at its rank's cap (C5-2)
--   Guide   Shopping   Profit   Queue                       tabs for this kind of profession
--   ─────────────────────────────────────────────────
--   (the tab: its cards, or its own view)
--
-- A tab is either cards from the Professions page (Page.Groups(), by id) or a view another file registers with
-- ProfPage:RegisterView(id, { create = fn(parent, key) -> frame, onShow = fn(frame, key), onHide = fn(frame) }).
-- Nothing listens while no profession page is shown.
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
  MINING = { SESSION, { id = "tracking", labelKey = "PROFPAGE_TAB_TRACKING", cards = { "tracking", "glows" } } },
  HERBALISM = { SESSION, { id = "tracking", labelKey = "PROFPAGE_TAB_TRACKING", cards = { "tracking", "glows" } } },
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

function ProfPage.TabsFor(key)
  if ProfPage.TABS[key] then return ProfPage.TABS[key] end
  local extra = ProfPage.EXTRA[key]
  if not extra then return ProfPage.CRAFT_TABS end
  local out = {}
  for i, t in ipairs(ProfPage.CRAFT_TABS) do out[i] = t end
  for _, t in ipairs(extra) do out[#out + 1] = t end
  return out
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

local function buildTab(page, tab)
  local holder = page.content
  local frame
  if tab.view and views[tab.view] then
    local ok, made = Util.SafeCall(views[tab.view].create, holder, page.key)
    frame = ok and made or nil
  else
    frame = UI.CardPage:Create(holder, { groups = groupsFor(tab.cards or {}) })
  end
  if not frame then return nil end
  frame:SetParent(holder)
  frame:ClearAllPoints()
  frame:SetAllPoints(holder)
  frame:Hide()
  return frame
end

local function tabShown(page, tab, shown)
  local frame = page.built[tab.id]
  if not frame then return end
  if tab.view and views[tab.view] then
    local fn = shown and views[tab.view].onShow or views[tab.view].onHide
    if fn then Util.SafeCall(fn, frame, page.key) end
  elseif frame.Listen then
    if shown then
      frame:Listen(OWNER .. page.key, { "UPDATE_BINDINGS", "SPELLS_CHANGED", "ADDON_LOADED", "SKILL_LINES_CHANGED" })
      ns.Bus:Listen(Professions.Sessions.MESSAGE, function() frame:Schedule() end, OWNER .. page.key)
      ns.Bus:Listen("CRAFTBUDDY_ZONE_CHANGED", function() frame:Schedule() end, OWNER .. page.key)
      ns.Bus:Listen(ns.Services.Upgrades.MESSAGE, function() frame:Schedule() end, OWNER .. page.key)
      frame:Relayout()
    else
      frame:Unlisten(OWNER .. page.key)
    end
  end
end

local Methods = {}

function Methods:SelectTab(id)
  local tabs = ProfPage.TabsFor(self.key)
  local chosen = tabs[1]
  for _, t in ipairs(tabs) do if t.id == id then chosen = t end end
  if not chosen then return end
  if self.current and self.current ~= chosen.id then
    for _, t in ipairs(tabs) do
      if t.id == self.current then
        tabShown(self, t, false)
        if self.built[t.id] then self.built[t.id]:Hide() end
      end
    end
  end
  self.current = chosen.id
  local window = ns.DB:Get("window")
  window.profTabs = window.profTabs or {}
  window.profTabs[self.key] = chosen.id
  if not self.built[chosen.id] then self.built[chosen.id] = buildTab(self, chosen) end
  local frame = self.built[chosen.id]
  if frame then
    frame:Show()
    if self.visible then tabShown(self, chosen, true) end
  end
  self.tabs:Refresh()
end

function Methods:GetTab() return self.current end
function Methods:GetTabFrame(id) return self.built[id] end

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
  self.tabs:SetPoint("RIGHT", self, "RIGHT", 0, 0)
  self.tabs:Relayout()
  y = y + Theme.size.tabs + Theme.space[3]
  self.content:ClearAllPoints()
  self.content:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
  self.content:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", 0, 0)
end

function Methods:SetWindowShown(shown)
  self.visible = shown
  for _, t in ipairs(ProfPage.TabsFor(self.key)) do
    if t.id == self.current then tabShown(self, t, shown) end
  end
end

local function build(key, parent)
  local prof = ns.Data.ProfessionByKey[key]
  local page = CreateFrame("Frame", nil, parent)
  Widgets.Mix(page, Methods)
  page.key, page.built = key, {}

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
