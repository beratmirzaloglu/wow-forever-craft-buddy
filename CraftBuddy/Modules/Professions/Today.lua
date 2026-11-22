-- Today (4.0, ADR-095; the friend who found CraftBuddy "too confusing"): the window's first page. One row per
-- profession with the one thing to do now (NextStep) and a button that does it; what waits in the craft list and the
-- last session; the three shortcuts a new player cannot find alone. Without a profession it says how to get one.
--
--   Today
--   One step for each of your professions. Press its button; CraftBuddy shows the rest.
--   ┌ [■] Tailoring 142   Make Small Silk Pack × 8        [Add to list] ┐
--   │     /150            142-150 · about 70s                            │
--   │ [■] Fishing 88      Fish at Westfall                [Directions]  │
--   └────────────────────────────────────────────────────────────────────┘
--   IN YOUR LIST  2 recipes · 18 crafts  [Open]      LAST SESSION  Fishing · 42:10 · 3g 12s
--   SHORTCUTS  Right-click the minimap button … · Shift + right-click on the map … · /cbuddy …
--
-- A page in CraftBuddy's window: built the first time it shows, listens only while shown.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, math_max = ipairs, math.max

local Professions = ns.Modules.Professions
local NextStep, ProfPage = Professions.NextStep, Professions.ProfPage

local Today = {}
Professions.Today = Today
Today.PAGE = "Today"
Today.SHORTCUTS = { "TODAY_SHORTCUT_MENU", "TODAY_SHORTCUT_MAP", "TODAY_SHORTCUT_SLASH" }
local ROW = 60
local OWNER = "Professions.Today"

local frame

local function fontString(parent, token, color, wrap)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(wrap == true)
  Widgets.TextColor(fs, color)
  return fs
end

local function M() return Professions.Module end

local function newRow(view)
  local row = CreateFrame("Button", nil, view.steps)
  row:SetHeight(ROW)
  row.bg = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  Widgets.PaintOrHide(row.bg, nil)
  row.tile = Widgets.IconTile(row, Theme.size.profIcon + 8)
  row.tile:SetPoint("LEFT", row, "LEFT", Theme.space[3], 0)
  row.name = fontString(row, "label", "text.secondary")
  row.name:SetPoint("TOPLEFT", row, "TOPLEFT", Theme.space[3] + Theme.size.profIcon + 8 + Theme.space[3], -Theme.space[3])
  row.skill = fontString(row, "caption", "text.muted")
  row.skill:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
  row.title = fontString(row, "body", "text.primary")
  row.detail = fontString(row, "caption", "text.secondary")
  row.action = UI.Button:Create(row, { variant = "secondary", textKey = "TODAY_OPEN", onClick = function()
    if row.step and row.step.action then row.step.action.run() end
    Util.SafeCall(view.Relayout, view)
  end })
  row.action:SetPoint("RIGHT", row, "RIGHT", -Theme.space[3], 0)
  row:SetScript("OnEnter", function() Widgets.PaintOrHide(row.bg, "bg.hover") end)
  row:SetScript("OnLeave", function() Widgets.PaintOrHide(row.bg, nil) end)
  row:SetScript("OnClick", function()
    if row.step then UI.MainFrame:ShowPage(ProfPage.PageId(row.step.key)) end
  end)
  view.area:Wheel(row)
  return row
end

local function bindRow(row, step, first, inner)
  local prof = ns.Data.ProfessionByKey[step.key]
  row.step = step
  row.tile:SetIcon(prof and (Compat.GetSpellIcon(prof.spell) or prof.iconFallback))
  Widgets.Paint(row.tile.rim, "prof." .. step.key)
  UI.Text.SetTerm(row.name, "PROF_" .. step.key)
  row.skill:SetText(step.rank and L:F("TODAY_SKILL", { rank = step.rank, max = step.max or ProfPage.MAX }) or "")
  local left = Theme.space[3] + Theme.size.profIcon + 8 + Theme.space[3] + Today.NAME_WIDTH
  row.title:ClearAllPoints()
  row.title:SetPoint("TOPLEFT", row, "TOPLEFT", left, -Theme.space[3])
  row.detail:ClearAllPoints()
  row.detail:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
  if step.action then
    row.action:SetTextKey(step.action.textKey)
    row.action:SetVariant(first and "primary" or "secondary")
    row.action:Show()
  else
    row.action:Hide()
  end
  local textWidth = math_max(80, inner - left - (step.action and (row.action:GetWidth() + Theme.space[4]) or Theme.space[3]))
  row.title:SetWidth(textWidth)
  row.detail:SetWidth(textWidth)
  row.title:SetText(step.title or "")
  row.detail:SetText(step.detail or "")
end

-- A small labelled line: an overline, a text and an optional button (the list, the last session).
local function infoLine(parent)
  local line = CreateFrame("Frame", nil, parent)
  line.over = fontString(line, "overline", "text.muted")
  line.over:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 0)
  line.text = fontString(line, "body", "text.primary", true)
  line.text:SetPoint("TOPLEFT", line.over, "BOTTOMLEFT", 0, -Theme.space[1])
  return line
end

Today.NAME_WIDTH = 110

local function lastSession()
  local history = M().charDb and M().charDb.history
  local r = history and history[1]
  if not r then return nil end
  local Logic = Professions.Logic
  return L:F("TODAY_LAST_SESSION", { kind = M():KindName(r.kind), time = Logic.Clock(r.duration),
    value = Compat.CoinText(r.value or 0) })
end

local function queueText()
  local list = Professions.Queue:List()
  if #list == 0 then return nil end
  local crafts = 0
  for _, e in ipairs(list) do crafts = crafts + (e.entry.count or 0) end
  return L:F("TODAY_QUEUE", { recipes = L:P("TODAY_RECIPES", #list), crafts = L:P("TODAY_CRAFTS", crafts) }), list[1].entry.line
end

local function lineKey(line)
  for _, prof in ipairs(ns.Data.Professions) do
    if prof.skillLine == line then return prof.key end
  end
end

local function relayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = 620 end
  local inner = width - Theme.space[2]
  local child = view.area.child
  child:SetWidth(inner)
  view.subtitle:SetWidth(inner)
  local y = Widgets.TextHeight(view.title) + Theme.space[1]
  view.subtitle:ClearAllPoints()
  view.subtitle:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + Widgets.TextHeight(view.subtitle) + Theme.space[4]

  local steps = NextStep.All()
  view.empty:SetShown(#steps == 0)
  view.steps:SetShown(#steps > 0)
  if #steps == 0 then
    view.empty:ClearAllPoints()
    view.empty:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    view.empty:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    view.empty.body:SetWidth(inner - 2 * Theme.space[4])
    UI.Text.Set(view.empty.body, ns.Services.Player:GetProfessions()[1] and "TODAY_NOTHING" or "TODAY_NO_PROFESSION")
    local h = Theme.space[4] + Widgets.TextHeight(view.empty.title) + Theme.space[1] + Widgets.TextHeight(view.empty.body) + Theme.space[4]
    view.empty:SetHeight(h)
    y = y + h + Theme.space[4]
  else
    view.steps:ClearAllPoints()
    view.steps:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    view.steps:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    view.rows = view.rows or {}
    local h = Theme.space[1]
    for i, step in ipairs(steps) do
      local row = view.rows[i] or newRow(view)
      view.rows[i] = row
      bindRow(row, step, i == 1, inner - 2 * Theme.space[1])
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", view.steps, "TOPLEFT", Theme.space[1], -h)
      row:SetPoint("RIGHT", view.steps, "RIGHT", -Theme.space[1], 0)
      row:Show()
      h = h + ROW
    end
    for i = #steps + 1, #view.rows do view.rows[i]:Hide() end
    view.steps:SetHeight(h + Theme.space[1])
    y = y + h + Theme.space[1] + Theme.space[4]
  end

  -- the list and the last session, side by side
  local half = math.floor((inner - Theme.space[4]) / 2)
  local qText, qLine = queueText()
  local sText = lastSession()
  local rowHeight = 0
  for i, pair in ipairs({ { view.queue, "TODAY_QUEUE_TITLE", qText }, { view.session, "TODAY_SESSION_TITLE", sText } }) do
    local line, key, text = pair[1], pair[2], pair[3]
    line:SetShown(text ~= nil)
    if text then
      UI.Text.SetUpper(line.over, key)
      line.text:SetWidth(half)
      line.text:SetText(text)
      line:ClearAllPoints()
      line:SetPoint("TOPLEFT", child, "TOPLEFT", (i - 1) * (half + Theme.space[4]), -y)
      line:SetSize(half, Widgets.TextHeight(line.over) + Theme.space[1] + Widgets.TextHeight(line.text))
      rowHeight = math_max(rowHeight, line:GetHeight())
    end
  end
  view.openList:SetShown(qText ~= nil)
  view.openList.line = qLine
  if qText then
    view.openList:ClearAllPoints()
    view.openList:SetPoint("TOPLEFT", view.queue.text, "BOTTOMLEFT", 0, -Theme.space[2])
    rowHeight = math_max(rowHeight, view.queue:GetHeight() + Theme.space[2] + Theme.size.control)
  end
  if rowHeight > 0 then y = y + rowHeight + Theme.space[6] end

  -- the shortcuts
  UI.Text.SetUpper(view.tipsTitle, "TODAY_SHORTCUTS")
  view.tipsTitle:ClearAllPoints()
  view.tipsTitle:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
  y = y + Widgets.TextHeight(view.tipsTitle) + Theme.space[2]
  for i, key in ipairs(Today.SHORTCUTS) do
    local fs = view.tips[i]
    UI.Text.Set(fs, key)
    fs:SetWidth(inner)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    y = y + Widgets.TextHeight(fs) + Theme.space[2]
  end
  view.area:SetContentHeight(y + Theme.space[4])
end

local function create(parent)
  local view = CreateFrame("Frame", nil, parent)
  view.area = UI.ScrollArea:Create(view)
  view.area:SetAllPoints(view)
  local child = view.area.child
  view.title = fontString(child, "title", "text.primary")
  view.title:SetPoint("TOPLEFT", child, "TOPLEFT", 0, 0)
  UI.Text.Set(view.title, "NAV_TODAY")
  view.subtitle = fontString(child, "body", "text.secondary", true)
  UI.Text.Set(view.subtitle, "TODAY_SUBTITLE")

  view.steps = CreateFrame("Frame", nil, child)
  Widgets.Surface(view.steps, "card")
  Widgets.SetSurface(view.steps, "bg.raised", "border.subtle")

  view.empty = CreateFrame("Frame", nil, child)
  view.empty.skinKind = "inset"
  Widgets.Surface(view.empty, "card")
  Widgets.SetSurface(view.empty, "accent.soft", "accent.rim")
  view.empty.title = fontString(view.empty, "heading", "text.primary")
  view.empty.title:SetPoint("TOPLEFT", view.empty, "TOPLEFT", Theme.space[4], -Theme.space[4])
  UI.Text.Set(view.empty.title, "TODAY_START_TITLE")
  view.empty.body = fontString(view.empty, "body", "text.secondary", true)
  view.empty.body:SetPoint("TOPLEFT", view.empty.title, "BOTTOMLEFT", 0, -Theme.space[1])

  view.queue = infoLine(child)
  view.session = infoLine(child)
  view.openList = UI.Button:Create(child, { variant = "secondary", textKey = "TODAY_OPEN_LIST", onClick = function()
    local key = lineKey(view.openList.line)
    if not key then return end
    UI.MainFrame:ShowPage(ProfPage.PageId(key))
    local page = ProfPage:GetPage(key)
    if page then page:SelectTab("queue") end
  end })

  view.tipsTitle = fontString(child, "overline", "text.muted")
  view.tips = {}
  for i = 1, #Today.SHORTCUTS do view.tips[i] = fontString(child, "body", "text.secondary", true) end

  view.Relayout = relayout
  Widgets.OnResized(view, function() relayout(view) end)
  Widgets.FollowLanguage(view)
  return view
end

function Today:GetFrame() return frame end

UI.MainFrame:RegisterPage(Today.PAGE, {
  create = function(parent)
    frame = create(parent)
    return frame
  end,
  onShow = function()
    if not frame then return end
    local again = function() Util.SafeCall(relayout, frame) end
    ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", again, OWNER)
    ns.Bus:Listen(Professions.Queue.MESSAGE, again, OWNER)
    ns.Bus:Listen(Professions.Sessions.MESSAGE, again, OWNER)
    ns.Events:On("BAG_UPDATE_DELAYED", again, OWNER)
    relayout(frame)
  end,
  onHide = function()
    ns.Bus:UnlistenAll(OWNER)
    ns.Events:OffAll(OWNER)
  end,
})

-- The quick menu (4.0): the first next step right under "Open window", one click away.
Today.MENU_STEPS = 2
UI.QuickMenu:AddEntry({ id = "professions.next", owner = "Professions.Today", order = 1, lead = true,
  isVisible = function() return #NextStep.All() > 0 end,
  build = function(root)
    UI.QuickMenu.Styled(root:CreateTitle(L.QUICK_NEXT_TITLE))
    for i, step in ipairs(NextStep.All()) do
      if i > Today.MENU_STEPS then break end
      local text = L:F("QUICK_NEXT_LINE", { profession = L:Term("PROF_" .. step.key), step = step.title })
      UI.QuickMenu.Styled(root:CreateButton(text, function()
        if step.action then step.action.run() else UI.MainFrame:Open(ProfPage.PageId(step.key)) end
      end))
    end
  end })
