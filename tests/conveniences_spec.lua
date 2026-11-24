-- Modules/Conveniences (P11-1, docs/13-FEATURE-CONVENIENCES.md): the module is registered under
-- UTILITY with every feature off, and /craftbuddy debug merchant reports what the client tells about
-- repairs, guild repairs, bags and selling (docs/01-TARGET-CLIENT.md V40–V45) in both languages.

local function start(opts)
  opts = opts or {}
  local state = {
    open = opts.open, canRepair = opts.canRepair, cost = opts.cost or 0, guild = opts.guild,
    bags = opts.bags or {}, prices = opts.prices or {}, requested = {},
  }
  local globals = {
    Enum = { PlayerInteractionType = { Merchant = 5 } },
    GetCoinTextureString = function(c) return c .. "c" end,
    C_PlayerInteractionManager = { IsInteractingWithNpcOfType = function() return state.open end },
    CanMerchantRepair = function() return state.canRepair == true end,
    GetRepairAllCost = function() return state.cost, state.canRepair == true and state.cost > 0 end,
    RepairAllItems = function() end,
    GetMoney = function() return 123456 end,
    IsInGuild = function() return state.guild ~= nil end,
    CanGuildBankRepair = function() return state.guild and state.guild.canRepair end,
    GetGuildBankWithdrawMoney = function() return state.guild and state.guild.withdraw end,
    GetGuildBankMoney = function() return state.guild and state.guild.money end,
    GetNumBuybackItems = function() return 2 end,
    NUM_BAG_SLOTS = 4,
    C_Container = {
      GetContainerNumSlots = function(bag) return state.bags[bag] and #state.bags[bag] or 0 end,
      GetContainerItemInfo = function(bag, slot) return state.bags[bag] and state.bags[bag][slot] or nil end,
      UseContainerItem = function() end,
    },
    C_Item = {
      GetItemInfo = function(id)
        local price = state.prices[id]
        if price then return "Item " .. id, "link", 0, 1, 0, "Junk", "Junk", 20, "", 134400, price end
      end,
      RequestLoadItemDataByID = function(id) state.requested[#state.requested + 1] = id end,
    },
    GetCursorInfo = function() end,
  }
  local env, ctl = T.WoW.NewEnv({ globals = globals })
  env.CraftBuddyDB = opts.saved
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local t = { ns = ns, ctl = ctl, env = env, state = state, M = ns.ModuleManager:Get("Conveniences") }
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  return t
end

describe("Conveniences module", function()
  it("is a UTILITY module that starts with every feature off", function()
    local t = start()
    expect({ t.M:IsEnabled(), t.M.group, t.M.navKey }).toEqual({ true, "utility", "MODULE_CONVENIENCES_NAV" })
    expect(t.env.CraftBuddyDB.modules.Conveniences).toEqual({
      enabled = true,
      repair = { enabled = false, source = "guildFirst", keep = 0 },
      audio = { enabled = false },
      cursor = { enabled = false, size = 48, color = "accent", combat = false },
      bars = { enabled = false, actionAll = "separate", action1 = "shown", action2 = "shown", action3 = "shown", action4 = "shown",
        action5 = "shown", action6 = "shown", action7 = "shown", action8 = "shown", stance = "shown", pet = "shown", bags = "shown", micro = "shown", xpbar = "shown",
        tracker = "shown", zoom = "shown", clock = "shown", calendar = "shown" },
      junk = { enabled = false, buybackSafe = true, never = {}, always = {} },
      loot = { enabled = false },
      duel = { enabled = false }, invite = { enabled = false, from = "both" }, resurrect = { enabled = false },
      questAccept = { enabled = false }, questTurnIn = { enabled = false },
      bop = { enabled = false }, food = { enabled = false }, rewards = { enabled = false, source = "auto" }, quickMenu = false,
      glows = { enabled = false, ore = true, herb = true, quest = true, chest = false, wide = true, key = false, combat = false },
      summary = true,
    })
    local utility, names = nil, {}
    for _, g in ipairs(t.ns.ModuleManager:GetGroups()) do
      if g.id == "utility" then utility = g end
    end
    for _, m in ipairs(utility.modules) do names[m.name] = true end
    expect({ names.Conveniences, t.ns.ModuleManager:Get("Conveniences").hub }).toEqual({ true, nil })
    expect(t.ctl.errors).toEqual({})
  end)

  it("warns of another addon only while it does the same (user report 2026-11-22)", function()
    local t = start()
    t.ctl.loadedAddons.Leatrix_Plus, t.ctl.loadedAddons.Questie = true, true
    expect({ t.M:OtherAddons("repair"), t.M:OtherAddons("questAccept") }).toEqual({ {}, {} }) -- their settings not there: off
    t.env.LeaPlusDB = { AutoRepairGear = "Off", AutomateQuests = "On", AutoQuestAvailable = "On", AutoQuestCompleted = "Off" }
    t.env.Questie = { db = { profile = { autoAccept = { enabled = false }, autocomplete = true } } }
    expect({ t.M:OtherAddons("repair"), t.M:OtherAddons("questAccept"), t.M:OtherAddons("questTurnIn") })
      .toEqual({ {}, { "Leatrix Plus" }, { "Questie" } })
    t.env.LeaPlusDB.AutoRepairGear = "On"
    expect(t.M:OtherAddons("repair")).toEqual({ "Leatrix Plus" })
  end)

  it("keeps saved choices and list entries", function()
    local t = start({ saved = { modules = { Conveniences = { repair = { enabled = true, source = "own" }, junk = { never = { [6948] = true } } } } } })
    local db = t.M.db
    expect({ db.repair.enabled, db.repair.source, db.junk.enabled, db.junk.never[6948], db.junk.buybackSafe })
      .toEqual({ true, "own", false, true, true })
  end)
end)

describe("/craftbuddy debug merchant", function()
  it("reports a repair merchant, the guild, the bags and the settings", function()
    local t = start({
      open = true, canRepair = true, cost = 1234,
      guild = { canRepair = true, withdraw = -1, money = 50000 },
      bags = {
        [0] = {
          { itemID = 3300, quality = 0, stackCount = 4 }, -- junk, 9 copper each
          { itemID = 3301, quality = 0, stackCount = 1, hasNoValue = true }, -- no value: kept
          { itemID = 3302, quality = 0, stackCount = 1 }, -- price not loaded yet
          { itemID = 6948, quality = 1, stackCount = 1 }, -- not junk
        },
        [1] = { false },
      },
      prices = { [3300] = 9, [3301] = 0, [6948] = 0 },
    })
    local out = t.run("debug merchant")
    expect(out).toContain("Merchant window: open · repairs here: yes · repair cost: 1234c (can repair: yes)")
    expect(out).toContain("Your gold: 123456c")
    expect(out).toContain("Guild repairs allowed: yes · you may withdraw: no limit · guild bank: 50000c")
    expect(out).toContain("Auto-repair (Guild first) would now: pay from the guild bank")
    expect(out).toContain("Bags: 2 · items: 4 · junk to sell: 1 (36c) · prices not loaded yet: 1")
    expect(out).toContain("Buyback tab: 2/12")
    expect(out).toContain("QoL: on · auto-repair: off (Guild first) · auto-sell junk: off")
    expect(out).toContain("RepairAllItems")
    expect(out).toContain("Missing: C_MerchantFrame.SellAllJunkItems")
    expect(out).never.toContain("Open a vendor that repairs")
    expect(t.state.requested).toEqual({ 3302 })
    expect(t.ctl.errors).toEqual({})
  end)

  it("says when there is no guild and no vendor, and hints what to do", function()
    local t = start({ open = false })
    local out = t.run("debug merchant")
    expect(out).toContain("Merchant window: closed · repairs here: no · repair cost: 0c (can repair: no)")
    expect(out).toContain("Not in a guild.")
    expect(out).toContain("Auto-repair (Guild first) would now: not repair (nothing to repair)")
    expect(out).toContain("Bags: 0 · items: 0 · junk to sell: 0 (0c) · prices not loaded yet: 0")
    expect(out).toContain("Open a vendor that repairs, with damaged gear and grey items in your bags, then type the command again.")
  end)

  it("shows the withdraw limit when the guild has one, and writes Turkish", function()
    local t = start({ open = true, canRepair = true, cost = 500, guild = { canRepair = false, withdraw = 1000, money = 2000 } })
    t.ns.Locale:Set("trTR")
    local out = t.run("debug merchant")
    expect(out).toContain("Satıcı penceresi: açık · burada tamir: evet · tamir maliyeti: 500c (tamir edilebilir: evet)")
    expect(out).toContain("Lonca tamiri izni: hayır · bugün çekebileceğin: 1000c · lonca bankası: 2000c")
    expect(out).toContain("Kolaylıklar: açık · otomatik tamir: kapalı (Önce lonca) · çöpleri otomatik sat: kapalı")
    expect(out).toContain("Geri alım sekmesi: 2/12")
    expect(out).toContain("Otomatik tamir (Önce lonca) şu an: senin paranla öder")
  end)

  it("plans with the saved source and lists", function()
    local t = start({
      open = true, canRepair = true, cost = 500, guild = { canRepair = true, withdraw = 100, money = 2000 },
      saved = { modules = { Conveniences = { repair = { source = "guildOnly" }, junk = { never = { [3300] = true } } } } },
      bags = { [0] = { { itemID = 3300, quality = 0, stackCount = 4 }, { itemID = 3301, quality = 0, stackCount = 1 } } },
      prices = { [3300] = 9, [3301] = 7 },
    })
    local out = t.run("debug merchant")
    expect(out).toContain("Auto-repair (Guild only) would now: not repair (not enough guild money for you today)")
    expect(out).toContain("junk to sell: 1 (7c)")
  end)

  it("marks the window unknown when the client cannot tell", function()
    local t = start({ canRepair = true, cost = 10 })
    t.env.C_PlayerInteractionManager = {} -- the stub table stays reachable behind env, so shadow it
    expect(t.run("debug merchant")).toContain("Merchant window: unknown · repairs here: yes")
  end)
end)

---------------------------------------------------------------------------
-- Logic.lua (P11-2): pure rules
---------------------------------------------------------------------------

local shared = start()
local Logic = shared.ns.Modules.Conveniences.Logic
local L = shared.ns.L

local function coins(copper) return copper .. "c" end

-- A repair state: cost 1000 at a repair merchant, 5000 own gold, no guild; fields override.
local function repair(fields)
  local s = { cost = 1000, canRepair = true, source = "guildFirst", playerMoney = 5000, guild = { inGuild = false } }
  for k, v in pairs(fields or {}) do s[k] = v end
  return s
end

local RICH_GUILD = { inGuild = true, canRepair = true, withdraw = -1, money = 100000 }

describe("Logic.GuildFunds", function()
  it("caps the bank's money by today's withdraw limit, -1 meaning no limit", function()
    expect(Logic.GuildFunds({ inGuild = true, canRepair = true, withdraw = -1, money = 900 })).toBe(900)
    expect(Logic.GuildFunds({ inGuild = true, canRepair = true, withdraw = 500, money = 10000 })).toBe(500)
    expect(Logic.GuildFunds({ inGuild = true, canRepair = true, withdraw = 5000, money = 300 })).toBe(300)
  end)

  it("is 0 outside a guild, without the repair right and without numbers", function()
    expect(Logic.GuildFunds({ inGuild = false })).toBe(0)
    expect(Logic.GuildFunds({ inGuild = true, canRepair = false, withdraw = -1, money = 900 })).toBe(0)
    expect(Logic.GuildFunds({ inGuild = true, canRepair = true })).toBe(0)
    expect(Logic.GuildFunds(nil)).toBe(0)
  end)
end)

describe("Logic.RepairPlan", function()
  it("does nothing without a cost or a repair merchant", function()
    expect({ Logic.RepairPlan(repair({ cost = 0 })) }).toEqual({ nil, "nothing" })
    expect({ Logic.RepairPlan(repair({ canRepair = false })) }).toEqual({ nil, "nothing" })
    expect({ Logic.RepairPlan({}) }).toEqual({ nil, "nothing" })
  end)

  it("own gold: pays when the gold covers all of it", function()
    expect({ Logic.RepairPlan(repair({ source = "own", guild = RICH_GUILD })) }).toEqual({ "own" })
    expect({ Logic.RepairPlan(repair({ source = "own", playerMoney = 999 })) }).toEqual({ nil, "no_funds" })
    expect({ Logic.RepairPlan(repair({ source = "own", playerMoney = 1000 })) }).toEqual({ "own" })
    expect({ Logic.RepairPlan(repair({ source = "own", playerMoney = false })) }).toEqual({ nil, "no_funds" })
  end)

  it("guild first: the guild bank when it covers the cost, else the player's gold", function()
    expect({ Logic.RepairPlan(repair({ guild = RICH_GUILD })) }).toEqual({ "guild" })
    local short = { inGuild = true, canRepair = true, withdraw = 500, money = 100000 }
    expect({ Logic.RepairPlan(repair({ guild = short })) }).toEqual({ "own" })
    expect({ Logic.RepairPlan(repair()) }).toEqual({ "own" }) -- no guild
    expect({ Logic.RepairPlan(repair({ guild = { inGuild = true, canRepair = false } })) }).toEqual({ "own" })
    expect({ Logic.RepairPlan(repair({ guild = short, playerMoney = 10 })) }).toEqual({ nil, "no_funds" })
  end)

  it("guild first: falls back to the player's gold once a guild repair left a cost", function()
    expect({ Logic.RepairPlan(repair({ guild = RICH_GUILD, guildTried = true })) }).toEqual({ "own" })
    expect({ Logic.RepairPlan(repair({ guild = RICH_GUILD, guildTried = true, playerMoney = 0 })) })
      .toEqual({ nil, "no_funds" })
  end)

  it("guild only: never touches the player's gold and says why it did not repair", function()
    expect({ Logic.RepairPlan(repair({ source = "guildOnly", guild = RICH_GUILD })) }).toEqual({ "guild" })
    expect({ Logic.RepairPlan(repair({ source = "guildOnly" })) }).toEqual({ nil, "no_guild" })
    expect({ Logic.RepairPlan(repair({ source = "guildOnly", guild = { inGuild = true, canRepair = false } })) })
      .toEqual({ nil, "no_right" })
    local short = { inGuild = true, canRepair = true, withdraw = 999, money = 100000 }
    expect({ Logic.RepairPlan(repair({ source = "guildOnly", guild = short })) }).toEqual({ nil, "guild_short" })
    expect({ Logic.RepairPlan(repair({ source = "guildOnly", guild = RICH_GUILD, guildTried = true })) })
      .toEqual({ nil, "guild_short" })
  end)

  it("keeps the gold reserve: the player's gold pays only what leaves at least keep, the guild bank still pays", function()
    expect({ Logic.RepairPlan(repair({ source = "own", keep = 4000 })) }).toEqual({ "own" })
    expect({ Logic.RepairPlan(repair({ source = "own", keep = 4001 })) }).toEqual({ nil, "reserve" })
    expect({ Logic.RepairPlan(repair({ keep = 4001 })) }).toEqual({ nil, "reserve" })
    expect({ Logic.RepairPlan(repair({ keep = 4001, guild = RICH_GUILD })) }).toEqual({ "guild" })
    expect({ Logic.RepairPlan(repair({ source = "own", keep = 4001, playerMoney = 999 })) }).toEqual({ nil, "no_funds" })
    expect({ Logic.RepairPlan(repair({ source = "own", keep = -5 })) }).toEqual({ "own" })
    expect({ Logic.RepairPlan(repair({ source = "guildOnly", keep = 4001, guild = RICH_GUILD })) }).toEqual({ "guild" })
  end)

  it("treats an unknown source as guild first", function()
    expect({ Logic.RepairPlan(repair({ source = "bank", guild = RICH_GUILD })) }).toEqual({ "guild" })
    expect({ Logic.RepairPlan(repair({ source = false })) }).toEqual({ "own" })
  end)
end)

describe("Logic.JunkPlan", function()
  -- Bag 0: grey 9c x4 (36), grey 50c, grey without value, grey worth 0, grey not loaded yet.
  -- Bag 1: white 12c on the always list, grey on the never list, plain white, grey on both lists.
  local function bag()
    return {
      { bag = 0, slot = 1, itemID = 3300, quality = 0, count = 4, sellPrice = 9 },
      { bag = 0, slot = 2, itemID = 3301, quality = 0, count = 1, sellPrice = 50 },
      { bag = 0, slot = 3, itemID = 3302, quality = 0, count = 1, sellPrice = 5, hasNoValue = true },
      { bag = 0, slot = 4, itemID = 3303, quality = 0, count = 1, sellPrice = 0 },
      { bag = 0, slot = 5, itemID = 3304, quality = 0, count = 1 },
      { bag = 1, slot = 1, itemID = 2589, quality = 1, count = 1, sellPrice = 12 },
      { bag = 1, slot = 2, itemID = 3305, quality = 0, count = 1, sellPrice = 70 },
      { bag = 1, slot = 3, itemID = 6948, quality = 1, count = 1, sellPrice = 30 },
      { bag = 1, slot = 4, itemID = 3306, quality = 0, count = 1, sellPrice = 80 },
    }
  end
  local LISTS = { never = { [3305] = true, [3306] = true }, always = { [2589] = true, [3306] = true } }

  local function slots(list)
    local out = {}
    for i, item in ipairs(list) do out[i] = item.bag .. ":" .. item.slot end
    return out
  end

  it("sells grey items and the always list, most valuable stack first", function()
    local plan = Logic.JunkPlan(bag(), LISTS)
    expect(slots(plan.sell)).toEqual({ "0:2", "0:1", "1:1" })
    expect(plan.value).toBe(50 + 36 + 12)
    expect(slots(plan.unknown)).toEqual({ "0:5" })
    expect(plan.held).toEqual({})
  end)

  it("keeps the never list (even over always), items without value and items that are not junk", function()
    local noLists = Logic.JunkPlan(bag())
    expect(slots(noLists.sell)).toEqual({ "1:4", "1:2", "0:2", "0:1" }) -- greys only, by value
    expect(slots(Logic.JunkPlan(bag(), { always = { [6948] = true } }).sell)).toEqual({ "1:4", "1:2", "0:2", "0:1", "1:3" })
  end)

  it("stops at the limit and leaves the cheaper rest for the next visit", function()
    local plan = Logic.JunkPlan(bag(), { never = LISTS.never, always = LISTS.always, limit = 2 })
    expect({ slots(plan.sell), slots(plan.held), plan.value }).toEqual({ { "0:2", "0:1" }, { "1:1" }, 86 })
  end)

  it("orders equal stacks by bag and slot", function()
    local plan = Logic.JunkPlan({
      { bag = 2, slot = 1, itemID = 1, quality = 0, count = 1, sellPrice = 5 },
      { bag = 0, slot = 9, itemID = 2, quality = 0, count = 1, sellPrice = 5 },
      { bag = 0, slot = 3, itemID = 3, quality = 0, count = 1, sellPrice = 5 },
    })
    expect(slots(plan.sell)).toEqual({ "0:3", "0:9", "2:1" })
  end)

  it("plans nothing for empty bags", function()
    expect(Logic.JunkPlan({})).toEqual({ sell = {}, value = 0, unknown = {}, held = {} })
    expect(Logic.JunkPlan(nil, nil)).toEqual({ sell = {}, value = 0, unknown = {}, held = {} })
  end)
end)

describe("Logic.Summary", function()
  it("says nothing when CraftBuddy did nothing", function()
    expect(Logic.Summary({}, L, coins)).toBeNil()
    expect(Logic.Summary({ skipped = { reason = "nothing", cost = 0 }, sold = 0, held = 0 }, L, coins)).toBeNil()
  end)

  it("writes the repair with where the money came from", function()
    expect(Logic.Summary({ repairs = { { source = "own", cost = 120 } } }, L, coins)).toBe("Repaired for 120c")
    expect(Logic.Summary({ repairs = { { source = "guild", cost = 120 } } }, L, coins))
      .toBe("Repaired for 120c from the guild bank")
    expect(Logic.Summary({ repairs = { { source = "guild", cost = 100 }, { source = "own", cost = 20 } } }, L, coins))
      .toBe("Repaired for 100c from the guild bank and 20c of your gold")
  end)

  it("says why a repair did not happen", function()
    expect(Logic.Summary({ skipped = { reason = "no_funds", cost = 500 } }, L, coins))
      .toBe("Not repaired (500c): not enough gold")
    expect(Logic.Summary({ skipped = { reason = "no_right", cost = 500 } }, L, coins))
      .toBe("Not repaired (500c): your guild rank may not pay repairs")
  end)

  it("counts sold junk and what is left, in one line", function()
    expect(Logic.Summary({ sold = 1, earned = 9 }, L, coins)).toBe("Sold 1 junk item for 9c")
    expect(Logic.Summary({ repairs = { { source = "own", cost = 120 } }, sold = 12, earned = 430, held = 3 }, L, coins))
      .toBe("Repaired for 120c · Sold 12 junk items for 430c · 3 more wait for your next visit")
    expect(Logic.Summary({ sold = 12, earned = 430, held = 1 }, L, coins))
      .toBe("Sold 12 junk items for 430c · 1 more waits for your next visit")
  end)

  it("writes Turkish", function()
    shared.ns.Locale:Set("trTR")
    local all = { repairs = { { source = "guild", cost = 100 }, { source = "own", cost = 20 } }, sold = 7, earned = 43, held = 3 }
    expect(Logic.Summary(all, L, coins))
      .toBe("Tamir: 100c lonca bankasından, 20c kendi parandan · 7 çöp eşya satıldı: 43c · 3 eşya sonraki ziyarete kaldı")
    expect(Logic.Summary({ skipped = { reason = "guild_short", cost = 500 } }, L, coins))
      .toBe("Tamir edilmedi (500c): bugün lonca bankasından yeterli para çekemiyorsun")
    shared.ns.Locale:Set("enUS")
  end)
end)

describe("Logic.LootPlan", function()
  local function slot(index, kind, locked) return { index = index, kind = kind or "item", locked = locked } end

  it("takes every slot, highest index first", function()
    expect(Logic.LootPlan({ slot(1), slot(2, "money"), slot(3), slot(4, "currency") })).toEqual({ 4, 3, 2, 1 })
    expect(Logic.LootPlan({})).toEqual({})
  end)

  it("leaves locked slots: a roll or master loot", function()
    expect(Logic.LootPlan({ slot(1), slot(2, "item", true), slot(3) })).toEqual({ 3, 1 })
  end)

  it("takes money always and items only while a bag slot is free", function()
    local slots = { slot(1), slot(2, "money"), slot(3), slot(4) }
    expect(Logic.LootPlan(slots, 1)).toEqual({ 2, 1 })
    expect(Logic.LootPlan(slots, 0)).toEqual({ 2 })
    expect(Logic.LootPlan(slots, 5)).toEqual({ 4, 3, 2, 1 })
  end)
end)

---------------------------------------------------------------------------
-- Fast loot against a fake loot window (13 §Hızlı yağma)
---------------------------------------------------------------------------

-- opts: slots = { { kind = "item" | "money" | "currency", locked } }, autoLoot ("1" | "0"),
-- free (bag slots), conv (saved settings).
local function looting(opts)
  local s = { slots = opts.slots or {}, autoLoot = opts.autoLoot or "1", shift = false, free = opts.free or 16, taken = {} }
  local globals = {
    Enum = { LootSlotType = { Item = 1, Money = 2, Currency = 3 } },
    GetNumLootItems = function() return #s.slots end,
    LootSlotHasItem = function(i) return s.slots[i] ~= nil and not s.slots[i].taken end,
    GetLootSlotInfo = function(i)
      local sl = s.slots[i]
      return 134400, "Loot " .. i, 1, nil, 1, sl and sl.locked or false
    end,
    GetLootSlotType = function(i)
      local kind = s.slots[i] and s.slots[i].kind or "item"
      return ({ item = 1, money = 2, currency = 3 })[kind]
    end,
    LootSlot = function(i)
      s.taken[#s.taken + 1] = i
      s.slots[i].taken = true
    end,
    GetCVar = function(name) if name == "autoLootDefault" then return s.autoLoot end end,
    IsModifiedClick = function(action) return action == "AUTOLOOTTOGGLE" and s.shift end,
    NUM_BAG_SLOTS = 4,
    C_Container = { GetContainerNumFreeSlots = function(bag) if bag == 0 then return s.free, 0 end return 0, 0 end },
  }
  local env, ctl = T.WoW.NewEnv({ globals = globals })
  env.CraftBuddyDB = { modules = { Conveniences = opts.conv or { loot = { enabled = true } } } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local t = { s = s, ns = ns, ctl = ctl, env = env, M = ns.ModuleManager:Get("Conveniences") }
  function t.loot(slots)
    if slots then s.slots, s.taken = slots, {} end
    ctl.Fire("LOOT_READY", s.autoLoot == "1")
    return s.taken
  end
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  return t
end

describe("Fast loot", function()
  local function items(n)
    local out = {}
    for i = 1, n do out[i] = { kind = "item" } end
    return out
  end

  it("does nothing while it is off", function()
    local t = looting({ slots = items(3), conv = {} })
    expect(t.loot()).toEqual({})
  end)

  it("takes every slot at once when the game loots by itself, leaving locked ones", function()
    local t = looting({ slots = { { kind = "item" }, { kind = "money" }, { kind = "item", locked = true }, { kind = "item" } } })
    expect(t.loot()).toEqual({ 4, 2, 1 })
    expect(t.ctl.errors).toEqual({})
  end)

  it("follows the auto-loot key: Shift with Auto Loot on opens the window, Shift with it off loots", function()
    local t = looting({ slots = items(2) })
    t.s.shift = true
    expect(t.loot()).toEqual({})
    t.ctl.Advance(1)
    t.s.autoLoot = "0"
    expect(t.loot(items(2))).toEqual({ 2, 1 })
    t.ctl.Advance(1)
    t.s.shift = false
    expect(t.loot(items(2))).toEqual({})
  end)

  it("leaves items in the window when the bags are full", function()
    local t = looting({ slots = { { kind = "item" }, { kind = "money" }, { kind = "item" } }, free = 0 })
    expect(t.loot()).toEqual({ 2 })
  end)

  it("ignores a second event for the same window", function()
    local t = looting({ slots = items(2) })
    expect(t.loot()).toEqual({ 2, 1 })
    expect(t.loot(items(2))).toEqual({})
    t.ctl.Advance(0.5)
    expect(t.loot(items(2))).toEqual({ 2, 1 })
  end)

  it("stays out in safe mode", function()
    local t = looting({ slots = items(2) })
    t.ns.Integrations:SetSafeMode(true)
    expect(t.loot()).toEqual({})
  end)

  it("reports the window in /craftbuddy debug loot, in both languages", function()
    local t = looting({ slots = { { kind = "item" }, { kind = "money", locked = true } }, conv = {} })
    local out = t.run("debug loot")
    expect(out).toContain("Auto Loot option: on · loots by itself now: yes · fast loot: off · free bag slots: 16")
    expect(out).toContain("Slots: 1 item, 2 money (locked)")
    expect(out).toContain("Fast loot would take: 1")
    t.s.slots = {}
    expect(t.run("debug loot")).toContain("No loot window is open.")
    t.ns.Locale:Set("trTR")
    expect(t.run("debug loot")).toContain("Açık yağma penceresi yok.")
  end)
end)
