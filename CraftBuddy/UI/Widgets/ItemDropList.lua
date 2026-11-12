-- ItemDropList (04 §3): a list of items the player builds by dragging them out of the bags: a drop
-- box on top, then one row per item (icon, name in its quality color, ✕ to take it out), or one
-- line while the list is empty. It only reads what the cursor holds, so it works with any bag
-- addon and hooks nothing. An item the client has not cached yet shows as "item 6948" and fills
-- in once ITEM_DATA_LOAD_RESULT says it loaded.
--
--   local list = ns.UI.ItemDropList:Create(parent, {
--     dropKey = "CONV_DROP_HINT",             -- the drop box's text
--     emptyKey = "CONV_JUNK_NEVER_EMPTY",     -- the line while the list is empty
--     onDrop = function(itemID, link) end,    -- an item was dropped on the box; the cursor is cleared
--     onRemove = function(itemID) end,        -- ✕ on a row
--   })
--   list:SetItems({ 6948, 3300 })             -- the list keeps no data of its own: the caller sets
--                                             -- the items again after onDrop / onRemove
--   list:GetHeight()                          -- box + rows, set by SetItems
--   list:SetEnabled(false)                    -- dimmed, no drops, no removals
--
-- With spells = true it also takes a spell dragged out of the spellbook (P12-11, V53): entries are
-- then { kind = "item" | "spell", id } as well as plain item IDs, onDrop(id, link, kind) and
-- onRemove(id, kind) say which kind, and a spell row shows its name in the primary text colour.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local ipairs, pairs, next, type, math_max = ipairs, pairs, next, type, math.max

local ItemDropList = {}
ns.UI.ItemDropList = ItemDropList

local OWNER = "UI.ItemDropList"
local FALLBACK_ICON = 134400 -- question mark

---------------------------------------------------------------------------
-- Items waiting for the client's cache: itemID -> { [list] = true } (lists held weakly).
-- The event is listened to only while something waits.
---------------------------------------------------------------------------

local waiting = {}
local listening = false

local function onItemLoaded(itemID)
  local lists = waiting[itemID]
  if not lists then return end
  waiting[itemID] = nil
  for list in pairs(lists) do list:Refresh() end
  if next(waiting) == nil and listening then
    listening = false
    ns.Events:Off("ITEM_DATA_LOAD_RESULT", OWNER)
  end
end

local function waitFor(itemID, list)
  local lists = waiting[itemID]
  if not lists then
    lists = setmetatable({}, { __mode = "k" })
    waiting[itemID] = lists
    Compat.RequestItem(itemID)
  end
  lists[list] = true
  if not listening then
    listening = true
    ns.Events:On("ITEM_DATA_LOAD_RESULT", onItemLoaded, OWNER)
  end
end

---------------------------------------------------------------------------
-- Drop box
---------------------------------------------------------------------------

-- What the cursor holds that the list takes: id, link, kind ("item" | "spell"), or nil.
local function held(list)
  local itemID, link = Compat.GetCursorItem()
  if itemID then return itemID, link, "item" end
  if list.spells then
    local spellID = Compat.GetCursorSpell()
    if spellID then return spellID, nil, "spell" end
  end
end

local function paintBox(box)
  local ready = box.hovered and box.list.enabled and held(box.list) ~= nil
  Widgets.SetSurface(box, ready and "accent.soft" or nil, ready and "accent.rim" or "border.strong")
  Widgets.TextColor(box.label, ready and "text.primary" or "text.muted")
end

local function drop(box)
  local list = box.list
  if not list.enabled then return end
  local id, link, kind = held(list)
  if not id then return end
  Compat.ClearCursor()
  if list.onDrop then Util.SafeCallKeep("widgets:itemdroplist", list.onDrop, id, link, kind) end
  paintBox(box)
end

local function createBox(list, dropKey)
  local box = CreateFrame("Button", nil, list)
  box.list = list
  Widgets.Surface(box, "control")
  box:SetHeight(Theme.size.control)
  box:SetPoint("TOPLEFT", list, "TOPLEFT", 0, 0)
  box:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, 0)
  box.label = box:CreateFontString(nil, "OVERLAY")
  box.label:SetFontObject(Theme.font("caption"))
  box.label:SetPoint("CENTER", box, "CENTER", 0, 0)
  ns.UI.Text.Set(box.label, dropKey)
  box:RegisterForClicks("LeftButtonUp")
  box:SetScript("OnReceiveDrag", drop)
  box:SetScript("OnClick", drop) -- a click while the cursor holds an item drops it too
  box:SetScript("OnEnter", function(self) self.hovered = true; paintBox(self) end)
  box:SetScript("OnLeave", function(self) self.hovered = false; paintBox(self) end)
  paintBox(box)
  return box
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------

local function createRow(list)
  local row = CreateFrame("Frame", nil, list)
  row:SetHeight(Theme.size.rowCompact)
  row.tile = Widgets.IconTile(row, Theme.icon.category)
  row.tile:SetPoint("LEFT", row, "LEFT", 0, 0)
  row.remove = ns.UI.IconButton:Create(row, {
    icon = "close", tooltipKey = "ITEMLIST_REMOVE",
    onClick = function()
      if list.onRemove and row.itemID then Util.SafeCallKeep("widgets:itemdroplist", list.onRemove, row.itemID, row.kind) end
    end,
  })
  row.remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  row.name = row:CreateFontString(nil, "OVERLAY")
  row.name:SetFontObject(Theme.font("body"))
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.name:SetPoint("LEFT", row.tile, "RIGHT", Theme.space[2], 0)
  row.name:SetPoint("RIGHT", row.remove, "LEFT", -Theme.space[2], 0)
  return row
end

-- entry: an item ID, or { kind = "item" | "spell", id }.
local function bindRow(list, row, entry)
  local kind, itemID = "item", entry
  if type(entry) == "table" then kind, itemID = entry.kind, entry.id end
  row.itemID, row.kind = itemID, kind
  if kind == "spell" then
    row.tile:SetIcon(Compat.GetSpellIcon(itemID) or FALLBACK_ICON)
    row.quality, row.loading = nil, nil
    row.name:SetText(Compat.GetSpellName(itemID) or L:F("SPELL_ID", { id = itemID }))
    Widgets.TextColor(row.name, "text.primary")
    return
  end
  local name, quality, icon = Compat.GetItemDisplay(itemID)
  row.tile:SetIcon(icon or FALLBACK_ICON)
  row.quality = quality
  if name then
    row.name:SetText(name)
    Widgets.TextColorRGB(row.name, Theme.qualityColor(quality))
    row.loading = nil
  else
    row.name:SetText(L:F("ITEM_ID", { id = itemID }))
    Widgets.TextColor(row.name, "text.muted")
    row.loading = true
    waitFor(itemID, list)
  end
end

---------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------

local Methods = {}

-- The entries to show, in this order: item IDs, or { kind, id } on a list that takes spells. The
-- list copies the array.
function Methods:SetItems(items)
  local copy = {}
  for i, entry in ipairs(items or {}) do copy[i] = entry end
  self.items = copy
  self:Refresh()
end

function Methods:GetItems()
  return self.items
end

-- Binds every row again (names that loaded, the language) and sizes the list.
function Methods:Refresh()
  local step = Theme.size.rowCompact
  local top = Theme.size.control + Theme.space[2]
  for i, itemID in ipairs(self.items) do
    local row = self.rows[i]
    if not row then
      row = createRow(self)
      self.rows[i] = row
    end
    bindRow(self, row, itemID)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(top + (i - 1) * step))
    row:SetPoint("RIGHT", self, "RIGHT", 0, 0)
    row.remove:SetEnabled(self.enabled)
    row:Show()
  end
  for i = #self.items + 1, #self.rows do
    self.rows[i].itemID = nil
    self.rows[i]:Hide()
  end
  self.empty:SetShown(#self.items == 0)
  self:SetHeight(top + math_max(#self.items, 1) * step)
end
Methods.Relayout = Methods.Refresh -- Widgets.FollowLanguage

-- A disabled list is dimmed and takes no drops and no removals (its card is switched off).
function Methods:SetEnabled(enabled)
  self.enabled = enabled ~= false
  self:SetAlpha(self.enabled and 1 or Theme.alpha.disabled)
  paintBox(self.box)
  for _, row in ipairs(self.rows) do row.remove:SetEnabled(self.enabled) end
end

function Methods:IsEnabled()
  return self.enabled
end

-- The row showing an item (or, with kind "spell", a spell), or nil (tests, debugging).
function Methods:GetRow(id, kind)
  for _, row in ipairs(self.rows) do
    if row:IsShown() and row.itemID == id and (kind == nil or row.kind == kind) then return row end
  end
end

-- opts: dropKey, emptyKey, onDrop(id, link, kind), onRemove(id, kind), spells
function ItemDropList:Create(parent, opts)
  opts = opts or {}
  local list = CreateFrame("Frame", nil, parent)
  Widgets.Mix(list, Methods)
  list.onDrop, list.onRemove, list.spells = opts.onDrop, opts.onRemove, opts.spells == true
  list.items, list.rows, list.enabled = {}, {}, true
  list.box = createBox(list, opts.dropKey or "ITEMLIST_DROP")
  list.empty = list:CreateFontString(nil, "OVERLAY")
  list.empty:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(list.empty, "text.muted")
  list.empty:SetJustifyH("LEFT")
  list.empty:SetPoint("LEFT", list, "TOPLEFT", 0, -(Theme.size.control + Theme.space[2] + Theme.size.rowCompact / 2))
  ns.UI.Text.Set(list.empty, opts.emptyKey or "ITEMLIST_EMPTY")
  list:Refresh()
  Widgets.FollowLanguage(list)
  return list
end
