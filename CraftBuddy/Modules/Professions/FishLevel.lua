-- Level up (Fishing page, user request after 0.2.0-test.9; reworked 2026-11-21): where to fish for skill-ups
-- (Logic.LevelWaters over the fishing data). Every water where no fish gets away levels as fast as any other, so the
-- nearest of them come first; then the ones that catch most. A lure counts too (user request 2026-11-21: "I can use a
-- +75 lure"): No lure · +25 · +50 · +75 · +100 (fishLevel.lure; "auto": the strongest lure in the bags), and a water
-- only the lure makes clean says so. Under them: about how many catches a point takes, and the skill at which
-- better waters stop losing fish. A row puts a waypoint on that water's fishing spot nearest to the player.
-- In CraftBuddy's window: listens only while shown.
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
FishLevel.NOTE_GAP = "\n" -- between the notes under the list
local ROW = 40

local function fontString(parent, token, color, wrap)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(wrap == true)
  Widgets.TextColor(fs, color)
  return fs
end

local function M() return Professions.Module end

-- The lure counted: the player's pick, else ("auto") the strongest lure in the bags.
function FishLevel.LureBonus()
  local pick = M().db.fishLevel and M().db.fishLevel.lure
  if type(pick) == "number" then return pick end
  local item = Logic.BestLure(Compat.GetItemCount)
  for _, lure in ipairs(Logic.LURES) do
    if lure.item == item then return lure.bonus end
  end
  return 0
end

-- The fishing spot of a map nearest to the player (world yards), else the first, else the map's middle: x, y (0-100),
-- yards (nil: another continent or no position).
local function spotFor(d, map, pos)
  local Geo = ns.Services.Geo
  local spots = d and Logic.MapSpots(d, map) or {}
  local bx, by, best
  local sameContinent = pos and pos.wx
  for i = 1, #spots - 1, 2 do
    local x, y = spots[i], spots[i + 1]
    local yards
    if sameContinent then
      local c, wx, wy = Geo:ToWorld(map, x / 100, y / 100)
      if c and c == pos.continentID then yards = Geo.Pure.Distance(pos.wx, pos.wy, wx, wy) end
    end
    if bx == nil or (yards and (best == nil or yards < best)) then bx, by, best = x, y, yards end
  end
  if not bx then
    bx, by = 50, 50
    if sameContinent then
      local c, wx, wy = Geo:ToWorld(map, 0.5, 0.5)
      if c and c == pos.continentID then best = Geo.Pure.Distance(pos.wx, pos.wy, wx, wy) end
    end
  end
  return bx, by, best
end

-- The nearest clean water to level at now (Today, the quick menu; 4.0): { area, map, x, y, yards, clean, chance,
-- place }, or nil without fishing data or Fishing.
function FishLevel.Best()
  local d = Where:Data()
  local entry = ns.Services.Player:GetProfession("FISHING")
  local rank = Where:Skill() or (entry and entry.rank) or 0
  if not d then return nil end
  local skill = rank + FishLevel.LureBonus()
  local pos = ns.Services.Position:Get()
  local spots = {}
  local function near(map)
    local x, y, yards = spotFor(d, map, pos)
    spots[map] = { x, y }
    return yards
  end
  local best = Logic.LevelWaters(d.areas, skill, 1, near, rank)[1]
  if not best then return nil end
  best.x, best.y = spots[best.map] and spots[best.map][1] or 50, spots[best.map] and spots[best.map][2] or 50
  best.place = Where:PlaceName(best.area, best.map)
  return best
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
    local w = row.water
    if w then ns.Services.Waypoints:Set({ m = w.map, x = w.x / 100, y = w.y / 100 }, row.title:GetText()) end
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
  local rank = Where:Skill() or 0
  local lure = FishLevel.LureBonus()
  local skill = rank + lure
  local pos = ns.Services.Position:Get()
  local spots = {}
  local function near(map)
    local x, y, yards = spotFor(d, map, pos)
    spots[map] = { x, y }
    return yards
  end
  local waters = d and Logic.LevelWaters(d.areas, skill, FishLevel.ROWS, near, rank) or {}
  local nextAt = d and Logic.NextCleanSkill(d.areas, skill)
  -- 4.0 (ADR-095): the one thing to do now on top, the nearest clean water, with a way there
  local y = 0
  local best = waters[1]
  if best then
    best.x, best.y = spots[best.map] and spots[best.map][1] or 50, spots[best.map] and spots[best.map][2] or 50
    local prof = ns.Data.ProfessionByKey.FISHING
    local cook = Professions.FishCook and Professions.FishCook.NowHint and Professions.FishCook.NowHint()
    local state = best.clean and L.FISHLEVEL_CLEAN or L:F("FISHLEVEL_CHANCE", { chance = math.floor(best.chance) })
    view.now:Bind({
      icon = prof and (Compat.GetSpellIcon(prof.spell) or prof.iconFallback),
      title = L:F("FISHLEVEL_NOW_TITLE", { place = Where:PlaceName(best.area, best.map) }),
      subtitle = cook and (state .. L.LIST_SEPARATOR .. cook) or state,
      distance = best.yards,
      action = { textKey = "ACTION_DIRECTIONS", icon = "waypoint", onClick = function()
        ns.Services.Waypoints:Set({ m = best.map, x = best.x / 100, y = best.y / 100 }, Where:PlaceName(best.area, best.map))
      end },
    })
    view.now:ClearAllPoints()
    view.now:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, 0)
    view.now:SetPoint("RIGHT", view.area.child, "RIGHT", 0, 0)
    view.now:Show()
    y = (view.now:GetHeight() or 0) + Theme.space[4]
  else
    view.now:Hide()
  end
  view.intro:SetWidth(inner)
  UI.Text.Set(view.intro, "FISHLEVEL_INTRO")
  view.intro:ClearAllPoints()
  view.intro:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  y = y + Widgets.TextHeight(view.intro) + Theme.space[3]
  -- the lure: its own row, the skill it makes beside it
  view.lureLabel:ClearAllPoints()
  view.lureLabel:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -(y + (Theme.size.control - 12) / 2))
  view.lure:ClearAllPoints()
  view.lure:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", Widgets.TextWidth(view.lureLabel) + Theme.space[3], -y)
  view.lure:Refresh()
  y = y + Theme.size.control + Theme.space[2]
  view.skill:SetWidth(inner)
  view.skill:SetText(lure > 0 and L:F("FISHLEVEL_SKILL_LURE", { rank = rank, lure = lure, skill = skill })
    or L:F("FISHLEVEL_SKILL", { rank = rank }))
  view.skill:ClearAllPoints()
  view.skill:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  y = y + Widgets.TextHeight(view.skill) + Theme.space[3]
  view.rows = view.rows or {}
  for i, w in ipairs(waters) do
    local row = view.rows[i] or newRow(view)
    view.rows[i] = row
    w.x, w.y = spots[w.map] and spots[w.map][1] or 50, spots[w.map] and spots[w.map][2] or 50
    row.water = w
    row.title:SetText(Where:PlaceName(w.area, w.map))
    row.title:SetWidth(inner - 120)
    local state = w.clean and (w.lure and L.FISHLEVEL_CLEAN_LURE or L.FISHLEVEL_CLEAN)
      or L:F("FISHLEVEL_CHANCE", { chance = math.floor(w.chance) })
    local where = ns.Services.Display.Distance(w.yards) or L.FISHLEVEL_FAR
    row.caption:SetText(state .. L.LIST_SEPARATOR .. where)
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
  local notes = { L:F("FISHLEVEL_PACE", { n = Logic.FishingCatchesPerPoint(rank), rank = rank }) }
  if nextAt then
    notes[#notes + 1] = lure > 0 and L:F("FISHLEVEL_NEXT_LURE", { skill = nextAt, rank = math_max(0, nextAt - lure) })
      or L:F("FISHLEVEL_NEXT", { skill = nextAt })
  end
  view.next:SetText(table.concat(notes, FishLevel.NOTE_GAP))
  y = y + Theme.space[2] + Widgets.TextHeight(view.next)
  view.area:SetContentHeight(y + Theme.space[4])
end

local function create(parent)
  local view = CreateFrame("Frame", nil, parent)
  view.area = UI.ScrollArea:Create(view)
  view.area:SetAllPoints(view)
  view.now = UI.Card:Create(view.area.child, { variant = "highlight", overlineKey = "NOW_OVERLINE" })
  view.now:Hide()
  view.intro = fontString(view.area.child, "body", "text.secondary", true)
  view.lureLabel = fontString(view.area.child, "body", "text.primary")
  UI.Text.Set(view.lureLabel, "FISHLEVEL_LURE")
  view.lure = UI.Segmented:Create(view.area.child, {
    options = {
      { value = 0, textKey = "FISHLEVEL_LURE_NONE" }, { value = 25, text = "+25" }, { value = 50, text = "+50" },
      { value = 75, text = "+75" }, { value = 100, text = "+100" },
    },
    get = function() return FishLevel.LureBonus() end,
    set = function(v)
      ns.DB:Set(M().PATH .. "fishLevel.lure", v)
      relayout(view)
    end,
  })
  UI.Tooltip:Attach(view.lure, "FISHLEVEL_LURE_TIP", "ANCHOR_TOP")
  view.skill = fontString(view.area.child, "caption", "text.secondary", true)
  view.next = fontString(view.area.child, "caption", "text.muted", true)
  view.Relayout = relayout
  Widgets.OnResized(view, function() relayout(view) end)
  Widgets.FollowLanguage(view)
  return view
end

local OWNER = "Professions.FishLevel"
ProfPage:RegisterView("fishlevel", {
  create = create,
  onShow = function(view)
    ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", function() Util.SafeCall(relayout, view) end, OWNER)
    ns.Events:On("BAG_UPDATE_DELAYED", function() Util.SafeCall(relayout, view) end, OWNER) -- a lure bought or used
    relayout(view)
  end,
  onHide = function()
    ns.Bus:UnlistenAll(OWNER)
    ns.Events:OffAll(OWNER)
  end,
})

table.insert(ProfPage.TABS.FISHING, 2, { id = "fishlevel", labelKey = "PROFPAGE_TAB_LEVELUP", view = "fishlevel" })
