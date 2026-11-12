-- Services/Characters and the cost side of Services/Prices (C2-1, C2-2, docs/26 §10.3, §12.3): every character's
-- professions, known recipes and cooldowns kept for the account, listening only while a feature uses it; vendor
-- prices from the list and from open vendors, the cheapest source, what a product brings back.

local merchant = {}
local recipes = {
  { recipeID = 2393, name = "Simple Chest", learned = true, cd = nil },
  { recipeID = 18560, name = "Mooncloth", learned = true, cd = 3600 },
}
local itemClass = { [2589] = { 7, 5 }, [2320] = { 7, 5 }, [2996] = { 7, 5 } }
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  GetProfessions = function() return 1 end,
  GetProfessionInfo = function() return "Tailoring", nil, 142, 150, 0, 0, 197 end,
  C_TradeSkillUI = {
    IsTradeSkillReady = function() return true end,
    GetAllRecipeIDs = function() local ids = {} for i, r in ipairs(recipes) do ids[i] = r.recipeID end return ids end,
    GetRecipeInfo = function(id) for _, r in ipairs(recipes) do if r.recipeID == id then return r end end end,
    GetBaseProfessionInfo = function() return { skillLevel = 142, maxSkillLevel = 150, professionID = 197 } end,
    GetRecipeCooldown = function(id) for _, r in ipairs(recipes) do if r.recipeID == id then return r.cd end end end,
  },
  GetItemInfoInstant = function(id) local c = itemClass[id]; if c then return id, nil, nil, nil, 134400, c[1], c[2] end end,
  GetItemInfo = function(id) if id == 2575 then return "Linen Shirt", nil, 1, 5, 1, nil, nil, 1, nil, 134400, 9 end end,
  GetMerchantNumItems = function() return #merchant end,
  GetMerchantItemID = function(i) return merchant[i].id end,
  GetMerchantItemInfo = function(i) local m = merchant[i]; return m.name, nil, m.price, m.stack or 1, m.available, true, true, false end,
} })
local Characters, Prices = ns.Services.Characters, ns.Services.Prices

describe("Characters", function()
  it("listens to nothing until a feature uses it", function()
    expect(Characters:IsListening()).toBe(false)
    expect(#Characters:List()).toBe(0)
  end)

  it("keeps this character's professions once used", function()
    Characters:Use("test")
    local me, key = Characters:Me()
    expect({ key, me.professions.TAILORING }).toEqual({ "Ayla - Forever", { rank = 142, max = 150 } })
    expect(Characters:List()[1].name).toBe("Ayla")
  end)

  it("saves the known recipes and cooldowns of an open profession window", function()
    ctl.Fire("TRADE_SKILL_SHOW")
    ctl.Advance(1)
    local me = Characters:Me()
    expect({ me.recipes[197][2393], me.recipes[197][18560], Characters:KnownSet(197)[2393] }).toEqual({ true, true, true })
    expect({ me.cooldowns[18560] ~= nil, me.cooldowns[18560].line, me.cooldowns[2393] }).toEqual({ true, 197, nil })
  end)

  it("names the other characters who know a recipe", function()
    ns.DB:Get("characters")["Bren - Forever"] = { recipes = { [197] = { [2393] = true } }, professions = {}, cooldowns = {} }
    expect({ Characters:Knows(2393), Characters:Knows(18560) }).toEqual({ { "Bren" }, {} })
    local names = {}
    for i, c in ipairs(Characters:List()) do names[i] = c.name end
    expect(names).toEqual({ "Ayla", "Bren" })
  end)

  it("stops listening when the last feature lets it go", function()
    Characters:Release("test")
    expect(Characters:IsListening()).toBe(false)
  end)
end)

describe("Prices: costs", function()
  it("picks the cheaper of vendor and auction", function()
    expect({ Prices.Cheapest(10, 40) }).toEqual({ 10, "vendor" })
    expect({ Prices.Cheapest(50, 40) }).toEqual({ 40, "auction" })
    expect({ Prices.Cheapest(nil, 40) }).toEqual({ 40, "auction" })
    expect(Prices.Cheapest(nil, 0)).toBeNil()
  end)

  it("knows the list's vendor prices, and the price an open vendor asks wins", function()
    expect({ Prices:VendorBuy(2320) }).toEqual({ 10, "list" })
    merchant = { { id = 2320, name = "Coarse Thread", price = 9, available = -1 }, { id = 9999, name = "Rare", price = 500, available = 2 } }
    Prices:Use("test")
    ctl.Fire("MERCHANT_SHOW")
    expect({ Prices:VendorBuy(2320) }).toEqual({ 9, "seen" })
    expect(Prices:VendorBuy(9999)).toBeNil() -- limited stock is not a price you can count on
    Prices:Release("test")
  end)

  it("counts gathered goods as free in gather mode", function()
    expect({ Prices:Cost(2589, "gather") }).toEqual({ 0, "gather" })
    expect({ Prices:Cost(2320, "gather") }).toEqual({ 0, "gather" }) -- cloth, even if a vendor sells it
    expect({ Prices:Cost(2320, "cheapest") }).toEqual({ 9, "vendor" })
    expect(Prices:Cost(2589, "cheapest")).toBeNil()
  end)

  it("says what a product brings back from the vendor", function()
    expect({ Prices:Sale(2575, false) }).toEqual({ 9, "vendor" })
    expect(Prices:Sale(1, false)).toBeNil()
    expect(ctl.errors).toEqual({})
  end)
end)

describe("Characters: the alts' reagents", function()
  it("counts what the other characters hold in bags and bank", function()
    ns.DB:Get("characters")["Cora - Forever"] = { bags = { [2589] = 12 }, bank = { [2589] = 8, [2592] = 3 }, professions = {}, recipes = {}, cooldowns = {} }
    local n, who = Characters:AltCount(2589)
    expect({ n, who }).toEqual({ 20, { "Cora 20" } })
    expect((Characters:AltCount(1))).toBe(0)
  end)
end)
