-- Camping guide (the Cooking page's Camping tab; docs/26 §12.1, user request 2026-11-17: "what is Camping for? make
-- it a guide"). What a camp is and how to set one up, step by step; the campfire kits Cooking makes and how many camp
-- objects each holds; the camp objects of the character's professions, then what other professions can bring. Each
-- row says whether the character knows it, can make it at their skill, or which skill it needs, and how it is learned:
-- with Cooking, from the trainer, or from a blueprint (who drops it, where; the arrow goes to the dungeon); pointing
-- at one shows the game's own item tooltip under CraftBuddy's (its buff). Data: Data/Guides/Camping (the client's
-- tables, QuestieDB's drops). In CraftBuddy's window: listens only while shown.
--
--   A camp: a campfire you set down, your professions' camp objects beside it, a buff from each.
--   HOW IT WORKS
--   1. Buy Simple Wood …  In your bags: 2.
--   2. Make a campfire kit with Cooking …
--   CAMPFIRE KITS
--   [icon] Basic Campfire Kit        Cooking 1 · holds 3 camp objects               Known
--   YOUR CAMP OBJECTS
--   [icon] Anvil                     Blacksmithing 140 · Blueprint · Gilnid · The Deadmines   Find the blueprint  ◎
--   OTHER PROFESSIONS BRING
--   [icon] Mana Well                 Alchemy 20
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type, math_max, table_sort = ipairs, pairs, type, math.max, table.sort

local Professions = ns.Modules.Professions
local ProfPage = Professions.ProfPage

local Camping = {}
Professions.Camping = Camping
local ROW = 40
local OWNER = "Professions.Camping"

---------------------------------------------------------------------------
-- Pure
---------------------------------------------------------------------------

-- Where the character stands with a recipe: "known"; "none" (the profession is not learned); "locked" (a higher
-- skill is needed); with the skill, "inbags" (its blueprint is in the bags: use it), "blueprint" (find its blueprint)
-- or "ready" (the trainer teaches it, or it comes with the profession).
function Camping.State(need, skill, known, blueprint, inBags)
  if known then return "known" end
  if not skill then return "none" end
  if skill < (need or 0) then return "locked" end
  if blueprint then return inBags and "inbags" or "blueprint" end
  return "ready"
end

-- How a recipe is learned (pure): "profession" (the first kit, with Cooking), "trainer" (no blueprint), "blueprint".
function Camping.LearnedBy(isKit, index, blueprint)
  if blueprint then return "blueprint" end
  if isKit and index == 1 then return "profession" end
  return "trainer"
end

-- The guide's rows: kits, mine (the character's professions), others; each row { item, spell, skill, key, state, how
-- (Camping.LearnedBy), blueprint, by, slots (kits) }. skillOf(key) -> the character's skill or nil; knownOf(key,
-- spell) -> true when known; nameOf(key) -> the profession's shown name (the sort of the groups); countOf(item) ->
-- how many are in the bags.
function Camping.Rows(data, skillOf, knownOf, nameOf, countOf)
  countOf = countOf or function() return 0 end
  local function row(src, key, skill, how, known)
    local inBags = src.blueprint and countOf(src.blueprint) > 0
    return { item = src.item, spell = src.spell, skill = src.skill, slots = src.slots, key = key, how = how,
      blueprint = src.blueprint, by = src.by, state = Camping.State(src.skill, skill, known, src.blueprint, inBags) }
  end
  local out = { kits = {}, mine = {}, others = {} }
  local cooking = skillOf("COOKING")
  for i, k in ipairs(data.kits) do
    local how = Camping.LearnedBy(true, i, k.blueprint)
    local known = knownOf("COOKING", k.spell) or (how == "profession" and cooking ~= nil)
    out.kits[#out.kits + 1] = row(k, "COOKING", cooking, how, known)
  end
  local keys = {}
  for key in pairs(data.objects) do keys[#keys + 1] = key end
  table_sort(keys, function(a, b)
    local na, nb = nameOf(a) or a, nameOf(b) or b
    if na ~= nb then return na < nb end
    return a < b
  end)
  for _, key in ipairs(keys) do
    local skill = skillOf(key)
    local list = skill and out.mine or out.others
    for i, o in ipairs(data.objects[key]) do
      list[#list + 1] = row(o, key, skill, Camping.LearnedBy(false, i, o.blueprint), skill and knownOf(key, o.spell))
    end
  end
  return out
end

-- The first place a blueprint's dropper can be gone to ({ m, x, y } in percent and its source), or nil.
function Camping.Target(by)
  for _, d in ipairs(by or {}) do
    if d.at then return { m = d.at[1], x = d.at[2], y = d.at[3], by = d } end
  end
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

local STATE_COLOR = { known = "success", ready = "accent", inbags = "accent", blueprint = "warning",
  locked = "text.muted", none = "text.muted" }

local function profName(key) return L:Term("PROF_" .. key) end

local function stateText(r)
  if r.state == "known" then return L.CAMP_STATE_KNOWN end
  if r.state == "ready" then return L.CAMP_STATE_READY end
  if r.state == "inbags" then return L.CAMP_STATE_INBAGS end
  if r.state == "blueprint" then return L.CAMP_STATE_BLUEPRINT end
  if r.state == "locked" then return L:F("CAMP_STATE_LOCKED", { skill = r.skill }) end
  return ""
end

local function placeOf(d)
  return d.area and Compat.GetAreaName(d.area) or nil
end

-- "Gilnid · The Deadmines", or the name alone where the place is not known.
local function dropper(d)
  local place = placeOf(d)
  return place and L:F("CAMP_DROPPER", { name = d.name, place = place }) or d.name
end

-- How it is learned, short: "from your trainer", "Blueprint · Gilnid · The Deadmines" ...
local function sourceText(r)
  if r.how == "profession" then return L.CAMP_FROM_PROFESSION end
  if r.how == "trainer" then return L.CAMP_FROM_TRAINER end
  local first = r.by and r.by[1]
  if not first then return L.CAMP_FROM_BLUEPRINT_UNKNOWN end
  if #r.by > 1 then return L:F("CAMP_FROM_BLUEPRINT_MORE", { by = dropper(first), n = #r.by - 1 }) end
  return L:F("CAMP_FROM_BLUEPRINT", { by = dropper(first) })
end

local function caption(r)
  local base
  if r.slots then
    base = L:F("CAMP_KIT_CAPTION", { skill = r.skill, n = r.slots })
  else
    base = L:F("CAMP_OBJECT_CAPTION", { profession = profName(r.key), skill = r.skill })
  end
  if r.state == "known" then return base end
  return L:F("CAMP_CAPTION_SOURCE", { text = base, source = sourceText(r) })
end

local function itemName(id)
  local name, quality, icon = Compat.GetItemDisplay(id)
  if not name then Compat.RequestItem(id) end
  return name, quality, icon
end

local function tipLines(r)
  local name = itemName(r.item)
  local lines = { { name or ("#" .. r.item), "text.primary" }, { caption(r), "text.secondary", true } }
  local state = stateText(r)
  if state ~= "" then lines[#lines + 1] = { state, STATE_COLOR[r.state] } end
  if r.state ~= "known" then
    lines[#lines + 1] = { spacer = true }
    if r.how == "profession" then
      lines[#lines + 1] = { L.CAMP_TIP_PROFESSION, "text.secondary", true }
    elseif r.how == "trainer" then
      lines[#lines + 1] = { L:F("CAMP_TIP_TRAINER", { profession = profName(r.key) }), "text.secondary", true }
    else
      local blueprint = itemName(r.blueprint)
      lines[#lines + 1] = { L:F("CAMP_TIP_BLUEPRINT", { item = blueprint or ("#" .. r.blueprint) }), "text.primary", true }
      if r.state == "inbags" then lines[#lines + 1] = { L.CAMP_TIP_INBAGS, "accent", true } end
      if r.by and #r.by > 0 then
        for _, d in ipairs(r.by) do lines[#lines + 1] = { L:F("CAMP_TIP_DROPS", { by = dropper(d) }), "text.secondary", true } end
      else
        lines[#lines + 1] = { L.CAMP_TIP_UNKNOWN, "text.muted", true }
      end
      lines[#lines + 1] = { L.CAMP_TIP_TRADE, "text.muted", true }
      if Camping.Target(r.by) then lines[#lines + 1] = { L.CAMP_TIP_GO, "text.muted", true } end
    end
  end
  lines[#lines + 1] = { spacer = true }
  lines[#lines + 1] = { L.CAMP_TIP_BUFF, "text.muted", true }
  return lines
end

local function go(r)
  local t = Camping.Target(r.by)
  if not t then return end
  local title = L:F("CAMP_WAYPOINT", { item = itemName(r.blueprint) or ("#" .. r.blueprint), by = dropper(t.by) })
  ns.Services.Waypoints:Set({ m = t.m, x = t.x / 100, y = t.y / 100 }, title)
end

local function newRow(view)
  local row = CreateFrame("Button", nil, view.area.child)
  row:SetHeight(ROW)
  row.bg = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  Widgets.PaintOrHide(row.bg, nil)
  row.icon = Widgets.IconTile(row, 26)
  row.icon:SetPoint("LEFT", row, "LEFT", Theme.space[2], 0)
  row.go = UI.IconButton:Create(row, { icon = "target", tooltipKey = "CAMP_GO",
    onClick = function() if row.entry then Util.SafeCallAs("professions:camping", go, row.entry) end end })
  row.go:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
  row.state = fontString(row, "caption", "text.secondary")
  row.state:SetJustifyH("RIGHT")
  row.state:SetPoint("RIGHT", row.go, "LEFT", -Theme.space[2], 0)
  row.title = fontString(row, "body", "text.primary")
  row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", Theme.space[3], 2)
  row.title:SetPoint("RIGHT", row.state, "LEFT", -Theme.space[3], 0)
  row.caption = fontString(row, "caption", "text.muted")
  row.caption:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
  row.caption:SetPoint("RIGHT", row.state, "LEFT", -Theme.space[3], 0)
  row:SetScript("OnEnter", function() Widgets.PaintOrHide(row.bg, "bg.hover") end)
  row:SetScript("OnLeave", function() Widgets.PaintOrHide(row.bg, nil) end)
  row:RegisterForClicks("LeftButtonUp")
  row:SetScript("OnClick", function() if row.entry then Util.SafeCallAs("professions:camping", go, row.entry) end end)
  UI.Tooltip:Attach(row, function() return row.entry and tipLines(row.entry) end)
  row:HookScript("OnEnter", function()
    if row.entry then UI.Tooltip:ShowItemUnder(row.entry.item) end
  end)
  view.area:Wheel(row)
  return row
end

local function bindRow(row, r)
  row.entry = r
  local name, quality, icon = itemName(r.item)
  row.icon:SetIcon(icon)
  row.title:SetText(name or ("#" .. r.item))
  local dim = r.state == "none" or r.state == "locked"
  Widgets.TextColor(row.title, dim and "text.muted" or (quality and ("quality." .. quality) or "text.primary"))
  row.caption:SetText(caption(r))
  row.state:SetText(stateText(r))
  Widgets.TextColor(row.state, STATE_COLOR[r.state])
  -- the arrow to the blueprint's dungeon, while there is one to learn
  local target = r.state ~= "known" and Camping.Target(r.by)
  row.go:SetShown(target and true or false)
end

local function header(view, key)
  local h = view.headers[key]
  if not h then
    h = UI.SectionHeader:Create(view.area.child, { textKey = key })
    view.headers[key] = h
  end
  return h
end

local function relayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = 560 end
  local inner = width - Theme.space[2]
  local child = view.area.child
  child:SetWidth(inner)
  local Player, Characters = ns.Services.Player, ns.Services.Characters
  local function skillOf(key)
    local entry = Player:GetProfession(key)
    return entry and entry.rank or nil
  end
  local function knownOf(key, spell)
    local prof = ns.Data.ProfessionByKey[key]
    local set = prof and Characters and Characters:KnownSet(prof.skillLine)
    return set ~= nil and set[spell] ~= nil and set[spell] ~= false
  end
  local rows = Camping.Rows(ns.Data.Guides.Camping, skillOf, knownOf, profName,
    function(item) return Compat.GetItemCount(item) or 0 end)
  local y = 0
  local function text(fs)
    fs:SetWidth(inner)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
    fs:Show()
    y = y + Widgets.TextHeight(fs) + Theme.space[2]
  end
  local function section(key, list, note)
    local h = header(view, key)
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(y + Theme.space[2]))
    h:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    h:Show()
    y = y + Theme.space[2] + h:GetHeight() + Theme.space[2]
    if note then text(note) end
    for _, r in ipairs(list or {}) do
      view.used = view.used + 1
      local row = view.rows[view.used] or newRow(view)
      view.rows[view.used] = row
      bindRow(row, r)
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y)
      row:SetPoint("RIGHT", child, "RIGHT", 0, 0)
      row:Show()
      y = y + ROW + 2
    end
  end
  view.used = 0
  text(view.what)
  section("CAMP_HOW")
  local wood = Compat.GetItemCount(ns.Data.Guides.Camping.wood) or 0
  UI.Text.Set(view.steps[1], "CAMP_STEP_WOOD", { n = wood })
  Widgets.TextColor(view.steps[1], wood > 0 and "text.secondary" or "warning")
  for _, fs in ipairs(view.steps) do text(fs) end
  section("CAMP_KITS", rows.kits)
  view.noneMine:SetShown(#rows.mine == 0)
  section("CAMP_MINE", rows.mine, #rows.mine == 0 and view.noneMine or nil)
  section("CAMP_OTHERS", rows.others)
  for i = view.used + 1, #view.rows do view.rows[i]:Hide() end
  view.area:SetContentHeight(y + Theme.space[4])
end

local function create(parent)
  local view = CreateFrame("Frame", nil, parent)
  view.area = UI.ScrollArea:Create(view)
  view.area:SetAllPoints(view)
  view.rows, view.headers = {}, {}
  view.what = fontString(view.area.child, "body", "text.primary", true)
  UI.Text.Set(view.what, "CAMP_WHAT")
  view.steps = {}
  for i, key in ipairs({ "CAMP_STEP_WOOD", "CAMP_STEP_KIT", "CAMP_STEP_OBJECTS", "CAMP_STEP_SHARE" }) do
    local fs = fontString(view.area.child, "caption", "text.secondary", true)
    if i > 1 then UI.Text.Set(fs, key) end
    view.steps[i] = fs
  end
  view.noneMine = fontString(view.area.child, "caption", "text.muted", true)
  UI.Text.Set(view.noneMine, "CAMP_NONE_MINE")
  view.Relayout = relayout
  Widgets.OnResized(view, function() relayout(view) end)
  Widgets.FollowLanguage(view)
  return view
end

ProfPage:RegisterView("camping", {
  create = create,
  onShow = function(view)
    -- item names arrive one by one (ITEM_DATA_LOAD_RESULT each): one redraw for a burst
    local again = function()
      if view.pending then return end
      view.pending = true
      C_Timer.After(0.1, function()
        view.pending = false
        if view:IsVisible() then Util.SafeCall(relayout, view) end
      end)
    end
    ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", again, OWNER)
    if ns.Services.Characters and ns.Services.Characters.MESSAGE then ns.Bus:Listen(ns.Services.Characters.MESSAGE, again, OWNER) end
    ns.Events:On("BAG_UPDATE_DELAYED", again, OWNER)
    ns.Events:On("ITEM_DATA_LOAD_RESULT", again, OWNER)
    relayout(view)
  end,
  onHide = function() ns.Bus:UnlistenAll(OWNER); ns.Events:OffAll(OWNER) end,
})

ProfPage.EXTRA.COOKING = ProfPage.EXTRA.COOKING or {}
table.insert(ProfPage.EXTRA.COOKING, { id = "camping", labelKey = "PROFPAGE_TAB_CAMPING", view = "camping" })
