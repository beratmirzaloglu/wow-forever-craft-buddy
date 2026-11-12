-- Gear module (docs/20-FEATURE-GEAR.md, ADR-028): the gear advisor. Every armor piece and weapon
-- gets a score on the class's scales (a leveling one and one per talent tree, Data/StatWeights.lua,
-- plus Pawn strings the player imported) and is measured against what it would replace. The
-- tooltip shows the change per scale (Tooltip.lua), upgrades on the active scale get a green arrow
-- in the bags, at the merchant and among quest rewards (Arrows.lua), the page sets it all
-- (Page.lua). Also here: /nestie debug gear (V63).
--
-- Cost: an item's stats are read once per link; a result is kept until something it depends on
-- changes (gear, level, talents, weapon skills, the scales): then one version number moves on and
-- NESTIE_GEAR_CHANGED goes out. Nothing ticks.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, pairs, type, tostring, table_sort, table_concat = ipairs, pairs, type, tostring, table.sort, table.concat
local math_floor = math.floor

ns.Modules.Gear = ns.Modules.Gear or {}
local Gear = ns.Modules.Gear
local Logic = Gear.Logic

local M = ns.ModuleManager:Register("Gear", {
  order = 33,
  titleKey = "MODULE_GEAR_TITLE",
  navKey = "MODULE_GEAR_NAV",
  descKey = "MODULE_GEAR_DESC",
  icon = "Interface\\Icons\\INV_Chest_Chain_05",
  navIcon = "upgrade",
  group = "character",
  defaults = {
    tooltip = { enabled = true, allScales = true }, -- every scale of the class, or the active one only
    arrows = { bags = true, merchant = true, rewards = true, min = 1 }, -- min: percent on the active scale
    custom = {}, -- imported Pawn strings: name -> { class, spec, values } (account-wide)
  },
  charDefaults = { scale = "auto" }, -- "auto" | a built-in scale id | "custom:<name>"
})
Gear.Module = M

M.PATH = "modules.Gear."
M.CACHE_LIMIT = 800 -- links kept before the item cache starts over

local version = 0
local items, itemCount = {}, 0 -- link -> { info, stats } (an item's own data never changes)
local results = {} -- link -> { version, result }
local worn -- { [slot] = { link, equipLoc, stats } } for this version

local function player() return ns.Services.Player end

---------------------------------------------------------------------------
-- Scales
---------------------------------------------------------------------------

-- The class's scales in page order: built-in ones (id, nameKey), then imported ones (id
-- "custom:<name>", name), each with its weights.
function M:Scales(class)
  class = class or player():GetClass()
  local data = class and ns.Data.StatWeights[class]
  local list = {}
  if not data then return list end
  for _, id in ipairs(data.specs) do
    list[#list + 1] = { id = id, nameKey = "SPEC_" .. id, weights = data[id] }
  end
  local names = {}
  for name, c in pairs(self.db.custom) do
    if type(c) == "table" and c.class == class then names[#names + 1] = name end
  end
  table_sort(names, Util.Compare)
  for _, name in ipairs(names) do
    local c = self.db.custom[name]
    list[#list + 1] = { id = "custom:" .. name, name = name, custom = true,
      weights = Logic.Merge(c.spec and data[c.spec], c.values) }
  end
  return list
end

-- A scale's name as shown: the spec in the language's terms, or an imported scale's own name.
function M:ScaleName(scale)
  if scale.name then return scale.name end
  return L:Term(scale.nameKey)
end

function M:Scale(id)
  for _, s in ipairs(self:Scales()) do
    if s.id == id then return s end
  end
end

-- The id of the scale arrows follow (Logic.ActiveScale); a removed imported scale falls back to auto.
function M:ActiveScaleId()
  local class = player():GetClass()
  local data = class and ns.Data.StatWeights[class]
  if not data then return nil end
  local setting = self.charDb.scale
  if setting and setting ~= "auto" and not self:Scale(setting) then setting = "auto" end
  return Logic.ActiveScale(setting, data.specs, player():GetLevel() or 1, Compat.GetMaxLevel(), Compat.GetTalentTreePoints())
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------

-- An item's equip data and stats, nil for anything that is not gear (or not cached yet).
function M:Item(link)
  if type(link) ~= "string" then return nil end
  local item = items[link]
  if item then return item end
  local info = Compat.GetItemEquipInfo(link)
  if not (info and Logic.SLOTS[info.equipLoc]) then return nil end
  local raw = Compat.GetItemStats(link)
  if not raw then return nil end -- not cached: asked again on the next look
  local tip = Compat.ReadItemTooltip(link) or {}
  local dps = info.classID == Logic.ITEM_CLASS.WEAPON and tip.dps or nil
  info.classes = tip.classes -- "Classes: Priest": no other class can use it
  item = { info = info, stats = Logic.Normalize(raw, dps, Logic.RANGED[info.equipLoc], tip.armor) }
  if itemCount >= M.CACHE_LIMIT then
    items, itemCount = {}, 0
  end
  items[link], itemCount = item, itemCount + 1
  return item
end

-- What the player wears now: { [slot] = { link, equipLoc, stats } }.
function M:Worn()
  if worn then return worn end
  worn = {}
  for slot = 1, 18 do
    local link = Compat.GetEquippedLink(slot)
    local item = link and self:Item(link)
    if item then worn[slot] = { link = link, equipLoc = item.info.equipLoc, stats = item.stats } end
  end
  return worn
end

local function who()
  local class = player():GetClass()
  return {
    class = class, level = player():GetLevel() or 1, rules = ns.Data.WeaponRules[class],
    knows = function(key)
      local skill = ns.Data.WeaponSkills[key]
      return skill ~= nil and Compat.IsSpellKnown(skill.spell)
    end,
  }
end

-- An item measured on every scale of the class: { usable, reason, reasonLevel, worn, results =
-- { { id, name, percent, active } } }, or nil for anything that is not gear.
function M:Evaluate(link)
  local cached = results[link]
  if cached and cached.version == version then return cached.result end
  local item = self:Item(link)
  if not item then return nil end
  local w = who()
  if not w.class then return nil end
  local usable, reason, reasonLevel = Logic.Usable(item.info, w)
  local result = { usable = usable, reason = reason, reasonLevel = reasonLevel, results = {} }
  local wearing = self:Worn()
  for _, e in pairs(wearing) do
    if e.link == link then result.worn = true end
  end
  local dualWield = Compat.IsSpellKnown(Compat.DUAL_WIELD)
  local active = self:ActiveScaleId()
  for _, scale in ipairs(self:Scales(w.class)) do
    local scores = {}
    for slot, e in pairs(wearing) do scores[slot] = { score = Logic.Score(e.stats, scale.weights), equipLoc = e.equipLoc } end
    local base = Logic.Base(item.info.equipLoc, scores, dualWield)
    result.results[#result.results + 1] = { id = scale.id, name = self:ScaleName(scale), active = scale.id == active,
      percent = Logic.Percent(Logic.Score(item.stats, scale.weights), base) }
  end
  results[link] = { version = version, result = result }
  return result
end

-- Whether an item is an upgrade on the active scale now: usable, not worn, and new for an empty
-- slot or at least `arrows.min` percent better.
function M:IsUpgrade(link)
  local r = self:Evaluate(link)
  if not r or not r.usable or r.worn then return false end
  for _, s in ipairs(r.results) do
    if s.active then
      return s.percent == "new" or (type(s.percent) == "number" and s.percent > 0 and s.percent >= (self.db.arrows.min or 0))
    end
  end
  return false
end

-- Nestie's own advisor as an upgrade source (Services/Upgrades, ADR-068): the skill-up guide's Upgrades tab asks it
-- while the module is on. nil for gear the client has not cached yet.
ns.Services.Upgrades:Register({
  id = "nestie", labelKey = "UPGRADES_SOURCE_NESTIE",
  available = function() return M:IsEnabled() end,
  check = function(link)
    if M:IsUpgrade(link) then return true end
    if M:Item(link) then return false end
    local info = Compat.GetItemEquipInfo(link)
    if info and Logic.SLOTS[info.equipLoc] then return nil end
    return false
  end,
})

---------------------------------------------------------------------------
-- What moves the results
---------------------------------------------------------------------------

-- Something a result depends on changed: everything is measured again on its next look.
function M:Changed()
  version = version + 1
  worn = nil
  ns.Bus:Send("NESTIE_GEAR_CHANGED")
end

local function refreshViews()
  Gear.Tooltip:Refresh()
  Gear.Arrows:Refresh()
end

function M:OnEnable()
  ns.Services.Features:RegisterPath({ id = "gear.tooltip", owner = self.name, labelKey = "GEAR_TOOLTIP_TITLE",
    descKey = "GEAR_TOOLTIP_DESC", icon = "upgrade", page = self.name }, M.PATH .. "tooltip.enabled", true) -- Overview (P23-13)
  local changed = function() M:Changed() end
  self:On("PLAYER_EQUIPMENT_CHANGED", changed)
  self:On("PLAYER_LEVEL_UP", changed)
  self:On("CHARACTER_POINTS_CHANGED", changed)
  self:On("PLAYER_TALENT_UPDATE", changed)
  self:Listen("NESTIE_PLAYER_CHANGED", function(field)
    if field == "spells" or field == "class" then changed() end -- a weapon skill learned
  end)
  self:Listen("NESTIE_SETTINGS_CHANGED", function(path)
    if type(path) ~= "string" or path:sub(1, #M.PATH) ~= M.PATH then return end
    if path:find("custom", 1, true) or path:find("arrows.min", 1, true) then changed() end
    refreshViews()
  end)
  self:Listen("NESTIE_SAFE_MODE_CHANGED", refreshViews)
  refreshViews()
end

function M:OnDisable()
  refreshViews()
end

-- The active scale per character changes through here (the page), so results follow it.
function M:SetScale(id)
  self.charDb.scale = id or "auto"
  self:Changed()
  refreshViews()
end

---------------------------------------------------------------------------
-- Imported scales (Pawn strings)
---------------------------------------------------------------------------

-- Reads a Pawn string and keeps it as an imported scale: name, unknown stat names; nil, "format".
function M:Import(text)
  local scale, unknown = Logic.ParsePawn(text, player():GetClass())
  if not scale then return nil, unknown end
  if not scale.class then return nil, "class" end
  local custom = Util.DeepCopy(self.db.custom)
  custom[scale.name] = { class = scale.class, spec = scale.spec, values = scale.values }
  ns.DB:Set(M.PATH .. "custom", custom)
  return scale, unknown
end

function M:Remove(name)
  local custom = Util.DeepCopy(self.db.custom)
  custom[name] = nil
  if self.charDb.scale == "custom:" .. name then self.charDb.scale = "auto" end
  ns.DB:Set(M.PATH .. "custom", custom)
end

-- A scale as a Pawn string (an imported one keeps its spec's values written out).
function M:Export(id)
  local scale = self:Scale(id)
  if not scale then return nil end
  return Logic.ToPawn(self:ScaleName(scale), player():GetClass(), scale.weights)
end

---------------------------------------------------------------------------
-- /nestie debug gear [item link] (V63, docs/09-TESTING.md §0 9z10)
---------------------------------------------------------------------------

Gear.DEBUG_APIS = { "C_Item.GetItemStats", "C_Item.GetItemInfoInstant", "C_TooltipInfo.GetHyperlink",
  "GetTalentTabInfo", "TooltipDataProcessor.AddTooltipPostCall", "ContainerFrameMixin", "MerchantFrame_UpdateMerchantInfo",
  "QuestInfo_Display" }

local function percentText(p)
  if p == "new" then return L.GEAR_NEW_SLOT end
  if type(p) ~= "number" then return L.DEBUG_VALUE_NONE end
  local size = p < 0 and -p or p
  return L:F(p >= 0 and "GEAR_PERCENT_UP" or "GEAR_PERCENT_DOWN",
    { value = Util.FormatNumber(size, size == math_floor(size) and 0 or 1) })
end
Gear.PercentText = percentText

ns.Slash:RegisterDebug("gear", function(arg)
  local points = Compat.GetTalentTreePoints()
  local active = M:ActiveScaleId()
  local scale = active and M:Scale(active)
  Util.Print(L:F("DEBUG_GEAR_STATE", {
    scale = scale and M:ScaleName(scale) or L.DEBUG_VALUE_NONE, setting = tostring(M.charDb.scale),
    points = table_concat(points, "/"), worn = Util.Count(M:Worn()),
  }))
  local link = arg and arg:match("|H(item:[^|]+)|h") and arg or nil
  if link then
    local r = M:Evaluate(link)
    if not r then
      Util.Print(L.DEBUG_GEAR_NOT_GEAR)
    else
      local parts = {}
      for _, s in ipairs(r.results) do parts[#parts + 1] = s.name .. " " .. percentText(s.percent) end
      Util.Print(L:F("DEBUG_GEAR_ITEM", { usable = r.usable and L.DEBUG_VALUE_YES or (r.reason or L.DEBUG_VALUE_NO),
        list = table_concat(parts, L.LIST_COMMA) }))
    end
  end
  local found, missing = {}, {}
  for _, path in ipairs(Gear.DEBUG_APIS) do
    local list = Compat.Resolve(path) ~= nil and found or missing
    list[#list + 1] = path
  end
  Util.Print(L:F("DEBUG_COMPAT_AVAILABLE", { list = #found > 0 and table_concat(found, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
  Util.Print(L:F("DEBUG_COMPAT_MISSING", { list = #missing > 0 and table_concat(missing, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
end)
