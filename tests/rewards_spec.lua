-- Modules/Conveniences/Rewards (user request): the biggest upgrade among a quest's rewards glows, by the upgrade source
-- the player picks; with no upgrade the one that sells for most gets a gold coin; off by default.

local prices = { [101] = 50, [102] = 400, [103] = 120 }
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  QuestInfo_Display = function() end,
  GetQuestItemInfo = function(_, i) return "Reward" .. i, nil, 1, 2, true, 100 + i end,
  GetQuestItemLink = function(_, i) return "|Hitem:" .. (100 + i) .. "|h[Reward]|h" end,
  GetItemInfo = function(id)
    id = tonumber(tostring(id):match("item:(%d+)") or id)
    return "Reward", "|Hitem:" .. id .. "|h[Reward]|h", 2, 10, 1, nil, nil, 1, nil, 134400, prices[id]
  end,
} })
local Logic = ns.Modules.Conveniences.Logic

describe("Conveniences.Logic.BestReward", function()
  it("lets the biggest sized upgrade win, all upgrades when sizes are unknown", function()
    local kind, which = Logic.BestReward({ { upgrade = true, amount = 3 }, { upgrade = true, amount = 8 }, { upgrade = false, price = 99 } })
    expect({ kind, which }).toEqual({ "upgrade", { 2 } })
    kind, which = Logic.BestReward({ { upgrade = true }, { upgrade = false }, { upgrade = true } })
    expect({ kind, which }).toEqual({ "upgrade", { 1, 3 } })
  end)

  it("puts the coin on the most valuable at once, still asking for unknown answers (user report 2026-11-20)", function()
    local kind, which = Logic.BestReward({ { upgrade = false, price = 10, count = 1 }, { upgrade = false, price = 4, count = 5 } })
    expect({ kind, which }).toEqual({ "value", { 2 } })
    local k2, w2, pending = Logic.BestReward({ { upgrade = nil, price = 10 }, { upgrade = false, price = 20 } })
    expect({ k2, w2, pending }).toEqual({ "value", { 2 }, true })
    -- an upgrade found later takes the coin's place
    expect({ Logic.BestReward({ { upgrade = true, price = 10 }, { upgrade = false, price = 20 } }) }).toEqual({ "upgrade", { 1 }, false })
    -- no more asking: an answer that never came is no upgrade (user report 2026-11-14)
    local k3, w3, p3 = Logic.BestReward({ { upgrade = nil, price = 10 }, { upgrade = false, price = 20 } }, true)
    expect({ k3, w3, p3 }).toEqual({ "value", { 2 }, false })
    expect((Logic.BestReward({ { upgrade = false, price = 10 } }))).toBeNil() -- one choice: nothing to compare
    expect((Logic.BestReward({ { upgrade = false, price = 5 }, { upgrade = false, price = 5 } }))).toBeNil() -- a tie
  end)
end)

describe("Best quest reward", function()
  it("is off in these specs (on at a first install, tests/firstinstall_spec.lua), a feature switch, and offers Automatic, ForeverGear, Pawn, Forever Leveling BiS and OneForAll", function()
    expect(ns.Modules.Conveniences.Module:Settings().rewards.enabled).toBe(false)
    expect(ns.Services.Features:Get("conveniences.rewards") ~= nil).toBe(true)
    local values = {}
    for i, o in ipairs(ns.Modules.Conveniences.Page.UpgradeOptions()) do values[i] = o.value end
    expect(values).toEqual({ "auto", "forevergear", "pawn", "levelingbis", "oneforall" })
    expect(ctl.errors).toEqual({})
  end)
end)

describe("Best quest reward: what is never an upgrade", function()
  it("does not wait for an upgrade answer on a reward that cannot be worn", function()
    local C = ns.Compat
    local instant = env.GetItemInfoInstant
    env.GetItemInfoInstant = function(link)
      local id = tonumber(tostring(link):match("item:(%d+)"))
      return id, nil, nil, id == 101 and "INVTYPE_CHEST" or ""
    end
    expect({ C.IsEquippable("|Hitem:101|h"), C.IsEquippable("|Hitem:102|h") }).toEqual({ true, false })
    env.GetItemInfoInstant = nil
    expect(C.IsEquippable("|Hitem:101|h")).toBeNil() -- the client cannot tell
    env.GetItemInfoInstant = instant
  end)
end)

describe("Best quest reward on the quest window", function()
  it("puts the coin on the reward that sells for most when there is no upgrade addon", function()
    local buttons = {}
    for i = 1, 3 do
      local b = ctl.CreateFrame("Button", nil, env.UIParent)
      b:SetID(i)
      b.type, b.objectType = "choice", "item"
      b:Show()
      buttons[i] = b
    end
    env.QuestInfoFrame = { rewardsFrame = { RewardButtons = buttons } }
    ns.DB:Set("modules.Conveniences.rewards.enabled", true)
    local R = ns.Modules.Conveniences.Rewards
    R:Update()
    expect({ R:MarkOf(buttons[1]) == nil, R:MarkOf(buttons[2]):IsShown(), R:MarkOf(buttons[2]).coin:IsShown(),
      R:MarkOf(buttons[2]).glow:IsShown() }).toEqual({ true, true, true, false })
    ns.DB:Set("modules.Conveniences.rewards.enabled", false)
    expect(R:MarkOf(buttons[2]):IsShown()).toBe(false)
    expect(ctl.errors).toEqual({})
  end)

  it("puts the coin on at once while the upgrade addon has not answered, and glows an upgrade it finds later", function()
    local buttons = env.QuestInfoFrame.rewardsFrame.RewardButtons
    local U = ns.Services.Upgrades
    local resolve, ask = U.Resolve, U.Ask
    U.Resolve = function() return "pawn" end
    U.Ask = function(_, _, link) return nil end -- "not sure", every time
    ns.DB:Set("modules.Conveniences.rewards.enabled", true)
    local R = ns.Modules.Conveniences.Rewards
    env.QuestInfo_Display()
    expect({ R:MarkOf(buttons[2]):IsShown(), R:MarkOf(buttons[2]).coin:IsShown() }).toEqual({ true, true }) -- not waiting
    U.Ask = function(_, _, link) return link:find("item:103") ~= nil end -- the answer comes: the third is an upgrade
    ctl.Fire("GET_ITEM_INFO_RECEIVED", 103, true)
    expect({ R:MarkOf(buttons[2]):IsShown(), R:MarkOf(buttons[3]):IsShown(), R:MarkOf(buttons[3]).glow:IsShown() })
      .toEqual({ false, true, true })
    ctl.Advance(R.RETRY * (R.RETRIES + 1))
    expect(ctl.errors).toEqual({})
    ns.DB:Set("modules.Conveniences.rewards.enabled", false)
    U.Resolve, U.Ask = resolve, ask
  end)
end)
