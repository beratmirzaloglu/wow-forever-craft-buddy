-- Missing recipes (docs/24 §Eksik tarifler, user request 2026-11-13): a tab on every crafting profession's page with
-- the recipes the character can still learn, where to get them and a GPS button to go there; first, what opens the
-- profession's next rank when a trainer alone does not (the Expert books, the Artisan quests), then the
-- specializations a quest opens (Armorsmith or Weaponsmith, Gnomish or Goblin Engineering, Dragonscale, Elemental or
-- Tribal Leatherworking; user request 2026-11-24), one row per choice at the nearest giver of its quest.
--
--   What you can still learn, and where      [ ] Hide upgrade %   [ ] Only what I can learn now
--   All 42   Trainer 18   Vendor 9   Drop 12   Quest 3
--   ─────────────────────────────────────────────────────────────────────
--   [icon] Expert Cookbook: Expert rank, up to 225   Skill 125   [⌖]
--          Vendor · Shandrina · Ashenvale
--   [icon] Heavy Linen Gloves +4.2%                   Skill 85    [⌖]
--          Vendor · Kaita Deepforge · Stormwind City
--
-- The recipes are the profession's in Data/Recipes; what the character knows is what CraftBuddy saw in the
-- profession window (Services/Characters); where each one comes from is Data/Recipes/Sources.lua (QuestieDB) and the
-- vendors seen in game (RecipeVendors.lua: Forever's own, Merchant's Favor among them, also recipes the data does not
-- have). A trainer recipe goes to the nearest trainer of that profession on this continent. The GPS button sets a
-- CraftBuddy waypoint, which becomes a route when that is quicker (Services/Routes). Nothing listens while the tab is
-- hidden. The tab counts follow "Only what I can learn now". Beside a weapon's or armor's name, green or red, the
-- percentage Pawn or ForeverGear writes on its tooltip (Services/Upgrades:TooltipPercent; user request 2026-11-14);
-- "Hide upgrade %" (missing.hidePercent) takes it away, and it shows only while one of them is there, and only on a
-- profession that makes gear (Missing.GEAR_PROFESSIONS).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type, tostring = ipairs, pairs, type, tostring

local Professions = ns.Modules.Professions
local Logic = Professions.Logic
local ProfPage = Professions.ProfPage
local Missing = {}
Professions.Missing = Missing

Missing.ROW = 44
Missing.ICON = 28
Missing.NOTE_GAP = "\n" -- between two notes over the list
Missing.QUEST_ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
Missing.TRAINER_ICON = "Interface\\GossipFrame\\TrainerGossipIcon"
local OWNER = "Professions.Missing"

local sources -- Data/Recipes/Sources.lua, decoded on first use
local views = {} -- profession key -> its tab

local function M() return Professions.Module end
local function db() return M().db.missing end

function Missing:Sources()
  if sources == nil then
    sources = type(ns.Data.LoadRecipeSources) == "function" and ns.Data.LoadRecipeSources() or false
    if sources then Missing.AddRankTrainers(sources, ns.Data.RankTrainers) end
  end
  return sources or nil
end

-- The crafting professions' Expert and Artisan trainers (Data/Recipes/RankTrainers.lua, user report 2026-11-17: not
-- every capital's trainer teaches them) join the ranks the books and quests open: { max, need, level, t = { npc } }.
function Missing.AddRankTrainers(src, rankTrainers)
  src.ranks = src.ranks or {}
  for line, list in pairs(rankTrainers or {}) do
    src.ranks[line] = src.ranks[line] or {}
    for _, step in ipairs(list) do
      local has = false
      for _, r in ipairs(src.ranks[line]) do if r.max == step.max then has = true end end
      if not has then src.ranks[line][#src.ranks[line] + 1] = step end
    end
    table.sort(src.ranks[line], function(a, b) return a.max < b.max end)
  end
  return src
end

-- "Plans: Crusader's Gloves" -> "Crusader's Gloves" (pure).
function Missing.BareName(name)
  return type(name) == "string" and (name:match("^[^:]+:%s*(.+)$") or name) or nil
end

-- What a recipe seen at a vendor makes (user request 2026-11-14: the plans showed the scroll's icon and no upgrade):
-- the profession's recipe whose spell bears the plan's name, its made item. line -> { [name] = item }, built once a
-- line has its spell names.
local madeByName = {}
local function madeItems(line)
  local map = madeByName[line]
  if map and map.complete then return map end
  map = { complete = true }
  for _, r in ipairs(M():RecipesFor(line)) do
    local n = r.item and Compat.GetSpellName(r.spell)
    if n then map[n] = r.item elseif r.item then map.complete = false end
  end
  madeByName[line] = map
  return map
end

-- The item a row is about: what the recipe makes when known, else the recipe's own item.
function Missing.ProductOf(e)
  local r = e.recipe or {}
  return r.product or r.item or e.item
end

-- The recipe's name and icon: what it makes, else its spell; a recipe only seen at a vendor, what it makes when the
-- data knows it, else its item; a rank's book, its item, its quest the quest mark.
local function recipeLook(e)
  local r = e.recipe
  local name, icon
  if r.item or e.item then
    local n, _, i = Compat.GetItemDisplay(r.item or e.item)
    name, icon = n, i
    if not n then Compat.RequestItem(r.item or e.item) end
  end
  if r.product then
    local _, _, i = Compat.GetItemDisplay(r.product)
    if i then icon = i else Compat.RequestItem(r.product) end
  end
  if e.spec then -- a specialization's quest: "Armorsmith (specialization): The Art of the Armorsmith"
    return L:F("MISSING_SPEC_TITLE", { spec = Professions.CraftViews.SpecName(e.spec.option.key), quest = r.name or "?" }),
      Missing.QUEST_ICON
  end
  if e.rank and e.rank.t then -- a rank only some trainers teach
    return L:F("MISSING_RANK_TRAINER", { rank = L[ProfPage.RankKey(e.rank.max) or "RANK_EXPERT"], max = e.rank.max }),
      Missing.TRAINER_ICON
  end
  if e.rank then
    local title = r.name or name or "?"
    return L:F("MISSING_RANK_TITLE", { name = title, rank = L[ProfPage.RankKey(e.rank.max) or "RANK_EXPERT"],
      max = e.rank.max }), icon or Missing.QUEST_ICON
  end
  local spellName = r.spell and Compat.GetSpellName(r.spell)
  return spellName or r.name or name or ("#" .. tostring(r.spell or e.item)), icon or (r.spell and Compat.GetSpellIcon(r.spell))
end

-- The place a row's button goes to: the nearest trainer on this continent for a trainer recipe, else the first
-- place with a spot (a world drop has none).
-- A specialization's quest goes to the nearest of its first quest's givers (the one it leads to only when none is
-- placed: later).
function Missing.Target(e, pos)
  local best, bestDist, later
  for _, p in ipairs(e.places) do
    if p.m and p.x and p.later then
      later = later or p
    elseif p.m and p.x then
      if p.kind ~= "trainer" and not e.spec then return p end
      local c, wx, wy = ns.Services.Geo:ToWorld(p.m, p.x / 100, p.y / 100)
      if c and pos and pos.continentID == c and pos.wx then
        local d = (wx - pos.wx) ^ 2 + (wy - pos.wy) ^ 2
        if not bestDist or d < bestDist then best, bestDist = p, d end
      elseif not best then
        best = p
      end
    end
  end
  return best or later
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

local function skillText(e)
  return e.skill and L:F("MISSING_SKILL", { n = e.skill }) or L.MISSING_SKILL_UNKNOWN
end

-- Every place of a recipe, for its hover.
local function tipLines(e)
  local lines = { { (recipeLook(e)), "text.primary" } }
  lines[#lines + 1] = { skillText(e), e.now and "success" or "text.secondary" }
  if e.spec then
    local names = {}
    for i, o in ipairs(e.spec.group.options) do names[i] = Professions.CraftViews.SpecName(o.key) end
    if #names > 1 then
      lines[#lines + 1] = { L:F("MISSING_SPEC_ONE", { list = table.concat(names, L.LIST_OR) }), "warning", wrap = true }
    end
    if (e.spec.group.level or 0) > 0 then
      lines[#lines + 1] = { L:F("MISSING_RANK_LEVEL", { level = e.spec.group.level }), "text.secondary" }
    end
  end
  if e.rank and e.rank.t then
    lines[#lines + 1] = { L.MISSING_RANK_TRAINER_ONLY, "warning", wrap = true }
    if (e.rank.level or 0) > 0 then lines[#lines + 1] = { L:F("MISSING_RANK_LEVEL", { level = e.rank.level }), "text.secondary" } end
  end
  for i, p in ipairs(e.places) do
    if i > 8 then
      lines[#lines + 1] = { L:F("MISSING_MORE", { n = #e.places - 8 }), "text.muted" }
      break
    end
    local line = Missing.SourceLine(e, p)
    if p.later then line = L:F("MISSING_SPEC_THEN", { text = line }) end
    lines[#lines + 1] = { line, "text.secondary" }
  end
  if e.world then lines[#lines + 1] = { L:F("MISSING_WORLD_DROP", { n = e.world }), "text.secondary" } end
  lines[#lines + 1] = { L.MISSING_TIP_GO, "text.muted" }
  return lines
end

-- The names of the recipes the character knows (a recipe seen at a vendor that CraftBuddy's data does not have is
-- matched by its name: "Recipe: Smoked Trout" -> "Smoked Trout").
local function knownNames(known)
  local names = {}
  for spell in pairs(known or {}) do
    local n = Compat.GetSpellName(spell)
    if n then names[n] = true end
  end
  return function(itemName)
    local bare = type(itemName) == "string" and (itemName:match("^[^:]+:%s*(.+)$") or itemName)
    return bare ~= nil and names[bare] == true
  end
end

-- The tab's list for a profession (also the tests'): entries, counts (following "only now"), known set.
function Missing:Entries(key)
  local prof = ns.Data.ProfessionByKey[key]
  local entry = ns.Services.Player:GetProfession(key)
  if not (prof and entry) then return {}, Logic.MissingCounts({}, false), nil end
  local known = ns.Services.Characters:KnownSet(prof.skillLine)
  -- a recipe seen at a vendor that the data has not: the skill its tooltip asks for, read once (user report: "?")
  local seen = Professions.RecipeVendors:Store()
  for item, s in pairs(seen) do
    if s.line == prof.skillLine and s.skill == nil then s.skill = Compat.GetItemRequiredSkill(item) end
  end
  local entries = Logic.MissingRecipes({ rows = M():RecipesFor(prof.skillLine), known = known, rank = entry.rank,
    max = entry.max, line = prof.skillLine, faction = ns.Services.Player:GetFactionCode(), sources = self:Sources(),
    seen = seen, knownName = knownNames(known), specs = Professions.CraftViews.OpenSpecs(prof.skillLine),
    level = ns.Services.Player:GetLevel() })
  local made
  for _, e in ipairs(entries) do
    if not (e.rank or e.spec) and not e.recipe.spell and e.recipe.name then
      made = made or madeItems(prof.skillLine)
      e.recipe.product = made[Missing.BareName(e.recipe.name)]
    end
  end
  for _, e in ipairs(entries) do
    if not (e.rank or e.spec) then -- a rank or a specialization shows under All only
      local product = Missing.ProductOf(e)
      local info = product and Compat.GetItemEquipInfo(product)
      e.slot = Logic.SlotKind(info and info.equipLoc, e.recipe.spell and Compat.GetSpellName(e.recipe.spell) or e.recipe.name)
    end
  end
  return entries, Logic.MissingCounts(entries, db().onlyNow == true), known
end

-- The slot row's tabs: All, then each group that has a recipe (in Logic.SLOT_KINDS order); nil when only All and
-- Other would show (Cooking, First Aid, Alchemy: nothing worn), so the row is left out.
function Missing.SlotTabs(counts)
  local defs, worn = { { value = "all", textKey = "MISSING_SLOT_ALL" } }, false
  for _, kind in ipairs(Logic.SLOT_KINDS) do
    if (counts[kind] or 0) > 0 then
      defs[#defs + 1] = { value = kind, textKey = "MISSING_SLOT_" .. kind:upper() }
      if kind ~= "other" then worn = true end
    end
  end
  return worn and defs or nil
end

---------------------------------------------------------------------------
-- The tab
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
  local name = recipeLook(e)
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
  -- and the game's tooltip of what it makes (or of the recipe), stats and upgrade values with it, under ours
  row:HookScript("OnEnter", function()
    local e = row.entry
    if e then UI.Tooltip:ShowItemUnder((e.recipe and e.recipe.item) or e.item, Missing.ProductOf(e)) end
  end)
  view.area:Wheel(row)
  return row
end

-- The professions that make gear (armor and weapons): only their tab has the upgrade switches and percentages (user
-- request 2026-11-17: not on Cooking and the like). Enchanting is left out: an enchant makes no item to weigh.
Missing.GEAR_PROFESSIONS = { BLACKSMITHING = true, LEATHERWORKING = true, TAILORING = true, ENGINEERING = true }

-- Whether a profession's tab weighs upgrades: it makes gear and an upgrade addon is there.
function Missing.UpgradesOn(key)
  return Missing.GEAR_PROFESSIONS[key] == true and ns.Services.Upgrades:Resolve("auto") ~= nil
end

-- Whether the upgrade percentages show: the tab weighs upgrades and the player did not hide them.
local function percentsOn(key)
  return db().hidePercent ~= true and Missing.UpgradesOn(key)
end

-- "+4.2%" in green, "-3%" in red, "" for none (also the tests').
function Missing.PercentText(value)
  local text, token = ns.Services.Upgrades.PercentLabel(value)
  return text and Theme.wrap(token, text) or ""
end

-- The list by upgrade (pure but for the percentages: pct(e) -> number | nil): the rank's book and quest first, then
-- the biggest upgrade, then the rest in the order they came (user request 2026-11-15: "Sort by upgrade", off by default).
function Missing.SortByUpgrade(list, pct)
  local keyed = {}
  for i, e in ipairs(list) do keyed[i] = { e = e, i = i, p = not (e.rank or e.spec) and pct(e) or nil } end
  table.sort(keyed, function(a, b)
    local ta, tb = (a.e.rank or a.e.spec) ~= nil, (b.e.rank or b.e.spec) ~= nil
    if ta ~= tb then return ta end
    if ta then return a.i < b.i end
    if (a.p ~= nil) ~= (b.p ~= nil) then return a.p ~= nil end
    if a.p and b.p and a.p ~= b.p then return a.p > b.p end
    return a.i < b.i
  end)
  local out = {}
  for i, k in ipairs(keyed) do out[i] = k.e end
  return out
end

local function bindRow(row, e, key)
  row.entry = e
  local name, icon = recipeLook(e)
  row.icon:SetIcon(icon)
  local pct = percentsOn(key) and Missing.PercentText(ns.Services.Upgrades:ItemPercent(Missing.ProductOf(e))) or ""
  row.title:SetText(pct ~= "" and name and (name .. " " .. pct) or name)
  Widgets.TextColor(row.title, (e.rank or e.spec) and "accent" or (e.now and "text.primary" or "text.secondary"))
  local target = Missing.Target(e, ns.Services.Position:Get())
  row.caption:SetText(Missing.SourceLine(e, target))
  row.skill:SetText(skillText(e))
  Widgets.TextColor(row.skill, e.now and "success" or "text.muted")
  row.go:SetEnabled(target ~= nil)
end

-- The subtitle and the switches over the tabs: one line when the switches leave the subtitle room, else the subtitle
-- on its own line and the switches under it, wrapping as the width asks (user report 2026-11-17: at the smallest
-- window they ran into each other and past the page's left edge). The tabs go under them.
Missing.SUBTITLE_MIN = 160 -- px the subtitle keeps beside the switches on one line
local function layoutHeader(view)
  local space = Theme.space
  local width = view:GetWidth() or 0
  local shown = {}
  for _, t in ipairs({ view.scale, view.sortPct, view.hidePct, view.only }) do
    if t:IsShown() then shown[#shown + 1] = t end
  end
  local total = 0
  for i, t in ipairs(shown) do total = total + t:GetWidth() + (i > 1 and space[4] or 0) end
  view.subtitle:ClearAllPoints()
  view.subtitle:SetPoint("TOPLEFT", view, "TOPLEFT", space[2], -space[2])
  for _, t in ipairs(shown) do t:ClearAllPoints() end
  local top
  if width <= 0 or width - 2 * space[2] - total - space[3] >= Missing.SUBTITLE_MIN then
    local right = nil
    for i = #shown, 1, -1 do
      local t = shown[i]
      if right then t:SetPoint("RIGHT", right, "LEFT", -space[4], 0)
      else t:SetPoint("TOPRIGHT", view, "TOPRIGHT", -space[2], -space[1]) end
      right = t
    end
    if right then view.subtitle:SetPoint("RIGHT", right, "LEFT", -space[3], 0) -- cut short rather than under them
    else view.subtitle:SetPoint("RIGHT", view, "RIGHT", -space[2], 0) end
    top = space[2] + space[6]
  else
    view.subtitle:SetPoint("RIGHT", view, "RIGHT", -space[2], 0)
    local y = space[2] + Widgets.TextHeight(view.subtitle) + space[2]
    local x, rowHeight = space[2], 0
    for _, t in ipairs(shown) do
      local w, h = t:GetWidth(), t:GetHeight()
      if x > space[2] and x + w > width - space[2] then -- the next line
        x, y, rowHeight = space[2], y + rowHeight + space[1], 0
      end
      t:SetPoint("TOPLEFT", view, "TOPLEFT", x, -y)
      x, rowHeight = x + w + space[4], math.max(rowHeight, h)
    end
    top = y + rowHeight + space[2]
  end
  view.tabs:ClearAllPoints()
  view.tabs:SetPoint("TOPLEFT", view, "TOPLEFT", space[2], -top)
  view.tabs:SetPoint("RIGHT", view, "RIGHT", -space[2], 0)
  view.headerHeight = top
end
Missing.LayoutHeader = layoutHeader

-- Fills a profession's tab for the tab and switch chosen.
local function relayout(view)
  local key = view.key
  view.only:Refresh()
  view.hidePct:Refresh()
  local upgrades = Missing.UpgradesOn(key)
  view.hidePct:SetShown(upgrades)
  view.sortPct:Refresh()
  view.sortPct:SetShown(upgrades)
  -- Pawn's scale for the percentages (user request 2026-11-22: several scales can be on in Pawn)
  local scales = upgrades and ns.Services.Upgrades:PawnScales() or {}
  local options, names = { { value = ns.Services.Upgrades.PAWN_BEST, textKey = "UPGRADE_PAWN_BEST" } }, {}
  for _, sc in ipairs(scales) do
    options[#options + 1] = { value = sc.name, text = sc.label }
    names[#names + 1] = sc.name
  end
  local signature = table.concat(names, "\1")
  if signature ~= view.scaleSignature then
    view.scaleSignature = signature
    view.scale:SetOptions(options)
  end
  view.scale:SetShown(#scales > 0 and db().hidePercent ~= true)
  view.scale:Refresh()
  layoutHeader(view)
  local entries, counts, known = Missing:Entries(key)
  for _, kind in ipairs({ "all", "trainer", "vendor", "drop", "quest" }) do view.tabs:SetCount(kind, counts[kind]) end
  view.tabs:Refresh()
  local shown = Logic.MissingFilter(entries, db().kind, db().onlyNow)
  -- the slot row: All · Weapon · Head …, the groups this list has (user request 2026-11-17)
  local _, slotCounts = Logic.SlotFilter(shown, "all")
  local defs = Missing.SlotTabs(slotCounts)
  local values = {}
  for i, d in ipairs(defs or {}) do values[i] = d.value end
  local signature = table.concat(values, ",")
  if signature ~= view.slotSignature then
    view.slotSignature = signature
    if defs then view.slots:SetTabs(defs) end
  end
  view.slots:SetShown(defs ~= nil)
  view.area:ClearAllPoints()
  view.area:SetPoint("TOPLEFT", defs and view.slots or view.tabs, "BOTTOMLEFT", -Theme.space[2], -Theme.space[3])
  view.area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
  local slot = db().slot or "all"
  if defs and slot ~= "all" and (slotCounts[slot] or 0) == 0 then slot = "all" end -- that group has none here
  if defs then
    for _, d in ipairs(defs) do view.slots:SetCount(d.value, slotCounts[d.value]) end
    view.slotNow = slot
    view.slots:Refresh()
    shown = Logic.SlotFilter(shown, slot)
  end
  if db().sortUpgrade == true and upgrades then
    shown = Missing.SortByUpgrade(shown, function(e) return ns.Services.Upgrades:ItemPercent(Missing.ProductOf(e)) end)
  end

  local width = (view:GetWidth() or 0) - Theme.space[2]
  view.area.child:SetWidth(math.max(1, width))
  local y = 0
  -- what this list cannot tell yet
  local notes = {}
  local prof = ns.Data.ProfessionByKey[key]
  local hasRecipes = prof and #M():RecipesFor(prof.skillLine) > 0 -- Fishing: its rank only, no window to open
  if not known and hasRecipes then notes[#notes + 1] = L:F("MISSING_OPEN_WINDOW", { profession = L:Term("PROF_" .. key) }) end
  view.note:SetText(table.concat(notes, Missing.NOTE_GAP))
  view.note:SetShown(#notes > 0)
  if #notes > 0 then
    view.note:ClearAllPoints()
    view.note:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", Theme.space[2], -y)
    view.note:SetPoint("RIGHT", view.area.child, "RIGHT", -Theme.space[2], 0)
    y = y + Widgets.TextHeight(view.note) + Theme.space[2]
  end

  view.rows = view.rows or {}
  for i, e in ipairs(shown) do
    local row = view.rows[i] or newRow(view)
    view.rows[i] = row
    bindRow(row, e, view.key)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
    row:SetPoint("RIGHT", view.area.child, "RIGHT", 0, 0)
    row:Show()
    y = y + Missing.ROW + 2
  end
  for i = #shown + 1, #view.rows do view.rows[i]:Hide() end
  view.empty:SetShown(#shown == 0)
  if #shown == 0 then
    view.empty:ClearAllPoints()
    view.empty:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", Theme.space[2], -y)
    view.empty:SetPoint("RIGHT", view.area.child, "RIGHT", -Theme.space[2], 0)
    view.empty:SetText(#entries == 0 and L.MISSING_NONE or L.MISSING_NONE_HERE)
    y = y + Widgets.TextHeight(view.empty)
  end
  view.area:SetContentHeight(y)
  view.shown = shown
end

local function schedule(view)
  if view.pending then return end
  view.pending = true
  C_Timer.After(0, function()
    view.pending = false
    if view:IsVisible() or view.forced then Util.SafeCallAs("professions:missing", relayout, view) end
  end)
end

-- Every profession's tab again (a setting shared by all of them changed).
local function scheduleAll()
  for _, view in pairs(views) do schedule(view) end
end

local function create(parent, key)
  local space = Theme.space
  local view = CreateFrame("Frame", nil, parent)
  view.key = key
  view.subtitle = fontString(view, "caption", "text.secondary")
  view.subtitle:SetPoint("TOPLEFT", view, "TOPLEFT", space[2], -space[2])
  UI.Text.Set(view.subtitle, "MISSING_SUBTITLE")
  view.only = UI.Toggle:Create(view, { labelKey = "MISSING_ONLY_NOW",
    get = function() return db().onlyNow == true end, set = function(v) db().onlyNow = v; scheduleAll() end })
  view.hidePct = UI.Toggle:Create(view, { labelKey = "MISSING_HIDE_PERCENT",
    get = function() return db().hidePercent == true end, set = function(v) db().hidePercent = v; scheduleAll() end })
  view.sortPct = UI.Toggle:Create(view, { labelKey = "MISSING_SORT_UPGRADE",
    get = function() return db().sortUpgrade == true end, set = function(v) db().sortUpgrade = v; scheduleAll() end })
  view.scale = UI.Dropdown:Create(view, { options = { { value = ns.Services.Upgrades.PAWN_BEST, textKey = "UPGRADE_PAWN_BEST" } },
    get = function() return ns.Services.Upgrades:PawnScale() end,
    set = function(v) ns.Services.Upgrades:SetPawnScale(v) end })
  UI.Tooltip:Attach(view.scale, "UPGRADE_PAWN_SCALE_TIP", "ANCHOR_TOP")
  view.scale:Hide()
  view.tabs = UI.Tabs:Create(view, { line = true,
    tabs = {
      { value = "all", textKey = "MISSING_TAB_ALL" }, { value = "trainer", textKey = "MISSING_KIND_TRAINER" },
      { value = "vendor", textKey = "MISSING_KIND_VENDOR" }, { value = "drop", textKey = "MISSING_KIND_DROP" },
      { value = "quest", textKey = "MISSING_KIND_QUEST" },
    },
    get = function() return db().kind or "all" end, set = function(v) db().kind = v; scheduleAll() end })
  view.slots = UI.Tabs:Create(view, { tabs = { { value = "all", textKey = "MISSING_SLOT_ALL" } },
    get = function() return view.slotNow or db().slot or "all" end, set = function(v) db().slot = v; scheduleAll() end })
  view.slots:SetPoint("TOPLEFT", view.tabs, "BOTTOMLEFT", 0, -space[2])
  view.slots:SetPoint("RIGHT", view, "RIGHT", -space[2], 0)
  view.slots:Hide()
  view.area = UI.ScrollArea:Create(view)
  view.area:SetPoint("TOPLEFT", view.tabs, "BOTTOMLEFT", -space[2], -space[3])
  view.area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
  view.note = fontString(view.area.child, "caption", "text.secondary", true)
  view.empty = fontString(view.area.child, "body", "text.muted", true)
  layoutHeader(view)
  Widgets.OnResized(view, function() schedule(view) end, layoutHeader)
  Widgets.FollowLanguage(view)
  view.Relayout = function() relayout(view) end
  views[key] = view
  return view
end

-- The events after which the upgrade percentages are asked again: the gear, the level, and a spell learned (an armor
-- or weapon proficiency is one: Plate Mail, Mail, a weapon skill). The learned-spell events differ between clients;
-- one the client lacks is skipped (ns.Events).
Missing.UPGRADE_EVENTS = { "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "LEARNED_SPELL_IN_SKILL_LINE", "LEARNED_SPELL_IN_TAB" }

ProfPage:RegisterView("missing", {
  create = create,
  onShow = function(view)
    ns.Services.Characters:Use(OWNER)
    local function again() schedule(view) end
    local owner = OWNER .. "." .. view.key
    ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", again, owner)
    ns.Bus:Listen(ns.Services.Characters.MESSAGE, again, owner)
    ns.Bus:Listen("CRAFTBUDDY_RECIPE_VENDORS_CHANGED", again, owner)
    ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", again, owner)
    ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", again, owner)
    ns.Events:On("ITEM_DATA_LOAD_RESULT", again, owner)
    ns.Bus:Listen(ns.Services.Upgrades.MESSAGE, again, owner)
    -- what the character wears, its level or what it can wear: the upgrade percentages again (user question
    -- 2026-11-24: a paladin who learned Plate Mail at 40; the cached "nothing" stayed on the plate recipes until a
    -- /reload). Also on show: it may have been learned while the tab was hidden.
    local function fresh()
      ns.Services.Upgrades:Forget()
      again()
    end
    for _, event in ipairs(Missing.UPGRADE_EVENTS) do ns.Events:On(event, fresh, owner) end
    ns.Services.Upgrades:Forget()
    relayout(view)
  end,
  onHide = function(view)
    local owner = OWNER .. "." .. view.key
    ns.Bus:UnlistenAll(owner)
    ns.Events:OffAll(owner)
    local any = false
    for _, v in pairs(views) do if v ~= view and v:IsVisible() then any = true end end
    if not any then ns.Services.Characters:Release(OWNER) end
  end,
})
ProfPage:AddTab("craft", { id = "missing", labelKey = "PROFPAGE_TAB_MISSING", view = "missing" }, "queue")
-- Fishing has no recipes, but its Expert book and Artisan quest (user question 2026-11-13: only Cooking and First Aid?)
ProfPage:AddTab("FISHING", { id = "missing", labelKey = "PROFPAGE_TAB_RANK", view = "missing" })

-- Tests: a profession's tab, once built.
function Missing:GetView(key) return views[key] end
