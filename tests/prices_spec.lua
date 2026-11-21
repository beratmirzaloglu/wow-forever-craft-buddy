-- Services/Prices (docs/24-FEATURE-PROFESSIONS.md §Değer, ADR-041): the auction price from
-- Auctionator when it is loaded, switched on and knows the item, else the vendor price.

local VENDOR = { [2770] = 5, [6303] = 1, [2589] = 13 } -- copper Ore, Raw Slitherskin Mackerel, Linen Cloth

local function start(opts)
  opts = opts or {}
  local calls = {}
  local globals = {
    UISpecialFrames = {},
    C_Item = {
      GetItemInfo = function(id)
        if VENDOR[id] then return "Item " .. id, "|Hitem:" .. id .. "|h", 1, 1, 1, "", "", 20, "", 134400, VENDOR[id] end
      end,
    },
  }
  if opts.auctionator then
    globals.Auctionator = { API = { v1 = {
      GetAuctionPriceByItemID = function(caller, id)
        calls[#calls + 1] = caller
        return opts.auctionator[id]
      end,
    } } }
  end
  local env, ctl = T.WoW.NewEnv({ globals = globals })
  if opts.auctionator then ctl.loadedAddons.Auctionator = true end
  env.CraftBuddyDB = opts.saved
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  return ns.Services.Prices, ns, calls
end

describe("Prices", function()
  it("picks the auction price when there is one, else the vendor price", function()
    local Prices = start()
    expect({ Prices.Pick("auction", 120, 5) }).toEqual({ 120, "auction" })
    expect({ Prices.Pick("auction", nil, 5) }).toEqual({ 5, "vendor" })
    expect({ Prices.Pick("auction", 0, 5) }).toEqual({ 5, "vendor" })
    expect({ Prices.Pick("vendor", 120, 5) }).toEqual({ 5, "vendor" })
    expect(Prices.Pick("auction", nil, 0)).toBeNil()
  end)

  it("values a fishing container by what it holds on average, the contents worth most at today's price", function()
    local Prices, ns = start({ auctionator = { [4339] = 3000 } }) -- Mageweave Cloth at 30 silver
    local trunk = ns.Data.Containers[21150] -- Iron Bound Trunk
    expect({ trunk[1], trunk[2] > 1000 }).toEqual({ 150, true }) -- 1 s 50 c of money, over 10 silver at a vendor
    expect(Prices.ContainerEstimate({ 50, 200, { 1, 0.5, 100, 2, 2, 10 } }, function(id) return ({ [1] = 300 })[id] end))
      .toBe(300) -- 200 + 0.5 × (300 - 100); item 2 has no price now: its vendor price stays
    local vendorOnly = Prices:ContainerValue(21150, "vendor")
    expect(vendorOnly).toBe(trunk[2])
    expect(Prices:ContainerValue(21150, "auction") > vendorOnly).toBe(true) -- the cloth sells for more there
    expect(Prices:ContainerValue(2589, "auction")).toBeNil() -- not a container
  end)

  it("uses vendor prices without Auctionator", function()
    local Prices, ns = start()
    expect({ Prices:HasAuction(), ns.Integrations:GetState("auctionator") }).toEqual({ false, "not_detected" })
    expect({ Prices:Value(2770, "auction") }).toEqual({ 5, "vendor" })
  end)

  it("asks Auctionator as CraftBuddy, and falls back per item", function()
    local Prices, ns, calls = start({ auctionator = { [2770] = 95 } })
    expect({ Prices:HasAuction(), ns.Integrations:GetState("auctionator") }).toEqual({ true, "active" })
    expect({ Prices:Value(2770, "auction") }).toEqual({ 95, "auction" })
    expect({ Prices:Value(2589, "auction") }).toEqual({ 13, "vendor" })
    expect({ Prices:Value(2770, "vendor") }).toEqual({ 5, "vendor" })
    expect(calls[1]).toBe("CraftBuddy")
  end)

  it("leaves Auctionator alone when the player switches the integration off", function()
    local Prices, ns, calls = start({ auctionator = { [2770] = 95 } })
    ns.Integrations:SetEnabled("auctionator", false)
    expect({ Prices:HasAuction(), Prices:Value(2770, "auction") }).toEqual({ false, 5, "vendor" })
    expect(#calls).toBe(0)
  end)
end)
