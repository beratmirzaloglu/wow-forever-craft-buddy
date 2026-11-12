-- Social answers (docs/13-FEATURE-CONVENIENCES.md §Sosyal, P22-4): CraftBuddy answers a request the player
-- switched on, as its popup's own button would (Compat, V91), and says so in chat when the summary is on:
--   duel       DUEL_REQUESTED       declined
--   invite     PARTY_INVITE_REQUEST accepted from friends, guild or both (Logic.InviteAllowed)
--   resurrect  RESURRECT_REQUEST    accepted unless the caster is in combat
--   bop        LOOT_BIND_CONFIRM    confirmed while not in a group
-- Each starts off (ADR-044). Only the switched-on ones listen; none in safe mode.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, type = ipairs, type

local Conveniences = ns.Modules.Conveniences
local Logic = Conveniences.Logic

local Social = {}
Conveniences.Social = Social

local OWNER = "Conveniences.Social"
local running = false

local function M() return Conveniences.Module end

-- A name for chat: secret or missing ones stay out.
local function nameOf(name)
  if type(name) ~= "string" or name == "" or Compat.IsSecret(name) then return "?" end
  return name
end

local function say(key, name)
  if M():Settings().summary ~= false then Util.Print(L:F(key, { name = nameOf(name) })) end
end

local function onDuel(name)
  if Compat.DeclineDuel() then say("SOCIAL_DUEL_DECLINED", name) end
end

-- PARTY_INVITE_REQUEST: name, isTank, isHealer, isDamage, isNativeRealm, allowMultipleRoles, inviterGUID.
local function onInvite(name, _, _, _, _, _, guid)
  if not Logic.InviteAllowed(Compat.Relation(guid), M():Settings().invite.from) then return end
  if Compat.AcceptGroupInvite() then say("SOCIAL_INVITE_ACCEPTED", name) end
end

local function onResurrect(name)
  if Compat.UnitInCombat(name) == true then return end
  if Compat.AcceptResurrection() then say("SOCIAL_RESURRECT_ACCEPTED", name) end
end

local function onBindLoot(slot)
  if type(slot) ~= "number" or Compat.IsInGroup() then return end
  Compat.ConfirmBindLoot(slot)
end

local HANDLERS = {
  { key = "duel", event = "DUEL_REQUESTED", fn = onDuel },
  { key = "invite", event = "PARTY_INVITE_REQUEST", fn = onInvite },
  { key = "resurrect", event = "RESURRECT_REQUEST", fn = onResurrect },
  { key = "bop", event = "LOOT_BIND_CONFIRM", fn = onBindLoot },
}
Social.HANDLERS = HANDLERS

-- Listens for the switched-on answers only, or for nothing.
function Social:Refresh()
  self:Stop()
  local m = M()
  if not (m and m:IsEnabled()) or ns.Integrations:IsSafeMode() then return end
  local s = m:Settings()
  for _, h in ipairs(HANDLERS) do
    if type(s[h.key]) == "table" and s[h.key].enabled == true then
      ns.Events:On(h.event, function(...) Util.SafeCallAs("conveniences:" .. h.key, h.fn, ...) end, OWNER)
      running = true
    end
  end
end

function Social:Stop()
  if not running then return end
  running = false
  ns.Events:OffAll(OWNER)
end

function Social:IsRunning()
  return running
end
