-- Characters (docs/26 §4.3 #7, ui-mockup-v4.html §7, C5-1): every character of the account with its professions
-- (a bar in the profession's colour, the warning colour at a rank's cap) and its recipe cooldowns (ready, or the
-- time left). The data is Services/Characters'; opening the page saves this character's professions. The page
-- listens to nothing while hidden and has no switch of its own; the cooldown and rank reminders are features of the
-- Professions module.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type, tostring, math_max, math_floor, table_sort = ipairs, pairs, type, tostring, math.max, math.floor, table.sort

ns.Modules.Characters = ns.Modules.Characters or {}
local Characters = ns.Modules.Characters

local M = ns.ModuleManager:Register("Characters", {
  order = 30,
  titleKey = "MODULE_CHARACTERS_TITLE",
  navKey = "MODULE_CHARACTERS_NAV",
  descKey = "MODULE_CHARACTERS_DESC",
  icon = "Interface\\Icons\\INV_Misc_GroupNeedMore",
  navIcon = "home",
  group = "utility",
  defaults = {},
})
Characters.Module = M

local OWNER = "Characters.page"
local page
local CARD_PAD = Theme.space[4]
local BAR = 4

-- "2h 05m", "45m", "Ready" for seconds left.
function Characters.Left(seconds)
  if not seconds or seconds <= 0 then return L.CHAR_READY end
  local h = math_floor(seconds / 3600)
  local m = math_floor((seconds % 3600) / 60)
  if h > 0 then return L:F("CHAR_LEFT_HM", { h = h, m = string.format("%02d", m) }) end
  return L:F("CHAR_LEFT_M", { m = math_max(1, m) })
end

local function fontString(parent, token, color)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  Widgets.TextColor(fs, color)
  return fs
end

local function newCard(parent, area)
  local card = CreateFrame("Frame", nil, parent)
  Widgets.Surface(card, "card")
  Widgets.SetSurface(card, "bg.raised", "border.subtle")
  card.name = fontString(card, "heading", "text.primary")
  card.name:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -CARD_PAD)
  card.meta = fontString(card, "caption", "text.muted")
  card.meta:SetPoint("LEFT", card.name, "RIGHT", Theme.space[2], 0)
  card.lines = {}
  area:Wheel(card)
  return card
end

local function line(card, i)
  local l = card.lines[i]
  if l then return l end
  l = {}
  l.icon = Widgets.IconTile(card, 20)
  l.label = fontString(card, "body", "text.primary")
  l.value = fontString(card, "numeric", "text.secondary")
  l.value:SetJustifyH("RIGHT")
  l.track = card:CreateTexture(nil, "ARTWORK")
  l.track:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(l.track, "bg.selected")
  l.track:SetHeight(BAR)
  l.fill = card:CreateTexture(nil, "ARTWORK", nil, 1)
  l.fill:SetColorTexture(1, 1, 1, 1)
  l.fill:SetHeight(BAR)
  card.lines[i] = l
  return l
end

local function placeLine(card, l, y, width)
  l.icon:ClearAllPoints()
  l.icon:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -y)
  l.label:ClearAllPoints()
  l.label:SetPoint("TOPLEFT", l.icon, "TOPRIGHT", Theme.space[2], 0)
  l.value:ClearAllPoints()
  l.value:SetPoint("TOPRIGHT", card, "TOPRIGHT", -CARD_PAD, -y)
  l.label:SetPoint("RIGHT", l.value, "LEFT", -Theme.space[2], 0)
  l.track:ClearAllPoints()
  l.track:SetPoint("BOTTOMLEFT", l.icon, "BOTTOMRIGHT", Theme.space[2], 0)
  l.track:SetPoint("RIGHT", card, "RIGHT", -CARD_PAD, 0)
  l.fill:ClearAllPoints()
  l.fill:SetPoint("LEFT", l.track, "LEFT", 0, 0)
  for _, r in pairs({ l.icon, l.label, l.value, l.track, l.fill }) do r:Show() end
  return y + 20 + Theme.space[3]
end

local function relayout()
  if not page then return end
  local width = page:GetWidth() or 0
  if width <= 0 then width = 560 end
  local inner = width - Theme.space[2]
  page.area.child:SetWidth(inner)
  local list = ns.Services.Characters:List()
  local y = Widgets.TextHeight(page.title) + Theme.space[1] + Widgets.TextHeight(page.subtitle) + Theme.space[4]
  page.cards = page.cards or {}
  local now = time()
  for ci, c in ipairs(list) do
    local card = page.cards[ci] or newCard(page.area.child, page.area)
    page.cards[ci] = card
    card.name:SetText(c.name)
    card.meta:SetText(c.me and L.CHAR_THIS or (c.data.level and L:F("CHAR_LEVEL", { level = c.data.level }) or ""))
    for _, l in ipairs(card.lines) do for _, r in pairs({ l.icon, l.label, l.value, l.track, l.fill }) do r:Hide() end end
    local ly = CARD_PAD + Widgets.TextHeight(card.name) + Theme.space[3]
    local n = 0
    local profs = {}
    for key, p in pairs(c.data.professions or {}) do profs[#profs + 1] = { key = key, rank = p.rank, max = p.max } end
    table_sort(profs, function(a, b) return a.key < b.key end)
    for _, p in ipairs(profs) do
      local prof = ns.Data.ProfessionByKey[p.key]
      if prof then
        n = n + 1
        local l = line(card, n)
        l.icon:SetIcon(Compat.GetSpellIcon(prof.spell) or prof.iconFallback)
        Widgets.Paint(l.icon.rim, "prof." .. p.key)
        UI.Text.SetTerm(l.label, "PROF_" .. p.key)
        local atCap = p.rank and p.max and p.rank >= p.max and p.max < 300
        l.value:SetText(tostring(p.rank or 0) .. " / " .. tostring(p.max or 300))
        Widgets.TextColor(l.value, atCap and "warning" or "text.secondary")
        Widgets.Paint(l.fill, atCap and "warning" or ("prof." .. p.key))
        ly = placeLine(card, l, ly, inner)
        l.fill:SetWidth(math_max(1, (inner - 2 * CARD_PAD - 20 - Theme.space[2]) * math.min(1, (p.rank or 0) / 300)))
      end
    end
    local cds = {}
    for spell, cd in pairs(c.data.cooldowns or {}) do cds[#cds + 1] = { spell = spell, cd = cd } end
    table_sort(cds, function(a, b) return (a.cd.ready or 0) < (b.cd.ready or 0) end)
    for _, e in ipairs(cds) do
      n = n + 1
      local l = line(card, n)
      l.icon:SetIcon(Compat.GetSpellIcon(e.spell))
      Widgets.Paint(l.icon.rim, "icon.rim")
      l.label:SetText(e.cd.name or Compat.GetSpellName(e.spell) or tostring(e.spell))
      local left = (e.cd.ready or 0) - now
      l.value:SetText(Characters.Left(left))
      Widgets.TextColor(l.value, left <= 0 and "success" or "text.secondary")
      ly = placeLine(card, l, ly, inner)
      l.track:Hide()
      l.fill:Hide()
    end
    if n == 0 then
      n = 1
      local l = line(card, 1)
      l.icon:SetIcon(nil)
      l.label:SetText(L.CHAR_NOTHING)
      Widgets.TextColor(l.label, "text.muted")
      l.value:SetText("")
      ly = placeLine(card, l, ly, inner)
      l.track:Hide()
      l.fill:Hide()
    end
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", page.area.child, "TOPLEFT", 0, -y)
    card:SetWidth(inner)
    card:SetHeight(ly + CARD_PAD - Theme.space[3])
    card:Show()
    y = y + card:GetHeight() + Theme.space[3]
  end
  for i = #list + 1, #page.cards do page.cards[i]:Hide() end
  page.area:SetContentHeight(y + Theme.space[4])
end

function M:CreatePage(parent)
  page = CreateFrame("Frame", nil, parent)
  page.area = UI.ScrollArea:Create(page)
  page.area:SetAllPoints(page)
  page.title = page.area.child:CreateFontString(nil, "OVERLAY")
  page.title:SetFontObject(Theme.font("title"))
  Widgets.TextColor(page.title, "text.primary")
  page.title:SetPoint("TOPLEFT", page.area.child, "TOPLEFT", 0, 0)
  UI.Text.Set(page.title, "MODULE_CHARACTERS_TITLE")
  page.subtitle = fontString(page.area.child, "body", "text.secondary")
  page.subtitle:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -Theme.space[1])
  UI.Text.Set(page.subtitle, "CHAR_SUBTITLE")
  page.Relayout = relayout
  page:SetScript("OnSizeChanged", relayout)
  Widgets.FollowLanguage(page)
  return page
end

function M:OnPageShow()
  ns.Services.Characters:SaveProfile()
  ns.Bus:Listen(ns.Services.Characters.MESSAGE, relayout, OWNER)
  relayout()
end

function M:OnPageHide()
  ns.Bus:UnlistenAll(OWNER)
end

function Characters:GetPage() return page end
