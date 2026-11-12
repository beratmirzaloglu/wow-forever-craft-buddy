-- Quests module (docs/15-FEATURE-QUESTS.md): what Nestie does for the player at quest givers, each
-- feature switched on by the player: auto-accept and auto turn-in. Every feature starts off and a
-- reward is never chosen for the player (ADR-022).
--
-- Gossip and old-style greeting windows: finished quests are handed in first, then quests are
-- accepted, one selection per event (the giver shows the window again after each quest). The quest
-- window: QUEST_DETAIL accepts, QUEST_PROGRESS completes, QUEST_COMPLETE takes the reward when
-- there is nothing to choose. Nothing happens in safe mode or while Shift is held. The quest and
-- gossip frames are never read or changed: only the public quest calls (Compat).
-- Also here: /nestie debug quests (V47–V49).
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, type, tonumber, table_concat = ipairs, type, tonumber, table.concat

ns.Modules.Quests = ns.Modules.Quests or {}
local Quests = ns.Modules.Quests
local Logic = Quests.Logic

local M = ns.ModuleManager:Register("Quests", {
  order = 30,
  titleKey = "MODULE_QUESTS_TITLE",
  navKey = "MODULE_QUESTS_NAV",
  descKey = "MODULE_QUESTS_DESC",
  icon = "Interface\\GossipFrame\\AvailableQuestIcon",
  navIcon = "quest",
  group = "character",
  defaults = {
    accept = { enabled = false, skipTrivial = true, shared = false, escort = false },
    turnIn = { enabled = false, payGold = false },
    nameplates = { enabled = false, kill = true, loot = true, count = true, position = "left", size = 16, offset = 8, -- Marks.lua
      tint = false }, -- an orange health bar on Blizzard's nameplates (ADR-024)
    rewards = { value = true }, -- a coin on the reward choice that sells for most (Rewards.lua, P14-6)
  },
})
Quests.Module = M

M.PICK_MEMORY = 30 -- seconds a selected quest is remembered at the same quest giver

-- Addons that can accept or hand in quests too (12 §4). Only their being loaded is read.
-- plates: draws the nameplates itself, so Nestie's tint does not reach them (ADR-024).
Quests.OTHER_ADDONS = {
  { name = "Questie", folder = "Questie", automation = true, nameplates = true },
  { name = "Leatrix Plus", folder = "Leatrix_Plus", automation = true },
  { name = "AutoTurnIn", folder = "AutoTurnIn", automation = true },
  { name = "QuickQuest", folder = "QuickQuest", automation = true },
  { name = "EllesmereUI Nameplates", folder = "EllesmereUINameplates", plates = true },
  { name = "Plater", folder = "Plater", plates = true },
  { name = "Platynator", folder = "Platynator", plates = true },
  { name = "KuiNameplates", folder = "Kui_Nameplates", plates = true },
  { name = "Threat Plates", folder = "TidyPlates_ThreatPlates", plates = true },
  { name = "EllesmereUI Forever Essentials", folder = "EllesmereUIForeverEssentials", rewards = true },
}

-- Names of the loaded addons that can do a feature too ("automation" | "nameplates" | "plates" | "rewards"),
-- in list order.
function M:OtherAddons(feature)
  local names = {}
  for _, addon in ipairs(Quests.OTHER_ADDONS) do
    if addon[feature] and Compat.IsAddOnLoaded(addon.folder) then names[#names + 1] = addon.name end
  end
  return names
end

-- Whether automation may act now: the feature on, not in safe mode, Shift not held.
local function allowed(feature)
  return M.db[feature].enabled == true and not ns.Integrations:IsSafeMode() and not Compat.IsShiftKeyDown()
end

local function logFull()
  local count, max = Compat.GetQuestLogCount()
  return count ~= nil and count >= max
end

---------------------------------------------------------------------------
-- Picked quests: per quest giver, forgotten PICK_MEMORY seconds after the last selection there.
---------------------------------------------------------------------------

local picked, pickedAt, pickedGiver = {}, nil, nil

local function pickedHere()
  local giver = Compat.UnitNpcID("npc") or Compat.UnitName("npc") or "?"
  local now = GetTime()
  if giver ~= pickedGiver or not pickedAt or now - pickedAt > M.PICK_MEMORY then
    picked, pickedGiver = {}, giver
  end
  pickedAt = now
  return picked
end

-- Selects one quest of a giver's window; true when something was selected.
--   select(kind, quest) does the client call for the window type.
local function pickFrom(available, active, select)
  local memory = pickedHere()
  if allowed("turnIn") then
    local q = Logic.PickTurnIn(active, memory)
    if q then
      memory[q.key] = true
      select("active", q)
      return true
    end
  end
  if allowed("accept") then
    local q = Logic.PickAccept(available, { skipTrivial = M.db.accept.skipTrivial, logFull = logFull() }, memory)
    if q then
      memory[q.key] = true
      select("available", q)
      return true
    end
  end
  return false
end

local function onGossip()
  local available, active = Compat.GetGossipQuests()
  pickFrom(available, active, function(kind, q) Compat.SelectGossipQuest(kind, q.questID) end)
end

local function onGreeting()
  local available, active = Compat.GetGreetingQuests()
  pickFrom(available, active, function(kind, q) Compat.SelectGreetingQuest(kind, q.index) end)
end

local function onDetail()
  if not allowed("accept") then return end
  local a = M.db.accept
  local action = Logic.AcceptAction(Compat.GetQuestOffer(), { shared = a.shared, skipTrivial = a.skipTrivial, logFull = logFull() })
  if action then Compat.QuestAction(action) end
end

local function onAcceptConfirm()
  if allowed("accept") and M.db.accept.escort then Compat.QuestAction("confirm") end
end

local function onProgress()
  if not allowed("turnIn") then return end
  if Logic.CompleteAction(Compat.GetQuestProgress(), { payGold = M.db.turnIn.payGold }) then
    Compat.QuestAction("complete")
  end
end

local function onComplete()
  if not allowed("turnIn") then return end
  local action, choice = Logic.RewardAction(Compat.GetQuestChoiceCount())
  if action == "take" then Compat.QuestAction("reward", choice) end
end

function M:OnEnable()
  local Features = ns.Services.Features -- Overview and the presets (P23-13)
  Features:RegisterPath({ id = "quests.accept", owner = self.name, order = 1, labelKey = "QUESTS_ACCEPT_TITLE",
    descKey = "QUESTS_ACCEPT_DESC", icon = "quest", page = self.name }, "modules.Quests.accept.enabled")
  Features:RegisterPath({ id = "quests.turnin", owner = self.name, order = 2, labelKey = "QUESTS_TURNIN_TITLE",
    descKey = "QUESTS_TURNIN_DESC", icon = "check", page = self.name }, "modules.Quests.turnIn.enabled")
  Features:RegisterPath({ id = "quests.nameplates", owner = self.name, order = 3, labelKey = "QUESTS_NAMEPLATES_TITLE",
    descKey = "QUESTS_NAMEPLATES_DESC", icon = "target", page = self.name }, "modules.Quests.nameplates.enabled")
  self:On("GOSSIP_SHOW", onGossip)
  self:On("QUEST_GREETING", onGreeting)
  self:On("QUEST_DETAIL", onDetail)
  self:On("QUEST_ACCEPT_CONFIRM", onAcceptConfirm)
  self:On("QUEST_PROGRESS", onProgress)
  self:On("QUEST_COMPLETE", onComplete)
  -- Nameplate quest marks (Marks.lua) and the reward mark (Rewards.lua) follow their settings and
  -- safe mode.
  local refreshMarks = function() Quests.Marks:Refresh() end
  local refreshRewards = function() Quests.Rewards:Refresh() end
  self:Listen("NESTIE_SETTINGS_CHANGED", function(path)
    if type(path) ~= "string" then return end
    if path:find("modules.Quests.nameplates", 1, true) == 1 then refreshMarks() end
    if path:find("modules.Quests.rewards", 1, true) == 1 then refreshRewards() end
  end)
  self:Listen("NESTIE_SAFE_MODE_CHANGED", function()
    refreshMarks()
    refreshRewards()
  end)
  refreshMarks()
  refreshRewards()
end

function M:OnDisable()
  Quests.Marks:Stop()
  Quests.Rewards:Refresh()
end

---------------------------------------------------------------------------
-- /nestie debug quests (V47–V49, docs/09-TESTING.md §0 9x)
---------------------------------------------------------------------------

-- Client APIs the module relies on, in the order the debug line lists them.
Quests.DEBUG_APIS = {
  "C_GossipInfo.GetAvailableQuests", "C_GossipInfo.GetActiveQuests", "C_GossipInfo.SelectAvailableQuest",
  "C_GossipInfo.SelectActiveQuest", "GetAvailableQuestInfo", "GetActiveTitle", "AcceptQuest",
  "QuestGetAutoAccept", "AcknowledgeAutoAcceptQuest", "ConfirmAcceptQuest", "IsQuestCompletable",
  "CompleteQuest", "GetQuestMoneyToGet", "GetNumQuestChoices", "GetQuestReward",
  "C_QuestLog.GetNumQuestLogEntries", "C_QuestLog.GetMaxNumQuestsCanAccept", "C_QuestLog.IsQuestTrivial",
  "C_QuestLog.GetInfo", "C_QuestLog.GetQuestObjectives", "C_QuestLog.UnitIsRelatedToActiveQuest",
}

local function onOff(value)
  return value and L.TRACK_STATE_ON or L.TRACK_STATE_OFF
end

local function apiLists()
  local found, missing = {}, {}
  for _, path in ipairs(Quests.DEBUG_APIS) do
    local list = Compat.Resolve(path) ~= nil and found or missing
    list[#list + 1] = path
  end
  local none = L.DEBUG_VALUE_NONE
  return #found > 0 and table_concat(found, L.LIST_COMMA) or none,
    #missing > 0 and table_concat(missing, L.LIST_COMMA) or none
end

-- /nestie debug quests <npcID>: what the data says about one NPC and the mark it gets now (V49).
local function debugNpc(npcID)
  local targets = Logic.UnpackTargets(ns.Data.QuestTargets and ns.Data.QuestTargets[npcID])
  if #targets == 0 then return Util.Print(L:F("DEBUG_QUESTS_NO_TARGETS", { npc = npcID })) end
  local parts = {}
  for i, t in ipairs(targets) do
    parts[i] = L:F(t[2] == Logic.KILL and "DEBUG_QUESTS_TARGET_KILL" or "DEBUG_QUESTS_TARGET_LOOT", { quest = t[1], index = t[3] })
  end
  Util.Print(L:F("DEBUG_QUESTS_TARGETS", { npc = npcID, list = table_concat(parts, L.LIST_COMMA) }))
  local live = ns.Services.QuestLog:IsLive()
  if not live then ns.Services.QuestLog:Read() end -- a fresh look even while the marks are off
  local mark = Logic.MarkerFor(targets, ns.Services.QuestLog:Get())
  Util.Print(L:F("DEBUG_QUESTS_MARK", {
    mark = mark and L["QUESTS_MARK_KIND_" .. mark.kind:upper()] or L.DEBUG_VALUE_NONE,
    left = mark and mark.remaining or L.DEBUG_VALUE_UNKNOWN,
  }))
end

ns.Slash:RegisterDebug("quests", function(arg)
  local npcID = tonumber(arg or "")
  if npcID then return debugNpc(npcID) end
  local count, max = Compat.GetQuestLogCount()
  Util.Print(L:F("DEBUG_QUESTS_LOG", { count = count or L.DEBUG_VALUE_UNKNOWN, max = max }))
  local db = M.db
  Util.Print(L:F("DEBUG_QUESTS_SETTINGS", {
    module = onOff(M:IsEnabled()), accept = onOff(db.accept.enabled), turnIn = onOff(db.turnIn.enabled),
    marks = onOff(db.nameplates.enabled), shown = ns.UI.NameplateMarkers:Count(),
  }))
  local available, active = Compat.GetGossipQuests()
  if #available + #active == 0 then available, active = Compat.GetGreetingQuests() end
  if #available + #active > 0 then
    local complete = 0
    for _, q in ipairs(active) do
      if q.isComplete then complete = complete + 1 end
    end
    Util.Print(L:F("DEBUG_QUESTS_GIVER", { available = #available, active = #active, complete = complete }))
  else
    Util.Print(L.DEBUG_QUESTS_NO_GIVER)
  end
  local found, missing = apiLists()
  Util.Print(L:F("DEBUG_COMPAT_AVAILABLE", { list = found }))
  Util.Print(L:F("DEBUG_COMPAT_MISSING", { list = missing }))
end)
