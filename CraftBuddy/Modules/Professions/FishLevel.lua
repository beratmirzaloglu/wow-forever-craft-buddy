-- Level up (Fishing page, user request after 0.2.0-test.9): where to fish for skill-ups at your skill
-- (Logic.LevelWaters over the fishing data): the waters where no fish gets away first, the highest first, then the
-- ones that catch most; when the next, better waters stop losing fish. A row puts a waypoint on that water's
-- nearest fishing spot. In CraftBuddy's window: listens only while shown.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, math_max = ipairs, math.max

local Professions = ns.Modules.Professions
local Logic, ProfPage, Where = Professions.Logic, Professions.ProfPage, Professions.Where

local FishLevel = {}
Professions.FishLevel = FishLevel
FishLevel.ROWS = 8
local ROW = 40

local function fontString(parent, token, color, wrap)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(wrap == true)
  Widgets.TextColor(fs, color)
  return fs
end

local function newRow(view)
  local row = CreateFrame("Button", nil, view.area.child)
  row:SetHeight(ROW)
  row.bg = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  Widgets.PaintOrHide(row.bg, nil)
  row.dot = row:CreateTexture(nil, "ARTWORK")
  row.dot:SetTexture(Theme.texture("pin"))
  row.dot:SetSize(10, 10)
  row.dot:SetPoint("LEFT", row, "LEFT", Theme.space[3], 0)
  row.title = fontString(row, "body", "text.primary")
  row.title:SetPoint("TOPLEFT", row, "TOPLEFT", Theme.space[3] + 10 + Theme.space[3], -4)
  row.caption = fontString(row, "caption", "text.muted")
  row.caption:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
  row.go = fontString(row, "caption", "accent")
  row.go:SetJustifyH("RIGHT")
  row.go:SetPoint("RIGHT", row, "RIGHT", -Theme.space[3], 0)
  row:SetScript("OnEnter", function() Widgets.PaintOrHide(row.bg, "bg.hover") end)
  row:SetScript("OnLeave", function() Widgets.PaintOrHide(row.bg, nil) end)
  row:SetScript("OnClick", function()
    if row.water then
      local d = Where:Data()
      local spots = d and Logic.MapSpots(d, row.water.map)
      local x, y = Logic.NearestSpot(spots or {}, nil, nil)
      ns.Services.Waypoints:Set({ m = row.water.map, x = (x or 50) / 100, y = (y or 50) / 100 }, row.title:GetText())
    end
  end)
  view.area:Wheel(row)
  return row
end

local function relayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = 560 end
  local inner = width - Theme.space[2]
  view.area.child:SetWidth(inner)
  local d = Where:Data()
  local skill = Where:Skill() or 0
  local pos = ns.Services.Position:Get()
  local function near(map)
    if not (pos and pos.wx) then return nil end
    local c, wx, wy = ns.Services.Geo:ToWorld(map, 0.5, 0.5)
    if not c or c ~= pos.continentID then return nil end
    return ns.Services.Geo.Pure.Distance(pos.wx, pos.wy, wx, wy)
  end
  local waters = d and Logic.LevelWaters(d.areas, skill, FishLevel.ROWS, near) or {}
  local nextAt = d and Logic.NextCleanSkill(d.areas, skill)
  view.intro:SetWidth(inner)
  UI.Text.Set(view.intro, "FISHLEVEL_INTRO", { skill = skill })
  view.intro:ClearAllPoints()
  view.intro:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, 0)
  local y = Widgets.TextHeight(view.intro) + Theme.space[3]
  view.rows = view.rows or {}
  for i, w in ipairs(waters) do
    local row = view.rows[i] or newRow(view)
    view.rows[i] = row
    row.water = w
    row.title:SetText(Where:PlaceName(w.area, w.map))
    row.title:SetWidth(inner - 120)
    row.caption:SetText(w.clean and L.FISHLEVEL_CLEAN or L:F("FISHLEVEL_CHANCE", { chance = math.floor(w.chance) }))
    Widgets.Paint(row.dot, w.clean and "success" or "warning")
    row.go:SetText(L.FISHLEVEL_GO)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
    row:SetPoint("RIGHT", view.area.child, "RIGHT", 0, 0)
    row:Show()
    y = y + ROW + 2
  end
  for i = #waters + 1, #view.rows do view.rows[i]:Hide() end
  view.next:SetWidth(inner)
  view.next:ClearAllPoints()
  view.next:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -(y + Theme.space[2]))
  view.next:SetText(nextAt and L:F("FISHLEVEL_NEXT", { skill = nextAt }) or "")
  y = y + Theme.space[2] + Widgets.TextHeight(view.next)
  view.area:SetContentHeight(y + Theme.space[4])
end

local function create(parent)
  local view = CreateFrame("Frame", nil, parent)
  view.area = UI.ScrollArea:Create(view)
  view.area:SetAllPoints(view)
  view.intro = fontString(view.area.child, "body", "text.secondary", true)
  view.next = fontString(view.area.child, "caption", "text.muted", true)
  view.Relayout = relayout
  view:SetScript("OnSizeChanged", function() relayout(view) end)
  Widgets.FollowLanguage(view)
  return view
end

local OWNER = "Professions.FishLevel"
ProfPage:RegisterView("fishlevel", {
  create = create,
  onShow = function(view)
    ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", function() Util.SafeCall(relayout, view) end, OWNER)
    relayout(view)
  end,
  onHide = function() ns.Bus:UnlistenAll(OWNER) end,
})

table.insert(ProfPage.TABS.FISHING, 2, { id = "fishlevel", labelKey = "PROFPAGE_TAB_LEVELUP", view = "fishlevel" })
