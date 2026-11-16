-- Pure rules of the Layers module (docs/27-FEATURE-LAYERS.md): the addon messages CraftBuddy sends friends and guild
-- members, who may hear them, and whether a layer change can be asked for or answered. No WoW API: every input is a
-- parameter (tests/layers_spec.lua).
--
-- Messages (prefix Logic.PREFIX, at most 255 bytes, fields split by "|"):
--   S|1|<map>|<id>|<r|->|<guid>|<invite>   my layer (id 0: not known yet); r: "tell me yours" (sent at login)
--   H|1|<map>|<id>|<guid>|<invite>          "invite me: I want your layer" (sent to one friend)
--   N|1|<reason>            "I cannot invite you": off | combat | instance | group | layer | fail
-- guid: the sender's player GUID (matches their invite and their tooltip); invite: the name the game invites them by
-- ("Name-Realm"). Both came in 0.2.27: the name an addon message arrives from is not always one the game can invite
-- (user report 2026-11-15: "Cannot find player 'Vanlera Unseen-CAMWOWEU5Realm6PvP'"). Older clients leave them out.
local ADDON_NAME, ns = ...

local type, tonumber, strsplit = type, tonumber, strsplit

ns.Modules.Layers = ns.Modules.Layers or {}
local Logic = {}
ns.Modules.Layers.Logic = Logic

Logic.PREFIX = "CraftBuddyL"
Logic.VERSION = "1"
Logic.REASONS = { off = true, combat = true, instance = true, group = true, layer = true, fail = true }

-- A field as sent: "" for none; a "|" could never be read back, so a value with one is left out.
local function field(v)
  if type(v) ~= "string" or v:find("|", 1, true) then return "" end
  return v
end

local function value(v)
  if type(v) ~= "string" or v == "" then return nil end
  return v
end

function Logic.Status(map, id, reply, guid, invite)
  return "S|" .. Logic.VERSION .. "|" .. (tonumber(map) or 0) .. "|" .. (tonumber(id) or 0) .. "|" .. (reply and "r" or "-")
    .. "|" .. field(guid) .. "|" .. field(invite)
end

function Logic.Hop(map, id, guid, invite)
  return "H|" .. Logic.VERSION .. "|" .. (tonumber(map) or 0) .. "|" .. (tonumber(id) or 0) .. "|" .. field(guid) .. "|" .. field(invite)
end

function Logic.No(reason)
  return "N|" .. Logic.VERSION .. "|" .. tostring(reason)
end

-- A message -> { kind = "status" | "hop" | "no", map, id, reply, reason }, nil for anything else (a later version's
-- message included: its first field is the same, its version is not).
function Logic.Decode(text)
  if type(text) ~= "string" then return nil end
  local kind, version, a, b, c, d, e = strsplit("|", text)
  if version ~= Logic.VERSION then return nil end
  if kind == "S" then
    local map, id = tonumber(a), tonumber(b)
    if not (map and id) then return nil end
    return { kind = "status", map = map, id = id, reply = c == "r", guid = value(d), invite = value(e) }
  elseif kind == "H" then
    local map, id = tonumber(a), tonumber(b)
    if not (map and id and id > 0) then return nil end
    return { kind = "hop", map = map, id = id, guid = value(c), invite = value(d) }
  elseif kind == "N" then
    if not Logic.REASONS[a] then return nil end
    return { kind = "no", reason = a }
  end
  return nil
end

-- Whether a message may be heard: via = "guild" (the guild channel or a guild member's whisper), "friend" (a
-- character friend) or "bnet" (a Battle.net friend's game); s = the share settings { guild, friends }.
function Logic.Allowed(via, s)
  if type(s) ~= "table" then return false end
  if via == "guild" then return s.guild ~= false end
  if via == "friend" or via == "bnet" then return s.friends ~= false end
  return false
end

-- Two character names are the same player: equal, or equal once the realm is left off the one that has it ("Xyz"
-- and "Xyz-Realm"). Case is ignored.
function Logic.SameName(a, b)
  if type(a) ~= "string" or type(b) ~= "string" then return false end
  a, b = a:lower(), b:lower()
  if a == b then return true end
  local an, ar = a:match("^([^%-]+)%-(.+)$")
  local bn, br = b:match("^([^%-]+)%-(.+)$")
  if ar and br then return false end
  return (an or a) == (bn or b)
end

-- The names to invite a friend by, in order (deduplicated): the name they sent, the name their message came from,
-- then shorter forms of it: "Vanlera Unseen-Realm" -> "Vanlera-Realm", "Vanlera Unseen", "Vanlera". The game says
-- "Cannot find player" for a wrong one, and the next is tried.
function Logic.InviteNames(invite, sender)
  local out, seen = {}, {}
  local function add(n)
    if type(n) == "string" and n ~= "" and not seen[n] then
      seen[n] = true
      out[#out + 1] = n
    end
  end
  add(invite)
  add(sender)
  if type(sender) == "string" then
    local base, realm = sender:match("^(.-)%-([^%-]+)$")
    local first = (base or sender):match("^(%S+)")
    if realm and first then add(first .. "-" .. realm) end
    add(base)
    add(first)
  end
  return out
end

-- Whether an invite or a message (name, guid) comes from a friend (peer: { name, invite, guid }): the same GUID, else
-- the same name. Two GUIDs that differ do not rule the friend out: the client's inviter GUID (PARTY_INVITE_REQUEST's
-- 7th argument, V91) is not verified, and with it alone the friend's own invite went unaccepted (user report
-- 2026-11-16: the game asked to accept, then "did not invite you"). Only the first word of a name counts when no GUID
-- can tell the two apart.
function Logic.Matches(name, guid, peer)
  if type(peer) ~= "table" then return false end
  if guid and peer.guid and guid == peer.guid then return true end
  if Logic.SameName(name, peer.name) or Logic.SameName(name, peer.invite) then return true end
  if guid and peer.guid then return false end
  local function first(n)
    local f = type(n) == "string" and n:match("^([^%s%-]+)")
    return f and f:lower() or nil
  end
  return first(name) ~= nil and (first(name) == first(peer.name) or first(name) == first(peer.invite))
end

-- The host's answer to a layer change request: "invite", or the reason it cannot (Logic.REASONS).
-- s = { enabled, inCombat, inInstance, inGroup, here = { map, id } | nil, ask = { map, id } }
function Logic.HostAnswer(s)
  if not s.enabled then return "off" end
  if s.inCombat then return "combat" end
  if s.inInstance then return "instance" end
  if s.inGroup then return "group" end
  local here, ask = s.here, s.ask
  if not (here and ask and here.map == ask.map and here.id == ask.id) then return "layer" end
  return "invite"
end

-- Why the player cannot ask for a layer change now, or nil.
-- s = { inCombat, inInstance, inGroup, pending, here, target = { map, id } }
function Logic.CannotAsk(s)
  if s.pending then return "pending" end
  if s.inCombat then return "combat" end
  if s.inInstance then return "instance" end
  if s.inGroup then return "group" end
  if not s.here then return "unknown" end
  local t = s.target
  if not (t and t.map == s.here.map and t.id and t.id > 0) then return "zone" end
  if t.id == s.here.id then return "same" end
  return nil
end

-- A send budget for addon messages: the client lets a prefix send a burst, then about one a second.
-- budget = { tokens, at }; -> true and the budget spent, or false.
Logic.BURST, Logic.REFILL = 8, 1

function Logic.Spend(budget, now)
  local t = budget.tokens or Logic.BURST
  if budget.at then t = t + (now - budget.at) / Logic.REFILL end
  if t > Logic.BURST then t = Logic.BURST end
  budget.at = now
  if t < 1 then
    budget.tokens = t
    return false
  end
  budget.tokens = t - 1
  return true
end
