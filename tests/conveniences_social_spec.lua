-- Modules/Conveniences P22-4 (docs/13-FEATURE-CONVENIENCES.md §Sosyal, §Karakter başına ayar, §Hızlı menü):
-- the social answers (duel, group invite, resurrection, bind-on-pickup loot), this character's own settings
-- and the automation switches in the quick menu. A fake client records what CraftBuddy answers.

local function fakeDesc(kind, text)
  local d = { kind = kind, text = text, items = {} }
  local function add(child) d.items[#d.items + 1] = child return child end
  function d:CreateDivider() return add(fakeDesc("divider")) end
  function d:CreateTitle(t) return add(fakeDesc("title", t)) end
  function d:CreateButton(t) return add(fakeDesc("button", t)) end
  function d:CreateCheckbox(t, isSelected, setSelected)
    local c = add(fakeDesc("checkbox", t))
    c.isSelected, c.setSelected = isSelected, setSelected
    return c
  end
  function d:AddInitializer() end
  function d:SetEnabled() end
  return d
end

-- opts: saved (CraftBuddyDB), char (CraftBuddyCharDB)
local function start(opts)
  opts = opts or {}
  local s = { calls = {}, popups = {}, friends = {}, guild = {}, bnet = {}, combat = {}, group = false }
  local function call(name) return function(...) s.calls[#s.calls + 1] = table.concat({ name, ... }, ":") end end
  local env, ctl = T.WoW.NewEnv({ globals = {
    CancelDuel = call("CancelDuel"),
    AcceptGroup = call("AcceptGroup"),
    AcceptResurrect = call("AcceptResurrect"),
    ConfirmLootSlot = call("ConfirmLootSlot"),
    StaticPopup_Hide = function(which) s.popups[#s.popups + 1] = which end,
    C_FriendList = { IsFriend = function(guid) return s.friends[guid] == true end },
    IsGuildMember = function(guid) return s.guild[guid] == true end,
    C_BattleNet = { GetAccountInfoByGUID = function(guid) if s.bnet[guid] then return {} end end },
    IsInGroup = function() return s.group end,
    UnitAffectingCombat = function(unit) return s.combat[unit] == true end,
  } })
  env.CraftBuddyDB = opts.saved
  env.CraftBuddyCharDB = opts.char
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local t = { ns = ns, ctl = ctl, env = env, s = s, M = ns.ModuleManager:Get("Conveniences") }
  function t.chat()
    local out = {}
    for i, line in ipairs(ctl.chat) do out[i] = (line:gsub("^.-|r: ", "")) end
    return out
  end
  function t.set(key, value) t.M:Write(key, value) end
  return t
end

describe("Logic.InviteAllowed", function()
  local Logic = start().ns.Modules.Conveniences.Logic
  it("accepts friends, Battle.net friends or guild members as asked, and nobody else", function()
    local friend, bnet, guild, stranger = { friend = true }, { bnet = true }, { guild = true }, {}
    expect({ Logic.InviteAllowed(friend, "friends"), Logic.InviteAllowed(bnet, "friends"), Logic.InviteAllowed(guild, "friends") })
      .toEqual({ true, true, false })
    expect({ Logic.InviteAllowed(guild, "guild"), Logic.InviteAllowed(friend, "guild") }).toEqual({ true, false })
    expect({ Logic.InviteAllowed(friend, "both"), Logic.InviteAllowed(guild, "both"), Logic.InviteAllowed(stranger, "both") })
      .toEqual({ true, true, false })
    expect({ Logic.InviteAllowed(guild, "bogus"), Logic.InviteAllowed(nil, "both") }).toEqual({ true, false })
  end)
end)

describe("Social answers", function()
  it("listen to nothing until switched on", function()
    local t = start()
    for _, event in ipairs({ "DUEL_REQUESTED", "PARTY_INVITE_REQUEST", "RESURRECT_REQUEST", "LOOT_BIND_CONFIRM" }) do
      expect(t.ns.Events:Has(event)).toBe(false)
    end
    t.ctl.Fire("DUEL_REQUESTED", "Grommash")
    expect(t.s.calls).toEqual({})
  end)

  it("declines a duel and says who asked", function()
    local t = start()
    t.set("duel.enabled", true)
    t.ctl.Fire("DUEL_REQUESTED", "Grommash")
    expect({ t.s.calls, t.s.popups, t.chat()[#t.chat()] }).toEqual({ { "CancelDuel" }, { "DUEL_REQUESTED" }, "Declined a duel from Grommash" })
  end)

  it("accepts invites from friends, Battle.net friends or the guild as set, never a stranger's", function()
    local t = start()
    t.s.friends["Player-1-A"], t.s.bnet["Player-1-B"], t.s.guild["Player-1-G"] = true, true, true
    t.set("invite.enabled", true)
    local function invite(name, guid)
      t.s.calls = {}
      t.ctl.Fire("PARTY_INVITE_REQUEST", name, false, false, false, true, false, guid)
      return #t.s.calls
    end
    expect({ invite("Ana", "Player-1-A"), invite("Bo", "Player-1-B"), invite("Gil", "Player-1-G"), invite("Zed", "Player-1-Z"),
      invite("Nil", nil) }).toEqual({ 1, 1, 1, 0, 0 })
    expect(t.chat()[#t.chat()]).toBe("Accepted the group invite from Gil")
    t.set("invite.from", "guild")
    expect({ invite("Ana", "Player-1-A"), invite("Gil", "Player-1-G") }).toEqual({ 0, 1 })
    t.set("invite.from", "friends")
    expect({ invite("Bo", "Player-1-B"), invite("Gil", "Player-1-G") }).toEqual({ 1, 0 })
  end)

  it("accepts a resurrection unless the caster is fighting", function()
    local t = start()
    t.set("resurrect.enabled", true)
    t.s.combat.Mira = true
    t.ctl.Fire("RESURRECT_REQUEST", "Mira")
    expect(t.s.calls).toEqual({})
    t.s.combat.Mira = false
    t.ctl.Fire("RESURRECT_REQUEST", "Mira")
    expect({ t.s.calls, t.s.popups[1], t.chat()[#t.chat()] }).toEqual({ { "AcceptResurrect" }, "RESURRECT", "Accepted the resurrection from Mira" })
  end)

  it("confirms bind-on-pickup loot alone, never in a group", function()
    local t = start()
    t.set("bop.enabled", true)
    t.ctl.Fire("LOOT_BIND_CONFIRM", 2)
    expect({ t.s.calls, t.s.popups }).toEqual({ { "ConfirmLootSlot:2" }, { "LOOT_BIND" } })
    t.s.group = true
    t.ctl.Fire("LOOT_BIND_CONFIRM", 3)
    expect(t.s.calls).toEqual({ "ConfirmLootSlot:2" })
  end)

  it("stays out in safe mode and writes Turkish without a summary when asked", function()
    local t = start()
    t.set("duel.enabled", true)
    t.ns.Integrations:SetSafeMode(true)
    t.ctl.Fire("DUEL_REQUESTED", "Grommash")
    expect(t.s.calls).toEqual({})
    t.ns.Integrations:SetSafeMode(false)
    t.ns.Locale:Set("trTR")
    t.ctl.Fire("DUEL_REQUESTED", "Grommash")
    expect(t.chat()[#t.chat()]).toBe("Grommash düello istedi, reddedildi")
    local lines = #t.ctl.chat
    t.set("summary", false)
    t.ctl.Fire("DUEL_REQUESTED", "Grommash")
    expect({ #t.s.calls, #t.ctl.chat }).toEqual({ 2, lines })
  end)
end)

describe("This character's own settings", function()
  it("starts from a copy, writes there, leaves the account's alone and comes back", function()
    local t = start()
    t.set("repair.enabled", true)
    t.M:SetOwn(true)
    expect({ t.M:IsOwn(), t.M:Settings().repair.enabled, t.M:Settings().enabled }).toEqual({ true, true, nil })
    t.set("repair.enabled", false)
    t.set("duel.enabled", true)
    expect({ t.M.db.repair.enabled, t.env.CraftBuddyCharDB.modules.Conveniences.settings.repair.enabled }).toEqual({ true, false })
    expect(t.ns.Events:Has("DUEL_REQUESTED")).toBe(true)
    t.M:SetOwn(false)
    expect({ t.M:Settings().repair.enabled, t.ns.Events:Has("DUEL_REQUESTED") }).toEqual({ true, false })
    t.M:SetOwn(true)
    expect({ t.M:Settings().repair.enabled, t.M:Settings().duel.enabled }).toEqual({ false, true }) -- the copy kept
  end)

  it("survives a reload", function()
    local t = start()
    t.M:SetOwn(true)
    t.set("bop.enabled", true)
    local again = start({ saved = t.env.CraftBuddyDB, char = t.env.CraftBuddyCharDB })
    expect({ again.M:IsOwn(), again.M:Settings().bop.enabled, again.M.db.bop.enabled }).toEqual({ true, true, false })
    expect(again.ns.Events:Has("LOOT_BIND_CONFIRM")).toBe(true)
  end)
end)

describe("Automation switches in the quick menu", function()
  local function quick(t)
    local root = fakeDesc("root")
    t.ns.UI.QuickMenu.Build(nil, root)
    local out, title = {}, false
    for _, item in ipairs(root.items) do
      if item.kind == "title" and item.text == t.ns.L.QUICK_SWITCHES_TITLE then title = true end
      if title and item.kind == "checkbox" then out[#out + 1] = item end
    end
    return out, title
  end

  it("are not there until switched on", function()
    local t = start()
    local list, title = quick(t)
    expect({ #list, title }).toEqual({ 0, false })
    t.set("quickMenu", true)
    list = quick(t)
    local names = {}
    for i, item in ipairs(list) do names[i] = item.text end
    expect(names).toEqual({ "Auto-repair", "Auto-sell junk", "Fast loot", "Best food at vendors", "Decline duels",
      "Accept group invites", "Accept resurrection", "Confirm bind-on-pickup loot", "Best quest reward",
      "Sound follows your output device", "Mouse circle", "Game bars" })
  end)

  it("turn a feature on and off from the menu", function()
    local t = start()
    t.set("quickMenu", true)
    local duel = quick(t)[5]
    expect(duel.isSelected()).toBe(false)
    duel.setSelected()
    expect({ t.M:Settings().duel.enabled, t.ns.Events:Has("DUEL_REQUESTED") }).toEqual({ true, true })
    duel.setSelected()
    expect(t.M:Settings().duel.enabled).toBe(false)
    t.ns.ModuleManager:SetEnabled("Conveniences", false)
    expect(#t.ns.UI.QuickMenu:GetSwitches()).toBe(0)
  end)
end)

---------------------------------------------------------------------------
-- Best food and drink at a vendor (P22-5, docs/13 §Yiyecek)
---------------------------------------------------------------------------

describe("Logic.FoodKind and Logic.BestFood", function()
  local Logic = start().ns.Modules.Conveniences.Logic
  local names = { food = "Food", drink = "Drink" }

  it("tells food from drink by the spell's name, and leaves other buffs out", function()
    expect({ Logic.FoodKind("Food", names), Logic.FoodKind("Drink", names), Logic.FoodKind("Food & Drink", names),
      Logic.FoodKind("Well Fed", names), Logic.FoodKind(nil, names) }).toEqual({ "food", "drink", "both", nil, nil })
  end)

  it("picks the highest level the player can use, then item level, then the cheaper", function()
    local items = {
      { itemID = 4540, kind = "food", minLevel = 1, itemLevel = 5, price = 25 },
      { itemID = 4541, kind = "food", minLevel = 5, itemLevel = 15, price = 125 },
      { itemID = 4542, kind = "food", minLevel = 15, itemLevel = 25, price = 500 },
      { itemID = 159, kind = "drink", minLevel = 1, itemLevel = 5, price = 25 },
      { itemID = 1179, kind = "drink", minLevel = 5, itemLevel = 15, price = 125 },
      { itemID = 9999, kind = "both", minLevel = 10, itemLevel = 20, price = 300 },
    }
    local best = Logic.BestFood(items, 12)
    expect({ best.food.itemID, best.drink.itemID }).toEqual({ 9999, 9999 })
    best = Logic.BestFood(items, 20)
    expect({ best.food.itemID, best.drink.itemID }).toEqual({ 4542, 9999 })
    best = Logic.BestFood(items, 4)
    expect({ best.food.itemID, best.drink.itemID }).toEqual({ 4540, 159 })
    expect(Logic.BestFood({ { itemID = 1, kind = "food", minLevel = 45, price = 1 } }, 10)).toEqual({})
    local tie = Logic.BestFood({ { itemID = 2, kind = "food", minLevel = 5, itemLevel = 15, price = 200 },
      { itemID = 3, kind = "food", minLevel = 5, itemLevel = 15, price = 100 } }, 10)
    expect(tie.food.itemID).toBe(3)
  end)
end)

describe("Best food at a vendor", function()
  -- A vendor (npc 3933) selling food and drink; items: { id, name, price, spell, minLevel, itemLevel }
  local STOCK = {
    { 4540, "Tough Hunk of Bread", 25, "Food", 1, 5 },
    { 4541, "Freshly Baked Bread", 125, "Food", 5, 15 },
    { 4542, "Moist Cornbread", 500, "Food", 15, 25 },
    { 159, "Refreshing Spring Water", 25, "Drink", 1, 5 },
    { 1179, "Ice Cold Milk", 125, "Drink", 5, 15 },
    { 2901, "Mining Pick", 81, nil, 0, 4 }, -- not food
  }
  local function shop(level, mana)
    local t = start()
    local byId = {}
    for i, it in ipairs(STOCK) do byId[it[1]] = it end
    local env = t.env
    env.GetMerchantNumItems = function() return #STOCK end
    env.GetMerchantItemID = function(i) return STOCK[i] and STOCK[i][1] end
    env.GetMerchantItemInfo = function(i) local it = STOCK[i] return it[2], 134400, it[3], 1, -1, true, true, false end
    env.C_Item = env.C_Item or {}
    env.C_Item.GetItemInfoInstant = function(id) local it = byId[id] return id, "", "", "", 134400, it and it[4] and 0 or 2, it and it[4] and 5 or 0 end
    env.C_Item.GetItemInfo = function(id) local it = byId[id] if it then return it[2], "link", 1, it[6], it[5] end end
    env.C_Item.GetItemSpell = function(id) local it = byId[id] if it and it[4] then return it[4], it[4] == "Food" and 433 or 430 end end
    env.C_Spell = env.C_Spell or {}
    env.C_Spell.GetSpellName = function(id) if id == 433 then return "Food" elseif id == 430 then return "Drink" end end
    env.UnitLevel = function() return level end
    env.UnitPowerType = function() return mana and 0 or 1 end
    env.UnitGUID = function(unit) if unit == "npc" then return "Creature-0-1-0-0-3933-0" end end
    env.GetCoinTextureString = function(c) return c .. "c" end
    t.ctl.Fire("PLAYER_LEVEL_UP", level)
    t.ctl.Advance(0)
    return t
  end
  -- the merchant window: page 1 of 10 items a page, its item buttons
  local function window(t)
    local env = t.env
    env.MERCHANT_ITEMS_PER_PAGE = 10
    env.MerchantFrame = t.ctl.CreateFrame("Frame", "MerchantFrame")
    env.MerchantFrame.page, env.MerchantFrame.selectedTab = 1, 1
    for i = 1, 10 do t.ctl.CreateFrame("Button", "MerchantItem" .. i .. "ItemButton") end
  end
  local function open(t)
    window(t)
    t.ctl.Fire("MERCHANT_SHOW")
    t.ctl.Advance(0.5)
    local Food, shown = t.ns.Modules.Conveniences.Food, {}
    for slot = 1, 10 do
      local g = Food:GetGlow(slot)
      if g and g:IsShown() then shown[#shown + 1] = slot end
    end
    local names = {}
    for i, item in ipairs(Food:GetBest()) do names[i] = item.name end
    return shown, names
  end

  it("glows nothing until switched on", function()
    local t = shop(12, true)
    expect(t.ns.Events:Has("MERCHANT_SHOW")).toBe(true) -- the vendor visit itself listens
    expect({ open(t) }).toEqual({ {}, {} })
  end)

  it("glows the best food and drink for the level in the merchant window, on its page only", function()
    local t = shop(12, true)
    t.set("food.enabled", true)
    expect({ open(t) }).toEqual({ { 2, 5 }, { "Freshly Baked Bread", "Ice Cold Milk" } })
    local Food = t.ns.Modules.Conveniences.Food
    t.env.MerchantFrame.page = 2 -- the next page: those items are not on it
    Food:Paint()
    expect(Food:GetGlow(2):IsShown()).toBe(false)
    t.env.MerchantFrame.page = 1
    Food:Paint()
    expect(Food:GetGlow(2):IsShown()).toBe(true)
    t.ctl.Fire("MERCHANT_CLOSED")
    expect({ Food:GetGlow(2):IsShown(), #Food:GetBest() }).toEqual({ false, 0 })
  end)

  it("leaves drink out for a player without mana", function()
    local t = shop(20, false)
    t.set("food.enabled", true)
    expect({ open(t) }).toEqual({ { 3 }, { "Moist Cornbread" } })
  end)
end)

describe("Sound follows the output device", function()
  local Audio
  it("restarts on System Default, out of combat, but not on a party change's voice event", function()
    local _, _, ns = T.WoW.Boot()
    Audio = ns.Modules.Conveniences.Audio
    expect(Audio.ShouldRestart(100, nil, true, false)).toBe(true)
    expect(Audio.ShouldRestart(100, 99, true, false)).toBe(false) -- 1 s after a restart: its own event
    expect(Audio.ShouldRestart(100, 97.5, true, false)).toBe(true) -- 2.5 s after: the player switched again
    expect(Audio.ShouldRestart(100, 90, true, false)).toBe(true)
    expect(Audio.ShouldRestart(100, nil, false, false)).toBe(false) -- a chosen device
    expect(Audio.ShouldRestart(100, nil, true, true)).toBe(false) -- in combat
    expect(Audio.ShouldRestart(100, nil, true, false, nil, nil)).toBe(true) -- any device event: a switch
    expect(Audio.ShouldRestart(100, nil, true, false, nil, nil, 99)).toBe(false) -- just after leaving a party
    expect(Audio.ShouldRestart(100, nil, true, false, nil, nil, 92)).toBe(false) -- 8 s after: still its echo
    expect(Audio.ShouldRestart(100, nil, true, false, nil, nil, 101)).toBe(false) -- the group event came after it
    expect(Audio.ShouldRestart(100, nil, true, false, nil, nil, 80)).toBe(true) -- long after: a switch
    expect(Audio.ShouldRestart(100, nil, true, false, "spk", "head", 99)).toBe(true) -- the list shows a switch
  end)

  it("hears nothing while off; a burst makes one restart, leaving a party none", function()
    local restarts = 0
    local env, ctl, ns = T.WoW.Boot({ globals = {
      Sound_GameSystem_RestartSoundSystem = function() restarts = restarts + 1 end,
    } })
    Audio = ns.Modules.Conveniences.Audio
    expect({ Audio:GetState().running, ns.Events:Has("SOUND_DEVICE_UPDATE") }).toEqual({ false, false })
    ns.DB:Set("modules.Conveniences.audio.enabled", true)
    expect(Audio:GetState().running).toBe(true)
    ctl.Fire("GROUP_LEFT") -- left the party: voice chat says its devices changed
    ctl.Fire("VOICE_CHAT_OUTPUT_DEVICES_UPDATED")
    ctl.Advance(5)
    expect(restarts).toBe(0)
    ctl.Advance(5)
    ctl.Fire("VOICE_CHAT_OUTPUT_DEVICES_UPDATED") -- headphones: the only event Forever sends
    ctl.Fire("VOICE_CHAT_OUTPUT_DEVICES_UPDATED")
    ctl.Advance(1)
    expect(restarts).toBe(1)
    ctl.Fire("SOUND_DEVICE_UPDATE") -- the restart's own echo
    ctl.Advance(5)
    expect(restarts).toBe(1)
    ns.DB:Set("modules.Conveniences.audio.enabled", false)
    expect(ns.Events:Has("SOUND_DEVICE_UPDATE")).toBe(false)
  end)

  it("follows every switch, a few seconds apart, and never restarts in a loop", function()
    local restarts = 0
    local env, ctl, ns = T.WoW.Boot({ globals = {
      Sound_GameSystem_RestartSoundSystem = function() restarts = restarts + 1 end,
    } })
    Audio = ns.Modules.Conveniences.Audio
    ns.DB:Set("modules.Conveniences.audio.enabled", true)
    for i = 1, 3 do -- user report 2026-11-14: switched 5 times, not every one followed
      ctl.Fire("VOICE_CHAT_OUTPUT_DEVICES_UPDATED")
      ctl.Advance(4)
      expect(restarts).toBe(i)
    end
    ctl.Advance(30)
    for _ = 1, 8 do -- an echo later than the quiet window, again and again
      ctl.Fire("SOUND_DEVICE_UPDATE")
      ctl.Advance(3)
    end
    expect(restarts).toBe(3 + Audio.BURST)
    expect({ Audio.TooMany({ 1, 2, 3, 4 }, 10), Audio.TooMany({ 1, 2, 3, 4 }, 40) }).toEqual({ true, false })
  end)

  it("looks again a moment later when the device list shows a late switch", function()
    local restarts, default = 0, "Speakers"
    local env, ctl, ns = T.WoW.Boot({ globals = {
      Sound_GameSystem_RestartSoundSystem = function() restarts = restarts + 1 end,
      C_VoiceChat = { GetAvailableOutputDevices = function() return { { deviceID = default, isSystemDefault = true } } end },
    } })
    ns.DB:Set("modules.Conveniences.audio.enabled", true)
    ctl.Fire("GROUP_LEFT")
    ctl.Fire("VOICE_CHAT_OUTPUT_DEVICES_UPDATED")
    ctl.Advance(1)
    expect(restarts).toBe(0)
    default = "Headset"
    ctl.Advance(3)
    expect(restarts).toBe(1)
  end)

  it("restarts for nothing a party change sends, late, twice, or with no group event at all", function()
    -- user report 2026-11-15: leaving the party still said "your sound device changed"
    local restarts, grouped = 0, true
    local env, ctl, ns = T.WoW.Boot({ globals = {
      Sound_GameSystem_RestartSoundSystem = function() restarts = restarts + 1 end,
      IsInGroup = function() return grouped end,
    } })
    Audio = ns.Modules.Conveniences.Audio
    ns.DB:Set("modules.Conveniences.audio.enabled", true)
    ctl.Fire("GROUP_LEFT")
    ctl.Advance(5) -- the voice channel goes a few seconds later, with both device events
    ctl.Fire("VOICE_CHAT_OUTPUT_DEVICES_UPDATED")
    ctl.Fire("SOUND_DEVICE_UPDATE")
    ctl.Advance(5)
    expect(restarts).toBe(0)
    ctl.Advance(20)
    grouped = false -- left with no group event: only the group state tells
    ctl.Fire("VOICE_CHAT_OUTPUT_DEVICES_UPDATED")
    ctl.Advance(5)
    expect(restarts).toBe(0)
    ctl.Advance(20)
    ctl.Fire("VOICE_CHAT_OUTPUT_DEVICES_UPDATED") -- a real switch, long after: followed
    ctl.Advance(2)
    expect(restarts).toBe(1)
    local log = Audio:GetLog()
    expect({ log[#log].look, log[#log].restart }).toEqual({ "first", true })
    ns.Slash:Dispatch("debug audio")
    expect(ctl.errors).toEqual({})
  end)
end)
