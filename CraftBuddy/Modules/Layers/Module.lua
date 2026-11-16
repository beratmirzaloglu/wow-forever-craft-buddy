-- Layers module (docs/27-FEATURE-LAYERS.md): your layer, the layers of friends and guild members who use CraftBuddy,
-- and a layer change through one of them. Services/Layers reads the NPCs; this file talks to the others.
--
--   share    tells the guild and online friends your layer (addon messages, never chat) and hears theirs
--   tooltip  a friend's layer on their tooltip
--   notify   a chat line when your layer changes
--   hop      "Change layer" in the quick menu: a friend in your zone on another layer is asked to invite you, the
--            invite is accepted, and once the NPCs around you show the friend's layer you leave the group (a group
--            of two is disbanded by it)
--   host     a friend who asks gets an invite at once, unless you are in a group, in combat or in an instance
--
-- On by default (user request 2026-11-15); every switch can go off, and with all of them off nothing listens
-- (ADR-072). Nothing in safe mode.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, pairs, type, tostring, math_random = ipairs, pairs, type, tostring, math.random

ns.Modules.Layers = ns.Modules.Layers or {}
local Layers = ns.Modules.Layers
local Logic = Layers.Logic
local Service = ns.Services.Layers

local M = ns.ModuleManager:Register("Layers", {
  order = 60,
  titleKey = "MODULE_LAYERS_TITLE",
  navKey = "MODULE_LAYERS_NAV",
  descKey = "MODULE_LAYERS_DESC",
  icon = "Interface\\Icons\\Spell_Nature_AstralRecal",
  navIcon = "layers",
  group = "social",
  defaults = {
    share = { enabled = true, guild = true, friends = true }, -- friends: character and Battle.net friends
    tooltip = { enabled = true },
    notify = { enabled = true },
    hop = { enabled = true, host = true },
  },
})
Layers.Module = M
M.PATH = "modules.Layers."

M.HELLO_DELAY = 5 -- seconds after the start before the first "tell me yours" (the guild roster and friends load)
M.UPDATE_DELAY = 2 -- a layer change is told this long after it, once however many readings come
M.HEARTBEAT = 10 * 60 -- seconds: friends hear your layer again, so it does not age out (Service.PEER_TTL)
M.REPLY_JITTER = 3 -- a reply waits up to this long, so a whole guild does not answer at once
M.ASK_TIMEOUT = 30 -- seconds a friend has to invite you
M.WATCH = 90 -- seconds CraftBuddy watches for the new layer after joining the group
M.WATCH_TICK = 1
M.QUEUE_TICK = 0.25

local OWNER = "Layers.Module" -- the comms and the detection while on
local HOP = "Layers.Hop" -- the layer change in progress

local function setting(key)
  local v = M.db[key]
  return type(v) == "table" and v.enabled == true
end

local function active()
  return M:IsEnabled() and not ns.Integrations:IsSafeMode()
end

function M:Sharing() return active() and setting("share") end
function M:Notifying() return active() and setting("notify") end
function M:Tooltips() return self:Sharing() and setting("tooltip") end
function M:Hopping() return self:Sharing() and setting("hop") end
function M:Hosting() return self:Hopping() and self.db.hop.host ~= false end

-- "Layer 2" for a layer, "Layer ?" when its place is not known.
function M:LayerText(map, id)
  local n = map and id and id > 0 and Service:Number(map, id)
  return n and L:F("LAYERS_LAYER", { n = n }) or L.LAYERS_LAYER_UNKNOWN
end

---------------------------------------------------------------------------
-- Sending: one queue, spent at the client's pace (Logic.Spend)
---------------------------------------------------------------------------

local queue, budget, pump = {}, {}, nil
local talkers = {} -- short name -> true: friends seen using CraftBuddy this session (updates go to them only)

local function flush()
  while queue[1] and Logic.Spend(budget, GetTime()) do
    local m = table.remove(queue, 1)
    if m.bnet then
      Compat.SendBNetGameData(m.bnet, Logic.PREFIX, m.text)
    else
      Compat.SendAddonMessage(Logic.PREFIX, m.text, m.channel, m.target)
    end
  end
  if not queue[1] and pump then
    pump:Cancel()
    pump = nil
  end
end

local function send(text, channel, target, bnet)
  queue[#queue + 1] = { text = text, channel = channel, target = target, bnet = bnet }
  flush()
  if queue[1] and not pump then pump = C_Timer.NewTicker(M.QUEUE_TICK, function() Util.SafeCallAs("layers:send", flush) end) end
end

-- Sends a message to one person: a Battle.net game account or a character's whisper.
local function sendTo(peer, text)
  if type(peer) ~= "table" then return end
  if peer.bnet then return send(text, nil, nil, peer.bnet) end
  send(text, "WHISPER", peer.name)
end

local function statusText(reply)
  local here = Service:Get()
  local guid, invite = Compat.UnitGUID("player"), Compat.GetPlayerInviteName()
  if here then return Logic.Status(here.map, here.id, reply, guid, invite) end
  return Logic.Status(Compat.GetPlayerZoneMap() or 0, 0, reply, guid, invite)
end

-- How a friend is shown: the name they invite by, without the player's own realm, else the name their message came from.
function M.NameOf(p)
  if type(p) ~= "table" then return "?" end
  return (p.invite and Compat.ShortName(p.invite)) or p.name or "?"
end

-- Tells the guild and friends your layer. reply: everyone online is asked for theirs (the hello); otherwise only the
-- friends seen using CraftBuddy get it.
function M:Broadcast(reply)
  if not self:Sharing() then return end
  local text = statusText(reply)
  local s = self.db.share
  if s.guild ~= false and Compat.IsInGuild() then send(text, "GUILD") end
  if s.friends == false then return end
  for _, name in ipairs(Compat.GetOnlineFriends()) do
    if reply or talkers[Compat.ShortName(name) or name] then send(text, "WHISPER", name) end
  end
  for _, g in ipairs(Compat.GetOnlineBNetPlayers()) do
    if reply or talkers[Compat.ShortName(g.name) or g.name] then send(text, nil, nil, g.id) end
  end
end

local updateTimer, hello
local function scheduleUpdate()
  if updateTimer or hello then return end -- the hello still to come carries the new layer
  updateTimer = C_Timer.NewTimer(M.UPDATE_DELAY, function()
    updateTimer = nil
    Util.SafeCallAs("layers:update", M.Broadcast, M, false)
  end)
end

---------------------------------------------------------------------------
-- Who is talking: the guild, a character friend or a Battle.net friend's game
---------------------------------------------------------------------------

local guildNames, guildAt
local function isGuildMember(name)
  if not guildAt or GetTime() - guildAt > 60 then
    guildNames, guildAt = Compat.GetGuildNames(), GetTime()
  end
  local short = Compat.ShortName(name)
  return short ~= nil and guildNames[short] == true
end

-- "guild" | "friend" | nil for a whisper's sender. A friend already heard through an allowed way (a guild message, a
-- friend's whisper) counts as that, even when the friend list or the guild roster does not find their name (another
-- realm, a roster not loaded yet): their request for your layer is not dropped unanswered.
local function whisperRelation(name)
  if Compat.IsFriendName(name) then return "friend" end
  if isGuildMember(name) then return "guild" end
  local known = Service:GetPeer(Compat.ShortName(name) or name)
  if type(known) == "table" and (known.via == "guild" or known.via == "friend") then return known.via end
  return nil
end

local function isMe(name)
  return Logic.SameName(name, Compat.UnitFullName("player")) or Logic.SameName(name, Compat.ShortName(Compat.UnitFullName("player")))
end

---------------------------------------------------------------------------
-- Layer change (hop): the asking side and the host side
---------------------------------------------------------------------------

local pending -- { name, invite, guid, bnet, map, id, phase = "asked" | "joined", timer, watch }

local function endHop()
  if not pending then return end
  if pending.timer then pending.timer:Cancel() end
  if pending.watch then pending.watch:Cancel() end
  pending = nil
  ns.Events:OffAll(HOP)
  Service:Release(HOP)
end

function M:Pending() return pending end

local function say(key, args)
  Util.Print(args and L:F(key, args) or L[key])
end

-- Asks a friend (a Service peer) to invite you to their layer.
function M:RequestHop(peer)
  if not self:Hopping() or type(peer) ~= "table" then return false end
  local inInstance = Compat.IsInInstance()
  local reason = Logic.CannotAsk({ pending = pending ~= nil, inCombat = Compat.InCombat(), inInstance = inInstance,
    inGroup = Compat.IsInGroup(), here = Service:Get(), target = { map = peer.map, id = peer.id } })
  if reason then
    say("LAYERS_HOP_CANNOT_" .. reason:upper(), { name = M.NameOf(peer) })
    return false
  end
  pending = { name = peer.name, invite = peer.invite, guid = peer.guid, shown = M.NameOf(peer), bnet = peer.bnet,
    map = peer.map, id = peer.id, phase = "asked" }
  Service:Acquire(HOP)
  ns.Events:On("PARTY_INVITE_REQUEST", function(...) Util.SafeCallAs("layers:invite", M.OnInvite, M, ...) end, HOP)
  ns.Events:On("GROUP_ROSTER_UPDATE", function() Util.SafeCallAs("layers:group", M.OnGroup, M) end, HOP)
  pending.timer = C_Timer.NewTimer(M.ASK_TIMEOUT, function()
    if pending and pending.phase == "asked" then
      say("LAYERS_HOP_NO_INVITE", { name = pending.shown })
      endHop()
    end
  end)
  sendTo(peer, Logic.Hop(peer.map, peer.id, Compat.UnitGUID("player"), Compat.GetPlayerInviteName()))
  say("LAYERS_HOP_ASKED", { name = pending.shown, layer = self:LayerText(peer.map, peer.id) })
  return true
end

-- In the friend's group: CraftBuddy watches the NPCs around for their layer.
local function startWatch()
  pending.phase = "joined"
  if pending.timer then pending.timer:Cancel() end
  say("LAYERS_HOP_JOINED", { name = pending.shown })
  pending.watch = C_Timer.NewTicker(M.WATCH_TICK, function() Util.SafeCallAs("layers:watch", Service.Scan, Service) end)
  pending.timer = C_Timer.NewTimer(M.WATCH, function()
    if pending and pending.phase == "joined" then
      say("LAYERS_HOP_NOT_MOVED", { name = pending.shown })
      endHop()
    end
  end)
end

-- PARTY_INVITE_REQUEST (name, isTank, isHealer, isDamage, isNativeRealm, allowMultipleRoles, inviterGUID) while a
-- change is asked for: the friend's invite is accepted (Logic.Matches), any other is the player's to answer, and
-- the chat says whose it is.
function M:OnInvite(name, _, _, _, _, _, guid)
  if type(guid) ~= "string" or Compat.IsSecret(guid) then guid = nil end
  if not (pending and pending.phase == "asked") then return end
  if not Logic.Matches(name, guid, pending) then
    if type(name) == "string" and name ~= "" and not Compat.IsSecret(name) then
      say("LAYERS_HOP_OTHER_INVITE", { from = Compat.ShortName(name) or name, name = pending.shown })
    end
    return
  end
  if not Compat.AcceptGroupInvite() then return end
  startWatch()
end

-- GROUP_ROSTER_UPDATE while the invite is awaited: you were in no group when you asked (Logic.CannotAsk), so a group
-- now is the invite accepted by hand. The change goes on as if CraftBuddy had accepted it.
function M:OnGroup()
  if pending and pending.phase == "asked" and Compat.IsInGroup() then startWatch() end
end

-- The layer changed while a change is in progress: the friend's layer reached, the group is left.
local function onHopLayer(layer)
  if not (pending and pending.phase == "joined" and layer) then return end
  if layer.map ~= pending.map then
    endHop()
    return
  end
  if layer.id ~= pending.id then return end
  local name = pending.shown
  endHop()
  Compat.LeaveGroup()
  say("LAYERS_HOP_DONE", { name = name, layer = M:LayerText(layer.map, layer.id) })
end

-- Inviting a friend who asked: the names Logic.InviteNames gives, one after the other while the game answers
-- "Cannot find player" for the last one (it says so in chat within a moment).
M.INVITE_CHECK = 2 -- seconds the game has to say it found nobody by that name
local HOST = "Layers.Host"
local inviting -- { peer, names, i, timer }

local function stopInviting()
  if not inviting then return end
  if inviting.timer then inviting.timer:Cancel() end
  inviting = nil
  ns.Events:OffAll(HOST)
end

local function tryInvite()
  local job = inviting
  if not job then return end
  local name = job.names[job.i]
  if not name then
    stopInviting()
    sendTo(job.peer, Logic.No("fail"))
    say("LAYERS_HOST_INVITE_FAILED", { name = M.NameOf(job.peer) })
    return
  end
  Compat.InviteToGroup(name)
  if job.timer then job.timer:Cancel() end
  job.timer = C_Timer.NewTimer(M.INVITE_CHECK, function()
    if inviting ~= job then return end
    stopInviting()
    say("LAYERS_HOST_INVITED", { name = M.NameOf(job.peer) })
  end)
end

local function onSystemMessage(text)
  if not inviting or type(text) ~= "string" or Compat.IsSecret(text) then return end
  if text ~= Compat.BadPlayerText(inviting.names[inviting.i]) then return end
  inviting.i = inviting.i + 1
  tryInvite()
end

-- A friend asked for your layer.
local function onHopRequest(peer, msg)
  local inInstance = Compat.IsInInstance()
  local answer = Logic.HostAnswer({ enabled = M:Hosting(), inCombat = Compat.InCombat(), inInstance = inInstance,
    inGroup = Compat.IsInGroup(), here = Service:Get(), ask = { map = msg.map, id = msg.id } })
  if answer ~= "invite" then
    sendTo(peer, Logic.No(answer))
    return
  end
  stopInviting()
  inviting = { peer = peer, names = Logic.InviteNames(msg.invite or peer.invite, peer.name), i = 1 }
  ns.Events:On("CHAT_MSG_SYSTEM", function(text) Util.SafeCallAs("layers:invited", onSystemMessage, text) end, HOST)
  tryInvite()
end

local function onNo(peer, msg)
  if not (pending and pending.phase == "asked" and Logic.Matches(peer.name, peer.guid, pending)) then return end
  say("LAYERS_HOP_REFUSED_" .. msg.reason:upper(), { name = pending.shown })
  endHop()
end

---------------------------------------------------------------------------
-- Hearing
---------------------------------------------------------------------------

function M:Receive(text, via, name, bnet, channel)
  if not self:Sharing() or type(name) ~= "string" or isMe(name) then return end
  if not Logic.Allowed(via, self.db.share) then return end
  local msg = Logic.Decode(text)
  if not msg then return end
  local short = Compat.ShortName(name) or name
  talkers[short] = true
  local known = Service:GetPeer(short)
  local peer = { name = short, bnet = bnet, guid = msg.guid or (known and known.guid),
    invite = msg.invite or (known and known.invite) }
  if msg.kind == "status" then
    Service:SetPeer(short, { map = msg.map, id = msg.id, zone = Compat.GetMapName(msg.map), via = via, bnet = bnet,
      guid = msg.guid, invite = msg.invite })
    if msg.reply then
      C_Timer.After(math_random() * M.REPLY_JITTER, function() Util.SafeCallAs("layers:reply", sendTo, peer, statusText(false)) end)
    end
  elseif msg.kind == "hop" then
    if channel ~= "GUILD" then onHopRequest(peer, msg) end
  elseif msg.kind == "no" then
    onNo(peer, msg)
  end
end

local function onAddonMessage(prefix, text, channel, sender)
  if prefix ~= Logic.PREFIX then return end
  local via
  if channel == "GUILD" then
    via = "guild"
  elseif channel == "WHISPER" then
    via = whisperRelation(sender)
  end
  if via then M:Receive(text, via, sender, nil, channel) end
end

local function onBNetMessage(prefix, text, _, gameAccountID)
  if prefix ~= Logic.PREFIX then return end
  local name = Compat.GetBNetCharacter(gameAccountID)
  if name then M:Receive(text, "bnet", name, gameAccountID, "WHISPER") end
end

---------------------------------------------------------------------------
-- Your layer changed
---------------------------------------------------------------------------

local function onLayer(layer, previous, reason)
  if M:Notifying() and reason == "changed" and layer and previous then
    say("LAYERS_CHANGED", { from = M:LayerText(previous.map, previous.id), to = M:LayerText(layer.map, layer.id),
      zone = Compat.GetMapName(layer.map) or "?" })
  end
  if M:Sharing() and reason ~= "zone" then scheduleUpdate() end
  onHopLayer(layer)
end

---------------------------------------------------------------------------
-- Tooltip: a friend's layer on their player tooltip
---------------------------------------------------------------------------

local hooked = false

function M.TooltipLine(unit)
  if not M:Tooltips() or Compat.UnitIsPlayer(unit) ~= true then return nil end
  local name = Compat.UnitFullName(unit)
  local p = Service:GetPeerByGUID(Compat.UnitGUID(unit)) or (name and Service:GetPeer(name))
  if not (p and p.id and p.id > 0) then return nil end
  local here = Service:Get()
  if here and here.map == p.map and here.id == p.id then
    return L:F("LAYERS_TIP_SAME", { layer = M:LayerText(p.map, p.id) })
  end
  return L:F("LAYERS_TIP_LINE", { layer = M:LayerText(p.map, p.id), zone = p.zone or "?" })
end

local function addTooltip(tooltip, unit)
  local line = M.TooltipLine(unit)
  if not line or type(tooltip.AddLine) ~= "function" then return end
  local r, g, b = ns.UI.Theme.color("accent")
  ns.UI.Tooltip.AddForeignLine(tooltip, L:F("TOOLTIP_PREFIX", { text = line }), r, g, b, true)
end

---------------------------------------------------------------------------
-- Quick menu: Change layer >  xyz - Layer 3
---------------------------------------------------------------------------

function M.BuildMenu(root)
  local Menu = ns.UI.QuickMenu
  local here = Service:Get()
  local title = here and L:F("LAYERS_MENU_CHANGE_AT", { layer = M:LayerText(here.map, here.id) }) or L.LAYERS_MENU_CHANGE
  local sub = Menu.Styled(root:CreateButton(title))
  local function dim(button)
    if button.SetEnabled then button:SetEnabled(false) end
  end
  local hosts = Service:Hosts()
  if #hosts == 0 then dim(Menu.Styled(sub:CreateButton(here and L.LAYERS_MENU_NONE or L.LAYERS_MENU_UNKNOWN))) end
  for _, p in ipairs(hosts) do
    Menu.Styled(sub:CreateButton(L:F("LAYERS_MENU_HOST", { name = M.NameOf(p), layer = M:LayerText(p.map, p.id) }),
      function() M:RequestHop(p) end))
  end
  if not here then return end
  -- friends on your own layer: shown, not clickable (user request 2026-11-15)
  for _, p in ipairs(Service:GetPeers()) do
    if p.map == here.map and p.id == here.id then
      dim(Menu.Styled(sub:CreateButton(L:F("LAYERS_MENU_SAME", { name = M.NameOf(p), layer = M:LayerText(p.map, p.id) }))))
    end
  end
end

---------------------------------------------------------------------------
-- Turning parts on and off
---------------------------------------------------------------------------

local running, comms, heartbeat = false, false, nil

local function stopComms()
  if not comms then return end
  comms = false
  if heartbeat then heartbeat:Cancel() end
  if hello then hello:Cancel() end
  if updateTimer then updateTimer:Cancel() end
  heartbeat, hello, updateTimer = nil, nil, nil
  ns.Events:Off("CHAT_MSG_ADDON", OWNER)
  ns.Events:Off("BN_CHAT_MSG_ADDON", OWNER)
  queue = {}
  Service:ForgetPeers()
end

local function startComms()
  if comms then return end
  comms = true
  Compat.RegisterAddonPrefix(Logic.PREFIX)
  ns.Events:On("CHAT_MSG_ADDON", function(...) Util.SafeCallAs("layers:message", onAddonMessage, ...) end, OWNER)
  ns.Events:On("BN_CHAT_MSG_ADDON", function(...) Util.SafeCallAs("layers:bnet", onBNetMessage, ...) end, OWNER)
  hello = C_Timer.NewTimer(M.HELLO_DELAY, function()
    hello = nil
    Util.SafeCallAs("layers:hello", M.Broadcast, M, true)
  end)
  heartbeat = C_Timer.NewTicker(M.HEARTBEAT, function() Util.SafeCallAs("layers:heartbeat", M.Broadcast, M, false) end)
end

function M:Refresh()
  local detect = self:Sharing() or self:Notifying()
  if detect and not running then
    running = true
    Service:Acquire(OWNER)
    ns.Bus:Listen(Service.MESSAGE, function(...) Util.SafeCallAs("layers:changed", onLayer, ...) end, OWNER)
  elseif not detect and running then
    running = false
    ns.Bus:Unlisten(Service.MESSAGE, OWNER)
    Service:Release(OWNER)
  end
  if self:Sharing() then startComms() else stopComms() end
  if not self:Hopping() then endHop() end
  if not self:Hosting() then stopInviting() end
  if self:Tooltips() and not hooked then
    hooked = Compat.AddUnitTooltipCall(function(tooltip, unit) Util.SafeCallAs("layers:tooltip", addTooltip, tooltip, unit) end)
  end
  ns.Bus:Send(Service.PEERS)
end

function M:IsRunning()
  return running, comms
end

function M:OnEnable()
  ns.Services.Features:RegisterPath({ id = "layers.share", owner = self.name, labelKey = "LAYERS_SHARE_TITLE",
    descKey = "LAYERS_SHARE_DESC", icon = "layers", page = self.name }, M.PATH .. "share.enabled")
  ns.Services.Features:RegisterPath({ id = "layers.notify", owner = self.name, labelKey = "LAYERS_NOTIFY",
    descKey = "LAYERS_NOTIFY_DESC", icon = "bell", page = self.name }, M.PATH .. "notify.enabled")
  ns.Services.Features:RegisterPath({ id = "layers.hop", owner = self.name, labelKey = "LAYERS_HOP_TITLE",
    descKey = "LAYERS_HOP_DESC", icon = "layers", page = self.name }, M.PATH .. "hop.enabled")
  ns.UI.QuickMenu:AddEntry({ id = "layers.change", owner = self.name, order = 10, build = M.BuildMenu,
    isVisible = function() return M:Hopping() end })
  self:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if type(path) == "string" and path:sub(1, #M.PATH) == M.PATH then self:Refresh() end
  end)
  self:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", function() self:Refresh() end)
  self:Refresh()
end

function M:OnDisable()
  ns.UI.QuickMenu:RemoveEntries(self.name)
  self:Refresh()
end

---------------------------------------------------------------------------
-- /craftbuddy debug layers (V145–V150)
---------------------------------------------------------------------------

ns.Slash:RegisterDebug("layers", function()
  local here = Service:Get()
  local yes, no, unknown = L.DEBUG_VALUE_YES, L.DEBUG_VALUE_NO, L.DEBUG_VALUE_UNKNOWN
  Util.Print(L:F("DEBUG_LAYERS_HERE", {
    layer = here and M:LayerText(here.map, here.id) or unknown, id = here and here.id or unknown,
    map = here and here.map or (Compat.GetPlayerZoneMap() or unknown),
    live = Service:IsLive() and yes or no, users = table.concat(Service:GetUsers(), L.LIST_COMMA),
  }))
  local list = {}
  for _, p in ipairs(Service:GetPeers()) do
    list[#list + 1] = L:F("DEBUG_LAYERS_PEER", { name = p.name, layer = M:LayerText(p.map, p.id), id = p.id,
      zone = p.zone or tostring(p.map), via = p.via })
  end
  Util.Print(L:F("DEBUG_LAYERS_PEERS", { list = #list > 0 and table.concat(list, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
  local target = Compat.UnitGUID("target")
  Util.Print(L:F("DEBUG_LAYERS_TARGET", { guid = target or unknown, id = Service.Parse(target) or unknown }))
end)
