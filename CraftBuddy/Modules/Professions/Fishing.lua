-- One-key fishing, the lure on the key, the sound enhancer and the lure reminder
-- (docs/24-FEATURE-PROFESSIONS.md, ADR-041, ADR-067).
--
-- One-key fishing (ADR-041, ADR-070): the key the player set in CraftBuddy (modules.Professions.oneKey.key, CraftBuddy's
-- own setting) and any key bound to CRAFTBUDDY_FISHING in the game's Key Bindings get an override binding while a
-- fishing pole is in the main hand. CraftBuddy never writes the player's key bindings: without the pole (and in
-- combat) there is no override, and the key does what the player bound to it (a skill on the action bar).
-- With the pole the key casts Fishing (SetOverrideBindingSpell: the game's own spell binding, no secure
-- template, ADR-010); while the line is out it is the game's interact key (INTERACTTARGET), which
-- finds the bobber by soft targeting. The soft target options are held (Services/CVarGuard) only
-- while the line is out. Every cast and every catch is the player's key press; nothing here casts,
-- interacts or listens for the bite.
--
--   "off" ──(key, Fishing known, out of combat)──▶ "cast" ──(channel starts)──▶ "reel"
--     ▲                                              ▲                            │
--     └────────────(combat, switched off)            └──────(channel stops)───────┘
--
-- Lure on the key (ADR-067, off by default): while the pole has no lure and one waits in the bags, the key
-- is "lure" instead of "cast": it clicks CraftBuddy's one secure button (Compat.CreateItemButton), which uses
-- the lure and puts it on the main hand. That press is the player's too. The key casts again at once; a
-- lure that does not show on the pole within Logic.LURE_WAIT seconds is tried again, and passed over after
-- Logic.LURE_TRIES presses (a skill too low, say), so the key never stops fishing.
--
-- Override bindings cannot change in combat. Combat lockdown starts after PLAYER_REGEN_DISABLED,
-- so the key is let go in that handler; a change that meets the lockdown waits for its end.
--
-- Sound enhancer: from a fishing channel on, the sound options of Logic.SoundCVars; back
-- Logic.SOUND_LINGER seconds after the last channel ends, or at once when switched off or when the main hand takes
-- something that is not a fishing pole (user request 2026-11-21: "a weapon on: back without waiting").
--
-- Lure reminder: a cast with a fishing pole and no lure on it names the best lure in the bags on the game's warning
-- line at the top of the screen (Logic.LureReminder, Compat.ScreenMessage), with a small sound (lure.sound, on by
-- default; user request 2026-11-23: "the lure reminder should make a sound"). Applying it stays the player's click.
-- Only while one of the three is on does anything listen.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, type, table_concat = ipairs, type, table.concat

local Professions = ns.Modules.Professions
local Logic = Professions.Logic

local Fishing = {}
Professions.Fishing = Fishing

local OWNER = "Professions.Fishing"
local PENDING_OWNER = "Professions.Fishing.pending"
local KEYS_OWNER = "Professions.Fishing.keys"
local LURE_OWNER = "Professions.Fishing.lure"
Fishing.LURE_BUTTON = "CraftBuddyLureButton" -- the key clicks it by this name
Fishing.INTERACT_OWNER = "Professions.interact"
Fishing.SOUND_OWNER = "Professions.sound"
Fishing.SPELLS_DELAY = 1 -- seconds from a spellbook change to looking for Fishing again

local FISHING_IDS = Logic.SpellSet(Logic.FISHING_SPELLS)
local fishingNames -- the client's names for those spells (a set, read once)

local binder -- the frame that owns CraftBuddy's override bindings
local listening = false -- the channel, combat and the spellbook
local watchingKeys = false -- the player's key bindings
local keys = {} -- the keys that fish: CraftBuddy's own and those bound to CRAFTBUDDY_FISHING (Logic.FishingKeys)
local spellID, spellName -- Fishing as the player knows it
local channeling = false
local fighting = false -- between PLAYER_REGEN_DISABLED and PLAYER_REGEN_ENABLED
local mode = "off" -- what the keys do now
local applied = "" -- the keys the overrides were set on, joined
local pending = false -- a change waits for the end of combat
local soundTimer
local spellsPending = false
-- The lure on the key
local lureButton -- the secure button, made the first time the key puts a lure on
local lureButtonFailed = false -- the client could not make it: the key only casts
local appliedLure -- the lure the button holds while the key is "lure"
local lurePending -- { item, at }: the key put this lure on at GetTime() `at`
local lureTimer -- looks at the pole Logic.LURE_WAIT seconds after
local lureTries, lureSkipped = {}, {} -- presses per lure; lures the key passes over
local watchingLure = false
local lureWasOn = false

local function M() return Professions.Module end
local function db() return Professions.Module.db end

local function oneKeyOn()
  return M():IsEnabled() and db().oneKey.enabled ~= false and not ns.Integrations:IsSafeMode()
end

-- Forever Fishing raises the splash sound with the same options (docs/26 §11.2, §12.4): while it is loaded, its
-- sound wins and CraftBuddy's enhancer stays off (the card says so).
Fishing.SOUND_OWNERS = { { name = "Forever Fishing", folder = "ForeverFishing" } }

function Fishing:SoundOwners()
  local names = {}
  for _, a in ipairs(Fishing.SOUND_OWNERS) do
    if Compat.IsAddOnLoaded(a.folder) then names[#names + 1] = a.name end
  end
  return names
end

local function soundOn()
  return M():IsEnabled() and db().sound.enabled == true and not ns.Integrations:IsSafeMode() and #Fishing:SoundOwners() == 0
end

local function lureOn()
  return M():IsEnabled() and db().lure.enabled == true and not ns.Integrations:IsSafeMode()
end

local function autoLureOn()
  return oneKeyOn() and db().oneKey.lure == true
end

---------------------------------------------------------------------------
-- The spell and the keys
---------------------------------------------------------------------------

local function names()
  if not fishingNames then
    fishingNames = {}
    for _, candidate in ipairs(Logic.FISHING_SPELLS) do
      local n = Compat.GetSpellName(candidate)
      if n then fishingNames[n] = true end
    end
  end
  return fishingNames
end

-- Fishing from its known ranks, else from the spellbook by the client's name for it (V82).
local function findSpell()
  local id, name = Compat.FirstKnownSpell(Logic.FISHING_SPELLS)
  if not id then id, name = Compat.FindSpellBookSpell(names()) end
  spellID, spellName = id, name
end

function Fishing:GetSpell()
  return spellID, spellName
end

function Fishing:GetKeys()
  return keys
end

function Fishing:GetMode()
  return mode
end

-- Whether a cast is Fishing (also for Sessions.lua).
function Fishing:IsFishingCast(id)
  return Logic.IsFishingCast(id, id and Compat.GetSpellName(id), FISHING_IDS, names())
end

local function readKeys()
  keys = Logic.FishingKeys(db().oneKey.key, Compat.GetBindingKeys(Professions.Module.BINDING))
  return table_concat(keys, " ")
end

-- Once: an older CraftBuddy bound its key to CRAFTBUDDY_FISHING in the game's Key Bindings, over what was there. That
-- key becomes CraftBuddy's own setting, so it keeps fishing after the player binds their skill to it again; the
-- chat says so (ADR-070).
local function adoptOldKey()
  local o = db().oneKey
  if o.key ~= nil or o.adopted then return end
  o.adopted = true
  local bound = Compat.GetBindingKeys(Professions.Module.BINDING)
  if #bound == 0 then return end
  o.key = bound[1]
  Util.Print(L:F("FISHING_KEY_ADOPTED", { key = Compat.GetBindingText(bound[1]) }))
end

---------------------------------------------------------------------------
-- Overrides
---------------------------------------------------------------------------

-- Whether a fishing pole is in the main hand (V87).
local function poleEquipped()
  local itemID = Compat.GetEquippedItemID(Compat.MAIN_HAND)
  if not itemID then return false end
  local _, classID, subClassID = Compat.GetItemType(itemID)
  return classID == Logic.POLE_CLASS and subClassID == Logic.POLE_SUBCLASS
end

-- Whether the pole has a lure on: nil when the client does not say (no API, hidden in combat).
local function poleLured()
  if Compat.has.WeaponEnchants == false then return nil end
  local enchants = Compat.GetWeaponEnchants()
  return enchants and enchants.main.has
end

-- The lure the key puts on now (ADR-067), or nil.
local function lureNow()
  if not autoLureOn() or lureButtonFailed or #keys == 0 then return nil end
  return Logic.LureToApply({ enabled = true, pole = poleEquipped(), lured = poleLured(),
    pending = lurePending and lurePending.at, now = GetTime(), countOf = Compat.GetItemCount,
    usable = Compat.IsUsableItem, skipped = lureSkipped })
end

-- What the keys should do, and the lure for "lure".
local function wanted()
  local lure = lureNow()
  return Logic.KeyMode({
    enabled = oneKeyOn(), safeMode = ns.Integrations:IsSafeMode(), inCombat = fighting or Compat.InCombat(),
    keys = #keys, spell = spellName, channeling = channeling, pole = poleEquipped(), lure = lure,
  }), lure
end
Fishing.PoleEquipped = poleEquipped

-- A change that met the lockdown is made when combat ends, even with nothing else listening (the
-- feature or the module went off in combat).
local function afterCombat()
  ns.Events:On("PLAYER_REGEN_ENABLED", function()
    ns.Events:OffAll(PENDING_OWNER)
    fighting = false
    Fishing:Update()
  end, PENDING_OWNER)
end

local onLureClick -- below: the key put a lure on

-- The secure button the key clicks for a lure, made on first use (out of combat); nil when the client
-- cannot make one.
local function itemButton()
  if not lureButton and not lureButtonFailed then
    lureButton = Compat.CreateItemButton(Fishing.LURE_BUTTON, Compat.MAIN_HAND)
    if lureButton then
      lureButton:SetScript("PostClick", function(_, _, down)
        Util.SafeCallAs("professions:lure", onLureClick, down)
      end)
    else
      lureButtonFailed = true
    end
  end
  return lureButton
end

-- Puts the overrides for `want` on every key, and holds the soft target options while reeling.
local function apply(want, lure)
  if Compat.InCombat() then
    if not pending then afterCombat() end
    pending = true
    return
  end
  ns.Events:OffAll(PENDING_OWNER)
  pending = false
  if want == "lure" then
    local button = itemButton()
    if button then
      button:SetAttribute("item", "item:" .. lure)
    else
      want, lure = "cast", nil
    end
  end
  if binder or want ~= "off" then
    binder = binder or CreateFrame("Frame")
    Compat.ClearOverrideBindings(binder)
    for _, key in ipairs(keys) do
      if want == "cast" then
        Compat.SetOverrideSpell(binder, key, spellName, false)
      elseif want == "lure" then
        Compat.SetOverrideClick(binder, key, Fishing.LURE_BUTTON, false)
      elseif want == "reel" then
        Compat.SetOverrideAction(binder, key, "INTERACTTARGET", true)
      end
    end
  end
  mode, applied = want, table_concat(keys, " ")
  appliedLure = want == "lure" and lure or nil
  local CVarGuard = ns.Services.CVarGuard
  if want == "reel" then
    CVarGuard:Apply(Fishing.INTERACT_OWNER, Logic.INTERACT_CVARS)
  else
    CVarGuard:Release(Fishing.INTERACT_OWNER)
  end
end

-- Sets what the keys do from the current state; nothing when it is already so.
function Fishing:Update()
  local want, lure = wanted()
  if want == mode and applied == table_concat(keys, " ") and lure == appliedLure and not pending then return end
  apply(want, lure)
end

---------------------------------------------------------------------------
-- Lure on the key (ADR-067)
---------------------------------------------------------------------------

local function lureName(item)
  return Compat.GetItemDisplay(item) or L:F("ITEM_ID", { id = item })
end

local function cancelLureTimer()
  if lureTimer then
    lureTimer:Cancel()
    lureTimer = nil
  end
end

-- What became of the lure the key put on: on the pole, try it again, or pass it over (and say so).
local function settleLure()
  local p = lurePending
  if not p then return end
  local outcome = Logic.LureOutcome(poleLured(), lureTries[p.item])
  if not outcome then return end -- not known now: the key tries again once LURE_WAIT is over
  lurePending = nil
  cancelLureTimer()
  if outcome == "landed" then
    lureTries[p.item] = nil
  elseif outcome == "skip" then
    lureSkipped[p.item] = true
    Util.Print(L:F("FISHING_LURE_SKIPPED", { name = lureName(p.item) }))
  end
  Fishing:Update()
end

-- The button's click came through: the key just put `appliedLure` on (its edge only, ActionButtonUseKeyDown).
function onLureClick(down)
  local keyDown = Compat.UsesKeyDown()
  if keyDown ~= nil and (down == true) ~= keyDown then return end
  local item = appliedLure
  if not item or lurePending then return end
  lurePending = { item = item, at = GetTime() }
  lureTries[item] = (lureTries[item] or 0) + 1
  cancelLureTimer()
  lureTimer = C_Timer.NewTimer(Logic.LURE_WAIT, function()
    lureTimer = nil
    Util.SafeCallAs("professions:lure", settleLure)
  end)
  Fishing:Update() -- the key casts again
end

-- The pole, the bags or the main hand changed.
local function lureChanged()
  if lurePending and poleLured() == true then
    settleLure()
  else
    Fishing:Update()
  end
end

-- The events the lure on the key needs, heard only while it can put one on.
local function watchLure(on)
  if on and not watchingLure then
    watchingLure = true
    local Events = ns.Events
    Events:OnUnit("UNIT_INVENTORY_CHANGED", "player", lureChanged, LURE_OWNER)
    Events:On("PLAYER_EQUIPMENT_CHANGED", lureChanged, LURE_OWNER)
    Events:On("BAG_UPDATE_DELAYED", lureChanged, LURE_OWNER)
  elseif not on and watchingLure then
    watchingLure = false
    ns.Events:OffAll(LURE_OWNER)
  end
end

-- Forgets the lures the key passed over and the one on its way (switched on again, or off).
local function resetLure()
  lurePending = nil
  cancelLureTimer()
  wipe(lureTries)
  wipe(lureSkipped)
end

-- For the page and /craftbuddy debug fishing.
function Fishing:CanApplyLure()
  return not lureButtonFailed
end

function Fishing:GetLureState()
  local skipped = {}
  for _, lure in ipairs(Logic.LURES) do
    if lureSkipped[lure.item] then skipped[#skipped + 1] = lure.item end
  end
  return { on = autoLureOn(), failed = lureButtonFailed, next = lureNow(), pending = lurePending and lurePending.item,
    lured = poleLured(), skipped = skipped }
end

---------------------------------------------------------------------------
-- Sound enhancer
---------------------------------------------------------------------------

local function cancelSoundTimer()
  if soundTimer then
    soundTimer:Cancel()
    soundTimer = nil
  end
end

local function soundUp()
  cancelSoundTimer()
  local s = db().sound
  ns.Services.CVarGuard:Apply(Fishing.SOUND_OWNER, Logic.SoundCVars({ volume = s.volume, quiet = s.quiet, background = s.background }))
end

local function soundBack()
  cancelSoundTimer()
  ns.Services.CVarGuard:Release(Fishing.SOUND_OWNER)
end

local function soundLater()
  cancelSoundTimer()
  soundTimer = C_Timer.NewTimer(Logic.SOUND_LINGER, function()
    soundTimer = nil
    Util.SafeCallAs("professions:sound", soundBack)
  end)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

---------------------------------------------------------------------------
-- Lure reminder
---------------------------------------------------------------------------

local lureLast, lureTold -- the last reminder (GetTime); the empty bags were told
local lastCast, lureEndTimer -- the last fishing cast (GetTime); the look when the lure's time is up
Fishing.LURE_END_SOUND = "TELL_MESSAGE" -- a small sound when the lure ran out
Fishing.LURE_SOUND = "TELL_MESSAGE" -- and when a cast goes out without one

-- The reminder's sound, unless the player turned it off on the card.
local function lureSound(kit)
  if db().lure.sound ~= false then Compat.PlaySound(kit) end
end
Fishing.LURE_END_RETRY = 5 -- seconds: the pole could not be read (in combat), looked at again

function Fishing:CheckLure()
  local lured = Compat.GetWeaponEnchants().main.has
  local best, count = Logic.BestLure(Compat.GetItemCount)
  local now = GetTime()
  local say = Logic.LureReminder({ enabled = lureOn(), pole = poleEquipped(), lured = lured, best = best, now = now,
    last = lureLast, told = lureTold })
  if lured then lureTold = nil end
  if not say then return nil end
  local name, _, icon = Compat.GetItemDisplay(best or Logic.LURES[#Logic.LURES].item)
  local text
  if say == "lure" then
    lureLast = now
    text = L:F("LURE_IN_BAGS", { name = name or L:F("ITEM_ID", { id = best }), count = Util.FormatNumber(count) })
  else
    lureTold = true
    text = L.LURE_NONE_IN_BAGS
  end
  -- where the game puts its own warnings, at the top of the screen (no toast: user decision 2026-11-13, ADR-078)
  lureSound(Fishing.LURE_SOUND)
  Compat.ScreenMessage(L:F("LURE_SCREEN", { title = L.LURE_TITLE, text = text }), icon, ns.UI.Theme.color("warning"))
  return say
end

-- The lure ran out while fishing (user request 2026-11-21): a small sound and a note on the warning line, with the
-- lure in the bags to put on next. Looked at once its time is up (the seconds the pole's enchant has left, read on
-- each cast); a renewed lure is waited for again.
local function lureNote(best, count)
  if best then
    local name = Compat.GetItemDisplay(best)
    return L:F("LURE_IN_BAGS", { name = name or L:F("ITEM_ID", { id = best }), count = Util.FormatNumber(count) })
  end
  return L.LURE_NONE_IN_BAGS
end

function Fishing:CheckLureEnd()
  lureEndTimer = nil
  if not lureOn() then return nil end
  local w = Compat.GetWeaponEnchants()
  if not w then -- hidden for now (combat): a moment later
    Fishing:WatchLureEnd(Fishing.LURE_END_RETRY)
    return nil
  end
  if w.main.has then -- a new lure went on: wait for that one
    Fishing:WatchLureEnd()
    return nil
  end
  if not Logic.LureEnded({ enabled = true, pole = poleEquipped(), lured = false, now = GetTime(), lastCast = lastCast }) then
    return nil
  end
  local best, count = Logic.BestLure(Compat.GetItemCount)
  local _, _, icon = Compat.GetItemDisplay(best or Logic.LURES[#Logic.LURES].item)
  lureLast = GetTime() -- the cast reminder does not say it again at once
  lureSound(Fishing.LURE_END_SOUND)
  Compat.ScreenMessage(L:F("LURE_SCREEN", { title = L.LURE_ENDED, text = lureNote(best, count) }), icon,
    ns.UI.Theme.color("warning"))
  return "ended"
end

-- Waits for the lure on the pole to run out: its remaining seconds (or `delay`), one look then.
function Fishing:WatchLureEnd(delay)
  if lureEndTimer then lureEndTimer:Cancel() end
  lureEndTimer = nil
  if not delay then
    local w = Compat.GetWeaponEnchants()
    delay = w and w.main.has and Logic.LureEndDelay(w.main.remaining) or nil
  end
  if not delay then return nil end
  lureEndTimer = C_Timer.NewTimer(delay, function() Util.SafeCallAs("professions:lureEnd", Fishing.CheckLureEnd, Fishing) end)
  return delay
end

local function onChannelStart(_, _, id)
  if not Fishing:IsFishingCast(id) then return end
  channeling = true
  lastCast = GetTime()
  Fishing:Update()
  if soundOn() then soundUp() end
  if lureOn() then
    Util.SafeCallAs("professions:lure", Fishing.CheckLure, Fishing)
    Util.SafeCallAs("professions:lureEnd", Fishing.WatchLureEnd, Fishing)
  end
end

local function onChannelStop(_, _, id)
  if not channeling then return end
  if id and not Fishing:IsFishingCast(id) then return end
  channeling = false
  Fishing:Update()
  if ns.Services.CVarGuard:IsHeld(Fishing.SOUND_OWNER) then soundLater() end
end

local function listen()
  if listening then return end
  listening = true
  local Events = ns.Events
  Events:OnUnit("UNIT_SPELLCAST_CHANNEL_START", "player", onChannelStart, OWNER)
  Events:OnUnit("UNIT_SPELLCAST_CHANNEL_STOP", "player", onChannelStop, OWNER)
  Events:On("PLAYER_REGEN_DISABLED", function()
    fighting = true
    Fishing:Update()
  end, OWNER)
  Events:On("PLAYER_REGEN_ENABLED", function()
    fighting = false
    Fishing:Update()
  end, OWNER)
  -- SPELLS_CHANGED comes in bursts: one look a moment later.
  local function spells()
    if spellsPending then return end
    spellsPending = true
    C_Timer.After(Fishing.SPELLS_DELAY, function()
      spellsPending = false
      if not listening then return end
      Util.SafeCallAs("professions:spells", function()
        findSpell()
        Fishing:Update()
      end)
    end)
  end
  Events:On("SPELLS_CHANGED", spells, OWNER)
  Events:On("SKILL_LINES_CHANGED", spells, OWNER)
  -- the pole in or out of the main hand: the key fishes or is the player's own again (ADR-070)
  Events:On("PLAYER_EQUIPMENT_CHANGED", function(slot)
    if slot ~= Compat.MAIN_HAND then return end
    -- the pole went: the sounds come back now, not after the linger
    if not channeling and not poleEquipped() and ns.Services.CVarGuard:IsHeld(Fishing.SOUND_OWNER) then soundBack() end
    Fishing:Update()
  end, OWNER)
end

local function quiet()
  if lureEndTimer then lureEndTimer:Cancel() end -- the lure's end is not waited for while nothing listens
  lureEndTimer = nil
  if not listening then return end
  listening = false
  ns.Events:OffAll(OWNER)
end

-- The player's key bindings, heard while one-key fishing is on; the rest only once a key is bound.
local function watchKeys(on)
  if on and not watchingKeys then
    watchingKeys = true
    ns.Events:On("UPDATE_BINDINGS", function()
      if readKeys() ~= applied then Fishing:Refresh() end
    end, KEYS_OWNER)
  elseif not on and watchingKeys then
    watchingKeys = false
    ns.Events:OffAll(KEYS_OWNER)
  end
end

-- Follows the settings: listens while the sound enhancer or the lure reminder is on or a key is bound
-- for one-key fishing, sets the keys, puts the sound back when the enhancer went off.
function Fishing:Refresh()
  watchKeys(oneKeyOn())
  if oneKeyOn() then adoptOldKey() end
  readKeys()
  local lureOnNow = autoLureOn()
  if lureOnNow ~= lureWasOn then resetLure() end -- switched on again: every lure gets its tries back
  lureWasOn = lureOnNow
  watchLure(lureOnNow and #keys > 0)
  if soundOn() or lureOn() or (oneKeyOn() and #keys > 0) then
    listen()
    findSpell()
    fighting = Compat.InCombat()
    local name, id = Compat.GetChannelSpell()
    channeling = name ~= nil and Logic.IsFishingCast(id, name, FISHING_IDS, names())
  else
    quiet()
    channeling = false
  end
  self:Update()
  if not soundOn() then
    soundBack()
  elseif channeling then
    soundUp()
  elseif ns.Services.CVarGuard:IsHeld(Fishing.SOUND_OWNER) then
    soundUp() -- the new settings, still on their way back
    soundLater()
  end
end

-- The module went off: no override, no held option, nothing listening.
function Fishing:Stop()
  quiet()
  watchKeys(false)
  watchLure(false)
  resetLure()
  lureWasOn = false
  channeling, fighting = false, false
  apply("off")
  soundBack()
end

-- The fishing key ran CraftBuddy's own binding (no override on it): say why, and set the overrides for
-- the next press.
function Fishing:Explain()
  if ns.Integrations:IsSafeMode() then
    Util.Print(L.FISHING_SAFE_MODE)
  elseif db().oneKey.enabled == false then
    Util.Print(L.FISHING_OFF)
  else
    findSpell()
    if not spellName then
      Util.Print(L.FISHING_UNKNOWN)
    elseif not poleEquipped() then
      Util.Print(L.FISHING_NO_POLE)
    else
      self:Refresh()
      Util.Print(L.FISHING_READY)
    end
  end
end

---------------------------------------------------------------------------
-- Choosing the key (the page's "Set key")
---------------------------------------------------------------------------

local capture -- the frame that takes one key press
local CAPTURE_OWNER = "Professions.capture"

-- Ends the capture; onDone(key or nil) runs once.
local function endCapture(key)
  ns.Events:OffAll(CAPTURE_OWNER)
  capture:Hide()
  local onDone = capture.onDone
  capture.onDone = nil
  if onDone then Util.SafeCallAs("professions:key", onDone, key) end
end

local function bindingName(action)
  return _G["BINDING_NAME_" .. action] or action
end

-- CraftBuddy's fishing key (ADR-070): kept in CraftBuddy's settings. The player's key bindings stay as they are; the key
-- fishes only while a fishing pole is in the main hand (an override, taken off again without it). Says what the
-- key does otherwise. A change in combat waits for its end (apply). true when done.
function Fishing:SetKey(key)
  if type(key) ~= "string" or key == "" then return false end
  local before = Compat.GetBindingAction(key)
  db().oneKey.adopted = true -- a key of the player's own choice: nothing old to adopt
  ns.DB:Set(M().PATH .. "oneKey.key", key)
  if before and before ~= M().BINDING then
    Util.Print(L:F("FISHING_KEY_SET_KEPT", { key = Compat.GetBindingText(key), action = bindingName(before) }))
  else
    Util.Print(L:F("FISHING_KEY_SET", { key = Compat.GetBindingText(key) }))
  end
  self:Refresh()
  return true
end

-- CraftBuddy lets its key go. Keys bound to CraftBuddy's fishing in the game's Key Bindings are the player's own and
-- stay (the chat names them).
function Fishing:ClearKeys()
  db().oneKey.adopted = true
  ns.DB:Set(M().PATH .. "oneKey.key", nil)
  self:Refresh()
  local bound = {}
  for i, key in ipairs(Compat.GetBindingKeys(M().BINDING)) do bound[i] = Compat.GetBindingText(key) end
  if #bound > 0 then
    Util.Print(L:F("FISHING_KEY_CLEARED_BOUND", { keys = table_concat(bound, L.LIST_COMMA) }))
  else
    Util.Print(L.FISHING_KEY_CLEARED)
  end
  return true
end

-- Takes the key the capture heard, with the modifiers held (nil: a modifier alone, keep waiting).
local function take(key)
  local full = Logic.KeyString(key, IsAltKeyDown(), IsControlKeyDown(), IsShiftKeyDown())
  if not full then return end
  local setter = capture.set or function(k) return Fishing:SetKey(k) end
  local ok, set = Util.SafeCallAs("professions:key", setter, full)
  endCapture(ok and set and full or nil)
end

local function cancelCapture()
  Util.Print(L.FISHING_KEY_CANCELLED)
  endCapture(nil)
end

-- Waits for one key or mouse button press (Esc or a left/right click cancels) and binds it; onDone(key or
-- nil) after. The capture covers the screen so a mouse button is heard wherever the pointer is; the wheel
-- passes through (the page still scrolls).
-- set(key) -> true: what to do with the key (the fishing key by default; the enchant key passes its own).
function Fishing:CaptureKey(onDone, set)
  if Compat.InCombat() then
    Util.Print(L.FISHING_KEY_COMBAT)
    return false
  end
  if not capture then
    capture = CreateFrame("Frame", nil, UIParent)
    capture:SetFrameStrata("FULLSCREEN_DIALOG")
    capture:SetAllPoints(UIParent)
    capture:EnableKeyboard(true)
    capture:SetPropagateKeyboardInput(false)
    capture:EnableMouse(true)
    capture:SetScript("OnKeyDown", function(_, key)
      if key == "ESCAPE" then
        cancelCapture()
        return
      end
      take(key)
    end)
    capture:SetScript("OnMouseDown", function(_, button)
      local key = Logic.MouseKey(button)
      if not key then
        cancelCapture()
        return
      end
      take(key)
    end)
  end
  capture.onDone = onDone
  capture.set = set
  capture:Show()
  -- The keyboard is taken while capturing: a fight gives it back.
  ns.Events:On("PLAYER_REGEN_DISABLED", function() endCapture(nil) end, CAPTURE_OWNER)
  Util.Print(L.FISHING_KEY_PROMPT)
  return true
end

function Fishing:IsCapturing()
  return capture ~= nil and capture:IsShown() == true
end
