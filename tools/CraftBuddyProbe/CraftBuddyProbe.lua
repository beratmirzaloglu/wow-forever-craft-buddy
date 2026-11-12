-- CraftBuddyProbe: dev-only addon that records what the WoW Forever client actually supports.
-- Usage (see tools/CraftBuddyProbe/README.md):
--   /nprobe          full report (run once in Stormwind or Orgrimmar, out of combat)
--   /nprobe axis     run, walk ~30 yards NORTH, run again -> world axis orientation
--   /nprobe font     shows a Turkish glyph test window
--   /nprobe menu     toggles two Turkish test rows in the tracking menu (A: Blizzard font, B: ARIALN)
--   /nprobe clear    wipes stored reports
-- Interactions with merchants / trainers / gossip NPCs are recorded automatically.
-- Results are saved to WTF/Account/<ACCOUNT>/SavedVariables/CraftBuddyProbe.lua after /reload or logout.

local ADDON_NAME = ...

-- The command is registered first, so it answers even if something below fails to load.
local handler -- assigned at the end of the file
SLASH_CRAFTBUDDYPROBE1 = "/nprobe"
SLASH_CRAFTBUDDYPROBE2 = "/craftbuddyprobe"
SlashCmdList.CRAFTBUDDYPROBE = function(msg)
  if not handler then
    print("|cffe8a84aCraftBuddyProbe|r did not finish loading. Type /console scriptErrors 1, /reload, and send the first Lua error.")
    return
  end
  local ok, err = pcall(handler, msg)
  if not ok then print("|cffe8a84aCraftBuddyProbe|r error: " .. tostring(err)) end
end

local function P(...)
  print("|cffe8a84aCraftBuddyProbe|r", ...)
end

local function isSecret(v)
  return type(issecretvalue) == "function" and issecretvalue(v) or false
end

local function safe(v)
  if isSecret(v) then return "<secret>" end
  local t = type(v)
  if t == "string" or t == "number" or t == "boolean" or t == "nil" then return v end
  return tostring(v)
end

local function resolve(path)
  local t = _G
  for part in path:gmatch("[^%.]+") do
    if type(t) ~= "table" then return nil end
    t = t[part]
  end
  return t
end

local function try(fn, ...)
  if type(fn) ~= "function" then return { ok = false, err = "missing" } end
  local res = { pcall(fn, ...) }
  local ok = table.remove(res, 1)
  if not ok then return { ok = false, err = tostring(res[1]) } end
  for i = 1, #res do res[i] = safe(res[i]) end
  return { ok = true, values = res }
end

local API_LIST = {
  -- map & position
  "C_Map.GetBestMapForUnit", "C_Map.GetPlayerMapPosition", "C_Map.GetWorldPosFromMapPos",
  "C_Map.GetMapPosFromWorldPos", "C_Map.GetMapInfo", "C_Map.SetUserWaypoint", "C_Map.ClearUserWaypoint",
  "C_Map.CanSetUserWaypointOnMap", "UiMapPoint.CreateFromCoordinates", "CreateVector2D",
  "GetPlayerFacing", "UnitPosition",
  -- minimap
  "C_Minimap.GetViewRadius", "C_Minimap.GetNumTrackingTypes", "C_Minimap.GetTrackingInfo",
  "C_Minimap.SetTracking", "GetMinimapShape", "Minimap", "MinimapCluster", "AddonCompartmentFrame",
  -- menus & lists & settings
  "Menu.ModifyMenu", "Menu.PrintOpenMenuTags", "MenuUtil.CreateContextMenu", "MenuUtil.CreateButtonMenu",
  "MenuResponse", "ScrollUtil.InitScrollBoxListWithScrollBar", "CreateScrollBoxListLinearView",
  "CreateDataProvider", "Settings.RegisterCanvasLayoutCategory", "Settings.RegisterAddOnCategory",
  "Settings.OpenToCategory", "CreateTextureMarkup", "PixelUtil.SetPoint", "CreateFramePool",
  "Enum.UITextureSliceMode", "Enum.PlayerInteractionType",
  -- spells & items & skills
  "C_Spell.GetSpellInfo", "C_Spell.GetSpellName", "C_Spell.GetSpellTexture",
  "C_SpellBook.IsSpellKnown", "C_SpellBook.IsSpellInSpellBook", "IsPlayerSpell", "IsSpellKnown",
  "GetSpellInfo", "C_Item.GetItemInfo", "C_Item.GetItemInfoInstant", "GetItemInfo",
  "GetNumSkillLines", "GetSkillLineInfo",
  "GetProfessions", "GetProfessionInfo",
  "C_TradeSkillUI.GetAllProfessionTradeSkillLines", "C_TradeSkillUI.GetProfessionInfoBySkillLineID",
  -- npc interaction
  "CanMerchantRepair", "GetMerchantNumItems", "GetMerchantItemID", "GetMerchantItemInfo",
  "C_MerchantFrame.GetItemInfo", "GetNumTrainerServices", "GetTrainerServiceInfo",
  "C_TooltipInfo.GetUnit", "TooltipDataProcessor.AddTooltipPostCall",
  -- misc
  "C_AddOns.GetAddOnMetadata", "C_AddOns.IsAddOnLoaded", "GetAddOnMetadata", "issecretvalue",
  "C_ClassColor.GetClassColor", "C_Timer.NewTicker", "C_CVar.GetCVar", "GetCVar",
  "C_SuperTrack.SetSuperTrackedUserWaypoint", "WorldMapFrame", "TomTom",
}

local TRACKING_BUTTON_CANDIDATES = {
  "MinimapCluster.Tracking", "MinimapCluster.Tracking.Button", "MinimapCluster.TrackingFrame",
  "MiniMapTracking", "MiniMapTrackingButton", "MiniMapTrackingFrame",
}

local MENU_TAG_CANDIDATES = {
  "MENU_MINIMAP_TRACKING", "MENU_MINIMAP_TRACKING_BUTTON", "MENU_TRACKING",
}

-- Classic Era weapon skill spell IDs (docs/03-DATA.md 3.1)
local WEAPON_SPELLS = {
  AXE_1H = 196, AXE_2H = 197, MACE_1H = 198, MACE_2H = 199, POLEARM = 200,
  SWORD_1H = 201, SWORD_2H = 202, STAFF = 227, BOW = 264, GUN = 266,
  DAGGER = 1180, THROWN = 2567, CROSSBOW = 5011, FIST = 15590, WAND = 5009,
  SHAMAN_2H_TALENT = 16269,
}

local PROFESSION_SPELLS = {
  ALCHEMY = 2259, BLACKSMITHING = 2018, ENCHANTING = 7411, ENGINEERING = 4036,
  HERBALISM = 2366, LEATHERWORKING = 2108, MINING = 2575, SKINNING = 8613,
  TAILORING = 3908, COOKING = 2550, FIRST_AID = 3273, FISHING = 7620,
}

local function getCVar(name)
  if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(name) end
  if GetCVar then return GetCVar(name) end
end

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, id)
    if ok then return safe(n) end
  end
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, info = pcall(C_Spell.GetSpellInfo, id)
    if ok and type(info) == "table" then return safe(info.name) end
  end
  return nil
end

local function playerPosition()
  local pos = {}
  local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  pos.uiMapID = safe(mapID)
  if mapID and C_Map.GetMapInfo then
    local info = C_Map.GetMapInfo(mapID)
    if info then
      pos.mapName, pos.mapType, pos.parentMapID = safe(info.name), safe(info.mapType), safe(info.parentMapID)
    end
  end
  if mapID and C_Map.GetPlayerMapPosition then
    local v = C_Map.GetPlayerMapPosition(mapID, "player")
    if v then
      pos.x, pos.y = v:GetXY()
      if C_Map.GetWorldPosFromMapPos then
        local ok, continentID, world = pcall(C_Map.GetWorldPosFromMapPos, mapID, v)
        if ok and world then
          pos.continentID = safe(continentID)
          pos.wx, pos.wy = world:GetXY()
        else
          pos.worldErr = tostring(continentID)
        end
      end
    end
  end
  pos.unitPosition = try(UnitPosition, "player")
  pos.facing = try(GetPlayerFacing)
  pos.viewRadius = C_Minimap and try(C_Minimap.GetViewRadius) or { ok = false, err = "missing" }
  pos.rotateMinimap = safe(getCVar("rotateMinimap"))
  pos.minimapWidth = Minimap and Minimap.GetWidth and Minimap:GetWidth() or nil
  pos.minimapShape = GetMinimapShape and safe(GetMinimapShape()) or "ROUND(default)"
  return pos
end

local function scanNamespaces()
  local patterns = { "Skill", "Trainer", "Profession", "Tracking", "Waypoint", "Merchant", "Spell" }
  local found = {}
  for k, v in pairs(_G) do
    if type(k) == "string" and k:sub(1, 2) == "C_" and type(v) == "table" then
      for fname, f in pairs(v) do
        if type(fname) == "string" and type(f) == "function" then
          for _, pat in ipairs(patterns) do
            if fname:find(pat) or k:find(pat) then
              found[#found + 1] = k .. "." .. fname
              break
            end
          end
        end
      end
    elseif type(k) == "string" and type(v) == "function" and (k:find("Skill") or k:find("Trainer")) then
      found[#found + 1] = k
    end
  end
  table.sort(found)
  return found
end

local function nativeTracking()
  local list = {}
  if not (C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo) then return list end
  local okN, n = pcall(C_Minimap.GetNumTrackingTypes)
  if not okN or type(n) ~= "number" then return list end
  for i = 1, n do
    local ok, a, b, c, d = pcall(C_Minimap.GetTrackingInfo, i)
    if ok then
      if type(a) == "table" then
        list[#list + 1] = { name = safe(a.name), active = safe(a.active), type = safe(a.type), spellID = safe(a.spellID) }
      else
        list[#list + 1] = { name = safe(a), texture = safe(b), active = safe(c), type = safe(d) }
      end
    end
  end
  return list
end

local function professions()
  local list = {}
  if not (GetProfessions and GetProfessionInfo) then return list end
  local idx = { GetProfessions() }
  for i = 1, 6 do
    local index = idx[i]
    if index then
      local ok, name, _, rank, maxRank, _, _, skillLine = pcall(GetProfessionInfo, index)
      if ok then list[#list + 1] = { slot = i, name = safe(name), rank = safe(rank), max = safe(maxRank), skillLine = safe(skillLine) } end
    end
  end
  return list
end

local function sliceMarginsSupported()
  local tex = UIParent:CreateTexture()
  local has = tex.SetTextureSliceMargins ~= nil
  tex:Hide()
  return has
end

-- Like try(), but keeps nil holes and copies one level of a table result (round 2).
local function packResult(ok, ...)
  if not ok then return { ok = false, err = tostring((...)) } end
  local out = { ok = true, n = select("#", ...) }
  for i = 1, out.n do
    local v = select(i, ...)
    if type(v) == "table" then
      local t = {}
      for k, field in pairs(v) do t[k] = safe(field) end
      out[i] = t
    elseif v == nil then
      out[i] = "<nil>"
    else
      out[i] = safe(v)
    end
  end
  return out
end

local function call(fn, ...)
  if type(fn) ~= "function" then return { ok = false, err = "missing" } end
  return packResult(pcall(fn, ...))
end

-- Classic Era skill line IDs of weapon skills (+ Unarmed, Defense) for C_SkillInfo (V14).
local WEAPON_SKILL_LINES = {
  SWORD_1H = 43, AXE_1H = 44, BOW = 45, GUN = 46, MACE_1H = 54, SWORD_2H = 55, DEFENSE = 95,
  STAFF = 136, MACE_2H = 160, UNARMED = 162, AXE_2H = 172, DAGGER = 173, THROWN = 176,
  CROSSBOW = 226, WAND = 228, POLEARM = 229, FIST = 473,
}

-- V14: global GetNumSkillLines is gone, but C_SkillInfo exists. Record what it returns.
local function skillInfo()
  local out = { api = C_SkillInfo ~= nil }
  if not C_SkillInfo then return out end
  out.num = call(C_SkillInfo.GetNumSkillLines)
  local n = out.num.ok and tonumber(out.num[1]) or 0
  out.lines = {}
  for i = 1, math.min(n, 60) do out.lines[i] = call(C_SkillInfo.GetSkillLineInfo, i) end
  out.byID = {}
  for key, id in pairs(WEAPON_SKILL_LINES) do out.byID[key] = call(C_SkillInfo.GetSkillLineInfoByID, id) end
  return out
end

-- V26: Food & Drink should be classID 0 / subClassID 5. Bread, water, and a non-food item.
local ITEM_CHECKS = { BREAD = 4540, WATER = 159, LINEN_CLOTH = 2589 }

local function itemClasses()
  local out = {}
  for key, id in pairs(ITEM_CHECKS) do out[key] = call(C_Item and C_Item.GetItemInfoInstant, id) end
  return out
end

-- V30: can a user waypoint be placed on capitals and the current map?
local WAYPOINT_MAPS = {
  STORMWIND = 1453, ORGRIMMAR = 1454, IRONFORGE = 1455, THUNDER_BLUFF = 1456,
  DARNASSUS = 1457, UNDERCITY = 1458, DUROTAR = 1411, ELWYNN = 1429,
}

local function waypointMaps(currentMapID)
  local out = {}
  local fn = C_Map and C_Map.CanSetUserWaypointOnMap
  for key, id in pairs(WAYPOINT_MAPS) do out[key] = call(fn, id) end
  if type(currentMapID) == "number" then out.CURRENT = call(fn, currentMapID) end
  return out
end

-- V17: ScrollBox templates exist only if CreateFrame accepts them (frames leak; dev only).
local function templateWorks(frameType, template)
  local ok, f = pcall(CreateFrame, frameType, nil, UIParent, template)
  if ok and f then
    f:Hide()
    return true
  end
  return tostring(f)
end

local function scrollTemplates()
  return {
    WowScrollBoxList = templateWorks("Frame", "WowScrollBoxList"),
    MinimalScrollBar = templateWorks("EventFrame", "MinimalScrollBar"),
  }
end

local function buildReport(label)
  local r = { label = label, time = date("%Y-%m-%d %H:%M:%S") }
  local version, build, buildDate, interface = GetBuildInfo()
  r.build = { version = version, build = build, date = buildDate, interface = interface }
  r.projectID = safe(WOW_PROJECT_ID)
  r.locale = GetLocale()

  local _, classFile = UnitClass("player")
  local _, raceFile = UnitRace("player")
  r.player = { class = classFile, race = raceFile, level = UnitLevel("player"), faction = safe(UnitFactionGroup("player")) }

  r.api = {}
  for _, path in ipairs(API_LIST) do r.api[path] = resolve(path) ~= nil end
  r.api["Texture:SetTextureSliceMargins"] = sliceMarginsSupported()

  r.trackingButton = {}
  for _, path in ipairs(TRACKING_BUTTON_CANDIDATES) do
    local obj = resolve(path)
    if obj then r.trackingButton[path] = (type(obj) == "table" and obj.GetObjectType and obj:GetObjectType()) or type(obj) end
  end

  r.position = playerPosition()

  r.weapons = {}
  for key, id in pairs(WEAPON_SPELLS) do
    r.weapons[key] = {
      id = id,
      name = spellName(id),
      C_SpellBook_IsSpellKnown = C_SpellBook and try(C_SpellBook.IsSpellKnown, id) or nil,
      C_SpellBook_IsSpellInSpellBook = C_SpellBook and try(C_SpellBook.IsSpellInSpellBook, id) or nil,
      IsPlayerSpell = try(IsPlayerSpell, id),
      IsSpellKnown = try(IsSpellKnown, id),
    }
  end

  r.professionSpells = {}
  for key, id in pairs(PROFESSION_SPELLS) do r.professionSpells[key] = { id = id, name = spellName(id) } end
  r.professions = professions()
  r.nativeTracking = nativeTracking()
  r.namespaces = scanNamespaces()

  -- Round 2 (P0-2): open rows of the validation table.
  r.skillInfo = skillInfo()
  r.itemClasses = itemClasses()
  r.waypointMaps = waypointMaps(r.position.uiMapID)
  r.scrollTemplates = scrollTemplates()
  return r
end

local function summarize(r)
  P(("build %s (%s) interface %s, WOW_PROJECT_ID=%s, locale %s"):format(
    tostring(r.build.version), tostring(r.build.build), tostring(r.build.interface), tostring(r.projectID), tostring(r.locale)))
  local pos = r.position
  P(("map %s '%s' type %s, pos %.3f %.3f, continent %s, world %s %s"):format(
    tostring(pos.uiMapID), tostring(pos.mapName), tostring(pos.mapType), pos.x or -1, pos.y or -1,
    tostring(pos.continentID), tostring(pos.wx), tostring(pos.wy)))
  local critical = { "Menu.ModifyMenu", "C_Minimap.GetViewRadius", "C_Map.GetWorldPosFromMapPos",
    "C_Map.SetUserWaypoint", "ScrollUtil.InitScrollBoxListWithScrollBar", "C_Spell.GetSpellName" }
  local missing = {}
  for _, k in ipairs(critical) do if not r.api[k] then missing[#missing + 1] = k end end
  P(#missing == 0 and "critical APIs: all present" or ("critical APIs MISSING: " .. table.concat(missing, ", ")))
  local known = {}
  for key, w in pairs(r.weapons) do
    local k = w.IsPlayerSpell and w.IsPlayerSpell.ok and w.IsPlayerSpell.values[1]
    if k == true then known[#known + 1] = key end
  end
  table.sort(known)
  P("weapons known (IsPlayerSpell): " .. (#known > 0 and table.concat(known, ", ") or "none"))
  P(("native tracking types: %d, professions: %d, namespace hits: %d"):format(#r.nativeTracking, #r.professions, #r.namespaces))
  local skillLines = r.skillInfo.num and r.skillInfo.num.ok and r.skillInfo.num[1] or "n/a"
  P(("C_SkillInfo skill lines: %s, map %s waypoint allowed: %s"):format(tostring(skillLines),
    tostring(r.position.uiMapID), tostring(r.waypointMaps.CURRENT and r.waypointMaps.CURRENT[1])))
  P("Now open the minimap tracking (binoculars) menu, then type: /run Menu.PrintOpenMenuTags()")
  P("Saved. /reload to write the SavedVariables file.")
end

-- /nprobe menu: two test rows in the tracking menu. Row A keeps Blizzard's menu font, row B gets
-- ARIALN through an element initializer. Shows whether Turkish renders there and whether a
-- per-entry font override fixes it (V27 showed FRIZQT lacks ğ ş İ).
--
-- Menu rows are built by Blizzard's Compositor (Blizzard_Menu/Compositor.lua), which lists
-- FontString:SetFont in fontStringDisallowedFunctions: the call silently does nothing. Round 1
-- used SetFont, so row B never changed. SetFontObject is allowed (Blizzard's own menu guide uses
-- it), and the compositor resets the font object when a row is released, so nothing leaks.
local menuTest = false
local TR_SAMPLE = "Sınıf eğitmeni · Yiyecek & İçecek · Şaman · İki El Kılıç"

local menuFont
local function getMenuFont(fontString)
  if not menuFont then
    local _, size, flags = fontString:GetFont()
    menuFont = CreateFont("CraftBuddyProbeMenuFont")
    menuFont:CopyFontObject(GameFontHighlight)
    menuFont:SetFont("Fonts\\ARIALN.TTF", (size or 12) + 1, flags or "")
  end
  return menuFont
end

local function useTurkishFont(button)
  local fs = button.fontString
  local rec = { method = "SetFontObject", hasFontString = fs ~= nil }
  CraftBuddyProbeDB.menuTest = rec
  if not fs then return end
  rec.fontBefore = safe((fs:GetFont()))
  fs:SetFontObject(getMenuFont(fs))
  -- The menu measures row width after all initializers, so fit the text to the new font.
  fs:SetTextToFit(fs:GetText())
  rec.fontAfter = safe((fs:GetFont()))
end

local function addMenuTestRows(root)
  root:CreateDivider()
  root:CreateTitle("CraftBuddyProbe")
  local noop = function() end
  root:CreateCheckbox("A " .. TR_SAMPLE, function() return false end, noop)
  local b = root:CreateCheckbox("B " .. TR_SAMPLE, function() return true end, noop)
  local hasAddInitializer = type(b) == "table" and type(b.AddInitializer) == "function"
  if hasAddInitializer then
    b:AddInitializer(function(button)
      local ok, err = pcall(useTurkishFont, button)
      if not ok then CraftBuddyProbeDB.menuTest = { method = "SetFontObject", err = tostring(err) } end
    end)
  else
    CraftBuddyProbeDB.menuTest = { hasAddInitializer = false }
  end
end

-- Menu tag detection: logs which candidate tag fires when a menu opens.
local function hookMenuTags()
  if not (Menu and Menu.ModifyMenu) then return end
  for _, tag in ipairs(MENU_TAG_CANDIDATES) do
    pcall(Menu.ModifyMenu, tag, function(_, root)
      CraftBuddyProbeDB.menuTags = CraftBuddyProbeDB.menuTags or {}
      if not CraftBuddyProbeDB.menuTags[tag] then P("menu tag fired: " .. tag) end
      CraftBuddyProbeDB.menuTags[tag] = date("%Y-%m-%d %H:%M:%S")
      if menuTest and tag == "MENU_MINIMAP_TRACKING" and root then
        local ok, err = pcall(addMenuTestRows, root)
        if not ok then P("menu test failed: " .. tostring(err)) end
      end
    end)
  end
end

-- Records NPC interactions (merchant / trainer / gossip).
-- GOSSIP_SHOW fired 17 times in one second for one Spirit Healer (round 1), so repeats of the same
-- event and NPC within 2 seconds are skipped.
local lastInteractionKey, lastInteractionTime
local function recordInteraction(event, interactionType)
  if InCombatLockdown() then return end
  local guid = UnitGUID("npc")
  local key = event .. "|" .. tostring(interactionType) .. "|" .. tostring(safe(guid))
  if key == lastInteractionKey and GetTime() - lastInteractionTime < 2 then return end
  lastInteractionKey, lastInteractionTime = key, GetTime()
  local rec = { event = event, interactionType = safe(interactionType), time = date("%Y-%m-%d %H:%M:%S"), position = playerPosition() }
  rec.guid = safe(guid)
  if guid and not isSecret(guid) then
    local unitType, _, _, _, _, npcID = strsplit("-", guid)
    rec.unitType, rec.npcID = unitType, tonumber(npcID)
  end
  rec.name = safe(UnitName("npc"))
  if C_TooltipInfo and C_TooltipInfo.GetUnit then
    local ok, data = pcall(C_TooltipInfo.GetUnit, "npc")
    if ok and data and data.lines then
      rec.tooltip = {}
      for i, line in ipairs(data.lines) do rec.tooltip[i] = safe(line.leftText) end
    end
  end
  local types = Enum and Enum.PlayerInteractionType or {}
  local isMerchant = event == "MERCHANT_SHOW" or (interactionType ~= nil and interactionType == types.Merchant)
  local isTrainer = event == "TRAINER_SHOW" or (interactionType ~= nil and interactionType == types.Trainer)
  if isMerchant then
    rec.canRepair = try(CanMerchantRepair)
    rec.items = {}
    local n = GetMerchantNumItems and GetMerchantNumItems() or 0
    for i = 1, math.min(n, 30) do
      local id = GetMerchantItemID and GetMerchantItemID(i)
      local item = { index = i, id = safe(id) }
      if id and C_Item and C_Item.GetItemInfoInstant then
        local _, itemType, itemSubType, _, _, classID, subClassID = C_Item.GetItemInfoInstant(id)
        item.type, item.subType, item.classID, item.subClassID = safe(itemType), safe(itemSubType), safe(classID), safe(subClassID)
      end
      rec.items[#rec.items + 1] = item
    end
  elseif isTrainer then
    -- Round 1: GetNumTrainerServices() gave 0 services at TRAINER_SHOW for Hanashi and Mirket.
    -- Record the raw count now and read the list again shortly after (rec is stored by reference).
    local function readServices()
      local services = {}
      local n = GetNumTrainerServices and GetNumTrainerServices()
      for i = 1, math.min(tonumber(n) or 0, 60) do
        services[#services + 1] = try(GetTrainerServiceInfo, i)
      end
      return safe(n), services
    end
    rec.numServicesAtShow, rec.services = readServices()
    rec.isTradeskillTrainer = try(IsTradeskillTrainer)
    C_Timer.After(0.5, function()
      rec.numServicesLater, rec.servicesLater = readServices()
    end)
  end
  CraftBuddyProbeDB.interactions = CraftBuddyProbeDB.interactions or {}
  table.insert(CraftBuddyProbeDB.interactions, rec)
  P(("recorded %s: %s (%s)"):format(event, tostring(rec.name), tostring(rec.npcID)))
end

local axisStart
local function axisTest()
  local pos = playerPosition()
  if not pos.wx then P("no world position available here") return end
  if not axisStart then
    axisStart = pos
    P("axis start saved. Walk ~30 yards straight NORTH (map up), then /nprobe axis again.")
    return
  end
  local result = {
    dWX = pos.wx - axisStart.wx, dWY = pos.wy - axisStart.wy,
    dMapX = (pos.x or 0) - (axisStart.x or 0), dMapY = (pos.y or 0) - (axisStart.y or 0),
    facingStart = axisStart.facing, facingEnd = pos.facing,
  }
  CraftBuddyProbeDB.axis = result
  P(("walked north: dWX=%.1f dWY=%.1f | map dX=%.4f dY=%.4f"):format(result.dWX, result.dWY, result.dMapX, result.dMapY))
  P("Expected for WoW convention: dWX > 0 (X = north) and dMapY < 0 (map y grows south).")
  axisStart = nil
end

local fontFrame
local function fontTest()
  if fontFrame then fontFrame:SetShown(not fontFrame:IsShown()) return end
  local f = CreateFrame("Frame", "CraftBuddyProbeFontFrame", UIParent, "BackdropTemplate")
  f:SetSize(560, 190)
  f:SetPoint("CENTER")
  f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  f:SetBackdropColor(0.06, 0.07, 0.08, 0.96)
  f:SetBackdropBorderColor(1, 1, 1, 0.12)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  local sample = "ğüşıöç ĞÜŞİÖÇ · Silah eğitmeni · Yiyecek & İçecek · Meslek eğitmeni"
  local fonts = {
    { "Fonts\\FRIZQT__.TTF", "FRIZQT__" },
    { "Fonts\\ARIALN.TTF", "ARIALN" },
    { "Fonts\\skurri.ttf", "skurri" },
    { "Fonts\\MORPHEUS.TTF", "MORPHEUS" },
  }
  for i, def in ipairs(fonts) do
    -- Start from a valid font object so SetText never fails when a font file is missing.
    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    local ok = fs:SetFont(def[1], 14, "")
    fs:SetPoint("TOPLEFT", 16, -16 - (i - 1) * 36)
    fs:SetTextColor(0.93, 0.93, 0.95)
    fs:SetText(def[2] .. (ok and "" or " (load failed)") .. ":  " .. sample)
  end
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  fontFrame = f
  P("font test shown. Look for missing glyphs (boxes or '?'). Screenshot it for the repo.")
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
-- Unknown events raise on RegisterEvent, so the result tells whether the event exists (V23).
-- PLAYER_INTERACTION_MANAGER_FRAME_SHOW is the modern catch-all; arg1 is Enum.PlayerInteractionType.
local INTERACTION_EVENTS = { "MERCHANT_SHOW", "TRAINER_SHOW", "GOSSIP_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" }
local isInteractionEvent, eventRegistration = {}, {}
for _, ev in ipairs(INTERACTION_EVENTS) do
  local ok, err = pcall(frame.RegisterEvent, frame, ev)
  eventRegistration[ev] = ok or tostring(err)
  isInteractionEvent[ev] = true
end
frame:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
    CraftBuddyProbeDB = CraftBuddyProbeDB or {}
    CraftBuddyProbeDB.reports = CraftBuddyProbeDB.reports or {}
    CraftBuddyProbeDB.eventRegistration = eventRegistration
  elseif event == "PLAYER_LOGIN" then
    hookMenuTags()
    P("loaded. Type /nprobe in a capital city (out of combat).")
  elseif isInteractionEvent[event] then
    local interactionType = event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and arg1 or nil
    local ok, err = pcall(recordInteraction, event, interactionType)
    if not ok then P("interaction record failed: " .. tostring(err)) end
  end
end)

handler = function(msg)
  CraftBuddyProbeDB = CraftBuddyProbeDB or {}
  CraftBuddyProbeDB.reports = CraftBuddyProbeDB.reports or {}
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  if msg == "axis" then axisTest()
  elseif msg == "font" then fontTest()
  elseif msg == "menu" then
    menuTest = not menuTest
    if menuTest then
      P("menu test ON: open the tracking (binoculars) menu and screenshot rows A and B (B should show ğ ş İ). Then /nprobe menu and /reload.")
    else
      P("menu test OFF. /reload to write the result (CraftBuddyProbeDB.menuTest) to disk.")
    end
  elseif msg == "clear" then CraftBuddyProbeDB = { reports = {} } P("cleared")
  else
    if InCombatLockdown() then P("leave combat first") return end
    local ok, r = pcall(buildReport, msg ~= "" and msg or GetZoneText())
    if not ok then P("report failed: " .. tostring(r)) return end
    table.insert(CraftBuddyProbeDB.reports, r)
    summarize(r)
  end
end
