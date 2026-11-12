-- Modules/Quests (P12-4, docs/15-FEATURE-QUESTS.md): the pure rules for picking quests, accepting,
-- completing and rewards, then the module against a fake quest giver: gossip and greeting windows,
-- turn-ins before accepts, the reward choice left to the player, shared quests, a full log, Shift,
-- safe mode, the per-giver memory and /nestie debug quests.

local Logic
do
  local env = T.WoW.NewEnv()
  Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.Quests.Logic
end

local function q(key, fields)
  local out = { key = key, questID = key }
  for k, v in pairs(fields or {}) do out[k] = v end
  return out
end

describe("Quests.Logic.PickTurnIn", function()
  it("hands in the first finished quest not picked yet", function()
    local active = { q(1), q(2, { isComplete = true }), q(3, { isComplete = true }) }
    expect(Logic.PickTurnIn(active, {}).key).toBe(2)
    expect(Logic.PickTurnIn(active, { [2] = true }).key).toBe(3)
    expect(Logic.PickTurnIn({ q(1) }, {})).toBeNil()
  end)
end)

describe("Quests.Logic.PickAccept", function()
  local opts = { skipTrivial = true }

  it("accepts in window order, skipping grey, ignored and picked quests", function()
    local available = { q(1, { isTrivial = true }), q(2, { isIgnored = true }), q(3), q(4) }
    expect(Logic.PickAccept(available, opts, {}).key).toBe(3)
    expect(Logic.PickAccept(available, opts, { [3] = true }).key).toBe(4)
    expect(Logic.PickAccept(available, { skipTrivial = false }, {}).key).toBe(1)
  end)

  it("accepts nothing while the log is full", function()
    expect(Logic.PickAccept({ q(1) }, { logFull = true }, {})).toBeNil()
  end)
end)

describe("Quests.Logic.AcceptAction", function()
  local opts = { shared = false, skipTrivial = true, logFull = false }

  it("accepts a quest from a quest giver", function()
    expect(Logic.AcceptAction({}, opts)).toBe("accept")
  end)

  it("only acknowledges a quest the client accepted already", function()
    expect(Logic.AcceptAction({ autoAccepted = true, fromPlayer = true }, { logFull = true })).toBe("acknowledge")
  end)

  it("leaves shared, grey and log-full offers to the player", function()
    expect({ Logic.AcceptAction({ fromPlayer = true }, opts) }).toEqual({ nil, "shared" })
    expect(Logic.AcceptAction({ fromPlayer = true }, { shared = true })).toBe("accept")
    expect({ Logic.AcceptAction({ trivial = true }, opts) }).toEqual({ nil, "trivial" })
    expect({ Logic.AcceptAction({}, { logFull = true }) }).toEqual({ nil, "full" })
  end)
end)

describe("Quests.Logic.CompleteAction", function()
  it("completes when the quest can be completed, gold only when allowed", function()
    expect(Logic.CompleteAction({ completable = true, money = 0 }, {})).toBe("complete")
    expect({ Logic.CompleteAction({ completable = false }, {}) }).toEqual({ nil, "items" })
    expect({ Logic.CompleteAction({ completable = true, money = 500 }, {}) }).toEqual({ nil, "gold" })
    expect(Logic.CompleteAction({ completable = true, money = 500 }, { payGold = true })).toBe("complete")
  end)
end)

describe("Quests.Logic.RewardAction", function()
  it("takes the only reward and leaves a real choice to the player", function()
    expect({ Logic.RewardAction(0) }).toEqual({ "take", 0 })
    expect({ Logic.RewardAction(1) }).toEqual({ "take", 1 })
    expect({ Logic.RewardAction(3) }).toEqual({ "choose" })
    expect({ Logic.RewardAction(nil) }).toEqual({ "take", 0 })
  end)
end)

---------------------------------------------------------------------------
-- The module against a fake quest giver. The test plays the client: it fills the giver's window and
-- fires the events; the fake records every quest call Nestie makes.
---------------------------------------------------------------------------

-- opts: saved Quests settings; log = quests in the log (max 20).
local function giver(opts)
  opts = opts or {}
  local s = {
    gossip = { available = {}, active = {} }, greeting = { available = {}, active = {} },
    offer = { fromPlayer = false, autoAccepted = false }, progress = { completable = true, money = 0 },
    choices = 0, log = opts.log or 3, shift = false, calls = {}, npc = "Creature-0-1-0-1-4321-0",
  }
  local function call(name, ...)
    local args = { ... }
    s.calls[#s.calls + 1] = #args > 0 and (name .. " " .. table.concat(args, ",")) or name
  end
  local function info(list)
    local out = {}
    for _, id in ipairs(list) do
      local quest = type(id) == "table" and id or { questID = id }
      out[#out + 1] = { questID = quest.questID, title = "Quest " .. quest.questID, isComplete = quest.isComplete,
        isTrivial = quest.isTrivial, isIgnored = quest.isIgnored }
    end
    return out
  end
  local globals = {
    C_GossipInfo = {
      GetAvailableQuests = function() return info(s.gossip.available) end,
      GetActiveQuests = function() return info(s.gossip.active) end,
      SelectAvailableQuest = function(id) call("SelectAvailableQuest", id) end,
      SelectActiveQuest = function(id) call("SelectActiveQuest", id) end,
    },
    GetNumAvailableQuests = function() return #s.greeting.available end,
    GetAvailableTitle = function(i) return "Old " .. i end,
    GetAvailableQuestInfo = function(i)
      local quest = s.greeting.available[i]
      return quest.isTrivial, 0, false, false, quest.questID
    end,
    GetNumActiveQuests = function() return #s.greeting.active end,
    GetActiveTitle = function(i) return "Old active " .. i, s.greeting.active[i].isComplete end,
    GetActiveQuestID = function(i) return s.greeting.active[i].questID end,
    SelectAvailableQuest = function(i) call("SelectAvailableQuest#", i) end,
    SelectActiveQuest = function(i) call("SelectActiveQuest#", i) end,
    GetQuestID = function() return 77 end,
    UnitIsPlayer = function(unit) return unit == "questnpc" and s.offer.fromPlayer end,
    UnitGUID = function(unit) if unit == "npc" then return s.npc end end,
    QuestGetAutoAccept = function() return s.offer.autoAccepted end,
    AcceptQuest = function() call("AcceptQuest") end,
    AcknowledgeAutoAcceptQuest = function() call("AcknowledgeAutoAcceptQuest") end,
    ConfirmAcceptQuest = function() call("ConfirmAcceptQuest") end,
    StaticPopup_Hide = function(which) call("StaticPopup_Hide", which) end,
    IsQuestCompletable = function() return s.progress.completable end,
    GetQuestMoneyToGet = function() return s.progress.money end,
    CompleteQuest = function() call("CompleteQuest") end,
    GetNumQuestChoices = function() return s.choices end,
    GetQuestReward = function(choice) call("GetQuestReward", choice) end,
    C_QuestLog = { GetNumQuestLogEntries = function() return s.log + 2, s.log end },
    IsShiftKeyDown = function() return s.shift end,
  }
  local env, ctl = T.WoW.NewEnv({ globals = globals })
  env.NestieDB = { modules = { Quests = opts.saved } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "Nestie")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local t = { s = s, ns = ns, ctl = ctl, env = env, M = ns.ModuleManager:Get("Quests") }
  -- Fires an event and returns the calls Nestie made for it.
  function t.fire(event, ...)
    s.calls = {}
    ctl.Fire(event, ...)
    return s.calls
  end
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.NESTIE(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  return t
end

local ON = { accept = { enabled = true }, turnIn = { enabled = true } }

describe("Quests module", function()
  it("is a CHARACTER module that starts with every feature off", function()
    local t = giver()
    expect({ t.M:IsEnabled(), t.M.group, t.M.navKey, t.M.navIcon }).toEqual({ true, "character", "MODULE_QUESTS_NAV", "quest" })
    expect(t.env.NestieDB.modules.Quests).toEqual({
      enabled = true,
      accept = { enabled = false, skipTrivial = true, shared = false, escort = false },
      turnIn = { enabled = false, payGold = false },
      nameplates = { enabled = false, kill = true, loot = true, count = true, position = "left", size = 16, offset = 8, tint = false },
      rewards = { value = true }, -- a mark only: it chooses nothing (ADR-022)
    })
    t.s.gossip.available = { 11 }
    t.s.gossip.active = { { questID = 12, isComplete = true } }
    expect(t.fire("GOSSIP_SHOW")).toEqual({})
    expect(t.fire("QUEST_DETAIL")).toEqual({})
    expect(t.fire("QUEST_PROGRESS")).toEqual({})
    expect(t.fire("QUEST_COMPLETE")).toEqual({})
    expect(t.ctl.errors).toEqual({})
  end)

  it("hands in finished quests first, then accepts the rest one by one", function()
    local t = giver({ saved = ON })
    t.s.gossip.available = { { questID = 11, isTrivial = true }, 12, 13 }
    t.s.gossip.active = { 20, { questID = 21, isComplete = true } }
    expect(t.fire("GOSSIP_SHOW")).toEqual({ "SelectActiveQuest 21" })
    expect(t.fire("QUEST_PROGRESS")).toEqual({ "CompleteQuest" })
    expect(t.fire("QUEST_COMPLETE")).toEqual({ "GetQuestReward 0" })
    t.s.gossip.active = { 20 }
    expect(t.fire("GOSSIP_SHOW")).toEqual({ "SelectAvailableQuest 12" })
    expect(t.fire("QUEST_DETAIL")).toEqual({ "AcceptQuest" })
    t.s.gossip.available = { { questID = 11, isTrivial = true }, 13 }
    expect(t.fire("GOSSIP_SHOW")).toEqual({ "SelectAvailableQuest 13" })
    t.s.gossip.available = { { questID = 11, isTrivial = true } }
    expect(t.fire("GOSSIP_SHOW")).toEqual({})
  end)

  it("takes a single reward and leaves a real choice to the player", function()
    local t = giver({ saved = ON })
    t.s.choices = 1
    expect(t.fire("QUEST_COMPLETE")).toEqual({ "GetQuestReward 1" })
    t.s.choices = 3
    expect(t.fire("QUEST_COMPLETE")).toEqual({})
  end)

  it("leaves a quest window open when items are missing or the turn-in costs gold", function()
    local t = giver({ saved = ON })
    t.s.progress = { completable = false, money = 0 }
    expect(t.fire("QUEST_PROGRESS")).toEqual({})
    t.s.progress = { completable = true, money = 500 }
    expect(t.fire("QUEST_PROGRESS")).toEqual({})
    t.M.db.turnIn.payGold = true
    expect(t.fire("QUEST_PROGRESS")).toEqual({ "CompleteQuest" })
  end)

  it("does not select the same quest twice at one giver, but does after a while or elsewhere", function()
    local t = giver({ saved = ON })
    t.s.gossip.available = { 12 }
    expect(t.fire("GOSSIP_SHOW")).toEqual({ "SelectAvailableQuest 12" })
    expect(t.fire("GOSSIP_SHOW")).toEqual({}) -- it could not be taken: no loop
    t.s.npc = "Creature-0-1-0-1-9999-0"
    expect(t.fire("GOSSIP_SHOW")).toEqual({ "SelectAvailableQuest 12" })
    t.ctl.Advance(31)
    expect(t.fire("GOSSIP_SHOW")).toEqual({ "SelectAvailableQuest 12" })
  end)

  it("follows the old-style greeting window by index", function()
    local t = giver({ saved = ON })
    t.s.greeting.available = { { questID = 31, isTrivial = true }, { questID = 32 } }
    t.s.greeting.active = { { questID = 40, isComplete = true } }
    expect(t.fire("QUEST_GREETING")).toEqual({ "SelectActiveQuest# 1" })
    t.s.greeting.active = {}
    expect(t.fire("QUEST_GREETING")).toEqual({ "SelectAvailableQuest# 2" })
  end)

  it("acknowledges quests the client accepted, and leaves shared quests unless allowed", function()
    local t = giver({ saved = ON })
    t.s.offer = { autoAccepted = true }
    expect(t.fire("QUEST_DETAIL")).toEqual({ "AcknowledgeAutoAcceptQuest" })
    t.s.offer = { fromPlayer = true }
    expect(t.fire("QUEST_DETAIL")).toEqual({})
    t.M.db.accept.shared = true
    expect(t.fire("QUEST_DETAIL")).toEqual({ "AcceptQuest" })
  end)

  it("starts an escort only when allowed", function()
    local t = giver({ saved = ON })
    expect(t.fire("QUEST_ACCEPT_CONFIRM", "Ally", "Escort")).toEqual({})
    t.M.db.accept.escort = true
    expect(t.fire("QUEST_ACCEPT_CONFIRM", "Ally", "Escort")).toEqual({ "ConfirmAcceptQuest", "StaticPopup_Hide QUEST_ACCEPT" })
  end)

  it("accepts nothing while the log is full", function()
    local t = giver({ saved = ON, log = 20 })
    t.s.gossip.available = { 12 }
    expect(t.fire("GOSSIP_SHOW")).toEqual({})
    expect(t.fire("QUEST_DETAIL")).toEqual({})
  end)

  it("does nothing while Shift is held or in safe mode", function()
    local t = giver({ saved = ON })
    t.s.gossip.available = { 12 }
    t.s.shift = true
    expect(t.fire("GOSSIP_SHOW")).toEqual({})
    expect(t.fire("QUEST_COMPLETE")).toEqual({})
    t.s.shift = false
    t.ns.Integrations:SetSafeMode(true)
    expect(t.fire("GOSSIP_SHOW")).toEqual({})
    expect(t.fire("QUEST_DETAIL")).toEqual({})
  end)

  it("stops when the module is switched off", function()
    local t = giver({ saved = ON })
    t.ns.ModuleManager:SetEnabled("Quests", false)
    t.s.gossip.available = { 12 }
    expect(t.fire("GOSSIP_SHOW")).toEqual({})
  end)
end)

describe("/nestie debug quests", function()
  it("reports the log, the settings and the open window, in both languages", function()
    local t = giver({ saved = { accept = { enabled = true } }, log = 7 })
    local out = t.run("debug quests")
    expect(out).toContain("Quest log: 7 of 20 quests")
    expect(out).toContain("Module: on · auto-accept: on · auto turn-in: off")
    expect(out).toContain("No quest giver window is open.")
    expect(out).toContain("C_GossipInfo.GetAvailableQuests")
    t.s.gossip.available = { 12, 13 }
    t.s.gossip.active = { { questID = 21, isComplete = true } }
    expect(t.run("debug quests")).toContain("Quest giver window: 2 to accept, 1 in progress (1 finished)")
    t.ns.Locale:Set("trTR")
    expect(t.run("debug quests")).toContain("Görev günlüğü: 7 / 20 görev")
  end)
end)
