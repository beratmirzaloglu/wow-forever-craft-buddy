-- Modules/Conveniences vendor visit (P11-3, docs/13-FEATURE-CONVENIENCES.md "Akış"): repair with
-- the guild bank or the player's gold, sell junk a few slots per step, one summary line, Shift /
-- combat / safe mode skips, the one-time hint and /craftbuddy junk. A fake vendor stands in for the
-- client: repairs and sales change its gold, cost and bags like the game would.

local function junkItem(id, count)
  return { itemID = id, quality = 0, stackCount = count or 1 }
end

-- opts: cost, money, canRepair, guild = { canRepair, withdraw, money }, guildRepair(s) -> paid,
-- bags = { [bag] = { item | false, ... } }, prices = { [itemID] = copper }, conv = saved settings.
local function shop(opts)
  opts = opts or {}
  local env, ctl
  local s = {
    open = false, canRepair = opts.canRepair ~= false, cost = opts.cost or 0, money = opts.money or 10000,
    guild = opts.guild, bags = opts.bags or {}, prices = opts.prices or {},
    repairCalls = {}, sold = {}, used = {}, shift = false,
  }
  local function payGuild()
    if opts.guildRepair then return opts.guildRepair(s) end
    local g = s.guild
    if not (g and g.canRepair) then return 0 end
    local funds = g.withdraw == -1 and g.money or math.min(g.withdraw, g.money)
    if funds < s.cost then return 0 end
    g.money = g.money - s.cost
    return s.cost
  end
  local globals = {
    Enum = { PlayerInteractionType = { Merchant = 5 } },
    GetCoinTextureString = function(c) return c .. "c" end,
    C_PlayerInteractionManager = { IsInteractingWithNpcOfType = function() return s.open end },
    CanMerchantRepair = function() return s.open and s.canRepair end,
    GetRepairAllCost = function()
      if not s.open then return 0, false end
      return s.cost, s.canRepair and s.cost > 0
    end,
    RepairAllItems = function(guild)
      s.repairCalls[#s.repairCalls + 1] = guild and "guild" or "own"
      local paid = 0
      if guild then
        paid = payGuild()
      elseif s.money >= s.cost then
        paid, s.money = s.cost, s.money - s.cost
      end
      if paid > 0 then
        s.cost = s.cost - paid
        env.C_Timer.After(0.1, function() ctl.Fire("UPDATE_INVENTORY_DURABILITY") end)
      end
    end,
    GetMoney = function() return s.money end,
    IsInGuild = function() return s.guild ~= nil end,
    CanGuildBankRepair = function() return s.guild ~= nil and s.guild.canRepair end,
    GetGuildBankWithdrawMoney = function() return s.guild and s.guild.withdraw end,
    GetGuildBankMoney = function() return s.guild and s.guild.money end,
    IsShiftKeyDown = function() return s.shift end,
    NUM_BAG_SLOTS = 4,
    C_Container = {
      GetContainerNumSlots = function(bag) return s.bags[bag] and #s.bags[bag] or 0 end,
      GetContainerItemInfo = function(bag, slot) return s.bags[bag] and s.bags[bag][slot] or nil end,
      UseContainerItem = function(bag, slot)
        local item = s.bags[bag][slot]
        if not s.open then
          s.used[#s.used + 1] = bag .. ":" .. slot
          return
        end
        s.bags[bag][slot] = false
        s.money = s.money + (s.prices[item.itemID] or 0) * (item.stackCount or 1)
        s.sold[#s.sold + 1] = item.itemID
      end,
    },
    C_Item = {
      GetItemInfo = function(id)
        local price = s.prices[id]
        if price then
          return "Item " .. id, "|cff9d9d9d|Hitem:" .. id .. "::|h[Item " .. id .. "]|h|r", 0, 1, 0, "Junk", "Junk", 20, "", 134400, price
        end
      end,
    },
  }
  env, ctl = T.WoW.NewEnv({ globals = globals })
  env.CraftBuddyDB = { modules = { Conveniences = opts.conv or {} } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)

  local t = { s = s, ns = ns, ctl = ctl, env = env, M = ns.ModuleManager:Get("Conveniences") }
  local mark = #ctl.chat
  function t.open()
    s.open = true
    ctl.Fire("MERCHANT_SHOW")
  end
  function t.close()
    s.open = false
    ctl.Fire("MERCHANT_CLOSED")
  end
  -- Chat lines since the last call.
  function t.chat()
    local lines = {}
    for i = mark + 1, #ctl.chat do lines[#lines + 1] = (ctl.chat[i]:gsub("^|cffe8a84aCraftBuddy|r: ", "")) end
    mark = #ctl.chat
    return lines
  end
  function t.run(msg)
    t.chat()
    env.SlashCmdList.CRAFTBUDDY(msg)
    return t.chat()
  end
  return t
end

-- Grey items 3001..3000+n worth 1..n copper each, all in the backpack.
local function greys(n)
  local bag, prices = {}, {}
  for i = 1, n do
    bag[i] = junkItem(3000 + i)
    prices[3000 + i] = i
  end
  return { [0] = bag }, prices
end

local REPAIR_OWN = { repair = { enabled = true, source = "own" } }
local SELL = { junk = { enabled = true } }

describe("Vendor visit: switched off", function()
  it("does nothing and hints once at a repair vendor", function()
    local bags, prices = greys(3)
    local t = shop({ cost = 500, bags = bags, prices = prices })
    t.open()
    expect({ t.s.repairCalls, t.s.sold }).toEqual({ {}, {} })
    expect(t.chat()).toEqual({ "CraftBuddy can repair your gear and sell junk at vendors for you: /craftbuddy > Conveniences" })
    t.close()
    t.open()
    t.close()
    expect({ t.chat(), t.env.CraftBuddyDB.hints.conveniences }).toEqual({ {}, true })
  end)

  it("gives no hint at a vendor that does not repair", function()
    local t = shop({ canRepair = false })
    t.open()
    expect({ t.chat(), t.env.CraftBuddyDB.hints.conveniences }).toEqual({ {}, false })
  end)
end)

describe("Vendor visit: repair", function()
  it("repairs with the player's gold", function()
    local t = shop({ cost = 500, conv = REPAIR_OWN })
    t.open()
    expect(t.s.repairCalls).toEqual({ "own" })
    t.ctl.Advance(0.2)
    expect({ t.chat(), t.s.money, t.s.cost }).toEqual({ { "Repaired for 500c" }, 9500, 0 })
  end)

  it("guild first pays from the guild bank", function()
    local t = shop({ cost = 500, guild = { canRepair = true, withdraw = -1, money = 100000 }, conv = { repair = { enabled = true } } })
    t.open()
    t.ctl.Advance(0.2)
    expect({ t.s.repairCalls, t.chat(), t.s.money }).toEqual({ { "guild" }, { "Repaired for 500c from the guild bank" }, 10000 })
  end)

  it("guild first pays the rest with the player's gold when the guild repair leaves a cost", function()
    local t = shop({
      cost = 500, guild = { canRepair = true, withdraw = -1, money = 100000 }, conv = { repair = { enabled = true } },
      guildRepair = function() return 300 end,
    })
    t.open()
    t.ctl.Advance(0.5)
    expect(t.s.repairCalls).toEqual({ "guild", "own" })
    expect({ t.chat(), t.s.money }).toEqual({ { "Repaired for 300c from the guild bank and 200c of your gold" }, 9800 })
  end)

  it("guild first falls back to the player's gold after the wait when the guild repair does nothing", function()
    local t = shop({
      cost = 500, guild = { canRepair = true, withdraw = -1, money = 100000 }, conv = { repair = { enabled = true } },
      guildRepair = function() return 0 end,
    })
    t.open()
    t.ctl.Advance(1)
    expect({ t.s.repairCalls, t.chat() }).toEqual({ { "guild" }, {} })
    t.ctl.Advance(t.M.REPAIR_WAIT)
    expect({ t.s.repairCalls, t.chat() }).toEqual({ { "guild", "own" }, { "Repaired for 500c" } })
  end)

  it("guild only leaves the player's gold alone and says why", function()
    local t = shop({ cost = 500, guild = { canRepair = true, withdraw = 100, money = 100000 }, conv = { repair = { enabled = true, source = "guildOnly" } } })
    t.open()
    t.ctl.Advance(3)
    expect({ t.s.repairCalls, t.s.money, t.chat() })
      .toEqual({ {}, 10000, { "Not repaired (500c): not enough guild money for you today" } })
  end)

  it("says when there is not enough gold, without calling the repair", function()
    local t = shop({ cost = 500, money = 100, conv = REPAIR_OWN })
    t.open()
    expect({ t.s.repairCalls, t.chat() }).toEqual({ {}, { "Not repaired (500c): not enough gold" } })
  end)

  it("leaves the gold the player keeps, and tries again after the junk brought gold", function()
    local t = shop({ cost = 500, money = 10000, conv = { repair = { enabled = true, source = "own", keep = 1 } } })
    t.open()
    expect({ t.s.repairCalls, t.s.money, t.chat() })
      .toEqual({ {}, 10000, { "Not repaired (500c): it would leave less than the gold you keep" } })
    local rich = shop({ cost = 500, money = 10000, guild = { canRepair = true, withdraw = -1, money = 100000 },
      conv = { repair = { enabled = true, keep = 1 } } })
    rich.open()
    rich.ctl.Advance(0.2)
    expect({ rich.s.repairCalls, rich.chat() }).toEqual({ { "guild" }, { "Repaired for 500c from the guild bank" } })
    local junk = shop({
      cost = 50, money = 10000, conv = { repair = { enabled = true, source = "own", keep = 1 }, junk = { enabled = true } },
      bags = { [0] = { junkItem(3001) } }, prices = { [3001] = 60 },
    })
    junk.open()
    junk.ctl.Advance(junk.M.RETRY_DELAY + 0.2)
    expect({ junk.s.repairCalls, junk.s.money }).toEqual({ { "own" }, 10010 })
  end)

  it("says nothing when nothing needs repairing", function()
    local t = shop({ cost = 0, conv = REPAIR_OWN })
    t.open()
    t.ctl.Advance(3)
    expect({ t.s.repairCalls, t.chat() }).toEqual({ {}, {} })
  end)

  it("counts a repair still pending when the window closes as paid", function()
    local t = shop({ cost = 500, conv = REPAIR_OWN })
    t.open()
    t.close()
    expect(t.chat()).toEqual({ "Repaired for 500c" })
    t.ctl.Advance(3)
    expect(t.chat()).toEqual({})
  end)
end)

describe("Vendor visit: selling junk", function()
  it("sells a few slots per step, most valuable first, up to the buyback limit", function()
    local bags, prices = greys(15)
    local t = shop({ bags = bags, prices = prices, conv = SELL })
    t.open()
    expect(#t.s.sold).toBe(t.M.SELL_PER_STEP)
    expect(t.s.sold[1]).toBe(3015)
    t.ctl.Advance(t.M.SELL_INTERVAL)
    expect(#t.s.sold).toBe(12)
    t.ctl.Advance(1)
    expect({ #t.s.sold, t.chat() }).toEqual({ 12, { "Sold 12 junk items for 114c · 3 more wait for your next visit" } })
    expect(t.s.bags[0][1]).toEqual(junkItem(3001)) -- the cheapest stay
  end)

  it("sells everything without the buyback limit", function()
    local bags, prices = greys(15)
    local t = shop({ bags = bags, prices = prices, conv = { junk = { enabled = true, buybackSafe = false } } })
    t.open()
    t.ctl.Advance(1)
    expect({ #t.s.sold, t.chat() }).toEqual({ 15, { "Sold 15 junk items for 120c" } })
  end)

  it("follows the never and always lists and keeps items without a price", function()
    local t = shop({
      bags = { [0] = { junkItem(3001), junkItem(3002), { itemID = 2589, quality = 1, stackCount = 2 }, { itemID = 3003, quality = 0, hasNoValue = true }, junkItem(3004) } },
      prices = { [3001] = 5, [3002] = 7, [2589] = 3, [3003] = 9 }, -- 3004: price not loaded
      conv = { junk = { enabled = true, never = { [3002] = true }, always = { [2589] = true } } },
    })
    t.open()
    expect({ t.s.sold, t.chat() }).toEqual({ { 2589, 3001 }, { "Sold 2 junk items for 11c" } })
  end)

  it("stops when the window closes and never uses an item", function()
    local bags, prices = greys(15)
    local t = shop({ bags = bags, prices = prices, conv = SELL })
    t.open()
    t.close()
    t.ctl.Advance(2)
    expect({ #t.s.sold, t.s.used }).toEqual({ 6, {} })
    expect(t.chat()).toEqual({ "Sold 6 junk items for 75c · 9 more wait for your next visit" })
  end)

  it("waits for a locked slot and skips a slot whose item moved", function()
    local bags, prices = greys(8)
    bags[0][8].isLocked = true -- the most valuable one, picked up by the player
    local t = shop({ bags = bags, prices = prices, conv = SELL })
    t.open()
    expect(#t.s.sold).toBe(5)
    t.s.bags[0][1] = { itemID = 6948, quality = 1, stackCount = 1 } -- the cheapest grey made way for a hearthstone
    t.s.bags[0][8].isLocked = false
    t.ctl.Advance(1)
    expect(t.s.sold).toEqual({ 3007, 3006, 3005, 3004, 3003, 3002, 3008 })
    expect(t.s.bags[0][1].itemID).toBe(6948)
    expect(t.chat()).toEqual({ "Sold 7 junk items for 35c" })
  end)

  it("repairs with the gold from the junk when the player's gold was short", function()
    local t = shop({
      cost = 50, money = 0, conv = { repair = { enabled = true, source = "own" }, junk = { enabled = true } },
      bags = { [0] = { junkItem(3001), junkItem(3002), junkItem(3003) } }, prices = { [3001] = 30, [3002] = 20, [3003] = 10 },
    })
    t.open()
    expect({ t.s.repairCalls, t.chat() }).toEqual({ {}, {} })
    t.ctl.Advance(t.M.RETRY_DELAY + 0.2)
    expect({ t.s.repairCalls, t.s.money, t.chat() }).toEqual({ { "own" }, 10, { "Repaired for 50c · Sold 3 junk items for 60c" } })
  end)
end)

describe("Vendor visit: when CraftBuddy stays out of it", function()
  it("skips while Shift is held, in combat and in safe mode", function()
    local bags, prices = greys(3)
    local conv = { repair = { enabled = true, source = "own" }, junk = { enabled = true } }
    local t = shop({ cost = 500, bags = bags, prices = prices, conv = conv })
    t.s.shift = true
    t.open()
    t.close()
    t.s.shift = false
    t.ctl.inCombat = true
    t.open()
    t.close()
    t.ctl.inCombat = false
    t.ns.Integrations:SetSafeMode(true)
    t.chat()
    t.open()
    t.ctl.Advance(3)
    expect({ t.s.repairCalls, t.s.sold }).toEqual({ {}, {} })
    t.close()
    t.ns.Integrations:SetSafeMode(false)
    t.open()
    t.ctl.Advance(3)
    expect({ t.s.repairCalls, #t.s.sold }).toEqual({ { "own" }, 3 })
  end)

  it("starts nothing new on a second MERCHANT_SHOW in the same visit", function()
    local bags, prices = greys(3)
    local t = shop({ cost = 500, bags = bags, prices = prices, conv = { repair = { enabled = true, source = "own" }, junk = { enabled = true } } })
    t.open()
    t.ctl.Fire("MERCHANT_SHOW")
    t.ctl.Advance(3)
    expect({ t.s.repairCalls, #t.s.sold, #t.chat() }).toEqual({ { "own" }, 3, 1 })
  end)

  it("writes no summary when the summary is off", function()
    local t = shop({ cost = 500, conv = { repair = { enabled = true, source = "own" }, summary = false } })
    t.open()
    t.ctl.Advance(3)
    expect({ t.s.repairCalls, t.chat() }).toEqual({ { "own" }, {} })
  end)

  it("stops selling at once when the module is switched off mid-visit", function()
    local bags, prices = greys(15)
    local t = shop({ bags = bags, prices = prices, conv = SELL })
    t.open()
    t.ns.ModuleManager:SetEnabled("Conveniences", false)
    t.ctl.Advance(2)
    expect(#t.s.sold).toBe(6)
    local lines = t.chat()
    for _, line in ipairs(lines) do expect(line).never.toContain("Sold") end
    expect(t.ctl.errors).toEqual({})
  end)

  it("writes the summary in Turkish", function()
    local t = shop({ cost = 500, conv = REPAIR_OWN })
    t.ns.Locale:Set("trTR")
    t.chat()
    t.open()
    t.ctl.Advance(0.2)
    expect(t.chat()).toEqual({ "Tamir: 500c" })
  end)
end)

describe("/craftbuddy junk", function()
  local LINK = "|cff9d9d9d|Hitem:3001::|h[Item 3001]|h|r"

  it("lists, adds, moves and removes items", function()
    local t = shop({ prices = { [3001] = 5, [3002] = 7 } })
    local changed = {}
    t.ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path) changed[#changed + 1] = path end, "test")
    expect(t.run("junk")).toEqual({ "Never sell (0): none", "Always sell (0): none" })
    expect(t.run("junk never " .. LINK)).toEqual({ "Never sold from now on: " .. LINK })
    expect(t.M:GetListed(3001)).toBe("never")
    expect(t.run("junk always 3001")).toEqual({ "Sold at every vendor from now on: " .. LINK })
    expect({ t.M.db.junk.never[3001], t.M.db.junk.always[3001] }).toEqual({ nil, true })
    t.run("junk ALWAYS 3002")
    expect(t.run("junk")).toEqual({
      "Never sell (0): none",
      "Always sell (2): " .. LINK .. ", |cff9d9d9d|Hitem:3002::|h[Item 3002]|h|r",
    })
    expect(t.run("junk remove 3001")).toEqual({ "Back to the usual rule (grey items are sold): " .. LINK })
    expect(t.M:GetListed(3001)).toBeNil()
    expect(changed).toContain("modules.Conveniences.junk")
  end)

  it("names an item it does not know yet by its ID", function()
    local t = shop()
    expect(t.run("junk never 4242")).toEqual({ "Never sold from now on: item 4242" })
  end)

  it("explains the syntax for anything else", function()
    local t = shop()
    local usage = { "Usage: /craftbuddy junk [never | always | remove] <item link or ID>" }
    expect(t.run("junk sell 3001")).toEqual(usage)
    expect(t.run("junk never")).toEqual(usage)
    expect(t.run("junk never Hearthstone")).toEqual(usage)
  end)
end)

describe("Logic: junk lists and typed items", function()
  local Logic = shop().ns.Modules.Conveniences.Logic

  it("reads an item from a chat link or a bare ID", function()
    expect({ Logic.ParseItem("|cff9d9d9d|Hitem:3300::::::::60:::::|h[Rabbit's Foot]|h|r") })
      .toEqual({ 3300, "|cff9d9d9d|Hitem:3300::::::::60:::::|h[Rabbit's Foot]|h|r" })
    expect({ Logic.ParseItem(" 6948 ") }).toEqual({ 6948 })
    expect(Logic.ParseItem("Hearthstone")).toBeNil()
    expect(Logic.ParseItem(nil)).toBeNil()
  end)

  it("keeps an item on one list at most", function()
    local junk = { never = {}, always = {} }
    Logic.SetListed(junk, 7, "never")
    expect(Logic.ListedIn(junk, 7)).toBe("never")
    Logic.SetListed(junk, 7, "always")
    expect({ junk.never[7], junk.always[7], Logic.ListedIn(junk, 7) }).toEqual({ nil, true, "always" })
    Logic.SetListed(junk, 7, nil)
    expect({ Logic.ListedIn(junk, 7), next(junk.never), next(junk.always) }).toEqual({ nil, nil, nil })
  end)
end)
