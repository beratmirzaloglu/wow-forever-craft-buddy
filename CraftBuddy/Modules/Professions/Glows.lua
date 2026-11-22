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
-- The cursor comes as a file ID on Forever (user report 2026-11-13: no glow, only the game's own brightening of the
-- object in front), so Glows.CURSOR_FILES knows the cursors by ID (interface/cursor/*.blp, wago.tools' file list);
-- a path or an atlas name is read by its words. A node's beacon is Glows.SCALE times a corpse's: a vein or a bush
-- is bigger than a corpse, and the game already brightens it.
local ADDON_NAME, ns = ...

local Compat, Util, Events = ns.Compat, ns.Util, ns.Events
local ipairs, pairs, type = ipairs, pairs, type

local Professions = ns.Modules.Professions
local Logic = Professions.Logic

local Glows = {}
Professions.Glows = Glows

Glows.SOFT = "softinteract"
Glows.REACH_OWNER = "Professions.glows"
Glows.GATE_OWNER = "Professions.glows.plate"
local OWNER = "Professions.Glows"

Glows.SCALE = 1.8
-- An object gets a nameplate only this close (Lueur holds the same option; user report 2026-11-13: the ore in front
-- had none, "nameplate no", so no glow). Held with the soft target's nameplate option, given back when the glows stop;
-- a client without the option skips it (CVarGuard).
Glows.OBJECT_PLATE_DISTANCE = "40"
-- The options held while the glows run (out of combat): the nameplate options above, and (Glows.ICON_CVARS) the game's own interact icon
-- over the object in front (the pick, the herb flower): on Forever the object got no nameplate whatever was held
-- (user report 2026-11-14: "nameplates shown 0"; nameplateShowFriends does not exist there), so the game's icon is what
-- marks it while the beacon has nothing to hang on. /craftbuddy debug nameplates lists the client's own options.
-- The interact target is looked for this far (yards, Glows.REACH) and beyond the interact distance (RangeIsHard 0), so
-- the icon shows from afar (user report 2026-11-14: only up close; Lueur raises it to 60, one-key fishing to 50 while
-- the line is out). The interact key itself still acts only within reach.
Glows.REACH = "60"
-- The nameplate options are not held any more (user report 2026-11-14: a lootable corpse in front showed its health
-- bar, from SoftTargetNameplateInteract; and Forever gives objects no nameplate whatever is held). A beacon still
-- hangs on a nameplate the object has, should a client give one.
Glows.PLATE_CVARS = { SoftTargetInteractRange = Glows.REACH, SoftTargetInteractRangeIsHard = "0" }
-- The game's icon is the game's: it shows over any object in front, whatever kind (user report 2026-11-14: herbs
-- switched off, the flower still showed). So the icon options are held under their own owner only while the object in
-- front is a kind that is switched on, and given back (the player's own value, usually off) for any other: a kind
-- switched off, a mailbox, a door, a creature.
Glows.ICON_OWNER = "Professions.glows.icon"
Glows.ICON_CVARS = { SoftTargetIconGameObject = "1", SoftTargetIconInteract = "1" }
-- While the beacon hangs on the object's nameplate (user request 2026-11-21: "the glow and the ! only, no cog over
-- it"): the object keeps its nameplate (SoftTargetIconGameObject, the client's own gate: Blizzard_NamePlates never
-- reads it) and the game's icon on it goes (SoftTargetIconInteract: Forever's NamePlateDriverMixin
-- UpdateSoftTargetIconInternal shows the cog only with it on). Making the icon see-through did not do (the cog stayed).
Glows.ICON_BEACON_CVARS = { SoftTargetIconGameObject = "1", SoftTargetIconInteract = "0" }
-- Nameplate addons that draw the soft target icon themselves and read SoftTargetIconInteract only when a nameplate comes
-- and when the object in front changes (Platynator's NameplateMixin:UpdateSoftInteract): the icon option is held off
-- from the start with one loaded, or it draws the pick from afar and keeps it until the object in front changes (user
-- report 2026-11-22). Only their being loaded is read.
Glows.ICON_ADDONS = { "Platynator" }

-- Whether a loaded nameplate addon draws the soft target icon itself (Glows.ICON_ADDONS).
function Glows.AddonDrawsIcon()
  for _, folder in ipairs(Glows.ICON_ADDONS) do
    if Compat.IsAddOnLoaded(folder) then return true end
  end
  return false
end
Glows.LOOK = {
  ore = { icon = "spark", token = "glow.ore", glow = "glow.ore", scale = Glows.SCALE, strong = true },
  herb = { icon = "spark", token = "glow.herb", glow = "glow.herb", scale = Glows.SCALE, strong = true },
  quest = { icon = "quest", token = "glow.quest", glow = "glow.quest", scale = Glows.SCALE, strong = true },
  chest = { icon = "bag", token = "glow.chest", glow = "glow.chest", scale = Glows.SCALE, strong = true },
  low = { icon = "spark", token = "skin.low", glow = "skin.low", calm = true, scale = Glows.SCALE },
}
-- A vein or herb the skill allows, still out of reach (the game's "unable" cursor from afar): the same colour, smaller,
-- dim and still (calm); once in reach it grows, breathes and shines with the second halo (Glows.LOOK, strong), so the
-- player sees when a click gathers it (user request 2026-11-21; 1.2.2-alpha.1's smaller-only look was too like it:
-- "it still glows from afar").
Glows.FAR_SCALE = Glows.SCALE * 0.8
Glows.FAR = {
  ore = { icon = "spark", token = "glow.ore", glow = "glow.ore", scale = Glows.FAR_SCALE, calm = true },
  herb = { icon = "spark", token = "glow.herb", glow = "glow.herb", scale = Glows.FAR_SCALE, calm = true },
}

-- The game's cursors over an object, by file ID: kind, and whether the skill is too low (the "unable" one).
Glows.CURSOR_FILES = {
  [131025] = { "ore" }, [131052] = { "ore", true }, [7958147] = { "ore" }, -- mine, unablemine, uicursormine2x
  [131018] = { "herb" }, [131045] = { "herb", true }, [7958141] = { "herb" }, -- gatherherbs, unable..., uicursorgather2x
  [131030] = { "quest" }, [131057] = { "quest", true }, [1006596] = { "quest" }, [1006597] = { "quest", true },
  [6009167] = { "quest" }, [5196721] = { "quest" }, -- quest, questinteract and their 2x cursors
  [131027] = { "chest" }, [131054] = { "chest", true }, [131023] = { "chest" }, [131050] = { "chest", true }, -- pickup, lootall
  [462987] = { "chest" }, [464971] = { "chest", true }, [463850] = { "chest" }, [464972] = { "chest", true }, -- openhand(glow)
  [131026] = { "chest" }, [131053] = { "chest", true }, -- picklock: a locked chest
  [5159888] = { "chest" }, [5196718] = { "chest" }, [5224859] = { "chest" }, [5008300] = { "chest" }, [6075457] = { "chest" },
}
Glows.OTHER_ADDONS = { { name = "Lueur", folder = "Lueur" }, { name = "Sparkles", folder = "Sparkles" },
  { name = "Forever Loot Sparkles", folder = "ForeverLootSparkles" } }

local running, fighting = false, false

-- A quest object by its name (pure): the object's name is in an unfinished objective of a quest in the log, or the
-- objective's thing is in the object's name ("Gnoll Paw: 3/8", "3/8 Gnoll Paw"). The game's cursor alone did not tell
-- (user report 2026-11-14: no icon on quest objects while veins had one; most show the hand that picks up, read as a
-- chest, and chests are off by default).
Glows.QUEST_MIN = 4 -- letters an objective's thing needs before it is matched inside a name
function Glows.IsQuestObject(name, texts)
  if type(name) ~= "string" or name == "" then return false end
  local lname = name:lower()
  for _, text in ipairs(texts or {}) do
    local ltext = text:lower()
    if ltext:find(lname, 1, true) then return true end
    local thing = ltext:gsub("%d+%s*/%s*%d+", ""):gsub("[:%(%)]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #thing >= Glows.QUEST_MIN and lname:find(thing, 1, true) then return true end
  end
  return false
end

local objectives -- the quest log's unfinished objective texts, nil until asked (QUEST_LOG_UPDATE forgets them)
local function questTexts()
  if not objectives then objectives = Compat.GetQuestObjectiveTexts() end
  return objectives
end

-- What a cursor over an object says (pure): kind ("ore", "herb", "quest", "chest") and whether the skill is too low.
function Glows.KindOf(file)
  if type(file) == "number" then
    local known = Glows.CURSOR_FILES[file]
    if known then return known[1], known[2] == true end
    return nil
  end
  if type(file) ~= "string" then return nil end
  local name = file:lower()
  local low = name:find("unable", 1, true) ~= nil
  if name:find("mine", 1, true) then return "ore", low end
  if name:find("herb", 1, true) or name:find("gather", 1, true) then return "herb", low end
  if name:find("quest", 1, true) then return "quest", low end
  if name:find("pickup", 1, true) or name:find("openhand", 1, true) or name:find("loot", 1, true)
    or name:find("picklock", 1, true) then return "chest", low end
  return nil
end

local function db() return Professions.Module.db.glows end

-- Whether the skill allows a vein or a herb the game's cursor calls "unable" (pure; user report 2026-11-21: grey and
-- still from afar, bright once close: the game shows the unable cursor until the node is in reach). nodes =
-- ns.Data.GatherNodes, skillOf(kind) -> the Mining or Herbalism rank, or nil. true only for a listed name the rank
-- reaches; a name not listed (Forever's own nodes) or an unknown rank leaves it to the cursor.
Glows.SKILL_LINE = { ore = 186, herb = 182 }
function Glows.SkillAllows(kind, name, nodes, skillOf)
  local need = nodes and nodes[kind] and type(name) == "string" and nodes[kind][name]
  if not need then return false end
  local rank = tonumber(skillOf(kind))
  return rank ~= nil and rank >= need
end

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

-- "Wide angle" (glows.wide, on by default; user decision 2026-11-14): the object in front is looked for all around
-- (SoftTargetInteractArc 2, as one-key fishing holds it for the bobber), not only where the player looks. The interact
-- key then goes to that object too, which a player gathering among close nodes may not want: the switch turns it off.
Glows.WIDE_ARC = "2"

-- The options the glows hold now (pure but for the setting).
function Glows.Options(wide)
  local out = {}
  for k, v in pairs(Glows.PLATE_CVARS) do out[k] = v end
  if wide then out.SoftTargetInteractArc = Glows.WIDE_ARC end
  return out
end

local held -- the wide setting the options were held with
local function hold()
  if Compat.InCombat() then return end
  local reach = Logic.InteractReach(Compat.GetCVar("SoftTargetInteract"))
  if reach then ns.Services.CVarGuard:Apply(Glows.REACH_OWNER, { SoftTargetInteract = reach }) end
  held = db().wide ~= false
  ns.Services.CVarGuard:Apply(Glows.GATE_OWNER, Glows.Options(held))
end

-- The game's icon options: mode nil (the player's own), "icon" (the game's icon marks the object), "beacon" (the
-- object's nameplate without the icon: the beacon marks it).
local iconShown = nil
-- The nameplate the beacon hangs on. The game draws its icon there with the option's value it last heard of, and
-- redraws only when the object in front changes (user report 2026-11-21, /craftbuddy debug glows: SoftTargetIconInteract
-- 0 and the pick still there from afar): after each of its icon updates on that nameplate, the icon goes.
local beaconPlate
local function afterGameIcon(plate)
  if plate ~= nil and plate == beaconPlate and iconShown == "beacon" then Compat.HideSoftTargetIcon(plate) end
end
local function showIcon(mode)
  mode = mode or nil
  if mode == iconShown then return end
  iconShown = mode
  if mode then
    local quiet = mode == "beacon" or Glows.AddonDrawsIcon()
    ns.Services.CVarGuard:Apply(Glows.ICON_OWNER, quiet and Glows.ICON_BEACON_CVARS or Glows.ICON_CVARS)
  else
    ns.Services.CVarGuard:Release(Glows.ICON_OWNER)
  end
end

-- One mark per object (user request 2026-11-16: the beacon in the middle and the game's icon above it): while the beacon
-- hangs on the object's nameplate, the game's icon on that same nameplate is made see-through. The icon options stay
-- held (they may be what gives the object its nameplate); the icon marks the object alone when no beacon can hang.
-- Only the alpha is changed and it is given back (another object, the glows off, a fight, the nameplate gone).
local quieted, quietedAlpha -- the game's icon frame made see-through, and its alpha before
local function quietIcon(frame)
  if frame == quieted then return end
  if quieted then pcall(quieted.SetAlpha, quieted, quietedAlpha or 1) end
  quieted, quietedAlpha = nil, nil
  if not frame then return end
  local ok, a = pcall(frame.GetAlpha, frame)
  if pcall(frame.SetAlpha, frame, 0) then quieted, quietedAlpha = frame, ok and type(a) == "number" and a or 1 end
end

function Glows:IconQuieted() return quieted ~= nil end

local function release()
  quietIcon(nil)
  showIcon(false)
  ns.Services.CVarGuard:Release(Glows.REACH_OWNER)
  ns.Services.CVarGuard:Release(Glows.GATE_OWNER)
end

-- The gather key (glows.key, none by default; user request 2026-11-14): while a vein, herb, quest object or chest the
-- skill allows is in front, the player's chosen key is the game's interact key (an override binding to INTERACTTARGET,
-- like the fishing key: CraftBuddy never writes the player's key bindings); otherwise the key does what the player
-- bound to it. Each press is one gather (the game wants a press per swing, and a held key does not repeat). Let go
-- before a fight's lockdown (PLAYER_REGEN_DISABLED) and while the glows are off.
-- Not on a quest object: there may be a fight or a skill to use around it (user decision 2026-11-14, the quest key
-- that 0.2.15 had is gone).
local keyOwner -- the frame the override binding belongs to
local keyBound -- the key that interacts now, or nil

local function keyOf(field)
  local key = db()[field]
  return type(key) == "string" and key ~= "" and key or nil
end

-- The key that interacts with what is in front (pure but for the settings): kind, or nil for nothing.
function Glows.KeyFor(kind)
  if not kind or kind == "quest" then return nil end
  return keyOf("key")
end

local function bindKey(kind)
  if Compat.InCombat() then return end
  local target = Glows.KeyFor(kind or nil)
  if target == keyBound then return end
  if not keyOwner then keyOwner = CreateFrame("Frame") end
  Compat.ClearOverrideBindings(keyOwner)
  keyBound = nil
  if target and Compat.SetOverrideAction(keyOwner, target, "INTERACTTARGET") then keyBound = target end
end

function Glows:GetKeyBinding() return keyBound end

-- Sets the gather key (nil: none); says what it does.
function Glows:SetKey(key)
  local before = key and Compat.GetBindingAction(key)
  ns.DB:Set(Professions.Module.PATH .. "glows.key", key or false)
  if key then
    Util.Print(ns.L:F(before and "GLOWS_KEY_SET_KEPT" or "GLOWS_KEY_SET", { key = Compat.GetBindingText(key),
      action = before and (_G["BINDING_NAME_" .. before] or before) or nil }))
  else
    Util.Print(ns.L.GLOWS_KEY_CLEARED)
  end
  bindKey(nil)
  if running then self:Evaluate() end
  return true
end

-- The look for the object in front now, or nil.
function Glows:Look()
  local guid = Compat.GetSoftInteractGUID()
  if not guid or not guid:find("^GameObject") then return nil end
  local kind, low = Glows.KindOf(Compat.UnitCursorTexture(Glows.SOFT))
  -- "unable" from afar over a node the skill allows: not grey, the out-of-reach look (it brightens once in reach)
  local far = false
  if low and Glows.SkillAllows(kind, Compat.GetUnitName(Glows.SOFT), ns.Data.GatherNodes, function(k)
    return (ns.Services.Player:GetSkillRank(Glows.SKILL_LINE[k]))
  end) then
    low, far = false, true
  end
  -- not a vein or herb: a quest object when the quest log asks for it by name
  if kind ~= "ore" and kind ~= "herb" and Glows.IsQuestObject(Compat.GetUnitName(Glows.SOFT), questTexts()) then
    kind = "quest"
  end
  if not kind or not Professions.Module:Switch("glows." .. kind, true) then return nil end
  if far and Glows.FAR[kind] then return Glows.FAR[kind], kind, true end
  return low and Glows.LOOK.low or Glows.LOOK[kind], kind
end

-- "Show in combat" (glows.combat, off by default; user request 2026-11-14): the glows and the game's icon stay through
-- a fight (the options stay held); the gather key does not gather in a fight (let go before the lockdown, not bound
-- again until the fight ends).
local function inCombatToo() return db().combat == true end

function Glows:Evaluate()
  if not running or (fighting and not inCombatToo()) then return end
  local look, kind = self:Look()
  if not look then showIcon(nil) end -- the game's icon only over a kind switched on
  -- the gather key: only on a vein, herb or chest the skill allows, never in a fight
  bindKey(look ~= nil and not look.calm and not fighting and kind or nil)
  if look then
    -- the soft target's own token first, else the nameplate whose unit is that object
    local plate = Compat.GetNamePlate(Glows.SOFT) or Compat.GetNamePlateByGUID(Compat.GetSoftInteractGUID())
    local placed = ns.UI.NameplateBeacons:Set(Glows.SOFT, look, plate)
    -- the beacon on the nameplate: the game's cog goes; no nameplate yet: the game's icon marks it (and its option
    -- gives the object its nameplate, whose NAME_PLATE_UNIT_ADDED comes back here)
    showIcon(placed and "beacon" or "icon")
    -- the game drew its icon before the option went off and redraws only when the object in front changes
    beaconPlate = placed and plate or nil
    if placed then
      Compat.HookSoftTargetIcon(afterGameIcon)
      Compat.HideSoftTargetIcon(plate)
      C_Timer.After(0, function() afterGameIcon(plate) end) -- once the game has handled the same event too
    end
    quietIcon(placed and Compat.GetSoftTargetIconFrame(plate) or nil)
  else
    beaconPlate = nil
    ns.UI.NameplateBeacons:Clear(Glows.SOFT)
    quietIcon(nil)
  end
end

local function evaluate() Util.SafeCallAs("professions:glows", Glows.Evaluate, Glows) end

function Glows:Refresh()
  if wanted() and not running then
    running = true
    fighting = Compat.InCombat()
    Events:On("PLAYER_SOFT_INTERACT_CHANGED", evaluate, OWNER)
    Events:On("NAME_PLATE_UNIT_ADDED", evaluate, OWNER)
    -- a nameplate going back to the pool gets its icon back first, then the one in front is looked at again
    Events:On("NAME_PLATE_UNIT_REMOVED", function()
      quietIcon(nil)
      C_Timer.After(0, evaluate)
    end, OWNER)
    Events:On("QUEST_LOG_UPDATE", function() objectives = nil end, OWNER)
    Events:On("PLAYER_REGEN_DISABLED", function()
      fighting = true
      bindKey(nil)
      if inCombatToo() then return end -- the glows stay; only the key lets go
      release()
      ns.UI.NameplateBeacons:Clear(Glows.SOFT)
    end, OWNER)
    Events:On("PLAYER_REGEN_ENABLED", function()
      fighting = false
      if not (ns.Services.CVarGuard:IsHeld(Glows.GATE_OWNER)) then hold() end
      evaluate()
    end, OWNER)
    hold()
    evaluate()
  elseif not wanted() and running then
    running = false
    Events:OffAll(OWNER)
    objectives = nil
    bindKey(nil)
    release()
    ns.UI.NameplateBeacons:Clear(Glows.SOFT)
  elseif running then
    if not fighting and held ~= (db().wide ~= false) then -- "Wide angle" turned: hold the options again
      ns.Services.CVarGuard:Release(Glows.GATE_OWNER)
      hold()
    end
    evaluate()
  end
end

function Glows:IsRunning() return running end

-- /craftbuddy debug nameplates: every option the client has about nameplates, soft targeting and outlines, with its
-- value, a few to a line (what the glows could hold on this client).
Glows.DEBUG_WORDS = { "nameplate", "softtarget", "outline" }
ns.Slash:RegisterDebug("nameplates", function()
  local names = Compat.FindCVars(Glows.DEBUG_WORDS)
  if #names == 0 then
    Util.Print(ns.L.DEBUG_NAMEPLATES_NONE)
    return
  end
  Util.Print(ns.L:F("DEBUG_NAMEPLATES_COUNT", { n = #names }))
  local line = {}
  for i, name in ipairs(names) do
    line[#line + 1] = name .. "=" .. tostring(Compat.GetCVar(name))
    if #line == 4 or i == #names then
      Util.Print(table.concat(line, " · "))
      line = {}
    end
  end
end)

-- /craftbuddy debug glows: what the object in front is, by the game's cursor, and whether it has a nameplate.
ns.Slash:RegisterDebug("glows", function()
  local L = ns.L
  local guid = Compat.GetSoftInteractGUID()
  local cursor = Compat.UnitCursorTexture(Glows.SOFT)
  local kind, low = Glows.KindOf(cursor)
  Util.Print(L:F("DEBUG_GLOWS", {
    on = running and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO, guid = guid or L.DEBUG_VALUE_NONE,
    name = Compat.GetUnitName(Glows.SOFT) or L.DEBUG_VALUE_NONE,
    quest = Glows.IsQuestObject(Compat.GetUnitName(Glows.SOFT), Compat.GetQuestObjectiveTexts()) and L.DEBUG_VALUE_YES
      or L.DEBUG_VALUE_NO,
    cursor = cursor and tostring(cursor) or L.DEBUG_VALUE_NONE,
    kind = kind and (kind .. (low and " (low)" or "")) or L.DEBUG_VALUE_NONE,
    plate = (Compat.GetNamePlate(Glows.SOFT) and L.DEBUG_VALUE_YES)
      or (Compat.GetNamePlateByGUID(guid) and L.DEBUG_GLOWS_BY_GUID) or L.DEBUG_VALUE_NO,
    plates = Compat.CountNamePlates(),
    interact = tostring(Compat.GetCVar("SoftTargetInteract")) .. " / " .. tostring(Compat.GetCVar("SoftTargetInteractArc")),
    combat = Compat.InCombat() and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO,
    client = Compat.SoftInteractState(),
    option = tostring(Compat.GetCVar("SoftTargetNameplateInteract")) .. " / " .. tostring(Compat.GetCVar("nameplateGameObjectMaxDistance"))
      .. " / " .. tostring(Compat.GetCVar("SoftTargetIconGameObject")) .. " / " .. tostring(Compat.GetCVar("SoftTargetIconInteract"))
      .. " / " .. tostring(Compat.GetCVar("SoftTargetInteractRange")),
    beacon = ns.UI.NameplateBeacons:Get(Glows.SOFT)
      and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO,
  }))
end)
