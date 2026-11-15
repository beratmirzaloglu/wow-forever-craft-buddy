-- Material and recipe tooltips (docs/26 §4.3 #3, C3-6), switch professions.tooltips (off by default). On an item's
-- tooltip, after the game's lines:
--   CraftBuddy · Tailoring guide: 34 more needed          a reagent the whole way to 300 needs (CraftViews.Compute)
--   CraftBuddy · Blacksmithing guide: 900 more Copper Bar needed · smelt 900 of these
--                                                         the ore a needed bar is smelted from (Mining's recipes,
--                                                         two steps: Bronze Bar -> Copper Bar -> Copper Ore; user
--                                                         request 2026-11-14)
--   CraftBuddy · Known by Bren                            a recipe item: which of your characters know it
--   CraftBuddy · Not known by your characters
--   CraftBuddy · Disenchant: ≈ 18s 50c                    its own switch, professions.disenchantTip (off by default,
--                                                         with or without Enchanting; user request 2026-11-14)
-- The hook is the client's TooltipDataProcessor (never GameTooltip's methods); it is installed the first time the
-- switch turns on and returns at once while off. The guide's needs are worked out once per profession and kept until
-- the skill, the known recipes or the bags change.
local ADDON_NAME, ns = ...

local Theme, Compat = ns.UI.Theme, ns.Compat
local L = ns.L
local ipairs, pairs, type = ipairs, pairs, type

local Professions = ns.Modules.Professions
local Tooltips = {}
Professions.Tooltips = Tooltips

local OWNER = "Professions.Tooltips"
local hooked, listening = false, false
local needs -- itemID -> { { key, n } }, nil until asked
local recipeOf -- recipe itemID -> spell

local function switch(key)
  local m = Professions.Module
  return m.enabled and m.db[key] and m.db[key].enabled == true and not ns.Integrations:IsSafeMode()
end

-- The material and recipe lines; the disenchant value line. Either one hooks the tooltips.
local function lines() return switch("tooltips") end
local function value() return switch("disenchantTip") end
local function on() return lines() or value() end

-- itemID -> spell of the recipe it teaches, from Data/Recipes (built once).
local function recipeItems()
  if recipeOf then return recipeOf end
  recipeOf = {}
  for _, prof in ipairs(ns.Data.Professions) do
    for _, r in ipairs(Professions.Module:RecipesFor(prof.skillLine)) do
      if r.recipeItem then recipeOf[r.recipeItem] = r.spell end
    end
  end
  return recipeOf
end

-- What the guides of this character's crafting professions still need, by item.
function Tooltips.Needs()
  if needs then return needs end
  needs = {}
  for _, p in ipairs(ns.Services.Player:GetProfessions()) do
    local prof = ns.Data.ProfessionByKey[p.key]
    if prof and prof.group ~= "gathering" and p.key ~= "FISHING" and p.rank and p.rank < 300 then
      local c = Professions.CraftViews.Compute(p.key)
      for id, n in pairs(c.path.reagents) do
        local missing = n - Compat.GetItemCountAll(id)
        if missing > 0 then
          needs[id] = needs[id] or {}
          needs[id][#needs[id] + 1] = { key = p.key, n = missing }
        end
      end
    end
  end
  Tooltips.AddSmelting(needs, Tooltips.SmeltRecipes())
  return needs
end

-- Mining's smelting recipes by what they make: item -> { made, reagents } (the lowest skill when several make it).
local smelts
function Tooltips.SmeltRecipes()
  if smelts then return smelts end
  smelts = {}
  local best = {}
  for _, r in ipairs(Professions.Module:RecipesFor(186)) do
    local learn = r.learn or r.yellow or 1
    if r.item and #r.reagents > 0 and (not best[r.item] or learn < best[r.item]) then
      best[r.item] = learn
      smelts[r.item] = { made = r.made or 1, reagents = r.reagents }
    end
  end
  return smelts
end

Tooltips.SMELT_STEPS = 2 -- Bronze Bar -> Copper Bar -> Copper Ore

-- Adds to needs what the needed bars are smelted from (pure): needs = item -> { { key, n } }, smelt = item -> { made,
-- reagents }. A reagent's entry: { key, n = how many of the guide's item, via = that item, count = how many of this }.
function Tooltips.AddSmelting(needs, smelt)
  local queue = {}
  for id, list in pairs(needs) do
    for _, need in ipairs(list) do
      if not need.via then queue[#queue + 1] = { id = id, key = need.key, n = need.n, via = id, count = need.n, step = 0 } end
    end
  end
  local i = 1
  while queue[i] do
    local q = queue[i]
    i = i + 1
    local s = smelt[q.id]
    if s and q.step < Tooltips.SMELT_STEPS then
      local times = math.ceil(q.count / (s.made or 1))
      for _, r in ipairs(s.reagents) do
        local count = times * r.count
        needs[r.itemID] = needs[r.itemID] or {}
        table.insert(needs[r.itemID], { key = q.key, n = q.n, via = q.via, count = count })
        queue[#queue + 1] = { id = r.itemID, key = q.key, n = q.n, via = q.via, count = count, step = q.step + 1 }
      end
    end
  end
  return needs
end

-- The lines for an item (pure enough to test): { text, ... }. noDisenchant: Alt + click's line already says the value.
function Tooltips.Lines(itemID, noDisenchant)
  local out = {}
  if lines() then Tooltips.KnowledgeLines(itemID, out) end
  local worth = not noDisenchant and value() and Tooltips.DisenchantValue(itemID)
  if worth then out[#out + 1] = L:F("TOOLTIP_DISENCHANT", { value = Compat.CoinText(worth) }) end
  return out
end

-- What the guides need of an item and who knows the recipe it teaches, added to lines.
function Tooltips.KnowledgeLines(itemID, lines)
  for _, need in ipairs(Tooltips.Needs()[itemID] or {}) do
    if need.via then
      local name = Compat.GetItemDisplay(need.via)
      if not name then Compat.RequestItem(need.via) end
      lines[#lines + 1] = L:F("TOOLTIP_GUIDE_NEEDS_VIA", { profession = L:Term("PROF_" .. need.key), n = need.n,
        item = name or ("#" .. need.via), count = need.count })
    else
      lines[#lines + 1] = L:F("TOOLTIP_GUIDE_NEEDS", { profession = L:Term("PROF_" .. need.key), n = need.n })
    end
  end
  local spell = recipeItems()[itemID]
  if spell then
    local who = ns.Services.Characters:Knows(spell)
    local me = false
    for _, set in pairs((ns.Services.Characters:Me() or {}).recipes or {}) do
      if set[spell] then me = true end
    end
    if me then table.insert(who, 1, L.TOOLTIP_YOU) end
    lines[#lines + 1] = #who > 0 and L:F("TOOLTIP_KNOWN_BY", { names = table.concat(who, L.LIST_SEPARATOR) })
      or L.TOOLTIP_KNOWN_BY_NONE
  end
  return lines
end

-- What disenchanting a green, blue or purple weapon or armor brings on average (the Disenchant tab's own sum: the
-- materials its item level gives, at their cheapest price), or nil: other items, or no price for the materials
-- (user request 2026-11-13: Auctionator shows vendor and auction, not this).
function Tooltips.DisenchantValue(itemID)
  local Disenchant = Professions.Disenchant
  if not Disenchant then return nil end
  local _, quality = Compat.GetItemDisplay(itemID)
  if not (quality and quality >= 2 and quality <= 4) then return nil end
  if not Disenchant.GEAR[Compat.GetItemClass(itemID) or -1] or not Disenchant.CanDisenchant(itemID) then return nil end
  local value = Disenchant.Value(itemID, quality)
  return value and value > 0 and value or nil
end

local function add(tooltip, itemID)
  if not on() or type(tooltip) ~= "table" or not tooltip.AddLine then return end
  local alt = Professions.AltDisenchant
  for _, line in ipairs(Tooltips.Lines(itemID, alt and alt:AddsLine(tooltip))) do
    local r, g, b = Theme.color("accent")
    ns.UI.Tooltip.AddForeignLine(tooltip, L:F("TOOLTIP_PREFIX", { text = line }), r, g, b, true)
  end
end

local function forget() needs = nil end

function Tooltips:Refresh()
  if on() then
    if not hooked then hooked = Compat.AddItemTooltipCall(function(tooltip, id) ns.Util.SafeCallAs("professions:tooltips", add, tooltip, id) end) end
  end
  if lines() then
    ns.Services.Characters:Use(OWNER)
    if not listening then
      listening = true
      ns.Events:On("BAG_UPDATE_DELAYED", forget, OWNER)
      ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", forget, OWNER)
      ns.Bus:Listen(ns.Services.Characters.MESSAGE, forget, OWNER)
    end
  else
    ns.Services.Characters:Release(OWNER)
    if listening then
      listening = false
      ns.Events:OffAll(OWNER)
      ns.Bus:UnlistenAll(OWNER)
    end
    needs = nil
  end
end

function Tooltips:IsHooked() return hooked end
