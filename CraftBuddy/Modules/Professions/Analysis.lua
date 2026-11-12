-- Analysis (docs/26 §4.3 #4, ui-mockup-v4.html §4, C4-1): a tab on the gathering and fishing pages. Gold per hour by
-- place from the session history (Logic.ZoneRates): the best place as a card, then a bar per place. On Mining and
-- Herbalism, node memory (Nodes.lua): how many nodes this map has and a waypoint to the nearest.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, pairs, math_max, math_floor = ipairs, pairs, math.max, math.floor

local Professions = ns.Modules.Professions
local Logic = Professions.Logic
local ProfPage = Professions.ProfPage

local Analysis = {}
Professions.Analysis = Analysis
Analysis.KIND = { MINING = "mining", HERBALISM = "herbalism", SKINNING = "skinning", FISHING = "fishing" }
Analysis.BARS = 8
local BAR = 34

local function fontString(parent, token, color, wrap)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(wrap == true)
  Widgets.TextColor(fs, color)
  return fs
end

local function coin(c) return Compat.CoinText(math_floor((c or 0) + 0.5)) or "0" end

local function newBar(view)
  local b = CreateFrame("Frame", nil, view.area.child)
  b:SetHeight(BAR)
  b.name = fontString(b, "body", "text.primary")
  b.name:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
  b.value = fontString(b, "numeric", "text.secondary")
  b.value:SetJustifyH("RIGHT")
  b.value:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
  b.track = b:CreateTexture(nil, "ARTWORK")
  b.track:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(b.track, "bg.selected")
  b.track:SetHeight(6)
  b.track:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 6)
  b.track:SetPoint("RIGHT", b, "RIGHT", 0, 0)
  b.fill = b:CreateTexture(nil, "ARTWORK", nil, 1)
  b.fill:SetColorTexture(1, 1, 1, 1)
  b.fill:SetHeight(6)
  b.fill:SetPoint("LEFT", b.track, "LEFT", 0, 0)
  view.area:Wheel(b)
  return b
end

local function relayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = 560 end
  local inner = width - Theme.space[2]
  view.area.child:SetWidth(inner)
  local key = view.key
  local kind = Analysis.KIND[key]
  local rates = Logic.ZoneRates(Professions.Module.charDb.history, kind)
  view.rates = rates
  local y = 0
  local best = rates[1]
  view.hero:ClearAllPoints()
  view.hero:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  view.hero:SetWidth(inner)
  if best then
    UI.Text.SetUpper(view.hero.overline, "ANALYSIS_BEST")
    view.hero.title:SetText(best.zone)
    view.hero.value:SetText(L:F("ANALYSIS_PER_HOUR", { value = coin(best.perHour) }))
    view.hero.caption:SetText(L:F("ANALYSIS_SESSIONS", { n = best.sessions, time = Logic.Clock(best.seconds) }))
  else
    UI.Text.SetUpper(view.hero.overline, "ANALYSIS_NONE_TITLE")
    view.hero.title:SetText(L.ANALYSIS_NONE)
    view.hero.value:SetText("")
    view.hero.caption:SetText(L.ANALYSIS_HOW)
  end
  view.hero:SetHeight(Theme.space[4] * 2 + Widgets.TextHeight(view.hero.overline) + Theme.space[1]
    + Widgets.TextHeight(view.hero.title) + 2 + Widgets.TextHeight(view.hero.caption))
  y = y + view.hero:GetHeight() + Theme.space[4]
  view.bars = view.bars or {}
  local top = best and best.perHour or 1
  local hue = "prof." .. key
  for i = 1, Analysis.BARS do
    local r = rates[i]
    local b = view.bars[i]
    if r then
      b = b or newBar(view)
      view.bars[i] = b
      b.name:SetText(r.zone)
      b.value:SetText(L:F("ANALYSIS_PER_HOUR", { value = coin(r.perHour) }))
      Widgets.Paint(b.fill, hue)
      b.fill:SetWidth(math_max(1, inner * (top > 0 and r.perHour / top or 0)))
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
      b:SetPoint("RIGHT", view.area.child, "RIGHT", 0, 0)
      b:Show()
      y = y + BAR + Theme.space[2]
    elseif b then
      b:Hide()
    end
  end
  -- node memory
  local nodesKind = (kind == "mining" or kind == "herbalism") and kind or nil
  view.nodes:SetShown(nodesKind ~= nil)
  view.nearest:SetShown(false)
  if nodesKind then
    y = y + Theme.space[3]
    local Nodes = Professions.Nodes
    local on = Professions.Module.db.nodes.enabled == true
    local pos = ns.Services.Position:Get()
    local count = 0
    for _, n in ipairs(pos and Nodes:For(pos.uiMapID) or {}) do if n.kind == nodesKind then count = count + 1 end end
    view.nodes:ClearAllPoints()
    view.nodes:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
    view.nodes:SetWidth(inner)
    if on then
      UI.Text.Set(view.nodes, "ANALYSIS_NODES", { n = count })
    else
      UI.Text.Set(view.nodes, "ANALYSIS_NODES_OFF")
    end
    y = y + Widgets.TextHeight(view.nodes) + Theme.space[2]
    if on and count > 0 then
      view.nearest:ClearAllPoints()
      view.nearest:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
      view.nearest:Show()
      view.nearestKind = nodesKind
      y = y + Theme.size.control
    end
  end
  view.area:SetContentHeight(y + Theme.space[4])
end

local function create(parent, key)
  local view = CreateFrame("Frame", nil, parent)
  view.key = key
  view.area = UI.ScrollArea:Create(view)
  view.area:SetAllPoints(view)
  local hero = CreateFrame("Frame", nil, view.area.child)
  Widgets.Surface(hero, "card")
  Widgets.SetSurface(hero, "bg.raised", "border.subtle")
  hero.overline = fontString(hero, "overline", "accent")
  hero.overline:SetPoint("TOPLEFT", hero, "TOPLEFT", Theme.space[4], -Theme.space[4])
  hero.title = fontString(hero, "heading", "text.primary")
  hero.title:SetPoint("TOPLEFT", hero.overline, "BOTTOMLEFT", 0, -Theme.space[1])
  hero.caption = fontString(hero, "caption", "text.muted")
  hero.caption:SetPoint("TOPLEFT", hero.title, "BOTTOMLEFT", 0, -2)
  hero.value = fontString(hero, "heading", "success")
  hero.value:SetJustifyH("RIGHT")
  hero.value:SetPoint("RIGHT", hero, "RIGHT", -Theme.space[4], 0)
  view.hero = hero
  view.nodes = fontString(view.area.child, "caption", "text.secondary", true)
  view.nearest = UI.Button:Create(view.area.child, { variant = "secondary", textKey = "ANALYSIS_NEAREST", onClick = function()
    local node, map = Professions.Nodes:Nearest(view.nearestKind)
    if node then ns.Services.Waypoints:Set({ m = map, x = node.x, y = node.y }, L["ANALYSIS_NODE_" .. view.nearestKind:upper()]) end
  end })
  view.Relayout = relayout
  view:SetScript("OnSizeChanged", function() relayout(view) end)
  Widgets.FollowLanguage(view)
  return view
end

local OWNER = "Professions.Analysis"
ProfPage:RegisterView("analysis", {
  create = create,
  onShow = function(view)
    local again = function() Util.SafeCallAs("professions:analysis", relayout, view) end
    ns.Bus:Listen(Professions.Sessions.MESSAGE, again, OWNER)
    ns.Bus:Listen("CRAFTBUDDY_NODES_CHANGED", again, OWNER)
    ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", again, OWNER)
    relayout(view)
  end,
  onHide = function() ns.Bus:UnlistenAll(OWNER) end,
})

for key in pairs(Analysis.KIND) do
  ProfPage:AddTab(key, { id = "analysis", labelKey = "PROFPAGE_TAB_ANALYSIS", view = "analysis" }, "session")
end
