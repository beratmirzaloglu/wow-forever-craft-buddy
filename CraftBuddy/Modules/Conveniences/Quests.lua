-- Quest automation (docs/13-FEATURE-CONVENIENCES.md §Görevler, user request 2026-11-22: "bring back auto accept and
-- auto turn in quests", ADR-093). Each starts off (ADR-044); only the switched-on ones listen; none in safe mode, and
-- nothing while Shift is held (the vendor rule: Shift skips CraftBuddy).
--   accept   GOSSIP_SHOW / QUEST_GREETING  picks the NPC's next available quest (not one the player ignores)
--            QUEST_DETAIL                  accepts it (an auto-accept quest is acknowledged)
--   turn in  GOSSIP_SHOW / QUEST_GREETING  picks a completed quest first
--            QUEST_PROGRESS                completes it when the items are there
--            QUEST_COMPLETE                takes the reward when there is no choice; with a choice the player picks
--                                          (the best reward glows, Rewards.lua)
-- The calls are the ones the game's own buttons make (Forever's GossipFrameShared / QuestFrame: C_GossipInfo
-- .SelectAvailableQuest, SelectActiveQuest, AcceptQuest, CompleteQuest, GetQuestReward), through Compat.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, type = ipairs, type

local Conveniences = ns.Modules.Conveniences
local Logic = Conveniences.Logic

local Quests = {}
Conveniences.Quests = Quests

local OWNER = "Conveniences.Quests"
local running = false

local function M() return Conveniences.Module end
local function on(key) return M():Settings()[key].enabled == true end

local function say(key)
  if M():Settings().summary == false then return end
  local title = Compat.GetQuestTitle()
  if title then Util.Print(L:F(key, { name = title })) end
end

-- The NPC's quest list (gossip or the old quest greeting): a completed one to turn in first, else one to accept.
local function pick(list)
  if on("questTurnIn") then
    local q = Logic.QuestToTurnIn(list.active)
    if q then return list.selectActive(q) end
  end
  if on("questAccept") then
    local q = Logic.QuestToAccept(list.available)
    if q then return list.selectAvailable(q) end
  end
end

local function onGossip()
  if Compat.IsShiftKeyDown() then return end
  pick(Compat.GetGossipQuests())
end

local function onGreeting()
  if Compat.IsShiftKeyDown() then return end
  pick(Compat.GetGreetingQuests())
end

local function onDetail()
  if Compat.IsShiftKeyDown() or not on("questAccept") then return end
  if Compat.AcceptOfferedQuest() then say("QUEST_AUTO_ACCEPTED") end
end

local function onProgress()
  if Compat.IsShiftKeyDown() or not on("questTurnIn") then return end
  Compat.CompleteOfferedQuest()
end

local function onComplete()
  if Compat.IsShiftKeyDown() or not on("questTurnIn") then return end
  local choices = Compat.GetQuestChoiceCount()
  if choices > 1 then return end -- the player picks; the best one glows
  local title = Compat.GetQuestTitle()
  if Compat.TakeQuestReward(choices == 1 and 1 or nil) and title and M():Settings().summary ~= false then
    Util.Print(L:F("QUEST_AUTO_TURNED_IN", { name = title }))
  end
end

-- Listens while one of the two is on, or not at all.
function Quests:Refresh()
  self:Stop()
  local m = M()
  if not (m and m:IsEnabled()) or ns.Integrations:IsSafeMode() then return end
  if not (on("questAccept") or on("questTurnIn")) then return end
  local function hear(event, fn)
    ns.Events:On(event, function(...) Util.SafeCallAs("conveniences:quests", fn, ...) end, OWNER)
  end
  hear("GOSSIP_SHOW", onGossip)
  hear("QUEST_GREETING", onGreeting)
  if on("questAccept") then hear("QUEST_DETAIL", onDetail) end
  if on("questTurnIn") then
    hear("QUEST_PROGRESS", onProgress)
    hear("QUEST_COMPLETE", onComplete)
  end
  running = true
end

function Quests:Stop()
  if not running then return end
  running = false
  ns.Events:OffAll(OWNER)
end

function Quests:IsRunning()
  return running
end
