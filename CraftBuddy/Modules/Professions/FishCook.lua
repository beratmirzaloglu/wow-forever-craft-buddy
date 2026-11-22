-- Fishing and Cooking together (a tab on the Fishing page and on the Cooking page; user request 2026-11-17): every
-- fish caught is a Cooking skill-up, so the two rise together. One card per Cooking range (Data/Guides/FishCook):
-- the fish to catch, what to cook from it, and the nearest waters where it bites within your Fishing (Where:Rows over
-- the fishing data; a button puts a waypoint on its nearest fishing spot). The card you are on also says what is in
-- your bags, a recipe you do not know yet and what else a dish takes. In CraftBuddy's window: listens only while
-- shown.
--
--   Fishing 64 · Cooking 52: every fish you catch is a Cooking point too.
--   ┌ Raw Longjaw Mud Snapper · Raw Rainbow Fin Albacore                Cooking 50-100 ┐
--   │ You are here: catch these and cook them into Longjaw Mud Snapper, Rainbow Fin …  │
--   │ In your bags: 12 raw · 3 cooked                                                  │
--   │ These waters catch from Fishing 1 (a lure adds to it); you have 64.              │
--   │ [Westfall] [The Barrens] [Silverpine Forest] [Loch Modan]                        │
--   └──────────────────────────────────────────────────────────────────────────────────┘
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, math_max, table_concat = ipairs, math.max, table.concat

local Professions = ns.Modules.Professions
local Logic, ProfPage, Where = Professions.Logic, Professions.ProfPage, Professions.Where

local FishCook = {}
Professions.FishCook = FishCook
FishCook.WATERS = 4 -- zone buttons a card shows
FishCook.MIN_CHANCE = 5 -- a water counts when at least this share of its catch is the fish
local OWNER = "Professions.FishCook"
local COOKING_LINE = 185

---------------------------------------------------------------------------
-- Pure
---------------------------------------------------------------------------

-- The card a Cooking skill is on: the first whose range holds it, else the last.
function FishCook.StepAt(steps, cooking)
  return Professions.GatherGuide.StepAt(steps, cooking)
end

-- The waters of a card from each fish's Where rows: open water only (a school moves), where the fish is at least
-- MIN_CHANCE of the catch; within the Fishing skill first, then the nearer, then the likelier (Logic.SortWhere); one
-- per map, at most `max`. Each keeps its row (target, base, reachable).
function FishCook.Waters(rowLists, skill, max)
  local merged = {}
  for _, rows in ipairs(rowLists) do
    for _, r in ipairs(rows) do
      if r.kind ~= "hole" and (r.chance or 0) >= FishCook.MIN_CHANCE then merged[#merged + 1] = r end
    end
  end
  Logic.SortWhere(merged, skill)
  local out, seen = {}, {}
  for _, r in ipairs(merged) do
    if not seen[r.map] then
      seen[r.map] = true
      out[#out + 1] = r
      if #out >= (max or FishCook.WATERS) then break end
    end
  end
  return out
end

-- The lowest Fishing the waters catch from (Logic.SkillRange), or nil without waters.
function FishCook.NeedOf(waters)
  local need
  for _, w in ipairs(waters) do
    local from = Logic.SkillRange(w.base)
    if not need or from < need then need = from end
  end
  return need
end

---------------------------------------------------------------------------
-- The view
---------------------------------------------------------------------------

local function fontString(parent, token, color, wrap)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(wrap == true)
  Widgets.TextColor(fs, color)
  return fs
end

local function itemName(id)
  local name = Compat.GetItemDisplay(id)
  if not name then Compat.RequestItem(id) end
  return name or Where:ItemName(id)
end

-- The names of the dishes' fish (pick = RAW) or of the dishes themselves (pick = MADE).
local function RAW(d) return d.fish end
local function MADE(d) return d.made end
local function names(dishes, pick)
  local out = {}
  for i, d in ipairs(dishes) do out[i] = itemName(pick(d)) end
  return table_concat(out, L.LIST_SEPARATOR)
end

-- The Cooking recipes by spell (Data/Recipes), for what else a dish takes.
local function recipeBySpell(spell)
  for _, r in ipairs(Professions.Module:RecipesFor(COOKING_LINE)) do
    if r.spell == spell then return r end
  end
end

-- What the dishes take besides their fish (spices, water), each once.
local function extrasOf(dishes)
  local out, seen = {}, {}
  for _, d in ipairs(dishes) do
    local r = recipeBySpell(d.spell)
    for _, g in ipairs(r and r.reagents or {}) do
      if g.itemID ~= d.fish and not seen[g.itemID] then
        seen[g.itemID] = true
        out[#out + 1] = itemName(g.itemID)
      end
    end
  end
  return out
end

-- One line for Fishing's Now card (4.0): what the fish you catch now cook into, while the character has Cooking.
function FishCook.NowHint()
  local entry = ns.Services.Player:GetProfession("COOKING")
  local steps = ns.Data.Guides and ns.Data.Guides.FishCook
  if not entry or not steps or #steps == 0 then return nil end
  local step = steps[FishCook.StepAt(steps, entry.rank or 1)]
  if not step or (entry.rank or 0) >= step.to then return nil end
  local dishes = names(step.dishes, MADE)
  if not dishes or dishes == "" then return nil end
  return L:F("FISHLEVEL_NOW_COOK", { dishes = dishes, cooking = entry.rank or 1 })
end

local function block(view, i)
  local b = view.blocks[i]
  if b then return b end
  b = CreateFrame("Frame", nil, view.area.child)
  Widgets.Surface(b, "card")
  b.title = fontString(b, "heading", "text.primary", true)
  b.title:SetPoint("TOPLEFT", b, "TOPLEFT", Theme.space[4], -Theme.space[3])
  b.range = fontString(b, "numeric", "text.secondary")
  b.range:SetJustifyH("RIGHT")
  b.range:SetPoint("TOPRIGHT", b, "TOPRIGHT", -Theme.space[4], -Theme.space[3])
  b.lines = {}
  for j = 1, 4 do b.lines[j] = fontString(b, "caption", "text.secondary", true) end
  b.buttons = {}
  view.area:Wheel(b)
  view.blocks[i] = b
  return b
end

local function waterButton(b, j)
  local btn = b.buttons[j]
  if btn then return btn end
  btn = UI.Button:Create(b, { variant = "ghost", text = "", onClick = function()
    if btn.water then Where:Go(btn.water, btn.title) end
  end })
  b.buttons[j] = btn
  return btn
end

local function relayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = 560 end
  local inner = width - Theme.space[2]
  local child = view.area.child
  child:SetWidth(inner)
  local Player = ns.Services.Player
  local fishingEntry, cookingEntry = Player:GetProfession("FISHING"), Player:GetProfession("COOKING")
  local fishing, cooking = fishingEntry and fishingEntry.rank, cookingEntry and cookingEntry.rank
  local steps = ns.Data.Guides.FishCook
  local now = FishCook.StepAt(steps, cooking or 1)
  view.now = now

  local missing = not fishingEntry and "FISHING" or (not cookingEntry and "COOKING") or nil
  if missing then
    UI.Text.Set(view.intro, "FISHCOOK_LEARN", { profession = L:Term("PROF_" .. missing) })
    Widgets.TextColor(view.intro, "warning")
  else
    UI.Text.Set(view.intro, "FISHCOOK_INTRO", { fishing = fishing, cooking = cooking })
    Widgets.TextColor(view.intro, "text.secondary")
  end
  view.intro:SetWidth(inner)
  view.intro:ClearAllPoints()
  view.intro:SetPoint("TOPLEFT", child, "TOPLEFT", 0, 0)
  local y = Widgets.TextHeight(view.intro) + Theme.space[3]
  local known = ns.Services.Characters and ns.Services.Characters:KnownSet(COOKING_LINE)
  local textWidth = math_max(60, inner - 2 * Theme.space[4])

  for i, s in ipairs(steps) do
    local b = block(view, i)
    local current, done = i == now, (cooking or 0) >= s.to
    Widgets.SetSurface(b, current and "bg.raised" or "bg.window", current and "accent.rim" or "border.subtle")
    b.title:SetText(names(s.dishes, RAW))
    b.title:SetWidth(math_max(60, inner - 2 * Theme.space[4] - 110))
    Widgets.TextColor(b.title, done and "text.muted" or "text.primary")
    b.range:SetText(L:F("FISHCOOK_RANGE", { from = s.from, to = s.to }))
    local lines = {}
    local dishes = names(s.dishes, MADE)
    if done then
      lines[1] = { L.GATHER_DONE, "text.muted" }
    elseif current then
      lines[1] = { L:F("FISHCOOK_NOW", { dishes = dishes }), "text.primary" }
      local raw, cooked = 0, 0
      local unknown = {}
      for _, d in ipairs(s.dishes) do
        raw = raw + (Compat.GetItemCount(d.fish) or 0)
        cooked = cooked + (Compat.GetItemCount(d.made) or 0)
        if known and not known[d.spell] then unknown[#unknown + 1] = itemName(d.made) end
      end
      lines[#lines + 1] = { L:F("FISHCOOK_BAGS", { raw = raw, cooked = cooked }), raw > 0 and "success" or "text.secondary" }
      local extras = extrasOf(s.dishes)
      if #extras > 0 then lines[#lines + 1] = { L:F("FISHCOOK_EXTRAS", { items = table_concat(extras, L.LIST_SEPARATOR) }), "text.secondary" } end
      if #unknown > 0 then
        lines[#lines + 1] = { L:F("FISHCOOK_RECIPE", { names = table_concat(unknown, L.LIST_SEPARATOR) }), "warning" }
      end
    else
      lines[1] = { L:F("FISHCOOK_COOK", { dishes = dishes }), "text.secondary" }
    end
    local waters = {}
    if not done then
      local lists = {}
      for j, d in ipairs(s.dishes) do lists[j] = Where:Rows(d.fish) end
      waters = FishCook.Waters(lists, fishing, FishCook.WATERS)
      local need = FishCook.NeedOf(waters)
      if need then
        local low = fishing ~= nil and fishing < need
        lines[#lines + 1] = { L:F(fishing and "FISHCOOK_FISHING" or "FISHCOOK_FISHING_NONE", { need = need, skill = fishing or 0 }),
          low and "warning" or "text.muted" }
      end
    end
    local h = Theme.space[3] + math_max(Widgets.TextHeight(b.title), Widgets.TextHeight(b.range)) + 3
    for j, fs in ipairs(b.lines) do
      local line = lines[j]
      fs:ClearAllPoints()
      if line then
        fs:SetText(line[1])
        Widgets.TextColor(fs, line[2])
        fs:SetWidth(textWidth)
        fs:SetPoint("TOPLEFT", b, "TOPLEFT", Theme.space[4], -h)
        fs:Show()
        h = h + Widgets.TextHeight(fs) + 2
      else
        fs:Hide()
      end
    end
    h = h + Theme.space[1]
    local x = Theme.space[4] - Theme.space[2]
    for j, w in ipairs(waters) do
      local btn = waterButton(b, j)
      btn.water, btn.title = w, L:F("FISHCOOK_WAYPOINT", { fish = itemName(s.dishes[1].fish), place = Where:PlaceName(w.area, w.map) })
      btn:SetLabel(Compat.GetMapName(w.map) or Where:PlaceName(w.area, w.map))
      btn:ClearAllPoints()
      if x + btn:GetWidth() > inner - Theme.space[4] and j > 1 then
        x = Theme.space[4] - Theme.space[2]
        h = h + Theme.size.control
      end
      btn:SetPoint("TOPLEFT", b, "TOPLEFT", x, -h)
      btn:Show()
      x = x + btn:GetWidth() + Theme.space[1]
    end
    for j = #waters + 1, #b.buttons do b.buttons[j]:Hide() end
    if #waters > 0 then h = h + Theme.size.control end
    h = h + Theme.space[3]
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    b:SetWidth(inner)
    b:SetHeight(h)
    b:Show()
    y = y + h + Theme.space[2]
  end
  for i = #steps + 1, #view.blocks do view.blocks[i]:Hide() end
  view.area:SetContentHeight(y + Theme.space[4])
end

local function create(parent)
  local view = CreateFrame("Frame", nil, parent)
  view.area = UI.ScrollArea:Create(view)
  view.area:SetAllPoints(view)
  view.blocks = {}
  view.intro = fontString(view.area.child, "body", "text.secondary", true)
  view.Relayout = relayout
  Widgets.OnResized(view, function() relayout(view) end)
  Widgets.FollowLanguage(view)
  return view
end

ProfPage:RegisterView("fishcook", {
  create = create,
  onShow = function(view)
    -- bags and item names change in bursts: one redraw for each
    local again = function()
      if view.pending then return end
      view.pending = true
      C_Timer.After(0.1, function()
        view.pending = false
        if view:IsVisible() then Util.SafeCall(relayout, view) end
      end)
    end
    ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", again, OWNER)
    ns.Bus:Listen("CRAFTBUDDY_ZONE_CHANGED", again, OWNER) -- the nearest waters
    if ns.Services.Characters and ns.Services.Characters.MESSAGE then ns.Bus:Listen(ns.Services.Characters.MESSAGE, again, OWNER) end
    ns.Events:On("BAG_UPDATE_DELAYED", again, OWNER)
    ns.Events:On("ITEM_DATA_LOAD_RESULT", again, OWNER)
    relayout(view)
  end,
  onHide = function() ns.Bus:UnlistenAll(OWNER); ns.Events:OffAll(OWNER) end,
})

local TAB = { id = "fishcook", labelKey = "PROFPAGE_TAB_FISHCOOK", view = "fishcook" }
ProfPage:AddTab("FISHING", TAB, "fishlevel")
ProfPage.EXTRA.COOKING = ProfPage.EXTRA.COOKING or {}
table.insert(ProfPage.EXTRA.COOKING, 1, TAB)
