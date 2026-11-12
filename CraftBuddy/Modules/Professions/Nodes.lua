-- Node memory (docs/26 §4.3 #4, §12.2, C4-2), switch professions.nodes, off by default (user decision): each
-- Mining or Herb Gathering cast that succeeds puts the node where the player stands on the list of that map
-- (CraftBuddyDB.nodes[uiMapID]), or counts it again when one is already there (Logic.RememberNode). The Analysis
-- tab shows how many this zone has and sets a waypoint to the nearest one. Nothing listens while it is off.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local pairs, type = pairs, type

local Professions = ns.Modules.Professions
local Logic = Professions.Logic

local Nodes = {}
Professions.Nodes = Nodes

local OWNER = "Professions.Nodes"
local listening = false
local names -- spell name -> kind

local function on()
  local m = Professions.Module
  local wantsNodes = (m.db.nodes and m.db.nodes.enabled == true) or (m.db.minimapRoute and m.db.minimapRoute.enabled == true)
  return m.enabled and wantsNodes and not ns.Integrations:IsSafeMode() -- the minimap route needs the nodes too
end

local function kindOf(spellID)
  if not names then
    names = {}
    for kind, key in pairs({ mining = "MINING", herbalism = "HERBALISM" }) do
      local prof = ns.Data.ProfessionByKey[key]
      local name = prof and Compat.GetSpellName(prof.spell)
      if name then names[name] = kind end
    end
  end
  local name = spellID and Compat.GetSpellName(spellID)
  return name and names[name]
end

function Nodes:For(uiMapID)
  local all = ns.DB:Get("nodes")
  if type(all) ~= "table" then return {} end
  return all[uiMapID] or {}
end

function Nodes:Record(kind)
  ns.Services.Position:Update() -- a fresh read now; nothing follows the player in between
  local pos = ns.Services.Position:Get()
  if not (pos and pos.uiMapID and pos.x and pos.y) then return nil end
  local all = ns.DB:Get("nodes")
  all[pos.uiMapID] = all[pos.uiMapID] or {}
  return Logic.RememberNode(all[pos.uiMapID], pos.x, pos.y, kind, Compat.Epoch())
end

-- The nearest remembered node of a kind on the player's map: node, uiMapID; nil when none.
function Nodes:Nearest(kind)
  local pos = ns.Services.Position:Get()
  if not (pos and pos.uiMapID) then return nil end
  local node = Logic.NearestNode(self:For(pos.uiMapID), pos.x, pos.y, kind)
  return node, pos.uiMapID
end

function Nodes:Refresh()
  if on() and not listening then
    listening = true
    ns.Events:OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, spellID)
      if Compat.IsSecret(spellID) then return end
      local kind = kindOf(spellID)
      if kind then
        Util.SafeCallAs("professions:nodes", Nodes.Record, Nodes, kind)
        ns.Bus:Send("CRAFTBUDDY_NODES_CHANGED")
      end
    end, OWNER)
  elseif not on() and listening then
    listening = false
    ns.Events:OffAll(OWNER)
  end
end

function Nodes:IsListening() return listening end
