-- Quest reward mark (P14-6, docs/15-FEATURE-QUESTS.md §Ödül işareti, ADR-027): Logic.MostValuable and
-- the coin on Blizzard's reward buttons after QuestInfo_Display, items not cached yet, the quest
-- log, the setting and safe mode. The reward is never chosen (ADR-022).

local Logic
do
  local env = T.WoW.NewEnv()
  Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.Quests.Logic
end

describe("Quests.Logic.MostValuable", function()
  it("picks the choice worth most at a vendor, counting stacks", function()
    expect({ Logic.MostValuable({ { price = 100, count = 1 }, { price = 30, count = 5 }, { price = 200, count = 1 } }) })
      .toEqual({ 3, false })
    expect({ Logic.MostValuable({ { price = 100, count = 1 }, { price = 30, count = 5 } }) }).toEqual({ 2, false })
  end)

  it("marks nothing for one reward, a tie or worthless items; waits for prices not cached", function()
    expect({ Logic.MostValuable({ { price = 100 } }) }).toEqual({ nil, false })
    expect({ Logic.MostValuable({ { price = 100 }, { price = 100 } }) }).toEqual({ nil, false })
    expect({ Logic.MostValuable({ { price = 0 }, { price = 0 } }) }).toEqual({ nil, false })
    expect({ Logic.MostValuable({ { price = 50 }, {} }) }).toEqual({ 1, true })
  end)
end)

-- A fake quest window: three reward choices (item, price, count) and one money reward.
local function start(opts)
  opts = opts or {}
  local s = { items = { { 501, 80, 1 }, { 502, 30, 4 }, { 503, 60, 1 } }, cached = { [501] = true, [502] = true, [503] = true },
    questLog = false, calls = 0 }
  local env, ctl = T.WoW.NewEnv({ globals = {
    UISpecialFrames = {},
    GetQuestItemInfo = function(kind, i) local it = s.items[i] if kind == "choice" and it then return "Item", 1, it[3], 2, true, it[1] end end,
    GetQuestItemLink = function(kind, i) local it = s.items[i] if kind == "choice" and it and s.cached[it[1]] then return "item:" .. it[1] end end,
    GetQuestLogChoiceInfo = function(i) local it = s.items[i] if it then return "Item", 1, it[3], 2, true, it[1] end end,
    GetQuestLogItemLink = function(kind, i) local it = s.items[i] if it then return "log:" .. it[1] end end,
    C_Item = { GetItemInfo = function(item)
      local id = tonumber(tostring(item):match("(%d+)$"))
      for _, it in ipairs(s.items) do
        if it[1] == id and s.cached[id] then return "Item", nil, 2, 10, 10, "Armor", "Mail", 1, "", 1, it[2] end
      end
    end },
    QuestInfo_Display = function() s.calls = s.calls + 1 end,
  } })
  env.NestieDB = { modules = { Quests = opts.saved } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  -- The rewards frame the game laid out: choice buttons, then a money button.
  local rewards = env.CreateFrame("Frame", nil, env.UIParent)
  rewards.RewardButtons = {}
  for i = 1, 4 do
    local b = env.CreateFrame("Button", nil, rewards)
    b.type, b.objectType = i <= 3 and "choice" or "reward", i <= 3 and "item" or "currency"
    function b:GetID() return i end
    b.Icon = b:CreateTexture()
    rewards.RewardButtons[i] = b
  end
  env.QuestInfoFrame = { rewardsFrame = rewards }
  ctl.Fire("ADDON_LOADED", "Nestie")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local t = { s = s, ns = ns, ctl = ctl, env = env, R = ns.Modules.Quests.Rewards, buttons = rewards.RewardButtons }
  function t.display()
    env.QuestInfoFrame.questLog = s.questLog
    env.QuestInfo_Display()
  end
  -- Index of the button with a shown coin, or nil.
  function t.marked()
    for i, b in ipairs(t.buttons) do
      local mark = t.R:MarkOf(b)
      if mark and mark:IsShown() then return i end
    end
  end
  return t
end

describe("Quest reward mark", function()
  it("puts a coin on the choice that sells for most once the game lays the rewards out", function()
    local t = start()
    t.display()
    expect({ t.marked(), t.s.calls }).toEqual({ 2, 1 }) -- 4 × 30c beats 80c; Blizzard's own function still ran
    t.s.items = { { 501, 80, 1 }, { 503, 60, 1 } }
    t.buttons[3]:Hide()
    t.display()
    expect(t.marked()).toBe(1)
  end)

  it("waits for an item the client has not cached yet", function()
    local t = start()
    t.s.cached[502] = nil
    t.display()
    expect(t.marked()).toBe(1) -- what it knows now
    t.s.cached[502] = true
    t.ctl.Fire("GET_ITEM_INFO_RECEIVED", 502, true)
    expect(t.marked()).toBe(2)
    expect(t.ns.Events:Has("GET_ITEM_INFO_RECEIVED")).toBe(false) -- one wait, then quiet
  end)

  it("reads the quest log's rewards too", function()
    local t = start()
    t.s.questLog = true
    t.display()
    expect(t.marked()).toBe(2)
  end)

  it("follows its setting and safe mode", function()
    local t = start({ saved = { rewards = { value = false } } })
    t.display()
    expect(t.marked()).toBeNil()
    t.ns.DB:Set("modules.Quests.rewards.value", true)
    t.display()
    expect(t.marked()).toBe(2)
    t.ns.Integrations:SetSafeMode(true)
    expect(t.marked()).toBeNil()
    t.display()
    expect(t.marked()).toBeNil()
    expect(t.ctl.errors).toEqual({})
  end)
end)
