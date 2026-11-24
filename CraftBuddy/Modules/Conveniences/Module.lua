-- Conveniences module (docs/13-FEATURE-CONVENIENCES.md): what CraftBuddy does for the player at a
-- vendor and when looting, each feature switched on by the player: auto-repair, auto-selling junk
-- and fast loot, the best food at vendors and the social answers. Every automation starts off (ADR-020).
--
-- A vendor visit runs from MERCHANT_SHOW to MERCHANT_CLOSED: repair first (guild bank or the
-- player's gold, Logic.RepairPlan), then sell junk a few slots at a time (Logic.JunkPlan), then
-- one chat line (Logic.Summary). Nothing happens in combat, in safe mode or while Shift is held.
-- Selling only runs while the visit is open: the client's sell call uses the item otherwise.
-- Fast loot takes every loot slot at once when the client would loot the window by itself anyway.
-- Also here: the junk lists (M:SetListed, /craftbuddy junk), /craftbuddy debug merchant (V40–V45),
-- /craftbuddy debug loot (V46) and /craftbuddy debug bars (V56, the game bars of Bars.lua).
-- The page (Page.lua) is where the player sets all of it.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, pairs, type, table_concat, table_remove, table_sort = ipairs, pairs, type, table.concat, table.remove, table.sort

ns.Modules.Conveniences = ns.Modules.Conveniences or {}
local Conveniences = ns.Modules.Conveniences
local Logic = Conveniences.Logic

local M = ns.ModuleManager:Register("Conveniences", {
  order = 40,
  titleKey = "MODULE_CONVENIENCES_TITLE",
  navKey = "MODULE_CONVENIENCES_NAV",
  descKey = "MODULE_CONVENIENCES_DESC",
  icon = 136241,
  navIcon = "bolt",
  group = "utility",
  defaults = {
    repair = { enabled = true, source = Logic.DEFAULT_SOURCE, keep = 0 }, -- "guildFirst" | "guildOnly" | "own";
    -- keep: gold the player's own repair leaves (0: none)
    junk = { enabled = true, buybackSafe = true, never = {}, always = {} }, -- item ID lists
    loot = { enabled = false },
    -- Social.lua (P22-4): each one off until the player switches it on (ADR-044)
    duel = { enabled = false }, -- decline duel requests
    invite = { enabled = false, from = "both" }, -- accept group invites: "friends" | "guild" | "both"
    resurrect = { enabled = false }, -- accept a resurrection from someone out of combat
    bop = { enabled = false }, -- confirm bind-on-pickup loot while not in a group
    -- Quests.lua (ADR-093): off until the player switches them on
    questAccept = { enabled = false }, -- accept the quests an NPC offers
    questTurnIn = { enabled = false }, -- turn in completed quests (the reward when there is no choice)
    audio = { enabled = false }, -- Audio.lua: the sound follows the computer's output device
    cursor = { enabled = false, size = 48, color = "accent", combat = false }, -- Cursor.lua: the mouse circle;
      -- color: "accent" | "class" | "white"; combat: only while fighting
    -- Bars.lua (ADR-084): the game's own bars, each "shown" | "mouseover" | "combat" | "hidden" (Logic.BAR_MODES);
    -- actionAll: "separate" or one mode for all eight action bars (ADR-091)
    bars = { enabled = true, actionAll = "separate", action1 = "shown", action2 = "shown", action3 = "shown", action4 = "shown",
      action5 = "shown", action6 = "shown", action7 = "shown", action8 = "shown", stance = "shown", pet = "shown", bags = "shown", micro = "shown", xpbar = "shown",
      tracker = "shown", zoom = "shown", clock = "shown", calendar = "shown" },
    food = { enabled = true }, -- Food.lua (P22-5): the best food and drink glow in the merchant window
    -- Glows.lua (C4-3, from Professions on 2026-11-24): the vein, herb, quest object or chest in front glows; ore and
    -- herb "auto": while the character knows Mining / Herbalism (Glows.Switch); key: the gather key
    glows = { enabled = true, ore = "auto", herb = "auto", quest = true, chest = true, wide = true, key = false, combat = false },
    rewards = { enabled = true, source = "auto" }, -- Rewards.lua: mark the best quest reward; source: "auto" | an
      -- upgrade source's id (Services/Upgrades)
    quickMenu = true, -- the switches in the minimap button's right-click menu (P22-4)
    summary = true,
  },
})
Conveniences.Module = M
M.PATH = "modules.Conveniences."

---------------------------------------------------------------------------
-- Settings: the profile's (self.db). Every reader goes through M:Settings(), every writer through M:Write(), which
-- sends CRAFTBUDDY_SETTINGS_CHANGED("modules.Conveniences.<key>"). A character's own settings are its own profile
-- now (Core/DB.lua, ADR-093): "own settings for this character" went with it.
---------------------------------------------------------------------------

function M:Settings()
  return self.db
end

function M:Write(key, value)
  return ns.DB:Set(M.PATH .. key, value)
end

M.SELL_INTERVAL = 0.2 -- seconds between selling steps
M.SELL_PER_STEP = 6 -- bag slots looked at in one step
M.LOCKED_TRIES = 5 -- steps a locked slot is waited for before it is left for the next visit
M.REPAIR_WAIT = 2 -- seconds a repair has to show in the cost before CraftBuddy looks anyway
M.COPPER_PER_GOLD = 10000
M.RETRY_DELAY = 0.5 -- after selling, the wait before a repair that lacked gold is tried again
M.LOOT_REPEAT = 0.3 -- seconds: a second loot event for the same window is ignored

local SOURCE_REPAIR, SOURCE_SELL = "conveniences:repair", "conveniences:sell"

-- Money as the client shows it; the debug command passes nil for values the client did not give.
local function money(copper)
  if copper == nil then return L.DEBUG_VALUE_UNKNOWN end
  return Compat.CoinText(copper)
end

-- Bag items with their vendor prices (nil while not loaded), ready for Logic.JunkPlan.
-- Also returns the number of bags and slots (Compat.GetBagItems).
function M:PricedBagItems()
  local items, bags, slots = Compat.GetBagItems()
  for _, item in ipairs(items) do item.sellPrice = Compat.GetItemSellPrice(item.itemID) end
  return items, bags, slots
end

-- What the client says right now, ready for Logic.RepairPlan (guildTried as given).
function M:RepairState(guildTried)
  local cost, canRepair = Compat.GetRepairCost()
  return {
    cost = cost, canRepair = canRepair, source = self:Settings().repair.source, playerMoney = Compat.GetMoney(),
    keep = (tonumber(self:Settings().repair.keep) or 0) * M.COPPER_PER_GOLD,
    guild = Compat.GetGuildRepairInfo(), guildTried = guildTried,
  }
end

-- The junk list an item is on: "never" | "always" | nil.
function M:GetListed(itemID)
  return Logic.ListedIn(self:Settings().junk, itemID)
end

-- Puts an item on a junk list ("never" | "always") or takes it off both (nil), and tells the
-- page through CRAFTBUDDY_SETTINGS_CHANGED("modules.Conveniences.junk").
function M:SetListed(itemID, list)
  local junk = self:Settings().junk
  Logic.SetListed(junk, itemID, list)
  self:Write("junk", junk)
end

-- Addons that can repair, sell junk, loot fast, answer or automate quests too (12 §4). A feature is true (the addon
-- always does it), or a function that reads, never writes, the addon's own setting for it -> true | false | nil (nil:
-- its setting cannot be read yet; both addons start with these off, so no warning). Leatrix Plus (LeaPlusDB, "On"/"Off": AutoRepairGear, AutoSellJunk,
-- FasterLooting, AutoAcceptRes, AutomateQuests with AutoQuestAvailable / AutoQuestCompleted) and Questie
-- (Questie.db.profile.autoAccept.enabled, .autocomplete) warn only while they do it (user report 2026-11-22: the
-- warning showed for Leatrix with its repair off, and not for Questie's own quest automation). folder: the AddOns folder.
local function leatrix(key, also)
  local db = _G.LeaPlusDB
  if type(db) ~= "table" then return nil end
  if db[key] ~= "On" then return false end
  if also and db[also] == "Off" then return false end
  return true
end

local function questie(read)
  local q = _G.Questie
  local profile = type(q) == "table" and type(q.db) == "table" and q.db.profile
  if type(profile) ~= "table" then return nil end
  local ok, on = pcall(read, profile)
  if not ok then return nil end
  return on == true
end

Conveniences.OTHER_ADDONS = {
  { name = "Scrap", folder = "Scrap", repair = true, junk = true },
  { name = "Leatrix Plus", folder = "Leatrix_Plus",
    repair = function() return leatrix("AutoRepairGear") end, junk = function() return leatrix("AutoSellJunk") end,
    loot = function() return leatrix("FasterLooting") end, resurrect = function() return leatrix("AutoAcceptRes") end,
    questAccept = function() return leatrix("AutomateQuests", "AutoQuestAvailable") end,
    questTurnIn = function() return leatrix("AutomateQuests", "AutoQuestCompleted") end },
  { name = "Questie", folder = "Questie",
    questAccept = function() return questie(function(p) return type(p.autoAccept) == "table" and p.autoAccept.enabled end) end,
    questTurnIn = function() return questie(function(p) return p.autocomplete end) end },
  { name = "AudioDeviceSync", folder = "AudioDeviceSync", audio = true },
  { name = "ElvUI", folder = "ElvUI", repair = true, junk = true, bars = true },
  { name = "ForeverPlus", folder = "ForeverPlus", bars = true },
  { name = "EllesmereUI Action Bars", folder = "EllesmereUIActionBars", bars = true },
  { name = "Bartender4", folder = "Bartender4", bars = true },
  { name = "Dominos", folder = "Dominos", bars = true },
  { name = "AutoVendor", folder = "AutoVendor", repair = true, junk = true },
  { name = "SpeedyAutoLoot", folder = "SpeedyAutoLoot", loot = true },
  { name = "AutoLootPlus", folder = "AutoLootPlus", loot = true },
  { name = "AutoTurnIn", folder = "AutoTurnIn", questAccept = true, questTurnIn = true },
  { name = "QuickQuest", folder = "QuickQuest", questAccept = true, questTurnIn = true },
}

-- Names of the loaded addons that do a feature too ("repair" | "junk" | "loot" | "questAccept" …), in list order.
function M:OtherAddons(feature)
  local names = {}
  for _, addon in ipairs(Conveniences.OTHER_ADDONS) do
    local does = addon[feature]
    if does and Compat.IsAddOnLoaded(addon.folder) then
      if type(does) == "function" then
        local ok, on = pcall(does)
        does = ok and on == true
      end
      if does then names[#names + 1] = addon.name end
    end
  end
  return names
end

---------------------------------------------------------------------------
-- The vendor visit (docs/13-FEATURE-CONVENIENCES.md "Akış")
--   visit = { open, idle, repairs = { {source, cost} }, skipped = {reason, cost}, pending,
--             guildTried, retryRepair, retrying, queue, selling, ticker, sold, earned, held,
--             reported }
-- Timers hold their own visit, so a late one never touches the next visit.
---------------------------------------------------------------------------

local visit -- the visit in progress, nil between visits
local startRepair, maybeFinish -- defined below

-- The pending repair showed in the cost, or the wait ran out (timedOut, also when the window
-- closed). What was paid is recorded; a guild repair that left a cost hands over to the next
-- plan (guild first: the player's gold; guild only: the reason). After the window closed the
-- cost reads 0, so a repair still pending then counts as paid.
local function confirmRepair(v, timedOut)
  local p = v.pending
  if not p then return end
  local cost = Compat.GetRepairCost()
  if cost >= p.cost and not timedOut then return end -- durability changed for another reason
  v.pending = nil
  if p.cost - cost > 0 then v.repairs[#v.repairs + 1] = { source = p.source, cost = p.cost - cost } end
  if cost > 0 and v.open then
    if p.source == "guild" then
      startRepair(v, true)
    else
      v.skipped = { reason = "no_funds", cost = cost }
    end
  end
  maybeFinish(v)
end

startRepair = function(v, guildTried)
  if not v.open then return end
  local state = M:RepairState(guildTried)
  local action, reason = Logic.RepairPlan(state)
  if not action then
    v.skipped = reason ~= "nothing" and { reason = reason, cost = state.cost } or nil
    return
  end
  v.skipped = nil
  v.guildTried = v.guildTried or action == "guild"
  v.pending = { source = action, cost = state.cost } -- before the call: the client may answer at once
  if not Compat.RepairAll(action == "guild") then
    v.pending = nil
    return
  end
  C_Timer.After(M.REPAIR_WAIT, function() Util.SafeCallAs(SOURCE_REPAIR, confirmRepair, v, true) end)
end

local function endSelling(v)
  if v.ticker then
    v.ticker:Cancel()
    v.ticker = nil
  end
  if not v.selling then return end
  v.selling = false
  v.held = v.held + #v.queue -- not sold this time: left for the next visit
  v.queue = {}
  maybeFinish(v)
end

-- Sells up to SELL_PER_STEP planned slots. A slot is sold only if it still holds the planned
-- item; a locked one waits a few steps.
local function sellStep(v)
  if not v.open or Compat.InCombat() or Compat.IsMerchantOpen() == false then return endSelling(v) end
  local looked = 0
  while looked < M.SELL_PER_STEP and #v.queue > 0 do
    looked = looked + 1
    local item = table_remove(v.queue, 1)
    local now = Compat.GetBagSlot(item.bag, item.slot)
    if now and now.itemID == item.itemID then
      if now.locked then
        item.tries = (item.tries or 0) + 1
        if item.tries < M.LOCKED_TRIES then
          v.queue[#v.queue + 1] = item
        else
          v.held = v.held + 1
        end
      elseif Compat.SellBagItem(item.bag, item.slot) then
        v.sold = v.sold + 1
        v.earned = v.earned + item.sellPrice * now.count
      end
    end
  end
  if #v.queue == 0 then endSelling(v) end
end

local function startSelling(v)
  local junk = M:Settings().junk
  local plan = Logic.JunkPlan(M:PricedBagItems(), {
    never = junk.never, always = junk.always, limit = junk.buybackSafe and Logic.BUYBACK_SLOTS or nil,
  })
  for _, item in ipairs(plan.unknown) do Compat.RequestItem(item.itemID) end
  v.held = #plan.held
  if #plan.sell == 0 then return end
  v.queue, v.selling = plan.sell, true
  sellStep(v)
  if v.selling then
    v.ticker = C_Timer.NewTicker(M.SELL_INTERVAL, function() Util.SafeCallAs(SOURCE_SELL, sellStep, v) end)
  end
end

local function report(v)
  if v.reported then return end
  v.reported = true
  if M:Settings().summary == false then return end
  local line = Logic.Summary(v, L, money)
  if line then Util.Print(line) end
end

-- Writes the summary once nothing is waiting. A repair that lacked gold gets one more try after
-- selling, a moment later so the gold from the last sales has arrived.
maybeFinish = function(v)
  if v.pending or v.selling or v.retrying then return end
  if v.retryRepair then
    v.retryRepair = false
    if v.open then
      v.retrying = true
      C_Timer.After(M.RETRY_DELAY, function()
        Util.SafeCallAs(SOURCE_REPAIR, function()
          v.retrying = false
          startRepair(v, v.guildTried)
          maybeFinish(v)
        end)
      end)
      return
    end
  end
  report(v)
end

-- Once per account: the features are off and this vendor repairs.
local function hint()
  if ns.DB:Get("hints.conveniences") == true or not Compat.CanMerchantRepair() then return end
  ns.DB:Set("hints.conveniences", true)
  Util.Print(L:F("CONV_HINT", { page = L.MODULE_CONVENIENCES_NAV }))
end

local function onMerchantShow()
  if visit and visit.open then return end -- MERCHANT_SHOW can come again in the same visit
  local v = { open = true, repairs = {}, queue = {}, sold = 0, earned = 0, held = 0 }
  visit = v
  local db = M:Settings()
  if Compat.InCombat() or ns.Integrations:IsSafeMode() or Compat.IsShiftKeyDown() then
    v.idle = true
    return
  end
  if not db.repair.enabled and not db.junk.enabled then
    v.idle = true
    return hint()
  end
  if db.repair.enabled and Compat.CanMerchantRepair() then
    startRepair(v, false)
    v.retryRepair = v.skipped ~= nil and (v.skipped.reason == "no_funds" or v.skipped.reason == "reserve")
  end
  if db.junk.enabled then startSelling(v) end
  if v.retryRepair and v.sold == 0 and not v.selling then v.retryRepair = false end -- no new gold
  maybeFinish(v)
end

local function onMerchantClosed()
  local v = visit
  if not v then return end
  visit = nil
  v.open = false
  if v.idle then return end
  confirmRepair(v, true)
  endSelling(v)
  maybeFinish(v)
end

local function onDurability()
  if visit and visit.pending then confirmRepair(visit, false) end
end

---------------------------------------------------------------------------
-- Fast loot (docs/13-FEATURE-CONVENIENCES.md §Hızlı yağma): when the client would loot the window
-- by itself anyway, every slot is taken in one go. Bind confirmations and rolls stay the player's.
---------------------------------------------------------------------------

local lastLoot -- GetTime() of the last fast loot

-- Slots taken, or nil when fast loot stayed out (off, safe mode, Auto Loot not in effect, a
-- repeat event for the same window).
function M:FastLoot()
  if not self:Settings().loot.enabled or ns.Integrations:IsSafeMode() or not Compat.IsAutoLooting() then return nil end
  local now = GetTime()
  if lastLoot and now - lastLoot < M.LOOT_REPEAT then return nil end
  lastLoot = now
  local plan = Logic.LootPlan(Compat.GetLootSlots(), Compat.GetFreeBagSlots())
  for _, index in ipairs(plan) do Compat.LootSlot(index) end
  return plan
end

-- The features on Overview and in the presets (P23-13): id, card, icon.
M.FEATURES = {
  { "repair", "CONV_REPAIR_TITLE", "CONV_REPAIR_DESC", "hammer" }, { "junk", "CONV_JUNK_TITLE", "CONV_JUNK_DESC", "bag" },
  { "food", "CONV_FOOD_TITLE", "CONV_FOOD_DESC", "food" }, { "loot", "CONV_LOOT_TITLE", "CONV_LOOT_DESC", "bolt" },
  { "bop", "CONV_BOP_TITLE", "CONV_BOP_DESC", "lock" }, { "glows", "GLOWS_CARD", "GLOWS_DESC", "glow" },
  { "duel", "CONV_DUEL_TITLE", "CONV_DUEL_DESC", "sword" },
  { "rewards", "CONV_REWARDS_TITLE", "CONV_REWARDS_DESC", "quest" },
  { "questAccept", "CONV_QUEST_ACCEPT_TITLE", "CONV_QUEST_ACCEPT_DESC", "quest" },
  { "questTurnIn", "CONV_QUEST_TURNIN_TITLE", "CONV_QUEST_TURNIN_DESC", "check" },
  { "invite", "CONV_INVITE_TITLE", "CONV_INVITE_DESC", "chat" }, { "resurrect", "CONV_RESURRECT_TITLE", "CONV_RESURRECT_DESC", "spark" },
  { "audio", "CONV_AUDIO_TITLE", "CONV_AUDIO_DESC", "sound" },
  { "cursor", "CONV_CURSOR_TITLE", "CONV_CURSOR_DESC", "target" },
  { "bars", "CONV_BARS_TITLE", "CONV_BARS_DESC", "layout" },
}

function M:OnEnable()
  for i, f in ipairs(M.FEATURES) do
    local key = f[1]
    ns.Services.Features:Register({ id = "conveniences." .. key, owner = self.name, order = i, labelKey = f[2], descKey = f[3],
      icon = f[4], page = self.name,
      get = function() return self:Settings()[key].enabled == true end,
      set = function(on) self:Write(key .. ".enabled", on) end })
  end
  ns.Services.Features:RegisterPath({ id = "conveniences.buttonBin", owner = self.name, order = 50, labelKey = "SETTING_BUTTON_BIN",
    descKey = "SETTING_BUTTON_BIN_DESC", icon = "layout", page = "Settings" }, "settings.buttonBin.enabled")
  self:On("MERCHANT_SHOW", onMerchantShow)
  self:On("MERCHANT_CLOSED", onMerchantClosed)
  self:On("UPDATE_INVENTORY_DURABILITY", onDurability)
  local loot = function() self:FastLoot() end
  if not self:On("LOOT_READY", loot) then self:On("LOOT_OPENED", loot) end -- LOOT_READY comes first (V46)
  -- The social answers (Social.lua) and the vendor food note (Food.lua) follow their settings and safe mode;
  -- switching to this character's own settings changes all of them.
  Conveniences.Social:Refresh()
  Conveniences.Quests:Refresh()
  Conveniences.Audio:Refresh()
  Conveniences.Cursor:Refresh()
  Conveniences.Bars:Refresh()
  Conveniences.Food:Refresh()
  Conveniences.Rewards:Refresh()
  Conveniences.Glows:Refresh()
  self:AddSwitches()
  self:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if type(path) ~= "string" or path:find(M.PATH, 1, true) ~= 1 then return end
    local key = path:sub(#M.PATH + 1)
    if key:match("^duel") or key:match("^invite") or key:match("^resurrect") or key:match("^bop") then
      Conveniences.Social:Refresh()
    end
    if key:match("^quest") then Conveniences.Quests:Refresh() end
    if key:match("^audio") then Conveniences.Audio:Refresh() end
    if key:match("^cursor") then Conveniences.Cursor:Refresh() end
    if key:match("^bars") then Conveniences.Bars:Refresh() end
    if key:match("^food") then Conveniences.Food:Refresh() end
    if key:match("^rewards") then Conveniences.Rewards:Refresh() end
    if key:match("^glows") then Conveniences.Glows:Refresh() end
  end)
  self:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", function()
    Conveniences.Social:Refresh()
    Conveniences.Quests:Refresh()
    Conveniences.Audio:Refresh()
    Conveniences.Cursor:Refresh()
    Conveniences.Bars:Refresh()
    Conveniences.Food:Refresh()
    Conveniences.Rewards:Refresh()
    Conveniences.Glows:Refresh()
  end)
end

-- The automation switches in the quick menu (the minimap button's right click, /craftbuddy menu), shown
-- while settings.quickMenu is on (P22-4, UI.QuickMenu:AddSwitch).
M.SWITCHES = {
  { key = "repair.enabled", labelKey = "CONV_REPAIR_TITLE" },
  { key = "junk.enabled", labelKey = "CONV_JUNK_TITLE" },
  { key = "loot.enabled", labelKey = "CONV_LOOT_TITLE" },
  { key = "food.enabled", labelKey = "CONV_FOOD_TITLE" },
  { key = "duel.enabled", labelKey = "CONV_DUEL_TITLE" },
  { key = "invite.enabled", labelKey = "CONV_INVITE_TITLE" },
  { key = "resurrect.enabled", labelKey = "CONV_RESURRECT_TITLE" },
  { key = "bop.enabled", labelKey = "CONV_BOP_TITLE" },
  { key = "rewards.enabled", labelKey = "CONV_REWARDS_TITLE" },
  { key = "questAccept.enabled", labelKey = "CONV_QUEST_ACCEPT_TITLE" },
  { key = "questTurnIn.enabled", labelKey = "CONV_QUEST_TURNIN_TITLE" },
  { key = "audio.enabled", labelKey = "CONV_AUDIO_TITLE" },
  { key = "cursor.enabled", labelKey = "CONV_CURSOR_TITLE" },
  { key = "bars.enabled", labelKey = "CONV_BARS_TITLE" },
}

function M:AddSwitches()
  local menu = ns.UI.QuickMenu
  for i, def in ipairs(M.SWITCHES) do
    menu:AddSwitch({
      id = "conveniences." .. def.key, owner = self.name, order = i, labelKey = def.labelKey,
      get = function() return Util.GetPath(self:Settings(), def.key) == true end,
      set = function(value) self:Write(def.key, value) end,
      isVisible = function() return self:Settings().quickMenu == true end,
    })
  end
end

-- Switched off mid-visit: selling stops, late timers find the visit closed and stay silent.
function M:OnDisable()
  Conveniences.Social:Stop()
  Conveniences.Quests:Stop()
  Conveniences.Audio:Stop()
  Conveniences.Cursor:Stop()
  Conveniences.Bars:Stop()
  Conveniences.Food:Stop()
  Conveniences.Glows:Refresh() -- the module is off: the glows stop
  ns.UI.QuickMenu:RemoveSwitches(self.name)
  local v = visit
  visit = nil
  if not v then return end
  v.open, v.reported = false, true
  if v.ticker then v.ticker:Cancel() end
end

---------------------------------------------------------------------------
-- /craftbuddy junk [never | always | remove <item>]
---------------------------------------------------------------------------

local function itemText(itemID, link)
  link = link or Compat.GetItemLink(itemID)
  if link then return link end
  Compat.RequestItem(itemID)
  return L:F("ITEM_ID", { id = itemID })
end

-- count, "link, link" of a junk list, items in ID order.
local function listText(set)
  local ids = {}
  for id in pairs(set) do ids[#ids + 1] = id end
  if #ids == 0 then return 0, L.JUNK_LIST_EMPTY end
  table_sort(ids)
  local names = {}
  for i, id in ipairs(ids) do names[i] = itemText(id) end
  return #ids, table_concat(names, L.LIST_COMMA)
end

local JUNK_DONE = { never = "JUNK_ADDED_NEVER", always = "JUNK_ADDED_ALWAYS", remove = "JUNK_REMOVED" }

ns.Slash:Register("junk", function(arg)
  local action, rest = Util.Trim(arg or ""):match("^(%S*)%s*(.-)$")
  action = action:lower()
  if action == "" then
    local junk = M:Settings().junk
    local count, list = listText(junk.never)
    Util.Print(L:F("JUNK_LIST_NEVER", { count = count, list = list }))
    count, list = listText(junk.always)
    Util.Print(L:F("JUNK_LIST_ALWAYS", { count = count, list = list }))
    return
  end
  local itemID, link = Logic.ParseItem(rest)
  if not JUNK_DONE[action] or not itemID then return Util.Print(L.JUNK_USAGE) end
  M:SetListed(itemID, action ~= "remove" and action or nil)
  Util.Print(L:F(JUNK_DONE[action], { item = itemText(itemID, link) }))
end, "HELP_JUNK", "[never | always | remove <item>]")

---------------------------------------------------------------------------
-- /craftbuddy debug merchant (V40–V45, docs/09-TESTING.md §0 9u–9v)
---------------------------------------------------------------------------

-- Client APIs the feature relies on, in the order the debug line lists them. SellAllJunkItems is
-- only reported: CraftBuddy does not use it (ADR-020).
Conveniences.DEBUG_APIS = {
  "GetRepairAllCost", "RepairAllItems", "IsInGuild", "CanGuildBankRepair", "GetGuildBankWithdrawMoney",
  "GetGuildBankMoney", "C_Container.GetContainerItemInfo", "C_Container.UseContainerItem",
  "GetNumBuybackItems", "C_PlayerInteractionManager.IsInteractingWithNpcOfType", "GetCursorInfo",
  "C_MerchantFrame.SellAllJunkItems",
}

local SOURCE_KEYS = { guildFirst = "CONV_SOURCE_GUILD_FIRST", guildOnly = "CONV_SOURCE_GUILD_ONLY", own = "CONV_SOURCE_OWN" }

local function yesNo(value)
  if value == nil then return L.DEBUG_VALUE_UNKNOWN end
  return value and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO
end

local function onOff(value)
  return value and L.TRACK_STATE_ON or L.TRACK_STATE_OFF
end

local function apiLists()
  local found, missing = {}, {}
  for _, path in ipairs(Conveniences.DEBUG_APIS) do
    local list = Compat.Resolve(path) ~= nil and found or missing
    list[#list + 1] = path
  end
  local none = L.DEBUG_VALUE_NONE
  return #found > 0 and table_concat(found, L.LIST_COMMA) or none,
    #missing > 0 and table_concat(missing, L.LIST_COMMA) or none
end

local function sourceText(source)
  return L[SOURCE_KEYS[source] or SOURCE_KEYS[Logic.DEFAULT_SOURCE]]
end

local function repairPlanText(action, reason)
  if action == "guild" then return L.DEBUG_PLAN_GUILD end
  if action == "own" then return L.DEBUG_PLAN_OWN end
  return L:F("DEBUG_PLAN_SKIP", { reason = L["CONV_REASON_" .. reason:upper()] })
end

ns.Slash:RegisterDebug("merchant", function()
  local open = Compat.IsMerchantOpen()
  local cost, canRepair = Compat.GetRepairCost()
  Util.Print(L:F("DEBUG_MERCHANT_WINDOW", {
    state = open == nil and L.DEBUG_VALUE_UNKNOWN or (open and L.DEBUG_MERCHANT_OPEN or L.DEBUG_MERCHANT_CLOSED),
    repairs = yesNo(Compat.CanMerchantRepair()), cost = money(cost), canRepair = yesNo(canRepair),
  }))
  Util.Print(L:F("DEBUG_MERCHANT_GOLD", { money = money(Compat.GetMoney()) }))

  local guild = Compat.GetGuildRepairInfo()
  if guild.inGuild then
    Util.Print(L:F("DEBUG_MERCHANT_GUILD", {
      canRepair = yesNo(guild.canRepair),
      withdraw = guild.withdraw == -1 and L.DEBUG_VALUE_UNLIMITED or money(guild.withdraw),
      money = money(guild.money),
    }))
  else
    Util.Print(L.DEBUG_MERCHANT_NO_GUILD)
  end
  local db = M:Settings()
  Util.Print(L:F("DEBUG_MERCHANT_REPAIR_PLAN", {
    source = sourceText(db.repair.source), plan = repairPlanText(Logic.RepairPlan(M:RepairState(false))),
  }))

  -- Every junk item, without the buyback limit; items whose price is not loaded yet are asked
  -- for, so running the command again counts them.
  local items, bags = M:PricedBagItems()
  local plan = Logic.JunkPlan(items, { never = db.junk.never, always = db.junk.always })
  for _, item in ipairs(plan.unknown) do Compat.RequestItem(item.itemID) end
  Util.Print(L:F("DEBUG_MERCHANT_BAGS", {
    bags = bags, items = #items, junk = #plan.sell, value = money(plan.value), unknown = #plan.unknown,
  }))
  local buyback = Compat.GetBuybackCount()
  Util.Print(L:F("DEBUG_MERCHANT_BUYBACK", { count = buyback or L.DEBUG_VALUE_UNKNOWN, max = Logic.BUYBACK_SLOTS }))
  Util.Print(L:F("DEBUG_MERCHANT_SETTINGS", {
    module = onOff(M:IsEnabled()), repair = onOff(db.repair.enabled),
    source = sourceText(db.repair.source), junk = onOff(db.junk.enabled),
  }))

  local found, missing = apiLists()
  Util.Print(L:F("DEBUG_COMPAT_AVAILABLE", { list = found }))
  Util.Print(L:F("DEBUG_COMPAT_MISSING", { list = missing }))
  if not open and not Compat.CanMerchantRepair() then Util.Print(L.DEBUG_MERCHANT_HINT) end
end)

---------------------------------------------------------------------------
-- /craftbuddy debug loot (V46, docs/09-TESTING.md §0 9u1)
---------------------------------------------------------------------------

ns.Slash:RegisterDebug("loot", function()
  local slots, free = Compat.GetLootSlots(), Compat.GetFreeBagSlots()
  Util.Print(L:F("DEBUG_LOOT_STATE", {
    autoLoot = onOff(Compat.IsAutoLootDefault()), now = yesNo(Compat.IsAutoLooting()),
    fast = onOff(M:Settings().loot.enabled), free = free or L.DEBUG_VALUE_UNKNOWN,
  }))
  if #slots == 0 then return Util.Print(L.DEBUG_LOOT_NONE) end
  local parts = {}
  for i, slot in ipairs(slots) do
    parts[i] = L:F(slot.locked and "DEBUG_LOOT_SLOT_LOCKED" or "DEBUG_LOOT_SLOT", {
      index = slot.index, kind = L["DEBUG_LOOT_KIND_" .. slot.kind:upper()],
    })
  end
  Util.Print(L:F("DEBUG_LOOT_SLOTS", { list = table_concat(parts, L.LIST_COMMA) }))
  local plan = Logic.LootPlan(slots, free)
  Util.Print(L:F("DEBUG_LOOT_PLAN", { list = #plan > 0 and table_concat(plan, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
end)

---------------------------------------------------------------------------
-- /craftbuddy debug bars (V56, docs/09-TESTING.md §0 9z3): every piece's frame, mode and muted buttons
---------------------------------------------------------------------------

ns.Slash:RegisterDebug("bars", function()
  local Bars = Conveniences.Bars
  for _, piece in ipairs(Logic.BAR_PIECES) do
    local frame, name = Bars:FrameOf(piece)
    Util.Print(L:F("DEBUG_BARS_PIECE", {
      piece = L["CONV_BARS_" .. piece:upper()], frame = name or L.DEBUG_VALUE_NONE,
      mode = L["CONV_BARS_MODE_" .. Bars:ModeOf(piece):upper()], muted = Bars:MutedCount(piece),
    }))
    if not frame then Util.Print(L:F("DEBUG_BARS_TRIED", { list = table_concat(Bars:NamesOf(piece), L.LIST_COMMA) })) end
    if Bars.INNER[piece] then
      for _, r in ipairs(Bars:Inside(piece)) do
        Util.Print(L:F("DEBUG_BARS_INSIDE", { frame = r.name, alpha = ("%.2f"):format(tonumber(r.alpha) or -1),
          children = r.children, shown = r.shown }))
      end
    end
  end
  local active, watching, editing = Bars:State()
  Util.Print(L:F("DEBUG_BARS_STATE", { active = yesNo(active), watching = yesNo(watching), editing = yesNo(editing) }))
end)
