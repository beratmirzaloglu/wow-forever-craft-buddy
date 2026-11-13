-- Missing recipes (docs/24 §Eksik tarifler, user request 2026-11-13): a page under the professions in the sidebar
-- with every recipe of a profession the character can still learn, where to get it and a GPS button to go there.
--
--   Missing recipes                                         [Tailoring ▾]
--   What you can still learn, and where                     [ ] Only what I can learn now
--   All 42   Trainer 18   Vendor 9   Drop 12   Quest 3
--   ─────────────────────────────────────────────────────────────────────
--   [icon] Heavy Linen Gloves                    Skill 85    [⌖]
--          Vendor · Kaita Deepforge · Stormwind City
--   [icon] Pattern: Red Woolen Bag               Skill 115   [⌖]
--          Drop · Defias Pillager · Westfall
--
-- The recipes are the profession's in Data/Recipes; what the character knows is what CraftBuddy saw in the
-- profession window (Services/Characters); where each one comes from is Data/Recipes/Sources.lua (QuestieDB) and the
-- vendors seen in game (RecipeVendors.lua: Forever's own, Merchant's Favor among them). A trainer recipe goes to the
-- nearest trainer of that profession on this continent. The GPS button sets a CraftBuddy waypoint, which becomes a
-- route when that is quicker (Services/Routes). Nothing listens while the page is hidden.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type, tostring = ipairs, pairs, type, tostring

local Professions = ns.Modules.Professions
local Logic = Professions.Logic
local Missing = {}
Professions.Missing = Missing

Missing.PAGE = "Missing"
Missing.ROW = 44
Missing.ICON = 28
Missing.NOTE_GAP = "\n" -- between two notes over the list
local OWNER = "Professions.Missing"

local page -- the built page
local sources -- Data/Recipes/Sources.lua, decoded on first use

local function M() return Professions.Module end
local function db() return M().db.missing end

function Missing:Sources()
  if sources == nil then
    sources = type(ns.Data.LoadRecipeSources) == "function" and ns.Data.LoadRecipeSources() or false
  end
  return sources or nil
end

-- The character's professions that have recipes, in sidebar order: { { key, line, rank } }.
function Missing.Professions()
  local out = {}
  for _, p in ipairs(ns.Services.Player:GetProfessions()) do
    local prof = ns.Data.ProfessionByKey[p.key]
    if prof and #M():RecipesFor(prof.skillLine) > 0 then
      out[#out + 1] = { key = p.key, line = prof.skillLine, rank = p.rank }
    end
  end
  return out
end

local function chosen()
  local list = Missing.Professions()
  for _, p in ipairs(list) do
    if p.key == db().line then return p, list end
  end
  return list[1], list
end

-- The recipe's name and icon: what it makes, else its spell.
local function recipeLook(r)
  local name, icon
  if r.item then
    local n, _, i = Compat.GetItemDisplay(r.item)
    name, icon = n, i
    if not n then Compat.RequestItem(r.item) end
  end
  return Compat.GetSpellName(r.spell) or name or ("#" .. tostring(r.spell)), icon or Compat.GetSpellIcon(r.spell)
end

-- The place a row's button goes to: the nearest trainer on this continent for a trainer recipe, else the first
-- place with a spot (a world drop has none).
function Missing.Target(e, pos)
  local best, bestDist
  for _, p in ipairs(e.places) do
    if p.m and p.x then
      if p.kind ~= "trainer" then return p end
      local c, wx, wy = ns.Services.Geo:ToWorld(p.m, p.x / 100, p.y / 100)
      if c and pos and pos.continentID == c and pos.wx then
        local d = (wx - pos.wx) ^ 2 + (wy - pos.wy) ^ 2
        if not bestDist or d < bestDist then best, bestDist = p, d end
      elseif not best then
        best = p
      end
    end
  end
  return best
end

local function zoneName(p)
  return p.dungeon or (p.m and Compat.GetMapName(p.m)) or "?"
end

-- "Vendor · Kaita Deepforge · Stormwind City", "World drop · 34 creatures", "Trainer · Elwynn Forest" ...
function Missing.SourceLine(e, target)
  if e.kind == "drop" and not target and e.world then return L:F("MISSING_WORLD_DROP", { n = e.world }) end
  if not target then return L["MISSING_KIND_" .. e.kind:upper()] end
  local key = "MISSING_LINE_" .. target.kind:upper()
  local what = target.kind == "quest" and target.title or target.name
  local line = L:F(key, { name = what or "?", zone = zoneName(target) })
  if target.seen and target.costs and target.costs[1] then
    line = L:F("MISSING_LINE_COST", { text = line,
      cost = L:F("MISSING_COST", { n = Util.FormatNumber(target.costs[1].amount), currency = target.costs[1].name }) })
  end
  return line
end

-- Every place of a recipe, for its hover.
local function tipLines(e)
  local lines = { { (recipeLook(e.recipe)), "text.primary" } }
  lines[#lines + 1] = { L:F("MISSING_SKILL", { n = e.skill }), e.now and "success" or "text.secondary" }
  for i, p in ipairs(e.places) do
    if i > 8 then
      lines[#lines + 1] = { L:F("MISSING_MORE", { n = #e.places - 8 }), "text.muted" }
      break
    end
    lines[#lines + 1] = { Missing.SourceLine(e, p), "text.secondary" }
  end
  if e.world then lines[#lines + 1] = { L:F("MISSING_WORLD_DROP", { n = e.world }), "text.secondary" } end
  lines[#lines + 1] = { L.MISSING_TIP_GO, "text.muted" }
  return lines
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

local function fontString(parent, token, color, wrap)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(wrap == true)
  Widgets.TextColor(fs, color)
  return fs
end

local function go(e)
  local p = Missing.Target(e, ns.Services.Position:Get())
  if not p then return end
  local name = recipeLook(e.recipe)
  ns.Services.Waypoints:Set({ m = p.m, x = p.x / 100, y = p.y / 100 },
    L:F("MISSING_WAYPOINT", { recipe = name, place = p.kind == "quest" and p.name or (p.name or zoneName(p)) }))
end

local function newRow(view)
  local row = CreateFrame("Button", nil, view.area.child)
  row:SetHeight(Missing.ROW)
  row.bg = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  Widgets.PaintOrHide(row.bg, nil)
  row.icon = Widgets.IconTile(row, Missing.ICON)
  row.icon:SetPoint("LEFT", row, "LEFT", Theme.space[2], 0)
  row.go = UI.IconButton:Create(row, { icon = "target", tooltipKey = "MISSING_GO",
    onClick = function() if row.entry then Util.SafeCallAs("professions:missing", go, row.entry) end end })
  row.go:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
  row.skill = fontString(row, "numeric", "text.secondary")
  row.skill:SetJustifyH("RIGHT")
  row.skill:SetPoint("RIGHT", row.go, "LEFT", -Theme.space[3], 0)
  row.title = fontString(row, "body", "text.primary")
  row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", Theme.space[3], 0)
  row.title:SetPoint("RIGHT", row.skill, "LEFT", -Theme.space[3], 0)
  row.caption = fontString(row, "caption", "text.muted")
  row.caption:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
  row.caption:SetPoint("RIGHT", row.skill, "LEFT", -Theme.space[3], 0)
  row:SetScript("OnEnter", function() Widgets.PaintOrHide(row.bg, "bg.hover") end)
  row:SetScript("OnLeave", function() Widgets.PaintOrHide(row.bg, nil) end)
  row:RegisterForClicks("LeftButtonUp")
  row:SetScript("OnClick", function() if row.entry then Util.SafeCallAs("professions:missing", go, row.entry) end end)
  UI.Tooltip:Attach(row, function() return row.entry and tipLines(row.entry) end)
  view.area:Wheel(row)
  return row
end

local function bindRow(row, e)
  row.entry = e
  local name, icon = recipeLook(e.recipe)
  row.icon:SetIcon(icon)
  row.title:SetText(name)
  Widgets.TextColor(row.title, e.now and "text.primary" or "text.secondary")
  local target = Missing.Target(e, ns.Services.Position:Get())
  row.caption:SetText(Missing.SourceLine(e, target))
  row.skill:SetText(L:F("MISSING_SKILL", { n = e.skill }))
  Widgets.TextColor(row.skill, e.now and "success" or "text.muted")
  row.go:SetEnabled(target ~= nil)
end

-- Fills the page for the profession, tab and switch chosen.
function Missing:Refresh()
  if not page then return end
  local p, list = chosen()
  local options = {}
  for i, prof in ipairs(list) do options[i] = { value = prof.key, text = L:Term("PROF_" .. prof.key) } end
  page.profession:SetOptions(options)
  page.profession:Refresh()
  page.only:Refresh()
  local entries, counts = {}, { all = 0, trainer = 0, vendor = 0, drop = 0, quest = 0 }
  local known
  if p then
    known = ns.Services.Characters:KnownSet(p.line)
    entries, counts = Logic.MissingRecipes({ rows = M():RecipesFor(p.line), known = known, rank = p.rank, line = p.line,
      faction = ns.Services.Player:GetFactionCode(), sources = self:Sources(),
      seen = Professions.RecipeVendors:Store() })
  end
  for _, kind in ipairs({ "all", "trainer", "vendor", "drop", "quest" }) do page.tabs:SetCount(kind, counts[kind]) end
  page.tabs:Refresh()
  local shown = Logic.MissingFilter(entries, db().kind, db().onlyNow)

  local width = (page:GetWidth() or 0) - 2 * Theme.space[2]
  page.area.child:SetWidth(math.max(1, width))
  local y = 0
  -- what this list cannot tell yet
  local notes = {}
  if not p then
    notes[#notes + 1] = L.MISSING_NO_PROFESSION
  elseif not known then
    notes[#notes + 1] = L:F("MISSING_OPEN_WINDOW", { profession = L:Term("PROF_" .. p.key) })
  end
  if not (M().db.recipeVendors and M().db.recipeVendors.enabled) then notes[#notes + 1] = L.MISSING_VENDORS_OFF end
  local text = table.concat(notes, Missing.NOTE_GAP)
  page.note:SetText(text)
  page.note:SetShown(#notes > 0)
  page.vendorsOn:SetShown(not (M().db.recipeVendors and M().db.recipeVendors.enabled))
  if #notes > 0 then
    page.note:ClearAllPoints()
    page.note:SetPoint("TOPLEFT", page.area.child, "TOPLEFT", Theme.space[2], -y)
    page.note:SetPoint("RIGHT", page.area.child, "RIGHT", -Theme.space[2], 0)
    y = y + Widgets.TextHeight(page.note) + Theme.space[2]
    if page.vendorsOn:IsShown() then
      page.vendorsOn:ClearAllPoints()
      page.vendorsOn:SetPoint("TOPLEFT", page.area.child, "TOPLEFT", Theme.space[2], -y)
      y = y + Theme.size.control + Theme.space[3]
    end
  end

  page.rows = page.rows or {}
  for i, e in ipairs(shown) do
    local row = page.rows[i] or newRow(page)
    page.rows[i] = row
    bindRow(row, e)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", page.area.child, "TOPLEFT", 0, -y)
    row:SetPoint("RIGHT", page.area.child, "RIGHT", 0, 0)
    row:Show()
    y = y + Missing.ROW + 2
  end
  for i = #shown + 1, #page.rows do page.rows[i]:Hide() end
  page.empty:SetShown(p ~= nil and #shown == 0)
  if page.empty:IsShown() then
    page.empty:ClearAllPoints()
    page.empty:SetPoint("TOPLEFT", page.area.child, "TOPLEFT", Theme.space[2], -y)
    page.empty:SetPoint("RIGHT", page.area.child, "RIGHT", -Theme.space[2], 0)
    page.empty:SetText(counts.all == 0 and L.MISSING_NONE or L.MISSING_NONE_HERE)
    y = y + Widgets.TextHeight(page.empty)
  end
  page.area:SetContentHeight(y)
  page.shown = shown
end

local function schedule()
  if page and not page.pending then
    page.pending = true
    C_Timer.After(0, function()
      page.pending = false
      Util.SafeCallAs("professions:missing", Missing.Refresh, Missing)
    end)
  end
end
Missing.Schedule = schedule

local function build(parent)
  local space = Theme.space
  page = CreateFrame("Frame", nil, parent)
  page.title = fontString(page, "title", "text.primary")
  page.title:SetPoint("TOPLEFT", page, "TOPLEFT", space[2], -space[2])
  UI.Text.Set(page.title, "MISSING_TITLE")
  page.subtitle = fontString(page, "caption", "text.secondary")
  page.subtitle:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -space[1])
  UI.Text.Set(page.subtitle, "MISSING_SUBTITLE")
  page.profession = UI.Dropdown:Create(page, { options = {},
    get = function() local p = chosen() return p and p.key end,
    set = function(key) db().line = key; schedule() end })
  page.profession:SetPoint("TOPRIGHT", page, "TOPRIGHT", -space[2], -space[2])
  page.only = UI.Toggle:Create(page, { labelKey = "MISSING_ONLY_NOW",
    get = function() return db().onlyNow == true end, set = function(v) db().onlyNow = v; schedule() end })
  page.only:SetPoint("TOPRIGHT", page.profession, "BOTTOMRIGHT", 0, -space[2])
  page.tabs = UI.Tabs:Create(page, { line = true,
    tabs = {
      { value = "all", textKey = "MISSING_TAB_ALL" }, { value = "trainer", textKey = "MISSING_KIND_TRAINER" },
      { value = "vendor", textKey = "MISSING_KIND_VENDOR" }, { value = "drop", textKey = "MISSING_KIND_DROP" },
      { value = "quest", textKey = "MISSING_KIND_QUEST" },
    },
    get = function() return db().kind or "all" end, set = function(v) db().kind = v; schedule() end })
  page.tabs:SetPoint("TOPLEFT", page.subtitle, "BOTTOMLEFT", 0, -(space[4] + space[2]))
  page.tabs:SetPoint("RIGHT", page, "RIGHT", -space[2], 0)
  page.area = UI.ScrollArea:Create(page)
  page.area:SetPoint("TOPLEFT", page.tabs, "BOTTOMLEFT", -space[2], -space[3])
  page.area:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
  page.note = fontString(page.area.child, "caption", "text.secondary", true)
  page.vendorsOn = UI.Button:Create(page.area.child, { variant = "secondary", textKey = "MISSING_VENDORS_TURN_ON",
    onClick = function() ns.DB:Set(M().PATH .. "recipeVendors.enabled", true) end })
  page.empty = fontString(page.area.child, "body", "text.muted", true)
  page:SetScript("OnSizeChanged", schedule)
  Widgets.FollowLanguage(page)
  page.Relayout = function() schedule() end
  return page
end

local function onShow()
  ns.Services.Characters:Use(OWNER)
  local function again() schedule() end
  ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", again, OWNER)
  ns.Bus:Listen(ns.Services.Characters.MESSAGE, again, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_RECIPE_VENDORS_CHANGED", again, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", again, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", again, OWNER)
  ns.Events:On("ITEM_DATA_LOAD_RESULT", again, OWNER)
  schedule()
end

local function onHide()
  ns.Services.Characters:Release(OWNER)
  ns.Bus:UnlistenAll(OWNER)
  ns.Events:OffAll(OWNER)
end

UI.MainFrame:RegisterPage(Missing.PAGE, { create = build, onShow = onShow, onHide = onHide })

function Missing:GetPage() return page end
