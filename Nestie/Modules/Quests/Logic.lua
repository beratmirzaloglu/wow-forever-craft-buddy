-- Pure rules of the Quests module (docs/15-FEATURE-QUESTS.md "Saf mantık"): which quest to pick at a
-- quest giver, what to do in the quest window, and when a reward is the player's choice. No WoW API:
-- every input is a parameter (tests/quests_spec.lua).
local ADDON_NAME, ns = ...

local ipairs, type, tonumber = ipairs, type, tonumber

ns.Modules.Quests = ns.Modules.Quests or {}
local Logic = {}
ns.Modules.Quests.Logic = Logic

-- Quest lists come from Compat.GetGossipQuests / GetGreetingQuests: { key, isComplete, isTrivial,
-- isIgnored, … } in window order. picked: keys already selected during this interaction, so a quest
-- that cannot be taken (or a reward the player backed out of) is not selected again and again.

-- The first finished quest to hand in, or nil.
function Logic.PickTurnIn(quests, picked)
  for _, q in ipairs(quests) do
    if q.isComplete and not picked[q.key] then return q end
  end
  return nil
end

-- The first quest to accept, or nil. opts = { skipTrivial, logFull }
function Logic.PickAccept(quests, opts, picked)
  if opts.logFull then return nil end
  for _, q in ipairs(quests) do
    if not picked[q.key] and not q.isIgnored and not (opts.skipTrivial and q.isTrivial) then return q end
  end
  return nil
end

-- QUEST_DETAIL: "accept" | "acknowledge" | nil, why.
--   offer = Compat.GetQuestOffer(): { fromPlayer, autoAccepted, trivial }
--   opts = { shared, skipTrivial, logFull }
-- A quest the client already accepted (autoAccepted) is only acknowledged, whatever the options:
-- it is in the log either way.
function Logic.AcceptAction(offer, opts)
  if offer.autoAccepted then return "acknowledge" end
  if offer.fromPlayer and not opts.shared then return nil, "shared" end
  if opts.logFull then return nil, "full" end
  if opts.skipTrivial and offer.trivial then return nil, "trivial" end
  return "accept"
end

-- QUEST_PROGRESS: "complete" | nil, why.   progress = { completable, money }; opts = { payGold }
function Logic.CompleteAction(progress, opts)
  if not progress.completable then return nil, "items" end
  if (progress.money or 0) > 0 and not opts.payGold then return nil, "gold" end
  return "complete"
end

---------------------------------------------------------------------------
-- Nameplate quest marks (15 §Nameplate görev işareti, ADR-021)
---------------------------------------------------------------------------

Logic.KILL, Logic.LOOT = 1, 2

-- An NPC's quest targets from Data/Quests/Generated.lua: "783a 7A" -> { { 783, KILL, 1 }, { 7, LOOT, 1 } }
-- (a…z: the 1st…26th kill objective, A…Z: the 1st…26th item objective; tools/build-data/questtargets.lua).
function Logic.UnpackTargets(packed)
  local out = {}
  if type(packed) ~= "string" then return out end
  for questID, objective in packed:gmatch("(%d+)(%a)") do
    local byte = objective:byte()
    local kill = byte >= 97
    out[#out + 1] = { tonumber(questID), kill and Logic.KILL or Logic.LOOT, byte - (kill and 96 or 64) }
  end
  return out
end

local OBJECTIVE_TYPE = { [1] = "monster", [2] = "item" }

-- The mark an NPC gets, or nil.
--   targets = Logic.UnpackTargets(…) for the NPC (already filtered by the kinds switched on)
--   log     = Services.QuestLog:Get(): { [questID] = { complete, objectives = { { type, finished, have, need } } } }
-- -> { kind = "kill" | "loot", remaining = n | nil }
-- A target counts while its quest is in the log, not complete, and the objective is not finished:
-- the index-th objective of its type in the client's list. When the client lists fewer objectives
-- of that type than the data (V49), any unfinished one of the type counts and the number is left
-- out. Kill wins over loot; the numbers left of every counting objective of the kind add up.
function Logic.MarkerFor(targets, log)
  local found = {}
  for _, t in ipairs(targets) do
    local quest = log[t[1]]
    if quest and not quest.complete then
      local wanted, seen, objective, anyOpen = OBJECTIVE_TYPE[t[2]], 0, nil, false
      for _, o in ipairs(quest.objectives or {}) do
        if o.type == wanted then
          seen = seen + 1
          if seen == t[3] then objective = o end
          if not o.finished then anyOpen = true end
        end
      end
      local mark = found[t[2]] or { remaining = 0 }
      if objective then
        if not objective.finished then
          found[t[2]] = mark
          if mark.remaining and objective.need and objective.have then
            mark.remaining = mark.remaining + (objective.need - objective.have)
          else
            mark.remaining = nil
          end
        end
      elseif anyOpen then
        found[t[2]] = mark
        mark.remaining = nil
      end
    end
  end
  local kind = found[Logic.KILL] and Logic.KILL or (found[Logic.LOOT] and Logic.LOOT)
  if not kind then return nil end
  local remaining = found[kind].remaining
  return { kind = kind == Logic.KILL and "kill" or "loot", remaining = remaining and remaining > 0 and remaining or nil }
end

-- QUEST_COMPLETE: "take", choice | "choose". With two or more rewards to choose from the window
-- stays open and the player picks (ADR-022); one reward is not a choice.
function Logic.RewardAction(numChoices)
  numChoices = numChoices or 0
  if numChoices > 1 then return "choose" end
  return "take", numChoices == 1 and 1 or 0
end

-- The reward choice worth most at a vendor (P14-6): choices = { { price, count } } in button order,
-- price nil while the item is not cached. -> index or nil, pending (a price is still missing). Only
-- with two or more choices: a single reward is no choice. A tie, or nothing worth a copper, marks none.
function Logic.MostValuable(choices)
  if type(choices) ~= "table" or #choices < 2 then return nil, false end
  local best, bestValue, tie, pending = nil, 0, false, false
  for i, c in ipairs(choices) do
    if c.price == nil then
      pending = true
    else
      local value = c.price * (tonumber(c.count) or 1)
      if value > bestValue then
        best, bestValue, tie = i, value, false
      elseif value == bestValue and value > 0 then
        tie = true
      end
    end
  end
  if tie then best = nil end
  return best, pending
end
