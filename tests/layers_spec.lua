-- Services/Layers and Modules/Layers (docs/27-FEATURE-LAYERS.md, ADR-082): the layer read from NPC GUIDs, the
-- messages friends and guild members exchange, a friend's layer on their tooltip, the layer change notice, the quick
-- menu's "Change layer" and a change through a friend (invite, accept, leave once moved). A fake client records what
-- CraftBuddy sends and does.

local MAP, OTHER_MAP = 1411, 1454 -- Durotar, Orgrimmar

-- What every message of this client ends with: its player GUID and the name the game invites it by (0.2.27).
local ME = "|Player-1-0000ME|Me-Home"

local function guid(id, spawn) return "Creature-0-5250-0-" .. id .. "-3100-" .. (spawn or "0000AAAA") end

local function fakeDesc(kind, text)
  local d = { kind = kind, text = text, items = {}, enabled = true }
  local function add(child) d.items[#d.items + 1] = child return child end
  function d:CreateDivider() return add(fakeDesc("divider")) end
  function d:CreateTitle(t) return add(fakeDesc("title", t)) end
  function d:CreateButton(t, fn)
    local c = add(fakeDesc("button", t))
    c.onClick = fn
    return c
  end
  function d:CreateCheckbox(t) return add(fakeDesc("checkbox", t)) end
  function d:AddInitializer() end
  function d:SetEnabled(v) self.enabled = v end
  return d
end

-- opts.saved: CraftBuddyDB
local function start(opts)
  opts = opts or {}
  local s = { guids = { player = "Player-1-0000ME" }, sent = {}, bnet = {}, calls = {}, popups = {}, map = MAP, group = false, guild = { "Gil" },
    friends = { { name = "Fren", connected = true } }, bnetFriends = {}, postCalls = {}, prefixes = {} }
  local function call(name) return function(...) s.calls[#s.calls + 1] = table.concat({ name, ... }, ":") end end
  local env, ctl = T.WoW.NewEnv({ globals = {
    Enum = { UIMapType = { Zone = 3 }, TooltipDataType = { Item = 0, Unit = 2 } },
    C_Map = {
      GetBestMapForUnit = function() return s.map end,
      GetMapInfo = function(id) return { mapType = 3, name = id == MAP and "Durotar" or "Orgrimmar", parentMapID = 1414 } end,
    },
    UnitGUID = function(unit) return s.guids[unit] end,
    UnitName = function(unit) if unit == "player" then return "Me" end end,
    GetNormalizedRealmName = function() return "Home" end,
    UnitExists = function(unit) return s.guids[unit] ~= nil end,
    UnitIsPlayer = function(unit) return s.guids[unit] ~= nil and s.guids[unit]:find("^Player") ~= nil end,
    UnitFullName = function(unit)
      if unit == "player" then return "Me", nil end
      return s.names and s.names[unit], nil
    end,
    Ambiguate = function(name) return (name:gsub("%-Home$", "")) end,
    C_ChatInfo = {
      RegisterAddonMessagePrefix = function(prefix) s.prefixes[#s.prefixes + 1] = prefix return true end,
      SendAddonMessage = function(prefix, text, channel, target)
        s.sent[#s.sent + 1] = channel .. (target and (">" .. target) or "") .. " " .. text
        return true
      end,
    },
    BNSendGameData = function(id, prefix, text) s.bnet[#s.bnet + 1] = id .. " " .. text end,
    BNGetNumFriends = function() return #s.bnetFriends end,
    C_BattleNet = {
      GetFriendNumGameAccounts = function() return 1 end,
      GetFriendGameAccountInfo = function(i) return s.bnetFriends[i] end,
      GetGameAccountInfoByID = function(id)
        for _, g in ipairs(s.bnetFriends) do if g.gameAccountID == id then return g end end
      end,
      GetAccountInfoByGUID = function() return nil end,
    },
    BNET_CLIENT_WOW = "WoW",
    IsInGuild = function() return #s.guild > 0 end,
    GetNumGuildMembers = function() return #s.guild end,
    GetGuildRosterInfo = function(i) return s.guild[i] .. "-Home" end,
    C_FriendList = {
      GetNumFriends = function() return #s.friends end,
      GetFriendInfoByIndex = function(i) return s.friends[i] end,
      GetFriendInfo = function(name)
        for _, f in ipairs(s.friends) do if f.name == name then return f end end
      end,
      IsFriend = function() return false end,
    },
    IsInGroup = function() return s.group end,
    C_PartyInfo = { InviteUnit = call("InviteUnit"), LeaveParty = call("LeaveParty") },
    AcceptGroup = call("AcceptGroup"),
    StaticPopup_Hide = function(which) s.popups[#s.popups + 1] = which end,
    TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) s.postCalls[kind] = fn end },
  } })
  env.CraftBuddyDB = opts.saved
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local t = { ns = ns, ctl = ctl, env = env, s = s, M = ns.ModuleManager:Get("Layers"), Service = ns.Services.Layers }
  function t.chat()
    local out = {}
    for i, line in ipairs(ctl.chat) do out[i] = (line:gsub("^.-|r: ", "")) end
    return out
  end
  function t.last() local c = t.chat() return c[#c] end
  -- An NPC with this layer id comes under the mouse.
  function t.hover(id, spawn)
    s.guids.mouseover = guid(id, spawn)
    ctl.Fire("UPDATE_MOUSEOVER_UNIT")
  end
  function t.message(text, channel, sender) ctl.Fire("CHAT_MSG_ADDON", "CraftBuddyL", text, channel, sender) end
  function t.set(key, value) ns.DB:Set("modules.Layers." .. key, value) end
  return t
end

describe("Layers.Parse, Observe and NumberOf", function()
  local Layers = start({ saved = T.WoW.WithoutModules() }).Service

  it("reads the zone copy from a creature's or vehicle's GUID and nothing else", function()
    expect({ Layers.Parse("Creature-0-5250-0-4217-3100-00005A1B2C") }).toEqual({ 4217, "00005A1B2C" })
    expect(Layers.Parse("Vehicle-0-5250-0-88-28605-00001")).toBe(88)
    expect({ Layers.Parse("Player-5250-0A1B2C3D"), Layers.Parse("Pet-0-5250-0-4217-416-0100"), Layers.Parse(nil),
      Layers.Parse("Creature-0-5250-0-0-3100-1") }).toEqual({})
  end)

  it("takes the first reading in a zone at once and a new copy only when two NPCs show it", function()
    local st = {}
    expect({ Layers.Observe(st, MAP, 100, "a") }).toEqual({ "first" })
    expect({ Layers.Observe(st, MAP, 100, "b") }).toEqual({})
    expect({ Layers.Observe(st, MAP, 200, "c") }).toEqual({}) -- one odd NPC is not enough
    expect({ Layers.Observe(st, MAP, 200, "c") }).toEqual({}) -- nor the same one twice
    expect({ Layers.Observe(st, MAP, 200, "d") }).toEqual({ "changed", 100 })
    expect(st.id).toBe(200)
    expect({ Layers.Observe(st, OTHER_MAP, 7, "e") }).toEqual({ "first" }) -- another zone: its own ids
    expect({ st.map, st.id }).toEqual({ OTHER_MAP, 7 })
  end)

  it("numbers a copy by its place among the ids known in the zone", function()
    local ids = { [300] = true, [100] = true, [200] = true }
    expect({ Layers.NumberOf(ids, 100) }).toEqual({ 1, 3 })
    expect({ Layers.NumberOf(ids, 300) }).toEqual({ 3, 3 })
    expect(Layers.NumberOf(ids, 5)).toBe(nil)
  end)
end)

describe("Layers.Logic", function()
  local Logic = start({ saved = T.WoW.WithoutModules() }).ns.Modules.Layers.Logic

  it("writes and reads its messages, and ignores anything else", function()
    expect(Logic.Status(MAP, 100, true)).toBe("S|1|1411|100|r||")
    expect(Logic.Decode(Logic.Status(MAP, 100, false, "Player-1-AB", "Xyz-Realm")))
      .toEqual({ kind = "status", map = MAP, id = 100, reply = false, guid = "Player-1-AB", invite = "Xyz-Realm" })
    expect(Logic.Decode(Logic.Hop(MAP, 200, "Player-1-AB", "Xyz-Realm")))
      .toEqual({ kind = "hop", map = MAP, id = 200, guid = "Player-1-AB", invite = "Xyz-Realm" })
    expect(Logic.Status(MAP, 1, false, "a|b", nil)).toBe("S|1|1411|1|-||") -- a "|" could not be read back
    expect(Logic.Decode(Logic.Status(MAP, 100, true))).toEqual({ kind = "status", map = MAP, id = 100, reply = true })
    expect(Logic.Decode(Logic.Status(MAP, 0, false))).toEqual({ kind = "status", map = MAP, id = 0, reply = false })
    expect(Logic.Decode(Logic.Hop(MAP, 200))).toEqual({ kind = "hop", map = MAP, id = 200 })
    expect(Logic.Decode(Logic.No("group"))).toEqual({ kind = "no", reason = "group" })
    expect({ Logic.Decode("S|2|1411|100|r"), Logic.Decode("H|1|1411|0"), Logic.Decode("N|1|why"), Logic.Decode("hello"),
      Logic.Decode(nil) }).toEqual({})
  end)

  it("hears the guild and friends as set, and nobody else", function()
    local both, guildOnly = { guild = true, friends = true }, { guild = true, friends = false }
    expect({ Logic.Allowed("guild", both), Logic.Allowed("friend", both), Logic.Allowed("bnet", both), Logic.Allowed(nil, both) })
      .toEqual({ true, true, true, false })
    expect({ Logic.Allowed("friend", guildOnly), Logic.Allowed("bnet", guildOnly), Logic.Allowed("guild", guildOnly) })
      .toEqual({ false, false, true })
  end)

  it("matches names with or without the realm", function()
    expect({ Logic.SameName("Xyz", "xyz"), Logic.SameName("Xyz", "Xyz-Realm"), Logic.SameName("Xyz-A", "Xyz-B"),
      Logic.SameName("Xyz", "Abc"), Logic.SameName(nil, "Xyz") }).toEqual({ true, true, false, false, false })
  end)

  it("invites only out of combat, groups and dungeons, on the asked layer", function()
    local here = { map = MAP, id = 200 }
    local function answer(over)
      local s = { enabled = true, here = here, ask = { map = MAP, id = 200 } }
      for k, v in pairs(over or {}) do s[k] = v end
      return Logic.HostAnswer(s)
    end
    expect({ answer(), answer({ enabled = false }), answer({ inCombat = true }), answer({ inInstance = true }),
      answer({ inGroup = true }), answer({ ask = { map = MAP, id = 100 } }), answer({ here = false }) })
      .toEqual({ "invite", "off", "combat", "instance", "group", "layer", "layer" })
  end)

  it("says why a change cannot be asked for", function()
    local here = { map = MAP, id = 100 }
    local function why(over)
      local s = { here = here, target = { map = MAP, id = 200 } }
      for k, v in pairs(over or {}) do s[k] = v end
      return Logic.CannotAsk(s)
    end
    expect({ why(), why({ pending = true }), why({ inCombat = true }), why({ inGroup = true }), why({ here = false }),
      why({ target = { map = OTHER_MAP, id = 200 } }), why({ target = { map = MAP, id = 100 } }) })
      .toEqual({ nil, "pending", "combat", "group", "unknown", "zone", "same" })
  end)

  it("sends a burst, then about one a second", function()
    local b, sent = {}, 0
    for _ = 1, 12 do if Logic.Spend(b, 0) then sent = sent + 1 end end
    expect(sent).toBe(Logic.BURST)
    expect({ Logic.Spend(b, 0.5), Logic.Spend(b, 1.1) }).toEqual({ false, true })
  end)
end)

describe("Layers module", function()
  it("starts on: reads NPCs, tells nothing for the first reading, and the change with both numbers", function()
    local t = start()
    expect({ t.Service:IsLive(), t.M:IsRunning() }).toEqual({ true, true, true })
    expect(t.s.prefixes).toEqual({ "CraftBuddyL" })
    local before = #t.chat()
    t.hover(100, "a")
    expect(t.Service:Get()).toEqual({ map = MAP, id = 100 })
    expect(#t.chat()).toBe(before)
    t.hover(200, "b")
    t.hover(200, "c")
    expect(t.Service:Get()).toEqual({ map = MAP, id = 200 })
    expect(t.last()).toBe("Your layer changed: Layer 1 > Layer 2 (Durotar)")
    expect(#t.ctl.errors).toBe(0)
  end)

  it("forgets the layer in a new zone without a notice", function()
    local t = start()
    t.hover(100, "a")
    local before = #t.chat()
    t.s.map = OTHER_MAP
    t.ctl.Fire("ZONE_CHANGED_NEW_AREA")
    expect(t.Service:Get()).toBe(nil)
    t.hover(7, "x")
    expect({ t.Service:Get(), #t.chat() }).toEqual({ { map = OTHER_MAP, id = 7 }, before })
  end)

  it("says hello to the guild and online friends, then tells changes to the ones using CraftBuddy", function()
    local t = start()
    t.s.bnetFriends = { { isOnline = true, clientProgram = "WoW", gameAccountID = 77, characterName = "Bee", realmName = "Far Away" } }
    t.hover(100, "a")
    t.ctl.Advance(t.M.HELLO_DELAY + 0.1)
    expect(t.s.sent).toEqual({ "GUILD S|1|1411|100|r" .. ME, "WHISPER>Fren S|1|1411|100|r" .. ME })
    expect(t.s.bnet).toEqual({ "77 S|1|1411|100|r" .. ME })
    -- Fren answers; Bee does not: only Fren hears the change
    t.message("S|1|1411|300|-", "WHISPER", "Fren-Home")
    t.s.sent, t.s.bnet = {}, {}
    t.hover(200, "b")
    t.hover(200, "c")
    t.ctl.Advance(t.M.UPDATE_DELAY + 0.1)
    expect(t.s.sent).toEqual({ "GUILD S|1|1411|200|-" .. ME, "WHISPER>Fren S|1|1411|200|-" .. ME })
    expect(t.s.bnet).toEqual({})
  end)

  it("keeps friends' and guild members' layers, answers a hello, and ignores strangers", function()
    local t = start()
    t.hover(100, "a")
    t.message("S|1|1411|300|r", "GUILD", "Gil-Home")
    t.message("S|1|1411|500|-", "WHISPER", "Stranger-Home")
    local peers = t.Service:GetPeers()
    expect(#peers).toBe(1)
    expect({ peers[1].name, peers[1].id, peers[1].zone, peers[1].via }).toEqual({ "Gil", 300, "Durotar", "guild" })
    t.s.sent = {}
    t.ctl.Advance(t.M.REPLY_JITTER + 0.1)
    expect(t.s.sent).toEqual({ "WHISPER>Gil S|1|1411|100|-" .. ME })
    -- my own layer is numbered among the ones my friends told
    expect({ t.M:LayerText(MAP, 100), t.M:LayerText(MAP, 300) }).toEqual({ "Layer 1", "Layer 2" })
  end)

  it("does not hear the guild while guild sharing is off", function()
    local t = start()
    t.set("share.guild", false)
    t.message("S|1|1411|300|-", "GUILD", "Gil-Home")
    expect(#t.Service:GetPeers()).toBe(0)
  end)

  it("puts a friend's layer on their tooltip", function()
    local t = start()
    t.hover(100, "a")
    t.message("S|1|1411|300|-", "WHISPER", "Fren-Home")
    t.message("S|1|1411|100|-", "GUILD", "Gil-Home")
    local post = t.s.postCalls[2]
    expect(type(post)).toBe("function")
    local function tip(unit, name)
      t.s.guids[unit] = "Player-5250-00000001"
      t.s.names = { [unit] = name }
      local lines = {}
      local tooltip = { GetUnit = function() return name, unit end, AddLine = function(_, text) lines[#lines + 1] = text end }
      post(tooltip)
      return lines
    end
    expect(tip("party1", "Fren")[1]:find("Layer 2 · Durotar", 1, true) ~= nil).toBe(true)
    expect(tip("party2", "Gil")[1]:find("Layer 1 · your layer", 1, true) ~= nil).toBe(true)
    expect(#tip("party3", "Nobody")).toBe(0)
    t.set("tooltip.enabled", false)
    expect(#tip("party1", "Fren")).toBe(0)
  end)

  it("lists friends on other layers of this zone under Change layer in the quick menu", function()
    local t = start()
    t.hover(100, "a")
    t.message("S|1|1411|300|-", "WHISPER", "Fren-Home")
    t.message("S|1|1411|100|-", "GUILD", "Gil-Home")
    t.message("S|1|1454|900|-", "GUILD", "Gil2-Home") -- not heard: Gil2 is not in the guild
    local root = fakeDesc("root")
    t.ns.UI.QuickMenu.Build(nil, root)
    local change
    for _, item in ipairs(root.items) do if item.text == "Change layer (Layer 1)" then change = item end end
    expect(change ~= nil).toBe(true)
    expect(#change.items).toBe(2)
    expect(change.items[1].text).toBe("Fren - Layer 2")
    expect({ change.items[2].text, change.items[2].enabled }).toEqual({ "Gil - Layer 1 (your layer)", false })
    t.message("S|1|1411|100|-", "WHISPER", "Fren-Home") -- Fren comes to my layer: nobody to go to
    root = fakeDesc("root")
    t.ns.UI.QuickMenu.Build(nil, root)
    for _, item in ipairs(root.items) do if item.text == "Change layer (Layer 1)" then change = item end end
    expect({ change.items[1].text, change.items[1].enabled }).toEqual({ "No friend on another layer in this zone", false })
    -- friends on my layer are listed too, greyed out (user request 2026-11-15)
    local shown = {}
    for i, item in ipairs(change.items) do shown[i] = item.text .. (item.enabled and "" or " (off)") end
    expect(shown).toEqual({ "No friend on another layer in this zone (off)", "Fren - Layer 1 (your layer) (off)",
      "Gil - Layer 1 (your layer) (off)" })
  end)

  it("changes layer through a friend: asks, accepts the invite, leaves the group once there", function()
    local t = start()
    t.hover(100, "a")
    t.message("S|1|1411|300|-", "WHISPER", "Fren-Home")
    t.s.sent = {}
    local root = fakeDesc("root")
    t.ns.UI.QuickMenu.Build(nil, root)
    local change
    for _, item in ipairs(root.items) do if item.text == "Change layer (Layer 1)" then change = item end end
    change.items[1].onClick()
    expect(t.s.sent).toEqual({ "WHISPER>Fren H|1|1411|300" .. ME })
    expect(t.last()).toBe("Asked Fren for an invite to Layer 2.")
    t.ctl.Fire("PARTY_INVITE_REQUEST", "Stranger")
    expect(t.s.calls).toEqual({})
    expect(t.last()).toBe("An invite came from Stranger, not from Fren. If it is theirs, accept it and the layer change goes on.")
    t.ctl.Fire("PARTY_INVITE_REQUEST", "Fren-Home")
    expect(t.s.calls).toEqual({ "AcceptGroup" })
    expect(t.s.popups).toEqual({ "PARTY_INVITE", "PARTY_INVITE_XREALM" })
    t.s.group = true
    -- the world around shows Fren's layer: two NPCs on nameplates, read by the watch
    t.s.guids.mouseover = nil
    t.s.guids.nameplate1, t.s.guids.nameplate2 = guid(300, "p1"), guid(300, "p2")
    t.ctl.Advance(t.M.WATCH_TICK + 0.1)
    expect(t.Service:Get()).toEqual({ map = MAP, id = 300 })
    expect(t.s.calls).toEqual({ "AcceptGroup", "LeaveParty" })
    expect(t.last()).toBe("You are on Layer 2 now: left Fren's group.")
    expect(t.M:Pending()).toBe(nil)
    expect(#t.ctl.errors).toBe(0)
  end)

  it("says when the friend cannot invite, and when no invite comes", function()
    local t = start()
    t.hover(100, "a")
    t.message("S|1|1411|300|-", "WHISPER", "Fren-Home")
    local fren = t.Service:GetPeer("Fren")
    expect(t.M:RequestHop(fren)).toBe(true)
    t.message("N|1|group", "WHISPER", "Fren-Home")
    expect({ t.last(), t.M:Pending() }).toEqual({ "Fren is in a group and cannot invite you.", nil })
    expect(t.M:RequestHop(fren)).toBe(true)
    t.ctl.Advance(t.M.ASK_TIMEOUT + 0.1)
    expect({ t.last(), t.M:Pending() }).toEqual({ "Fren did not invite you.", nil })
    t.s.group = true
    expect(t.M:RequestHop(fren)).toBe(false)
    expect(t.last()).toBe("Leave your group first: Fren cannot invite you while you are in one.")
  end)

  it("goes on when the invite is accepted by hand", function()
    local t = start()
    t.hover(100, "a")
    t.message("S|1|1411|300|-", "WHISPER", "Fren-Home")
    expect(t.M:RequestHop(t.Service:GetPeer("Fren"))).toBe(true)
    t.ctl.Fire("GROUP_ROSTER_UPDATE") -- not in a group yet: nothing
    expect(t.M:Pending().phase).toBe("asked")
    t.s.group = true
    t.ctl.Fire("GROUP_ROSTER_UPDATE")
    expect({ t.M:Pending().phase, t.last() })
      .toEqual({ "joined", "In Fren's group: waiting for the new layer. Hover over an NPC to check it." })
    t.ctl.Advance(t.M.ASK_TIMEOUT + 0.1)
    expect(t.last() ~= "Fren did not invite you.").toBe(true)
    t.s.guids.nameplate1, t.s.guids.nameplate2 = guid(300, "p1"), guid(300, "p2")
    t.ctl.Advance(t.M.WATCH_TICK + 0.1)
    expect(t.s.calls).toEqual({ "LeaveParty" })
    expect(#t.ctl.errors).toBe(0)
  end)

  it("answers a guild member it heard on the guild channel though the roster does not list them", function()
    local t = start()
    t.hover(100, "a")
    t.message("S|1|1411|200|-", "GUILD", "Far-Away")
    t.message("H|1|1411|100", "WHISPER", "Far-Away")
    expect(t.s.calls).toEqual({ "InviteUnit:Far-Away" })
    t.s.calls = {}
    t.message("H|1|1411|100", "WHISPER", "Unheard-Away") -- never heard: still nothing
    expect(t.s.calls).toEqual({})
  end)

  it("invites a friend who asks for its layer, and says why not when it cannot", function()
    local t = start()
    t.hover(100, "a")
    t.message("H|1|1411|100", "WHISPER", "Fren-Home")
    expect(t.s.calls).toEqual({ "InviteUnit:Fren" })
    t.ctl.Advance(t.M.INVITE_CHECK + 0.1) -- the game did not say "Cannot find player"
    expect(t.last()).toBe("Invited Fren: they asked for your layer.")
    t.s.sent, t.s.calls = {}, {}
    t.message("H|1|1411|100", "WHISPER", "Stranger-Home")
    t.message("H|1|1411|100", "GUILD", "Gil-Home") -- a request is never heard on the guild channel
    expect({ t.s.calls, t.s.sent }).toEqual({ {}, {} })
    t.s.group = true
    t.message("H|1|1411|100", "WHISPER", "Gil-Home")
    expect({ t.s.calls, t.s.sent }).toEqual({ {}, { "WHISPER>Gil N|1|group" } })
    t.s.group, t.s.sent = false, {}
    t.set("hop.host", false)
    t.message("H|1|1411|100", "WHISPER", "Gil-Home")
    expect({ t.s.calls, t.s.sent }).toEqual({ {}, { "WHISPER>Gil N|1|off" } })
  end)

  it("invites by the name the friend sent, tries shorter names the game can find, and says when none works", function()
    local Logic = start({ saved = T.WoW.WithoutModules() }).ns.Modules.Layers.Logic
    expect(Logic.InviteNames("Vanlera-Realm6", "Vanlera Unseen-Realm6"))
      .toEqual({ "Vanlera-Realm6", "Vanlera Unseen-Realm6", "Vanlera Unseen", "Vanlera" })
    expect(Logic.InviteNames(nil, "Fren")).toEqual({ "Fren" })
    local t = start()
    t.s.friends[#t.s.friends + 1] = { name = "Vanlera Unseen-Realm6", connected = true }
    t.hover(100, "a")
    -- an older client: no name to invite by; the name its message came from is not one the game finds
    t.message("H|1|1411|100", "WHISPER", "Vanlera Unseen-Realm6")
    expect(t.s.calls).toEqual({ "InviteUnit:Vanlera Unseen-Realm6" })
    t.ctl.Fire("CHAT_MSG_SYSTEM", "Cannot find player 'Vanlera Unseen-Realm6'.")
    expect(t.s.calls).toEqual({ "InviteUnit:Vanlera Unseen-Realm6", "InviteUnit:Vanlera-Realm6" })
    t.ctl.Advance(t.M.INVITE_CHECK + 0.1)
    expect(t.last()).toBe("Invited Vanlera Unseen-Realm6: they asked for your layer.")
    -- a newer client sends its name: that one first; when nothing works the friend hears why
    t.s.calls, t.s.sent = {}, {}
    t.message("H|1|1411|100|Player-6-VAN|Vanlera-Realm6", "WHISPER", "Vanlera Unseen-Realm6")
    for _, name in ipairs({ "Vanlera-Realm6", "Vanlera Unseen-Realm6", "Vanlera Unseen", "Vanlera" }) do
      t.ctl.Fire("CHAT_MSG_SYSTEM", "Cannot find player '" .. name .. "'.")
    end
    expect(#t.s.calls).toBe(4)
    expect(t.s.sent).toEqual({ "WHISPER>Vanlera Unseen-Realm6 N|1|fail" })
    expect(t.last()).toBe("Could not invite Vanlera-Realm6: the game did not find them by name.")
  end)

  it("knows the friend's invite by their GUID, whatever name it comes under", function()
    local t = start()
    t.s.friends[#t.s.friends + 1] = { name = "Vanlera Unseen-Realm6", connected = true }
    t.hover(100, "a")
    t.message("S|1|1411|300|-|Player-6-VAN|Vanlera-Realm6", "WHISPER", "Vanlera Unseen-Realm6")
    local p = t.Service:GetPeer("Vanlera Unseen-Realm6")
    expect({ p.guid, p.invite, t.M.NameOf(p) }).toEqual({ "Player-6-VAN", "Vanlera-Realm6", "Vanlera-Realm6" })
    expect(t.M:RequestHop(p)).toBe(true)
    t.ctl.Fire("PARTY_INVITE_REQUEST", "Vanlera Seen", nil, nil, nil, nil, nil, "Player-6-OTHER")
    expect(t.s.calls).toEqual({}) -- another GUID: the first word of the name is not enough
    t.ctl.Fire("PARTY_INVITE_REQUEST", "Someone", nil, nil, nil, nil, nil, "Player-6-VAN")
    expect(t.s.calls).toEqual({ "AcceptGroup" })
    -- a GUID the client gives otherwise does not hide the friend's own name (user report 2026-11-16)
    t.M:Pending().phase = "asked"
    t.ctl.Fire("PARTY_INVITE_REQUEST", "Vanlera-Realm6", nil, nil, nil, nil, nil, "Player-99-VAN")
    expect(t.s.calls).toEqual({ "AcceptGroup", "AcceptGroup" })
    -- and their tooltip, by GUID
    t.s.guids.party1 = "Player-6-VAN"
    t.s.names = { party1 = "Vanlera" }
    expect(t.M.TooltipLine("party1")).toBe("Layer 2 · Durotar")
  end)

  it("with every switch off, reads nothing and hears nothing (ADR-072); safe mode the same", function()
    local t = start({ saved = { modules = { Layers = { share = { enabled = false }, notify = { enabled = false },
      hop = { enabled = false }, tooltip = { enabled = false } } } } })
    expect({ t.Service:IsLive(), t.M:IsRunning() }).toEqual({ false, false, false })
    expect(t.s.prefixes).toEqual({})
    t.ctl.Advance(t.M.HELLO_DELAY + 1)
    expect(t.s.sent).toEqual({})
    expect(t.s.postCalls[2]).toBe(nil)
    local root = fakeDesc("root")
    t.ns.UI.QuickMenu.Build(nil, root)
    for _, item in ipairs(root.items) do expect(item.text ~= "Change layer").toBe(true) end
    local on = start()
    on.env.SlashCmdList.CRAFTBUDDY("safe")
    expect({ on.Service:IsLive(), on.M:IsRunning() }).toEqual({ false, false, false })
    on.env.SlashCmdList.CRAFTBUDDY("safe off")
    expect({ on.Service:IsLive(), on.M:IsRunning() }).toEqual({ true, true, true })
  end)

  it("lets everything go when the module is switched off, and comes back with it", function()
    local t = start()
    t.hover(100, "a")
    t.ns.ModuleManager:SetEnabled("Layers", false)
    expect({ t.Service:IsLive(), t.M:IsRunning() }).toEqual({ false, false, false })
    expect(#t.ns.UI.QuickMenu:GetEntries()).toBe(0)
    expect(t.ns.Services.Features:Get("layers.share")).toBe(nil)
    t.ns.ModuleManager:SetEnabled("Layers", true)
    expect({ t.Service:IsLive(), t.M:IsRunning() }).toEqual({ true, true, true })
    expect(#t.ns.UI.QuickMenu:GetEntries()).toBe(1)
  end)

  it("shows the page in the sidebar's Social group with its cards", function()
    local t = start()
    local groups = t.ns.ModuleManager:GetGroups()
    local social = groups[#groups]
    expect({ social.id, social.modules[1].name }).toEqual({ "social", "Layers" })
    local ids = {}
    for i, g in ipairs(t.M:GetSearchGroups()) do ids[i] = g.id end
    expect(ids).toEqual({ "here", "share", "hop" })
    -- the page draws: my layer, a friend on another layer with Switch, one on mine without
    t.env.UISpecialFrames = {}
    t.hover(100, "a")
    t.message("S|1|1411|300|-", "WHISPER", "Fren-Home")
    t.message("S|1|1411|100|-", "GUILD", "Gil-Home")
    t.ns.UI.MainFrame:Open("Layers")
    t.ctl.Advance(0)
    local page = t.ns.Modules.Layers.Page
    expect(page.HereText()).toBe("Layer 1 · Durotar")
    local card = page:GetFrame():GetCard("share")
    expect(card ~= nil).toBe(true)
    expect({ page.PeerState(t.Service:GetPeer("Fren"), t.Service:Get()), page.PeerState(t.Service:GetPeer("Gil"), t.Service:Get()) })
      .toEqual({ "other", "same" })
    expect(#t.ctl.errors).toBe(0)
  end)
end)
