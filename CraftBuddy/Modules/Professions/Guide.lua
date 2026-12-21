-- The skill-up guide (P21-4, docs/24-FEATURE-PROFESSIONS.md §Beceri rehberi): while a profession window is open,
-- a small window beside it names the known recipes that give a skill point for the least gold now (Logic.SkillUpPlan:
-- the recipe's colour, its reagents at the price setting, what the bags hold).
--
--   ┌ CraftBuddy · Cheapest skill-ups ─ 120/150 [×] ┐
--   │ [◆] Bronze Tube              45s / point │   name in the recipe's colour
--   │ [◆] Copper Modulator         1g / point  │
--   │ ROUTE TO 150 · ≈ 4g 20s                  │   P21-4b: the whole way to the cap (guide.route),
--   │ [◆] Bronze Tube         120–135 · 18×    │   one row per recipe, a trainer's recipe marked;
--   │ [◆] Standard Scope      135–150 · 21×    │   the tooltip lists the step's reagents
--   └──────────────────────────────────────────┘
--
-- Over the list (P35, ADR-068), tabs: All · ● orange · ● yellow · ● green (each with how many recipes of that colour
-- give points; one keeps the cheapest of that colour) · ↑ Upgrades: what the profession makes (known recipes, and
-- the ones a trainer teaches now) that the chosen upgrade source (Services/Upgrades: Pawn or
-- ForeverGear) calls better than the character's gear. Any row whose item is such an upgrade has a green arrow on
-- its icon. The tab is kept (modules.Professions.guide.filter); answers are asked once per item and open window,
-- again when the gear, the level or the source changes, and a source that cannot tell yet is asked again
-- (Guide.RETRY, at most Guide.RETRIES times).
--
-- A click on a row (P37) shows its recipe in the profession window's list: Compat.OpenRecipe, the client's own
-- request (C_TradeSkillUI.OpenRecipe); the window selects it and scrolls to it. A drag from the row still moves
-- the guide and opens nothing. Rows light up under the mouse only when they can open something.
--
-- On First Aid a switch under the tabs, "Only bandages" (craft.bandagesOnly, the page's Path has it too), leaves the
-- potions and antidotes out of the list, the counts and the route.
--
-- Only the profession window's opening is heard while the guide is on; while it is open its list and the bags
-- are, gathered into one read per Guide.DELAY. It follows the window itself too (HookScript on its OnShow and OnHide,
-- nothing replaced): Forever's ProfessionsFrame has a book page a profession stays open behind, so TRADE_SKILL_SHOW /
-- TRADE_SKILL_CLOSE do not always come (V135). The guide does not hide for the book page: players keep it (or an
-- addon's page) in front while a profession is open (3.4.1 hid it there and it never showed for them). × hides it
-- until the window shows again, TRADE_SKILL_SHOW comes or the profession changes. It sits past the window's side
-- tabs, at HIGH, so nothing covers it and it covers no tab.
-- The player drags it anywhere (UI.Movable, modules.Professions.guidePlace); until then, and after Reset position,
-- it stays beside the profession window. Not in the layout mode: its place follows another window. The route is worked out again only when the skill, the profession
-- or the known recipes change. Nothing is crafted, bought or learned.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs = ipairs

local Professions = ns.Modules.Professions
local Logic = Professions.Logic

local Guide = {}
Professions.Guide = Guide

local NAME = "CraftBuddySkillGuide"
local OWNER, OPEN_OWNER = "Professions.Guide", "Professions.Guide.open"
Guide.DELAY = 0.3
Guide.WINDOWS = { "ProfessionsFrame", "TradeSkillFrame" } -- the client's profession window, whichever it has
Guide.DEFAULT_PLACE = { point = "CENTER", relPoint = "CENTER", x = 360, y = 80 }

local frame
local watching, open, pending = false, false, false
local dismissed, dismissedLine, shownLine = false, nil, nil -- × and the profession it was pressed on
local hooked = {} -- profession windows the guide follows
local close, opened, dismiss -- below
local plan = {}
local guessed = {} -- reagents whose cost is an estimate (Prices:Guide), per update
local route, routeKey -- the route shown (Logic.RoutePlan) and what it was worked out for
local routeTarget

Guide.RETRY, Guide.RETRIES = 1, 5 -- seconds, times: asks again for items an upgrade source could not tell yet

-- The Upgrades tab (Logic.UpgradePlan): the rows shown, how many there are, how many are not known yet, how many the
-- "only my level" switch left out, the source.
local ups, upTotal, upPending, upTooHigh, upSource = {}, 0, 0, 0, nil
local upItems = {} -- itemID -> true: an upgrade, the arrow on any row
local answers, requested, retries = {}, {}, 0 -- per open window: "source:itemID" -> answer; items asked of the client
local gearOf = {} -- itemID -> whether it is worn (an item's slot never changes)
local counts = { optimal = 0, medium = 0, easy = 0 } -- recipes worth a craft per colour (Logic.ColorCounts)

local function M() return Professions.Module end

local function on()
  local m = M()
  return m:IsEnabled() and m.db.guide.enabled == true and not ns.Integrations:IsSafeMode()
end

-- The tab shown: the kept one, "all" for anything else.
local function filterNow()
  local f = M().db.guide.filter
  for _, v in ipairs(Logic.GUIDE_FILTERS) do
    if v == f then return f end
  end
  return "all"
end
Guide.Filter = filterNow

local function sourceName()
  return upSource and ns.Services.Upgrades:Name(upSource) or nil
end

-- The line a tooltip gets for an item that is an upgrade, or nil.
function Guide.UpgradeLine(itemID)
  if not (itemID and upItems[itemID]) then return nil end
  return { L:F("GUIDE_UPGRADE_TIP", { source = sourceName() or "" }), "gear.up" }
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------

local function fontString(parent, token, color, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  Widgets.TextColor(fs, color)
  return fs
end

-- The green arrow on a row's icon: its item is an upgrade.
local function newArrow(tile)
  local arrow = tile:CreateTexture(nil, "OVERLAY", nil, 2)
  arrow:SetTexture(Theme.texture("upgrade"))
  Widgets.Paint(arrow, "gear.up")
  arrow:SetSize(Theme.size.guideArrow, Theme.size.guideArrow)
  arrow:SetPoint("TOPLEFT", tile, "TOPLEFT", -Theme.space[1] / 2, Theme.space[1] / 2)
  arrow:Hide()
  return arrow
end

-- The recipe a row shows in the profession window when clicked, or nil.
local function recipeOf(row)
  local r = (row.entry and row.entry.recipe) or (row.step and row.step.recipe) or (row.up and row.up.recipe)
  return r and type(r.spell) == "number" and r or nil
end

local live = {} -- the open window's recipes (Compat.GetTradeSkillRecipes), read by Update; for a click
local recipeName -- below

-- The client's recipe ID for a guide recipe (pure but for the name): its own when the window lists it, else the
-- window's recipe of the same name or product. The data's spell is not always the client's ID (on Forever a click
-- showed the recipe on Enchanting, not on Tailoring, First Aid or Cooking: 2026-11-13).
function Guide.ClientRecipeID(recipe, recipes)
  for _, r in ipairs(recipes) do if r.spell == recipe.spell then return r.spell end end
  local name = recipe.name or recipeName(recipe)
  for _, r in ipairs(recipes) do if r.spell and r.name == name then return r.spell end end
  if recipe.item then
    for _, r in ipairs(recipes) do if r.spell and r.item == recipe.item then return r.spell end end
  end
  return recipe.spell
end

Guide.SELECT_CHECK = 0.3 -- seconds: then a recipe the client's request did not pick is picked in the list

-- Shows a recipe in the profession window's list (P37): the client's own request first (OpenRecipe); when the
-- window has not picked it a moment later, its recipe list is asked to (Compat.SelectRecipe).
function Guide.Open(recipe)
  local id = Guide.ClientRecipeID(recipe, live)
  local asked = Compat.OpenRecipe(id)
  C_Timer.After(Guide.SELECT_CHECK, function()
    if Compat.GetSelectedRecipe() ~= id then Util.SafeCallAs("professions:guide", Compat.SelectRecipe, id) end
  end)
  return asked
end

-- The tooltip's last line when a click shows the recipe in the profession window, or nil.
function Guide.OpenLine(recipe)
  if not (recipe and type(recipe.spell) == "number" and Compat.CanOpenRecipe()) then return nil end
  return { L.GUIDE_TIP_OPEN, "text.muted" }
end

-- A click (not the end of a drag) shows the row's recipe; the row lights up while it can.
local function clickable(row)
  row.hover = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  row.hover:ClearAllPoints()
  row.hover:SetPoint("TOPLEFT", row, "TOPLEFT", -Theme.space[1], 0)
  row.hover:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", Theme.space[1], 0)
  Widgets.PaintOrHide(row.hover, nil)
  row:HookScript("OnEnter", function()
    Widgets.PaintOrHide(row.hover, (recipeOf(row) and Compat.CanOpenRecipe()) and "bg.hover" or nil)
  end)
  row:HookScript("OnLeave", function() Widgets.PaintOrHide(row.hover, nil) end)
  row:HookScript("OnDragStart", function() row.dragged = true end)
  row:SetScript("OnMouseDown", function() row.dragged = false end)
  row:SetScript("OnMouseUp", function(_, button)
    if button ~= "LeftButton" or row.dragged then return end
    local recipe = recipeOf(row)
    if recipe then Util.SafeCallAs("professions:guide", Guide.Open, recipe) end
  end)
end

-- A row of the window: an icon (with the upgrade arrow), the name and a text on the right (row[right]), the tooltip
-- from tip(row); it drags the window too, and a click shows its recipe in the profession window. Kept in store[i].
local function listRow(store, i, right, tip)
  local row = CreateFrame("Frame", nil, frame)
  row:SetHeight(Theme.size.rowCompact)
  row.icon = Widgets.IconTile(row, Theme.icon.category)
  row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
  row.arrow = newArrow(row.icon)
  row[right] = fontString(row, "numeric", "text.secondary", "RIGHT")
  row[right]:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  row.name = fontString(row, "body", "text.primary")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", Theme.space[2], 0)
  row.name:SetPoint("RIGHT", row[right], "LEFT", -Theme.space[2], 0)
  row:EnableMouse(true)
  frame:AddDragHandle(row)
  clickable(row)
  UI.Tooltip:Attach(row, function() return tip(row) end, "ANCHOR_RIGHT")
  store[i] = row
  return row
end

-- A cheapest skill-up's tooltip.
function Guide.EntryLines(e)
  local lines = { { e.recipe.name or "?", "skill." .. e.recipe.difficulty } }
  lines[#lines + 1] = Guide.UpgradeLine(e.recipe.item)
  lines[#lines + 1] = { L:F("GUIDE_TIP_CHANCE", { chance = L:F("VALUE_PERCENT", { value = math.floor(e.chance * 100 + 0.5) }) }), "text.secondary" }
  lines[#lines + 1] = { L:F("GUIDE_TIP_COST", { value = Compat.CoinText(e.cost) }), "text.secondary" }
  if (e.back or 0) > 0 then lines[#lines + 1] = { L:F("GUIDE_TIP_BACK", { value = Compat.CoinText(e.back) }), "text.secondary" } end
  if e.unknown then lines[#lines + 1] = { L.GUIDE_TIP_UNKNOWN, "warning" } end
  if e.estimated then lines[#lines + 1] = { L.GUIDE_TIP_ESTIMATE, "warning" } end
  lines[#lines + 1] = { L:P("GUIDE_TIP_CAN_MAKE", e.canMake), e.canMake > 0 and "success" or "text.muted" }
  lines[#lines + 1] = Guide.OpenLine(e.recipe)
  return lines
end

local function newRow(i)
  return listRow(frame.rows, i, "cost", function(row) return row.entry and Guide.EntryLines(row.entry) or nil end)
end

-- A recipe's name: the client's spell name, else its item's, else its number.
function recipeName(r)
  return Compat.GetSpellName(r.spell) or (r.item and Compat.GetItemDisplay(r.item)) or ("#" .. tostring(r.spell))
end
Guide.RecipeName = recipeName

local function itemName(id)
  return Compat.GetItemDisplay(id) or ("#" .. tostring(id))
end

-- A recipe's icon: its item's, else the client's for the recipe, else a glyph.
local function recipeIcon(r)
  return (r.item and select(3, Compat.GetItemDisplay(r.item))) or r.icon or Compat.GetSpellIcon(r.spell) or "flask"
end

local function showArrow(row, itemID)
  row.arrow:SetShown(itemID ~= nil and upItems[itemID] == true)
end

-- Crafts the bags hold the reagents for.
local function canMake(reagents)
  local n
  for _, reagent in ipairs(reagents or {}) do
    local k = math.floor((tonumber(Compat.GetItemCount(reagent.itemID)) or 0) / reagent.count)
    if n == nil or k < n then n = k end
  end
  return n or 0
end

-- A route step's tooltip: the recipe, its skill range, crafts and cost, where it is learned, the reagents.
function Guide.StepLines(step)
  local r = step.recipe
  local lines = { { recipeName(r), "skill." .. Logic.RecipeColor(step.from, r.yellow, r.gray) } }
  lines[#lines + 1] = Guide.UpgradeLine(r.item)
  lines[#lines + 1] = { L:F("GUIDE_STEP_RANGE", { from = step.from, to = step.to }), "text.secondary" }
  lines[#lines + 1] = { L:P("GUIDE_STEP_COST", step.crafts, { value = Compat.CoinText(step.cost) }), "text.secondary" }
  if step.known then
    lines[#lines + 1] = { L.GUIDE_STEP_KNOWN, "success" }
  elseif r.source == "trainer" then
    lines[#lines + 1] = { L:F("GUIDE_STEP_TRAINER", { value = Compat.CoinText(r.price or 0), skill = r.learn or 1 }), "accent" }
  elseif r.source == "profession" then
    lines[#lines + 1] = { L.GUIDE_STEP_PROFESSION, "accent" }
  end
  lines[#lines + 1] = { spacer = true }
  for _, reagent in ipairs(r.reagents) do
    lines[#lines + 1] = { L:F("GUIDE_STEP_REAGENT", { count = reagent.count * step.crafts, name = itemName(reagent.itemID) }),
      "text.primary" }
  end
  local open = Guide.OpenLine(r)
  if open then
    lines[#lines + 1] = { spacer = true }
    lines[#lines + 1] = open
  end
  return lines
end

local function newStep(i)
  return listRow(frame.steps, i, "range", function(row) return row.step and Guide.StepLines(row.step) or nil end)
end

-- An upgrade's tooltip: the recipe, whose word it is, known or where it is learned, the cost, the reagents. source: the
-- upgrade source's name (the guide's own when not given; the profession page's Upgrades tab gives its own).
function Guide.UpgradeLines(c, source)
  local r = c.recipe
  source = source or sourceName() or ""
  local lines = { { r.name or recipeName(r), "skill." .. (c.color or "trivial") } }
  local percent = ns.Services.Upgrades.PercentLabel(c.pct)
  lines[#lines + 1] = percent and { L:F("GUIDE_UPGRADE_TIP_PERCENT", { percent = percent, source = source }), "gear.up" }
    or { L:F("GUIDE_UPGRADE_TIP", { source = source }), "gear.up" }
  if c.needs then
    lines[#lines + 1] = { L:F("GUIDE_UPGRADE_NEEDS_LEVEL", { level = c.needs, now = Compat.UnitLevel("player") or "?" }), "danger" }
  end
  if c.known then
    lines[#lines + 1] = { L.GUIDE_STEP_KNOWN, "success" }
  elseif r.source == "trainer" then
    lines[#lines + 1] = { L:F("GUIDE_STEP_TRAINER", { value = Compat.CoinText(r.price or 0), skill = r.learn or 1 }), "accent" }
  elseif r.source == "profession" then
    lines[#lines + 1] = { L.GUIDE_STEP_PROFESSION, "accent" }
  end
  if c.cost then
    lines[#lines + 1] = { L:F("GUIDE_TIP_COST", { value = Compat.CoinText(c.cost) }), "text.secondary" }
  else
    lines[#lines + 1] = { L.GUIDE_TIP_UNKNOWN, "warning" }
  end
  if c.known then
    local n = canMake(r.reagents)
    lines[#lines + 1] = { L:P("GUIDE_TIP_CAN_MAKE", n), n > 0 and "success" or "text.muted" }
  end
  if #(r.reagents or {}) > 0 then
    lines[#lines + 1] = { spacer = true }
    for _, reagent in ipairs(r.reagents) do
      lines[#lines + 1] = { L:F("GUIDE_STEP_REAGENT", { count = reagent.count, name = itemName(reagent.itemID) }), "text.primary" }
    end
  end
  local open = Guide.OpenLine(r)
  if open then
    lines[#lines + 1] = { spacer = true }
    lines[#lines + 1] = open
  end
  return lines
end

-- An upgrade's row has a second column on the right: the upgrade percentage, before the cost.
local function newUpgrade(i)
  local row = listRow(frame.ups, i, "info", function(row) return row.up and Guide.UpgradeLines(row.up) or nil end)
  row.pct = fontString(row, "numeric", "success", "RIGHT")
  row.pct:SetPoint("RIGHT", row.info, "LEFT", -Theme.space[2], 0)
  return row
end

-- The Upgrades tab's own tooltip: what it lists and by whose word.
function Guide.UpgradesTip()
  local name = sourceName()
  return {
    { L.GUIDE_FILTER_UPGRADES, "text.primary" },
    { name and L:F("GUIDE_FILTER_UPGRADES_SOURCE", { source = name }) or L.GUIDE_UPGRADES_NO_SOURCE, "text.secondary", true },
  }
end

-- A tab chosen: kept, and the window painted again at once.
function Guide:SetFilter(value)
  M().db.guide.filter = value
  if open then self:Update() end
end

local function build()
  local space = Theme.space
  frame = UI.Panel:Create(UIParent, { variant = "window", name = NAME, classic = "tooltip" })
  frame:Hide()
  frame:SetFrameStrata("HIGH")
  frame:SetClampedToScreen(true)
  frame:SetWidth(Theme.size.guideWidth)
  UI.Movable:Attach(frame, { key = M().PATH .. "guidePlace", default = Guide.DEFAULT_PLACE })
  frame.close = UI.IconButton:Create(frame, { icon = "close", tooltipKey = "ACTION_CLOSE",
    onClick = function() Util.SafeCallAs("professions:guide", dismiss) end })
  frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -space[1], -space[1])
  frame.title = fontString(frame, "strong", "text.primary")
  frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -space[3])
  frame.skill = fontString(frame, "numeric", "text.secondary", "RIGHT")
  frame.skill:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -(space[1] + Theme.size.iconButton + space[1]), -space[3])
  frame.title:SetPoint("RIGHT", frame.skill, "LEFT", -space[2], 0)
  UI.Text.Set(frame.title, "GUIDE_TITLE")
  frame.filters = UI.Segmented:Create(frame, {
    options = {
      { value = "all", textKey = "GUIDE_FILTER_ALL", tooltip = "GUIDE_FILTER_ALL_TIP" },
      { value = "optimal", dot = "skill.optimal", text = "0", tooltip = "GUIDE_FILTER_OPTIMAL" },
      { value = "medium", dot = "skill.medium", text = "0", tooltip = "GUIDE_FILTER_MEDIUM" },
      { value = "easy", dot = "skill.easy", text = "0", tooltip = "GUIDE_FILTER_EASY" },
      { value = "upgrades", icon = "upgrade", iconColor = "gear.up", text = "", tooltip = Guide.UpgradesTip },
    },
    get = filterNow,
    set = function(value) Util.SafeCallAs("professions:guide", Guide.SetFilter, Guide, value) end,
  })
  frame.note = fontString(frame, "caption", "text.muted")
  frame.note:SetWordWrap(true)
  frame.rows = {}
  frame.routeTitle = fontString(frame, "overline", "text.muted")
  frame.routeNote = fontString(frame, "caption", "text.muted")
  frame.routeNote:SetWordWrap(true)
  frame.steps = {}
  frame.onlyLevel = UI.Toggle:Create(frame, { labelKey = "GUIDE_UPGRADES_ONLY_LEVEL",
    get = function() return M().db.guide.onlyLevel == true end,
    set = function(v)
      M().db.guide.onlyLevel = v
      if open then Util.SafeCallAs("professions:guide", Guide.Update, Guide) end
    end })
  frame.onlyLevel:Hide()
  -- Pawn's scale, the same setting as Missing recipes' (Services/Upgrades:PawnScale; user request 2026-11-27)
  frame.scale = UI.Dropdown:Create(frame, { options = { { value = ns.Services.Upgrades.PAWN_BEST, textKey = "UPGRADE_PAWN_BEST" } },
    get = function() return ns.Services.Upgrades:PawnScale() end,
    set = function(v) ns.Services.Upgrades:SetPawnScale(v) end })
  UI.Tooltip:Attach(frame.scale, "UPGRADE_PAWN_SCALE_TIP", "ANCHOR_TOP")
  frame.scale:Hide()
  frame.upTitle = fontString(frame, "overline", "text.muted")
  frame.upNote = fontString(frame, "caption", "text.muted")
  frame.upNote:SetWordWrap(true)
  frame.ups = {}
  frame.bandages = Professions.CraftViews.BandagesToggle(frame) -- First Aid only
  frame.bandages:Hide()
end

local function shows(f)
  return type(f) == "table" and type(f.IsShown) == "function" and f:IsShown() == true
end

-- The profession window the client has (Forever: ProfessionsFrame), and its name; nil before it loads.
local function windowNow()
  return Compat.GetUIFrame(Guide.WINDOWS)
end

local function hook(f, script, fn)
  if type(f.HookScript) == "function" then f:HookScript(script, fn) end
end

-- The guide follows the window: its showing opens the guide (and ends a ×), its hiding closes it. Hooked once,
-- when the window exists.
local function follow()
  local window = windowNow()
  if not window or hooked[window] then return end
  hooked[window] = true
  hook(window, "OnShow", function()
    if watching then Util.SafeCallAs("professions:guide", opened) end
  end)
  hook(window, "OnHide", function()
    if open then Util.SafeCallAs("professions:guide", close) end
  end)
end

-- How far the window's side tabs reach past its right edge, in the scale of `own` (the guide's frame when not given;
-- Forever's ProfessionsFrame hangs its profession tabs there).
function Guide.TabsOut(window, own)
  own = own or frame
  local right = type(window.GetRight) == "function" and window:GetRight()
  if type(right) ~= "number" then return 0 end
  local tabs = { window.ProfessionsOverviewTab }
  for _, tab in ipairs(type(window.rightProfessionTabs) == "table" and window.rightProfessionTabs or {}) do tabs[#tabs + 1] = tab end
  local out = 0
  for _, tab in ipairs(tabs) do
    local r = shows(tab) and type(tab.GetRight) == "function" and tab:GetRight()
    if type(r) == "number" and r - right > out then out = r - right end
  end
  local mine = own and own.GetEffectiveScale and own:GetEffectiveScale()
  local theirs = window.GetEffectiveScale and window:GetEffectiveScale()
  if type(mine) == "number" and type(theirs) == "number" and mine > 0 then out = out * theirs / mine end
  return out
end

-- Whether the player dragged the guide somewhere (a saved place).
function Guide:IsMoved()
  local p = M().db.guidePlace
  return type(p) == "table" and p.x ~= nil and p.y ~= nil
end

-- Where the player dragged it; else past the profession window's right edge and its tabs when the client has a
-- window we know, else in the middle right. Nothing moves while it is being dragged.
local function place()
  if frame.moving then return end
  if Guide:IsMoved() then
    frame:ApplyPlace()
    return
  end
  frame:ClearAllPoints()
  local window = windowNow()
  if shows(window) then
    frame:SetPoint("TOPLEFT", window, "TOPRIGHT", Guide.TabsOut(window) + Theme.space[2], 0)
  else
    local p = Guide.DEFAULT_PLACE
    frame:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
  end
end

-- Back beside the profession window.
function Guide:ResetPlace()
  local p = M().db.guidePlace
  if type(p) == "table" then p.point, p.relPoint, p.x, p.y = nil, nil, nil, nil end
  if frame and frame:IsShown() then place() end
end

-- Puts a row or a text across the window at y (from the top).
-- The width is set, not taken from a second anchor (user report 2026-11-28, the Enchant hint ran past the panel and
-- over the disenchant list): a wrapped string sized by its anchors measures one line until the client lays it out.
local function put(region, y)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", frame, "TOPLEFT", Theme.space[3], -y)
  region:SetWidth(Theme.size.guideWidth - 2 * Theme.space[3])
  region:Show()
end

-- The empty list's words, per tab.
Guide.EMPTY = { all = "GUIDE_EMPTY", optimal = "GUIDE_EMPTY_OPTIMAL", medium = "GUIDE_EMPTY_MEDIUM", easy = "GUIDE_EMPTY_EASY" }

-- The tabs' counts: recipes per colour, upgrades (none without a source).
function Guide.PaintFilters()
  local texts = { upgrades = upSource and Util.FormatNumber(upTotal) or "" }
  for _, color in ipairs(Logic.GUIDE_COLORS) do texts[color] = Util.FormatNumber(counts[color] or 0) end
  frame.filters:SetOptionTexts(texts)
end

-- The cheapest skill-ups of the tab; returns the height used so far.
function Guide.PaintPlan(y, filter)
  local shown = filter ~= "upgrades"
  local list = shown and plan or {}
  for i, e in ipairs(list) do
    local row = frame.rows[i] or newRow(i)
    row.entry = e
    row.icon:SetIcon(e.recipe.icon or (e.recipe.item and select(3, Compat.GetItemDisplay(e.recipe.item))) or "flask")
    showArrow(row, e.recipe.item)
    row.name:SetText(e.recipe.name or "?")
    Widgets.TextColor(row.name, "skill." .. e.recipe.difficulty)
    row.cost:SetText(e.unknown and L.GUIDE_NO_PRICE or L:F(e.estimated and "GUIDE_PER_POINT_ESTIMATE" or "GUIDE_PER_POINT",
      { value = Compat.CoinText(math.floor(e.perPoint + 0.5)) }))
    put(row, y)
    y = y + Theme.size.rowCompact
  end
  for i = #list + 1, #frame.rows do
    frame.rows[i].entry = nil
    frame.rows[i]:Hide()
  end
  frame.note:SetShown(shown and #list == 0)
  if shown and #list == 0 then
    local key = Guide.EMPTY[filter] or "GUIDE_EMPTY"
    if key == "GUIDE_EMPTY" and M():BandagesOnly(shownLine) then key = "GUIDE_BANDAGES_EMPTY" end
    frame.note:SetText(L[key])
    put(frame.note, y)
    y = y + Widgets.TextHeight(frame.note)
  end
  return y
end

-- The Upgrades tab: by whose word, the rows, and a note (no source, still asking, none, more); returns the height.
function Guide.PaintUpgrades(y, filter)
  local space = Theme.space
  local shown = filter == "upgrades"
  local list = shown and ups or {}
  frame.upTitle:SetShown(shown and upSource ~= nil)
  frame.upNote:Hide()
  frame.onlyLevel:SetShown(shown and upSource ~= nil)
  -- with Pawn and its scales: which one counts (several can be on in Pawn)
  local scales = (shown and upSource == "pawn") and ns.Services.Upgrades:PawnScales() or {}
  frame.scale:SetShown(#scales > 0)
  if shown and upSource then
    frame.onlyLevel:Refresh()
    frame.onlyLevel:ClearAllPoints()
    frame.onlyLevel:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -y)
    y = y + frame.onlyLevel:GetHeight() + space[2]
    if #scales > 0 then
      local options, names = { { value = ns.Services.Upgrades.PAWN_BEST, textKey = "UPGRADE_PAWN_BEST" } }, {}
      for _, sc in ipairs(scales) do
        options[#options + 1] = { value = sc.name, text = sc.label }
        names[#names + 1] = sc.name
      end
      local signature = table.concat(names, "\1")
      if signature ~= frame.scaleSignature then
        frame.scaleSignature = signature
        frame.scale:SetOptions(options)
      end
      frame.scale:Refresh()
      frame.scale:ClearAllPoints()
      frame.scale:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -y)
      frame.scale:SetPoint("RIGHT", frame, "RIGHT", -space[3], 0)
      y = y + frame.scale:GetHeight() + space[2]
    end
    frame.upTitle:SetText(Util.Upper(L:F("GUIDE_UPGRADES_TITLE", { source = sourceName() })))
    put(frame.upTitle, y)
    y = y + Widgets.TextHeight(frame.upTitle) + space[1]
  end
  for i, c in ipairs(list) do
    local row = frame.ups[i] or newUpgrade(i)
    row.up = c
    local r = c.recipe
    row.icon:SetIcon(recipeIcon(r))
    row.icon:SetUnusable(c.needs ~= nil) -- red, as the game draws what the character cannot wear yet
    showArrow(row, c.item)
    row.name:SetText(r.name or recipeName(r))
    Widgets.TextColor(row.name, "skill." .. (c.color or "trivial"))
    local percent, token = ns.Services.Upgrades.PercentLabel(c.pct)
    row.pct:SetText(percent or "")
    if token then Widgets.TextColor(row.pct, token) end
    row.name:SetPoint("RIGHT", percent and row.pct or row.info, "LEFT", -space[2], 0)
    if c.known then
      row.info:SetText(c.cost and Compat.CoinText(c.cost) or L.GUIDE_NO_PRICE)
    elseif (c.learnCost or 0) > 0 then
      row.info:SetText(L:F("GUIDE_UPGRADE_LEARN", { value = Compat.CoinText(c.learnCost) }))
    else
      row.info:SetText(L.GUIDE_UPGRADE_LEARN_FREE)
    end
    put(row, y)
    y = y + Theme.size.rowCompact
  end
  for i = #list + 1, #frame.ups do
    frame.ups[i].up = nil
    frame.ups[i]:Hide()
  end
  if not shown then return y end
  local note
  if not upSource then
    note = L.GUIDE_UPGRADES_NO_SOURCE
  elseif #list == 0 and upPending > 0 then
    note = L.GUIDE_UPGRADES_WAIT
  elseif #list == 0 and upTooHigh > 0 then
    note = L:P("GUIDE_UPGRADES_LEVEL_HIDDEN", upTooHigh)
  elseif #list == 0 then
    note = L.GUIDE_UPGRADES_EMPTY
  else
    local parts = {}
    if upTotal > #list then parts[#parts + 1] = L:P("GUIDE_UPGRADES_MORE", upTotal - #list) end
    if upTooHigh > 0 then parts[#parts + 1] = L:P("GUIDE_UPGRADES_LEVEL_HIDDEN", upTooHigh) end
    if #parts > 0 then note = table.concat(parts, " ") end
  end
  if note then
    frame.upNote:SetText(note)
    put(frame.upNote, y)
    y = y + Widgets.TextHeight(frame.upNote)
  end
  return y
end

local function paint(rank, max)
  local space = Theme.space
  frame.skill:SetText(rank and L:F("GUIDE_SKILL", { rank = rank, max = max or rank }) or "")
  local y = space[3] + Widgets.TextHeight(frame.title) + space[2]
  Guide.PaintFilters()
  frame.filters:ClearAllPoints()
  frame.filters:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -y)
  y = y + Theme.size.control + space[2]
  local filter = filterNow()
  local firstAid = shownLine == M().FIRST_AID and filter ~= "upgrades"
  frame.bandages:SetShown(firstAid)
  if firstAid then
    frame.bandages:Refresh()
    frame.bandages:ClearAllPoints()
    frame.bandages:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -y)
    y = y + frame.bandages:GetHeight() + space[2]
  end
  y = Guide.PaintPlan(y, filter)
  y = Guide.PaintUpgrades(y, filter)
  y = Guide.PaintRoute(y, rank, max, filter == "upgrades")
  y = Guide.PaintActions(y)
  frame:SetHeight(y + space[3])
end

-- Under everything (C3-4, C3-7): the queue's next craft for this profession, one click for all of its count; on
-- Enchanting, the enchant button that also confirms the "replace the enchant?" question (a secure macro button,
-- docs/26 §10.9, §12.1: the macro players use on Forever). One press, one enchant (user report 2026-11-13: no count,
-- no "Enchant all"). Its key is CraftBuddy's own setting (guide.enchantKey, E until another is picked; false: none),
-- set on the Enchanting page: an override binding only while the button shows, so the key keeps doing what the player
-- bound to it everywhere else (like the fishing key, ADR-070).
Guide.ENCHANTING = 333
Guide.ENCHANT_NAME = "CraftBuddyEnchantButton"
Guide.ENCHANT_KEY = "E"
-- The profession window's own button makes the enchant: the recipe it shows, on the item in its target slot.
Guide.ENCHANT_CAST = "/run ProfessionsFrame.CraftingPage.CreateButton:Click()"
local KEY_OWNER = "Professions.enchantKey"
local keyBound -- the key the override is on, or nil

-- What one press of the enchant button does (pure): macro text, and the L key of why it does nothing (or nil).
-- The "replace the enchant?" question is answered with /click in the same press: ReplaceEnchant is protected, so only
-- a press of the player's own may answer it, one enchant per press (V141). A question already up is answered first.
--   popup: index of a shown REPLACE_ENCHANT StaticPopup or nil; button: Compat.GetCreateButtonState();
--   free: the StaticPopup index the question will take; noTarget: the enchant's target slot is empty
function Guide.EnchantPress(popup, button, free, noTarget)
  if popup then return "/click StaticPopup" .. popup .. "Button1" end
  if button == "missing" or button == "hidden" then return "", "ENCHANT_NO_PAGE" end
  if noTarget then return "", "ENCHANT_NO_TARGET" end
  if button ~= "ready" then return "", "ENCHANT_NOT_READY" end
  return Guide.ENCHANT_CAST .. "\n/click StaticPopup" .. (free or 1) .. "Button1"
end

-- The enchant key ("E", "SHIFT-F"), or nil when the player took it away.
function Guide.EnchantKey()
  local key = M().db.guide.enchantKey
  if key == false then return nil end
  if type(key) == "string" and key ~= "" then return key end
  return Guide.ENCHANT_KEY
end

-- The override on the enchant key: on while the button shows, off otherwise (out of combat; a fight lets it go first).
local function bindKey()
  local b = frame and frame.enchant
  if not b or Compat.InCombat() then return end
  local want = b:IsVisible() and Guide.EnchantKey() or nil
  if want ~= keyBound then
    Compat.ClearOverrideBindings(b)
    keyBound = nil
    if want and Compat.SetOverrideClick(b, want, Guide.ENCHANT_NAME) then keyBound = want end
  end
  if not want then ns.Events:OffAll(KEY_OWNER) end
end

local function letGo()
  if frame and frame.enchant then Compat.ClearOverrideBindings(frame.enchant) end
  keyBound = nil
end

-- The key the override is on now (tests, /craftbuddy debug), or nil.
function Guide:GetEnchantBinding() return keyBound end

-- Sets the enchant key (CraftBuddy's own setting; the player's key bindings stay as they are), nil: none.
function Guide:SetEnchantKey(key)
  local before = key and Compat.GetBindingAction(key)
  M().db.guide.enchantKey = key or false
  if key then
    Util.Print(L:F(before and "ENCHANT_KEY_SET_KEPT" or "ENCHANT_KEY_SET", { key = Compat.GetBindingText(key),
      action = before and (_G["BINDING_NAME_" .. before] or before) or nil }))
  else
    Util.Print(L.ENCHANT_KEY_CLEARED)
  end
  bindKey()
  if open then self:Update() end
  return true
end

-- A press hushes the game's sound effects for a moment (user report 2026-11-28: every press went "tak tak tak": the
-- profession window's Create button and the "replace the enchant?" question coming and going, each with its click).
-- CVarGuard holds Sound_EnableSFX at 0 and gives it back QUIET_FOR seconds after the last press.
Guide.QUIET_OWNER = "Professions.enchantQuiet"
Guide.QUIET_FOR = 0.6
local quietUntil
local function hush()
  local guard = ns.Services.CVarGuard
  quietUntil = Compat.GetTime() + Guide.QUIET_FOR
  if guard:IsHeld(Guide.QUIET_OWNER) then return end
  guard:Apply(Guide.QUIET_OWNER, { Sound_EnableSFX = "0" })
  local function later()
    local left = (quietUntil or 0) - Compat.GetTime()
    if left > 0.01 then C_Timer.After(left, later) return end
    quietUntil = nil
    guard:Release(Guide.QUIET_OWNER)
  end
  C_Timer.After(Guide.QUIET_FOR, later)
end

-- Right before a press (out of combat): the macro for this press, and a word in the chat when it can do nothing.
local lastWord, lastWordAt
local function beforePress(button)
  if Compat.InCombat() then return end -- a secure button's macro is locked in combat; the last one stays
  local macro, why = Guide.EnchantPress(Compat.FindPopup("REPLACE_ENCHANT"), Compat.GetCreateButtonState(),
    Compat.FreePopup(), Compat.EnchantTargetEmpty())
  Compat.SetMacroText(button, macro)
  if macro ~= "" then Professions.Queue:Listen() end -- a queued enchant counts down as the press casts it
  if macro ~= "" and M().db.guide.enchantQuiet ~= false then hush() end
  if why then
    local now = Compat.GetTime()
    if why ~= lastWord or not lastWordAt or now - lastWordAt > 1 then Util.Print(L[why]) end -- once per press
    lastWord, lastWordAt = why, now
  end
end

local function makeEnchantButton()
  frame.enchant = UI.Button:CreateMacro(frame, { name = Guide.ENCHANT_NAME, textKey = "ENCHANT_BUTTON", variant = "primary" })
  local b = frame.enchant
  if not b then return end
  Compat.SetMacroText(b, "")
  b:HookScript("PreClick", function(self) Util.SafeCallAs("professions:guide", beforePress, self) end)
  b:HookScript("OnShow", function()
    ns.Events:On("PLAYER_REGEN_DISABLED", letGo, KEY_OWNER)
    ns.Events:On("PLAYER_REGEN_ENABLED", bindKey, KEY_OWNER)
    Util.SafeCallAs("professions:guide", bindKey)
  end)
  b:HookScript("OnHide", function() Util.SafeCallAs("professions:guide", bindKey) end) -- in combat: at its end
  if b:IsVisible() then bindKey() end
end

-- Enchanting's own part under DO: [Enchant · E] / how it works.
local function buildEnchant()
  frame.enchantTitle = fontString(frame, "overline", "text.muted")
  frame.enchantHint = fontString(frame, "caption", "text.muted")
  frame.enchantHint:SetWordWrap(true)
  if not Compat.InCombat() then makeEnchantButton() end
end

function Guide.PaintActions(y)
  local space = Theme.space
  local Queue = Professions.Queue
  local e = Queue:Next(shownLine)
  if not frame.craftNext then
    frame.actionsTitle = fontString(frame, "overline", "text.muted")
    frame.craftNext = UI.Button:Create(frame, { variant = "primary", textKey = "QUEUE_CRAFT", onClick = function()
      local ok, why = Queue:CraftNext(shownLine)
      if not ok and why ~= "empty" then Util.Print(L:F("QUEUE_FAILED", { reason = tostring(why) })) end
    end })
    frame.queueNote = fontString(frame, "caption", "text.muted")
  end
  local enchanting = shownLine == Guide.ENCHANTING
  if enchanting and not frame.enchantTitle then buildEnchant() end
  if enchanting and frame.enchantTitle and not frame.enchant and not Compat.InCombat() then -- built in combat at first
    makeEnchantButton()
  end
  local any = e ~= nil or enchanting
  frame.actionsTitle:SetShown(any)
  frame.craftNext:SetShown(e ~= nil)
  frame.queueNote:SetShown(e ~= nil)
  if frame.enchantTitle then
    for _, region in ipairs({ frame.enchantTitle, frame.enchantHint }) do region:SetShown(enchanting) end
  end
  if frame.enchant then frame.enchant:SetWanted(enchanting) end
  if not any then return y end
  y = y + space[2]
  UI.Text.SetUpper(frame.actionsTitle, "GUIDE_ACTIONS")
  put(frame.actionsTitle, y)
  y = y + Widgets.TextHeight(frame.actionsTitle) + space[2]
  if e then
    frame.craftNext:SetMaxWidth(Theme.size.guideWidth - 2 * space[3]) -- a long recipe name is cut, not past the window
    frame.craftNext:SetTextKey(Queue.Picks(shownLine) and "QUEUE_PICK_NEXT" or "QUEUE_CRAFT_NEXT",
      { name = e.name or "?", n = e.count })
    frame.craftNext:ClearAllPoints()
    frame.craftNext:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -y)
    y = y + Theme.size.control + space[1]
    local more = Queue:Count(shownLine) - 1
    frame.queueNote:SetText(more > 0 and L:F("GUIDE_QUEUE_MORE", { n = more }) or L.GUIDE_QUEUE_LAST)
    put(frame.queueNote, y)
    y = y + Widgets.TextHeight(frame.queueNote) + space[2]
  end
  if enchanting then y = Guide.PaintEnchant(y) end
  return y
end

-- Enchanting under DO: the press button with its key, and how it works; returns the height so far.
function Guide.PaintEnchant(y)
  local space = Theme.space
  local inner = Theme.size.guideWidth - 2 * space[3]
  y = y + space[1]
  UI.Text.SetUpper(frame.enchantTitle, "ENCHANT_TITLE")
  put(frame.enchantTitle, y)
  y = y + Widgets.TextHeight(frame.enchantTitle) + space[2]
  local key = Guide.EnchantKey()
  local textKey, args = "ENCHANT_BUTTON", nil
  if key then textKey, args = "ENCHANT_BUTTON_KEY", { key = Compat.GetBindingText(key) } end
  if frame.enchant then
    frame.enchant.label:SetText(L:F(textKey, args))
    if not Compat.InCombat() then -- a secure button does not move in combat
      frame.enchant:SetTextKey(textKey, args)
      frame.enchant:SetWidth(inner)
      frame.enchant:ClearAllPoints()
      frame.enchant:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -y)
    end
    y = y + Theme.size.control + space[1]
  end
  frame.enchantHint:SetText(L.ENCHANT_HINT)
  put(frame.enchantHint, y)
  y = y + Widgets.TextHeight(frame.enchantHint) + space[2]
  return y
end

-- The route section under the cheapest skill-ups (P21-4b), not on the Upgrades tab; returns the height used so far.
function Guide.PaintRoute(y, rank, max, hidden)
  local space = Theme.space
  local shown = route ~= nil and not hidden
  frame.routeTitle:SetShown(shown)
  frame.routeNote:Hide()
  local steps = shown and route.steps or {}
  local count = math.min(#steps, Logic.ROUTE_ROWS)
  for i = 1, count do
    local step = steps[i]
    local row = frame.steps[i] or newStep(i)
    row.step = step
    local r = step.recipe
    row.icon:SetIcon(recipeIcon(r))
    showArrow(row, r.item)
    row.name:SetText(recipeName(r))
    Widgets.TextColor(row.name, "skill." .. Logic.RecipeColor(step.from, r.yellow, r.gray))
    row.range:SetText(L:F("GUIDE_STEP_ROW", { from = step.from, to = step.to, crafts = step.crafts }))
  end
  for i = count + 1, #frame.steps do
    frame.steps[i].step = nil
    frame.steps[i]:Hide()
  end
  if not shown then return y end
  y = y + space[2]
  frame.routeTitle:SetText(Util.Upper(#steps > 0
    and L:F("GUIDE_ROUTE_TITLE", { to = routeTarget, value = Compat.CoinText(route.cost) })
    or L:F("GUIDE_ROUTE_TITLE_EMPTY", { to = routeTarget or max or rank or 0 })))
  put(frame.routeTitle, y)
  y = y + Widgets.TextHeight(frame.routeTitle) + space[1]
  for i = 1, count do
    put(frame.steps[i], y)
    y = y + Theme.size.rowCompact
  end
  local note = Guide.RouteNote(route, #steps - count)
  if note then
    frame.routeNote:SetText(note)
    put(frame.routeNote, y)
    y = y + Widgets.TextHeight(frame.routeNote)
  end
  return y
end

-- The words under a route: more steps than rows, where it stops, recipes left out for lack of a price.
function Guide.RouteNote(r, more)
  local parts = {}
  if more > 0 then parts[#parts + 1] = L:P("GUIDE_ROUTE_MORE", more) end
  if r.atCap then parts[#parts + 1] = r.capText or L.GUIDE_ROUTE_AT_CAP end
  if r.gap then parts[#parts + 1] = L:F(r.bandages and "GUIDE_BANDAGES_GAP" or "GUIDE_ROUTE_GAP", { skill = r.gap }) end
  if r.learnCost and r.learnCost > 0 then
    parts[#parts + 1] = L:F("GUIDE_ROUTE_LEARN", { value = Compat.CoinText(r.learnCost) })
  end
  if r.noData then parts[#parts + 1] = L.GUIDE_ROUTE_NO_DATA end
  if #parts == 0 then return nil end
  return table.concat(parts, " ")
end

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------

-- The known recipes of the window as a lookup: data recipe -> whether the character knows it. By the client's
-- recipe ID first. By name only for a window recipe the data has no row of that ID for (the old API has no ID; the
-- data's spell is not always the client's, see ClientRecipeID), and then by its product too when both have one:
-- the data has same-named recipes of another version (user report 2026-12-18: Guardian Pants is 7147, gray at
-- 175, and Season of Discovery's 439114, orange to 180; the known 7147 made the route craft "Guardian Pants" at 176
-- for no points). data: the line's recipes (M:RecipesFor).
local function knownSets(recipes, data)
  local inData = {}
  for _, d in ipairs(data or {}) do inData[d.spell] = true end
  local spells, names = {}, {} -- names: name -> { [product] = true, any = true when one has no product }
  for _, r in ipairs(recipes) do
    if r.spell then spells[r.spell] = true end
    if r.name and not (r.spell and inData[r.spell]) then
      local set = names[r.name] or {}
      names[r.name] = set
      set[r.item or "any"] = true
    end
  end
  return function(recipe)
    if spells[recipe.spell] then return true end
    local set = names[recipeName(recipe)]
    if not set then return false end
    return recipe.item == nil or set.any == true or set[recipe.item] == true
  end
end
Guide.KnownSet = knownSets

-- Works out the route again when the profession, the skill, the known recipes or the price setting changed.
function Guide.UpdateRoute(recipes, rank, max, line, priceOf, source, sellOf)
  if M().db.guide.route == false or not rank then
    route, routeKey = nil, nil
    return
  end
  local bandages = M():BandagesOnly(line)
  local key = table.concat({ tostring(line), rank, tostring(max), #recipes, tostring(source), tostring(bandages) }, ":")
  if key == routeKey then return end
  routeKey = key
  local data = M():GuideRecipes(line)
  routeTarget = Logic.RouteTarget(rank, max)
  if #data == 0 then
    route = { steps = {}, cost = 0, noData = true }
  elseif not routeTarget then
    local CV = Professions.CraftViews
    route = { steps = {}, cost = 0, atCap = true, capText = CV and CV.AtCapText(line, max) }
  else
    route = Logic.RoutePlan({ recipes = data, from = rank, to = routeTarget, priceOf = priceOf,
      known = knownSets(recipes, M():RecipesFor(line)), sellOf = sellOf })
  end
  route.bandages = bandages
end

-- Whether an item is worn gear (bags, quivers and ammo are not), kept per item.
local function isGear(itemID)
  local g = gearOf[itemID]
  if g == nil then
    local info = Compat.GetItemEquipInfo(itemID)
    g = info ~= nil and not Logic.NOT_GEAR[info.equipLoc]
    gearOf[itemID] = g
  end
  return g
end

-- The source's answer for an item, asked once per open window: true, false or nil (not known yet; the client is
-- asked for the item once).
local function answer(source, itemID)
  local key = source .. ":" .. itemID
  local a = answers[key]
  if a == nil then
    local link = Compat.GetItemLink(itemID)
    if not link then
      if not requested[itemID] then
        requested[itemID] = true
        Compat.RequestItem(itemID)
      end
      return nil
    end
    a = ns.Services.Upgrades:Ask(source, link)
    if a == nil then return nil end
    answers[key] = a
  end
  if a then upItems[itemID] = true end
  return a
end

-- Works out the Upgrades tab: which source, the recipes that make gear (known, and taught now), which are upgrades.
function Guide.UpdateUpgrades(recipes, rank, line, priceOf)
  upSource = ns.Services.Upgrades:Resolve(M().db.guide.upgrades)
  ups, upTotal, upPending, upTooHigh, upItems = {}, 0, 0, 0, {}
  if not upSource then return end
  local data = M():RecipesFor(line)
  local candidates = Logic.UpgradeCandidates({ recipes = recipes, data = data, rank = rank,
    known = knownSets(recipes, data), priceOf = priceOf, gear = isGear })
  local source = upSource
  ups, upTotal, upPending, upTooHigh = Logic.UpgradePlan(candidates, function(itemID) return answer(source, itemID) end,
    Logic.UPGRADE_ROWS, {
      pct = function(itemID) return ns.Services.Upgrades:ItemPercent(itemID) end,
      level = Compat.UnitLevel("player"), needs = function(itemID) return select(2, Compat.GetItemLevels(itemID)) end,
      onlyLevel = M().db.guide.onlyLevel == true,
    })
end

-- Forgets every answer: the gear, the level or the source changed.
local function forget()
  answers, retries = {}, 0
end

local function hide()
  if frame then
    if UI.Tooltip:IsOwnedBy(frame) then UI.Tooltip:Hide() end
    frame:Hide()
  end
end

-- Reads the open profession window and shows the cheapest skill-ups, or hides when there is none or after × on this
-- profession.
function Guide:Update()
  local recipes, rank, max, line = Compat.GetTradeSkillRecipes()
  if dismissed and line ~= nil and line ~= dismissedLine then dismissed = false end -- another profession
  if not (open and on() and recipes) or dismissed then
    hide()
    return
  end
  shownLine = line
  live = recipes
  -- the same costs as the profession page's guide (ADR-086): the cheapest of vendor and auction, else an estimate
  local mode = M().db.craft and M().db.craft.mode or "cheapest"
  guessed = {}
  local function priceOf(id)
    local price, estimated = ns.Services.Prices:Guide(id, mode)
    if estimated then guessed[id] = true end
    return price
  end
  -- scored as the profession page's guide does (ADR-087): the odds from the recipe's thresholds at this skill, and
  -- the cost less what the product sells back for
  local craft = M().db.craft or {}
  local auctionSale = craft.auctionSale == true
  local function sellOf(id) return (ns.Services.Prices:Sale(id, auctionSale)) end
  local bySpell = {}
  for _, d in ipairs(M():RecipesFor(line)) do bySpell[d.spell] = d end
  local function chanceOf(r)
    local d = r.spell and bySpell[r.spell]
    if d and rank then return Logic.SkillChance(rank, d.yellow, d.gray) * (d.ups or 1) end
  end
  local filter = filterNow()
  local usable = recipes
  if M():BandagesOnly(line) then
    usable = Logic.RecipesMaking(recipes, ns.Data.Guides.Bandages, function(r) return (bySpell[r.spell or 0] or {}).item end)
  end
  plan = Logic.SkillUpPlan(usable, priceOf, Compat.GetItemCount, Logic.GUIDE_ROWS, Logic.SKILLUP_CHANCE[filter] and filter or nil,
    { chanceOf = chanceOf, sellOf = sellOf })
  for _, e in ipairs(plan) do
    for _, r in ipairs(e.recipe.reagents) do
      if guessed[r.itemID] then e.estimated = true end
    end
  end
  counts = Logic.ColorCounts(usable)
  Guide.UpdateRoute(recipes, rank, max, line, priceOf, mode, sellOf)
  Guide.UpdateUpgrades(recipes, rank, line, priceOf)
  if not frame then build() end
  paint(rank, max)
  place()
  frame:Show()
  if upPending > 0 and retries < Guide.RETRIES then
    retries = retries + 1
    C_Timer.After(Guide.RETRY, function()
      if open then Guide.Schedule() end
    end)
  end
end

local function schedule()
  if pending then return end
  pending = true
  C_Timer.After(Guide.DELAY, function()
    pending = false
    Util.SafeCallAs("professions:guide", Guide.Update, Guide)
  end)
end
Guide.Schedule = schedule

function close()
  open, dismissed = false, false
  ns.Events:OffAll(OPEN_OWNER)
  ns.Bus:UnlistenAll(OPEN_OWNER)
  forget()
  requested = {}
  hide()
end

-- × : hidden until the window shows again, TRADE_SKILL_SHOW comes or the profession changes.
function dismiss()
  dismissed, dismissedLine = true, shownLine
  hide()
end

function opened()
  dismissed = false
  follow()
  if open then
    schedule()
    return
  end
  open = true
  forget()
  local Events = ns.Events
  for _, event in ipairs({ "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_UPDATE", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED",
    "ITEM_DATA_LOAD_RESULT" }) do
    Events:On(event, schedule, OPEN_OWNER)
  end
  local function changed() -- what the character wears, its level or the upgrade source: every answer again
    forget()
    ns.Services.Upgrades:Forget() -- the percentages too
    schedule()
  end
  Events:On("PLAYER_EQUIPMENT_CHANGED", changed, OPEN_OWNER)
  ns.Bus:Listen(Professions.Queue.MESSAGE, schedule, OPEN_OWNER)
  Events:On("PLAYER_LEVEL_UP", changed, OPEN_OWNER)
  -- a proficiency learned (Plate Mail at 40, user question 2026-11-24): what can be worn changed
  Events:On("LEARNED_SPELL_IN_SKILL_LINE", changed, OPEN_OWNER)
  Events:On("LEARNED_SPELL_IN_TAB", changed, OPEN_OWNER)
  ns.Bus:Listen(ns.Services.Upgrades.MESSAGE, changed, OPEN_OWNER)
  ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", schedule, OPEN_OWNER)
  schedule()
end

-- Follows the settings: hears the profession window open and close while the guide is on.
function Guide:Refresh()
  if on() then ns.Services.Characters:Use("guide") else ns.Services.Characters:Release("guide") end
  if on() then ns.Services.Prices:Use("guide") else ns.Services.Prices:Release("guide") end
  if on() and not watching then
    watching = true
    ns.Events:On("TRADE_SKILL_SHOW", opened, OWNER)
    ns.Events:On("TRADE_SKILL_CLOSE", close, OWNER)
    ns.Events:On("ADDON_LOADED", follow, OWNER) -- the profession window loads on demand
    follow()
  elseif not on() and watching then
    watching = false
    ns.Events:OffAll(OWNER)
    close()
  elseif open then
    schedule()
  end
end

---------------------------------------------------------------------------
-- Test access
---------------------------------------------------------------------------

function Guide:GetFrame()
  return frame
end

-- For /craftbuddy debug guide (V135): what the guide sees now.
function Guide:GetState()
  local window, name = windowNow()
  local recipes, rank, max, line = Compat.GetTradeSkillRecipes()
  return { on = on(), watching = watching, open = open, dismissed = dismissed, window = name,
    windowShown = window ~= nil and shows(window), book = window ~= nil and shows(window.BookPage),
    crafting = window ~= nil and shows(window.CraftingPage), recipes = recipes and #recipes or nil, rank = rank, max = max,
    line = line, shown = frame ~= nil and frame:IsShown() == true, moved = self:IsMoved(),
    failed = Util.IsDisabled("professions:guide"), filter = filterNow(), source = upSource, upgrades = upTotal,
    waiting = upPending }
end

function Guide:GetPlan()
  return plan
end

function Guide:GetRoute()
  return route
end

function Guide:GetUpgrades()
  return ups, upTotal, upPending, upSource
end
