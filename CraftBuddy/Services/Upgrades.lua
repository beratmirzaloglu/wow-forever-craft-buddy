-- Upgrade sources (docs/24-FEATURE-PROFESSIONS.md §Yükseltmeler, docs/12-COMPATIBILITY.md §3, ADR-068): who says
-- an item is better than what the character wears: Pawn, ForeverGear, Forever Leveling BiS and OneForAll (soft
-- integrations: only what they give other addons, after checking it is there; each can be switched off in Settings →
-- Compatibility). The player picks one, or "auto" takes the first one there in AUTO_ORDER.
--
--   Upgrades:Register({ id, labelKey | label, available() -> bool, check(link) -> true | false | nil })
--   Upgrades:List()                       -> { { id, labelKey, label, available } } in AUTO_ORDER
--   Upgrades:Resolve(choice)              -> the source a choice ("auto" or an id) uses now, or nil
--   Upgrades:Check(link, choice)          -> true | false | nil (not known yet), the source's id
--   Upgrades:Ask(id, link)                -> the same from a source already resolved (a list of items)
--   Upgrades:Name(id)                     -> the source's name
--
-- A source answers nil while it cannot tell yet (the item not in the client's cache, Pawn over its time budget):
-- the caller asks again later. CRAFTBUDDY_UPGRADES_CHANGED goes out when an answer may have changed (another scale or
-- profile in the source, a source came or went). Equipment and level changes the caller hears itself.
-- Nothing of Pawn's, ForeverGear's, Forever Leveling BiS's or OneForAll's is hooked or written; CraftBuddy never
-- registers with Pawn as a bag addon (that would switch Pawn's own bag arrows off).
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, type, pcall, tonumber = ipairs, type, pcall, tonumber

local Upgrades = {}
ns.Services.Upgrades = Upgrades

Upgrades.MESSAGE = "CRAFTBUDDY_UPGRADES_CHANGED"
-- the upgrade addons first (the player installed them for that; Forever Leveling BiS after the two that were there
-- before it, so an Automatic that picked one of them keeps it), the all-in-one OneForAll last
Upgrades.AUTO_ORDER = { "forevergear", "pawn", "levelingbis", "oneforall" }

local sources = {} -- id -> def

function Upgrades:Register(def)
  assert(type(def) == "table" and type(def.id) == "string", "an upgrade source needs an id")
  assert(type(def.check) == "function" and type(def.available) == "function", "an upgrade source needs check and available")
  sources[def.id] = def
end

local function available(def)
  if not def or ns.Integrations:IsSafeMode() then return false end
  local ok, yes = Util.SafeCallAs("upgrades:" .. def.id .. ":available", def.available)
  return ok and yes == true
end

-- The source a choice uses (pure; tests/upgrades_spec.lua): the chosen one when it is there, else the first one
-- there in `order`. isThere(id) -> bool.
function Upgrades.Pick(choice, order, isThere)
  if choice and choice ~= "auto" and isThere(choice) then return choice end
  for _, id in ipairs(order) do
    if isThere(id) then return id end
  end
  return nil
end

function Upgrades:Resolve(choice)
  return Upgrades.Pick(choice, Upgrades.AUTO_ORDER, function(id) return available(sources[id]) end)
end

function Upgrades:IsAvailable(id)
  return available(sources[id])
end

function Upgrades:List()
  local list = {}
  for _, id in ipairs(Upgrades.AUTO_ORDER) do
    local def = sources[id]
    if def then list[#list + 1] = { id = id, labelKey = def.labelKey, label = def.label, available = available(def) } end
  end
  return list
end

function Upgrades:Name(id)
  local def = sources[id]
  if not def then return nil end
  return def.labelKey and L[def.labelKey] or def.label
end

-- Whether an item (its chat link) is an upgrade now by a source: true, false or nil (not known yet, no source).
-- Pawn's answer follows the scale picked (Upgrades:PawnScale; its check reads Pawn's item data first).
function Upgrades:Ask(id, link)
  local def = id and sources[id]
  if not def or type(link) ~= "string" or Compat.IsSecret(link) then return nil end
  local ok, answer = Util.SafeCallAs("upgrades:" .. id, def.check, link)
  if not ok then return false end
  if answer == nil then return nil end
  return answer == true
end

-- How big an upgrade an item is by a source (a percentage; Pawn, Forever Leveling BiS and OneForAll), or nil when the
-- source cannot tell sizes (ForeverGear's public API answers yes or no only) or does not know yet.
function Upgrades:Amount(id, link)
  local def = id and sources[id]
  if not (def and def.amount) or type(link) ~= "string" or Compat.IsSecret(link) then return nil end
  local ok, value = Util.SafeCallKeep("upgrades:" .. id .. ":amount", def.amount, link)
  if ok and type(value) == "number" and not Compat.IsSecret(value) then return value end
  return nil
end

-- The upgrade percentage an addon writes on an item's tooltip (pure; tests/upgrades_spec.lua): the first signed
-- percentage ("+12.4%", "-3%", "−3 %") in the lines after the game's own (texts from Compat.ScanItemTooltip, game =
-- how many are the game's). nil when there is none. Neither Pawn's nor ForeverGear's public API gives a size for both
-- better and worse items (user request 2026-11-14: the percentage beside the name, green or red), so it is read from
-- what they show.
function Upgrades.PercentIn(texts, game)
  for i = (game or 0) + 1, #(texts or {}) do
    for _, text in ipairs({ texts[i].left or "", texts[i].right or "" }) do
      local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\226\136\146", "-")
      local sign, n = plain:match("([%+%-])%s*(%d+[%.,]?%d*)%s*%%")
      if sign then
        local value = tonumber((n:gsub(",", ".")))
        if value then return sign == "-" and -value or value end
      end
    end
  end
  return nil
end

-- "+4.2%" ("+%4,2" in Turkish) and its colour token (success for a gain, danger for a loss), or nil for none or 0.
function Upgrades.PercentLabel(value)
  if type(value) ~= "number" or value == 0 or Compat.IsSecret(value) then return nil end
  local n = ("%.1f"):format(math.abs(value)):gsub("%.0$", "")
  if L.DECIMAL_SEPARATOR and L.DECIMAL_SEPARATOR ~= "." then n = n:gsub("%.", L.DECIMAL_SEPARATOR) end
  return L:F("UPGRADE_PERCENT", { sign = value > 0 and "+" or "-", value = n }), value > 0 and "success" or "danger"
end

-- The same for an item, remembered until the equipment or an upgrade source changes (Upgrades:Forget): a number, or
-- nil (nothing written, no data yet, safe mode). Weapons and armor only.
local percents = {}
function Upgrades:TooltipPercent(itemID)
  if not itemID or ns.Integrations:IsSafeMode() then return nil end
  local known = percents[itemID]
  if known ~= nil then return known or nil end
  local class = Compat.GetItemClass(itemID)
  if class ~= 2 and class ~= 4 then
    percents[itemID] = false
    return nil
  end
  if not Compat.GetItemDisplay(itemID) then return nil end -- not loaded yet: ask again later
  local texts, game = Compat.ScanItemTooltip(itemID)
  if not texts then return nil end
  local value = Upgrades.PercentIn(texts, game)
  percents[itemID] = value or false
  return value
end

function Upgrades:Forget()
  percents = {}
  Upgrades.ForgetTotals()
end

-- The upgrade percentage of an item for the lists (Missing recipes, the guide's Upgrades): what an addon writes on
-- every tooltip (ForeverGear: Upgrades:TooltipPercent), else Pawn's own answer for the chosen scale (user report
-- 2026-11-22: with Pawn instead of ForeverGear no percentage showed; Pawn writes only on the game's own GameTooltip,
-- not on CraftBuddy's scanning tooltip), else Forever Leveling BiS's, else OneForAll's. A number (positive: better by
-- that much), or nil (none, no data yet).
function Upgrades:ItemPercent(itemID)
  local value = self:TooltipPercent(itemID)
  if value ~= nil then return value end
  if not itemID or ns.Integrations:IsSafeMode() then return nil end
  for _, id in ipairs(Upgrades.SIZED) do
    if self:IsAvailable(id) then
      local link = Compat.GetItemLink(itemID)
      if not link then return nil end
      local pct = self:Amount(id, link)
      if pct and pct > 0 then return pct end
    end
  end
  return nil
end

-- The sources that tell how big an upgrade is (Upgrades:Amount), asked in this order when no tooltip says.
Upgrades.SIZED = { "pawn", "levelingbis", "oneforall" }

-- Pawn's scale for the percentages: "best" (the largest over every scale Pawn shows) or a scale's name.
Upgrades.PAWN_BEST = "best"
function Upgrades:PawnScale()
  local scale = ns.DB:IsReady() and ns.DB:Get("settings.upgrades.pawnScale")
  return type(scale) == "string" and scale ~= "" and scale or Upgrades.PAWN_BEST
end

function Upgrades:SetPawnScale(scale)
  ns.DB:Set("settings.upgrades.pawnScale", scale or Upgrades.PAWN_BEST)
  self:Changed()
end

-- The scales Pawn shows for this character: { { name, label } } (PawnGetAllScalesEx, its documented list), {} without Pawn.
function Upgrades:PawnScales()
  local out = {}
  local fn = _G.PawnGetAllScalesEx
  if not (self:IsAvailable("pawn") and Upgrades.PawnReady() and type(fn) == "function") then return out end
  local ok, list = pcall(fn)
  if not ok or type(list) ~= "table" then return out end
  for _, scale in ipairs(list) do
    if type(scale) == "table" and scale.IsVisible and type(scale.Name) == "string" then
      out[#out + 1] = { name = scale.Name, label = type(scale.LocalizedName) == "string" and scale.LocalizedName or scale.Name }
    end
  end
  return out
end

-- The percent an item is better by in Pawn's upgrade list (pure): the chosen scale's entry, or the largest one
-- ("best"); 0 when not an upgrade there. upgrades: PawnIsItemAnUpgrade's list ({ ScaleName, PercentUpgrade = 0.15 }).
function Upgrades.PawnPercent(upgrades, scale)
  local best = 0
  for _, u in ipairs(type(upgrades) == "table" and upgrades or {}) do
    local pct = type(u) == "table" and tonumber(u.PercentUpgrade)
    if pct and (scale == nil or scale == Upgrades.PAWN_BEST or u.ScaleName == scale) then
      pct = pct * 100
      if pct > best then best = pct end
    end
  end
  return best
end

-- The same by the source the choice uses now, and that source's id.
function Upgrades:Check(link, choice)
  local id = self:Resolve(choice)
  return self:Ask(id, link), id
end

function Upgrades:Changed()
  percents = {}
  Upgrades.ForgetTotals()
  ns.Bus:Send(Upgrades.MESSAGE)
end

---------------------------------------------------------------------------
-- Pawn: PawnShouldItemLinkHaveUpgradeArrow(link, checkLevel) -> true | false | nil ("not sure yet": no item
-- data, or over its time budget of 2/60 of each quarter second). It complains in chat when asked before
-- Pawn is ready (Upgrades.PawnReady). Its documented contract for other addons (Pawn.lua).
---------------------------------------------------------------------------

local pawnOn = false

-- Whether Pawn is ready to work out upgrades: its documented PawnIsReady() (user report 2026-11-22: the guide's Upgrades
-- stayed on "Checking the items…"; PawnIsInitialized is local to Pawn.lua, never a global, so reading it always said
-- "not yet"). A global of that name is still taken, should a Pawn version have one.
function Upgrades.PawnReady()
  local fn = _G.PawnIsReady
  if type(fn) == "function" then
    local ok, ready = pcall(fn)
    return ok and ready == true
  end
  return _G.PawnIsInitialized == true
end

local function pawnApi()
  local fn = _G.PawnShouldItemLinkHaveUpgradeArrow
  if type(fn) == "function" then return fn end
  return nil
end

-- Whether an item is an upgrade by Pawn's item data (PawnGetItemData, PawnIsItemAnUpgrade: its documented calls, not
-- throttled) for the chosen scale (Upgrades:PawnScale), as the arrow does: not when the character's level is below the
-- item's. nil when Pawn cannot tell yet (no item data, no such calls).
local function pawnDirect(link)
  local getData, isUpgrade = _G.PawnGetItemData, _G.PawnIsItemAnUpgrade
  if type(getData) ~= "function" or type(isUpgrade) ~= "function" then return nil end
  local info = Compat.GetItemEquipInfo(link)
  if not info then return nil end
  local level = Compat.UnitLevel("player")
  if type(level) == "number" and level > 0 and level < (info.minLevel or 0) then return false end
  local ok, item = pcall(getData, link)
  if not ok then return false end
  if type(item) ~= "table" or item.Link == nil then return nil end
  local ok2, upgrades = pcall(isUpgrade, item)
  if not ok2 then return false end
  return Upgrades.PawnPercent(upgrades, Upgrades:PawnScale()) > 0
end

Upgrades:Register({
  id = "pawn", label = "Pawn",
  available = function() return pawnOn and pawnApi() ~= nil end,
  check = function(link)
    if not Upgrades.PawnReady() then return nil end
    -- Pawn's own item data first, by the chosen scale (user report 2026-11-22: a reward Pawn's tooltip called
    -- +350 % did not glow). The arrow API below is throttled to 2/60 of each quarter second shared with every bag
    -- addon asking it, so it can answer "not sure" until the reward mark gives up.
    local direct = pawnDirect(link)
    if direct ~= nil then return direct end
    local ok, answer = pcall(pawnApi(), link, true)
    if not ok then return false end
    if answer == nil or Compat.IsSecret(answer) then return nil end
    return answer == true
  end,
  -- Pawn's own item data: the percent an item is better by for the chosen scale, or the largest over the scales Pawn
  -- shows (Upgrades:PawnScale; 0: no upgrade). PawnIsItemAnUpgrade's PercentUpgrade is a share (0.15: 15 %).
  amount = function(link)
    local getData, isUpgrade = _G.PawnGetItemData, _G.PawnIsItemAnUpgrade
    if not Upgrades.PawnReady() or type(getData) ~= "function" or type(isUpgrade) ~= "function" then return nil end
    local item = getData(link)
    if type(item) ~= "table" then return nil end
    return Upgrades.PawnPercent(isUpgrade(item), Upgrades:PawnScale())
  end,
})

ns.Integrations:Register({
  id = "pawn",
  labelKey = "COMPAT_PAWN",
  addon = "Pawn",
  detect = function() return Compat.IsAddOnLoaded("Pawn") and pawnApi() ~= nil end,
  enable = function()
    pawnOn = true
    Upgrades:Changed()
  end,
  disable = function()
    pawnOn = false
    Upgrades:Changed()
  end,
})

---------------------------------------------------------------------------
-- ForeverGear: _G.ForeverGearAPI (apiVersion 2), "the public, intentionally small integration surface for other
-- addons": IsReady(), IsUpgrade(link) -> bool (its active profile and minimum upgrade), RegisterCallback(owner, fn)
-- (fn(reason) when its equipment, level, profile or weights change).
---------------------------------------------------------------------------

local foreverOn = false
Upgrades.FOREVERGEAR_OWNER = "CraftBuddy"

local function foreverApi()
  local api = _G.ForeverGearAPI
  if type(api) == "table" and type(api.IsUpgrade) == "function" then return api end
  return nil
end

Upgrades:Register({
  id = "forevergear", label = "ForeverGear",
  available = function() return foreverOn and foreverApi() ~= nil end,
  check = function(link)
    local api = foreverApi()
    if type(api.IsReady) == "function" then
      local ok, ready = pcall(api.IsReady, api)
      if not ok or ready ~= true then return nil end
    end
    local ok, answer = pcall(api.IsUpgrade, api, link)
    return ok and answer == true
  end,
})

ns.Integrations:Register({
  id = "forevergear",
  labelKey = "COMPAT_FOREVERGEAR",
  addon = "ForeverGear",
  detect = function() return Compat.IsAddOnLoaded("ForeverGear") and foreverApi() ~= nil end,
  enable = function()
    foreverOn = true
    local api = foreverApi()
    if type(api.RegisterCallback) == "function" then -- one callback per owner: registering again replaces it
      pcall(api.RegisterCallback, api, Upgrades.FOREVERGEAR_OWNER, function()
        if foreverOn then Util.SafeCallAs("upgrades:forevergear:changed", Upgrades.Changed, Upgrades) end
      end)
    end
    Upgrades:Changed()
  end,
  disable = function()
    foreverOn = false
    local api = foreverApi()
    if api and type(api.UnregisterCallback) == "function" then pcall(api.UnregisterCallback, api, Upgrades.FOREVERGEAR_OWNER) end
    Upgrades:Changed()
  end,
})

---------------------------------------------------------------------------
-- Forever Leveling BiS (thunder426; best-in-slot gear while levelling): its documented API for other addons,
-- _G.ForeverLevelingBiS_API (the ForeverLevelingBiS-API README, version 7; functions called with a dot):
--   GetGain(link, line, opts) -> gain, loading: what the item gains the main spec over the gear it is compared with,
--     in score points (its tooltip's green or red number). 0: in that gear; nil: the character cannot wear it now,
--     it is not gear, or its armor filter leaves it out; loading true: not known yet (the item or the worn gear is
--     still loading). opts.later (v4): the gain of gear the character can wear only at a higher level.
--   UPGRADE_GAIN (v4, 0.05 today): the least gain it calls an upgrade (its green arrow and box).
--   GetTotals(line) (v6) -> { worn, best }: the score of everything worn ("My gear"'s Total). It ranks the whole BiS
--     list, so it is read once until the answers may change.
--   OnChanged(fn) (v1): gear, level, spec, weapon setup, stat weights, item data, spec lines. It has no way to take
--     a listener off: CraftBuddy's is given the first time a source is asked and does nothing while switched off.
-- The main spec only (line nil), as its own arrows. An upgrade has a gain of at least UPGRADE_GAIN; gear for a
-- higher level counts too (as ForeverGear and OneForAll; the guide shows the level it needs). The size is the gain
-- as a share of the worn gear's total, so the biggest upgrade is the one it scores highest. Only read, inside
-- pcall; nothing of Forever Leveling BiS's is hooked or written.
---------------------------------------------------------------------------

local flbOn, flbHeard, flbPending = false, false, false
local flbWorn = nil -- the worn gear's total score (GetTotals), false when it could not tell; nil: not read yet
Upgrades.LEVELINGBIS_GAIN = 0.05 -- UPGRADE_GAIN, for an API before version 4
Upgrades.LEVELINGBIS_SETTLE = 0.5 -- seconds: its change calls come in bursts (items loading); one Changed for them

local function flbApi()
  local api = _G.ForeverLevelingBiS_API
  if type(api) == "table" and type(api.GetGain) == "function" then return api end
  return nil
end

function Upgrades.ForgetTotals() flbWorn = nil end

-- What Forever Leveling BiS says about an item (pure but for getGain: (link, line, opts) -> gain, loading;
-- tests/upgrades_spec.lua): true / false / nil (not known yet), and the gain in score points (nil: none). Gear the
-- character can wear only later is asked for when it cannot be worn now.
function Upgrades.LevelingBiSVerdict(getGain, link, threshold)
  local ok, gain, loading = pcall(getGain, link)
  if not ok then return false end
  if gain == nil and not loading then
    ok, gain, loading = pcall(getGain, link, nil, { later = true })
    if not ok then return false end
  end
  if gain == nil and loading then return nil end
  if type(gain) ~= "number" or Compat.IsSecret(gain) then return false end
  return gain >= (threshold or Upgrades.LEVELINGBIS_GAIN), gain
end

-- An item's gain as a percentage of the worn gear's total score (pure; tests/upgrades_spec.lua), or nil without a
-- total.
function Upgrades.LevelingBiSPercent(gain, worn)
  if type(gain) ~= "number" or type(worn) ~= "number" or worn <= 0 then return nil end
  return gain / worn * 100
end

local function flbChanged()
  if not flbOn or flbPending then return end
  flbPending = true
  C_Timer.After(Upgrades.LEVELINGBIS_SETTLE, function()
    flbPending = false
    if flbOn then Util.SafeCallAs("upgrades:levelingbis:changed", Upgrades.Changed, Upgrades) end
  end)
end

local function flbListen(api)
  if flbHeard or type(api.OnChanged) ~= "function" then return end
  flbHeard = true
  pcall(api.OnChanged, function() Util.SafeCallAs("upgrades:levelingbis:heard", flbChanged) end)
end

local function flbAsk(link)
  local api = flbApi()
  if not api then return nil end
  flbListen(api)
  local threshold = api.UPGRADE_GAIN
  if type(threshold) ~= "number" or Compat.IsSecret(threshold) then threshold = Upgrades.LEVELINGBIS_GAIN end
  return Upgrades.LevelingBiSVerdict(api.GetGain, link, threshold)
end

local function flbWornTotal()
  if flbWorn == nil then
    flbWorn = false
    local api = flbApi()
    if api and type(api.GetTotals) == "function" then
      local ok, totals = pcall(api.GetTotals)
      local worn = ok and type(totals) == "table" and totals.worn
      if type(worn) == "number" and not Compat.IsSecret(worn) and worn > 0 then flbWorn = worn end
    end
  end
  return flbWorn or nil
end

Upgrades:Register({
  id = "levelingbis", label = "Forever Leveling BiS",
  available = function() return flbOn and flbApi() ~= nil end,
  check = function(link) return (flbAsk(link)) end,
  amount = function(link)
    local up, gain = flbAsk(link)
    if up == nil or gain == nil then return nil end
    if gain == 0 then return 0 end
    return Upgrades.LevelingBiSPercent(gain, flbWornTotal())
  end,
})

ns.Integrations:Register({
  id = "levelingbis",
  labelKey = "COMPAT_LEVELINGBIS",
  addon = "ForeverLevelingBiS",
  detect = function() return Compat.IsAddOnLoaded("ForeverLevelingBiS") and flbApi() ~= nil end,
  enable = function()
    flbOn = true
    Upgrades:Changed()
  end,
  disable = function()
    flbOn = false
    Upgrades:Changed()
  end,
})

---------------------------------------------------------------------------
-- OneForAll (an all-in-one WoW Forever companion; its Armory's "Gear Value"): no documented API for other addons, but
-- it hands its namespace out as _G.OneForAll (Data.lua: _G[ADDON] = FLT) and its own upgrade arrows (bags, loot rolls,
-- quest rewards, dungeon loot; UI/GearMarks.lua) ask OneForAll.GearValue.Change(itemID, link) -> kind, pct:
--   "up" / "down" (pct: the change in % of the whole gear's Value), "new" (nothing of Value worn there; pct or nil),
--   "same", "worn"; nil while an item's data is not there yet. Gear the class cannot use answers nil.
-- An upgrade is "up" or "new", as its arrows say. Only read, inside pcall; nothing of OneForAll's is hooked or written.
-- While its Gear Planner plans for another character (OneForAll.Who.Active()) the values are his: no answer then.
-- OneForAll has no change callback; equipment and level changes the callers hear themselves.
---------------------------------------------------------------------------

local ofaOn = false

local function ofaApi()
  local ofa = _G.OneForAll
  local gv = type(ofa) == "table" and ofa.GearValue
  if type(gv) == "table" and type(gv.Change) == "function" then return ofa, gv end
  return nil
end

-- What OneForAll says about an item (pure but for change: (itemID, link) -> kind, pct; tests/upgrades_spec.lua):
-- true / false / nil (not known yet) and the percentage (positive: better, negative: worse, 0: the same; nil: none).
function Upgrades.OneForAllVerdict(change, itemID, link)
  if not itemID then return nil end
  local ok, kind, pct = pcall(change, itemID, link)
  if not ok then return false end
  if kind == nil then return nil end
  pct = type(pct) == "number" and pct or nil
  if kind == "up" or kind == "new" then return true, pct end
  if kind == "down" then return false, pct and -pct end
  return false, 0
end

local function ofaAsk(link)
  local ofa, gv = ofaApi()
  if not ofa then return nil end
  local who = type(ofa.Who) == "table" and ofa.Who.Active
  if type(who) == "function" then
    local ok, other = pcall(who)
    if ok and other then return nil end
  end
  return Upgrades.OneForAllVerdict(gv.Change, tonumber(link:match("item:(%d+)")), link)
end

Upgrades:Register({
  id = "oneforall", label = "OneForAll",
  available = function() return ofaOn and ofaApi() ~= nil end,
  check = function(link) return (ofaAsk(link)) end,
  amount = function(link)
    local up, pct = ofaAsk(link)
    if up == nil then return nil end
    return pct
  end,
})

ns.Integrations:Register({
  id = "oneforall",
  labelKey = "COMPAT_ONEFORALL",
  addon = "OneForAll",
  detect = function() return Compat.IsAddOnLoaded("OneForAll") and ofaApi() ~= nil end,
  enable = function()
    ofaOn = true
    Upgrades:Changed()
  end,
  disable = function()
    ofaOn = false
    Upgrades:Changed()
  end,
})

ns.Bus:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", function() Upgrades:Changed() end, "Services.Upgrades")
