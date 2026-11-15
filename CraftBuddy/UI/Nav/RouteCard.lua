-- Route card (docs/22-FEATURE-ROUTES.md §Nav Pill, mockup §3k): a route's steps under the Nav Pill, opened and
-- closed by a click on the pill. "ROUTE · ~7 MIN", then one row per step as a chain
-- (a check behind, the lit current step, the steps to come with their glyph), each with its estimated time, and
-- "Plan again" (Routes:Recalculate). A child of the pill, so it moves, scales and hides with it.
--
-- Built the first time it opens; while open it follows CRAFTBUDDY_ROUTE_CHANGED and CRAFTBUDDY_LANGUAGE_CHANGED, while
-- closed it hears nothing. As wide as its longest step (routeCard to routeCardMax); a step cut even so shows in full in
-- its row's tooltip (user report 2026-11-13: long steps were cut with no way to read them).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Bus = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Bus
local L = ns.L
local UI = ns.UI
local ipairs = ipairs

local RouteCard = {}
UI.RouteCard = RouteCard

local OWNER = "UI.RouteCard"
local HEADER = 16

local card

---------------------------------------------------------------------------
-- Pure (tests/navpill_spec.lua)
---------------------------------------------------------------------------

local Pure = {}
RouteCard.Pure = Pure

-- A step's row: title, sub line, time and state ("done" | "current" | "todo").
function Pure.Row(step, route, final)
  local main = step.main
  local title, sub
  if final then
    title = L.ROUTE_WALK
    local first = step.legs and step.legs[1] or main -- through gates: from where the walk starts, not the last gate
    local from = first.from and first.from.kind ~= "start" and first.from.name
    sub = from and L:F("ROUTE_CARD_SUB", { from = from, to = route.goal.title or "?" }) or (route.goal.title or "?")
  else
    title = main.learn and L.ROUTE_LEARN or L["ROUTE_" .. step.kind:upper()]
    -- the start has no name: "Here" (user report 2026-11-14: "? > Thorium Point")
    local from = main.from.name or (main.from.kind == "start" and L.ROUTE_HERE) or "?"
    sub = L:F("ROUTE_CARD_SUB", { from = from, to = main.to.name or "?" })
  end
  local minutes = ns.Services.Routes.Pure.Minutes(step.seconds)
  local ride = step.kind ~= "walk" and step.kind ~= "fly"
  local time = L:F(ride and "ROUTE_MINUTES_ABOUT" or "ROUTE_MINUTES", { n = minutes })
  local state = step.done and "done" or (step.current and "current") or "todo"
  local glyph = main.learn and UI.NavPill.Pure.GLYPHS.fly or UI.NavPill.Pure.GLYPHS[step.kind]
  return { title = title, sub = sub, time = time, state = state, glyph = glyph }
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------

local function text(parent, font, color)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(font))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  Widgets.TextColor(fs, color)
  return fs
end

local function buildRow(parent)
  local size, space = Theme.size, Theme.space
  local r = CreateFrame("Frame", nil, parent)
  r:SetHeight(size.routeStep)
  r.bg = Widgets.RoundedTexture(r, "BACKGROUND", "control", 0)
  Widgets.Paint(r.bg, "accent.soft")
  r.halo = r:CreateTexture(nil, "BORDER")
  r.halo:SetTexture(Theme.texture("pin"))
  r.halo:SetSize(size.routeMark + 6, size.routeMark + 6)
  Widgets.Paint(r.halo, "accent.soft")
  r.mark = r:CreateTexture(nil, "ARTWORK")
  r.mark:SetTexture(Theme.texture("pin"))
  r.mark:SetSize(size.routeMark, size.routeMark)
  r.mark:SetPoint("TOPLEFT", r, "TOPLEFT", space[2], -space[1] + 1)
  r.halo:SetPoint("CENTER", r.mark, "CENTER", 0, 0)
  r.glyph = r:CreateTexture(nil, "OVERLAY")
  r.glyph:SetSize(10, 10)
  r.glyph:SetPoint("CENTER", r.mark, "CENTER", 0, 0)
  r.rail = r:CreateTexture(nil, "BORDER")
  r.rail:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(r.rail, "border.strong")
  r.rail:SetWidth(1)
  r.rail:SetPoint("TOP", r.mark, "BOTTOM", 0, -2)
  r.rail:SetPoint("BOTTOM", r, "BOTTOM", 0, -space[1] - 1)
  r.time = text(r, "caption", "text.muted")
  r.time:SetJustifyH("RIGHT")
  r.time:SetPoint("TOPRIGHT", r, "TOPRIGHT", -space[2], -space[1] - 1)
  r.title = text(r, "strong", "text.primary")
  r.title:SetPoint("TOPLEFT", r.mark, "TOPRIGHT", space[2] + 2, 1)
  r.title:SetPoint("RIGHT", r.time, "LEFT", -space[2], 0)
  r.sub = text(r, "caption", "text.muted")
  r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -2)
  r.sub:SetPoint("RIGHT", r, "RIGHT", -space[2], 0)
  r:EnableMouse(true)
  UI.Tooltip:Attach(r, function()
    local row = r.row
    if not row then return nil end
    return { { row.title, "text.primary" }, { row.sub, "text.secondary", wrap = true }, { row.time, "text.muted" } }
  end, "ANCHOR_RIGHT")
  return r
end

-- Paints a row for its state: a check on green behind, the glyph on the accent now, the glyph on grey to come.
local function bindRow(r, row)
  r.row = row
  r.title:SetText(row.title)
  r.sub:SetText(row.sub)
  r.time:SetText(row.time)
  local current, done = row.state == "current", row.state == "done"
  r.bg:SetShown(current)
  r.halo:SetShown(current)
  Widgets.Paint(r.mark, done and "success.soft" or current and "accent" or "bg.selected")
  r.glyph:SetTexture(Theme.texture(done and "check" or row.glyph))
  Widgets.Paint(r.glyph, done and "success" or current and "text.onAccent" or "text.secondary")
  Widgets.TextColor(r.title, done and "text.secondary" or "text.primary")
  r:Show()
end

local function build(parent)
  local space = Theme.space
  card = UI.Panel:Create(parent, { variant = "window", classic = "tooltip" })
  card:SetWidth(Theme.size.routeCard)
  card:EnableMouse(true)
  card:Hide()
  card.shadow = Widgets.RoundedTexture(card, "BACKGROUND", "window", 0, -1)
  card.shadow:ClearAllPoints()
  card.shadow:SetPoint("TOPLEFT", card, "TOPLEFT", -space[1], 0)
  card.shadow:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", space[1], -space[2])
  Widgets.Paint(card.shadow, "shadow")

  card.header = text(card, "overline", "text.muted")
  card.header:SetPoint("TOPLEFT", card, "TOPLEFT", space[3], -space[3])
  card.line = Widgets.Line(card, "ARTWORK", "border.subtle")
  card.line:SetPoint("LEFT", card.header, "RIGHT", space[2], 0)
  card.line:SetPoint("RIGHT", card, "RIGHT", -space[3], 0)

  card.note = card:CreateFontString(nil, "OVERLAY")
  card.note:SetFontObject(Theme.font("caption"))
  card.note:SetJustifyH("LEFT")
  card.note:SetWordWrap(true)
  Widgets.TextColor(card.note, "text.muted")
  card.note:SetWidth(Theme.size.routeCard - 2 * space[3])

  card.again = UI.Button:Create(card, { variant = "ghost", textKey = "ROUTE_CARD_AGAIN",
    onClick = function() Util.SafeCallAs("routecard:again", ns.Services.Routes.Recalculate, ns.Services.Routes) end })
  card.again:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -space[2], space[2])
  card.rows = {}
end

-- Fills the card from the route; closes it when there is none.
local function render()
  if not card then return end
  local route = ns.Services.Routes:Get()
  if not route then return RouteCard:Hide() end
  local space, size = Theme.space, Theme.size
  local Routes = ns.Services.Routes.Pure
  local steps = Routes.Steps(route)
  card.header:SetText(Util.Upper(L:F("ROUTE_CARD_TITLE", { time = L:F("ROUTE_MINUTES_ABOUT", {
    n = Routes.Minutes(route.seconds) }) })))
  local y = -space[3] - HEADER - space[1]
  for i, step in ipairs(steps) do
    local r = card.rows[i] or buildRow(card)
    card.rows[i] = r
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", card, "TOPLEFT", space[1], y)
    r:SetPoint("TOPRIGHT", card, "TOPRIGHT", -space[1], y)
    bindRow(r, Pure.Row(step, route, i == #steps and step.kind == "walk"))
    r.rail:SetShown(i < #steps)
    y = y - size.routeStep
  end
  for i = #steps + 1, #card.rows do card.rows[i]:Hide() end
  -- as wide as the longest step: its title and time, or its line under, plus what sits around them
  local widest = 0
  for i = 1, #steps do
    local r = card.rows[i]
    widest = math.max(widest, Widgets.TextWidth(r.title) + space[2] + Widgets.TextWidth(r.time), Widgets.TextWidth(r.sub))
  end
  local around = 2 * space[1] + space[2] + size.routeMark + space[2] + 2 + space[2]
  card:SetWidth(math.max(size.routeCard, math.min(size.routeCardMax, widest + around)))
  card.note:SetWidth(card:GetWidth() - 2 * space[3])
  card.note:SetShown(route.noFlights == true)
  if route.noFlights then
    card.note:SetText(L.ROUTE_NO_FLIGHTS)
    card.note:ClearAllPoints()
    card.note:SetPoint("TOPLEFT", card, "TOPLEFT", space[3], y - space[1])
    y = y - space[1] - Widgets.TextHeight(card.note)
  end
  card:SetHeight(-y + space[1] + card.again:GetHeight() + space[2])
end

local function refresh() Util.SafeCallAs("routecard:render", render) end

function RouteCard:Show(anchor)
  if not card then build(anchor) end
  card:ClearAllPoints()
  card:SetPoint("TOP", anchor, "BOTTOM", 0, -Theme.space[2])
  Bus:Listen("CRAFTBUDDY_ROUTE_CHANGED", refresh, OWNER)
  Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", refresh, OWNER)
  card:Show()
  render()
end

function RouteCard:Hide()
  if not (card and card:IsShown()) then return end
  Bus:UnlistenAll(OWNER)
  card:Hide()
end

function RouteCard:Toggle(anchor)
  if self:IsShown() then self:Hide() else self:Show(anchor) end
end

function RouteCard:IsShown()
  return card ~= nil and card:IsShown() == true
end

-- The frame, nil before it first opened (tests).
function RouteCard:GetFrame()
  return card
end
