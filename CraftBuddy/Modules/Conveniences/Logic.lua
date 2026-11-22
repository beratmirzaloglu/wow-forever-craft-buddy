-- Pure rules of the Conveniences module (docs/13-FEATURE-CONVENIENCES.md "Saf mantık"): how to
-- pay for a repair, which bag items to sell, which loot slots to take and the one chat line after
-- a visit. No WoW API: every input is a parameter (tests/conveniences_spec.lua).
local ADDON_NAME, ns = ...

local ipairs, type, tonumber, math_min, math_max, table_sort, table_concat =
  ipairs, type, tonumber, math.min, math.max, table.sort, table.concat

ns.Modules.Conveniences = ns.Modules.Conveniences or {}
local Logic = {}
ns.Modules.Conveniences.Logic = Logic

Logic.POOR = 0 -- Enum.ItemQuality.Poor: "junk"
Logic.BUYBACK_SLOTS = 12 -- the merchant's buyback tab (V43)
Logic.SOURCES = { guildFirst = true, guildOnly = true, own = true }
Logic.DEFAULT_SOURCE = "guildFirst"
Logic.KEEP_MAX = 100 -- gold: the most the "keep at least" slider asks to leave

---------------------------------------------------------------------------
-- Repair
---------------------------------------------------------------------------

-- Copper the player may spend on repairs from the guild bank right now, by the rule Blizzard's
-- merchant window uses: the bank's money, capped by today's withdraw limit unless that is -1.
-- 0 outside a guild, without the rank's repair right and when the client gave no numbers.
--   guild = Compat.GetGuildRepairInfo(): { inGuild, canRepair, withdraw, money }
function Logic.GuildFunds(guild)
  if type(guild) ~= "table" or not guild.inGuild or not guild.canRepair then return 0 end
  local money, withdraw = guild.money or 0, guild.withdraw or 0
  if withdraw == -1 then return money end
  return math_min(withdraw, money)
end

-- How to pay for "repair all" at the open merchant.
--   s = { cost, canRepair, source = "guildFirst" | "guildOnly" | "own", playerMoney,
--         keep = copper the player's own repair must leave (0: none),
--         guild = { inGuild, canRepair, withdraw, money },
--         guildTried = true when a guild repair already ran this visit and left a cost }
-- -> "guild" | "own", or nil and the reason: "nothing" | "no_funds" | "reserve" | "no_guild" | "no_right" |
--    "guild_short". "reserve": the gold is there but paying would leave less than keep. An unknown source counts
--    as "guildFirst". Never partial: everything or nothing.
function Logic.RepairPlan(s)
  local cost = s.cost or 0
  if cost <= 0 or not s.canRepair then return nil, "nothing" end
  local source = Logic.SOURCES[s.source] and s.source or Logic.DEFAULT_SOURCE
  local money = s.playerMoney or 0
  local ownEnough = money - cost >= math_max(0, tonumber(s.keep) or 0)
  local ownShort = money >= cost and "reserve" or "no_funds"
  if source == "own" then
    if ownEnough then return "own" end
    return nil, ownShort
  end

  local guild = s.guild or {}
  if not s.guildTried and Logic.GuildFunds(guild) >= cost then return "guild" end
  if source == "guildFirst" then
    if ownEnough then return "own" end
    return nil, ownShort
  end
  if not guild.inGuild then return nil, "no_guild" end
  if not guild.canRepair then return nil, "no_right" end
  return nil, "guild_short"
end

---------------------------------------------------------------------------
-- Junk
---------------------------------------------------------------------------

local function stackValue(item)
  return item.sellPrice * (item.count or 1)
end

local function moreValuable(a, b)
  local va, vb = stackValue(a), stackValue(b)
  if va ~= vb then return va > vb end
  if a.bag ~= b.bag then return a.bag < b.bag end
  return a.slot < b.slot
end

-- Which bag items to sell.
--   items  { { bag, slot, itemID, quality, count, sellPrice (copper each; nil = not loaded yet),
--              hasNoValue }, ... }  (Compat.GetBagItems plus prices)
--   opts   { never = { [itemID] = true }, always = { [itemID] = true }, limit = n | nil }
-- -> { sell    = items to sell, most valuable stack first (bag, slot on a tie),
--      value   = copper they bring,
--      unknown = items that would be sold but whose price is not loaded yet (left this time),
--      held    = items over the limit, most valuable first (left for the next visit) }
-- Junk is grey (Poor) or on the "always" list; "never" wins over both; items without a vendor
-- price are never sold. Locked items are planned too: the seller retries them.
function Logic.JunkPlan(items, opts)
  opts = opts or {}
  local never, always = opts.never or {}, opts.always or {}
  local candidates = {}
  local plan = { sell = {}, value = 0, unknown = {}, held = {} }
  for _, item in ipairs(items or {}) do
    local id = item.itemID
    if (item.quality == Logic.POOR or always[id]) and not never[id] and not item.hasNoValue then
      if item.sellPrice == nil then
        plan.unknown[#plan.unknown + 1] = item
      elseif item.sellPrice > 0 then
        candidates[#candidates + 1] = item
      end
    end
  end
  table_sort(candidates, moreValuable)
  for _, item in ipairs(candidates) do
    if opts.limit and #plan.sell >= opts.limit then
      plan.held[#plan.held + 1] = item
    else
      plan.sell[#plan.sell + 1] = item
      plan.value = plan.value + stackValue(item)
    end
  end
  return plan
end

-- The list an item is on: "never" | "always" | nil.   junk = { never = {...}, always = {...} }
function Logic.ListedIn(junk, itemID)
  if junk.never[itemID] then return "never" end
  if junk.always[itemID] then return "always" end
  return nil
end

-- Puts an item on one list ("never" | "always") and takes it off the other; nil takes it off
-- both, so the usual rule (grey items are sold) applies again.
function Logic.SetListed(junk, itemID, list)
  junk.never[itemID] = (list == "never") or nil
  junk.always[itemID] = (list == "always") or nil
end

-- An item from what the player typed: a chat link ("|cff9d9d9d|Hitem:3300:...|h[Rabbit's Foot]|h|r")
-- or a bare item ID. -> itemID, link (nil for an ID), or nil.
function Logic.ParseItem(text)
  if type(text) ~= "string" then return nil end
  local id = text:match("|Hitem:(%d+)")
  if id then
    return tonumber(id), text:match("|c%x+|Hitem:.-|h|r") or text:match("|Hitem:.-|h")
  end
  id = text:match("^%s*(%d+)%s*$")
  return id and tonumber(id) or nil
end

---------------------------------------------------------------------------
-- Fast loot (13 §Hızlı yağma)
---------------------------------------------------------------------------

-- Loot slots to take now, highest index first.
--   slots = { { index, kind = "item" | "money" | "currency", locked } }  (Compat.GetLootSlots)
--   freeSlots = free bag slots, nil when unknown (no limit)
-- Locked slots (a roll, master loot) stay. Money and currency need no bag space and are always
-- taken; items are taken in slot order while a bag slot is free for each, so a full bag leaves the
-- rest in the window instead of raising "Inventory is full" for every slot.
function Logic.LootPlan(slots, freeSlots)
  local take, items = {}, 0
  for _, slot in ipairs(slots) do
    if not slot.locked then
      if slot.kind ~= "item" then
        take[#take + 1] = slot.index
      elseif freeSlots == nil or items < freeSlots then
        items = items + 1
        take[#take + 1] = slot.index
      end
    end
  end
  table_sort(take, function(a, b) return a > b end)
  return take
end

---------------------------------------------------------------------------
-- Summary
---------------------------------------------------------------------------

-- The one chat line after a visit, or nil when CraftBuddy did nothing worth saying.
--   result = { repairs = { { source = "guild" | "own", cost }, ... },  -- what was paid, in order
--              skipped = { reason, cost } | nil,                          -- a repair that did not happen
--              sold = n, earned = copper, held = n }                      -- junk sold / left
--   L      the locale proxy; money(copper) -> text (the module passes the client's coin text)
function Logic.Summary(result, L, money)
  local parts = {}
  local guildPaid, ownPaid = 0, 0
  for _, paid in ipairs(result.repairs or {}) do
    if paid.source == "guild" then
      guildPaid = guildPaid + (paid.cost or 0)
    else
      ownPaid = ownPaid + (paid.cost or 0)
    end
  end
  if guildPaid > 0 and ownPaid > 0 then
    parts[#parts + 1] = L:F("SUMMARY_REPAIR_SPLIT", { guild = money(guildPaid), own = money(ownPaid) })
  elseif guildPaid > 0 then
    parts[#parts + 1] = L:F("SUMMARY_REPAIR_GUILD", { money = money(guildPaid) })
  elseif ownPaid > 0 then
    parts[#parts + 1] = L:F("SUMMARY_REPAIR_OWN", { money = money(ownPaid) })
  end

  local skipped = result.skipped
  if skipped and skipped.reason and skipped.reason ~= "nothing" then
    parts[#parts + 1] = L:F("SUMMARY_REPAIR_SKIPPED", {
      cost = money(skipped.cost or 0), reason = L["CONV_REASON_" .. skipped.reason:upper()],
    })
  end
  if (result.sold or 0) > 0 then
    parts[#parts + 1] = L:P("SUMMARY_SOLD", result.sold, { money = money(result.earned or 0) })
  end
  if (result.held or 0) > 0 then
    parts[#parts + 1] = L:P("SUMMARY_HELD", result.held)
  end
  if #parts == 0 then return nil end
  return table_concat(parts, L.SUMMARY_JOIN)
end

---------------------------------------------------------------------------
-- Best food and drink at a vendor (P22-5, docs/13-FEATURE-CONVENIENCES.md §Yiyecek)
---------------------------------------------------------------------------

Logic.CONSUMABLE, Logic.FOOD_AND_DRINK = 0, 5 -- Enum.ItemClass.Consumable, its Food & Drink subclass
Logic.FOOD_SPELL, Logic.DRINK_SPELL = 433, 430 -- "Food", "Drink": their names in the client's language

-- "food" | "drink" | "both" for the name of the spell a Food & Drink item casts, nil for anything else
-- (a buff that is not eating or drinking). names = { food = "Food", drink = "Drink" } in the client's language.
function Logic.FoodKind(spellName, names)
  if type(spellName) ~= "string" or type(names) ~= "table" then return nil end
  local food = names.food and spellName:find(names.food, 1, true) ~= nil
  local drink = names.drink and spellName:find(names.drink, 1, true) ~= nil
  if food and drink then return "both" end
  if food then return "food" end
  if drink then return "drink" end
  return nil
end

local function better(a, b)
  if a.minLevel ~= b.minLevel then return a.minLevel > b.minLevel end
  if (a.itemLevel or 0) ~= (b.itemLevel or 0) then return (a.itemLevel or 0) > (b.itemLevel or 0) end
  if a.price ~= b.price then return a.price < b.price end
  return a.itemID < b.itemID
end

-- The best food and drink the player can use now: the highest level needed that is not above `level`.
--   items = { { itemID, kind = "food" | "drink" | "both", minLevel, itemLevel, price } }
-- -> { food = item | nil, drink = item | nil }; an item that is both counts for each.
function Logic.BestFood(items, level)
  local best = {}
  for _, item in ipairs(items or {}) do
    if type(item.minLevel) == "number" and item.minLevel <= (level or 0) then
      for _, slot in ipairs({ "food", "drink" }) do
        if (item.kind == slot or item.kind == "both") and (not best[slot] or better(item, best[slot])) then
          best[slot] = item
        end
      end
    end
  end
  return best
end

---------------------------------------------------------------------------
-- Social answers (P22-4, docs/13-FEATURE-CONVENIENCES.md §Sosyal)
---------------------------------------------------------------------------

Logic.INVITE_FROM = { friends = true, guild = true, both = true }

-- The next quest to accept from an NPC's list (pure): the first the player does not ignore. list = { { id, ignored } }
function Logic.QuestToAccept(list)
  for _, q in ipairs(list or {}) do
    if not q.ignored then return q end
  end
  return nil
end

-- The next quest to turn in (pure): the first completed one. list = { { id, complete } }
function Logic.QuestToTurnIn(list)
  for _, q in ipairs(list or {}) do
    if q.complete then return q end
  end
  return nil
end

-- Whether a group invite is accepted: from = "friends" (Battle.net friends too) | "guild" | "both" (unknown:
-- "both"); relation = Compat.Relation(guid). Anyone else's invite stays the player's.
function Logic.InviteAllowed(relation, from)
  if type(relation) ~= "table" then return false end
  from = Logic.INVITE_FROM[from] and from or "both"
  local friend = relation.friend == true or relation.bnet == true
  local guild = relation.guild == true
  if from == "friends" then return friend end
  if from == "guild" then return guild end
  return friend or guild
end


-- Which quest reward to mark (user request, 0.2.0-alpha.1): choices = { { upgrade = true | false | nil, amount =
-- number | nil, price = copper | nil, count } }. -> kind ("upgrade" | "value" | nil), { indexes }, pending.
-- Upgrades win: the biggest when every upgrade has a size, else all of them. Without an upgrade, the one that sells
-- for most, when there are two or more and one is ahead: at once, while answers are still coming (user report
-- 2026-11-20: the mark came 2-3 s after the window opened, waiting for answers that never came for potions and the
-- like); an upgrade found later takes its place. pending: an answer or a price is not known yet (ask again later).
-- final: no more asking; an answer still unknown counts as no upgrade (user report 2026-11-14).
function Logic.BestReward(choices, final)
  local ups, pending, allSized = {}, false, true
  for i, c in ipairs(choices or {}) do
    if c.upgrade == nil and not final then pending = true end
    if c.upgrade == true then
      ups[#ups + 1] = i
      if type(c.amount) ~= "number" then allSized = false end
    end
  end
  if #ups > 0 then
    if allSized and #ups > 1 then
      local best, bestAmount = {}, -1
      for _, i in ipairs(ups) do
        local a = choices[i].amount
        if a > bestAmount then best, bestAmount = { i }, a elseif a == bestAmount then best[#best + 1] = i end
      end
      return "upgrade", best, pending
    end
    return "upgrade", ups, pending
  end
  if #choices < 2 then return nil, {}, pending end
  local best, bestValue, tie, waiting = nil, 0, false, false
  for i, c in ipairs(choices) do
    if c.price == nil then waiting = true else
      local value = c.price * (tonumber(c.count) or 1)
      if value > bestValue then best, bestValue, tie = i, value, false
      elseif value == bestValue and value > 0 then tie = true end
    end
  end
  if tie or not best then return nil, {}, waiting or pending end
  return "value", { best }, waiting or pending
end

---------------------------------------------------------------------------
-- Game bars (Bars.lua, docs/13-FEATURE-CONVENIENCES.md §Oyun çubukları, ADR-025, ADR-084): the pieces of the client's
-- own interface the player can tuck away, their modes, and what a piece looks like now.
---------------------------------------------------------------------------

-- Every piece in page order: Edit Mode's eight action bars (Action Bar 1-8, ADR-091), the other bars, then the
-- minimap's buttons. The minimap's tracking button is never one of them: the game's own herb and mineral tracking
-- lives there.
Logic.ACTION_BARS = { "action1", "action2", "action3", "action4", "action5", "action6", "action7", "action8" }
Logic.BAR_PIECES = { "action1", "action2", "action3", "action4", "action5", "action6", "action7", "action8",
  "stance", "pet", "bags", "micro", "xpbar", "tracker", "zoom", "clock", "calendar" }

-- "shown": the client's own look, CraftBuddy touches nothing. "mouseover": drawn only while the pointer is over its
-- place. "combat": drawn out of combat only. "hidden": not drawn and takes no clicks (key bindings still work).
Logic.BAR_MODES = { "shown", "mouseover", "combat", "hidden" }
local BAR_KNOWN = {}
for _, mode in ipairs(Logic.BAR_MODES) do BAR_KNOWN[mode] = true end

-- A saved mode made safe: anything unknown is "shown".
function Logic.BarMode(mode)
  return BAR_KNOWN[mode] and mode or "shown"
end

-- "All action bars" (bars.actionAll, user request 2026-11-19): "separate" (each action bar has its own mode, the
-- default) or one mode for all eight. Anything unknown is "separate".
function Logic.ActionAllMode(mode)
  return BAR_KNOWN[mode] and mode or "separate"
end

-- Every piece's mode from the saved settings s (bars.*): an action bar follows "All action bars" unless that is
-- "separate". Also returns whether the action bars are linked (one mode, hovered together).
function Logic.BarModes(s)
  s = type(s) == "table" and s or {}
  local all = Logic.ActionAllMode(s.actionAll)
  local linked = all ~= "separate"
  local out = {}
  for _, piece in ipairs(Logic.BAR_PIECES) do out[piece] = Logic.BarMode(s[piece]) end
  if linked then
    for _, piece in ipairs(Logic.ACTION_BARS) do out[piece] = all end
  end
  return out, linked
end

-- What a piece looks like now: visible (drawn), mouse (its buttons take clicks), and touched (false: give the piece
-- its own alpha and mouse back). While Edit Mode is open every piece shows, so it can be found and moved.
--   s = { mode, hovered, editing, inCombat }
function Logic.BarState(s)
  local mode = Logic.BarMode(s.mode)
  if mode == "shown" or s.editing then return { visible = true, mouse = true, touched = false } end
  if mode == "hidden" then return { visible = false, mouse = false, touched = true } end
  -- In combat a protected frame's mouse cannot change, so a piece hidden for the fight keeps it.
  if mode == "combat" then return { visible = s.inCombat ~= true, mouse = true, touched = true } end
  -- Under the mouse it keeps its mouse: it is drawn the moment the pointer arrives, before a click.
  return { visible = s.hovered == true, mouse = true, touched = true }
end

-- Whether CraftBuddy has anything to do with the bars: the card switched on (enabled), not in safe mode, and some
-- piece not left as the client shows it. modes = { stance = mode, bags = mode, … }.
function Logic.BarsActive(enabled, safeMode, modes)
  if not enabled or safeMode or type(modes) ~= "table" then return false end
  for _, piece in ipairs(Logic.BAR_PIECES) do
    if Logic.BarMode(modes[piece]) ~= "shown" then return true end
  end
  return false
end

-- Whether any piece follows combat (then the start of combat is listened to).
function Logic.BarsWantCombat(modes)
  for _, piece in ipairs(Logic.BAR_PIECES) do
    if Logic.BarMode(modes[piece]) == "combat" then return true end
  end
  return false
end

-- The alpha a piece's frame should have (pure): its own alpha (own) while visible, else 0.
function Logic.BarAlpha(visible, own)
  if not visible then return 0 end
  return tonumber(own) or 1
end
