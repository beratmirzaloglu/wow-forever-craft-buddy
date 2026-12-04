-- The queue's shopping list in Auctionator (user request 2026-12-04): AuctionatorQueue.lua keeps a list
-- "CraftBuddy · <profession> queue" of what the queue misses, written again when the queue changes and when the
-- auction house opens, dropped when the queue is empty; the List tab's Send makes a list of its own beside it.

local AUCTION = { [2996] = 60, [2589] = 12, [2320] = 25 }
local lists, deleted = {}, {}
local env, ctl = T.WoW.NewEnv({ globals = {
  UISpecialFrames = {},
  UnitName = function() return "Ayla" end,
  GetRealmName = function() return "Forever" end,
  GetProfessions = function() return 1 end,
  GetProfessionInfo = function() return "Tailoring", nil, 60, 75, 0, 0, 197 end,
  Auctionator = { API = { v1 = {
    GetAuctionPriceByItemID = function(_, id) return AUCTION[id] end,
    CreateShoppingList = function(_, name, terms) lists[name] = terms end,
    DeleteShoppingList = function(_, name) lists[name] = nil; deleted[#deleted + 1] = name end,
    GetAllShoppingListNames = function()
      local out = {}
      for name in pairs(lists) do out[#out + 1] = name end
      return out
    end,
    ConvertToSearchString = function(_, t) return t.searchString .. ":" .. t.quantity end,
  } } },
} })
ctl.loadedAddons.Auctionator = true
local ns = T.WoW.Load(env, T.WoW.ReadToc())
env.C_Item = env.C_Item or {}
env.C_Item.GetItemInfo = function(id) return "Item " .. tostring(id), nil, 1 end
ctl.Fire("ADDON_LOADED", "CraftBuddy")
ctl.Fire("PLAYER_LOGIN")
ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
local P = ns.Modules.Professions
local AQ = P.AuctionatorQueue
local NAME = "CraftBuddy · Tailoring queue"

local function names()
  local out = {}
  for name in pairs(lists) do out[#out + 1] = name end
  table.sort(out)
  return out
end

describe("The queue's list in Auctionator", function()
  local Chars = ns.Services.Characters
  local knownSet = Chars.KnownSet

  it("is off in these specs, and listens to nothing then", function()
    expect(P.Module.db.guide.auctionatorQueue).toBe(false)
    P.Queue:Add(3755, 2, 197, "Linen Bag")
    ctl.Advance(2)
    expect(names()).toEqual({})
    P.Queue:Clear(197)
  end)

  it("follows the queue: written on a change, again when the auction house opens, gone with the queue", function()
    Chars.KnownSet = function(_, line) if line == 197 then return { [3755] = true } end end
    ns.DB:Set(P.Module.PATH .. "guide.auctionatorQueue", true)
    expect(AQ.NameFor(197)).toBe(NAME)
    P.Queue:Add(3755, 2, 197, "Linen Bag")
    ctl.Advance(2)
    expect(names()).toEqual({ NAME })
    local terms = lists[NAME]
    expect(#terms > 0).toBe(true)
    -- more queued: the same list, more of it
    P.Queue:Add(3755, 3, 197, "Linen Bag")
    ctl.Advance(2)
    expect(names()).toEqual({ NAME })
    local before = lists[NAME]
    lists[NAME] = nil -- the player deleted it in Auctionator: the auction house opening writes it again
    ctl.Fire("AUCTION_HOUSE_SHOW")
    ctl.Advance(2)
    expect(lists[NAME]).toEqual(before)
    P.Queue:Clear(197)
    ctl.Advance(2)
    expect({ names(), deleted[#deleted] }).toEqual({ {}, NAME })
    Chars.KnownSet = knownSet
  end)

  it("lets the List tab's Send make a list of its own beside the queue's", function()
    Chars.KnownSet = function(_, line) if line == 197 then return { [3755] = true } end end
    P.Queue:Add(3755, 2, 197, "Linen Bag")
    ctl.Advance(2)
    ns.UI.MainFrame:Open("Prof:TAILORING")
    ctl.Advance(1)
    local page = P.ProfPage:GetPage("TAILORING")
    page:SelectTab("list")
    ctl.Advance(1)
    local q = page:GetTabFrame("queue")
    expect(q.send:IsShown()).toBe(true)
    q.send:GetScript("OnClick")(q.send, "LeftButton")
    local all = names()
    expect(#all).toBe(2)
    expect(lists[NAME] ~= nil).toBe(true)
    local other = all[1] == NAME and all[2] or all[1]
    expect(other:match("^CraftBuddy · Tailoring ") ~= nil).toBe(true)
    P.Queue:Clear(197)
    ctl.Advance(2)
    expect(lists[NAME]).toBeNil()
    ns.DB:Set(P.Module.PATH .. "guide.auctionatorQueue", false)
    Chars.KnownSet = knownSet
  end)
end)
