-- Disenchant (docs/26 §10.5, C3-8): a tab on the Enchanting page. It lists the green, blue and purple weapons and
-- armor in the bags that can be disenchanted (not locked, not on the ignore list) with what a vendor pays for each,
-- and one large button: "Disenchant <the next one>". The button is a secure action button (snippet-less, 01 "Secure
-- snippet"): type spell, Disenchant, with target-bag / target-slot (Disenchant.Arm), one item per click; it is set
-- again after each change of the bags, outside combat only. Right-click a row: ignore that item (modules.Professions.disenchantIgnore). The ignored items
-- in the bags are listed under the others, dimmed; right-click one to put it back (user request 2026-11-26). A row's
-- hover shows the game's tooltip of that very bag item under CraftBuddy's (Pawn's or ForeverGear's upgrade lines
-- with it).
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, type, tostring = ipairs, type, tostring

local Professions = ns.Modules.Professions
local ProfPage = Professions.ProfPage

local Disenchant = {}
Professions.Disenchant = Disenchant

Disenchant.SPELL = 13262
Disenchant.BUTTON = "CraftBuddyDisenchantButton"
Disenchant.GEAR = { [2] = true, [4] = true } -- weapon, armor
local ROW = 36

local function ignored()
  local db = Professions.Module.db
  db.disenchantIgnore = type(db.disenchantIgnore) == "table" and db.disenchantIgnore or {}
  return db.disenchantIgnore
end
-- The items kept out of the list ({ [itemID] = true }; also the panel beside the profession window's).
Disenchant.Ignored = ignored

-- The items to disenchant, in bag order (pure): items = Compat.GetBagSlot tables; classOf(itemID) -> classID;
-- skip = { [itemID] = true }.
function Disenchant.List(items, classOf, skip)
  local out = {}
  for _, item in ipairs(items or {}) do
    local q = item.quality
    if q and q >= 2 and q <= 4 and not item.locked and not (skip and skip[item.itemID]) and Disenchant.CanDisenchant(item.itemID) then
      if Disenchant.GEAR[classOf(item.itemID) or -1] then out[#out + 1] = item end
    end
  end
  return out
end

-- The ignored items among them (pure): one per item, in bag order.
function Disenchant.IgnoredList(items, classOf, skip)
  local out, seen = {}, {}
  for _, item in ipairs(Disenchant.List(items, classOf, nil)) do
    if skip and skip[item.itemID] and not seen[item.itemID] then
      seen[item.itemID] = true
      out[#out + 1] = item
    end
  end
  return out
end

-- Whether the game lets an item be disenchanted at all (Data/NoDisenchant.lua: the enchanting wands, PvP rewards...).
function Disenchant.CanDisenchant(itemID)
  local no = ns.Data.NoDisenchant
  return not (type(no) == "table" and no[itemID])
end

-- What disenchanting an item is worth on average (Logic.DisenchantYield at the cheapest prices), or nil.
function Disenchant.Value(itemID, quality)
  local ilvl = Compat.GetItemLevels(itemID)
  local classID = Compat.GetItemClass(itemID)
  local yield = Professions.Logic.DisenchantYield(ilvl, quality, classID == 2)
  if #yield == 0 then return nil end
  return Professions.Logic.DisenchantValue(yield, function(id) return (ns.Services.Prices:Cost(id, "cheapest")) end)
end

-- Arms a secure button to disenchant a bag item (nil: nothing); outside combat only.
function Disenchant.Arm(button, item)
  return Compat.SetSpellOnBagItem(button, Compat.GetSpellName(Disenchant.SPELL) or "Disenchant", item and item.bag,
    item and item.slot)
end

-- The same as a macro's words (for /craftbuddy debug and older tests).
function Disenchant.Macro(item, spellName)
  if not item then return "" end
  return "/cast " .. spellName .. "\n/use " .. item.bag .. " " .. item.slot
end

local function fontString(parent, token, color)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  Widgets.TextColor(fs, color)
  return fs
end

-- What a vendor pays or disenchanting brings, as the row's words and colour.
local function worth(itemID, quality)
  local sell = Compat.GetItemSellPrice(itemID)
  local de = Disenchant.Value(itemID, quality)
  if de and (not sell or de > sell) then
    return L:F("DE_WORTH_DE", { value = Compat.CoinText(de) or tostring(de) }), "success"
  elseif sell and sell > 0 then
    return L:F("DE_WORTH_SELL", { value = Compat.CoinText(sell) or tostring(sell) }), "text.secondary"
  end
  return "", "text.secondary"
end

local function tipLines(row)
  local n, quality = Compat.GetItemDisplay(row.itemID)
  return {
    { n or ("#" .. row.itemID), quality and ("quality." .. quality) or "text.primary" },
    { row.value:GetText() or "", "text.secondary" },
    { row.ignored and L.DE_TIP_RESTORE or L.DE_TIP_IGNORE, "text.muted" },
  }
end

local function newRow(view)
  local row = CreateFrame("Button", nil, view.area.child)
  row:SetHeight(ROW)
  row:RegisterForClicks("RightButtonUp")
  row.bg = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  Widgets.PaintOrHide(row.bg, nil)
  row.icon = Widgets.IconTile(row, 26)
  row.icon:SetPoint("LEFT", row, "LEFT", Theme.space[2], 0)
  row.name = fontString(row, "body", "text.primary")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", Theme.space[3], 0)
  row.value = fontString(row, "numeric", "text.secondary")
  row.value:SetJustifyH("RIGHT")
  row.value:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
  row.name:SetPoint("RIGHT", row.value, "LEFT", -Theme.space[3], 0)
  row:SetScript("OnEnter", function() Widgets.PaintOrHide(row.bg, "bg.hover") end)
  row:SetScript("OnLeave", function() Widgets.PaintOrHide(row.bg, nil) end)
  row:SetScript("OnClick", function()
    if row.itemID then
      ignored()[row.itemID] = (not row.ignored) or nil
      view:Relayout()
    end
  end)
  UI.Tooltip:Attach(row, function() return row.itemID and tipLines(row) or nil end, "ANCHOR_RIGHT")
  -- and the game's tooltip of that bag item under ours (Pawn's upgrade lines come with it)
  row:HookScript("OnEnter", function()
    if row.itemID then UI.Tooltip:ShowItemUnder(row.itemID, nil, row.at) end
  end)
  view.area:Wheel(row)
  return row
end

-- Fills the row at index i with a bag item; returns the next y.
local function bindRow(view, i, item, isIgnored, y)
  local row = view.rows[i] or newRow(view)
  view.rows[i] = row
  local n, quality, icon = Compat.GetItemDisplay(item.itemID)
  if not n then Compat.RequestItem(item.itemID) end
  row.itemID, row.ignored, row.at = item.itemID, isIgnored, { bag = item.bag, slot = item.slot }
  row.icon:SetIcon(icon)
  row.name:SetText(n or ("#" .. item.itemID))
  Widgets.TextColor(row.name, isIgnored and "text.muted" or (quality and ("quality." .. quality) or "text.primary"))
  local text, token = worth(item.itemID, quality)
  row.value:SetText(text)
  Widgets.TextColor(row.value, isIgnored and "text.muted" or token)
  row:SetAlpha(isIgnored and Disenchant.IGNORED_ALPHA or 1)
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  row:SetPoint("RIGHT", view.area.child, "RIGHT", 0, 0)
  row:Show()
  return y + ROW + 2
end
Disenchant.IGNORED_ALPHA = 0.7

local function relayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = 560 end
  view.area.child:SetWidth(width - Theme.space[2])
  local list = Disenchant.List(Compat.GetBagItems(), function(id) return (Compat.GetItemClass(id)) end, ignored())
  view.list = list
  local nextItem = list[1]
  local y = 0
  -- the button: set outside combat only
  if not view.button and not Compat.InCombat() then
    view.button = UI.Button:CreateMacro(view, { name = Disenchant.BUTTON, textKey = "DE_BUTTON_NONE", variant = "primary" })
  end
  local name = nextItem and (Compat.GetItemDisplay(nextItem.itemID)) or nil
  if view.button and not Compat.InCombat() then
    Disenchant.Arm(view.button, nextItem)
    view.button:SetTextKey(nextItem and "DE_BUTTON" or "DE_BUTTON_NONE", { name = name or "?" })
    view.button:ClearAllPoints()
    view.button:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
    view.button:SetWanted(nextItem ~= nil)
  end
  view.summary:ClearAllPoints()
  view.summary:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -(y + Theme.size.control + Theme.space[2]))
  view.summary:SetText(#list == 0 and L.DE_NONE or L:F("DE_SUMMARY", { n = #list }))
  y = y + Theme.size.control + Theme.space[2] + Widgets.TextHeight(view.summary) + Theme.space[3]
  view.rows = view.rows or {}
  local used = 0
  for _, item in ipairs(list) do
    used = used + 1
    y = bindRow(view, used, item, false, y)
  end
  view.hint:ClearAllPoints()
  view.hint:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -(y + Theme.space[2]))
  view.hint:SetShown(#list > 0)
  if #list > 0 then y = y + Theme.space[2] + Widgets.TextHeight(view.hint) end
  -- the ignored ones in the bags, under the rest: right-click puts one back
  local skipped = Disenchant.IgnoredList(Compat.GetBagItems(), function(id) return (Compat.GetItemClass(id)) end, ignored())
  view.ignoredList = skipped
  view.ignoredTitle:SetShown(#skipped > 0)
  view.ignoredHint:SetShown(#skipped > 0)
  if #skipped > 0 then
    y = y + Theme.space[4]
    view.ignoredTitle:SetText(Util.Upper(L:F("DE_IGNORED", { n = #skipped })))
    view.ignoredTitle:ClearAllPoints()
    view.ignoredTitle:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", Theme.space[2], -y)
    y = y + Widgets.TextHeight(view.ignoredTitle) + Theme.space[2]
    for _, item in ipairs(skipped) do
      used = used + 1
      y = bindRow(view, used, item, true, y)
    end
    view.ignoredHint:ClearAllPoints()
    view.ignoredHint:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -(y + Theme.space[2]))
    y = y + Theme.space[2] + Widgets.TextHeight(view.ignoredHint)
  end
  for i = used + 1, #view.rows do view.rows[i]:Hide() end
  view.area:SetContentHeight(y + Theme.space[4])
end

local function create(parent)
  local view = CreateFrame("Frame", nil, parent)
  view.area = UI.ScrollArea:Create(view)
  view.area:SetAllPoints(view)
  view.summary = fontString(view.area.child, "body", "text.secondary")
  view.hint = fontString(view.area.child, "caption", "text.muted")
  UI.Text.Set(view.hint, "DE_HINT")
  view.ignoredTitle = fontString(view.area.child, "overline", "text.muted")
  view.ignoredHint = fontString(view.area.child, "caption", "text.muted")
  UI.Text.Set(view.ignoredHint, "DE_IGNORED_HINT")
  view.Relayout = relayout
  Widgets.OnResized(view, function() relayout(view) end)
  Widgets.FollowLanguage(view)
  return view
end

local OWNER = "Professions.Disenchant"
ProfPage:RegisterView("disenchant", {
  create = create,
  onShow = function(view)
    local pending = false
    local function again()
      if pending then return end
      pending = true
      C_Timer.After(0.2, function() pending = false; Util.SafeCallAs("professions:disenchant", relayout, view) end)
    end
    ns.Events:On("BAG_UPDATE_DELAYED", again, OWNER)
    ns.Events:On("PLAYER_REGEN_ENABLED", again, OWNER)
    relayout(view)
  end,
  onHide = function() ns.Events:OffAll(OWNER) end,
})

-- Enchanting: the crafting tabs, its settings (the Enchant button's key and Alt + click to disenchant, Page.lua) and
-- Disenchant.
ProfPage.EXTRA.ENCHANTING = {
  { id = "settings", labelKey = "PROFPAGE_TAB_SETTINGS", cards = { "enchantKey", "altDisenchant" } },
  { id = "disenchant", labelKey = "PROFPAGE_TAB_DISENCHANT", view = "disenchant" },
}
