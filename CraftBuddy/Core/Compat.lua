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
  MinimapTracking = "C_Minimap.GetNumTrackingTypes", -- V11 (Professions: the tracking reminder)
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
  NamePlates = "C_NamePlate.GetNamePlateForUnit", -- V50
  Durability = "GetInventoryItemDurability", -- V51 (Info Bar)
  NetStats = "GetNetStats", -- V51
  WeaponEnchants = "GetWeaponEnchantInfo", -- V52
  TaxiMap = "C_TaxiMap.GetAllTaxiNodes", -- V74 (routes: known flight points)
  OnTaxi = "UnitOnTaxi", -- V75
  OverrideSpell = "SetOverrideBindingSpell", -- V82 (Professions: one-key fishing)
  OverrideBinding = "SetOverrideBinding", -- V82
  OverrideClick = "SetOverrideBindingClick", -- V134 (Professions: the fishing key puts a lure on, ADR-067)
  CVarWrite = "C_CVar.SetCVar", -- V84 (Services/CVarGuard: Professions; ADR-041)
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

-- Whether the character has finished a quest (V159: a specialization's quest; Mainline's
-- C_QuestLog.IsQuestFlaggedCompleted, else the old global).
function Compat.IsQuestDone(questID)
  if C_QuestLog and try(C_QuestLog.IsQuestFlaggedCompleted, questID) then return true end
  if try(IsQuestFlaggedCompleted, questID) then return true end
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

-- An item's tooltip as other addons see it: a hidden GameTooltip of CraftBuddy's own (never the shared GameTooltip)
-- set to the item, its lines' texts (left and right) in order, and how many of its lines are the game's own (from
-- C_TooltipInfo; nil when the client cannot tell). The lines after those are what addons add (Pawn, ForeverGear).
-- nil while the client has no data for the item.
local SCAN = "CraftBuddyScanTooltip"
local scanTip
function Compat.ScanItemTooltip(itemID)
  if type(CreateFrame) ~= "function" then return nil end
  if not scanTip then
    local ok, tip = pcall(CreateFrame, "GameTooltip", SCAN, UIParent, "GameTooltipTemplate")
    if not ok or not tip then return nil end
    scanTip = tip
  end
  scanTip:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
  scanTip:ClearLines()
  if type(scanTip.SetItemByID) ~= "function" or not pcall(scanTip.SetItemByID, scanTip, itemID) then return nil end
  local n = scanTip:NumLines() or 0
  if n == 0 then return nil end
  local texts = {}
  for i = 1, n do
    local left, right = _G[SCAN .. "TextLeft" .. i], _G[SCAN .. "TextRight" .. i]
    local l, r = left and left:GetText(), right and right:IsShown() and right:GetText()
    texts[i] = { left = type(l) == "string" and not Compat.IsSecret(l) and l or nil,
      right = type(r) == "string" and not Compat.IsSecret(r) and r or nil }
  end
  local game
  if C_TooltipInfo and C_TooltipInfo.GetItemByID then
    local data = try(C_TooltipInfo.GetItemByID, itemID)
    if type(data) == "table" and type(data.lines) == "table" then game = #data.lines end
  end
  scanTip:Hide()
  return texts, game
end

-- The left texts of an item's tooltip lines as the client gives them (C_TooltipInfo), nil while it has no data.
function Compat.GetItemTooltipTexts(itemID)
  if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
  local data = try(C_TooltipInfo.GetItemByID, itemID)
  if type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
  local out = {}
  for i, line in ipairs(data.lines) do
    local text = line.leftText
    out[i] = type(text) == "string" and not Compat.IsSecret(text) and text or ""
  end
  return out
end

-- Whether an item opens with a right click (a trunk, a crate, a clam), by the client's own tooltip line (ITEM_OPENABLE,
-- "<Right Click to Open>"): true, false, or nil while the client has no data for it yet.
function Compat.IsItemOpenable(itemID)
  local texts = Compat.GetItemTooltipTexts(itemID)
  if not texts then return nil end
  local openable = type(ITEM_OPENABLE) == "string" and ITEM_OPENABLE or "<Right Click to Open>"
  for _, text in ipairs(texts) do
    if text == openable then return true end
  end
  return false
end

-- How much an item adds to a profession, by its tooltip: the number in the first line that names the profession
-- ("Equip: Increased Mining +4."), or nil. The client is English: word is the profession's English name. For Forever's
-- own gear, whose effects the client tables do not tie to the item (the Items tab).
function Compat.GetItemSkillBonus(itemID, word)
  if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) or type(word) ~= "string" then return nil end
  local data = try(C_TooltipInfo.GetItemByID, itemID)
  if type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
  local lword = word:lower()
  for i, line in ipairs(data.lines) do
    local text = line.leftText
    if i > 1 and type(text) == "string" and not Compat.IsSecret(text) and text:lower():find(lword, 1, true) then
      local n = text:match("%+%s*(%d+)") or text:match("by (%d+)") or text:match("(%d+)")
      if n then return tonumber(n) end
    end
  end
  return nil
end

-- The skill an item asks for ("Requires Tailoring (250)" in its tooltip: the client's ITEM_MIN_SKILL), or nil. A recipe
-- seen at a vendor that CraftBuddy's data does not have (the Missing recipes tab).
function Compat.GetItemRequiredSkill(itemID)
  if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
  local data = try(C_TooltipInfo.GetItemByID, itemID)
  if type(data) ~= "table" or type(data.lines) ~= "table" then return nil end
  local fmt = type(ITEM_MIN_SKILL) == "string" and ITEM_MIN_SKILL or "Requires %s (%d)"
  local pattern = fmt:gsub("%%s", "\1"):gsub("%%d", "\2"):gsub("[%(%)%.%-%+%[%]%^%$%?%*%%]", "%%%0")
  pattern = "^" .. pattern:gsub("\1", "(.+)"):gsub("\2", "(%%d+)") .. "$"
  for _, line in ipairs(data.lines) do
    local text = line.leftText
    if type(text) == "string" and not Compat.IsSecret(text) then
      local _, n = text:match(pattern)
      if n then return tonumber(n) end
    end
  end
  return nil
end

-- The client's console variables whose name holds one of the words (lower case), sorted; {} without the API
-- (C_Console.GetAllCommands). /craftbuddy debug nameplates.
function Compat.FindCVars(words)
  local out = {}
  local list = C_Console and C_Console.GetAllCommands and try(C_Console.GetAllCommands)
  if type(list) ~= "table" then return out end
  local cvarType = Enum and Enum.ConsoleCommandType and Enum.ConsoleCommandType.Cvar or 0
  for _, c in ipairs(list) do
    local name = type(c) == "table" and c.command
    if type(name) == "string" and (c.commandType == nil or c.commandType == cvarType) then
      local lower = name:lower()
      for _, w in ipairs(words) do
        if lower:find(w, 1, true) then
          out[#out + 1] = name
          break
        end
      end
    end
  end
  table.sort(out)
  return out
end

-- The mouse pointer in UIParent's units (bottom left 0, 0), or nil (the mouse circle, Conveniences/Cursor.lua).
function Compat.GetCursorPosition()
  if type(GetCursorPosition) ~= "function" then return nil end
  local ok, x, y = pcall(GetCursorPosition)
  if not ok or type(x) ~= "number" or type(y) ~= "number" then return nil end
  local scale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
  if not scale or scale <= 0 then scale = 1 end
  return x / scale, y / scale
end

-- Whether the player turns the camera with the mouse now (the pointer is hidden then).
function Compat.IsMouselooking()
  return try(IsMouselooking) == true
end

-- A class's color (r, g, b 0-1) by its file name ("WARRIOR"), or nil.
function Compat.GetClassColor(classFile)
  if type(classFile) ~= "string" then return nil end
  local c = C_ClassColor and C_ClassColor.GetClassColor and try(C_ClassColor.GetClassColor, classFile)
  if type(c) ~= "table" then c = type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[classFile] or nil end
  if type(c) == "table" and type(c.r) == "number" then return c.r, c.g, c.b end
  return nil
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

-- Blizzard user waypoint (V30). CraftBuddy never super-tracks it: C_SuperTrack.SetSuperTrackedUserWaypoint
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

-- Money with coin icons: "1[g] 32[s]". The client's own text when it has a helper, else CraftBuddy's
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
-- Units and the open merchant (Conveniences). Read only: nothing here buys, sells, repairs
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

-- The open merchant's items (V92): { { index, itemID, name, price (copper), stack, available } }, in window order.
-- available: how many the merchant has, -1 for no limit (V139), nil when unknown. Items sold for something other
-- than gold alone, and unknown ones, are left out.
function Compat.GetMerchantItems()
  local items = {}
  local count = number(try(GetMerchantNumItems))
  if not count then return items end
  for i = 1, count do
    local id = number(try(GetMerchantItemID, i))
    local name, price, stack, available, extended
    local info = C_MerchantFrame and C_MerchantFrame.GetItemInfo and try(C_MerchantFrame.GetItemInfo, i)
    if type(info) == "table" then
      name, price, stack, available, extended = info.name, info.price, info.stackCount, info.numAvailable,
        info.hasExtendedCost
    elseif type(GetMerchantItemInfo) == "function" then
      local ok, n, _, p, q, a, _, _, ext = pcall(GetMerchantItemInfo, i)
      if ok then name, price, stack, available, extended = n, p, q, a, ext end
    end
    if id and type(name) == "string" and not Compat.IsSecret(name) and number(price) and not extended then
      items[#items + 1] = { index = i, itemID = id, name = name, price = price, stack = number(stack) or 1,
        available = number(available) }
    end
  end
  return items
end

-- A unit's name ("npc": the merchant or trainer the window is open for), or nil (none, secret).
function Compat.GetUnitName(unit)
  local name = try(UnitName, unit)
  if type(name) ~= "string" or name == "" or Compat.IsSecret(name) then return nil end
  return name
end

-- The recipes the open merchant sells (the Missing Recipes page remembers them, Professions/RecipeVendors.lua):
-- { { itemID, name, price (copper, 0 when none), costs = { { name, amount } } } }. costs is what else it asks, as
-- the window shows it: a currency (Forever's Merchant's Favor) or an item (GetMerchantItemCostItem). Read only.
Compat.ITEM_CLASS_RECIPE = 9
function Compat.GetMerchantRecipeOffers()
  local out = {}
  local count = number(try(GetMerchantNumItems))
  if not count then return out end
  for i = 1, count do
    local id = number(try(GetMerchantItemID, i))
    local class, subclass
    if id then class, subclass = Compat.GetItemClass(id) end
    if id and class == Compat.ITEM_CLASS_RECIPE then
      local name, price, extended
      local info = C_MerchantFrame and C_MerchantFrame.GetItemInfo and try(C_MerchantFrame.GetItemInfo, i)
      if type(info) == "table" then
        name, price, extended = info.name, info.price, info.hasExtendedCost
      elseif type(GetMerchantItemInfo) == "function" then
        local ok, n, _, p, _, _, _, _, ext = pcall(GetMerchantItemInfo, i)
        if ok then name, price, extended = n, p, ext end
      end
      local costs = {}
      if extended then
        for k = 1, number(try(GetMerchantItemCostInfo, i)) or 0 do
          local ok, _, amount, link, currency = pcall(GetMerchantItemCostItem, i, k)
          local what = ok and (type(currency) == "string" and currency ~= "" and currency
            or type(link) == "string" and link:match("%[(.-)%]")) or nil
          if what and not Compat.IsSecret(what) and number(amount) then costs[#costs + 1] = { name = what, amount = amount } end
        end
      end
      if type(name) == "string" and not Compat.IsSecret(name) then
        out[#out + 1] = { itemID = id, name = name, price = number(price) or 0, costs = costs, subclass = subclass }
      end
    end
  end
  return out
end

-- The merchant window's item button for a merchant item (GetMerchantItems' index) and its slot on the page shown
-- (1..MERCHANT_ITEMS_PER_PAGE), or nil: not on this page, the buyback tab, no window. Only found, never changed
-- (the best food's glow, Conveniences/Food.lua).
function Compat.GetMerchantItemButton(index)
  local frame = MerchantFrame
  if type(frame) ~= "table" or type(frame.IsShown) ~= "function" or not frame:IsShown() then return nil end
  if number(frame.selectedTab) and frame.selectedTab ~= 1 then return nil end
  local perPage = number(MERCHANT_ITEMS_PER_PAGE) or 10
  local slot = index - ((number(frame.page) or 1) - 1) * perPage
  if slot < 1 or slot > perPage then return nil end
  local button = _G["MerchantItem" .. slot .. "ItemButton"]
  if type(button) == "table" and type(button.IsVisible) == "function" and button:IsVisible() then return button, slot end
  return nil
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
-- Asks the interaction manager; CraftBuddy never reads MerchantFrame (ADR-020).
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

local function flag(value)
  return value == true or value == 1
end

---------------------------------------------------------------------------
-- Nameplates (the skinnable corpse mark, V50). Only CraftBuddy's own frames are put on a
-- nameplate; Blizzard's and other addons' nameplate frames are only read (an anchor).
---------------------------------------------------------------------------

Compat.MAX_NAMEPLATES = 40

-- The nameplate frame of a unit ("nameplate3"), or nil (none, or a forbidden one).
function Compat.GetNamePlate(unit)
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
  local plate = try(C_NamePlate.GetNamePlateForUnit, unit, false)
  return type(plate) == "table" and plate or nil
end

-- The nameplate of whatever has this GUID, found among the nameplates shown now (C_NamePlate.GetNamePlates and each
-- one's unit token), and its token; nil when none shows it. An object in front ("softinteract") may have its nameplate
-- only under its own "nameplateN" token (user report 2026-11-13: the ore's nameplate was not found by "softinteract").
function Compat.GetNamePlateByGUID(guid)
  if type(guid) ~= "string" or not (C_NamePlate and C_NamePlate.GetNamePlates) then return nil end
  local plates = try(C_NamePlate.GetNamePlates, false)
  if type(plates) ~= "table" then return nil end
  for _, plate in ipairs(plates) do
    local unit = type(plate) == "table" and (plate.namePlateUnitToken or (type(plate.UnitFrame) == "table" and plate.UnitFrame.unit))
    if type(unit) == "string" and Compat.UnitGUID(unit) == guid then return plate, unit end
  end
  return nil
end

-- How many nameplates show now (/craftbuddy debug glows).
function Compat.CountNamePlates()
  if not (C_NamePlate and C_NamePlate.GetNamePlates) then return 0 end
  local plates = try(C_NamePlate.GetNamePlates, false)
  return type(plates) == "table" and #plates or 0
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
-- The tracking menu, weapon enchants (the lure on the pole) and the player's state. Read only.
---------------------------------------------------------------------------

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

-- Whether a unit's power is mana (the best food at vendors: drinks only for those who use mana).
function Compat.UnitUsesMana(unit)
  return number(try(UnitPowerType, unit)) == 0 -- Enum.PowerType.Mana
end

-- The player's state for what shows on the screen: { dead, taxi, vehicle, mounted, resting, combat }.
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
-- Items (the skill-up guide's Upgrades tab: which made items are worn gear). Read only.
---------------------------------------------------------------------------

-- An item's stats (link, or an item ID): { ITEM_MOD_AGILITY_SHORT = 5, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 12.3, … }, or nil
-- when the client cannot tell (not cached yet). Secret values are left out. V63: Pawn and the gear advisor read it.
function Compat.GetItemStats(link)
  if type(link) == "number" then link = "item:" .. link end
  local fn = (C_Item and C_Item.GetItemStats) or GetItemStats
  if type(fn) ~= "function" or type(link) ~= "string" then return nil end
  local ok, stats = pcall(fn, link)
  if not ok or type(stats) ~= "table" then return nil end
  local out = {}
  for key, value in pairs(stats) do
    if type(key) == "string" and type(value) == "number" and not Compat.IsSecret(value) then out[key] = value end
  end
  return out
end

-- What an item is: { equipLoc, classID, subclassID, minLevel } (minLevel 0 while not cached), or nil.
-- Whether an item can be worn (GetItemInfoInstant's equip slot, no item cache needed): true / false, nil when the
-- client cannot tell.
function Compat.IsEquippable(link)
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if type(instant) ~= "function" or link == nil then return nil end
  local ok, id, _, _, equipLoc = pcall(instant, link)
  if not ok or id == nil then return nil end
  return type(equipLoc) == "string" and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE"
    and equipLoc ~= "INVTYPE_NON_EQUIP"
end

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

---------------------------------------------------------------------------
-- The client's own interface frames (the profession window, the flight map). Only found and read here.
---------------------------------------------------------------------------

-- The first of these global names that is a frame ("MicroMenu", "MicroMenuContainer"), or nil.
function Compat.GetUIFrame(names)
  for _, name in ipairs(names) do
    local frame = resolve(name)
    if type(frame) == "table" and type(frame.SetAlpha) == "function" then return frame, name end
  end
  return nil
end

-- Whether the client's Edit Mode is open now (its manager frame shown).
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
-- Combat and the controller.
---------------------------------------------------------------------------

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
  return answer(AcceptGroup, { "PARTY_INVITE", "PARTY_INVITE_XREALM" }) -- XREALM: a cross-realm invite on some clients
end

function Compat.AcceptResurrection()
  return answer(AcceptResurrect, { "RESURRECT", "RESURRECT_NO_SICKNESS", "RESURRECT_NO_TIMER" })
end

function Compat.ConfirmBindLoot(slot)
  return answer(ConfirmLootSlot, { "LOOT_BIND" }, slot)
end

---------------------------------------------------------------------------
-- Quests offered by an NPC (Conveniences/Quests.lua): the calls the game's own quest buttons make (Forever's
-- GossipFrameShared and QuestFrame). Each one is looked for first.
---------------------------------------------------------------------------

-- The title of the quest the quest frame shows, or nil.
function Compat.GetQuestTitle()
  local title = try(GetTitleText)
  if type(title) ~= "string" or title == "" or Compat.IsSecret(title) then return nil end
  return title
end

-- The gossip window's quests: { available = { { id, ignored } }, active = { { id, complete } }, selectAvailable(q),
-- selectActive(q) }.
function Compat.GetGossipQuests()
  local g = C_GossipInfo
  local out = { available = {}, active = {} }
  for _, q in ipairs(g and try(g.GetAvailableQuests) or {}) do
    if type(q) == "table" and q.questID then out.available[#out.available + 1] = { id = q.questID, ignored = q.isIgnored == true } end
  end
  for _, q in ipairs(g and try(g.GetActiveQuests) or {}) do
    if type(q) == "table" and q.questID then out.active[#out.active + 1] = { id = q.questID, complete = q.isComplete == true } end
  end
  function out.selectAvailable(q) return g and pcall(g.SelectAvailableQuest, q.id) == true end
  function out.selectActive(q) return g and pcall(g.SelectActiveQuest, q.id) == true end
  return out
end

-- The old quest greeting's quests (QUEST_GREETING), by their index there.
function Compat.GetGreetingQuests()
  local out = { available = {}, active = {} }
  for i = 1, number(try(GetNumAvailableQuests)) or 0 do out.available[#out.available + 1] = { id = i } end
  for i = 1, number(try(GetNumActiveQuests)) or 0 do
    local ok, _, complete = pcall(GetActiveTitle, i)
    out.active[#out.active + 1] = { id = i, complete = ok and complete == true }
  end
  function out.selectAvailable(q) return type(SelectAvailableQuest) == "function" and pcall(SelectAvailableQuest, q.id) == true end
  function out.selectActive(q) return type(SelectActiveQuest) == "function" and pcall(SelectActiveQuest, q.id) == true end
  return out
end

-- Accepts the quest the quest frame offers (an auto-accept quest is acknowledged). true when asked.
function Compat.AcceptOfferedQuest()
  if try(QuestGetAutoAccept) == true then
    return type(AcknowledgeAutoAcceptQuest) == "function" and pcall(AcknowledgeAutoAcceptQuest) == true
  end
  return type(AcceptQuest) == "function" and pcall(AcceptQuest) == true
end

-- Hands the quest's items in when it can be completed. true when asked.
function Compat.CompleteOfferedQuest()
  if try(IsQuestCompletable) ~= true then return false end
  return type(CompleteQuest) == "function" and pcall(CompleteQuest) == true
end

-- How many rewards the player chooses from (0: none to choose).
function Compat.GetQuestChoiceCount()
  return number(try(GetNumQuestChoices)) or 0
end

-- Takes the quest's reward (choice: the chosen one's index, nil when there is none to choose). true when asked.
function Compat.TakeQuestReward(choice)
  if type(GetQuestReward) ~= "function" then return false end
  return pcall(GetQuestReward, choice) == true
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

-- Whether a region is drawn on the screen now: shown, not see-through, its middle on the screen. A flight map
-- another addon replaces may stay shown but invisible or off the screen.
local function drawn(region)
  local ok, visible = pcall(region.IsVisible, region)
  if not ok or visible ~= true then return false end
  if type(region.GetEffectiveAlpha) == "function" then
    local okA, alpha = pcall(region.GetEffectiveAlpha, region)
    if okA and type(alpha) == "number" and alpha < 0.05 then return false end
  end
  if type(region.GetCenter) == "function" and type(UIParent) == "table" and type(UIParent.GetWidth) == "function" then
    local okC, x, y = pcall(region.GetCenter, region)
    local scale = type(region.GetEffectiveScale) == "function" and region:GetEffectiveScale() or 1
    local uiScale = type(UIParent.GetEffectiveScale) == "function" and UIParent:GetEffectiveScale() or 1
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if okC and type(x) == "number" and type(y) == "number" and (w or 0) > 0 and (h or 0) > 0 then
      x, y = x * scale / uiScale, y * scale / uiScale
      if x < 0 or y < 0 or x > w or y > h then return false end
    end
  end
  -- a map that clips its pins to a view (OpenMap Flightmap's viewport): the pin's middle inside every clipping parent
  local okC, cx, cy = pcall(region.GetCenter, region)
  local parent = type(region.GetParent) == "function" and region:GetParent() or nil
  local depth = 0
  while okC and type(cx) == "number" and type(parent) == "table" and depth < 12 do
    depth = depth + 1
    local clips = type(parent.DoesClipChildren) == "function" and parent:DoesClipChildren()
    if clips == true and type(parent.GetRect) == "function" then
      local ok, l, b, w, h = pcall(parent.GetRect, parent)
      if ok and type(l) == "number" and type(w) == "number" then
        local s1 = type(region.GetEffectiveScale) == "function" and region:GetEffectiveScale() or 1
        local s2 = type(parent.GetEffectiveScale) == "function" and parent:GetEffectiveScale() or 1
        local px, py = cx * s1 / s2, cy * s1 / s2
        if px < l or px > l + w or py < b or py > b + h then return false end
      end
    end
    parent = type(parent.GetParent) == "function" and parent:GetParent() or nil
  end
  return true
end

-- A flight map another addon draws (OpenMap Flightmap, user report 2026-11-19): the first frame on the screen that
-- carries the flight point, under a field such addons give their flight point pins, or in a table of the node's data:
--   pin.node / pin.nodeID / pin.taxiNodeID = the TaxiNodes ID (OpenMap's world map pins: pin.node = id)
--   pin.<table>.nodeID or .omID = the TaxiNodes ID (Blizzard's taxiNodeData; OpenMap Flightmap's pin.node.omID)
--   pin.<table>.slot or .slotIndex = the flight map slot, in a table that says it is a taxi slot (isTaxiSlot, or a
--     nodeID beside it); OpenMap Flightmap: pin.node = { slot, omID, name, state, isTaxiSlot = true }
-- Only read; nil when none (EnumerateFrames, a capped walk).
Compat.TAXI_PIN_KEYS = { "node", "nodeID", "taxiNodeID" }
Compat.TAXI_PIN_TABLES = { "taxiNodeData", "nodeData", "node", "data", "info" }
Compat.TAXI_SCAN_MAX = 60000
-- true: carries this flight point; false: carries another one; nil: carries none.
local function carriesNode(f, nodeID, slot)
  local other = nil
  for _, key in ipairs(Compat.TAXI_PIN_KEYS) do
    local v = f[key]
    if type(v) == "number" then
      if rawequal(v, nodeID) then return true end
      other = false
    end
  end
  for _, key in ipairs(Compat.TAXI_PIN_TABLES) do
    local t = f[key]
    if type(t) == "table" and type(t.GetObjectType) ~= "function" then
      local id = t.nodeID or t.omID
      if type(id) == "number" then
        if rawequal(id, nodeID) then return true end
        other = false
      end
      local s = t.slot or t.slotIndex
      if slot and type(s) == "number" and (t.isTaxiSlot == true or type(t.nodeID) == "number") then
        if rawequal(s, slot) then return true end
        other = false
      end
    end
  end
  return other
end

function Compat.FindTaxiPin(nodeID, slot)
  if type(EnumerateFrames) ~= "function" or type(nodeID) ~= "number" then return nil end
  local okFirst, f = pcall(EnumerateFrames)
  local n = 0
  while okFirst and f and n < Compat.TAXI_SCAN_MAX do
    n = n + 1
    local ok, yes = pcall(carriesNode, f, nodeID, slot)
    if ok and yes == true and drawn(f) then return f end
    okFirst, f = pcall(EnumerateFrames, f)
  end
  return nil
end

-- Whether a region the glow sits on still shows the flight point: drawn on the screen, and (a pin from a pool that
-- a map hands out again) not carrying another point now.
function Compat.TaxiRegionShows(region, nodeID, slot)
  if type(region) ~= "table" or not drawn(region) then return false end
  local ok, yes = pcall(carriesNode, region, nodeID, slot)
  return not (ok and yes == false)
end

-- Asks the client to fly to a flight map slot (TakeTaxiNode; the flight map must be open). Must run from a click.
function Compat.TakeTaxiNode(slot)
  if type(TakeTaxiNode) ~= "function" or not number(slot) then return false end
  return (pcall(TakeTaxiNode, slot))
end

-- The region the open flight map draws a flight point with (the route's flight highlighted on it): Forever's
-- FlightMapFrame pin of that TaxiNodes ID (its own EnumeratePinsByTemplate, only read), else the old TaxiFrame's
-- TaxiButton<slot>, else a pin of another addon's flight map (Compat.FindTaxiPin); only one drawn on the screen
-- counts. nil when none shows it. Nothing of the map is changed.
Compat.FLIGHT_PIN_TEMPLATE = "FlightMap_FlightPointPinTemplate"
function Compat.GetTaxiNodeRegion(nodeID, slot)
  local map = resolve("FlightMapFrame")
  if type(map) == "table" and type(map.IsShown) == "function" and map:IsShown()
    and type(map.EnumeratePinsByTemplate) == "function" then
    local function find(ok, f, s, v)
      if not ok or type(f) ~= "function" then return nil end
      for pin in f, s, v do
        local data = type(pin) == "table" and pin.taxiNodeData
        if type(data) == "table" and number(data.nodeID) == nodeID then return pin end
      end
      return nil
    end
    local pin = find(pcall(map.EnumeratePinsByTemplate, map, Compat.FLIGHT_PIN_TEMPLATE))
    -- a client whose pins have another template name: any pin that carries the node (user report 2026-11-13)
    if not pin and type(map.EnumerateAllPins) == "function" then pin = find(pcall(map.EnumerateAllPins, map)) end
    if pin and drawn(pin) then return pin end
  end
  local button = slot and _G["TaxiButton" .. slot]
  if type(button) == "table" and type(button.IsVisible) == "function" and drawn(button) then return button end
  return Compat.FindTaxiPin(nodeID, slot)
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

-- Keys bound to a binding action ("CRAFTBUDDY_FISHING"), in the client's order; empty when none.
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

-- The one secure button CraftBuddy makes (ADR-067: ADR-010's single exception): the client's own action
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

-- A secure button that casts a spell on a click (the tracking reminder: Find Minerals, Find Herbs; user request
-- 2026-11-13): the client's own action button with type = spell, the spell set once out of combat. No snippet. nil in
-- combat or when the client cannot make it.
function Compat.CreateSpellButton(parent, spell)
  if Compat.InCombat() then return nil end
  local ok, button = pcall(CreateFrame, "Button", nil, parent or UIParent, "SecureActionButtonTemplate")
  if not ok or type(button) ~= "table" then return nil end
  pcall(button.RegisterForClicks, button, "AnyUp", "AnyDown")
  if not pcall(button.SetAttribute, button, "type", "spell") then return nil end
  button:SetAttribute("spell", spell)
  return button
end

-- A secure button that runs a macro text (the guide's Enchant button, Disenchant): the client's own action
-- button with type = macro. No snippet; the text is set out of combat only. nil in combat or when the client
-- cannot make it.
function Compat.CreateMacroButton(name, parent)
  if Compat.InCombat() then return nil end
  local ok, button = pcall(CreateFrame, "Button", name, parent or UIParent, "SecureActionButtonTemplate")
  if not ok or type(button) ~= "table" then return nil end
  pcall(button.RegisterForClicks, button, "AnyUp", "AnyDown")
  if not pcall(button.SetAttribute, button, "type", "macro") then return nil end
  return button
end

-- Makes a secure button cast a spell on a bag item (Disenchant; user report 2026-11-26: the macro text did nothing):
-- type = spell, and the client's own button targets target-bag / target-slot once the spell asks for an item (the same
-- way the lure button's target-slot works, V134). bag nil: the button does nothing. leftOnly: only a left click casts
-- (type1; a right click is the caller's own, PostClick). shiftOnly: only Shift + left click casts (shift-type1; an
-- upgrade, user request 2026-11-26: nobody wants to disenchant one by mistake). false in combat.
function Compat.SetSpellOnBagItem(button, spell, bag, slot, leftOnly, shiftOnly)
  if Compat.InCombat() or not button then return false end
  leftOnly = leftOnly or shiftOnly
  local ok = pcall(button.SetAttribute, button, leftOnly and "type1" or "type", (bag and not shiftOnly) and "spell" or nil)
  pcall(button.SetAttribute, button, "shift-type1", (bag and shiftOnly) and "spell" or nil)
  if leftOnly then pcall(button.SetAttribute, button, "type", nil) end -- the "macro" it was made with
  pcall(button.SetAttribute, button, "spell", bag and spell or nil)
  pcall(button.SetAttribute, button, "target-bag", bag)
  pcall(button.SetAttribute, button, "target-slot", bag and slot or nil)
  pcall(button.SetAttribute, button, "macrotext", nil)
  return ok
end

-- Sets a macro button's text; false in combat (attributes of a secure button are locked then).
function Compat.SetMacroText(button, text)
  if Compat.InCombat() or not button then return false end
  return (pcall(button.SetAttribute, button, "macrotext", text))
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

-- For /craftbuddy debug glows: what the client says about the object in front, before CraftBuddy reads it:
-- "none" (no object), "secret" (an object the client hides behind a secret value), "ok".
function Compat.SoftInteractState()
  local guid = try(UnitGUID, "softinteract")
  if guid == nil then return "none" end
  if Compat.IsSecret(guid) then return "secret" end
  return "ok"
end

-- The objectives of the quests in the log: { { key = "questID:index", text = "Gnoll Paw: 3/8", type = "item" |
-- "object" | "monster" | "event" | … | nil, have, need, finished } } (C_QuestLog; the old GetNumQuestLogEntries /
-- GetQuestLogLeaderBoard where it is missing, keyed by the log's index). For the glows to tell a quest object by its
-- name, and to learn which object moved an objective on. Read only.
function Compat.GetQuestObjectives()
  local out = {}
  local function add(key, text, kind, have, need, finished)
    if type(text) ~= "string" or text == "" or Compat.IsSecret(text) then return end
    out[#out + 1] = { key = key, text = text, type = type(kind) == "string" and kind or nil,
      have = number(have), need = number(need), finished = finished == true }
  end
  local log = C_QuestLog
  if log and log.GetNumQuestLogEntries and log.GetInfo and log.GetQuestObjectives then
    local n = try(log.GetNumQuestLogEntries) or 0
    for i = 1, (type(n) == "number" and n or 0) do
      local info = try(log.GetInfo, i)
      if type(info) == "table" and not info.isHeader and info.questID then
        for j, o in ipairs(try(log.GetQuestObjectives, info.questID) or {}) do
          if type(o) == "table" then
            add(tostring(info.questID) .. ":" .. j, o.text, o.type, o.numFulfilled, o.numRequired, o.finished)
          end
        end
      end
    end
    return out
  end
  if type(GetNumQuestLogEntries) == "function" and type(GetQuestLogLeaderBoard) == "function" then
    local n = try(GetNumQuestLogEntries) or 0
    for i = 1, (type(n) == "number" and n or 0) do
      local okTitle, title, _, _, header = pcall(GetQuestLogTitle, i)
      if okTitle and not header then
        local count = try(GetNumQuestLeaderBoards, i) or 0
        for j = 1, (type(count) == "number" and count or 0) do
          local ok, text, kind, finished = pcall(GetQuestLogLeaderBoard, j, i)
          if ok then
            local have, need = type(text) == "string" and not Compat.IsSecret(text) and text:match("(%d+)%s*/%s*(%d+)")
            add(tostring(title) .. ":" .. j, text, kind, have, need, finished)
          end
        end
      end
    end
  end
  return out
end

-- The texts of the unfinished objectives of the quests in the log ("Gnoll Paw: 3/8"). Read only.
function Compat.GetQuestObjectiveTexts()
  local out = {}
  for _, o in ipairs(Compat.GetQuestObjectives()) do
    if not o.finished then out[#out + 1] = o.text end
  end
  return out
end

-- What the open loot window holds from objects: { { name, quest = true when the game marks it a quest item, guids =
-- { the GUIDs it came from } } } (GetLootSlotInfo's isQuestItem, GetLootSourceInfo). Read only; the glows learn which
-- object gives a quest's item from it.
function Compat.GetLootSources()
  local out = {}
  local count = number(try(GetNumLootItems))
  if not count or type(GetLootSlotInfo) ~= "function" or type(GetLootSourceInfo) ~= "function" then return out end
  for i = 1, count do
    local ok, _, name, _, _, _, _, isQuestItem = pcall(GetLootSlotInfo, i)
    if ok and type(name) == "string" and name ~= "" and not Compat.IsSecret(name) then
      local guids = {}
      local sources = { pcall(GetLootSourceInfo, i) }
      if sources[1] then
        for k = 2, #sources, 2 do
          local guid = sources[k]
          if type(guid) == "string" and not Compat.IsSecret(guid) then guids[#guids + 1] = guid end
        end
      end
      out[#out + 1] = { name = name, quest = isQuestItem == true, guids = guids }
    end
  end
  return out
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

local cursorProbe -- a hidden texture of CraftBuddy's own the client paints the cursor on

-- The cursor the game shows over a unit (a file ID, a file path or an atlas name), or nil when it shows none
-- (V132). SetUnitCursorTexture paints it on CraftBuddy's hidden texture; the player's cursor is not touched.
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

-- Draws the cursor the game shows over a unit on a texture of ours (what the game's soft target icon draws:
-- SetUnitCursorTexture, as NamePlateDriverMixin calls it); true when there is one.
function Compat.SetCursorTexture(texture, unit)
  if type(SetUnitCursorTexture) ~= "function" or type(texture) ~= "table" then return false end
  local ok, has = pcall(SetUnitCursorTexture, texture, unit, nil, nil, true)
  return ok and has == true
end

-- The icon a nameplate addon shows on a nameplate for the cursor over its unit, or nil (user report 2026-11-22: two
-- hides with Platynator). Platynator draws its soft target icon with SetUnitCursorTexture on a texture of the nameplate
-- or of its own frame on it, so the nameplate's textures and those of the frames on it (a few levels down) are looked
-- at, never changed: the one shown with the unit's cursor on it (by its atlas when the cursor is one; a sheet's file is
-- shared by many icons). `skip`: a frame of ours, not looked into.
Compat.PLATE_ICON_DEPTH = 3
local cursorKeyProbe
local function cursorKeys(unit)
  if type(SetUnitCursorTexture) ~= "function" then return nil, nil end
  if not cursorKeyProbe then
    cursorKeyProbe = UIParent:CreateTexture(nil, "BACKGROUND")
    cursorKeyProbe:Hide()
  end
  local ok, has = pcall(SetUnitCursorTexture, cursorKeyProbe, unit)
  if not ok or Compat.IsSecret(has) or not has then return nil, nil end
  local atlas, file = try(cursorKeyProbe.GetAtlas, cursorKeyProbe), try(cursorKeyProbe.GetTexture, cursorKeyProbe)
  if Compat.IsSecret(atlas) or atlas == "" then atlas = nil end
  if Compat.IsSecret(file) then file = nil end
  return atlas, file
end

function Compat.FindPlateCursorIcon(plate, unit, skip)
  if type(plate) ~= "table" or type(plate.GetRegions) ~= "function" then return nil end
  local atlas, file = cursorKeys(unit)
  if atlas == nil and file == nil then return nil end
  local function matches(r)
    if type(r) ~= "table" or try(r.GetObjectType, r) ~= "Texture" or try(r.IsShown, r) ~= true then return false end
    if atlas then
      local a = try(r.GetAtlas, r)
      return a ~= nil and not Compat.IsSecret(a) and a == atlas
    end
    local f = try(r.GetTexture, r)
    return f ~= nil and not Compat.IsSecret(f) and f == file
  end
  local function look(frame, depth)
    local ok, regions = pcall(function() return { frame:GetRegions() } end)
    if ok then
      for _, r in ipairs(regions) do
        if matches(r) then return r end
      end
    end
    if depth <= 0 or type(frame.GetChildren) ~= "function" then return nil end
    local okc, children = pcall(function() return { frame:GetChildren() } end)
    if not okc then return nil end
    for _, child in ipairs(children) do
      if child ~= skip and type(child) == "table" and try(child.IsShown, child) == true then
        local found = look(child, depth - 1)
        if found then return found end
      end
    end
    return nil
  end
  return look(plate, Compat.PLATE_ICON_DEPTH)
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

-- Picks a recipe in the profession window's list (Forever's ProfessionsFrame: RecipeList:SelectRecipe(info, scroll)),
-- when the client's request (OpenRecipe) did not. Only a call of the list's own method; nothing is replaced. false
-- when the window, the method or the recipe is not there.
function Compat.SelectRecipe(recipeID)
  local list = resolve("ProfessionsFrame.CraftingPage.RecipeList")
  local ui = C_TradeSkillUI
  if type(list) ~= "table" or type(list.SelectRecipe) ~= "function" or not (ui and ui.GetRecipeInfo) then return false end
  local info = try(ui.GetRecipeInfo, recipeID)
  if type(info) ~= "table" then return false end
  return (pcall(list.SelectRecipe, list, info, true))
end

-- The skill line of the open profession window (171, 197, ...), or nil while the client does not say yet. Cheap: no
-- recipe is read (the auto-open of the CraftBuddy window asks on every list update).
function Compat.GetTradeSkillLine()
  local ui = C_TradeSkillUI
  if ui and ui.GetBaseProfessionInfo and (not ui.IsTradeSkillReady or try(ui.IsTradeSkillReady)) then
    local prof = try(ui.GetBaseProfessionInfo)
    if type(prof) == "table" then
      local line = number(prof.professionID) or TRADE_SKILL_LINES[prof.professionName]
      if line then return line end
    end
  end
  if type(GetTradeSkillLine) ~= "function" then return nil end
  local ok, name = pcall(GetTradeSkillLine)
  return ok and type(name) == "string" and TRADE_SKILL_LINES[name] or nil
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

---------------------------------------------------------------------------
-- The profession window's selected recipe and crafting (docs/26 §11.4, V140).
---------------------------------------------------------------------------

-- recipeID, name of the recipe selected in the profession window (Forever's ProfessionsFrame), or nil.
function Compat.GetSelectedRecipe()
  local form = resolve("ProfessionsFrame.CraftingPage.SchematicForm")
  if type(form) ~= "table" or type(form.GetRecipeInfo) ~= "function" then return nil end
  local ok, info = pcall(form.GetRecipeInfo, form)
  if not ok or type(info) ~= "table" then return nil end
  local id = number(info.recipeID)
  if not id then return nil end
  return id, type(info.name) == "string" and info.name or nil
end

-- The profession window's recipe details (Forever's ProfessionsFrame: CraftingPage.SchematicForm, where the Track
-- Recipe box sits) and its Track Recipe box; nil before the window loads. Only found: CraftBuddy's own Add to queue
-- button is parented to it (Modules/Professions/QueueButton.lua), nothing of it is changed.
function Compat.GetRecipeForm()
  local form = resolve("ProfessionsFrame.CraftingPage.SchematicForm")
  if type(form) ~= "table" or type(form.GetObjectType) ~= "function" then return nil end
  local track = form.TrackRecipeCheckbox or form.TrackRecipeCheckBox
  return form, type(track) == "table" and type(track.GetBottom) == "function" and track or nil
end

-- The profession window's own create button (Forever's ProfessionsFrame, the one the enchant macro clicks), only
-- read: "missing" (no window), "hidden" (not on the crafting page), "disabled" (the window says no: an empty target
-- slot, too few reagents, a cast going on), "ready".
function Compat.GetCreateButtonState()
  local button = resolve("ProfessionsFrame.CraftingPage.CreateButton")
  if type(button) ~= "table" or type(button.IsEnabled) ~= "function" then return "missing" end
  if type(button.IsVisible) == "function" and button:IsVisible() ~= true then return "hidden" end
  local ok, enabled = pcall(button.IsEnabled, button)
  if not ok or enabled ~= true then return "disabled" end
  return "ready"
end

-- Whether the enchant picked in the profession window waits for an item in its target slot: true (empty), false (an
-- item is in it, or the recipe takes none), nil when the window does not say (no page, another client).
function Compat.EnchantTargetEmpty()
  local form = resolve("ProfessionsFrame.CraftingPage.SchematicForm")
  if type(form) ~= "table" then return nil end
  local tx = form.transaction
  if type(tx) ~= "table" and type(form.GetTransaction) == "function" then
    local ok, got = pcall(form.GetTransaction, form)
    tx = ok and got or nil
  end
  if type(tx) ~= "table" or type(tx.GetEnchantAllocation) ~= "function" then return nil end
  local enchantType = Enum and Enum.TradeskillRecipeType and Enum.TradeskillRecipeType.Enchant
  if enchantType and type(tx.IsRecipeType) == "function" then
    local ok, is = pcall(tx.IsRecipeType, tx, enchantType)
    if ok and is == false then return false end
  end
  local ok, allocation = pcall(tx.GetEnchantAllocation, tx)
  if not ok then return nil end
  return allocation == nil
end

-- Restarts the game's sound system (Sound_GameSystem_RestartSoundSystem): it then plays on the computer's default
-- output device again (the game keeps the one it started with). true when the client took the call.
function Compat.RestartSound()
  if type(Sound_GameSystem_RestartSoundSystem) ~= "function" then return false end
  return (pcall(Sound_GameSystem_RestartSoundSystem))
end

-- The computer's default output device as the client lists it (C_VoiceChat.GetAvailableOutputDevices: the entry marked
-- isSystemDefault), as a string to compare, or nil when the client does not say (no API, an empty list).
function Compat.GetDefaultOutputDevice()
  if not (C_VoiceChat and C_VoiceChat.GetAvailableOutputDevices) then return nil end
  local list = try(C_VoiceChat.GetAvailableOutputDevices)
  if type(list) ~= "table" then return nil end
  for _, d in ipairs(list) do
    if type(d) == "table" and d.isSystemDefault == true then
      local id = d.deviceID or d.displayName
      if id ~= nil and not Compat.IsSecret(id) then return tostring(id) end
    end
  end
  return nil
end

-- Whether the game's output device is "System Default" (Sound_OutputDriverIndex 0, the first in its list).
function Compat.SoundFollowsSystem()
  local index = Compat.GetCVar("Sound_OutputDriverIndex")
  return index == nil or tostring(index) == "0"
end

-- The realm's time in seconds (GetServerTime), or nil: the same clock on every login, for what must outlast one.
function Compat.GetServerTime()
  return number(try(GetServerTime))
end

-- A short line where the game shows its own warnings, at the top of the screen (UIErrorsFrame:AddMessage, the same
-- call the game's messages go through; nothing of the frame is changed), with an icon before it; the chat when
-- the frame is not there. The lure reminder (ADR-078: CraftBuddy has no toasts).
function Compat.ScreenMessage(text, icon, r, g, b)
  if icon then text = ("|T%s:0|t %s"):format(tostring(icon), text) end
  local frame = UIErrorsFrame
  if type(frame) == "table" and type(frame.AddMessage) == "function" and pcall(frame.AddMessage, frame, text, r, g, b) then
    return true
  end
  if ns.Util and ns.Util.Print then ns.Util.Print(text) end
  return false
end

-- Seconds since the client started (GetTime), 0 when it cannot tell.
function Compat.GetTime()
  return number(try(GetTime)) or 0
end

Compat.POPUPS = 4 -- STATICPOPUP_NUMDIALOGS on every client so far

-- The index of the shown StaticPopup asking `which` ("REPLACE_ENCHANT"), or nil. Only read.
function Compat.FindPopup(which)
  for i = 1, Compat.POPUPS do
    local popup = _G["StaticPopup" .. i]
    if type(popup) == "table" and type(popup.IsShown) == "function" and popup:IsShown() and popup.which == which then
      return i
    end
  end
  return nil
end

-- The index the next StaticPopup will take: the first one not shown.
function Compat.FreePopup()
  for i = 1, Compat.POPUPS do
    local popup = _G["StaticPopup" .. i]
    if type(popup) ~= "table" or type(popup.IsShown) ~= "function" or not popup:IsShown() then return i end
  end
  return Compat.POPUPS
end

-- How many times the reagents in the bags allow a recipe (the client's numAvailable), or nil when it cannot tell.
function Compat.GetRecipeCraftable(recipeID)
  local ui = C_TradeSkillUI
  if not (ui and type(ui.GetRecipeInfo) == "function") then return nil end
  local info = try(ui.GetRecipeInfo, recipeID)
  return type(info) == "table" and number(info.numAvailable) or nil
end

-- Asks the client to craft a recipe count times (C_TradeSkillUI.CraftRecipe). Must run from a click.
-- true, or false and why: "missing" (no such call), or the client's error text.
function Compat.CraftRecipe(recipeID, count)
  if not (C_TradeSkillUI and type(C_TradeSkillUI.CraftRecipe) == "function") then return false, "missing" end
  local ok, err = pcall(C_TradeSkillUI.CraftRecipe, recipeID, count)
  if ok then return true end
  return false, tostring(err)
end

-- Whether the client repeats a recipe now (a count or Create All going on), or nil when it cannot tell.
function Compat.IsRecipeRepeating()
  if not (C_TradeSkillUI and type(C_TradeSkillUI.IsRecipeRepeating) == "function") then return nil end
  local ok, repeating = pcall(C_TradeSkillUI.IsRecipeRepeating)
  if not ok or Compat.IsSecret(repeating) then return nil end
  return repeating == true
end

-- Stops the recipe the client repeats; the cast going on finishes. true, or false and why ("missing", the error).
function Compat.StopCrafting()
  if not (C_TradeSkillUI and type(C_TradeSkillUI.StopRecipeRepeat) == "function") then return false, "missing" end
  local ok, err = pcall(C_TradeSkillUI.StopRecipeRepeat)
  if ok then return true end
  return false, tostring(err)
end

---------------------------------------------------------------------------
-- CraftBuddy 4.0 craft data (docs/26 §10–§12): the characters store, cooldowns, bank counts
---------------------------------------------------------------------------

-- "Name - Realm" of the player, or nil before the name is known.
function Compat.GetPlayerKey()
  local name = try(UnitName, "player")
  if type(name) ~= "string" or Compat.IsSecret(name) or name == "" then return nil end
  local realm = try(GetRealmName)
  if type(realm) ~= "string" or Compat.IsSecret(realm) or realm == "" then return name end
  return name .. " - " .. realm
end

-- Seconds until a recipe's cooldown is over (0: ready), or nil when it has none or the client cannot tell.
function Compat.GetRecipeCooldown(recipeID)
  local ui = C_TradeSkillUI
  if not (ui and type(ui.GetRecipeCooldown) == "function") then return nil end
  local ok, cooldown, isDayCooldown, _, maxCharges = pcall(ui.GetRecipeCooldown, recipeID)
  if not ok then return nil end
  cooldown = number(cooldown)
  if cooldown and cooldown > 0 then return cooldown end
  if isDayCooldown == true or (number(maxCharges) or 0) > 0 then return 0 end
  return nil
end

-- How many of an item the character has in the bags and the bank.
function Compat.GetItemCountAll(itemID)
  local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
  return number(try(fn, itemID, true)) or 0
end

-- Whether the player has an item: in the bags, the bank or worn (the Items tab).
function Compat.HasItem(itemID)
  if Compat.GetItemCountAll(itemID) > 0 then return true end
  local fn = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
  return try(fn, itemID) == true
end

-- The item's vendor sell price in copper (0: cannot be sold), nil while not cached.
function Compat.GetItemVendorValue(itemID)
  return Compat.GetItemSellPrice(itemID)
end

-- Calls fn(tooltip, itemID) after the client fills any item tooltip (TooltipDataProcessor, the supported hook).
-- Cannot be undone: the caller installs it once, the first time its feature turns on, and returns early while off.
function Compat.AddItemTooltipCall(fn)
  if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType) then
    return false
  end
  return (pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tooltip, data)
    local id = type(data) == "table" and number(data.id) or nil
    if id and not Compat.IsSecret(id) then fn(tooltip, id) end
  end))
end

-- The quest lines of a tooltip's data (Forever's object tooltips carry them: a QuestTitle row, then QuestObjective rows;
-- Questie's Modules/Tooltips/Forever.lua reads the same rows): title (the first quest's), { objective texts }. nil, {}
-- when there are none or they are secret. Pure but for Enum.
function Compat.QuestLinesOf(data)
  local objectives = {}
  local types = Enum and Enum.TooltipDataLineType
  if not types or type(data) ~= "table" or Compat.IsSecret(data) or type(data.lines) ~= "table" then return nil, objectives end
  local title
  for _, line in ipairs(data.lines) do
    if type(line) == "table" and not Compat.IsSecret(line.type) then
      local text = line.leftText
      if type(text) == "string" and text ~= "" and not Compat.IsSecret(text) then
        if line.type == types.QuestTitle then
          title = title or text
        elseif line.type == types.QuestObjective then
          objectives[#objectives + 1] = text
        end
      end
    end
  end
  return title, objectives
end

-- The game's own tooltip of the object in front (C_TooltipInfo.GetUnit("softinteract")), read for its quest lines:
-- title, { objective texts } (V158: whether a GameObject soft target gives its tooltip this way is not verified).
function Compat.SoftInteractQuestLines()
  local info = C_TooltipInfo
  if not (info and type(info.GetUnit) == "function") then return nil, {} end
  local ok, data = pcall(info.GetUnit, "softinteract")
  if not ok then return nil, {} end
  return Compat.QuestLinesOf(data)
end

-- Calls fn(name, title, objectives) after the client fills an object's tooltip (the player's mouse over a world
-- object) that has quest lines (TooltipDataProcessor, Enum.TooltipDataType.Object). Cannot be undone: the caller
-- installs it once, the first time its feature turns on, and returns early while off.
function Compat.AddObjectTooltipCall(fn)
  if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
    and Enum.TooltipDataType.Object) then
    return false
  end
  return (pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Object, function(_, data)
    local title, objectives = Compat.QuestLinesOf(data)
    if not title and #objectives == 0 then return end
    local first = data.lines[1]
    local name = type(first) == "table" and first.leftText
    if type(name) == "string" and name ~= "" and not Compat.IsSecret(name) then fn(name, title, objectives) end
  end))
end

-- Says a text aloud with the client's text to speech (C_VoiceChat.SpeakText, the first voice), on this computer
-- only. true when the client took it; false when there is no such voice or call (then the caller plays a sound).
function Compat.SpeakText(text)
  local vc = C_VoiceChat
  if not (vc and type(vc.SpeakText) == "function" and type(vc.GetTtsVoices) == "function") then return false end
  local voices = try(vc.GetTtsVoices)
  local voice = type(voices) == "table" and voices[1] and number(voices[1].voiceID)
  if not voice then return false end
  local destination = Enum and Enum.VoiceTtsDestination and Enum.VoiceTtsDestination.LocalPlayback or 1
  return (pcall(vc.SpeakText, voice, text, destination, 0, 100))
end

-- Puts an item from the bags on (C_Item.EquipItemByName); false in combat or without the call.
function Compat.EquipItem(itemID)
  if Compat.InCombat() or not itemID then return false end
  local fn = (C_Item and C_Item.EquipItemByName) or EquipItemByName
  if type(fn) ~= "function" then return false end
  return (pcall(fn, itemID))
end

-- Whether Alt is held now.
function Compat.IsAltKeyDown()
  return try(IsAltKeyDown) == true
end

-- The bag and slot a bag item button shows (ContainerFrameItemButton: GetBagID and GetID), or nil.
function Compat.BagSlotOf(frame)
  if type(frame) ~= "table" or type(frame.GetBagID) ~= "function" or type(frame.GetID) ~= "function" then return nil end
  local okBag, bag = pcall(frame.GetBagID, frame)
  local okSlot, slot = pcall(frame.GetID, frame)
  if okBag and okSlot and number(bag) and number(slot) and number(slot) > 0 then return number(bag), number(slot) end
  return nil
end


-- A quest reward choice (the quest window, or the quest log): the item's link (its ID when the client gives no link)
-- and how many. nil without one.
function Compat.GetQuestChoice(index, fromLog)
  local info = fromLog and GetQuestLogChoiceInfo or GetQuestItemInfo
  local linkOf = fromLog and GetQuestLogItemLink or GetQuestItemLink
  if type(info) ~= "function" then return nil end
  local r
  if fromLog then r = { pcall(info, index) } else r = { pcall(info, "choice", index) } end
  if not r[1] then return nil end
  local count, itemID = r[4], r[7]
  local link = try(linkOf, "choice", index)
  if type(link) ~= "string" or Compat.IsSecret(link) then link = number(itemID) end
  if not link then return nil end
  return link, number(count) or 1
end

-- The reward buttons the quest window laid out last (QuestInfoFrame.rewardsFrame.RewardButtons), and whether they
-- are the quest log's. Read only.
function Compat.GetQuestRewardButtons()
  local info = _G.QuestInfoFrame
  local rewards = type(info) == "table" and info.rewardsFrame
  local buttons = type(rewards) == "table" and rewards.RewardButtons
  if type(buttons) ~= "table" then return {}, false end
  return buttons, info.questLog == true
end

---------------------------------------------------------------------------
-- Names and nameplates: a short player name, the game's soft target icon on a nameplate.
---------------------------------------------------------------------------

-- "Name-Realm" -> "Name" when the realm is the player's own (Ambiguate "none"); nil for a secret or missing name.
function Compat.ShortName(name)
  if type(name) ~= "string" or name == "" or Compat.IsSecret(name) then return nil end
  if type(Ambiguate) == "function" then
    local ok, short = pcall(Ambiguate, name, "none")
    if ok and type(short) == "string" and short ~= "" then return short end
  end
  return name
end

-- The game's soft target icon on a Blizzard nameplate (plate.UnitFrame.SoftTargetFrame: the pick, the flower or the cog
-- over the object in front), or nil when the nameplate has none (another client, a nameplate addon's own frame).
function Compat.GetSoftTargetIconFrame(plate)
  local uf = type(plate) == "table" and plate.UnitFrame
  local f = type(uf) == "table" and uf.SoftTargetFrame
  if type(f) == "table" and type(f.SetAlpha) == "function" and type(f.GetAlpha) == "function" then return f end
  return nil
end

-- The unit frames made see-through now -> true. The game puts a unit frame's alpha back whenever it updates its status
-- (CompactUnitFrame_UpdateCenterStatusIcon: the unit set, range, phase; user report 2026-11-22: the corpse's nameplate
-- still showed), so a post-hook on it makes the ones held here see-through again. Nothing of the game's is replaced.
local seeThrough = setmetatable({}, { __mode = "k" })
local statusHooked = false
local function hookStatus()
  if statusHooked or type(hooksecurefunc) ~= "function" or type(_G.CompactUnitFrame_UpdateCenterStatusIcon) ~= "function" then
    return
  end
  statusHooked = pcall(hooksecurefunc, "CompactUnitFrame_UpdateCenterStatusIcon", function(frame)
    if seeThrough[frame] and not Compat.InCombat() then pcall(frame.SetAlpha, frame, 0) end
  end) == true
end

-- Makes the game's own unit frame of a nameplate (plate.UnitFrame, Blizzard's) see-through, and keeps it so until
-- Compat.ShowPlateUnitFrame; returns it and its alpha before, or nil (no such frame: a nameplate addon draws its own,
-- left alone). Only its alpha; out of combat only.
function Compat.HidePlateUnitFrame(plate)
  local uf = type(plate) == "table" and plate.UnitFrame
  if type(uf) ~= "table" or type(uf.SetAlpha) ~= "function" or type(uf.GetAlpha) ~= "function" then return nil end
  if Compat.InCombat() then return nil end
  -- a nameplate addon that took the game's unit frame (Platynator parents it to its own hidden frame) owns it: left alone
  local okParent, parent = pcall(uf.GetParent, uf)
  if not okParent or parent ~= plate then return nil end
  local ok, before = pcall(uf.GetAlpha, uf)
  if not ok or type(before) ~= "number" or Compat.IsSecret(before) then before = 1 end
  if before == 0 and not seeThrough[uf] then return nil end -- see-through already, by someone else: theirs
  if before == 0 then before = 1 end -- ours (hidden again after the game showed it)
  if not pcall(uf.SetAlpha, uf, 0) then return nil end
  hookStatus()
  seeThrough[uf] = true
  return uf, before
end

-- Puts a unit frame Compat.HidePlateUnitFrame made see-through back to its alpha, when it is still see-through.
function Compat.ShowPlateUnitFrame(uf, alpha)
  if type(uf) ~= "table" or type(uf.SetAlpha) ~= "function" then return end
  seeThrough[uf] = nil
  local ok, now = pcall(uf.GetAlpha, uf)
  if ok and now == 0 then pcall(uf.SetAlpha, uf, alpha or 1) end
end

-- Calls fn(plate) after the game updates a nameplate's soft target icon (Forever's NamePlateDriverFrame
-- :UpdateSoftTargetIconInternal, a post-hook: nothing of the game's is replaced). true once hooked; false while the
-- game's nameplates are not loaded yet (asked again later).
local softIconHooked = false
function Compat.HookSoftTargetIcon(fn)
  if softIconHooked then return true end
  local driver = NamePlateDriverFrame
  if type(driver) ~= "table" or type(driver.UpdateSoftTargetIconInternal) ~= "function" or type(hooksecurefunc) ~= "function" then
    return false
  end
  softIconHooked = pcall(hooksecurefunc, driver, "UpdateSoftTargetIconInternal", function(_, plate) fn(plate) end) == true
  return softIconHooked
end

-- Hides the game's soft target icon on a nameplate now, as the game itself does once SoftTargetIconInteract is off:
-- Forever's NamePlateDriverMixin redraws it only when the object in front changes, not when the option does (user
-- report 2026-11-21: the pick showed from afar, went once close). Only the icon texture's shown state; the game shows
-- it again on its next update if its option says so. true when hidden.
function Compat.HideSoftTargetIcon(plate)
  local f = Compat.GetSoftTargetIconFrame(plate)
  local icon = f and f.Icon
  if type(icon) ~= "table" or type(icon.Hide) ~= "function" then return false end
  return pcall(icon.Hide, icon) == true
end
