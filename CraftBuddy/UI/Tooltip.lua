-- CraftBuddyTooltip: CraftBuddy's own GameTooltip, so nothing is added to the shared GameTooltip that other
-- addons hook (docs/12-COMPATIBILITY.md §2). Lines take Theme color tokens; every line gets a
-- Turkish-capable copy of its font (ADR-014). Format: docs/04-UI-UX.md §6.
--
--   ns.UI.Tooltip:Show(owner, "ANCHOR_RIGHT", {
--     { "Goldshire", "text.primary" },                        -- the first line is the title
--     { "CraftBuddy waypoint", "accent" },
--     { spacer = true },                                       -- an empty line between groups
--     { "Mining", "text.primary", right = "62/75", rightToken = "text.muted" },   -- two columns
--     { "A long explanation …", "text.secondary", wrap = true },
--   })
--   ns.UI.Tooltip:HideFor(owner)                               -- hides it only if owner shows it
--
--   ns.UI.Tooltip:Attach(frame, "ACTION_WAYPOINT")             -- a locale key: one title line
--   ns.UI.Tooltip:Attach(frame, function(frame) return lines end, "ANCHOR_TOP")
--   ns.UI.Tooltip.Simple("TITLE_KEY", "BODY_KEY", args)       -- title + wrapped explanation
--
-- Attach hooks OnEnter / OnLeave (the frame's own scripts keep running) and reads the source at
-- every hover, so it is always in the current language. Disabled buttons need
-- SetMotionScriptsWhileDisabled(true) to show it; the widgets do that.
local ADDON_NAME, ns = ...

local Theme, Util = ns.UI.Theme, ns.Util
local L = ns.L
local ipairs, pairs, pcall, type = ipairs, pairs, pcall, type

local Tooltip = {}
ns.UI.Tooltip = Tooltip

local NAME = "CraftBuddyTooltip"
local SPACER = " " -- AddLine skips empty strings
local frame

function Tooltip:Get()
  if not frame then frame = CreateFrame("GameTooltip", NAME, UIParent, "GameTooltipTemplate") end
  return frame
end

---------------------------------------------------------------------------
-- A line on someone else's tooltip (the game's GameTooltip: flight map, item, unit tooltips). The game draws it in
-- FRIZQT, which has no ğ Ğ ş Ş İ ı (ADR-014: user report 2026-11-15, "Uçu□:" on the flight map). A line with one of
-- them gets a Turkish-capable copy of its font; the game's font goes back when that tooltip is cleared or hides, so
-- whatever the next owner writes on that line keeps the game's look.
---------------------------------------------------------------------------

Tooltip.TURKISH_ONLY = { "ğ", "Ğ", "ş", "Ş", "İ", "ı" } -- letters FRIZQT draws as boxes

-- Whether a text has a letter the game's font cannot draw.
function Tooltip.NeedsTurkishFont(text)
  if type(text) ~= "string" then return false end
  for _, letter in ipairs(Tooltip.TURKISH_ONLY) do
    if text:find(letter, 1, true) then return true end
  end
  return false
end

local swapped = setmetatable({}, { __mode = "k" }) -- tooltip -> { [fontString] = the game's font object }
local watched = setmetatable({}, { __mode = "k" })

local function giveBack(tt)
  local list = swapped[tt]
  if not list then return end
  swapped[tt] = nil
  for fs, font in pairs(list) do pcall(fs.SetFontObject, fs, font) end
end

local function watch(tt)
  if watched[tt] or type(tt.HookScript) ~= "function" then return end
  watched[tt] = true
  pcall(tt.HookScript, tt, "OnTooltipCleared", giveBack)
  pcall(tt.HookScript, tt, "OnHide", giveBack)
end

-- Adds a line to another tooltip (AddLine's arguments) in a font that draws it.
function Tooltip.AddForeignLine(tt, text, r, g, b, wrap)
  if type(tt) ~= "table" or type(tt.AddLine) ~= "function" then return end
  tt:AddLine(text, r, g, b, wrap)
  if not Tooltip.NeedsTurkishFont(text) then return end
  local name = type(tt.GetName) == "function" and tt:GetName()
  local n = type(tt.NumLines) == "function" and tt:NumLines()
  local fs = type(name) == "string" and n and _G[name .. "TextLeft" .. n]
  if type(fs) ~= "table" or type(fs.SetFontObject) ~= "function" then return end
  local list = swapped[tt] or {}
  if list[fs] == nil then list[fs] = fs.GetFontObject and fs:GetFontObject() or GameTooltipText end
  swapped[tt] = list
  fs:SetFontObject(Theme.turkishFontFor(fs))
  watch(tt)
end

local function addLine(tt, line)
  if line.spacer then
    tt:AddLine(SPACER)
    return
  end
  if not line[1] or line[1] == "" then return end
  local r, g, b = Theme.color(line[2] or "text.primary")
  if line.right then
    local rr, rg, rb = Theme.color(line.rightToken or "text.secondary")
    tt:AddDoubleLine(line[1], line.right, r, g, b, rr, rg, rb)
  else
    tt:AddLine(line[1], r, g, b, line.wrap)
  end
end

-- lines: { { text, colorToken, wrap?, right?, rightToken? } | { spacer = true }, ... }; lines
-- without text are skipped.
-- Every line in a font that draws Turkish letters (ADR-014).
local function turkishFonts(tt)
  for i = 1, (tt:NumLines() or 0) do
    for _, side in ipairs({ "TextLeft", "TextRight" }) do
      local fs = _G[NAME .. side .. i]
      if fs then fs:SetFontObject(Theme.turkishFontFor(fs)) end
    end
  end
end

-- 4.0 (ADR-095): CraftBuddy's own frames out in the game say they are CraftBuddy's, so a player who did not set them
-- up knows where they come from. withHint: also how to turn them off (for frames whose lines do not say it already).
-- Appends to lines and returns them.
function Tooltip.Signature(lines, featureKey, withHint)
  lines[#lines + 1] = { L:F("TOOLTIP_SIGNATURE", { feature = L[featureKey] }), "accent" }
  if withHint then lines[#lines + 1] = { L.TOOLTIP_SIGNATURE_HINT, "text.muted" } end
  return lines
end

function Tooltip:Show(owner, anchor, lines)
  if type(anchor) == "table" then anchor, lines = lines, anchor end -- (owner, lines, anchor) works too
  local tt = self:Get()
  tt:SetOwner(owner, anchor or "ANCHOR_RIGHT")
  tt:ClearLines()
  for _, line in ipairs(lines) do addLine(tt, line) end
  turkishFonts(tt)
  tt:Show()
  return tt
end

-- A spell's own tooltip (the client's lines), then CraftBuddy's lines under it, for owner. Without the client's
-- SetSpellByID (or for an unknown spell) only `fallback` and the lines show.
function Tooltip:ShowSpell(owner, anchor, spellID, lines, fallback)
  local tt = self:Get()
  tt:SetOwner(owner, anchor or "ANCHOR_RIGHT")
  tt:ClearLines()
  local ok = type(tt.SetSpellByID) == "function" and pcall(tt.SetSpellByID, tt, spellID)
  if not ok or (tt:NumLines() or 0) == 0 then
    tt:ClearLines()
    if fallback then addLine(tt, { fallback, "text.primary" }) end
  end
  for _, line in ipairs(lines or {}) do addLine(tt, line) end
  turkishFonts(tt)
  tt:Show()
  return tt
end

-- The game's own tooltip of an item under CraftBuddyTooltip (the Missing recipes rows: the item's name, stats, level
-- and what other addons add to item tooltips, Pawn or ForeverGear's upgrades; user request 2026-11-13). A second
-- GameTooltip of CraftBuddy's own, so the shared GameTooltip is left alone; it goes with CraftBuddyTooltip.
local ITEM_NAME = "CraftBuddyItemTooltip"
local itemTip
-- compareID: what Shift compares with the worn items, when that is not the item shown (a recipe item: what it makes;
-- user report 2026-11-16: Shift did nothing on a vendor's plans).
-- at = { bag, slot }: the item in that bag slot itself (its random suffix, its durability), else by its ID.
function Tooltip:ShowItemUnder(itemID, compareID, at)
  if not (frame and frame:IsShown() and itemID) then return nil end
  if not itemTip then
    itemTip = CreateFrame("GameTooltip", ITEM_NAME, UIParent, "GameTooltipTemplate")
    itemTip:SetClampedToScreen(true)
    frame:HookScript("OnHide", function() itemTip:Hide() end)
    itemTip:HookScript("OnHide", function() Tooltip:Compare(nil) end)
    -- Shift held: what the character wears in that slot beside it (user request 2026-11-16)
    itemTip:HookScript("OnUpdate", function()
      local want = itemTip.compareID ~= nil and ns.Compat.IsShiftKeyDown() == true
      if want ~= (itemTip.comparing == true) then Tooltip:Compare(want and itemTip.compareID or nil) end
    end)
  end
  itemTip.compareID, itemTip.comparing = compareID or itemID, nil
  Tooltip:Compare(nil)
  itemTip:SetOwner(frame, "ANCHOR_NONE")
  itemTip:ClearAllPoints()
  itemTip:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -Theme.space[1])
  local ok = false
  if at and type(itemTip.SetBagItem) == "function" then
    ok = pcall(itemTip.SetBagItem, itemTip, at.bag, at.slot) and (itemTip:NumLines() or 0) > 0
  end
  if not ok then ok = type(itemTip.SetItemByID) == "function" and pcall(itemTip.SetItemByID, itemTip, itemID) end
  if not ok or (itemTip:NumLines() or 0) == 0 then
    itemTip:Hide()
    return nil
  end
  itemTip:Show()
  return itemTip
end

function Tooltip:GetItemTooltip() return itemTip end

-- The worn slots an item would go in (inventory slot IDs), by its equip location.
Tooltip.EQUIP_SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 }, INVTYPE_CHEST = { 5 },
  INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
  INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 },
  INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
  INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 }, INVTYPE_TABARD = { 19 },
}

local COMPARE_NAME = "CraftBuddyCompareTooltip"
local compareTips = {}

local function compareTip(i)
  local tip = compareTips[i]
  if not tip then
    tip = CreateFrame("GameTooltip", COMPARE_NAME .. i, UIParent, "GameTooltipTemplate")
    tip:SetClampedToScreen(true)
    tip.header = tip:CreateFontString(nil, "OVERLAY")
    tip.header:SetFontObject(Theme.font("caption"))
    tip.header:SetPoint("BOTTOMLEFT", tip, "TOPLEFT", 4, 2)
    compareTips[i] = tip
  end
  return tip
end

-- What changes when an item replaces a worn one (pure): { { key, delta } } of the stats that differ, the damage per
-- second first, then the primary stats in the game's order, then the rest by key. new, worn: Compat.GetItemStats.
Tooltip.STAT_ORDER = { "ITEM_MOD_DAMAGE_PER_SECOND_SHORT", "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT",
  "ITEM_MOD_STAMINA_SHORT", "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPIRIT_SHORT", "RESISTANCE0_NAME" }
function Tooltip.StatDelta(new, worn)
  local delta, keys = {}, {}
  for key, v in pairs(new or {}) do delta[key] = v end
  for key, v in pairs(worn or {}) do delta[key] = (delta[key] or 0) - v end
  local rank = {}
  for i, key in ipairs(Tooltip.STAT_ORDER) do rank[key] = i end
  for key, d in pairs(delta) do
    if math.abs(d) >= 0.05 then keys[#keys + 1] = key end
  end
  table.sort(keys, function(a, b)
    local ra, rb = rank[a] or 100, rank[b] or 100
    if ra ~= rb then return ra < rb end
    return a < b
  end)
  local out = {}
  for i, key in ipairs(keys) do out[i] = { key = key, delta = delta[key] } end
  return out
end

-- A stat's name: CraftBuddy's term for the common ones (Turkish too), else the game's own string.
Tooltip.STAT_TERMS = {
  ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "STAT_DPS", ITEM_MOD_STRENGTH_SHORT = "STAT_STRENGTH",
  ITEM_MOD_AGILITY_SHORT = "STAT_AGILITY", ITEM_MOD_STAMINA_SHORT = "STAT_STAMINA",
  ITEM_MOD_INTELLECT_SHORT = "STAT_INTELLECT", ITEM_MOD_SPIRIT_SHORT = "STAT_SPIRIT", RESISTANCE0_NAME = "STAT_ARMOR",
}
function Tooltip.StatName(key)
  local term = Tooltip.STAT_TERMS[key]
  if term then return L:Term(term) end
  local game = _G[key]
  if type(game) == "string" and game ~= "" then return game end
  return (key:gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):gsub("_", " "):lower())
end

-- "+5 Agility" / "-7,2 Damage per second": one decimal for a fraction (DPS), whole numbers otherwise.
function Tooltip.StatLine(entry)
  local d = entry.delta
  local whole = math.abs(d - math.floor(d + 0.5)) < 0.05
  local value = Util.FormatNumber(math.abs(d), whole and 0 or 1)
  return L:F("TOOLTIP_STAT_DELTA", { sign = d > 0 and "+" or "-", value = value, stat = Tooltip.StatName(entry.key) })
end

-- The stat changes at the bottom of a worn item's tooltip (what the game's own comparison shows; user request
-- 2026-11-16), when both items' stats are known.
local function addStatChanges(tip, itemID, slot)
  if type(GetInventoryItemLink) ~= "function" then return end
  local ok, worn = pcall(GetInventoryItemLink, "player", slot)
  local newStats, wornStats = ns.Compat.GetItemStats(itemID), ok and worn and ns.Compat.GetItemStats(worn)
  if not (newStats and wornStats) then return end
  local list = Tooltip.StatDelta(newStats, wornStats)
  if #list == 0 then return end
  tip:AddLine(SPACER)
  local hr, hg, hb = Theme.color("accent")
  tip:AddLine(L.TOOLTIP_STAT_CHANGES, hr, hg, hb, true)
  for _, entry in ipairs(list) do
    local r, g, b = Theme.color(entry.delta > 0 and "success" or "danger")
    tip:AddLine(Tooltip.StatLine(entry), r, g, b)
  end
  tip:Show() -- measures the new lines
end

-- The worn items an item compares with: { slot, ... } that hold something.
function Tooltip.CompareSlots(itemID)
  local info = ns.Compat.GetItemEquipInfo(itemID)
  local slots = info and Tooltip.EQUIP_SLOTS[info.equipLoc]
  local out = {}
  if not slots or type(GetInventoryItemLink) ~= "function" then return out end
  for _, slot in ipairs(slots) do
    local ok, link = pcall(GetInventoryItemLink, "player", slot)
    if ok and link then out[#out + 1] = slot end
  end
  return out
end

-- Shows (itemID) or hides (nil) the worn items beside the item tooltip, right of it and of CraftBuddyTooltip
-- (left when the screen has no room). Returns how many are shown.
function Tooltip:Compare(itemID)
  for _, tip in ipairs(compareTips) do tip:Hide() end
  if itemTip then itemTip.comparing = itemID ~= nil end
  if not (itemID and itemTip and itemTip:IsShown()) then return 0 end
  local slots = Tooltip.CompareSlots(itemID)
  local right = math.max(itemTip.GetRight and itemTip:GetRight() or 0, frame and frame.GetRight and frame:GetRight() or 0)
  local screen = UIParent.GetRight and UIParent:GetRight() or 0
  local shown, prev = 0, nil
  for i, slot in ipairs(slots) do
    local tip = compareTip(i)
    tip:SetOwner(itemTip, "ANCHOR_NONE")
    local ok = type(tip.SetInventoryItem) == "function" and pcall(tip.SetInventoryItem, tip, "player", slot)
    if ok and (tip:NumLines() or 0) > 0 then
      addStatChanges(tip, itemID, slot)
      tip.header:SetText(L.TOOLTIP_EQUIPPED)
      tip.header:SetTextColor(Theme.color("text.muted"))
      tip:ClearAllPoints()
      local leftSide = screen > 0 and right + 2 * (tip.GetWidth and tip:GetWidth() or 0) > screen
      if prev then
        if leftSide then tip:SetPoint("TOPRIGHT", prev, "TOPLEFT", -Theme.space[1], 0)
        else tip:SetPoint("TOPLEFT", prev, "TOPRIGHT", Theme.space[1], 0) end
      elseif leftSide then
        tip:SetPoint("TOPRIGHT", itemTip, "TOPLEFT", -Theme.space[1], 0)
      else
        local gap = math.max(0, right - (itemTip.GetRight and itemTip:GetRight() or right))
        tip:SetPoint("TOPLEFT", itemTip, "TOPRIGHT", gap + Theme.space[1], 0)
      end
      tip:Show()
      prev, shown = tip, shown + 1
    else
      tip:Hide()
    end
  end
  return shown
end

function Tooltip:Hide()
  if frame then frame:Hide() end
end

-- true while the tooltip is shown for this owner.
function Tooltip:IsOwnedBy(owner)
  return frame ~= nil and frame:IsShown() and frame:GetOwner() == owner
end

function Tooltip:HideFor(owner)
  if self:IsOwnedBy(owner) then frame:Hide() end
end

-- A title and a wrapped explanation, both from locale keys (bodyKey optional).
function Tooltip.Simple(titleKey, bodyKey, args)
  local lines = { { L:F(titleKey, args), "text.primary" } }
  if bodyKey then lines[2] = { L:F(bodyKey, args), "text.secondary", wrap = true } end
  return lines
end

-- Lines for a source: a locale key, a lines table, or function(frame) -> lines (nil: no tooltip).
function Tooltip.Resolve(source, owner)
  if type(source) == "string" then return { { L[source], "text.primary" } } end
  if type(source) == "function" then
    local ok, lines = Util.SafeCallAs("ui:tooltip", source, owner)
    return ok and lines or nil
  end
  return source
end

local function onEnter(self)
  local lines = Tooltip.Resolve(self.craftbuddyTooltip, self)
  if lines and #lines > 0 then Tooltip:Show(self, self.craftbuddyTooltipAnchor or "ANCHOR_RIGHT", lines) end
end

local function onLeave(self)
  Tooltip:HideFor(self)
end

-- Shows a tooltip while the mouse is over frame; Attach again to change the source (nil: none).
function Tooltip:Attach(target, source, anchor)
  target.craftbuddyTooltip, target.craftbuddyTooltipAnchor = source, anchor
  if not target.craftbuddyTooltipHooked then
    target.craftbuddyTooltipHooked = true
    target:HookScript("OnEnter", onEnter)
    target:HookScript("OnLeave", onLeave)
  end
  return target
end
