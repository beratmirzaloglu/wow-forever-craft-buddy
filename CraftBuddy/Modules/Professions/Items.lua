-- Profession items (docs/24 §Meslek eşyaları, user request 2026-11-14): an Items tab on the professions some gear,
-- lure or enchantment makes easier, listing each one with what it adds, where it is got and a GPS button.
--
--   Gear, lures and enchantments that raise your Fishing
--   [icon] Nat Pagle's Extreme Angler FC-5000                      +25   [⌖]
--          Quest · Nat Pagle · Dustwallow Marsh
--   [icon] Strong Fishing Pole                         ✓ You have it  +5   [⌖]
--          Vendor · Lumak · Orgrimmar
--   [icon] Enchant Gloves - Fishing                                 +2
--          An enchanter puts it on gloves · Enchanting 145
--
-- The list is Logic.ProfessionItems over the shipped sources (Data/Recipes/Sources.lua: profItems, from CMaNGOS and
-- QuestieDB); what crafts an item comes from Data/Recipes. Forever's own gear has no source in the data: its bonus is
-- read from the game's tooltip, and an item whose tooltip does not name the profession is left out. Hovering a row
-- shows the game's item tooltip under CraftBuddy's. Nothing listens while the tab is hidden.
-- Learned in game (user report 2026-11-14: "smelting pants"; Forever's "Improved Smelting 01" is tied to no item in the
-- client tables): any item tooltip the player sees whose Equip: or Use: line names a profession, or smelting, is
-- remembered account-wide (CraftBuddyDB.global.professionItems) and listed on that profession's tab with its line. The
-- tooltip hook (TooltipDataProcessor) is installed while the Professions module is on, out of safe mode; each item is
-- read once a session.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type = ipairs, pairs, type

local Professions = ns.Modules.Professions
local Logic = Professions.Logic
local ProfPage = Professions.ProfPage
local Items = {}
Professions.Items = Items

Items.ROW = 44
Items.ICON = 28
-- The professions with items in the data (Sources.profItems; tests check it), and the word the English client's
-- tooltips name each with.
Items.KEYS = { FISHING = "Fishing", MINING = "Mining", HERBALISM = "Herbalism", SKINNING = "Skinning" }
-- The words a tooltip line names a profession by (Equip: / Use: lines); smelting is Mining's.
Items.WORDS = { FISHING = { "Fishing" }, MINING = { "Mining", "Smelt" }, HERBALISM = { "Herbalism", "Herb Gathering" },
  SKINNING = { "Skinning" } }
Items.TRIGGERS = { "equip:", "use:" }
local OWNER = "Professions.Items"

local views = {}
local crafted -- item -> { line, learn }: what a profession crafts (Data/Recipes), built once

local function M() return Professions.Module end

---------------------------------------------------------------------------
-- Learned from tooltips
---------------------------------------------------------------------------

-- What an item's tooltip says it does for a profession (pure): texts = its lines' left texts. -> { { key, bonus | nil,
-- text } }: an Equip: or Use: line naming a profession; bonus is the skill it adds ("+5"), nil for another effect
-- (smelting faster).
function Items.ProfessionLines(texts)
  local out = {}
  for i, text in ipairs(texts or {}) do
    local lower = i > 1 and type(text) == "string" and text:lower() or ""
    local trigger = false
    for _, t in ipairs(Items.TRIGGERS) do if lower:sub(1, #t) == t then trigger = true end end
    if trigger then
      for key, words in pairs(Items.WORDS) do
        for _, word in ipairs(words) do
          if lower:find(word:lower(), 1, true) then
            local skill = word == Items.KEYS[key] or word == "Herb Gathering"
            local n = skill and (text:match("%+%s*(%d+)") or text:match("by (%d+)")) or nil
            out[#out + 1] = { key = key, bonus = tonumber(n), text = text }
            break
          end
        end
      end
    end
  end
  return out
end

-- The items learned so far: item -> { key, bonus, text }.
function Items:Learned()
  if not ns.DB:IsReady() then return {} end
  local g = ns.DB.global
  if type(g.professionItems) ~= "table" then g.professionItems = {} end
  return g.professionItems
end

local hooked = false
local read = {} -- items whose tooltip was read this session

local function learning()
  local m = M()
  return m and m.enabled and not ns.Integrations:IsSafeMode()
end

-- An item's tooltip was shown: remember it when it names a profession.
function Items.Learn(itemID)
  if not learning() or type(itemID) ~= "number" or read[itemID] then return end
  local texts = Compat.GetItemTooltipTexts(itemID)
  if not texts or #texts == 0 then return end
  read[itemID] = true
  local store = Items:Learned()
  for _, l in ipairs(Items.ProfessionLines(texts)) do
    store[itemID] = { key = l.key, bonus = l.bonus, text = l.text }
    break
  end
end

function Items:Refresh()
  if learning() and not hooked then
    hooked = Compat.AddItemTooltipCall(function(_, id) Util.SafeCallAs("professions:items", Items.Learn, id) end)
  end
end

-- Every crafted item and the lowest skill that makes it.
local function craftedItems()
  if crafted then return crafted end
  crafted = {}
  for _, prof in ipairs(ns.Data.Professions) do
    if prof.group ~= ns.Data.Enums.PROFESSION_GROUP.GATHERING then
      for _, r in ipairs(M():RecipesFor(prof.skillLine)) do
        local learn = r.learn or r.yellow
        if r.item and not (crafted[r.item] and (crafted[r.item].learn or 0) <= (learn or 0)) then
          crafted[r.item] = { line = prof.skillLine, learn = learn }
        end
      end
    end
  end
  return crafted
end

-- An Enchanting recipe by its spell.
local function enchantRecipe(spell)
  for _, r in ipairs(M():RecipesFor(333)) do
    if r.spell == spell then return r end
  end
  return nil
end

-- The tab's list for a profession (also the tests'): entries, each with its bonus filled in where the data had none.
function Items:Entries(key)
  local prof = ns.Data.ProfessionByKey[key]
  if not prof then return {} end
  local list = Logic.ProfessionItems({ line = prof.skillLine, faction = ns.Services.Player:GetFactionCode(),
    sources = Professions.Missing:Sources(), crafted = craftedItems(), enchantRecipe = enchantRecipe,
    owned = function(id) return Compat.HasItem(id) end })
  local out, listed = {}, {}
  for _, e in ipairs(list) do
    if e.item then listed[e.item] = true end
    if not e.bonus and e.item then
      local loaded = Compat.GetItemDisplay(e.item) ~= nil
      if not loaded then Compat.RequestItem(e.item) end
      e.bonus = Compat.GetItemSkillBonus(e.item, Items.KEYS[key])
      -- Forever's own gear whose tooltip does not name the profession: not one of these
      if e.bonus or not loaded or not e.forever then out[#out + 1] = e end
    else
      out[#out + 1] = e
    end
  end
  -- what tooltips taught, not in the data
  for item, l in pairs(Items:Learned()) do
    if l.key == key and not listed[item] then
      out[#out + 1] = { item = item, kind = "equip", bonus = l.bonus, effect = l.text, learned = true, places = {}, kinds = {},
        owned = Compat.HasItem(item) }
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Words
---------------------------------------------------------------------------

local function look(e)
  if e.spell then
    return Compat.GetSpellName(e.spell) or e.name or ("#" .. e.spell), Compat.GetSpellIcon(e.spell), nil
  end
  local name, quality, icon = Compat.GetItemDisplay(e.item)
  return name or e.name or ("#" .. e.item), icon, quality or e.quality
end

local function zoneName(p)
  return p.dungeon or (p.m and Compat.GetMapName(p.m)) or "?"
end

-- Where it is got, in one line (also the tests').
function Items.SourceLine(e, target)
  if target then
    return L:F("MISSING_LINE_" .. target.kind:upper(), { name = (target.kind == "quest" and target.title or target.name) or "?",
      zone = zoneName(target) })
  end
  if e.world then return L:F("MISSING_WORLD_DROP", { n = e.world }) end
  if e.spell then
    return e.craft and e.craft.learn and L:F("ITEMS_ENCHANT_SKILL", { n = e.craft.learn }) or L.ITEMS_ENCHANT
  end
  if e.craft then
    local prof = ns.Data.ProfessionBySkillLine and ns.Data.ProfessionBySkillLine[e.craft.line]
    return L:F("ITEMS_CRAFTED", { profession = prof and L:Term("PROF_" .. prof.key) or "?", n = e.craft.learn or "?" })
  end
  if e.effect then return L:F("ITEMS_LEARNED", { text = e.effect }) end
  return e.forever and L.ITEMS_FOREVER or L.ITEMS_UNKNOWN
end

function Items.BonusText(e)
  if e.bonus then return L:F("ITEMS_BONUS", { n = e.bonus }) end
  return e.effect and "" or L.ITEMS_BONUS_UNKNOWN
end

local function tipLines(e)
  local name = look(e)
  local lines = { { name, "text.primary" } }
  lines[#lines + 1] = { L:F("ITEMS_TIP_BONUS", { bonus = Items.BonusText(e), kind = L["ITEMS_KIND_" .. e.kind:upper()] }), "accent" }
  if e.level and e.level > 1 then lines[#lines + 1] = { L:F("ITEMS_LEVEL", { n = e.level }), "text.secondary" } end
  if e.owned then lines[#lines + 1] = { L.ITEMS_OWNED, "success" } end
  for i, p in ipairs(e.places) do
    if i > 8 then
      lines[#lines + 1] = { L:F("MISSING_MORE", { n = #e.places - 8 }), "text.muted" }
      break
    end
    lines[#lines + 1] = { Items.SourceLine(e, p), "text.secondary" }
  end
  if #e.places == 0 then lines[#lines + 1] = { Items.SourceLine(e, nil), "text.secondary" } end
  if #e.places > 0 then lines[#lines + 1] = { L.MISSING_TIP_GO, "text.muted" } end
  return lines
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
  local p = Professions.Missing.Target(e, ns.Services.Position:Get())
  if not p then return end
  ns.Services.Waypoints:Set({ m = p.m, x = p.x / 100, y = p.y / 100 },
    L:F("MISSING_WAYPOINT", { recipe = (look(e)), place = p.kind == "quest" and p.name or (p.name or zoneName(p)) }))
end

local function newRow(view)
  local row = CreateFrame("Button", nil, view.area.child)
  row:SetHeight(Items.ROW)
  row.bg = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  Widgets.PaintOrHide(row.bg, nil)
  row.icon = Widgets.IconTile(row, Items.ICON)
  row.icon:SetPoint("LEFT", row, "LEFT", Theme.space[2], 0)
  row.go = UI.IconButton:Create(row, { icon = "target", tooltipKey = "MISSING_GO",
    onClick = function() if row.entry then Util.SafeCallAs("professions:items", go, row.entry) end end })
  row.go:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
  row.bonus = fontString(row, "numeric", "accent")
  row.bonus:SetJustifyH("RIGHT")
  row.bonus:SetPoint("RIGHT", row.go, "LEFT", -Theme.space[3], 0)
  row.owned = fontString(row, "caption", "success")
  row.owned:SetJustifyH("RIGHT")
  row.owned:SetPoint("RIGHT", row.bonus, "LEFT", -Theme.space[3], 0)
  row.title = fontString(row, "body", "text.primary")
  row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", Theme.space[3], 0)
  row.title:SetPoint("RIGHT", row.owned, "LEFT", -Theme.space[3], 0)
  row.caption = fontString(row, "caption", "text.muted")
  row.caption:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
  row.caption:SetPoint("RIGHT", row.bonus, "LEFT", -Theme.space[3], 0)
  row:SetScript("OnEnter", function() Widgets.PaintOrHide(row.bg, "bg.hover") end)
  row:SetScript("OnLeave", function() Widgets.PaintOrHide(row.bg, nil) end)
  row:RegisterForClicks("LeftButtonUp")
  row:SetScript("OnClick", function() if row.entry then Util.SafeCallAs("professions:items", go, row.entry) end end)
  UI.Tooltip:Attach(row, function() return row.entry and tipLines(row.entry) end)
  row:HookScript("OnEnter", function()
    local e = row.entry
    if e and e.item then UI.Tooltip:ShowItemUnder(e.item) end
  end)
  view.area:Wheel(row)
  return row
end

local function bindRow(row, e)
  row.entry = e
  local name, icon, quality = look(e)
  row.icon:SetIcon(icon)
  row.title:SetText(name)
  Widgets.TextColor(row.title, quality and ("quality." .. quality) or "text.primary")
  local target = Professions.Missing.Target(e, ns.Services.Position:Get())
  row.caption:SetText(Items.SourceLine(e, target))
  row.bonus:SetText(Items.BonusText(e))
  row.owned:SetText(e.owned and L.ITEMS_OWNED or "")
  row.go:SetEnabled(target ~= nil)
end

local function relayout(view)
  local entries = Items:Entries(view.key)
  local width = (view:GetWidth() or 0) - Theme.space[2]
  view.area.child:SetWidth(math.max(1, width))
  local y = 0
  view.rows = view.rows or {}
  for i, e in ipairs(entries) do
    local row = view.rows[i] or newRow(view)
    view.rows[i] = row
    bindRow(row, e)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
    row:SetPoint("RIGHT", view.area.child, "RIGHT", 0, 0)
    row:Show()
    y = y + Items.ROW + 2
  end
  for i = #entries + 1, #view.rows do view.rows[i]:Hide() end
  view.empty:SetShown(#entries == 0)
  if #entries == 0 then
    view.empty:ClearAllPoints()
    view.empty:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", Theme.space[2], 0)
    view.empty:SetPoint("RIGHT", view.area.child, "RIGHT", -Theme.space[2], 0)
    view.empty:SetText(L.ITEMS_NONE)
    y = Widgets.TextHeight(view.empty)
  end
  view.area:SetContentHeight(y)
  view.shown = entries
end

local function schedule(view)
  if view.pending then return end
  view.pending = true
  C_Timer.After(0, function()
    view.pending = false
    if view:IsVisible() or view.forced then Util.SafeCallAs("professions:items", relayout, view) end
  end)
end

local function create(parent, key)
  local space = Theme.space
  local view = CreateFrame("Frame", nil, parent)
  view.key = key
  view.subtitle = fontString(view, "caption", "text.secondary", true)
  view.subtitle:SetPoint("TOPLEFT", view, "TOPLEFT", space[2], -space[2])
  view.subtitle:SetPoint("RIGHT", view, "RIGHT", -space[2], 0)
  local function subtitle() view.subtitle:SetText(L:F("ITEMS_SUBTITLE", { profession = L:Term("PROF_" .. key) })) end
  subtitle()
  view.area = UI.ScrollArea:Create(view)
  view.area:SetPoint("TOPLEFT", view, "TOPLEFT", 0, -(space[2] + space[6]))
  view.area:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
  view.empty = fontString(view.area.child, "body", "text.muted", true)
  view:SetScript("OnSizeChanged", function() schedule(view) end)
  Widgets.FollowLanguage(view)
  view.Relayout = function() subtitle(); relayout(view) end
  view.subtitleRefresh = subtitle
  views[key] = view
  return view
end

ProfPage:RegisterView("items", {
  create = create,
  onShow = function(view)
    local function again() schedule(view) end
    local owner = OWNER .. "." .. view.key
    ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", again, owner)
    ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", function() view.subtitleRefresh(); again() end, owner)
    ns.Events:On("ITEM_DATA_LOAD_RESULT", again, owner)
    ns.Events:On("BAG_UPDATE_DELAYED", again, owner)
    ns.Events:On("PLAYER_EQUIPMENT_CHANGED", again, owner)
    relayout(view)
  end,
  onHide = function(view)
    local owner = OWNER .. "." .. view.key
    ns.Bus:UnlistenAll(owner)
    ns.Events:OffAll(owner)
  end,
})
for key in pairs(Items.KEYS) do
  ProfPage:AddTab(key, { id = "items", labelKey = "PROFPAGE_TAB_ITEMS", view = "items" })
end

-- Tests: a profession's tab, once built.
function Items:GetView(key) return views[key] end
