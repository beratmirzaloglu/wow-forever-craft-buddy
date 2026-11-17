-- Camping guide (the Cooking page's Camping tab; docs/26 §12.1, user request 2026-11-17: "what is Camping for? make
-- it a guide"). What a camp is and how to set one up, step by step; the campfire kits Cooking makes and how many camp
-- objects each holds; the camp objects of the character's professions, then what other professions can bring. Each
-- row says whether the character knows it, can make it at their skill, or which skill it needs; pointing at one shows
-- the game's own item tooltip under CraftBuddy's (its buff). Data: Data/Guides/Camping (the client's recipes). In
-- CraftBuddy's window: listens only while shown.
--
--   A camp: a campfire you set down, your professions' camp objects beside it, a buff from each.
--   HOW IT WORKS
--   1. Buy Simple Wood …  In your bags: 2.
--   2. Make a campfire kit with Cooking …
--   CAMPFIRE KITS
--   [icon] Basic Campfire Kit        Cooking 1 · holds 3 camp objects               Known
--   YOUR CAMP OBJECTS
--   [icon] Sharpening Wheel          Blacksmithing 20                               Your skill is enough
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

-- Where the character stands with a recipe: "known", "ready" (the skill is enough), "locked" (a higher skill is
-- needed) or "none" (the profession is not learned).
function Camping.State(need, skill, known)
  if known then return "known" end
  if not skill then return "none" end
  return skill >= (need or 0) and "ready" or "locked"
end

-- The guide's rows: kits, mine (the character's professions), others; each row { item, spell, skill, key, state,
-- slots (kits) }. skillOf(key) -> the character's skill or nil; knownOf(key, spell) -> true when known; nameOf(key)
-- -> the profession's shown name (the sort of the groups).
function Camping.Rows(data, skillOf, knownOf, nameOf)
  local out = { kits = {}, mine = {}, others = {} }
  local cooking = skillOf("COOKING")
  for i, k in ipairs(data.kits) do
    -- the first kit comes with Cooking itself
    local known = knownOf("COOKING", k.spell) or (i == 1 and cooking ~= nil)
    out.kits[#out.kits + 1] = { item = k.item, spell = k.spell, skill = k.skill, slots = k.slots, key = "COOKING",
      blueprint = i > 1, state = Camping.State(k.skill, cooking, known) }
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
    for _, o in ipairs(data.objects[key]) do
      list[#list + 1] = { item = o.item, spell = o.spell, skill = o.skill, key = key,
        state = Camping.State(o.skill, skill, skill and knownOf(key, o.spell)) }
    end
  end
  return out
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

local STATE_COLOR = { known = "success", ready = "accent", locked = "text.muted", none = "text.muted" }

local function profName(key) return L:Term("PROF_" .. key) end

local function stateText(r)
  if r.state == "known" then return L.CAMP_STATE_KNOWN end
  if r.state == "ready" then return L.CAMP_STATE_READY end
  if r.state == "locked" then return L:F("CAMP_STATE_LOCKED", { skill = r.skill }) end
  return ""
end

local function caption(r)
  if r.slots then
    return L:F(r.blueprint and "CAMP_KIT_BLUEPRINT" or "CAMP_KIT_CAPTION", { skill = r.skill, n = r.slots })
  end
  return L:F("CAMP_OBJECT_CAPTION", { profession = profName(r.key), skill = r.skill })
end

local function itemName(id)
  local name, quality, icon = Compat.GetItemDisplay(id)
  if not name then Compat.RequestItem(id) end
  return name, quality, icon
end

local function tipLines(r)
  local name = itemName(r.item)
  local lines = { { name or ("#" .. r.item), "text.primary" }, { caption(r), "text.secondary" } }
  local state = stateText(r)
  if state ~= "" then lines[#lines + 1] = { state, STATE_COLOR[r.state] } end
  lines[#lines + 1] = { L.CAMP_TIP_BUFF, "text.muted", true }
  return lines
end

local function newRow(view)
  local row = CreateFrame("Button", nil, view.area.child)
  row:SetHeight(ROW)
  row.bg = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  Widgets.PaintOrHide(row.bg, nil)
  row.icon = Widgets.IconTile(row, 26)
  row.icon:SetPoint("LEFT", row, "LEFT", Theme.space[2], 0)
  row.state = fontString(row, "caption", "text.secondary")
  row.state:SetJustifyH("RIGHT")
  row.state:SetPoint("RIGHT", row, "RIGHT", -Theme.space[3], 0)
  row.title = fontString(row, "body", "text.primary")
  row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", Theme.space[3], 2)
  row.title:SetPoint("RIGHT", row.state, "LEFT", -Theme.space[3], 0)
  row.caption = fontString(row, "caption", "text.muted")
  row.caption:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
  row.caption:SetPoint("RIGHT", row.state, "LEFT", -Theme.space[3], 0)
  row:SetScript("OnEnter", function() Widgets.PaintOrHide(row.bg, "bg.hover") end)
  row:SetScript("OnLeave", function() Widgets.PaintOrHide(row.bg, nil) end)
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
  local rows = Camping.Rows(ns.Data.Guides.Camping, skillOf, knownOf, profName)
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
