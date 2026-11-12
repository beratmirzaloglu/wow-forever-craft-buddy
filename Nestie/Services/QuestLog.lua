-- The player's quest log (docs/15-FEATURE-QUESTS.md §Çalışma anı): which quests are in it, whether
-- each is complete, and its objectives in the client's order with their counts.
--
--   QuestLog:Acquire(owner) / Release(owner)   -- listens to the log only while someone needs it
--   QuestLog:Get()                              -- { [questID] = { complete, objectives = {
--                                               --   { type, finished, have, need } } } }
--
-- A burst of log events makes one read DELAY seconds later; then NESTIE_QUESTLOG_CHANGED.
local ADDON_NAME, ns = ...

local Compat, Util, Bus, Events = ns.Compat, ns.Util, ns.Bus, ns.Events
local ipairs, next = ipairs, next

local QuestLog = {}
ns.Services.QuestLog = QuestLog

local OWNER = "QuestLog"
QuestLog.DELAY = 0.2
QuestLog.EVENTS = { "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD" }

local snapshot = {}
local users = {}
local pending = false

function QuestLog:Get()
  return snapshot
end

-- Reads the log now and tells the listeners.
function QuestLog:Read()
  pending = false
  local log = {}
  for _, q in ipairs(Compat.GetQuestLogQuests()) do
    log[q.questID] = { complete = q.complete, objectives = Compat.GetQuestObjectives(q.questID) }
  end
  snapshot = log
  Bus:Send("NESTIE_QUESTLOG_CHANGED", log)
end

local function schedule()
  if pending then return end
  pending = true
  C_Timer.After(QuestLog.DELAY, function()
    if pending and next(users) then Util.SafeCallAs("questlog:read", QuestLog.Read, QuestLog) end
  end)
end

function QuestLog:Acquire(owner)
  local first = next(users) == nil
  users[owner] = true
  if not first then return end
  for _, event in ipairs(QuestLog.EVENTS) do Events:On(event, schedule, OWNER) end
  Events:OnUnit("UNIT_QUEST_LOG_CHANGED", "player", schedule, OWNER)
  self:Read()
end

function QuestLog:Release(owner)
  users[owner] = nil
  if next(users) ~= nil then return end
  Events:OffAll(OWNER)
  pending = false
  snapshot = {}
end

function QuestLog:IsLive()
  return next(users) ~= nil
end
