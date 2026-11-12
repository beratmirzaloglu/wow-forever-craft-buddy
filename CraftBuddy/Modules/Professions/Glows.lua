-- Glows (docs/26 §10.7, C4-3), switch professions.glows, off by default: the ore vein, herb, quest object or chest
-- in front of the player glows (UI.NameplateBeacons), the way the skinnable corpse mark does for corpses. Each kind
-- has its own switch (chests off by default); a node the skill is too low for gets the calm, grey look.
--
-- How: the game gives the interact target in front of the player ("softinteract") a nameplate while
-- SoftTargetNameplateInteract is 1 and the interact key's soft targeting is on; CVarGuard holds both while the glows
-- run, outside combat (the same options the skinning mark holds, under its own owner: the guard gives them back once
-- both let go). What the object is comes from the game's own cursor over it (mine, herbs, quest, loot; "unable"
-- when the skill is too low). Only one object at a time: the one in front (the game's soft target), as Lueur.
-- Good neighbour: with Lueur or Sparkles loaded, the glows do not start (the card says so).
local ADDON_NAME, ns = ...

local Compat, Util, Events = ns.Compat, ns.Util, ns.Events
local ipairs, type = ipairs, type

local Professions = ns.Modules.Professions
local Logic = Professions.Logic

local Glows = {}
Professions.Glows = Glows

Glows.SOFT = "softinteract"
Glows.REACH_OWNER = "Professions.glows"
Glows.GATE_OWNER = "Professions.glows.plate"
local OWNER = "Professions.Glows"

Glows.LOOK = {
  ore = { icon = "spark", token = "glow.ore", glow = "glow.ore" },
  herb = { icon = "spark", token = "glow.herb", glow = "glow.herb" },
  quest = { icon = "quest", token = "glow.quest", glow = "glow.quest" },
  chest = { icon = "bag", token = "glow.chest", glow = "glow.chest" },
  low = { icon = "spark", token = "skin.low", glow = "skin.low", calm = true },
}
Glows.OTHER_ADDONS = { { name = "Lueur", folder = "Lueur" }, { name = "Sparkles", folder = "Sparkles" },
  { name = "Forever Loot Sparkles", folder = "ForeverLootSparkles" } }

local running, fighting = false, false

-- What a cursor over an object says (pure): kind ("ore", "herb", "quest", "chest") and whether the skill is too low.
function Glows.KindOf(file)
  if type(file) ~= "string" then return nil end
  local name = file:lower()
  local low = name:find("unable", 1, true) ~= nil
  if name:find("mine", 1, true) then return "ore", low end
  if name:find("herb", 1, true) then return "herb", low end
  if name:find("quest", 1, true) then return "quest", low end
  if name:find("pickup", 1, true) or name:find("openhand", 1, true) or name:find("loot", 1, true) then return "chest", low end
  return nil
end

local function db() return Professions.Module.db.glows end

local function wanted()
  local m = Professions.Module
  return m.enabled and db().enabled == true and not ns.Integrations:IsSafeMode() and #Glows:OtherAddons() == 0
end

function Glows:OtherAddons()
  local names = {}
  for _, a in ipairs(Glows.OTHER_ADDONS) do
    if Compat.IsAddOnLoaded(a.folder) then names[#names + 1] = a.name end
  end
  return names
end

local function hold()
  if Compat.InCombat() then return end
  local reach = Logic.InteractReach(Compat.GetCVar("SoftTargetInteract"))
  if reach then ns.Services.CVarGuard:Apply(Glows.REACH_OWNER, { SoftTargetInteract = reach }) end
  ns.Services.CVarGuard:Apply(Glows.GATE_OWNER, { SoftTargetNameplateInteract = "1" })
end

local function release()
  ns.Services.CVarGuard:Release(Glows.REACH_OWNER)
  ns.Services.CVarGuard:Release(Glows.GATE_OWNER)
end

-- The look for the object in front now, or nil.
function Glows:Look()
  local guid = Compat.GetSoftInteractGUID()
  if not guid or not guid:find("^GameObject") then return nil end
  local kind, low = Glows.KindOf(Compat.UnitCursorTexture(Glows.SOFT))
  if not kind or db()[kind] == false then return nil end
  return low and Glows.LOOK.low or Glows.LOOK[kind], kind
end

function Glows:Evaluate()
  if not running or fighting then return end
  local look = self:Look()
  if look then
    ns.UI.NameplateBeacons:Set(Glows.SOFT, look)
  else
    ns.UI.NameplateBeacons:Clear(Glows.SOFT)
  end
end

local function evaluate() Util.SafeCallAs("professions:glows", Glows.Evaluate, Glows) end

function Glows:Refresh()
  if wanted() and not running then
    running = true
    fighting = Compat.InCombat()
    Events:On("PLAYER_SOFT_INTERACT_CHANGED", evaluate, OWNER)
    Events:On("NAME_PLATE_UNIT_ADDED", evaluate, OWNER)
    Events:On("PLAYER_REGEN_DISABLED", function()
      fighting = true
      release()
      ns.UI.NameplateBeacons:Clear(Glows.SOFT)
    end, OWNER)
    Events:On("PLAYER_REGEN_ENABLED", function()
      fighting = false
      hold()
      evaluate()
    end, OWNER)
    hold()
    evaluate()
  elseif not wanted() and running then
    running = false
    Events:OffAll(OWNER)
    release()
    ns.UI.NameplateBeacons:Clear(Glows.SOFT)
  elseif running then
    evaluate()
  end
end

function Glows:IsRunning() return running end
