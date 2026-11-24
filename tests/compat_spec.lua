local function setup(globals)
  local env, ctl = T.WoW.NewEnv({ globals = globals })
  local ns = T.WoW.Load(env, { "Core/Init.lua", "Core/Util.lua", "Core/Compat.lua" })
  return ns.Compat, env, ctl
end

local function vector(x, y)
  return { GetXY = function() return x, y end }
end

describe("Compat probing", function()
  it("turns every flag false on a client without the APIs, without errors", function()
    local Compat, _, ctl = setup()
    Compat:Probe()
    expect(Compat.probed).toBe(true)
    expect(Compat.has.ContextMenu).toBe(false)
    expect(Compat.has.MinimapViewRadius).toBe(false)
    expect(Compat.has.SecretValues).toBe(false)
    expect(ctl.errors).toEqual({})
  end)

  it("detects APIs that exist", function()
    local Compat = setup({
      MenuUtil = { CreateContextMenu = function() end },
      C_Minimap = { GetViewRadius = function() return 150 end },
    })
    Compat:Probe()
    expect(Compat.has.ContextMenu).toBe(true)
    expect(Compat.has.MinimapViewRadius).toBe(true)
    expect(Compat.has.UserWaypoint).toBe(false)
  end)

  it("summarises available and missing flags", function()
    local Compat = setup({ MenuUtil = { CreateContextMenu = function() end } })
    Compat:Probe()
    local available, total, missing = Compat:Summary()
    expect(total).toBe(available + #missing)
    expect(missing).toContain("UserWaypoint")
    expect(missing).never.toContain("ContextMenu")
  end)
end)

describe("Compat wrappers", function()
  it("IsSecret is false without issecretvalue and honours it when present", function()
    local Compat = setup()
    expect(Compat.IsSecret("x")).toBe(false)
    local SECRET = {}
    local Compat2 = setup({ issecretvalue = function(v) return v == SECRET end })
    expect(Compat2.IsSecret(SECRET)).toBe(true)
    expect(Compat2.IsSecret("x")).toBe(false)
  end)

  it("CoinText uses the client's helper, else writes gold, silver and copper itself", function()
    expect(setup({ GetCoinTextureString = function(c) return c .. "!" end }).CoinText(132)).toBe("132!")
    local viaCurrency = setup({ C_CurrencyInfo = { GetCoinTextureString = function(c) return "cur" .. c end } })
    expect(viaCurrency.CoinText(5)).toBe("cur5")
    local Compat = setup() -- Forever: no helper at all (V55)
    local icons = Compat.COIN_ICONS
    expect(Compat.CoinText(132)).toBe("1" .. icons.silver .. " 32" .. icons.copper)
    expect(Compat.CoinText(30000)).toBe("3" .. icons.gold)
    expect(Compat.CoinText(nil)).toBe(nil)
    expect(setup({ GetCoinTextureString = function() error("boom") end }).CoinText(7)).toBe("7" .. icons.copper)
  end)

  it("IsSpellKnown accepts any source that reports the spell", function()
    local Compat = setup({
      C_SpellBook = { IsSpellKnown = function() return false end },
      IsPlayerSpell = function(id) return id == 201 end,
    })
    expect(Compat.IsSpellKnown(201)).toBe(true)
    expect(Compat.IsSpellKnown(202)).toBe(false)
  end)

  it("IsSpellKnown survives missing and raising APIs", function()
    expect(setup().IsSpellKnown(201)).toBe(false)
    local Compat = setup({ C_SpellBook = { IsSpellKnown = function() error("bad args") end } })
    expect(Compat.IsSpellKnown(201)).toBe(false)
  end)

  it("reads spell names and icons from C_Spell", function()
    local Compat = setup({
      C_Spell = { GetSpellInfo = function(id) return { name = "Swords", iconID = 135321 } end },
    })
    expect(Compat.GetSpellName(201)).toBe("Swords")
    expect(Compat.GetSpellIcon(201)).toBe(135321)
    expect(setup().GetSpellName(201)).toBeNil()
  end)

  it("returns the player map position, or nil when unavailable", function()
    local Compat = setup({
      C_Map = {
        GetBestMapForUnit = function() return 1453 end,
        GetPlayerMapPosition = function() return vector(0.57, 0.58) end,
      },
    })
    local mapID, x, y = Compat.GetPlayerMapPosition()
    expect(mapID).toBe(1453)
    expect(x).toBe(0.57)
    expect(y).toBe(0.58)

    local inInstance = setup({
      C_Map = { GetBestMapForUnit = function() return 1453 end, GetPlayerMapPosition = function() return nil end },
    })
    expect(inInstance.GetPlayerMapPosition()).toBeNil()
    expect(setup().GetPlayerMapPosition()).toBeNil()
  end)

  it("extracts NPC ids from creature GUIDs only", function()
    local Compat = setup()
    expect(Compat.NpcIdFromGUID("Creature-0-1465-0-2105-11867-000012ABCD")).toBe(11867)
    expect(Compat.NpcIdFromGUID("Player-1234-0ABCDEF0")).toBeNil()
    expect(Compat.NpcIdFromGUID(nil)).toBeNil()
    local SECRET = {}
    local Guarded = setup({ issecretvalue = function(v) return v == SECRET end })
    expect(Guarded.NpcIdFromGUID(SECRET)).toBeNil()
  end)

  it("defaults the minimap shape to ROUND", function()
    expect(setup().GetMinimapShape()).toBe("ROUND")
    expect(setup({ GetMinimapShape = function() return "SQUARE" end }).GetMinimapShape()).toBe("SQUARE")
    expect(setup({ GetMinimapShape = function() error("x") end }).GetMinimapShape()).toBe("ROUND")
  end)

  it("reads the minimap radius only when sensible", function()
    expect(setup().GetMinimapRadius()).toBeNil()
    expect(setup({ C_Minimap = { GetViewRadius = function() return 233.3 end } }).GetMinimapRadius()).toBe(233.3)
    expect(setup({ C_Minimap = { GetViewRadius = function() return 0 end } }).GetMinimapRadius()).toBeNil()
  end)

  it("checks addon state through C_AddOns", function()
    local Compat, _, ctl = setup()
    ctl.loadedAddons.TomTom = true
    expect(Compat.IsAddOnLoaded("TomTom")).toBe(true)
    expect(Compat.IsAddOnLoaded("Questie")).toBe(false)
  end)
end)

describe("Compat.MapToWorld", function()
  local function api(continentID, wx, wy)
    local seen = {}
    local C_Map = {
      GetWorldPosFromMapPos = function(mapID, position)
        seen.mapID, seen.position = mapID, position
        return continentID, wx and vector(wx, wy) or nil
      end,
    }
    return C_Map, seen
  end

  it("returns continent and world coordinates, continent 0 included", function()
    local C_Map = api(0, -8913.2, 554.6)
    local Compat = setup({ C_Map = C_Map })
    expect({ Compat.MapToWorld(1453, 0.5, 0.5) }).toEqual({ 0, -8913.2, 554.6 })
  end)

  it("passes a Vector2D when the client has CreateVector2D, a plain table otherwise", function()
    local C_Map, seen = api(1, 1, 2)
    local Compat = setup({ C_Map = C_Map, CreateVector2D = function(x, y) return { x = x, y = y, isVector = true } end })
    Compat.MapToWorld(1411, 0.25, 0.75)
    expect(seen.mapID).toBe(1411)
    expect(seen.position).toEqual({ x = 0.25, y = 0.75, isVector = true })

    C_Map, seen = api(1, 1, 2)
    Compat = setup({ C_Map = C_Map })
    Compat.MapToWorld(1411, 0.25, 0.75)
    expect(seen.position).toEqual({ x = 0.25, y = 0.75 })
  end)

  it("returns nil for missing APIs, errors and maps without a world position", function()
    expect(setup().MapToWorld(1453, 0.5, 0.5)).toBeNil()
    expect(setup({ C_Map = api(nil) }).MapToWorld(9999, 0.5, 0.5)).toBeNil()
    local failing = { GetWorldPosFromMapPos = function() error("bad map") end }
    expect(setup({ C_Map = failing }).MapToWorld(1453, 0.5, 0.5)).toBeNil()
  end)
end)

describe("Compat merchant actions (Conveniences)", function()
  it("gives safe answers on a client without the APIs", function()
    local Compat, _, ctl = setup()
    expect({ Compat.GetRepairCost() }).toEqual({ 0, false })
    expect(Compat.RepairAll(true)).toBe(false)
    expect(Compat.GetMoney()).toBeNil()
    expect(Compat.GetGuildRepairInfo()).toEqual({ inGuild = false })
    expect({ Compat.GetBagItems() }).toEqual({ {}, 0, 0 })
    expect(Compat.GetItemSellPrice(6948)).toBeNil()
    expect(Compat.IsMerchantOpen()).toBeNil()
    expect(Compat.SellBagItem(0, 1)).toBe(false)
    expect(Compat.GetBuybackCount()).toBeNil()
    expect(Compat.GetCursorItem()).toBeNil()
    expect(Compat.IsShiftKeyDown()).toBe(false)
    Compat.ClearCursor()
    Compat.RequestItem(6948)
    expect(ctl.errors).toEqual({})
  end)

  it("reads the repair cost and repairs from the guild bank or the player's gold", function()
    local calls = {}
    local Compat = setup({
      GetRepairAllCost = function() return 12345, true end,
      RepairAllItems = function(guild) calls[#calls + 1] = guild end,
    })
    expect({ Compat.GetRepairCost() }).toEqual({ 12345, true })
    expect({ Compat.RepairAll(true), Compat.RepairAll() }).toEqual({ true, true })
    expect(calls).toEqual({ true, false })
    local failing = setup({ RepairAllItems = function() error("not at a merchant") end })
    expect(failing.RepairAll(false)).toBe(false)
  end)

  it("reads guild repair facts, -1 meaning no withdraw limit", function()
    local SECRET = {}
    local Compat = setup({
      IsInGuild = function() return true end,
      CanGuildBankRepair = function() return true end,
      GetGuildBankWithdrawMoney = function() return -1 end,
      GetGuildBankMoney = function() return SECRET end,
      GetMoney = function() return 500 end,
      issecretvalue = function(v) return v == SECRET end,
    })
    expect(Compat.GetGuildRepairInfo()).toEqual({ inGuild = true, canRepair = true, withdraw = -1 })
    expect(Compat.GetMoney()).toBe(500)
    local noRight = setup({ IsInGuild = function() return true end, CanGuildBankRepair = function() return false end })
    expect(noRight.GetGuildRepairInfo()).toEqual({ inGuild = true, canRepair = false })
  end)

  it("lists bag items from the backpack and the equipped bags", function()
    local bags = {
      [0] = { { itemID = 6948, quality = 1, stackCount = 1, hyperlink = "|Hitem:6948|h[Hearthstone]|h" }, false },
      [1] = { { itemID = 3300, quality = 0, stackCount = 4, isLocked = true }, { itemID = 2589, quality = 1, hasNoValue = true } },
    }
    local Compat = setup({
      NUM_BAG_SLOTS = 4, NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5,
      C_Container = {
        GetContainerNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
        GetContainerItemInfo = function(bag, slot) return bags[bag] and bags[bag][slot] or nil end,
      },
    })
    expect(Compat.GetBagIDs()).toEqual({ 0, 1, 2, 3, 4, 5 })
    local items, bagCount, slots = Compat.GetBagItems()
    expect({ bagCount, slots }).toEqual({ 2, 4 })
    expect(items).toEqual({
      { bag = 0, slot = 1, itemID = 6948, quality = 1, count = 1, hasNoValue = false, locked = false, link = "|Hitem:6948|h[Hearthstone]|h" },
      { bag = 1, slot = 1, itemID = 3300, quality = 0, count = 4, hasNoValue = false, locked = true },
      { bag = 1, slot = 2, itemID = 2589, quality = 1, count = 1, hasNoValue = true, locked = false },
    })
    expect(setup().GetBagIDs()).toEqual({ 0, 1, 2, 3, 4 })
  end)

  it("reads a vendor price only for cached items", function()
    local requested = {}
    local Compat = setup({ C_Item = {
      GetItemInfo = function(id)
        if id == 3300 then return "Rabbit's Foot", "link", 0, 1, 0, "Junk", "Junk", 20, "", 133854, 9 end
      end,
      RequestLoadItemDataByID = function(id) requested[#requested + 1] = id end,
    } })
    expect(Compat.GetItemSellPrice(3300)).toBe(9)
    expect(Compat.GetItemSellPrice(4242)).toBeNil()
    Compat.RequestItem(4242)
    expect(requested).toEqual({ 4242 })
  end)

  it("sells a bag slot only outside combat and never when the client says no merchant is open", function()
    local used, open = {}, nil
    local Compat, _, ctl = setup({
      Enum = { PlayerInteractionType = { Merchant = 5 } },
      C_PlayerInteractionManager = { IsInteractingWithNpcOfType = function(kind) return kind == 5 and open end },
      C_Container = { UseContainerItem = function(bag, slot) used[#used + 1] = bag .. ":" .. slot end },
    })
    open = false
    expect({ Compat.IsMerchantOpen(), Compat.SellBagItem(0, 1) }).toEqual({ false, false })
    open = true
    expect({ Compat.IsMerchantOpen(), Compat.SellBagItem(0, 2) }).toEqual({ true, true })
    ctl.inCombat = true
    expect(Compat.SellBagItem(0, 3)).toBe(false)
    expect(used).toEqual({ "0:2" })

    -- Without the interaction manager the caller's own MERCHANT_SHOW state decides.
    local plain = setup({ C_Container = { UseContainerItem = function(bag, slot) used[#used + 1] = bag .. ":" .. slot end } })
    expect({ plain.IsMerchantOpen(), plain.SellBagItem(1, 1) }).toEqual({ nil, true })
    expect(used).toEqual({ "0:2", "1:1" })
  end)

  it("reads the item on the cursor and the buyback count", function()
    local cursor = { "item", 6948, "|Hitem:6948|h[Hearthstone]|h" }
    local cleared = 0
    local Compat = setup({
      GetCursorInfo = function() return cursor[1], cursor[2], cursor[3] end,
      ClearCursor = function() cleared = cleared + 1 end,
      GetNumBuybackItems = function() return 3 end,
      IsShiftKeyDown = function() return true end,
    })
    expect({ Compat.GetCursorItem() }).toEqual({ 6948, "|Hitem:6948|h[Hearthstone]|h" })
    cursor = { "spell", 133, "x" }
    expect(Compat.GetCursorItem()).toBeNil()
    Compat.ClearCursor()
    expect({ cleared, Compat.GetBuybackCount(), Compat.IsShiftKeyDown() }).toEqual({ 1, 3, true })
  end)
end)

describe("Compat quest objectives and loot sources (the glows learn quest objects, 2026-11-24)", function()
  it("reads the quest log's objectives with their kind and count, and the unfinished texts", function()
    local Compat = setup({ C_QuestLog = {
      GetNumQuestLogEntries = function() return 3 end,
      GetInfo = function(i) return ({ { isHeader = true, title = "Elwynn" }, { questID = 100 }, { questID = 101 } })[i] end,
      GetQuestObjectives = function(id)
        if id == 100 then return { { text = "Wood Bundle: 3/8", type = "item", numFulfilled = 3, numRequired = 8, finished = false } } end
        return { { text = "Kobold slain: 5/5", type = "monster", numFulfilled = 5, numRequired = 5, finished = true } }
      end,
    } })
    local list = Compat.GetQuestObjectives()
    expect({ #list, list[1].key, list[1].type, list[1].have, list[1].need, list[2].finished })
      .toEqual({ 2, "100:1", "item", 3, 8, true })
    expect(Compat.GetQuestObjectiveTexts()).toEqual({ "Wood Bundle: 3/8" })
  end)

  it("names where each loot slot came from, and whether the game calls it a quest item", function()
    local Compat = setup({
      GetNumLootItems = function() return 2 end,
      GetLootSlotInfo = function(i)
        if i == 1 then return 134400, "Wood Bundle", 1, nil, 1, false, true end
        return 134400, "Linen Cloth", 2, nil, 1, false, false
      end,
      GetLootSourceInfo = function(i)
        if i == 1 then return "GameObject-0-1-2-3-621767-AB", 1 end
        return "Creature-0-1-2-3-299-AB", 1, "Creature-0-1-2-3-299-CD", 1
      end,
    })
    expect(Compat.GetLootSources()).toEqual({
      { name = "Wood Bundle", quest = true, guids = { "GameObject-0-1-2-3-621767-AB" } },
      { name = "Linen Cloth", quest = false, guids = { "Creature-0-1-2-3-299-AB", "Creature-0-1-2-3-299-CD" } },
    })
    expect(setup().GetLootSources()).toEqual({})
  end)
end)
