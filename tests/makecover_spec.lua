-- Make it yourself (user report 2026-11-26): the queue asked for 90 Bolts of Linen Cloth from the auction house, when
-- two Linen Cloth make one for less, and sent Coarse Thread to Auctionator, when a vendor sells it for 10 copper.
-- Logic.MakeCover, Logic.CheapestEach, CraftViews.AuctionNeeds and the Queue tab.

-- The Queue tab of a tailor who knows Bolt of Linen Cloth, with Linen Bags queued; Auctionator knows the prices.
local AUCTION = { [2996] = 60, [2589] = 12, [2320] = 25 }
local env, ctl = T.WoW.NewEnv({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  GetProfessions = function() return 1 end,
  GetProfessionInfo = function() return "Tailoring", nil, 60, 75, 0, 0, 197 end,
  Auctionator = { API = { v1 = {
    GetAuctionPriceByItemID = function(_, id) return AUCTION[id] end,
    CreateShoppingList = function() end,
    ConvertToSearchString = function(_, t) return t.searchString end,
  } } },
} })
ctl.loadedAddons.Auctionator = true
local ns = T.WoW.Load(env, T.WoW.ReadToc())
ctl.Fire("ADDON_LOADED", "CraftBuddy")
ctl.Fire("PLAYER_LOGIN")
ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
local P = ns.Modules.Professions
local Logic = P.Logic

describe("Logic.MakeCover", function()
  local BOLT, LINEN, THREAD = 2996, 2589, 2320
  local makes = { [BOLT] = { { spell = 2963, made = 1, reagents = { { itemID = LINEN, count = 2 } }, line = 197 } } }

  local function list(reagents, have)
    return Logic.ShoppingList(reagents, function(id) return have[id] or 0 end)
  end
  local function byId(l)
    local out = {}
    for _, e in ipairs(l) do out[e.itemID] = e end
    return out
  end

  it("makes what costs less to make than to buy, and buys its reagents instead", function()
    local prices = { [BOLT] = 50, [LINEN] = 10, [THREAD] = 10 }
    local have = { [BOLT] = 3, [LINEN] = 6 }
    local l = list({ [BOLT] = 93, [THREAD] = 93 }, have)
    Logic.MakeCover(l, makes, function(id) return prices[id] end, function(id) return have[id] or 0 end)
    local e = byId(l)
    expect({ e[BOLT].missing, e[BOLT].make.casts, e[BOLT].make.each, e[BOLT].make.save }).toEqual({ 0, 90, 20, 2700 })
    expect({ e[LINEN].need, e[LINEN].have, e[LINEN].missing, e[LINEN].from }).toEqual({ 180, 6, 174, { BOLT } })
    expect(e[THREAD].missing).toBe(93)
    expect(l.makes).toEqual({ { itemID = BOLT, spell = 2963, line = 197, casts = 90, depth = 0 } })
    expect(l[1].missing > 0).toBe(true) -- what is still missing comes first
  end)

  it("adds to a reagent the list already needs", function()
    local prices = { [BOLT] = 50, [LINEN] = 10 }
    local l = list({ [BOLT] = 10, [LINEN] = 5 }, {})
    Logic.MakeCover(l, makes, function(id) return prices[id] end, function() return 0 end)
    local e = byId(l)
    expect({ e[LINEN].need, e[LINEN].missing, #l }).toEqual({ 25, 25, 2 })
  end)

  it("buys what is cheaper to buy, makes what cannot be bought, and leaves out a recipe on a cooldown", function()
    local l = list({ [BOLT] = 10 }, {})
    Logic.MakeCover(l, makes, function(id) return ({ [BOLT] = 15, [LINEN] = 10 })[id] end, function() return 0 end)
    expect({ l[1].make, l[1].missing }).toEqual({ nil, 10 })
    l = list({ [BOLT] = 10 }, {})
    Logic.MakeCover(l, makes, function(id) return id == LINEN and 10 or nil end, function() return 0 end)
    expect({ byId(l)[BOLT].make.save, byId(l)[BOLT].missing }).toEqual({ nil, 0 }) -- no price to buy it: made
    l = list({ [BOLT] = 10 }, {})
    Logic.MakeCover(l, makes, function() return nil end, function() return 0 end)
    expect(l[1].make).toBeNil() -- the reagents have no price either
    local mooncloth = { [14342] = { { spell = 18560, made = 1, reagents = { { itemID = 14256, count = 2 } }, line = 197 } } }
    l = list({ [14342] = 4 }, {})
    Logic.MakeCover(l, mooncloth, function(id) return id == 14256 and 1 or 1000 end, function() return 0 end)
    expect(l[1].make).toBeNil()
  end)

  it("goes down a step (bolts from cloth for a bag made from bolts), not forever", function()
    local BAG = 4238
    local m = { [BOLT] = makes[BOLT],
      [BAG] = { { spell = 3755, made = 1, reagents = { { itemID = BOLT, count = 3 }, { itemID = THREAD, count = 3 } }, line = 197 } } }
    local prices = { [BAG] = 1000, [BOLT] = 50, [LINEN] = 10, [THREAD] = 10 }
    local l = list({ [BAG] = 2 }, {})
    Logic.MakeCover(l, m, function(id) return prices[id] end, function() return 0 end)
    local e = byId(l)
    expect({ e[BAG].make.casts, e[BOLT].make.casts, e[LINEN].missing, e[THREAD].missing }).toEqual({ 2, 6, 12, 6 })
    expect({ l.makes[1].itemID, l.makes[2].itemID }).toEqual({ BOLT, BAG }) -- the bolts are made first
  end)

  it("prices a reagent at the cheaper of buying and making", function()
    expect(Logic.CheapestEach(BOLT, makes, function(id) return ({ [BOLT] = 50, [LINEN] = 10 })[id] end)).toBe(20)
    expect(Logic.CheapestEach(BOLT, makes, function(id) return ({ [BOLT] = 15, [LINEN] = 10 })[id] end)).toBe(15)
    expect(Logic.CheapestEach(LINEN, makes, function() return 10 end)).toBe(10)
  end)
end)

describe("Queue tab: make it yourself", function()
  local Chars = ns.Services.Characters
  local knownSet = Chars.KnownSet

  it("makes the bolts, buys the cloth, and sends only what the auction house sells cheaper to Auctionator", function()
    Chars.KnownSet = function(_, line) if line == 197 then return { [2963] = true, [3755] = true } end end
    P.Queue:Add(3755, 31, 197, "Linen Bag")
    ns.UI.MainFrame:Open("Prof:TAILORING")
    ctl.Advance(1)
    local page = P.ProfPage:GetPage("TAILORING")
    page:SelectTab("list")
    ctl.Advance(1)
    local q = page:GetTabFrame("queue")
    local e = {}
    for _, r in ipairs(q.list) do e[r.itemID] = r end
    expect({ e[2996].missing, e[2996].make and e[2996].make.casts }).toEqual({ 0, 93 })
    expect({ e[2589].missing, e[2320].missing }).toEqual({ 186, 93 })
    local ids = {}
    for i, r in ipairs(P.CraftViews.AuctionNeeds(q.list)) do ids[i] = r.itemID end
    expect(ids).toEqual({ 2589 }) -- Coarse Thread: a vendor's 10 copper beats the auction's 25
    expect({ q.make:IsShown(), q.send:IsShown() }).toEqual({ true, true })
    -- the button queues the bolts on top; then the queue makes them and asks for nothing more
    q.make:GetScript("OnClick")(q.make, "LeftButton")
    ctl.Advance(1)
    local rows = P.Queue:List(197)
    expect({ #rows, rows[1].entry.spell, rows[1].entry.count, rows[2].entry.spell }).toEqual({ 2, 2963, 93, 3755 })
    e = {}
    for _, r in ipairs(q.list) do e[r.itemID] = r end
    expect({ e[2996] and e[2996].missing or 0, e[2996] and e[2996].make, e[2589].missing, q.make:IsShown() })
      .toEqual({ 0, nil, 186, false })
    P.Queue:Clear(197)
    Chars.KnownSet = knownSet
  end)

  it("queues one make from its own row (user report 2026-11-28: \"make 6\" only said so)", function()
    Chars.KnownSet = function(_, line) if line == 197 then return { [2963] = true, [3755] = true } end end
    P.Queue:Add(3755, 31, 197, "Linen Bag")
    local page = P.ProfPage:GetPage("TAILORING")
    page:SelectTab("list")
    ctl.Advance(1)
    local q = page:GetTabFrame("queue")
    local row
    for _, r in ipairs(q.rows) do
      if r:IsShown() and r.tipItem == 2996 then row = r end
    end
    expect(row and row.onClick ~= nil).toBe(true)
    local tip = row.tip(row)
    expect(tip[#tip][1]).toBe("Click: queue it, at the top of the queue.")
    row:GetScript("OnClick")(row, "LeftButton")
    ctl.Advance(1)
    local rows = P.Queue:List(197)
    expect({ #rows, rows[1].entry.spell, rows[1].entry.count }).toEqual({ 2, 2963, 93 })
    P.Queue:Clear(197)
    Chars.KnownSet = knownSet
  end)
end)
