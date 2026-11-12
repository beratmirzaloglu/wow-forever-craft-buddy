-- Skills module (docs/17-FEATURE-SKILLS.md): reminders for the player's buffs and abilities. Its
-- first feature is the missing buff reminder: an icon in the middle of the screen for every buff
-- of the class that is missing (or about to run out) on the player or in the group, for a weapon
-- without its poison or imbue, for a tracking ability that is off (Find Herbs, P30-6) and for buffs
-- the player added by hand. Read only: nothing is cast (ADR-023).
--
-- In combat the client may hide the player's auras (secret values, or by leaving them out). So in combat
-- the last list stays, but a buff the player casts goes from it at once (UNIT_SPELLCAST_SUCCEEDED,
-- Logic.Settle, P30-7); when the event hides its spell ID, the spell pressed just before it stands in
-- (Compat.HookSpellPresses, Logic.TakePress). The first read out of combat decides again. The feature starts off; what to track is chosen per character, how the reminder looks
-- for the account. The icons are Display.lua, the settings page Page.lua.
-- Also here: /nestie debug buffs and /nestie buffs (V52, V53).
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, pairs, type, tonumber, table_concat, table_remove = ipairs, pairs, type, tonumber, table.concat, table.remove

ns.Modules.Skills = ns.Modules.Skills or {}
local Skills = ns.Modules.Skills
local Logic = Skills.Logic

local M = ns.ModuleManager:Register("Skills", {
  order = 50, -- after the Reminders hub's own Notifications tab
  titleKey = "MODULE_SKILLS_TITLE",
  navKey = "MODULE_SKILLS_NAV",
  descKey = "MODULE_SKILLS_DESC",
  icon = "Interface\\Icons\\Spell_Holy_MagicalSentry",
  navIcon = "spark",
  group = "utility",
  hub = "Reminders", -- the Buffs tab of Reminders (P23-9, S2-B)
  defaults = { -- how the reminder looks and when it shows (account)
    buffs = { enabled = false, size = 36, expiring = 120, inCombat = false, mounted = false, resting = true },
    place = { point = "CENTER", relPoint = "CENTER", x = 0, y = 120 }, -- UI.Movable
  },
  charDefaults = { -- what to track (per character: it follows the class)
    buffs = { choices = {}, custom = {} }, -- choices["self:ARCANE_INTELLECT"] = false; custom = { { kind, id } }
  },
})
Skills.Module = M

M.PATH = "modules.Skills."

-- Addons that remind of missing buffs too (12 §4). Only their being loaded is read.
Skills.OTHER_ADDONS = {
  { name = "EllesmereUI Buff Reminders", folder = "EllesmereUIAuraBuffReminders" },
}

-- Names of the loaded addons with a buff reminder of their own, in list order.
function M:OtherAddons()
  local names = {}
  for _, addon in ipairs(Skills.OTHER_ADDONS) do
    if Compat.IsAddOnLoaded(addon.folder) then names[#names + 1] = addon.name end
  end
  return names
end
M.SCAN_DELAY = 0.2 -- seconds: a burst of aura events makes one scan
M.TICK = 5 -- seconds: time-left checks while "warn before they run out" is on

local defs, known, matchers = {}, {}, {} -- the class's entries, what the player knows, aura matchers
local nameCache = {}
local pending, ticker
local last = {} -- the last list shown
local casts = {} -- keys the player cast a spell for since the last full read (P30-7)
local pressed = {} -- { spellID, name, at }: spells pressed just now, for a cast event that hides its ID
local diag = {} -- what /nestie debug buffs reports: the last read, cast event and press
local castListener = false -- the cast event is listened to (UpdateCastListener)
M.PRESS_WINDOW = 1 -- seconds a press may come before its cast event (the spell queue, a short lag)
M.PRESS_KEEP = 8 -- presses remembered at most

local function nameOf(spellID)
  local name = nameCache[spellID]
  if name == nil then
    name = Compat.GetSpellName(spellID) or false
    nameCache[spellID] = name
  end
  return name or nil
end

-- Whether an entry is for this class: its own, or one for every class (a profession's tracking).
function Skills.ForClass(def, class)
  return def.class == nil or def.class == class
end

-- The class's entries, the ones the player knows and their matchers (again after new spells). A tracking
-- ability the minimap's tracking list holds counts as known too.
function M:Rebuild()
  defs, known, matchers = {}, {}, {}
  local class = ns.Services.Player:GetClass()
  local tracking = Compat.GetTrackingSpells()
  for _, def in ipairs(ns.Data.Buffs) do
    if Skills.ForClass(def, class) then
      defs[#defs + 1] = def
      matchers[def.id] = Logic.Matcher(def, nameOf)
      for _, id in ipairs(def.spells) do
        if Compat.IsSpellKnown(id) then
          known[def.id] = true
          break
        end
      end
      if def.track and not known[def.id] and tracking then
        local m = matchers[def.id]
        for _, t in ipairs(tracking) do
          if (t.spellID and m.ids[t.spellID]) or (t.name and m.names[t.name]) then known[def.id] = true end
        end
      end
    end
  end
end

function M:GetDefs()
  return defs
end

function M:IsKnown(id)
  return known[id] == true
end

-- Display name and icon of an entry from Data.Buffs, from the client: the names of the spells the
-- player knows ("Frost Armor / Ice Armor": any of them will do) and the icon of the last one
-- learned; the first rank's while none is known.
function M:DefDisplay(def)
  local names, seen, last = {}, {}, nil
  for _, id in ipairs(def.spells) do
    if Compat.IsSpellKnown(id) then
      last = id
      local name = nameOf(id)
      if name and not seen[name] then
        seen[name] = true
        names[#names + 1] = name
      end
    end
  end
  local name = #names > 0 and table_concat(names, " / ") or nameOf(def.spells[1]) or def.id
  return name, def.icon or Compat.GetSpellIcon(last or def.spells[1])
end

---------------------------------------------------------------------------
-- Choices (per character)
---------------------------------------------------------------------------

local function changed()
  ns.Bus:Send("NESTIE_SETTINGS_CHANGED", "char." .. M.PATH .. "buffs")
end

function M:IsOn(kind, def)
  return Logic.IsOn(self.charDb.buffs.choices, kind, def)
end

function M:SetOn(kind, def, on)
  self.charDb.buffs.choices[Logic.Key(kind, def.id)] = on == true
  changed()
end

-- Buffs added by hand: { kind = "spell" | "item", id }.
function M:GetCustom()
  return self.charDb.buffs.custom
end

-- Adds a spell or an item (an elixir, food) once; true when it was added.
function M:AddCustom(kind, id)
  for _, c in ipairs(self.charDb.buffs.custom) do
    if c.kind == kind and c.id == id then return false end
  end
  local list = self.charDb.buffs.custom
  list[#list + 1] = { kind = kind, id = id }
  changed()
  return true
end

function M:RemoveCustom(kind, id)
  local list = self.charDb.buffs.custom
  for i = #list, 1, -1 do
    if list[i].kind == kind and list[i].id == id then table_remove(list, i) end
  end
  changed()
end

-- name, icon, spellID of a buff added by hand (an item: the spell it casts; nil while unknown).
function M:CustomDisplay(c)
  if c.kind == "spell" then return nameOf(c.id), Compat.GetSpellIcon(c.id), c.id end
  local spellID, spellName = Compat.GetItemSpell(c.id)
  local itemName, _, icon = Compat.GetItemDisplay(c.id)
  return itemName or spellName, icon, spellID, spellName
end

local function customEntries()
  local out = {}
  for _, c in ipairs(M.charDb.buffs.custom) do
    local name, icon, spellID, spellName = M:CustomDisplay(c)
    local matcher = { ids = {}, names = {} }
    if spellID then matcher.ids[spellID] = true end
    local auraName = c.kind == "spell" and name or spellName
    if auraName then matcher.names[auraName] = true end
    out[#out + 1] = { key = c.kind .. ":" .. c.id, matcher = matcher, icon = icon, name = name }
  end
  return out
end

---------------------------------------------------------------------------
-- Scanning
---------------------------------------------------------------------------

-- Whether the reminder may show right now (Logic.Shown with the player's state).
function M:MayShow()
  local b, s = self.db.buffs, Compat.GetPlayerState()
  return Logic.Shown({
    enabled = self:IsEnabled() and b.enabled == true, safeMode = ns.Integrations:IsSafeMode(),
    dead = s.dead, taxi = s.taxi, vehicle = s.vehicle, combat = s.combat, mounted = s.mounted, resting = s.resting,
    inCombat = b.inCombat == true, whileMounted = b.mounted == true, whileResting = b.resting ~= false,
  })
end

-- Everything the rules read. state.partial: the client hid part of it (secret values in combat); then
-- state.readable tells which parts could still be read whole (weapon enchants, group, tracking).
function M:ReadState()
  local player, complete = Compat.ReadBuffs("player")
  local members, groupWhole = {}, true
  for _, unit in ipairs(Compat.GetGroupUnits()) do
    if Compat.UnitIsReachable(unit) then
      local auras = Compat.GetBuffs(unit)
      if auras then
        members[#members + 1] = { unit = unit, auras = auras, usesMana = Compat.UnitUsesMana(unit) }
      else
        groupWhole = false
      end
    end
  end
  local weapon = Compat.GetWeaponEnchants()
  if weapon then
    weapon.main.isWeapon = Compat.IsWeaponInSlot(Compat.MAIN_HAND)
    weapon.off.isWeapon = Compat.IsWeaponInSlot(Compat.OFF_HAND)
  end
  local tracking = Compat.GetTrackingSpells()
  local combat = Compat.InCombat()
  return { now = GetTime(), known = known, matchers = matchers, player = player, members = members, weapon = weapon,
    tracking = tracking, combat = combat, complete = complete, partial = not (complete and groupWhole and weapon ~= nil),
    -- auras left out in combat look like auras that are not there, so the group's count waits for the fight's end
    readable = { weapon = weapon ~= nil, group = groupWhole and not combat, track = tracking ~= nil } }
end

-- The list the reminder shows now, and whether it was settled from the last one (P30-7). A read in combat is
-- never taken whole: the client may hide auras there without saying so (an aura left out reads as missing).
function M:Compute()
  local state = self:ReadState()
  diag.read = { at = state.now, combat = state.combat, complete = state.complete, count = #state.player }
  local fresh = Logic.Missing(defs, state, {
    choices = self.charDb.buffs.choices, expiring = tonumber(self.db.buffs.expiring) or 0, custom = customEntries(),
  })
  if not (state.partial or state.combat) then
    casts, pressed = {}, {}
    return fresh, false
  end
  return Logic.Settle(last, fresh, casts, state.readable), true
end

local function debugOn() return ns.DB:Get("settings.debug") == true end

-- A spell the player cast: the buffs it settles count as there until the next full read, so one cast in combat
-- takes its icon away at once (P30-7). via: "event" (the cast event's spell ID) | "press" (the spell pressed).
function M:NoteCast(spellID, name, via)
  name = name or (spellID and nameOf(spellID)) or nil
  local keys = Logic.CastKeys(spellID, name, defs, matchers, customEntries())
  local settled = {}
  for key in pairs(keys) do
    casts[key] = true
    settled[#settled + 1] = key
  end
  if debugOn() and Compat.InCombat() then
    table.sort(settled)
    Util.Print(L:F("DEBUG_BUFFS_TRACE", { spell = name or tostring(spellID), via = L["DEBUG_BUFFS_VIA_" .. via:upper()],
      list = #settled > 0 and table_concat(settled, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
  end
  if #settled > 0 then self:Schedule() end
end

-- The player's UNIT_SPELLCAST_SUCCEEDED. In combat the client may hide the spell ID; then the spell pressed just
-- before stands in for it.
function M:OnCast(spellID)
  local now = GetTime()
  local readable = not Compat.IsSecret(spellID) and type(spellID) == "number"
  diag.cast = { at = now, spellID = readable and spellID or nil }
  if readable then return self:NoteCast(spellID, nil, "event") end
  local press = Logic.TakePress(pressed, now, M.PRESS_WINDOW)
  if press then return self:NoteCast(press.spellID, press.name, "press") end
  if debugOn() and Compat.InCombat() then Util.Print(L.DEBUG_BUFFS_TRACE_UNKNOWN) end
end

-- A spell the player pressed (an action button, /cast): kept a moment for a cast event that hides its spell ID.
function M:OnPress(spellID, name)
  if not castListener or ns.Integrations:IsSafeMode() then return end
  local now = GetTime()
  pressed[#pressed + 1] = { spellID = spellID, name = name, at = now }
  if #pressed > M.PRESS_KEEP then table_remove(pressed, 1) end
  diag.press = { at = now, spellID = spellID, name = name }
end

-- Casts only matter while the reminder may show in combat, so the cast event is listened to (and presses are
-- kept) only then. The press hooks go in the first time and stay quiet while castListener is off.
function M:UpdateCastListener()
  local b = self.db.buffs
  local wanted = self:IsEnabled() and b.enabled == true and b.inCombat == true
  if wanted and not ns.Integrations:IsSafeMode() then
    Compat.HookSpellPresses(function(spellID, name) M:OnPress(spellID, name) end)
  end
  if wanted == castListener then return end
  castListener = wanted
  if wanted then
    self:OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, spellID) self:OnCast(spellID) end) -- P30-7
  else
    self:Off("UNIT_SPELLCAST_SUCCEEDED")
    casts, pressed = {}, {}
  end
end

local function stopTicker()
  if ticker then
    ticker:Cancel()
    ticker = nil
  end
end

function M:Scan()
  pending = false
  if not self:MayShow() then
    stopTicker()
    return Skills.Display:Hide()
  end
  last = self:Compute() -- hidden auras: the last list stays, less what was cast since (Logic.Settle)
  Skills.Display:Show(last)
  local wantsTicker = (tonumber(self.db.buffs.expiring) or 0) > 0
  if wantsTicker and not ticker then
    ticker = C_Timer.NewTicker(M.TICK, function() Util.SafeCallAs("skills:tick", M.Scan, M) end)
  elseif not wantsTicker then
    stopTicker()
  end
end

-- One scan a moment later, however many events come first.
function M:Schedule()
  if pending then return end
  pending = true
  C_Timer.After(M.SCAN_DELAY, function()
    if pending and M:IsEnabled() then Util.SafeCallAs("skills:scan", M.Scan, M) end
  end)
end

function M:OnEnable()
  ns.Services.Features:RegisterPath({ id = "skills.buffs", owner = self.name, labelKey = "BUFFS_TITLE",
    descKey = "BUFFS_DESC", icon = "spark", page = self.name }, M.PATH .. "buffs.enabled") -- Overview (P23-13)
  self:Rebuild()
  local schedule = function() self:Schedule() end
  self:On("UNIT_AURA", function(unit)
    if unit == "player" or (type(unit) == "string" and (unit:find("^party") or unit:find("^raid"))) then schedule() end
  end)
  for _, event in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_ENABLED",
    "PLAYER_REGEN_DISABLED", "PLAYER_UPDATE_RESTING", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_ALIVE", "PLAYER_DEAD",
    "PLAYER_UNGHOST", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "PLAYER_ENTERING_WORLD" }) do
    self:On(event, schedule)
  end
  self:On("UNIT_INVENTORY_CHANGED", function(unit) if unit == "player" then schedule() end end)
  self:On("MINIMAP_UPDATE_TRACKING", schedule) -- a tracking ability switched (P30-6)
  self:On("SPELLS_CHANGED", function() self:Rebuild() schedule() end)
  self:Listen("NESTIE_SETTINGS_CHANGED", function(path)
    if type(path) == "string" and (path:find(M.PATH, 1, true) == 1 or path == "char." .. M.PATH .. "buffs") then
      self:UpdateCastListener()
      schedule()
    end
  end)
  castListener = false
  self:UpdateCastListener()
  self:Listen("NESTIE_SAFE_MODE_CHANGED", function() self:UpdateCastListener() schedule() end)
  self:Scan()
end

function M:OnDisable()
  pending = false
  casts, pressed = {}, {}
  castListener = false -- the module's events go with it
  stopTicker()
  Skills.Display:SetEditing(false)
  Skills.Display:Hide()
end

---------------------------------------------------------------------------
-- /nestie buffs add | remove <spell or item link, or ID>   (V53: for those who cannot drag)
---------------------------------------------------------------------------

-- kind, id from a chat link (|Hspell:ID, |Hitem:ID) or a bare ID (a spell), or nil.
function Skills.ParseLink(text)
  if type(text) ~= "string" then return nil end
  local spell = text:match("|Hspell:(%d+)")
  if spell then return "spell", tonumber(spell) end
  local item = text:match("|Hitem:(%d+)")
  if item then return "item", tonumber(item) end
  local id = text:match("^%s*(%d+)%s*$")
  if id then return "spell", tonumber(id) end
  return nil
end

ns.Slash:Register("buffs", function(arg)
  local action, rest = Util.Trim(arg or ""):match("^(%S*)%s*(.-)$")
  action = action:lower()
  local kind, id = Skills.ParseLink(rest)
  if (action ~= "add" and action ~= "remove") or not kind then return Util.Print(L.BUFFS_USAGE) end
  if action == "add" then
    M:AddCustom(kind, id)
  else
    M:RemoveCustom(kind, id)
  end
  local name = (M:CustomDisplay({ kind = kind, id = id })) or L:F("ITEM_ID", { id = id })
  local key = action == "add" and "BUFFS_ADDED" or "BUFFS_REMOVED"
  Util.Print(L:F(key, { name = name }))
end, "HELP_BUFFS", "add | remove <link>")

---------------------------------------------------------------------------
-- /nestie debug buffs (V52, docs/09-TESTING.md §0 9z2)
---------------------------------------------------------------------------

ns.Slash:RegisterDebug("buffs", function()
  M:Rebuild()
  local names = {}
  for _, def in ipairs(defs) do
    local name = M:DefDisplay(def)
    names[#names + 1] = known[def.id] and name or L:F("DEBUG_BUFFS_UNKNOWN", { name = name })
  end
  Util.Print(L:F("DEBUG_BUFFS_CLASS", {
    class = ns.Services.Player:GetClass() or "?", list = #names > 0 and table_concat(names, L.LIST_COMMA) or L.DEBUG_VALUE_NONE,
  }))
  local list, partial = M:Compute()
  if partial then Util.Print(L.DEBUG_BUFFS_SECRET) end
  local now, r = GetTime(), diag.read
  Util.Print(L:F("DEBUG_BUFFS_READ", { count = r.count, combat = r.combat and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO,
    whole = r.complete and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO }))
  local c, p = diag.cast, diag.press
  Util.Print(L:F("DEBUG_BUFFS_CASTS", {
    cast = c and L:F("DEBUG_BUFFS_AGO", { what = c.spellID and tostring(c.spellID) or L.DEBUG_BUFFS_ID_HIDDEN,
      seconds = math.floor(now - c.at) }) or L.DEBUG_VALUE_NONE,
    press = p and L:F("DEBUG_BUFFS_AGO", { what = p.name or (p.spellID and (nameOf(p.spellID) or tostring(p.spellID))) or "?",
      seconds = math.floor(now - p.at) }) or L.DEBUG_VALUE_NONE,
    listening = castListener and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO,
  }))
  local parts = {}
  for _, e in ipairs(list) do
    local name = e.def and M:DefDisplay(e.def) or e.custom.name or e.key
    parts[#parts + 1] = L:F(e.count and "DEBUG_BUFFS_ENTRY_COUNT" or "DEBUG_BUFFS_ENTRY", {
      name = name, kind = L["BUFFS_KIND_" .. e.kind:upper()], reason = L["BUFFS_REASON_" .. e.reason:upper()], count = e.count,
    })
  end
  Util.Print(L:F("DEBUG_BUFFS_MISSING", { list = #parts > 0 and table_concat(parts, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
  Util.Print(L:F("DEBUG_BUFFS_STATE", {
    feature = M.db.buffs.enabled and L.TRACK_STATE_ON or L.TRACK_STATE_OFF,
    shows = M:MayShow() and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO, group = #Compat.GetGroupUnits(),
  }))
end)
