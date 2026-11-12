-- The single entry point for client APIs whose presence or behaviour on WoW Forever is not
-- guaranteed (docs/01-TARGET-CLIENT.md). Other files call these wrappers instead of risky
-- globals. Nothing here raises when an API is missing: flags turn false, wrappers return nil.
--
-- Flags in Compat.has are filled by Compat:Probe() at PLAYER_LOGIN (all addons loaded).
-- When P0-2 probe results confirm or refute an API, update the matching wrapper and the V-row.
local ADDON_NAME, ns = ...

local type, pairs, ipairs, next, pcall, tonumber = type, pairs, ipairs, next, pcall, tonumber

local Compat = { has = {}, probed = false }
ns.Compat = Compat

-- "C_Map.SetUserWaypoint" -> the value at that global path, or nil.
local function resolve(path)
  local t = _G
  for part in path:gmatch("[^%.]+") do
    if type(t) ~= "table" then return nil end
    t = t[part]
  end
  return t
end
Compat.Resolve = resolve

-- Returns the first result of fn(...) or nil if fn is missing or raises.
local function try(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, result = pcall(fn, ...)
  if ok then return result end
  return nil
end

---------------------------------------------------------------------------
-- Feature flags
---------------------------------------------------------------------------

-- Flag name -> global path that must exist. Validation rows: docs/01-TARGET-CLIENT.md.
Compat.PROBES = {
  ContextMenu = "MenuUtil.CreateContextMenu", -- V16
  MinimapViewRadius = "C_Minimap.GetViewRadius", -- V07
  MinimapTracking = "C_Minimap.GetNumTrackingTypes", -- V11 (Skills: tracking abilities)
  BestMapForUnit = "C_Map.GetBestMapForUnit", -- V02
  PlayerMapPosition = "C_Map.GetPlayerMapPosition", -- V03
  WorldPosition = "C_Map.GetWorldPosFromMapPos", -- V04
  PlayerFacing = "GetPlayerFacing", -- V06
  UserWaypoint = "C_Map.SetUserWaypoint", -- V30
  ScrollBox = "ScrollUtil.InitScrollBoxListWithScrollBar", -- V17
  Settings = "Settings.RegisterCanvasLayoutCategory", -- V19
  AddonCompartment = "AddonCompartmentFrame", -- V20
  AddOnsAPI = "C_AddOns.IsAddOnLoaded", -- V21
  SecretValues = "issecretvalue", -- V22
  SpellInfo = "C_Spell.GetSpellInfo", -- V12
  SpellBookKnown = "C_SpellBook.IsSpellKnown", -- V13
  Professions = "GetProfessions", -- V15
  ItemInfoInstant = "C_Item.GetItemInfoInstant", -- V26
  TooltipProcessor = "TooltipDataProcessor.AddTooltipPostCall",
  MerchantItems = "GetMerchantItemID", -- V24, V92 (Conveniences: the food vendor)
  Timer = "C_Timer.NewTicker",
  RepairAll = "RepairAllItems", -- V40 (Conveniences)
  GuildRepair = "CanGuildBankRepair", -- V41
  Containers = "C_Container.GetContainerItemInfo", -- V42
  UseContainerItem = "C_Container.UseContainerItem", -- V43
  MerchantInteraction = "C_PlayerInteractionManager.IsInteractingWithNpcOfType", -- V43
  CursorInfo = "GetCursorInfo", -- V45
  Loot = "LootSlot", -- V46 (Conveniences fast loot)
  GossipQuests = "C_GossipInfo.GetAvailableQuests", -- V47 (Quests)
  QuestWindow = "AcceptQuest", -- V48
  QuestObjectives = "C_QuestLog.GetQuestObjectives", -- V49
  NamePlates = "C_NamePlate.GetNamePlateForUnit", -- V50
  NamePlateHealthColor = "CompactUnitFrame_UpdateHealthColor", -- V55 (quest tint on Blizzard's nameplates)
  Durability = "GetInventoryItemDurability", -- V51 (Info Bar)
  NetStats = "GetNetStats", -- V51
  UnitAuras = "C_UnitAuras.GetAuraDataByIndex", -- V52 (Skills)
  WeaponEnchants = "GetWeaponEnchantInfo", -- V52
  TaxiMap = "C_TaxiMap.GetAllTaxiNodes", -- V74 (routes: known flight points)
  OnTaxi = "UnitOnTaxi", -- V75
  CombatTextFont = "CombatTextFont", -- V81 (Combat Text: the scrolling text about you)
  OverrideSpell = "SetOverrideBindingSpell", -- V82 (Professions: one-key fishing)
  OverrideBinding = "SetOverrideBinding", -- V82
  OverrideClick = "SetOverrideBindingClick", -- V134 (Professions: the fishing key puts a lure on, ADR-067)
  CVarWrite = "C_CVar.SetCVar", -- V80, V84 (Services/CVarGuard: Combat Text, Professions; ADR-041)
  FishingLoot = "IsFishingLoot", -- V85 (gathering sessions)
  LootSlotLink = "GetLootSlotLink", -- V85
}

-- Texture:SetTextureSliceMargins is a method, so it needs a real texture to check (V18).
local function probeSliceMargins()
  local ok, result = pcall(function()
    local tex = CreateFrame("Frame"):CreateTexture()
    return type(tex.SetTextureSliceMargins) == "function"
  end)
  return ok and result == true
end

function Compat:Probe()
  for name, path in pairs(self.PROBES) do
    self.has[name] = resolve(path) ~= nil
  end
  self.has.SliceMargins = probeSliceMargins()
  self.probed = true
end

-- available, total, sorted list of missing flag names.
function Compat:Summary()
  local available, total, missing = 0, 0, {}
  for name, value in pairs(self.has) do
    total = total + 1
    if value then
      available = available + 1
    else
      missing[#missing + 1] = name
    end
  end
  table.sort(missing)
  return available, total, missing
end

---------------------------------------------------------------------------
-- Wrappers
---------------------------------------------------------------------------

-- Secret values (combat, restricted contexts) raise on compare/concat. Check before use.
function Compat.IsSecret(value)
  local fn = issecretvalue
  if type(fn) ~= "function" then return false end
  return fn(value) == true
end

-- V13 (P0-2): for learned weapon skills C_SpellBook.IsSpellKnown and IsPlayerSpell return true;
-- the global IsSpellKnown and C_SpellBook.IsSpellInSpellBook return false. No source reported a
-- false positive, so any source that says "known" wins.
function Compat.IsSpellKnown(spellID)
  if C_SpellBook and try(C_SpellBook.IsSpellKnown, spellID) then return true end
  if try(IsPlayerSpell, spellID) then return true end
  if try(IsSpellKnown, spellID) then return true end
  return false
end

function Compat.GetSpellName(spellID)
  if C_Spell then
    local name = try(C_Spell.GetSpellName, spellID)
    if name then return name end
    local info = try(C_Spell.GetSpellInfo, spellID)
    if type(info) == "table" then return info.name end
  end
  return nil
end

function Compat.GetSpellIcon(spellID)
  if C_Spell then
    local icon = try(C_Spell.GetSpellTexture, spellID)
    if icon then return icon end
    local info = try(C_Spell.GetSpellInfo, spellID)
    if type(info) == "table" then return info.iconID end
  end
  return nil
end

-- uiMapID, x, y (0–1) of the player, or nil (instances, loading screens, secret values).
function Compat.GetPlayerMapPosition()
  if not C_Map then return nil end
  local mapID = try(C_Map.GetBestMapForUnit, "player")
  if not mapID or Compat.IsSecret(mapID) then return nil end
  local pos = try(C_Map.GetPlayerMapPosition, mapID, "player")
  if type(pos) ~= "table" or type(pos.GetXY) ~= "function" then return nil end
  local x, y = pos:GetXY()
  if not x or not y or Compat.IsSecret(x) or Compat.IsSecret(y) then return nil end
  return mapID, x, y
end

-- Map position (x, y 0–1) -> continentID, world x, world y in yards, or nil (instances, bad map).
-- World axes on Forever (V05): +x = north, +y = west.
function Compat.MapToWorld(uiMapID, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos) then return nil end
  local position = type(CreateVector2D) == "function" and CreateVector2D(x, y) or { x = x, y = y }
  local ok, continentID, world = pcall(C_Map.GetWorldPosFromMapPos, uiMapID, position)
  if not ok or not continentID or type(world) ~= "table" or type(world.GetXY) ~= "function" then return nil end
  local wx, wy = world:GetXY()
  if type(wx) ~= "number" or type(wy) ~= "number" then return nil end
  return continentID, wx, wy
end

-- Map name from the client (never translated), or nil.
function Compat.GetMapName(uiMapID)
  if not (C_Map and C_Map.GetMapInfo) then return nil end
  local info = try(C_Map.GetMapInfo, uiMapID)
  if type(info) == "table" and type(info.name) == "string" then return info.name end
  return nil
end

-- The client's name of an area (a zone or a sub-zone: AreaTable), or nil (V88).
function Compat.GetAreaName(areaID)
  if not (C_Map and C_Map.GetAreaInfo) then return nil end
  local name = try(C_Map.GetAreaInfo, areaID)
  if type(name) == "string" and name ~= "" and not Compat.IsSecret(name) then return name end
  return nil
end

-- uiMapID of the continent a map lies on (the map itself when it is one), or nil (world and
-- cosmic maps, unknown maps, missing API). Walks C_Map.GetMapInfo parents.
function Compat.GetContinentMapID(uiMapID)
  if not (C_Map and C_Map.GetMapInfo) then return nil end
  local continentType = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
  local id = uiMapID
  for _ = 1, 10 do
    local info = try(C_Map.GetMapInfo, id)
    if type(info) ~= "table" then return nil end
    if info.mapType == continentType then return id end
    local parent = info.parentMapID
    if type(parent) ~= "number" or parent == 0 or parent == id then return nil end
    id = parent
  end
  return nil
end

-- Blizzard user waypoint (V30). Nestie never super-tracks it: C_SuperTrack.SetSuperTrackedUserWaypoint
-- is reported broken on Forever (docs/01-TARGET-CLIENT.md).
function Compat.CanSetUserWaypoint(uiMapID)
  if not (C_Map and C_Map.SetUserWaypoint and C_Map.CanSetUserWaypointOnMap) then return false end
  if not (UiMapPoint and UiMapPoint.CreateFromCoordinates) then return false end
  return try(C_Map.CanSetUserWaypointOnMap, uiMapID) == true
end

-- Places the user waypoint at a map position (x, y 0–1). true when it was placed.
function Compat.SetUserWaypoint(uiMapID, x, y)
  if not Compat.CanSetUserWaypoint(uiMapID) then return false end
  local ok, point = pcall(UiMapPoint.CreateFromCoordinates, uiMapID, x, y)
  if not ok or type(point) ~= "table" then return false end
  return (pcall(C_Map.SetUserWaypoint, point))
end

-- true or false: whether the client has a user waypoint now; nil when it cannot tell.
function Compat.HasUserWaypoint()
  if not (C_Map and C_Map.HasUserWaypoint) then return nil end
  local ok, has = pcall(C_Map.HasUserWaypoint)
  if not ok then return nil end
  return has and true or false
end

-- uiMapID, x, y of the current user waypoint, or nil when there is none or it cannot be read.
-- The client may hand the point back on another map than the one it was set on.
function Compat.GetUserWaypoint()
  if not (C_Map and C_Map.GetUserWaypoint) or Compat.HasUserWaypoint() == false then return nil end
  local point = try(C_Map.GetUserWaypoint)
  local position = type(point) == "table" and point.position
  if type(position) ~= "table" or type(point.uiMapID) ~= "number" then return nil end
  local x, y
  if type(position.GetXY) == "function" then
    x, y = position:GetXY()
  else
    x, y = position.x, position.y -- a plain vector without Vector2DMixin
  end
  if type(x) ~= "number" or type(y) ~= "number" then return nil end
  return point.uiMapID, x, y
end

function Compat.ClearUserWaypoint()
  if C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
end

-- Plays a SOUNDKIT sound by name ("MAP_PING"); silent when the client lacks it.
function Compat.PlaySound(kit)
  local id = type(SOUNDKIT) == "table" and SOUNDKIT[kit]
  if id and type(PlaySound) == "function" then pcall(PlaySound, id) end
end

-- Radians from north, counterclockwise (V06), or nil (instances, secret, missing API).
function Compat.GetPlayerFacing()
  local facing = try(GetPlayerFacing)
  if type(facing) ~= "number" or Compat.IsSecret(facing) then return nil end
  return facing
end

-- inInstance, instanceType ("party", "raid", "pvp", "arena", "scenario", "none").
function Compat.IsInInstance()
  if type(IsInInstance) ~= "function" then return false, "none" end
  local ok, inInstance, instanceType = pcall(IsInInstance)
  if not ok then return false, "none" end
  return inInstance == true, instanceType or "none"
end

-- The player's professions from GetProfessions/GetProfessionInfo (V15):
-- { { skillLine = 171, rank = 1, max = 75 }, ... }. GetProfessions may return nil holes.
function Compat.GetProfessionList()
  local list = {}
  if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then return list end
  local ok, a, b, c, d, e, f = pcall(GetProfessions)
  if not ok then return list end
  for _, index in ipairs({ a or false, b or false, c or false, d or false, e or false, f or false }) do
    if index then
      local okInfo, _, _, rank, maxRank, _, _, skillLine = pcall(GetProfessionInfo, index)
      if okInfo and type(skillLine) == "number" then
        list[#list + 1] = { skillLine = skillLine, rank = rank, max = maxRank }
      end
    end
  end
  return list
end

-- rank, maxRank of a skill line the player has (weapon skill, profession), or nil (V14).
function Compat.GetSkillLineRank(skillLineID)
  if not (C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID) then return nil end
  local info = try(C_SkillInfo.GetSkillLineInfoByID, skillLineID)
  if type(info) ~= "table" or info.isHeader or type(info.rank) ~= "number" then return nil end
  return info.rank, info.maxRank
end

-- The client's coin textures, after a number in Util.FormatMoney.
Compat.COIN_ICONS = {
  gold = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t",
  silver = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
  copper = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t",
}

-- Money with coin icons: "1[g] 32[s]". The client's own text when it has a helper, else Nestie's
-- (Forever lacks GetCoinTextureString, V54); nil only for a value that is not a number.
function Compat.CoinText(copper)
  if type(copper) ~= "number" or Compat.IsSecret(copper) then return nil end
  local text = try(GetCoinTextureString, copper)
    or try(C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString, copper)
  if type(text) == "string" and text ~= "" then return text end
  return ns.Util.FormatMoney(copper, Compat.COIN_ICONS)
end

-- Minimap view radius in yards, or nil when the client cannot tell (V07).
function Compat.GetMinimapRadius()
  if not C_Minimap then return nil end
  local radius = try(C_Minimap.GetViewRadius)
  if type(radius) == "number" and radius > 0 then return radius end
  return nil
end

-- "ROUND", "SQUARE", "CORNER-TOPLEFT" ... Defined by minimap addons (SexyMap, ElvUI, ...).
function Compat.GetMinimapShape()
  local shape = try(GetMinimapShape)
  if type(shape) == "string" then return shape end
  return "ROUND"
end

-- "Creature-0-XXXX-X-XXX-<npcID>-<spawnUID>" -> npcID; nil for players, pets, secret GUIDs.
function Compat.NpcIdFromGUID(guid)
  if guid == nil or Compat.IsSecret(guid) or type(guid) ~= "string" then return nil end
  local unitType, _, _, _, _, npcID = strsplit("-", guid)
  if unitType == "Creature" or unitType == "Vehicle" then return tonumber(npcID) end
  return nil
end

---------------------------------------------------------------------------
-- Units and the open merchant (Quests, Conveniences). Read only: nothing here buys, sells, repairs
-- or changes a merchant window (docs/12-COMPATIBILITY.md §1).
---------------------------------------------------------------------------

-- Whether a unit is dead (a corpse whose nameplate stays up). nil when the client hides it (secret in combat).
function Compat.UnitIsDead(unit)
  if type(UnitIsDead) ~= "function" then return nil end
  local ok, dead = pcall(UnitIsDead, unit)
  if not ok or Compat.IsSecret(dead) then return nil end
  return dead == true or dead == 1
end

-- npcID of a unit ("npc", "target"), or nil (players, pets, no unit, secret GUID).
function Compat.UnitNpcID(unit)
  return Compat.NpcIdFromGUID(try(UnitGUID, unit))
end

-- A unit's name, or nil (no unit, secret value).
function Compat.UnitName(unit)
  local name = try(UnitName, unit)
  if type(name) ~= "string" or Compat.IsSecret(name) then return nil end
  return name
end

-- Whether another player tagged a unit, so it gives the player no credit (false when unknown).
function Compat.UnitIsTapDenied(unit)
  local denied = try(UnitIsTapDenied, unit)
  return not Compat.IsSecret(denied) and denied == true
end

function Compat.CanMerchantRepair()
  return try(CanMerchantRepair) == true
end

-- classID, subClassID of an item without the item cache (V26), or nil.
function Compat.GetItemClass(itemID)
  local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if type(fn) ~= "function" then return nil end
  local ok, _, _, _, _, _, classID, subClassID = pcall(fn, itemID)
  if not ok or type(classID) ~= "number" then return nil end
  return classID, subClassID
end

---------------------------------------------------------------------------
-- Merchant actions (Conveniences, docs/13-FEATURE-CONVENIENCES.md, ADR-020). Unlike the read-only
-- wrappers above, RepairAll and SellBagItem spend gold and sell items: only the Conveniences
-- module calls them, only while a merchant window is open and only for features the user turned
-- on. Nothing here touches MerchantFrame or a bag frame.
---------------------------------------------------------------------------

-- A plain number, or nil (missing, not a number, secret).
local function number(value)
  if type(value) ~= "number" or Compat.IsSecret(value) then return nil end
  return value
end

-- The open merchant's items (V92): { { index, itemID, name, price (copper), stack } }, in window order. Items
-- sold for something other than gold alone, and unknown ones, are left out.
function Compat.GetMerchantItems()
  local items = {}
  local count = number(try(GetMerchantNumItems))
  if not count then return items end
  for i = 1, count do
    local id = number(try(GetMerchantItemID, i))
    local name, price, stack, extended
    local info = C_MerchantFrame and C_MerchantFrame.GetItemInfo and try(C_MerchantFrame.GetItemInfo, i)
    if type(info) == "table" then
      name, price, stack, extended = info.name, info.price, info.stackCount, info.hasExtendedCost
    elseif type(GetMerchantItemInfo) == "function" then
      local ok, n, _, p, q, _, _, _, ext = pcall(GetMerchantItemInfo, i)
      if ok then name, price, stack, extended = n, p, q, ext end
    end
    if id and type(name) == "string" and not Compat.IsSecret(name) and number(price) and not extended then
      items[#items + 1] = { index = i, itemID = id, name = name, price = price, stack = number(stack) or 1 }
    end
  end
  return items
end

-- itemLevel, minLevel (the level needed to use it) of an item; nil while it is not in the client's cache.
function Compat.GetItemLevels(itemID)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(fn) ~= "function" then return nil end
  local ok, name, _, _, itemLevel, minLevel = pcall(fn, itemID)
  if not ok or name == nil then return nil end
  return number(itemLevel) or 0, number(minLevel) or 0
end

-- cost (copper), canRepair at the open merchant (V40). 0, false without a repair merchant.
function Compat.GetRepairCost()
  if type(GetRepairAllCost) ~= "function" then return 0, false end
  local ok, cost, canRepair = pcall(GetRepairAllCost)
  if not ok then return 0, false end
  return number(cost) or 0, canRepair == true
end

-- Repairs everything at the open merchant from the guild bank (useGuild) or the player's gold.
-- true when the call went through; whether it was paid shows in GetRepairCost afterwards.
function Compat.RepairAll(useGuild)
  if type(RepairAllItems) ~= "function" then return false end
  return (pcall(RepairAllItems, useGuild == true))
end

-- The player's gold in copper, or nil.
function Compat.GetMoney()
  return number(try(GetMoney))
end

-- What the client says about paying repairs from the guild bank (V41):
--   inGuild     the player is in a guild
--   canRepair   the player's rank may pay repairs from the guild bank
--   withdraw    copper the player may still take today; -1 = no limit (guild master)
--   money       copper in the guild bank
-- Values the client does not give are nil; outside a guild only inGuild is set.
function Compat.GetGuildRepairInfo()
  local info = { inGuild = try(IsInGuild) == true }
  if not info.inGuild then return info end
  info.canRepair = try(CanGuildBankRepair) == true
  info.withdraw = number(try(GetGuildBankWithdrawMoney))
  info.money = number(try(GetGuildBankMoney))
  return info
end

-- Bag IDs to look through: the backpack (0) and the equipped bags (V42).
function Compat.GetBagIDs()
  local last = number(NUM_TOTAL_EQUIPPED_BAG_SLOTS) or number(NUM_BAG_SLOTS) or 4
  local ids = {}
  for bag = 0, last do ids[#ids + 1] = bag end
  return ids
end

-- The item in one bag slot (V42): { bag, slot, itemID, quality, count, hasNoValue, locked, link },
-- or nil for an empty slot or one the client cannot describe. quality and link may be nil.
function Compat.GetBagSlot(bag, slot)
  if not (C_Container and C_Container.GetContainerItemInfo) then return nil end
  local info = try(C_Container.GetContainerItemInfo, bag, slot)
  local itemID = type(info) == "table" and number(info.itemID)
  if not itemID then return nil end
  return {
    bag = bag, slot = slot, itemID = itemID,
    quality = number(info.quality), count = number(info.stackCount) or 1,
    hasNoValue = info.hasNoValue == true, locked = info.isLocked == true,
    link = type(info.hyperlink) == "string" and info.hyperlink or nil,
  }
end

-- Items in the player's bags (Compat.GetBagSlot for each filled slot), then the number of bags
-- that have slots and of their slots: { item, ... }, bags, slots.
function Compat.GetBagItems()
  local items, bags, slots = {}, 0, 0
  if not (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo) then
    return items, bags, slots
  end
  for _, bag in ipairs(Compat.GetBagIDs()) do
    local count = number(try(C_Container.GetContainerNumSlots, bag)) or 0
    if count > 0 then
      bags, slots = bags + 1, slots + count
    end
    for slot = 1, count do
      items[#items + 1] = Compat.GetBagSlot(bag, slot)
    end
  end
  return items, bags, slots
end

-- Vendor price of one item in copper (V42), or nil while the item is not in the client's cache.
function Compat.GetItemSellPrice(itemID)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(fn) ~= "function" then return nil end
  local ok, name, _, _, _, _, _, _, _, _, _, sellPrice = pcall(fn, itemID)
  if not ok or name == nil then return nil end
  return number(sellPrice)
end

-- An item's chat link, or nil while the item is not in the client's cache.
function Compat.GetItemLink(itemID)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(fn) ~= "function" then return nil end
  local ok, name, link = pcall(fn, itemID)
  if not ok or name == nil or type(link) ~= "string" then return nil end
  return link
end

-- name, quality, icon of an item. name and quality are nil while the item is not in the client's
-- cache (ask with RequestItem, ITEM_DATA_LOAD_RESULT follows); the icon also comes without it
-- (GetItemInfoInstant, V26).
function Compat.GetItemDisplay(itemID)
  local name, quality, icon
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(info) == "function" then
    local ok, n, _, q, _, _, _, _, _, _, texture = pcall(info, itemID)
    if ok and type(n) == "string" and not Compat.IsSecret(n) then name, quality, icon = n, number(q), texture end
  end
  if icon == nil then
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(instant) == "function" then
      local ok, _, _, _, _, texture = pcall(instant, itemID)
      if ok then icon = texture end
    end
  end
  return name, quality, icon
end

-- r, g, b the client draws an item quality in, or nil (unknown quality, missing API).
function Compat.GetQualityColor(quality)
  if type(quality) ~= "number" then return nil end
  if C_Item and C_Item.GetItemQualityColor then
    local ok, r, g, b = pcall(C_Item.GetItemQualityColor, quality)
    if ok and type(r) == "number" then return r, g, b end
  end
  local color = type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[quality]
  if type(color) == "table" and color.r then return color.r, color.g, color.b end
  return nil
end

-- Asks the client to load an item into its cache (a later GetItemSellPrice finds it).
function Compat.RequestItem(itemID)
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
end

-- true / false while the client can tell whether a merchant window is open, nil when it cannot.
-- Asks the interaction manager; Nestie never reads MerchantFrame (ADR-020).
function Compat.IsMerchantOpen()
  local manager = C_PlayerInteractionManager
  local merchant = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Merchant
  if not (manager and manager.IsInteractingWithNpcOfType and merchant) then return nil end
  local ok, open = pcall(manager.IsInteractingWithNpcOfType, merchant)
  if not ok or Compat.IsSecret(open) then return nil end
  return open == true
end

-- Sells the item in a bag slot to the open merchant (V43). The client call (UseContainerItem)
-- uses, equips or eats the item when no merchant is open, so the caller tracks MERCHANT_SHOW /
-- MERCHANT_CLOSED itself; this refuses in combat and when the client says no merchant is open.
-- true when the call went through.
function Compat.SellBagItem(bag, slot)
  if Compat.InCombat() or Compat.IsMerchantOpen() == false then return false end
  if not (C_Container and C_Container.UseContainerItem) then return false end
  return (pcall(C_Container.UseContainerItem, bag, slot))
end

-- Items on the merchant's buyback tab, or nil.
function Compat.GetBuybackCount()
  return number(try(GetNumBuybackItems))
end

-- Free slots in the normal bags (quivers, ammo pouches and other special bags do not count), or nil.
function Compat.GetFreeBagSlots()
  if not (C_Container and C_Container.GetContainerNumFreeSlots) then return nil end
  local free = 0
  for _, bag in ipairs(Compat.GetBagIDs()) do
    local ok, n, bagType = pcall(C_Container.GetContainerNumFreeSlots, bag)
    if ok and number(n) and (bagType == nil or bagType == 0) then free = free + n end
  end
  return free
end

---------------------------------------------------------------------------
-- Loot (Conveniences fast loot, docs/13-FEATURE-CONVENIENCES.md §Hızlı yağma, V46). Nothing here
-- confirms a bind-on-pickup item or a roll: those stay the player's.
---------------------------------------------------------------------------

local LOOT_KINDS = { [2] = "money", [3] = "currency" } -- Enum.LootSlotType: 1 item, 2 money, 3 currency

-- The open loot window's slots that still hold something: { { index, kind = "item" | "money" |
-- "currency", locked } }; empty when no window is open or the client lacks the API.
function Compat.GetLootSlots()
  local slots = {}
  local count = number(try(GetNumLootItems))
  if not count or type(GetLootSlotInfo) ~= "function" then return slots end
  for i = 1, count do
    if type(LootSlotHasItem) ~= "function" or try(LootSlotHasItem, i) then
      -- texture, name, quantity, currencyID, quality, locked, …
      local ok, _, _, _, _, _, locked = pcall(GetLootSlotInfo, i)
      slots[#slots + 1] = {
        index = i, kind = LOOT_KINDS[number(try(GetLootSlotType, i))] or "item", locked = ok and locked == true,
      }
    end
  end
  return slots
end

function Compat.LootSlot(index)
  if type(LootSlot) ~= "function" then return false end
  return (pcall(LootSlot, index))
end

-- The game's Auto Loot option (Esc → Options → Controls). Read only.
function Compat.IsAutoLootDefault()
  local value = Compat.GetCVar("autoLootDefault")
  return value == "1" or value == 1 or value == true
end

-- Whether a loot window that opens now loots by itself: Auto Loot, flipped while the auto-loot
-- key (Shift by default) is held.
function Compat.IsAutoLooting()
  local flipped = try(IsModifiedClick, "AUTOLOOTTOGGLE")
  return Compat.IsAutoLootDefault() ~= (flipped == true or flipped == 1)
end

---------------------------------------------------------------------------
-- Quest givers and the quest log (Quests module, docs/15-FEATURE-QUESTS.md, V47–V49). Only the
-- public quest calls; the quest and gossip frames are never read or changed.
---------------------------------------------------------------------------

local function flag(value)
  return value == true or value == 1
end

-- A gossip window's quests (V47): available, active as lists of
-- { key, questID, title, isComplete, isTrivial, isIgnored }, in the order the window lists them.
function Compat.GetGossipQuests()
  local function list(fn)
    local out = {}
    local quests = C_GossipInfo and try(C_GossipInfo[fn])
    if type(quests) ~= "table" then return out end
    for _, q in ipairs(quests) do
      local id = number(q.questID)
      if id then
        out[#out + 1] = { key = id, questID = id, title = q.title, isComplete = flag(q.isComplete),
          isTrivial = flag(q.isTrivial), isIgnored = flag(q.isIgnored) }
      end
    end
    return out
  end
  return list("GetAvailableQuests"), list("GetActiveQuests")
end

-- kind: "available" | "active"
function Compat.SelectGossipQuest(kind, questID)
  local fn = C_GossipInfo and C_GossipInfo[kind == "active" and "SelectActiveQuest" or "SelectAvailableQuest"]
  if type(fn) ~= "function" then return false end
  return (pcall(fn, questID))
end

-- An old-style greeting window's quests (QUEST_GREETING, V47): available, active as lists of
-- { key, index, questID, title, isComplete, isTrivial }. key is the quest ID, or the title when the
-- client gives no ID.
function Compat.GetGreetingQuests()
  local available, active = {}, {}
  for i = 1, number(try(GetNumAvailableQuests)) or 0 do
    local title = try(GetAvailableTitle, i)
    local ok, isTrivial, _, _, _, questID = pcall(GetAvailableQuestInfo, i)
    questID = ok and number(questID) or nil
    available[#available + 1] = { key = questID or title or i, index = i, questID = questID, title = title,
      isTrivial = ok and flag(isTrivial) }
  end
  for i = 1, number(try(GetNumActiveQuests)) or 0 do
    local ok, title, isComplete = pcall(GetActiveTitle, i)
    local questID = number(try(GetActiveQuestID, i))
    active[#active + 1] = { key = questID or (ok and title) or i, index = i, questID = questID,
      title = ok and title or nil, isComplete = ok and flag(isComplete) }
  end
  return available, active
end

function Compat.SelectGreetingQuest(kind, index)
  local fn = kind == "active" and SelectActiveQuest or SelectAvailableQuest
  if type(fn) ~= "function" then return false end
  return (pcall(fn, index))
end

-- What the open quest window offers (QUEST_DETAIL, V48): { questID, fromPlayer, autoAccepted,
-- trivial }. fromPlayer: a group member shared it; trivial: grey for the player's level (nil when
-- the client cannot tell).
function Compat.GetQuestOffer()
  local questID = number(try(GetQuestID))
  local fromPlayer = false
  for _, unit in ipairs({ "questnpc", "npc" }) do
    local isPlayer = try(UnitIsPlayer, unit)
    if isPlayer ~= nil and not Compat.IsSecret(isPlayer) and flag(isPlayer) then fromPlayer = true end
  end
  local trivial
  if questID and C_QuestLog and C_QuestLog.IsQuestTrivial then trivial = flag(try(C_QuestLog.IsQuestTrivial, questID)) end
  return { questID = questID, fromPlayer = fromPlayer, autoAccepted = flag(try(QuestGetAutoAccept)), trivial = trivial }
end

-- "accept" | "acknowledge" (the client accepted it already) | "confirm" (an escort started by a
-- group member, QUEST_ACCEPT_CONFIRM) | "complete" (QUEST_PROGRESS) | "reward" (QUEST_COMPLETE, with
-- the choice). true when the call went through.
function Compat.QuestAction(action, choice)
  if action == "accept" then
    return type(AcceptQuest) == "function" and (pcall(AcceptQuest))
  elseif action == "acknowledge" then
    return type(AcknowledgeAutoAcceptQuest) == "function" and (pcall(AcknowledgeAutoAcceptQuest))
  elseif action == "confirm" then
    if type(ConfirmAcceptQuest) ~= "function" then return false end
    local ok = pcall(ConfirmAcceptQuest)
    if ok and type(StaticPopup_Hide) == "function" then pcall(StaticPopup_Hide, "QUEST_ACCEPT") end
    return ok
  elseif action == "complete" then
    return type(CompleteQuest) == "function" and (pcall(CompleteQuest))
  elseif action == "reward" then
    return type(GetQuestReward) == "function" and (pcall(GetQuestReward, choice or 0))
  end
  return false
end

-- The quest window at QUEST_PROGRESS (V48): { completable, money } (copper the turn-in costs).
function Compat.GetQuestProgress()
  return { completable = flag(try(IsQuestCompletable)), money = number(try(GetQuestMoneyToGet)) or 0 }
end

-- Reward choices at QUEST_COMPLETE (V48), 0 when there are none.
-- One reward choice of the quest window, or of the quest log's details (fromLog), by its index:
-- link (the item ID while the client has no link yet), count. nil without one (V61).
function Compat.GetQuestChoice(index, fromLog)
  local info = fromLog and GetQuestLogChoiceInfo or GetQuestItemInfo
  local linkOf = fromLog and GetQuestLogItemLink or GetQuestItemLink
  if type(info) ~= "function" then return nil end
  -- name, texture, count, quality, usable, itemID; the log's call takes no "choice"
  local r
  if fromLog then r = { pcall(info, index) } else r = { pcall(info, "choice", index) } end
  if not r[1] then return nil end
  local count, itemID = r[4], r[7]
  local link = try(linkOf, "choice", index)
  if type(link) ~= "string" or Compat.IsSecret(link) then link = number(itemID) end
  if not link then return nil end
  return link, number(count) or 1
end

function Compat.GetQuestChoiceCount()
  return number(try(GetNumQuestChoices)) or 0
end

Compat.QUEST_LOG_MAX = 20 -- Classic's quest log; used when the client cannot tell

-- quests in the log, how many it holds (V48). count is nil when the client cannot tell.
function Compat.GetQuestLogCount()
  local count
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
    local ok, _, quests = pcall(C_QuestLog.GetNumQuestLogEntries)
    count = ok and number(quests) or nil
  end
  if not count and type(GetNumQuestLogEntries) == "function" then
    local ok, _, quests = pcall(GetNumQuestLogEntries)
    count = ok and number(quests) or nil
  end
  local max = C_QuestLog and number(try(C_QuestLog.GetMaxNumQuestsCanAccept))
    or number(MAX_QUESTS) or Compat.QUEST_LOG_MAX
  return count, max
end

-- The quests in the log (V49): { { questID, complete } }, headers left out.
function Compat.GetQuestLogQuests()
  local out = {}
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
    local ok, entries = pcall(C_QuestLog.GetNumQuestLogEntries)
    for i = 1, ok and number(entries) or 0 do
      local info = try(C_QuestLog.GetInfo, i)
      local questID = type(info) == "table" and number(info.questID)
      if questID and questID > 0 and not flag(info.isHeader) then
        local complete = flag(info.isComplete) or (C_QuestLog.IsComplete and flag(try(C_QuestLog.IsComplete, questID)))
        out[#out + 1] = { questID = questID, complete = complete and true or false }
      end
    end
    return out
  end
  if type(GetQuestLogTitle) ~= "function" then return out end
  local ok, entries = pcall(GetNumQuestLogEntries)
  for i = 1, ok and number(entries) or 0 do
    -- title, level, suggestedGroup, isHeader, isCollapsed, isComplete, frequency, questID
    local okTitle, _, _, _, isHeader, _, isComplete, _, questID = pcall(GetQuestLogTitle, i)
    questID = okTitle and number(questID)
    if questID and not flag(isHeader) then
      out[#out + 1] = { questID = questID, complete = isComplete == 1 or isComplete == true }
    end
  end
  return out
end

-- A quest's objectives in the client's order (V49): { { type, finished, have, need } } where type
-- is "monster", "item", "object", "event", …; {} when the client cannot tell.
function Compat.GetQuestObjectives(questID)
  local out = {}
  if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return out end
  local list = try(C_QuestLog.GetQuestObjectives, questID)
  for _, o in ipairs(type(list) == "table" and list or {}) do
    if type(o) == "table" then
      out[#out + 1] = { type = o.type, finished = flag(o.finished), have = number(o.numFulfilled), need = number(o.numRequired) }
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Nameplates (Quests module, nameplate quest marks, V50). Only Nestie's own frames are put on a
-- nameplate; Blizzard's and other addons' nameplate frames are only read (an anchor).
---------------------------------------------------------------------------

Compat.MAX_NAMEPLATES = 40

-- The nameplate frame of a unit ("nameplate3"), or nil (none, or a forbidden one).
function Compat.GetNamePlate(unit)
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
  local plate = try(C_NamePlate.GetNamePlateForUnit, unit, false)
  return type(plate) == "table" and plate or nil
end

-- Unit tokens of the nameplates shown now.
function Compat.GetNamePlateUnits()
  local units = {}
  for i = 1, Compat.MAX_NAMEPLATES do
    local unit = "nameplate" .. i
    if flag(try(UnitExists, unit)) then units[#units + 1] = unit end
  end
  return units
end

---------------------------------------------------------------------------
-- Auras, weapon enchants and the group (Skills module, docs/17-FEATURE-SKILLS.md, V52). Read only.
---------------------------------------------------------------------------

Compat.MAX_BUFFS = 40

local function readAura(aura) return aura.spellId, aura.name, aura.expirationTime end

-- A unit's buffs as far as the client shows them: { { spellId, name, expires } } where expires is the GetTime() it
-- ends at, 0 for none, then complete. complete is false when the client hid part of an aura (secret values in
-- combat, ADR-023): an aura whose spell ID and name are both hidden is left out, a hidden end time reads as none.
function Compat.ReadBuffs(unit)
  local out, complete = {}, true
  local function add(id, name, expires)
    local idOk, nameOk, timeOk = not Compat.IsSecret(id), not Compat.IsSecret(name), not Compat.IsSecret(expires)
    if not (idOk and nameOk and timeOk) then complete = false end
    if idOk or nameOk then
      out[#out + 1] = { spellId = idOk and number(id) or nil, name = nameOk and type(name) == "string" and name or nil,
        expires = timeOk and number(expires) or 0 }
    end
  end
  if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
    for i = 1, Compat.MAX_BUFFS do
      local aura = try(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
      if aura == nil then break end
      -- a hidden aura may be a secret table, or one whose fields cannot be read: it counts as hidden
      local ok, id, name, expires = false, nil, nil, nil
      if type(aura) == "table" and not Compat.IsSecret(aura) then
        ok, id, name, expires = pcall(readAura, aura)
      end
      if ok then add(id, name, expires) else complete = false end
    end
    return out, complete
  end
  if type(UnitBuff) ~= "function" then return out, complete end
  for i = 1, Compat.MAX_BUFFS do
    -- name, icon, count, dispelType, duration, expirationTime, source, stealable, personal, spellId
    local ok, name, _, _, _, _, expires, _, _, _, spellId = pcall(UnitBuff, unit, i)
    if not ok or type(name) == "nil" then break end
    add(spellId, name, expires)
  end
  return out, complete
end

-- A unit's buffs (as ReadBuffs); nil when the client hides any of them.
function Compat.GetBuffs(unit)
  local out, complete = Compat.ReadBuffs(unit)
  if not complete then return nil end
  return out
end

-- The spell an action button casts: a spell's ID, or a macro's spell now; nil for anything else or a hidden value.
function Compat.GetActionSpell(slot)
  if type(GetActionInfo) ~= "function" then return nil end
  local ok, kind, id = pcall(GetActionInfo, slot)
  if not ok or Compat.IsSecret(kind) or Compat.IsSecret(id) then return nil end
  if kind == "spell" then return number(id) end
  if kind == "macro" and type(GetMacroSpell) == "function" then
    local found, spell = pcall(GetMacroSpell, id)
    if found then return number(spell) end
  end
  return nil
end

-- The spells the player presses (P30-7): in combat the cast event may hide its spell ID, so the Skills module
-- matches the cast to the spell pressed just before it. Followed: action buttons (UseAction), /cast
-- (CastSpellByName) and CastSpellByID. Post-hooks only (hooksecurefunc): the client's call runs as it always
-- does, and only Nestie's own handler runs after it. Installed once, the first time; fn replaces the handler.
--   Compat.HookSpellPresses(function(spellID | nil, name | nil) end) -> true when a hook is in
local pressHooked, onPress = false, nil

local function castName(name)
  if type(name) ~= "string" or Compat.IsSecret(name) then return nil end
  name = name:gsub("%(.-%)", ""):match("^%s*(.-)%s*$") -- "Lightning Shield(Rank 3)" -> "Lightning Shield"
  return name ~= "" and name or nil
end

local function followPress(global, read)
  if type(_G[global]) ~= "function" then return false end
  return (pcall(hooksecurefunc, global, function(...)
    if not onPress then return end
    local ok, spellID, name = pcall(read, ...)
    if ok and (spellID or name) then pcall(onPress, spellID, name) end
  end))
end

function Compat.HookSpellPresses(fn)
  onPress = fn
  if pressHooked then return true end
  local action = followPress("UseAction", function(slot) return Compat.GetActionSpell(slot), nil end)
  local byName = followPress("CastSpellByName", function(name) return nil, castName(name) end)
  local byID = followPress("CastSpellByID", function(id) return number(id), nil end)
  pressHooked = action or byName or byID
  return pressHooked
end

-- The minimap tracking types that are spells (Find Herbs, Find Minerals, a hunter's tracks; V11):
-- { { spellID, name, active } }, nil without the API. Forever returns a table per type (name, active,
-- type = "spell", spellID); older clients return name, texture, active, category, nested, spellID.
-- A type the client hides a value of is left out.
function Compat.GetTrackingSpells()
  local M = C_Minimap
  if not (M and type(M.GetNumTrackingTypes) == "function" and type(M.GetTrackingInfo) == "function") then return nil end
  local count = number(try(M.GetNumTrackingTypes))
  if not count then return nil end
  local out = {}
  for i = 1, count do
    local ok, a, _, c, d, _, f = pcall(M.GetTrackingInfo, i)
    if ok then
      local name, active, kind, spellID
      if type(a) == "table" then
        name, active, kind, spellID = a.name, a.active, a.type, a.spellID
      else
        name, active, kind, spellID = a, c, d, f
      end
      if not (Compat.IsSecret(name) or Compat.IsSecret(active) or Compat.IsSecret(kind) or Compat.IsSecret(spellID))
        and kind == "spell" then
        out[#out + 1] = { spellID = number(spellID), name = type(name) == "string" and name or nil,
          active = active == true or active == 1 }
      end
    end
  end
  return out
end

-- Temporary weapon enchants (poisons, imbues, oils): { main = { has, remaining }, off = { has,
-- remaining } }, remaining in seconds; nil while the client hides them (secret values). Mainline returns
-- an enchant ID after the charges, Classic does not; both layouts are read.
function Compat.GetWeaponEnchants()
  local w = { main = { has = false }, off = { has = false } }
  if type(GetWeaponEnchantInfo) ~= "function" then return w end
  local r = { pcall(GetWeaponEnchantInfo) }
  if not r[1] then return w end
  for i = 2, 9 do
    if Compat.IsSecret(r[i]) then return nil end -- hidden (in combat): not known now
  end
  local offAt = type(r[5]) == "boolean" and 5 or 6
  local function hand(has, ms)
    local seconds = number(ms)
    return { has = flag(has), remaining = seconds and seconds / 1000 or nil }
  end
  w.main, w.off = hand(r[2], r[3]), hand(r[offAt], r[offAt + 1])
  return w
end

Compat.MAIN_HAND, Compat.OFF_HAND = 16, 17

-- Whether an equipment slot holds a weapon: a shield or a held item in the off hand takes no enchant.
function Compat.IsWeaponInSlot(slot)
  local itemID = number(try(GetInventoryItemID, "player", slot))
  return itemID ~= nil and Compat.GetItemClass(itemID) == 2 -- Enum.ItemClass.Weapon
end

-- Unit tokens of the other group members: raid1… in a raid (the player left out), party1… in a
-- party, none alone.
function Compat.GetGroupUnits()
  local units = {}
  if flag(try(IsInRaid)) then
    for i = 1, number(try(GetNumGroupMembers)) or 0 do
      local unit = "raid" .. i
      if not flag(try(UnitIsUnit, unit, "player")) then units[#units + 1] = unit end
    end
  elseif flag(try(IsInGroup)) then
    for i = 1, 4 do
      if flag(try(UnitExists, "party" .. i)) then units[#units + 1] = "party" .. i end
    end
  end
  return units
end

---------------------------------------------------------------------------
-- Threat (Threat module, docs/19-FEATURE-THREAT.md, V57). Read only. Forever hands the threat
-- values over readable; a value that does come back secret leaves that unit out.
---------------------------------------------------------------------------

-- tanking, scaled (percent of what pulls aggro), raw (percent of the one tanking), value (the
-- client's threat points, hundredths) of a unit on a mob's threat table; nil when it is not on it.
function Compat.GetThreat(unit, mob)
  if type(UnitDetailedThreatSituation) ~= "function" then return nil end
  local ok, tanking, _, scaled, raw, value = pcall(UnitDetailedThreatSituation, unit, mob)
  if not ok or Compat.IsSecret(tanking) or Compat.IsSecret(scaled) or Compat.IsSecret(raw) or Compat.IsSecret(value) then
    return nil
  end
  scaled = number(scaled)
  if not scaled then return nil end
  return tanking == true, scaled, number(raw), number(value)
end

-- Whether two unit tokens are the same unit; false when either is missing or the answer is secret.
function Compat.UnitIsUnit(a, b)
  local same = try(UnitIsUnit, a, b)
  return not Compat.IsSecret(same) and flag(same)
end

-- "TANK" | "HEALER" | "DAMAGER" | "NONE" for the player or a group member, nil when the client
-- has no roles or hides it.
function Compat.UnitGroupRole(unit)
  local role = try(UnitGroupRolesAssigned, unit)
  if type(role) ~= "string" or Compat.IsSecret(role) then return nil end
  return role
end

-- Whether a unit is the player, a group member or one of their pets.
function Compat.UnitInGroup(unit)
  if Compat.UnitIsUnit(unit, "player") or Compat.UnitIsUnit(unit, "pet") then return true end
  local function yes(fn)
    local value = try(fn, unit)
    return not Compat.IsSecret(value) and flag(value)
  end
  return yes(UnitPlayerOrPetInParty) or yes(UnitPlayerOrPetInRaid)
end

-- Whether a unit exists and the player can attack it.
function Compat.UnitIsAttackable(unit)
  return flag(try(UnitExists, unit)) and flag(try(UnitCanAttack, "player", unit))
end

-- "WARRIOR" for a unit, nil for a pet, an NPC without a class, or a secret value.
function Compat.UnitClassFile(unit)
  if type(UnitClass) ~= "function" or not flag(try(UnitIsPlayer, unit)) then return nil end
  local ok, _, file = pcall(UnitClass, unit)
  if not ok or type(file) ~= "string" or Compat.IsSecret(file) then return nil end
  return file
end

-- The units whose threat a meter lists: the player (and pet), then the group members and theirs.
function Compat.GetThreatUnits(withPets)
  local units = { "player" }
  local function add(unit)
    if flag(try(UnitExists, unit)) then units[#units + 1] = unit end
  end
  if withPets then add("pet") end
  local raid = flag(try(IsInRaid))
  for _, unit in ipairs(Compat.GetGroupUnits()) do
    units[#units + 1] = unit
    if withPets then add(raid and unit:gsub("^raid", "raidpet") or unit:gsub("^party", "partypet")) end
  end
  return units
end

-- Whether the client has an atlas of this name (the game's own art for a Nestie frame).
function Compat.HasAtlas(name)
  if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
  return type(try(C_Texture.GetAtlasInfo, name)) == "table"
end

-- A group member that can be buffed now: connected, alive and in sight.
function Compat.UnitIsReachable(unit)
  return flag(try(UnitIsConnected, unit)) and not flag(try(UnitIsDeadOrGhost, unit)) and flag(try(UnitIsVisible, unit))
end

function Compat.UnitUsesMana(unit)
  return number(try(UnitPowerType, unit)) == 0 -- Enum.PowerType.Mana
end

-- What hides the reminder: { dead, taxi, vehicle, mounted, resting, combat }.
function Compat.GetPlayerState()
  return {
    dead = flag(try(UnitIsDeadOrGhost, "player")), taxi = flag(try(UnitOnTaxi, "player")),
    vehicle = flag(try(UnitInVehicle, "player")), mounted = flag(try(IsMounted)), resting = flag(try(IsResting)),
    combat = Compat.InCombat(),
  }
end

-- The spell an item casts when used (an elixir, a scroll, food): spellID or nil, name; nil without one.
function Compat.GetItemSpell(itemID)
  local fn = (C_Item and C_Item.GetItemSpell) or GetItemSpell
  if type(fn) ~= "function" then return nil end
  local ok, name, spellID = pcall(fn, itemID)
  if not ok or type(name) ~= "string" or Compat.IsSecret(name) then return nil end
  return number(spellID), name
end

---------------------------------------------------------------------------
-- Info Bar values (docs/16-FEATURE-INFOBAR.md, V51). Read only; the two clicks only open Blizzard's
-- own bags and character panel, never in combat.
---------------------------------------------------------------------------

Compat.EQUIPPED_FIRST, Compat.EQUIPPED_LAST = 1, 18 -- head … ranged; the shirt and tabard have no durability

-- The player's experience: cur, max of the level, rested (nil without rested XP); nil at the cap
-- or when the client gives nothing (V60).
function Compat.GetXP()
  local cur, max = number(try(UnitXP, "player")), number(try(UnitXPMax, "player"))
  if not cur or not max or max <= 0 then return nil end
  return cur, max, number(try(GetXPExhaustion))
end

-- The level cap of this client (60 on Forever).
function Compat.GetMaxLevel()
  return number(try(GetMaxPlayerLevel)) or 60
end

-- Whether the character can use an item now (level, skill: the client's red item), or nil when the
-- client does not say.
function Compat.IsUsableItem(itemID)
  local fn = (C_Item and C_Item.IsUsableItem) or IsUsableItem
  if type(fn) ~= "function" then return nil end
  local ok, usable = pcall(fn, itemID)
  if not ok or Compat.IsSecret(usable) then return nil end
  return usable and true or false
end

-- How many of an item the player carries in the bags.
function Compat.GetItemCount(itemID)
  local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
  return number(try(fn, itemID)) or 0
end

-- Arrows and bullets in the bags (item class 6, Projectile), counted by stack (V60).
local projectile = {} -- itemID -> true | false
function Compat.CountProjectiles()
  local total = 0
  for _, item in ipairs((Compat.GetBagItems())) do
    local is = projectile[item.itemID]
    if is == nil then
      is = Compat.GetItemClass(item.itemID) == 6
      projectile[item.itemID] = is
    end
    if is then total = total + item.count end
  end
  return total
end

-- Seconds left on an item's cooldown (0: ready), nil when the client cannot tell.
function Compat.GetItemCooldownLeft(itemID)
  local fn = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if type(fn) ~= "function" then return nil end
  local ok, start, duration = pcall(fn, itemID)
  start, duration = ok and number(start), ok and number(duration)
  if not start or not duration then return nil end
  if start == 0 or duration == 0 then return 0 end
  return math.max(0, start + duration - (number(try(GetTime)) or 0))
end

-- Where the hearthstone takes the player (the client's own place name), or nil.
function Compat.GetBindLocation()
  local place = try(GetBindLocation)
  if type(place) ~= "string" or Compat.IsSecret(place) or place == "" then return nil end
  return place
end

-- An item's name from the client, or nil while it is not cached.
function Compat.GetItemName(itemID)
  local fn = (C_Item and C_Item.GetItemNameByID) or (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local name = try(fn, itemID)
  if type(name) ~= "string" or Compat.IsSecret(name) then return nil end
  return name
end

-- Equipped items that wear: { { slot, cur, max } } (V51).
function Compat.GetDurabilitySlots()
  local slots = {}
  if type(GetInventoryItemDurability) ~= "function" then return slots end
  for slot = Compat.EQUIPPED_FIRST, Compat.EQUIPPED_LAST do
    local ok, cur, max = pcall(GetInventoryItemDurability, slot)
    cur, max = ok and number(cur), ok and number(max)
    if cur and max and max > 0 then slots[#slots + 1] = { slot = slot, cur = cur, max = max } end
  end
  return slots
end

-- The name of the item in an equipment slot, or nil.
function Compat.GetEquippedItemName(slot)
  local link = try(GetInventoryItemLink, "player", slot)
  if type(link) ~= "string" or Compat.IsSecret(link) then return nil end
  return link:match("%[(.-)%]")
end

-- home, world latency in milliseconds, or nil (V51).
function Compat.GetLatency()
  if type(GetNetStats) ~= "function" then return nil end
  local ok, _, _, home, world = pcall(GetNetStats)
  if not ok then return nil end
  return number(home), number(world)
end

function Compat.GetFramerate()
  return number(try(GetFramerate))
end

-- free, total slots in the normal bags (special bags do not count), or nil (V51).
function Compat.GetBagSpace()
  if not (C_Container and C_Container.GetContainerNumFreeSlots and C_Container.GetContainerNumSlots) then return nil end
  local free, total = 0, 0
  for _, bag in ipairs(Compat.GetBagIDs()) do
    local ok, n, bagType = pcall(C_Container.GetContainerNumFreeSlots, bag)
    if ok and number(n) and (bagType == nil or bagType == 0) then
      free = free + n
      total = total + (number(try(C_Container.GetContainerNumSlots, bag)) or 0)
    end
  end
  return free, total
end

-- hours, minutes of the realm's clock, or nil.
function Compat.GetRealmTime()
  if type(GetGameTime) ~= "function" then return nil end
  local ok, h, m = pcall(GetGameTime)
  if not ok then return nil end
  return number(h), number(m)
end

-- hours, minutes of the computer's clock.
function Compat.GetLocalTime()
  local fn = type(date) == "function" and date or (os and os.date)
  local t = fn and fn("*t")
  if type(t) ~= "table" then return nil end
  return t.hour, t.min
end

-- zone, sub-zone names from the client (never translated), or nil.
function Compat.GetZoneNames()
  local zone, sub = try(GetZoneText), try(GetSubZoneText)
  return type(zone) == "string" and zone ~= "" and zone or nil, type(sub) == "string" and sub ~= "" and sub or nil
end

-- Blizzard's bags open or close. true when the call went through.
function Compat.ToggleBags()
  if type(ToggleAllBags) ~= "function" then return false end
  return (pcall(ToggleAllBags))
end

---------------------------------------------------------------------------
-- Items for the gear advisor (Gear module, docs/20-FEATURE-GEAR.md, V63). Read only.
---------------------------------------------------------------------------

-- An item's stats as the client names them ({ ITEM_MOD_STRENGTH_SHORT = 7, … }), or nil.
function Compat.GetItemStats(link)
  if C_Item and C_Item.GetItemStats then
    local stats = try(C_Item.GetItemStats, link)
    if type(stats) == "table" then return stats end
  end
  if type(GetItemStats) == "function" then
    local stats = {}
    if pcall(GetItemStats, link, stats) and next(stats) then return stats end
  end
  return nil
end

-- What an item is: { equipLoc, classID, subclassID, minLevel } (minLevel 0 while not cached), or nil.
function Compat.GetItemEquipInfo(link)
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if type(instant) ~= "function" then return nil end
  local ok, _, _, _, equipLoc, _, classID, subclassID = pcall(instant, link)
  if not ok or type(equipLoc) ~= "string" or equipLoc == "" then return nil end
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local minLevel = 0
  if type(info) == "function" then
    local ok2, name, _, _, _, level = pcall(info, link)
    if ok2 and name then minLevel = number(level) or 0 end
  end
  return { equipLoc = equipLoc, classID = number(classID), subclassID = number(subclassID), minLevel = minLevel }
end

-- A client format string ("%s Armor", "(%s damage per second)", "Classes: %s") as a whole-line
-- Lua pattern capturing what stood for %s or %d: a number, or with text = true anything.
function Compat.TemplatePattern(template, text)
  local capture = text and "(.+)" or "([%d%.,]+)"
  local escaped = template:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
  return "^" .. escaped:gsub("%%[sd]", function() return capture end) .. "$"
end

-- "1,234" or "12.5" as a number: a comma before exactly three digits groups thousands, any other is
-- a decimal comma.
local function looseNumber(s)
  if s:match(",%d%d%d$") or s:match(",%d%d%d[,%.]") then s = s:gsub(",", "") end
  return tonumber((s:gsub(",", ".")))
end

-- Localized class name -> class token ("Priest" -> "PRIEST"), built once from the client's tables.
local classTokens
local function classToken(name)
  if not classTokens then
    classTokens = {}
    for _, list in ipairs({ LOCALIZED_CLASS_NAMES_MALE, LOCALIZED_CLASS_NAMES_FEMALE }) do
      if type(list) == "table" then
        for token, localized in pairs(list) do classTokens[localized] = token end
      end
    end
    if type(GetClassInfo) == "function" then
      for id = 1, 15 do
        local ok, localized, token = pcall(GetClassInfo, id)
        if ok and type(localized) == "string" and type(token) == "string" then classTokens[localized] = token end
      end
    end
  end
  return classTokens[name]
end

-- What an item's tooltip says that its stats do not, read with the client's own format strings so
-- any client language works: { dps, armor, classes = { PRIEST = true } } (each nil when the
-- tooltip has no such line), or nil without a tooltip. dps: a weapon's damage per second
-- (DPS_TEMPLATE); armor: the armor line (ARMOR_TEMPLATE), for clients whose GetItemStats leaves it
-- out; classes: the "Classes: Priest" line (ITEM_CLASSES_ALLOWED), names the client cannot map
-- to a class left out.
function Compat.ReadItemTooltip(link)
  if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
  local data = try(C_TooltipInfo.GetHyperlink, link)
  if type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
  local dps = Compat.TemplatePattern(type(DPS_TEMPLATE) == "string" and DPS_TEMPLATE or "(%s damage per second)")
  local armor = Compat.TemplatePattern(type(ARMOR_TEMPLATE) == "string" and ARMOR_TEMPLATE or "%s Armor")
  local classes = Compat.TemplatePattern(type(ITEM_CLASSES_ALLOWED) == "string" and ITEM_CLASSES_ALLOWED or "Classes: %s", true)
  local out = {}
  for _, line in ipairs(data.lines) do
    local text = line.leftText
    if type(text) == "string" and not Compat.IsSecret(text) then
      local value = text:match(dps)
      if value then out.dps = out.dps or looseNumber(value) end
      value = text:match(armor)
      if value then out.armor = out.armor or looseNumber(value) end
      value = text:match(classes)
      if value and not out.classes then
        for name in value:gmatch("[^,]+") do
          local token = classToken((name:gsub("^%s+", ""):gsub("%s+$", "")))
          if token then
            out.classes = out.classes or {}
            out.classes[token] = true
          end
        end
      end
    end
  end
  return out
end

-- The link of the item the player wears in an inventory slot, or nil.
function Compat.GetEquippedLink(slot)
  local link = try(GetInventoryItemLink, "player", slot)
  if type(link) ~= "string" or Compat.IsSecret(link) then return nil end
  return link
end

-- Points spent in each of the three talent trees: { a, b, c }. The client may answer in Classic's
-- layout (name, icon, points, …) or the later one (id, name, description, icon, points, …) (V63).
function Compat.GetTalentTreePoints()
  local points = { 0, 0, 0 }
  if type(GetTalentTabInfo) ~= "function" then return points end
  for tab = 1, 3 do
    local r = { pcall(GetTalentTabInfo, tab) }
    if r[1] then
      points[tab] = number(type(r[2]) == "string" and r[4] or r[6]) or 0
    end
  end
  return points
end

Compat.DUAL_WIELD = 674

-- The link of an item in a bag slot, at the open merchant, or among a quest's rewards.
function Compat.GetContainerItemLink(bag, slot)
  local link = C_Container and try(C_Container.GetContainerItemLink, bag, slot)
  return type(link) == "string" and link or nil
end

function Compat.GetMerchantItemLink(index)
  local link = try(GetMerchantItemLink, index)
  return type(link) == "string" and link or nil
end

function Compat.GetQuestRewardLink(kind, index, fromLog)
  local link = try(fromLog and GetQuestLogItemLink or GetQuestItemLink, kind, index)
  return type(link) == "string" and link or nil
end

-- Calls fn(tooltip, data) after the client fills any item tooltip (TooltipDataProcessor). true
-- when it is in; it cannot be taken out again, so fn checks its own settings.
function Compat.AddItemTooltipCall(fn)
  local processor = TooltipDataProcessor
  local kind = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
  if type(processor) ~= "table" or type(processor.AddTooltipPostCall) ~= "function" or not kind then return false end
  return (pcall(processor.AddTooltipPostCall, kind, fn))
end

---------------------------------------------------------------------------
-- The client's own interface frames (Interface module, docs/18-FEATURE-INTERFACE.md, V56). Only
-- found and read here; Modules/Interface/Bars.lua changes nothing but their alpha and mouse.
---------------------------------------------------------------------------

-- The first of these global names that is a frame ("MicroMenu", "MicroMenuContainer"), or nil.
function Compat.GetUIFrame(names)
  for _, name in ipairs(names) do
    local frame = resolve(name)
    if type(frame) == "table" and type(frame.SetAlpha) == "function" then return frame, name end
  end
  return nil
end

-- Whether Edit Mode is open (every frame it places shows then).
function Compat.IsEditModeOpen()
  local manager = resolve("EditModeManagerFrame")
  if type(manager) ~= "table" then return false end
  local ok, shown = pcall(manager.IsShown, manager)
  return ok and shown == true
end

-- Blizzard's character panel, out of combat only (opening a panel in combat is blocked).
function Compat.ToggleCharacter()
  if Compat.InCombat() or type(ToggleCharacter) ~= "function" then return false end
  return (pcall(ToggleCharacter, "PaperDollFrame"))
end

-- itemID, link of the item on the cursor (picked up from a bag), or nil (V45).
function Compat.GetCursorItem()
  if type(GetCursorInfo) ~= "function" then return nil end
  local ok, kind, itemID, link = pcall(GetCursorInfo)
  if not ok or kind ~= "item" then return nil end
  itemID = number(itemID)
  if not itemID then return nil end
  return itemID, type(link) == "string" and link or nil
end

-- spellID of a spell on the cursor (dragged out of the spellbook), or nil (V53).
function Compat.GetCursorSpell()
  if type(GetCursorInfo) ~= "function" then return nil end
  local ok, kind, _, _, spellID = pcall(GetCursorInfo) -- "spell", index, book, spellID
  if not ok or kind ~= "spell" then return nil end
  return number(spellID)
end

-- Puts what the cursor holds back where it came from.
function Compat.ClearCursor()
  if type(ClearCursor) == "function" then pcall(ClearCursor) end
end

function Compat.IsShiftKeyDown()
  local down = try(IsShiftKeyDown)
  return down == true or down == 1
end

function Compat.IsAddOnLoaded(name)
  if C_AddOns and C_AddOns.IsAddOnLoaded then
    return try(C_AddOns.IsAddOnLoaded, name) == true
  end
  return try(IsAddOnLoaded, name) == true
end

function Compat.GetAddOnMetadata(name, field)
  if C_AddOns and C_AddOns.GetAddOnMetadata then
    return try(C_AddOns.GetAddOnMetadata, name, field)
  end
  return try(GetAddOnMetadata, name, field)
end

-- Reads a CVar (nil when the client lacks it). Writes go through Services/CVarGuard only (ADR-041).
function Compat.GetCVar(name)
  if C_CVar and C_CVar.GetCVar then return try(C_CVar.GetCVar, name) end
  return try(GetCVar, name)
end

---------------------------------------------------------------------------
-- Combat Text (P19, docs/23-FEATURE-COMBATTEXT.md, ADR-039, V79–V81): the game's damage numbers.
-- Their size and motion CVars are written by Services/CVarGuard (ADR-041); their fonts here.
---------------------------------------------------------------------------

-- The first CVar of a list the client knows (names gained a _v2 in a 12.0 hotfix), or nil (V80).
function Compat.FindCVar(names)
  for _, name in ipairs(names) do
    if Compat.GetCVar(name) ~= nil then return name end
  end
  return nil
end

-- The font file the client draws the numbers over its targets with (DAMAGE_TEXT_FONT). The client
-- reads it as the world loads, so a new file shows at the next login, not after /reload (V79).
function Compat.GetDamageTextFont()
  local file = _G.DAMAGE_TEXT_FONT
  if type(file) == "string" and file ~= "" then return file end
  return nil
end

function Compat.SetDamageTextFont(file)
  if type(file) ~= "string" or file == "" then return false end
  _G.DAMAGE_TEXT_FONT = file
  return true
end

-- The font object of the scrolling text about the player (Blizzard_CombatText), or nil (V81).
function Compat.GetCombatTextFont()
  local font = _G.CombatTextFont
  if font and type(font.SetFont) == "function" and type(font.GetFont) == "function" then return font end
  return nil
end

function Compat.InCombat()
  return try(InCombatLockdown) == true
end

-- Whether a frame can take the controller's buttons (Frame:EnableGamePadButton, V93).
function Compat.CanGamePadButtons(frame)
  return type(frame) == "table" and type(frame.EnableGamePadButton) == "function"
end

function Compat.EnableGamePadButtons(frame, on)
  if not Compat.CanGamePadButtons(frame) then return false end
  return (pcall(frame.EnableGamePadButton, frame, on == true))
end

---------------------------------------------------------------------------
-- Social answers (Conveniences, P22-4, V91): a duel, a group invite, a resurrection, bind-on-pickup
-- loot. Each answers the request as its popup's own button does, then hides that popup. true when the
-- call went through.
---------------------------------------------------------------------------

local function hidePopup(...)
  if type(StaticPopup_Hide) ~= "function" then return end
  for i = 1, select("#", ...) do pcall(StaticPopup_Hide, (select(i, ...))) end
end

local function answer(fn, popups, ...)
  if type(fn) ~= "function" or not pcall(fn, ...) then return false end
  hidePopup(unpack(popups))
  return true
end

function Compat.DeclineDuel()
  return answer(CancelDuel, { "DUEL_REQUESTED" })
end

function Compat.AcceptGroupInvite()
  return answer(AcceptGroup, { "PARTY_INVITE" })
end

function Compat.AcceptResurrection()
  return answer(AcceptResurrect, { "RESURRECT", "RESURRECT_NO_SICKNESS", "RESURRECT_NO_TIMER" })
end

function Compat.ConfirmBindLoot(slot)
  return answer(ConfirmLootSlot, { "LOOT_BIND" }, slot)
end

-- Who the owner of a GUID is to the player: { friend, guild, bnet }, all false for a secret or missing GUID.
function Compat.Relation(guid)
  local out = { friend = false, guild = false, bnet = false }
  if type(guid) ~= "string" or Compat.IsSecret(guid) then return out end
  out.friend = C_FriendList ~= nil and try(C_FriendList.IsFriend, guid) == true
  out.guild = try(IsGuildMember, guid) == true
  out.bnet = C_BattleNet ~= nil and type(try(C_BattleNet.GetAccountInfoByGUID, guid)) == "table"
  return out
end

function Compat.IsInGroup()
  return try(IsInGroup) == true or (number(try(GetNumGroupMembers)) or 0) > 0
end

-- Whether a unit (a group member's name works too) is in combat; nil when the client cannot tell.
function Compat.UnitInCombat(unit)
  if type(unit) ~= "string" or Compat.IsSecret(unit) then return nil end
  local v = try(UnitAffectingCombat, unit)
  if v == nil then return nil end
  return v == true or v == 1
end

---------------------------------------------------------------------------
-- Item types (the gear advisor, V26, V70)
---------------------------------------------------------------------------

-- equipLoc, classID, subClassID of an item without the item cache (V26, V70); nil when unknown.
function Compat.GetItemType(itemID)
  local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if type(fn) ~= "function" then return nil end
  local ok, _, _, _, equipLoc, _, classID, subClassID = pcall(fn, itemID)
  if not ok or type(classID) ~= "number" then return nil end
  return equipLoc or "", classID, subClassID
end

---------------------------------------------------------------------------
-- Travel (step-by-step routes, docs/22-FEATURE-ROUTES.md, V74, V75, V90, V122)
---------------------------------------------------------------------------

-- Whether the player is on a flight (V75); false without the API.
function Compat.IsOnTaxi()
  return try(UnitOnTaxi, "player") == true
end

-- How fast the player travels in yards a second (V90): the speed now while moving, else the run speed (a mount's
-- when mounted). nil on a flight (taxi paths do not go straight), without GetUnitSpeed or with a secret value.
function Compat.GetPlayerSpeed()
  if type(GetUnitSpeed) ~= "function" or Compat.IsOnTaxi() then return nil end
  local ok, now, run = pcall(GetUnitSpeed, "player")
  if not ok then return nil end
  now, run = number(now), number(run)
  if now and now > 0 then return now end
  if run and run > 0 then return run end
  return nil
end

-- TaxiNodes IDs the open flight map shows as known (V74): where the player stands and where they can fly; nil
-- when the client has no C_TaxiMap or no flight map to read.
function Compat.GetKnownTaxiNodes()
  if not (C_TaxiMap and C_TaxiMap.GetAllTaxiNodes) then return nil end
  local mapID = try(GetTaxiMapID)
  if not mapID and C_Map then mapID = Compat.GetContinentMapID(try(C_Map.GetBestMapForUnit, "player")) end
  if not mapID then return nil end
  local nodes = try(C_TaxiMap.GetAllTaxiNodes, mapID)
  if type(nodes) ~= "table" then return nil end
  local unreachable = Enum and Enum.FlightPathState and Enum.FlightPathState.Unreachable or 2
  local out = {}
  for _, node in ipairs(nodes) do
    local id = type(node) == "table" and number(node.nodeID)
    if id and node.state ~= unreachable then out[#out + 1] = id end
  end
  return out
end

-- The open flight map's nodes: the current one's ID and slot -> node ID (P25-4's flight times, V122).
function Compat.TaxiNodeSlots()
  if not (C_TaxiMap and C_TaxiMap.GetAllTaxiNodes) then return nil end
  local mapID = try(GetTaxiMapID)
  if not mapID and C_Map then mapID = Compat.GetContinentMapID(try(C_Map.GetBestMapForUnit, "player")) end
  local nodes = mapID and try(C_TaxiMap.GetAllTaxiNodes, mapID)
  if type(nodes) ~= "table" then return nil end
  local current = Enum and Enum.FlightPathState and Enum.FlightPathState.Current or 0
  local here, slots = nil, {}
  for _, node in ipairs(nodes) do
    local id = type(node) == "table" and number(node.nodeID)
    if id then
      if node.state == current then here = id end
      local slot = number(node.slotIndex)
      if slot then slots[slot] = id end
    end
  end
  return here, slots
end

-- The open flight map (the flight times panel, docs/22 §Uçuş süreleri, V133): the TaxiNodes ID of the flight
-- point the player stands at and every node { id, slot, name, state = "current" | "reachable" | "unreachable" };
-- nil when the client has no C_TaxiMap or no flight map to read.
function Compat.GetTaxiMap()
  if not (C_TaxiMap and C_TaxiMap.GetAllTaxiNodes) then return nil end
  local mapID = try(GetTaxiMapID)
  if not mapID and C_Map then mapID = Compat.GetContinentMapID(try(C_Map.GetBestMapForUnit, "player")) end
  local nodes = mapID and try(C_TaxiMap.GetAllTaxiNodes, mapID)
  if type(nodes) ~= "table" then return nil end
  local FPS = Enum and Enum.FlightPathState
  local current, unreachable = FPS and FPS.Current or 0, FPS and FPS.Unreachable or 2
  local here, out = nil, {}
  for _, node in ipairs(nodes) do
    local id = type(node) == "table" and number(node.nodeID)
    local slot = id and number(node.slotIndex)
    if slot and not node.isMapLayerTransition then
      local state = node.state == current and "current" or (node.state == unreachable and "unreachable" or "reachable")
      if state == "current" then here = id end
      local name = node.name
      out[#out + 1] = { id = id, slot = slot, state = state,
        name = type(name) == "string" and not Compat.IsSecret(name) and name or nil }
    end
  end
  return here, out
end

-- The hops of the route the game flies to a flight map slot: { { fromSlot, toSlot } } in order (GetNumRoutes,
-- TaxiGetNodeSlot, as Blizzard's flight map draws it); {} when the client does not say.
function Compat.GetTaxiHops(slot)
  local hops = {}
  local n = number(try(GetNumRoutes, slot))
  if not n or type(TaxiGetNodeSlot) ~= "function" then return hops end
  for i = 1, n do
    local from = number(try(TaxiGetNodeSlot, slot, i, true))
    local to = number(try(TaxiGetNodeSlot, slot, i, false))
    if not (from and to) then return {} end
    hops[#hops + 1] = { from, to }
  end
  return hops
end

-- What a flight to a slot costs in copper (TaxiNodeCost), or nil.
function Compat.GetTaxiCost(slot)
  return number(try(TaxiNodeCost, slot))
end

---------------------------------------------------------------------------
-- Professions (P20, docs/24-FEATURE-PROFESSIONS.md, ADR-041, V82–V86): spells, key bindings,
-- CVar writes for Services/CVarGuard, loot sources.
---------------------------------------------------------------------------

-- The first spell of `ids` the player knows: spellID, name in the client's language; nil when none.
function Compat.FirstKnownSpell(ids)
  for _, id in ipairs(ids) do
    if Compat.IsSpellKnown(id) then
      local name = Compat.GetSpellName(id)
      if type(name) == "string" and name ~= "" then return id, name end
    end
  end
  return nil
end

-- A spell in the player's spellbook whose name is in the set `names`: spellID, name; nil when none.
-- Profession spells may show in the spellbook while IsSpellKnown says no (V82).
function Compat.FindSpellBookSpell(names)
  local book = C_SpellBook
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
  if not (book and book.GetNumSpellBookSkillLines and book.GetSpellBookSkillLineInfo and book.GetSpellBookItemInfo and bank) then
    return nil
  end
  for line = 1, number(try(book.GetNumSpellBookSkillLines)) or 0 do
    local info = try(book.GetSpellBookSkillLineInfo, line)
    local offset, count = type(info) == "table" and number(info.itemIndexOffset), type(info) == "table" and number(info.numSpellBookItems)
    for slot = (offset or 0) + 1, (offset or 0) + (count or 0) do
      local item = try(book.GetSpellBookItemInfo, slot, bank)
      local id = type(item) == "table" and number(item.spellID)
      local name = id and Compat.GetSpellName(id)
      if name and names[name] then return id, name end
    end
  end
  return nil
end

-- The player's channel now: spell name, spellID (UnitChannelInfo's 1st and 8th values), or nil.
function Compat.GetChannelSpell()
  if type(UnitChannelInfo) ~= "function" then return nil end
  local ok, name, _, _, _, _, _, _, spellID = pcall(UnitChannelInfo, "player")
  if not ok or name == nil or Compat.IsSecret(name) then return nil end
  return name, number(spellID)
end

-- Keys bound to a binding action ("NESTIE_FISHING"), in the client's order; empty when none.
function Compat.GetBindingKeys(action)
  local keys = {}
  if type(GetBindingKey) ~= "function" then return keys end
  local found = { pcall(GetBindingKey, action) }
  if not found[1] then return keys end
  for i = 2, #found do
    if type(found[i]) == "string" and found[i] ~= "" then keys[#keys + 1] = found[i] end
  end
  return keys
end

-- The binding action of a key ("JUMP"), or nil. checkOverride: the override in effect counts.
function Compat.GetBindingAction(key, checkOverride)
  local action = try(GetBindingAction, key, checkOverride == true)
  if type(action) == "string" and action ~= "" then return action end
  return nil
end

-- A key as the Key Bindings screen shows it ("Shift-F"), or the key itself.
function Compat.GetBindingText(key)
  local text = try(GetBindingText, key, "KEY_")
  if type(text) == "string" and text ~= "" then return text end
  return key
end

-- Override bindings (ADR-041). Out of combat only: each returns false in combat or without the API.
function Compat.SetOverrideSpell(owner, key, spellName, priority)
  if Compat.InCombat() then return false end
  if type(SetOverrideBindingSpell) == "function" then
    return (pcall(SetOverrideBindingSpell, owner, priority == true, key, spellName))
  end
  return Compat.SetOverrideAction(owner, key, "SPELL " .. spellName, priority)
end

function Compat.SetOverrideAction(owner, key, action, priority)
  if Compat.InCombat() or type(SetOverrideBinding) ~= "function" then return false end
  return (pcall(SetOverrideBinding, owner, priority == true, key, action))
end

function Compat.ClearOverrideBindings(owner)
  if Compat.InCombat() or type(ClearOverrideBindings) ~= "function" then return false end
  return (pcall(ClearOverrideBindings, owner))
end

-- The key clicks a button by its global name (V134).
function Compat.SetOverrideClick(owner, key, buttonName, priority)
  if Compat.InCombat() then return false end
  if type(SetOverrideBindingClick) == "function" then
    return (pcall(SetOverrideBindingClick, owner, priority == true, key, buttonName, "LeftButton"))
  end
  return Compat.SetOverrideAction(owner, key, "CLICK " .. buttonName .. ":LeftButton", priority)
end

-- The one secure button Nestie makes (ADR-067: ADR-010's single exception): the client's own action
-- button, which uses an item and puts it on an equipment slot when the item asks for a target. No
-- snippet, no secure handler: only attributes, set out of combat. A click arrives as down and up through
-- a key binding; the template acts on the edge the player's ActionButtonUseKeyDown picks (V134). nil in
-- combat or when the client cannot make it.
function Compat.CreateItemButton(name, targetSlot)
  if Compat.InCombat() then return nil end
  local ok, button = pcall(CreateFrame, "Button", name, UIParent, "SecureActionButtonTemplate")
  if not ok or type(button) ~= "table" then return nil end
  pcall(button.RegisterForClicks, button, "AnyUp", "AnyDown")
  if not pcall(button.SetAttribute, button, "type", "item") then return nil end
  button:SetAttribute("target-slot", targetSlot)
  return button
end

-- Whether the client acts on a key's press (true) or its release (false); nil when unknown.
function Compat.UsesKeyDown()
  local value = Compat.GetCVar("ActionButtonUseKeyDown")
  if value == nil or Compat.IsSecret(value) then return nil end
  return value == "1" or value == true or value == 1
end

-- Writes a CVar; true when the client took the call. Only Services/CVarGuard calls this (ADR-041).
function Compat.SetCVar(name, value)
  if C_CVar and C_CVar.SetCVar then return (pcall(C_CVar.SetCVar, name, value)) end
  if type(SetCVar) == "function" then return (pcall(SetCVar, name, value)) end
  return false
end

-- The GUID of the soft interact target (the bobber while fishing, the corpse in reach), or nil (V83).
function Compat.GetSoftInteractGUID()
  return Compat.UnitGUID("softinteract")
end

---------------------------------------------------------------------------
-- Corpses (the skinnable corpse mark, docs/24-FEATURE-PROFESSIONS.md §Deri yüzülebilir ceset, V130–V132).
-- Read only: what the client says about a unit; nothing here targets, loots or skins.
---------------------------------------------------------------------------

-- A unit's GUID, or nil (no unit, secret).
function Compat.UnitGUID(unit)
  local guid = try(UnitGUID, unit)
  if type(guid) ~= "string" or Compat.IsSecret(guid) then return nil end
  return guid
end

-- Whether a unit is a player character: true / false, nil when the client does not say (secret).
function Compat.UnitIsPlayer(unit)
  local isPlayer = try(UnitIsPlayer, unit)
  if isPlayer == nil or Compat.IsSecret(isPlayer) then return nil end
  return flag(isPlayer)
end

-- A unit's level, or nil (secret). -1 is the client's "??" (a boss).
function Compat.UnitLevel(unit)
  return number(try(UnitLevel, unit))
end

-- The tooltip lines of a corpse a gathering profession can take, as the client writes them (any client
-- language): kind -> global string.
Compat.SKINNABLE_LINES = {
  leather = "UNIT_SKINNABLE_LEATHER", -- "Skinnable"
  herb = "UNIT_SKINNABLE_HERB", -- "Requires Herbalism"
  rock = "UNIT_SKINNABLE_ROCK", -- "Requires Mining"
  bolts = "UNIT_SKINNABLE_BOLTS", -- "Requires Engineering"
}

-- What a unit's tooltip says can be gathered from its corpse: "leather" (Skinnable), "herb", "rock",
-- "bolts", or nil (no such line, no tooltip data, secret; V131).
function Compat.UnitSkinnable(unit)
  if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return nil end
  local data = try(C_TooltipInfo.GetUnit, unit)
  if type(data) ~= "table" or Compat.IsSecret(data) then return nil end
  local kinds = {}
  for kind, global in pairs(Compat.SKINNABLE_LINES) do
    local text = _G[global]
    if type(text) == "string" and text ~= "" then kinds[text] = kind end
  end
  local ok, found = pcall(function()
    for _, line in ipairs(data.lines or {}) do
      local text = line.leftText
      if type(text) == "string" and not Compat.IsSecret(text) and kinds[text] then return kinds[text] end
    end
  end)
  return ok and found or nil
end

local cursorProbe -- a hidden texture of Nestie's own the client paints the cursor on

-- The cursor the game shows over a unit (a file ID, a file path or an atlas name), or nil when it shows none
-- (V132). SetUnitCursorTexture paints it on Nestie's hidden texture; the player's cursor is not touched.
function Compat.UnitCursorTexture(unit)
  if type(SetUnitCursorTexture) ~= "function" then return nil end
  if not cursorProbe then
    cursorProbe = UIParent:CreateTexture(nil, "BACKGROUND")
    cursorProbe:Hide()
  end
  local ok, has = pcall(SetUnitCursorTexture, cursorProbe, unit, nil, true)
  if not ok or Compat.IsSecret(has) or not has then return nil end
  local file = try(cursorProbe.GetTexture, cursorProbe)
  if (type(file) == "number" or type(file) == "string") and not Compat.IsSecret(file) then return file end
  local atlas = try(cursorProbe.GetAtlas, cursorProbe)
  if type(atlas) == "string" and not Compat.IsSecret(atlas) then return atlas end
  return nil
end

-- The item in an equipment slot (the fishing pole in the main hand, V87), or nil.
function Compat.GetEquippedItemID(slot)
  return number(try(GetInventoryItemID, "player", slot))
end

-- Whether the open loot window is a fishing catch (V85).
function Compat.IsFishingLoot()
  return try(IsFishingLoot) == true
end

-- The open loot window's item slots: { [index] = { itemID, count } }; money and currency slots
-- are left out (the money comes from GetMoney's change). Empty without a window or the API.
function Compat.GetLootItems()
  local items = {}
  local count = number(try(GetNumLootItems))
  if not count or type(GetLootSlotLink) ~= "function" then return items end
  for i = 1, count do
    local kind = number(try(GetLootSlotType, i))
    if kind == nil or kind == 1 then
      local link = try(GetLootSlotLink, i)
      local itemID = type(link) == "string" and not Compat.IsSecret(link) and tonumber(link:match("item:(%d+)"))
      if itemID then
        local ok, _, _, quantity = pcall(GetLootSlotInfo, i)
        items[i] = { itemID = itemID, count = ok and number(quantity) or 1 }
      end
    end
  end
  return items
end

-- Seconds since the epoch (the wall clock: sessions survive /reload and logging out).
function Compat.Epoch()
  return number(try(time)) or 0
end

---------------------------------------------------------------------------
-- The open profession window (P21-4 skill-up guide, V89): the old trade skill API (Classic) or
-- C_TradeSkillUI (Mainline), whichever the client has. Read only; nothing is crafted.
---------------------------------------------------------------------------

local DIFFICULTY = { [0] = "optimal", [1] = "medium", [2] = "easy", [3] = "trivial" } -- Enum.TradeskillRelativeDifficulty
local DIFFICULTY_NAMES = { optimal = "optimal", medium = "medium", easy = "easy", trivial = "trivial", difficult = "optimal" }

local function itemIdOf(link)
  return type(link) == "string" and not Compat.IsSecret(link) and tonumber(link:match("item:(%d+)")) or nil
end

-- The client's (English) profession names -> skill line, for the old API that names the open profession only.
local TRADE_SKILL_LINES = {
  Alchemy = 171, Blacksmithing = 164, Enchanting = 333, Engineering = 202, Herbalism = 182, Leatherworking = 165,
  Mining = 186, Skinning = 393, Tailoring = 197, Cooking = 185, ["First Aid"] = 129, Fishing = 356,
}

-- Whether the client can show a recipe in its profession window (V137).
function Compat.CanOpenRecipe()
  return type(C_TradeSkillUI) == "table" and type(C_TradeSkillUI.OpenRecipe) == "function"
end

-- Shows a recipe in the profession window (V137): the client's own request. The window (Blizzard_Professions,
-- OPEN_RECIPE_RESPONSE) picks the recipe in its list and scrolls to it; nothing of the window is touched here.
-- false without the API or a recipe.
function Compat.OpenRecipe(recipeID)
  if not Compat.CanOpenRecipe() or type(recipeID) ~= "number" then return false end
  return (pcall(C_TradeSkillUI.OpenRecipe, recipeID))
end

-- The recipes of the open profession window and its skill: recipes, rank, max, skill line; nil without a window.
--   recipes = { { name, spell (the recipe's spell, when the client says), difficulty = "optimal" | "medium" |
--                 "easy" | "trivial", item (made), made (count), icon, reagents = { { itemID, count } } } }
function Compat.GetTradeSkillRecipes()
  local ui = C_TradeSkillUI
  if ui and ui.GetAllRecipeIDs and ui.GetRecipeInfo and (not ui.IsTradeSkillReady or try(ui.IsTradeSkillReady)) then
    local ids = try(ui.GetAllRecipeIDs)
    if type(ids) == "table" and #ids > 0 then
      local recipes = {}
      for _, id in ipairs(ids) do
        local info = try(ui.GetRecipeInfo, id)
        if type(info) == "table" and info.learned ~= false then
          local r = { name = info.name, icon = info.icon, reagents = {}, spell = number(info.recipeID) or number(id),
            difficulty = DIFFICULTY[number(info.relativeDifficulty)] or DIFFICULTY_NAMES[info.difficulty] or "trivial" }
          local schematic = ui.GetRecipeSchematic and try(ui.GetRecipeSchematic, id, false)
          if type(schematic) == "table" then
            r.item, r.made = number(schematic.outputItemID), number(schematic.quantityMin) or 1
            for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
              local reagent = slot.reagents and slot.reagents[1]
              local itemID = reagent and number(reagent.itemID)
              if itemID and (slot.reagentType == nil or slot.reagentType == 1) then
                r.reagents[#r.reagents + 1] = { itemID = itemID, count = number(slot.quantityRequired) or 1 }
              end
            end
          end
          recipes[#recipes + 1] = r
        end
      end
      local prof = ui.GetBaseProfessionInfo and try(ui.GetBaseProfessionInfo)
      local rank, max, line
      if type(prof) == "table" then
        rank, max = number(prof.skillLevel), number(prof.maxSkillLevel)
        line = number(prof.professionID) or TRADE_SKILL_LINES[prof.professionName]
      end
      return recipes, rank, max, line
    end
  end
  local count = number(try(GetNumTradeSkills))
  if not count or count == 0 or type(GetTradeSkillInfo) ~= "function" then return nil end
  local recipes = {}
  for i = 1, count do
    local ok, name, kind = pcall(GetTradeSkillInfo, i)
    if ok and name and kind ~= "header" and kind ~= "subheader" and DIFFICULTY_NAMES[kind] then
      local r = { name = name, difficulty = DIFFICULTY_NAMES[kind], icon = try(GetTradeSkillIcon, i), reagents = {} }
      r.item = itemIdOf(try(GetTradeSkillItemLink, i))
      r.made = number(try(GetTradeSkillNumMade, i)) or 1
      for n = 1, number(try(GetTradeSkillNumReagents, i)) or 0 do
        local okR, _, _, needed = pcall(GetTradeSkillReagentInfo, i, n)
        local itemID = itemIdOf(try(GetTradeSkillReagentItemLink, i, n))
        if okR and itemID then r.reagents[#r.reagents + 1] = { itemID = itemID, count = number(needed) or 1 } end
      end
      recipes[#recipes + 1] = r
    end
  end
  local okLine, lineName, rank, max = pcall(GetTradeSkillLine)
  return recipes, okLine and number(rank) or nil, okLine and number(max) or nil,
    okLine and type(lineName) == "string" and TRADE_SKILL_LINES[lineName] or nil
end
