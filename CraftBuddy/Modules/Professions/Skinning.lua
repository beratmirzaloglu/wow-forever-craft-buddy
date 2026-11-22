-- Skinnable corpse mark (docs/24-FEATURE-PROFESSIONS.md §Deri yüzülebilir ceset, ADR-065, V130–V132): a
-- corpse the player can skin glows, with a hide over it (UI.NameplateBeacons); one their skill is too low
-- for gets a grey, still hide (setting). Only for a character who knows Skinning, out of combat, while
-- the switch is on (default off, ADR-044).
--
-- Where: a corpse has no nameplate of its own, so the mark hangs on the ones the game gives interact targets:
-- out of combat, while a corpse to skin is in front, CVarGuard holds SoftTargetNameplateInteract = 1
-- (GATE_OWNER), so that corpse gets one, and every corpse that keeps one gets the mark (V130, P31-7). Only then:
-- held all the time, every lootable corpse in front got a nameplate, its empty health bar with it (user report
-- 2026-11-14). It is let go when no corpse to skin is in front, and when combat starts (the client locks the option in combat; left on, every corpse would keep a
-- nameplate through the fight) and held again after. The soft targeting itself (SoftTargetInteract, the
-- game's "Enable Interact Key") is held at 3 while the mark runs (REACH_OWNER), unless the player's own
-- value already does it.
--
-- What: the unit is dead, not a player, and its tooltip says Skinnable (UNIT_SKINNABLE_LEATHER) or, without
-- such a line, the game's cursor over it is the skinning one (V131, V132). The skill it needs comes from
-- its level, the classic rule (Logic.SkinningRequired); a boss's level is unknown, so the greyed cursor
-- tells. A corpse turns skinnable once its loot is gone: the loot window closing, and a slow look
-- (Skinning.TICK, only while a corpse is in reach or has a nameplate) catch it.
--
-- The skinning key (skinning.key, none by default; user request 2026-11-22): while a corpse the skill allows is in
-- front ("ready", not a grey one), the player's chosen key is the game's interact key (an override binding to
-- INTERACTTARGET, like the gather key: CraftBuddy never writes the player's key bindings); otherwise the key does what
-- the player bound to it. It may be the gather key too: both bind the same action, each on its own owner. Let go before
-- a fight's lockdown (PLAYER_REGEN_DISABLED) and while the mark is off.
--
-- The player wins: an option the player (or another addon) changes while CraftBuddy holds it is let go and not
-- written again until the switch is turned off and on (CVarGuard). While the switch is off nothing listens.
local ADDON_NAME, ns = ...

local Compat, Util, Events, Bus = ns.Compat, ns.Util, ns.Events, ns.Bus
local L = ns.L
local pairs, ipairs, type, tostring, table_concat, table_sort = pairs, ipairs, type, tostring, table.concat, table.sort

local Professions = ns.Modules.Professions
local Logic = Professions.Logic

local Skinning = {}
Professions.Skinning = Skinning

local OWNER = "Professions.Skinning"
local LISTEN_OWNER = "Professions.Skinning.listen"
Skinning.REACH_OWNER = "Professions.skinning"
Skinning.GATE_OWNER = "Professions.skinning.plate"
Skinning.SOFT = "softinteract"
Skinning.TICK = 0.4 -- seconds between two looks while a corpse is in reach or has a nameplate
Skinning.LOOT_DELAY = 0.2 -- seconds from the loot window closing to the look (the corpse's flags follow it)
Skinning.SKILL_LINE = 393 -- Skinning (Data.Professions)

-- How each verdict looks (Theme tokens, UI.NameplateBeacons).
-- The game's own hide where the game's soft target icon sits, a little bigger, the corpse's nameplate see-through (user
-- requests 2026-11-22: "keep the coloured hide on top, lose the nameplate and the mark under it"; "make that icon a
-- bit bigger and let it glow; from afar it is grey, keep that"). It copies the cursor the game shows over the corpse
-- now (cursor; the file when the game gives none): coloured in reach, glowing (ready); grey from afar, as the game
-- draws it (far); grey when the skill is too low (low).
Skinning.LOOK = {
  ready = { cursor = true, file = 131035, hidePlate = true, icon = "pelt", token = "skin.ready", glow = "skin.glow" },
  far = { cursor = true, file = 131062, hidePlate = true, icon = "pelt", token = "skin.low", glow = "skin.low",
    calm = true, glowless = true },
  low = { cursor = true, file = 131062, hidePlate = true, icon = "pelt", token = "skin.low", glow = "skin.low",
    calm = true, glowless = true },
}

-- The look for a unit's verdict: a corpse the skill allows that the game still greys (out of reach) looks far.
function Skinning.LookFor(unit, verdict)
  if verdict == "ready" and Logic.CursorKind(Compat.UnitCursorTexture(unit)) == "unable" then return Skinning.LOOK.far end
  return Skinning.LOOK[verdict]
end

-- Addons that change the same soft targeting options (Skinning:OtherAddons; only their being loaded is read).
Skinning.OTHER_ADDONS = {
  { name = "Forever Loot Sparkles", folder = "ForeverLootSparkles" },
  { name = "Lueur", folder = "Lueur" },
}

local listening = false -- the switch is on: the player's professions are followed
local running = false -- and Skinning is known: the corpses are looked at
local fighting = false
local skill -- the player's Skinning, nil when not learned
local plates = {} -- nameplate units shown now -> true
local plateHold -- nil, "held" (the nameplate option is CraftBuddy's now), "combat" (let go for a fight) or "lost" (the
                -- player changed it: not written again until the switch is turned off and on)
local reach -- nil, "held" (CraftBuddy switched the interact key's soft targeting on) or "pending" (refused: after combat)
local ticker
local lootTimer
local keyOwner -- the frame the skinning key's override binding belongs to
local keyBound -- the key that skins now, or nil

local function M() return Professions.Module end
local function db() return Professions.Module.db.skinning end

local function wanted()
  return M():IsEnabled() and db().enabled == true and not ns.Integrations:IsSafeMode()
end

local function showLow() return db().low ~= false end

local function readSkill()
  local rank = ns.Services.Player:GetSkillRank(Skinning.SKILL_LINE)
  return type(rank) == "number" and rank > 0 and rank or nil
end

---------------------------------------------------------------------------
-- Reading a corpse
---------------------------------------------------------------------------

-- What the client says about a unit, as Logic.SkinVerdict reads it; nil when it is not a dead unit. The
-- cursor is only read when the tooltip or the level leaves the answer open.
function Skinning:Read(unit)
  if Compat.UnitIsDead(unit) ~= true then return nil end
  local corpse = { dead = true, player = Compat.UnitIsPlayer(unit), level = Compat.UnitLevel(unit),
    line = Compat.UnitSkinnable(unit) }
  if corpse.line == nil or (corpse.line == "leather" and not Logic.SkinningRequired(corpse.level, skill)) then
    corpse.cursor = Logic.CursorKind(Compat.UnitCursorTexture(unit))
  end
  return corpse
end

-- "ready", "low" or nil for a unit now.
function Skinning:VerdictOf(unit)
  if not skill then return nil end
  return Logic.SkinVerdict(self:Read(unit), skill)
end

local function shown(verdict)
  return verdict == "ready" or (verdict == "low" and showLow())
end

---------------------------------------------------------------------------
-- Game options: the interact key's reach and the corpse's nameplate
---------------------------------------------------------------------------

local function holdReach()
  local value = Logic.InteractReach(Compat.GetCVar("SoftTargetInteract"))
  if not value then
    reach = nil
    return
  end
  if Compat.InCombat() then
    reach = "pending"
    return
  end
  reach = ns.Services.CVarGuard:Apply(Skinning.REACH_OWNER, { SoftTargetInteract = value }) > 0 and "held" or "pending"
end

local function releaseReach()
  ns.Services.CVarGuard:Release(Skinning.REACH_OWNER)
  reach = nil
end

-- Holds the nameplate option (out of combat), unless the player took it back.
local function holdPlates()
  if plateHold == "lost" or plateHold == "held" then return end
  if Compat.InCombat() then
    plateHold = "combat"
    return
  end
  local held = ns.Services.CVarGuard:Apply(Skinning.GATE_OWNER, { SoftTargetNameplateInteract = "1" }) > 0
  plateHold = held and "held" or "combat"
end

-- Lets the nameplate option go; why: "combat" (held again after the fight) or nil (the mark stops).
local function releasePlates(why)
  if plateHold == "held" then ns.Services.CVarGuard:Release(Skinning.GATE_OWNER) end
  if why == "idle" then -- no corpse to skin in front: held again for the next one
    if plateHold == "held" then plateHold = nil end
    return
  end
  if why == "combat" then
    if plateHold ~= "lost" then plateHold = "combat" end
  else
    plateHold = nil
  end
end

-- A held option the player changed is theirs now (CVarGuard let it go).
local function checkPlates()
  if plateHold == "held" and not ns.Services.CVarGuard:IsHeld(Skinning.GATE_OWNER) then plateHold = "lost" end
end

---------------------------------------------------------------------------
-- The skinning key
---------------------------------------------------------------------------

-- The key that skins the corpse in front (pure but for the settings): its verdict, or nil for nothing.
function Skinning.KeyFor(verdict)
  if verdict ~= "ready" then return nil end
  local key = db().key
  return type(key) == "string" and key ~= "" and key or nil
end

local function bindKey(verdict)
  if Compat.InCombat() then return end
  local target = Skinning.KeyFor(verdict)
  if target == keyBound then return end
  if not keyOwner then keyOwner = CreateFrame("Frame") end
  Compat.ClearOverrideBindings(keyOwner)
  keyBound = nil
  if target and Compat.SetOverrideAction(keyOwner, target, "INTERACTTARGET") then keyBound = target end
end

function Skinning:GetKeyBinding() return keyBound end

-- Sets the skinning key (nil: none); says what it does.
function Skinning:SetKey(key)
  local before = key and Compat.GetBindingAction(key)
  ns.DB:Set(Professions.Module.PATH .. "skinning.key", key or false)
  if key then
    Util.Print(L:F(before and "SKINNING_KEY_SET_KEPT" or "SKINNING_KEY_SET", { key = Compat.GetBindingText(key),
      action = before and (_G["BINDING_NAME_" .. before] or before) or nil }))
  else
    Util.Print(L.SKINNING_KEY_CLEARED)
  end
  bindKey(nil)
  if running then self:Evaluate() end
  return true
end

---------------------------------------------------------------------------
-- Looking
---------------------------------------------------------------------------

local tick

local function setTicking(on)
  if on and not ticker then
    ticker = C_Timer.NewTicker(Skinning.TICK, function() Util.SafeCallAs("professions:skinning", tick) end)
  elseif not on and ticker then
    ticker:Cancel()
    ticker = nil
  end
end

local function markPlate(unit)
  local verdict = Skinning:VerdictOf(unit)
  if shown(verdict) then
    ns.UI.NameplateBeacons:Set(unit, Skinning.LookFor(unit, verdict))
    return true
  end
  ns.UI.NameplateBeacons:Clear(unit)
  return Compat.UnitIsDead(unit) == true -- a corpse not ready yet is watched
end

-- Whether one of the nameplates heard of (NAME_PLATE_UNIT_ADDED) is this frame.
local function known(plate)
  for unit in pairs(plates) do
    if Compat.GetNamePlate(unit) == plate then return true end
  end
  return false
end

-- One look: every nameplate shown, and the corpse in reach.
function Skinning:Evaluate()
  if not running or fighting then return end
  checkPlates()
  local watch, softVerdict = false, nil
  if Compat.GetSoftInteractGUID() and Compat.UnitIsDead(Skinning.SOFT) == true then
    watch = true
    softVerdict = self:VerdictOf(Skinning.SOFT)
  end
  -- the nameplate option only while a corpse to skin is in front (not a lootable one, not a living mob)
  if shown(softVerdict) then holdPlates() else releasePlates("idle") end
  for unit in pairs(plates) do
    if markPlate(unit) then watch = true end
  end
  -- The corpse in reach's nameplate, should no NAME_PLATE_UNIT_ADDED have named it (V130).
  local softPlate = shown(softVerdict) and Compat.GetNamePlate(Skinning.SOFT)
  if softPlate and not known(softPlate) then
    ns.UI.NameplateBeacons:Set(Skinning.SOFT, Skinning.LookFor(Skinning.SOFT, softVerdict))
  else
    ns.UI.NameplateBeacons:Clear(Skinning.SOFT)
  end
  bindKey(softVerdict)
  setTicking(watch)
end

tick = function() Skinning:Evaluate() end

local function evaluate() Util.SafeCallAs("professions:skinning", Skinning.Evaluate, Skinning) end

local function onAdded(unit)
  if type(unit) ~= "string" then return end
  plates[unit] = true
  evaluate()
end

local function onRemoved(unit)
  if type(unit) ~= "string" then return end
  plates[unit] = nil
  ns.UI.NameplateBeacons:Clear(unit)
end

local function onLootClosed()
  if lootTimer then lootTimer:Cancel() end
  lootTimer = C_Timer.NewTimer(Skinning.LOOT_DELAY, function()
    lootTimer = nil
    evaluate()
  end)
end

-- Combat starts (before the lockdown): the nameplate option goes back now, the marks go away.
local function onCombat()
  fighting = true
  bindKey(nil)
  checkPlates()
  releasePlates("combat")
  setTicking(false)
  ns.UI.NameplateBeacons:ClearAll()
end

local function onPeace()
  fighting = false
  if reach == "pending" then holdReach() end
  if plateHold == "combat" then plateHold = nil end -- Evaluate holds it again for a corpse to skin
  evaluate()
end

local function startRunning()
  if running then return end
  running = true
  fighting = Compat.InCombat()
  plates = {}
  for _, unit in ipairs(Compat.GetNamePlateUnits()) do plates[unit] = true end
  Events:On("PLAYER_SOFT_INTERACT_CHANGED", evaluate, OWNER)
  Events:On("NAME_PLATE_UNIT_ADDED", onAdded, OWNER)
  Events:On("NAME_PLATE_UNIT_REMOVED", onRemoved, OWNER)
  Events:On("LOOT_CLOSED", onLootClosed, OWNER)
  Events:On("PLAYER_REGEN_DISABLED", onCombat, OWNER)
  Events:On("PLAYER_REGEN_ENABLED", onPeace, OWNER)
  holdReach()
end

local function stopRunning()
  if not running then return end
  running = false
  Events:OffAll(OWNER)
  bindKey(nil)
  setTicking(false)
  if lootTimer then
    lootTimer:Cancel()
    lootTimer = nil
  end
  releasePlates()
  releaseReach()
  plates = {}
  ns.UI.NameplateBeacons:ClearAll()
end

-- Starts, refreshes or stops the mark to match the settings and the player's professions.
function Skinning:Refresh()
  if not wanted() then return self:Stop() end
  if not listening then
    listening = true
    Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", function(field)
      if field == "professions" then Skinning:Refresh() end
    end, LISTEN_OWNER)
  end
  skill = readSkill()
  if not skill then return stopRunning() end
  startRunning()
  evaluate() -- repaints what changed (the "too low" setting, reduced motion) without a flicker
end

function Skinning:Stop()
  stopRunning()
  if listening then
    listening = false
    Bus:UnlistenAll(LISTEN_OWNER)
  end
  skill = nil
end

---------------------------------------------------------------------------
-- The page and /craftbuddy debug skinning
---------------------------------------------------------------------------

function Skinning:IsRunning()
  return running
end

-- Whether the character knows Skinning (read now: the page asks while the mark may be off).
function Skinning:Knows()
  return readSkill() ~= nil
end

-- Whether the interact key's soft targeting is off while the mark is on: then the game finds no corpse.
function Skinning:ReachOff()
  if not running or reach == "pending" or ns.Services.CVarGuard:IsHeld(Skinning.REACH_OWNER) then return false end
  return Logic.InteractReach(Compat.GetCVar("SoftTargetInteract")) ~= nil
end

-- Whether the player turned the nameplate option off while the mark held it: then no corpse gets one.
function Skinning:PlatesOff()
  return running and plateHold == "lost"
end

-- Names of the loaded addons that change the same soft targeting options, each once.
function Skinning:OtherAddons()
  local names, seen = {}, {}
  for _, addon in ipairs(Skinning.OTHER_ADDONS) do
    if not seen[addon.name] and Compat.IsAddOnLoaded(addon.folder) then
      names[#names + 1] = addon.name
      seen[addon.name] = true
    end
  end
  return names
end

local function yes(v) return v and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO end

ns.Slash:RegisterDebug("skinning", function()
  Util.Print(L:F("DEBUG_SKINNING_STATE", {
    on = yes(running), skill = skill or readSkill() or L.DEBUG_VALUE_NONE, fighting = yes(fighting),
    reach = reach or L.DEBUG_VALUE_NONE, interact = tostring(Compat.GetCVar("SoftTargetInteract")),
    plate = tostring(Compat.GetCVar("SoftTargetNameplateInteract")), marks = ns.UI.NameplateBeacons:Count(),
  }))
  local guid = Compat.GetSoftInteractGUID()
  if not guid then
    Util.Print(L:F("DEBUG_FISHING_SOFT", { guid = L.DEBUG_VALUE_NONE }))
    return
  end
  local corpse = Skinning:Read(Skinning.SOFT)
  local current = skill or readSkill()
  local verdict = current and Logic.SkinVerdict(corpse, current)
  local cursor = Compat.UnitCursorTexture(Skinning.SOFT)
  Util.Print(L:F("DEBUG_SKINNING_TARGET", {
    guid = guid, dead = yes(corpse ~= nil), line = corpse and corpse.line or L.DEBUG_VALUE_NONE,
    cursor = cursor and tostring(cursor) or L.DEBUG_VALUE_NONE, level = corpse and corpse.level or "?",
    need = corpse and Logic.SkinningRequired(corpse.level, current) or "?",
    verdict = verdict or L.DEBUG_VALUE_NONE, plate = yes(Compat.GetNamePlate(Skinning.SOFT) ~= nil),
  }))
  -- whose hide shows: CraftBuddy's, or a nameplate addon's (then only the glow is CraftBuddy's)
  local plate = Compat.GetNamePlate(Skinning.SOFT)
  local mark = ns.UI.NameplateBeacons:Get(Skinning.SOFT)
  if not (mark and mark.plate == plate) then
    mark = nil
    for unit in pairs(plates) do
      local b = ns.UI.NameplateBeacons:Get(unit)
      if b and b.plate == plate then mark = b end
    end
  end
  Util.Print(L:F("DEBUG_SKINNING_ICON", {
    ours = yes(mark ~= nil and mark.glyph:IsShown()), theirs = yes(plate ~= nil and Compat.FindPlateCursorIcon(plate,
      Skinning.SOFT, mark) ~= nil), glow = yes(mark ~= nil and mark.glow:IsShown()),
  }))
end)

-- Tests: what is held and watched.
function Skinning:State()
  local list = {}
  for unit in pairs(plates) do list[#list + 1] = unit end
  table_sort(list)
  return { running = running, fighting = fighting, plates = plateHold, reach = reach, ticking = ticker ~= nil,
    units = table_concat(list, ",") }
end
