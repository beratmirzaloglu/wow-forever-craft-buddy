-- Gathering sessions (docs/24-FEATURE-PROFESSIONS.md §Toplama oturumu): a timer with the catches,
-- the items and their worth, for fishing, mining, herbalism, skinning or all loot. The session lives
-- in CraftBuddyCharDB (modules.Professions.session), so it goes on after /reload and logging out; a
-- stopped one goes to the history.
--
-- Counting: a loot window that opens (LOOT_READY, else LOOT_OPENED) gets its source
-- (Logic.SourceOf: a fishing catch, the last gathering cast, or other). When the session counts that
-- source its item slots are noted, and each slot counts once it is taken (LOOT_SLOT_CLEARED): an
-- item left in the window for full bags is not counted. The window's money is GetMoney's change
-- until LOOT_CLOSED. Fishing casts count on their channel.
--
-- An opened container (user request 2026-11-21: "what comes out of a trunk, its worth there"): while the session holds
-- containers (Data/Containers.lua: trunks, crates, bloated fish; else an item whose tooltip says it opens), a loot
-- window it would not count is held aside; a
-- moment after it closes, a held container one fewer in the bags means it was opened: what was taken from it and its
-- money join the session and the container leaves it (in an "all" session, whose windows count anyway, only the
-- container leaves). Until then an unopened container is worth what it holds on average (PriceOf).
--
-- Only a running session listens to loot and casts; with "start on the first cast" on and no
-- session, only the fishing channel is heard. Every change sends CRAFTBUDDY_SESSION_CHANGED.
--
-- Stopping by itself (P36, sessions.autoStop, on): while a fishing session exists (running or paused) the main
-- hand is watched (PLAYER_EQUIPMENT_CHANGED for its slot only). A weapon that is not a fishing pole there ends
-- the session (Logic.WeaponEndsSession); the stopped session stays as Sessions:Finished() for
-- Logic.SESSION_LINGER seconds, so the window shows its result, then goes. A new session, a stop by hand or the
-- window's × ends that at once.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, pairs, type = ipairs, pairs, type

local Professions = ns.Modules.Professions
local Logic = Professions.Logic

local Sessions = {}
Professions.Sessions = Sessions

local OWNER = "Professions.Sessions"
local HAND_OWNER = "Professions.Sessions.hand"
Sessions.MESSAGE = "CRAFTBUDDY_SESSION_CHANGED"

local listening -- nil, "session" (loot and casts) or "autostart" (the fishing channel only)
local gather -- { kind, at }: the last gathering cast (GetTime)
local lootOpen = false -- a loot window is open (LOOT_READY and LOOT_OPENED both say so)
local window -- the open loot window a session counts: { slots = { [index] = { itemID, count } }, money, caught,
  -- containers = { [itemID] = count in the bags } (one may be opening), held (counted only if one was), taken }
Sessions.OPEN_CHECK = 1 -- seconds after a loot window closes before the bags are looked at for an opened container
local gatherNames -- spell name -> session kind, from Data.Professions (built on first use)
local watchingHand = false -- the main hand, for the weapon that ends a fishing session
local finished -- { record }: the session that stopped by itself, shown for Logic.SESSION_LINGER seconds

local function M() return Professions.Module end
local function db() return Professions.Module.db end

local function changed()
  ns.Bus:Send(Sessions.MESSAGE)
end

function Sessions:Get()
  return M().charDb.session
end

function Sessions:IsRunning()
  local s = self:Get()
  return s ~= nil and not Logic.IsPaused(s)
end

-- The history record of the session that stopped by itself a moment ago (the window still shows it), or nil.
function Sessions:Finished()
  return finished and finished.record
end

-- The window's ×: the finished session goes now.
function Sessions:Dismiss()
  if not finished then return end
  finished = nil
  changed()
end

-- copper, from of one item at the price setting.
function Sessions:PriceOf(itemID)
  local Prices, source = ns.Services.Prices, db().sessions.price
  local value, from = Prices:Value(itemID, source)
  -- a trunk or a crate: what it holds on average, unless its own price says more (user report 2026-11-21: a trunk
  -- showed its 2 copper vendor price)
  local estimate = Prices:ContainerValue(itemID, source)
  if estimate and estimate > (value or 0) then return estimate, "estimate" end
  return value, from
end

-- The session's (or a history record's) items valued at today's prices, and the total.
function Sessions:Valued(s)
  return Logic.Valued(s.items, s.money, function(itemID) return self:PriceOf(itemID) end)
end

---------------------------------------------------------------------------
-- Counting
---------------------------------------------------------------------------

local function gatherKind(spellID)
  if not gatherNames then
    gatherNames = {}
    for kind, key in pairs(Logic.KIND_PROFESSION) do
      local prof = ns.Data.ProfessionByKey[key]
      local name = kind ~= "fishing" and prof and Compat.GetSpellName(prof.spell)
      if name then gatherNames[name] = kind end
    end
  end
  local name = spellID and Compat.GetSpellName(spellID)
  return name and gatherNames[name]
end

local function onChannelStart(_, _, spellID)
  if not Professions.Fishing:IsFishingCast(spellID) then return end
  local s = Sessions:Get()
  if not s and db().sessions.autoStart then
    Sessions:Start("fishing")
    s = Sessions:Get()
  end
  if s and not Logic.IsPaused(s) and Logic.CountsCasts(s.kind) then
    s.casts = (s.casts or 0) + 1
    changed()
  end
end

local function onLootOpen()
  local s = Sessions:Get()
  if lootOpen or not s or Logic.IsPaused(s) then return end
  lootOpen = true
  local source = Logic.SourceOf({ fishing = Compat.IsFishingLoot(), gather = gather, now = GetTime() })
  gather = nil
  local containers = source == "other" and Sessions.HeldContainers(s) or nil
  if not Logic.Counts(s.kind, source) then
    -- maybe a container of the session being opened: held aside until the bags tell
    window = containers and { slots = Compat.GetLootItems(), money = Compat.GetMoney(), caught = false,
      containers = containers, held = true, taken = {} } or nil
    return
  end
  window = { slots = Compat.GetLootItems(), money = Compat.GetMoney(), caught = false, containers = containers }
end

-- Whether an item is a container: in Data/Containers.lua, else (Forever's own trunks) its tooltip says it opens.
local openable = {} -- itemID -> true | false, once the client knew
function Sessions.IsContainer(itemID)
  if ns.Data.Containers and ns.Data.Containers[itemID] then return true end
  if openable[itemID] == nil then openable[itemID] = Compat.IsItemOpenable(itemID) end
  return openable[itemID] == true
end

-- The containers the session holds, with how many of each the bags have now; nil when none.
function Sessions.HeldContainers(s)
  local out
  for itemID, count in pairs(s.items or {}) do
    if count > 0 and Sessions.IsContainer(itemID) then
      out = out or {}
      out[itemID] = Compat.GetItemCount(itemID)
    end
  end
  return out
end

-- A moment after a window closed: the container one fewer in the bags was opened.
local function checkOpened(w)
  local s = Sessions:Get()
  if not s then return end
  local opened
  for itemID, before in pairs(w.containers) do
    if Compat.GetItemCount(itemID) < before then opened = itemID break end
  end
  if not opened then return end
  local n = (s.items[opened] or 0) - 1
  s.items[opened] = n > 0 and n or nil
  s.opened = (s.opened or 0) + 1
  if w.held then
    for _, t in ipairs(w.taken) do Logic.AddItem(s, t.itemID, t.count) end
    s.money = (s.money or 0) + (w.takenMoney or 0)
  end
  changed()
end

-- A gathering cast. The client may tell it after the loot window opened (V85): a window not
-- counted yet is looked at again.
local function onCastDone(_, _, spellID)
  local kind = gatherKind(spellID)
  if not kind then return end
  gather = { kind = kind, at = GetTime() }
  if lootOpen and not window then
    lootOpen = false
    onLootOpen()
  end
end

local function onSlotCleared(index)
  local s = Sessions:Get()
  local slot = window and window.slots[index]
  if not (s and slot) then return end
  window.slots[index] = nil
  if window.held then -- a container's, maybe: counted once the bags say it was opened
    window.taken[#window.taken + 1] = slot
    return
  end
  Logic.AddItem(s, slot.itemID, slot.count)
  Sessions.lastCatch = { itemID = slot.itemID, at = GetTime() } -- the session card lights its tile up (catch recap)
  if not window.caught then
    window.caught = true
    s.catches = (s.catches or 0) + 1
  end
  changed()
end

local function onLootClosed()
  local s, w = Sessions:Get(), window
  window, lootOpen = nil, false
  if not (s and w) then return end
  local now = Compat.GetMoney()
  if w.containers then C_Timer.After(Sessions.OPEN_CHECK, function() Util.SafeCallAs("professions:sessionOpen", checkOpened, w) end) end
  if w.held then
    w.takenMoney = (w.money and now and now > w.money) and (now - w.money) or 0
    return
  end
  if w.money and now and now > w.money then
    s.money = (s.money or 0) + (now - w.money)
    if not w.caught then s.catches = (s.catches or 0) + 1 end
    changed()
  end
end

-- The main hand changed: a weapon there (not a fishing pole) ends a fishing session.
local function onEquipment(slot)
  if slot ~= Compat.MAIN_HAND then return end
  local s = Sessions:Get()
  if not s or db().sessions.autoStop == false then return end
  local itemID = Compat.GetEquippedItemID(Compat.MAIN_HAND)
  if not itemID then return end
  local _, classID, subClassID = Compat.GetItemType(itemID)
  if Logic.WeaponEndsSession(s.kind, classID, subClassID) then Sessions:Stop(false, true) end
end

local function watchHand(on)
  if on and not watchingHand then
    watchingHand = ns.Events:On("PLAYER_EQUIPMENT_CHANGED", onEquipment, HAND_OWNER) and true or false
  elseif not on and watchingHand then
    watchingHand = false
    ns.Events:OffAll(HAND_OWNER)
  end
end

local function quiet()
  if not listening then return end
  listening = nil
  window, gather, lootOpen = nil, nil, false
  ns.Events:OffAll(OWNER)
end

local function listen(how)
  if listening == how then return end
  quiet()
  listening = how
  local Events = ns.Events
  Events:OnUnit("UNIT_SPELLCAST_CHANNEL_START", "player", onChannelStart, OWNER)
  if how ~= "session" then return end
  Events:OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", onCastDone, OWNER)
  Events:On("LOOT_READY", onLootOpen, OWNER) -- V46: LOOT_READY comes first; either opens the window once
  Events:On("LOOT_OPENED", onLootOpen, OWNER)
  Events:On("LOOT_SLOT_CLEARED", onSlotCleared, OWNER)
  Events:On("LOOT_CLOSED", onLootClosed, OWNER)
end

-- Listens as much as the session and the settings need.
function Sessions:Refresh()
  local m = M()
  if not m:IsEnabled() or ns.Integrations:IsSafeMode() then
    quiet()
    watchHand(false)
    return
  end
  local s = self:Get()
  watchHand(s ~= nil and s.kind == "fishing" and db().sessions.autoStop ~= false)
  if self:IsRunning() then
    listen("session")
  elseif not self:Get() and db().sessions.autoStart then
    listen("autostart")
  else
    quiet()
  end
end

-- The module went off: nothing listens; the session stays saved.
function Sessions:Quiet()
  quiet()
  watchHand(false)
  finished = nil
end

---------------------------------------------------------------------------
-- Start, pause, stop
---------------------------------------------------------------------------

function Sessions:Start(kind)
  if not Logic.IsKind(kind) then return false end
  if self:Get() then self:Stop(true) end
  finished = nil
  local session = Logic.NewSession(kind, Compat.Epoch())
  session.skillStart = M():KindSkill(kind) -- the skill gained shows against this
  session.zone = (Compat.GetZoneNames()) -- the Analysis tab's places (C4-1)
  M().charDb.session = session
  if db().sessions.kind ~= kind then ns.DB:Set(M().PATH .. "sessions.kind", kind) end
  Util.Print(L:F("SESSION_STARTED", { kind = M():KindName(kind) }))
  self:Refresh()
  changed()
  return true
end

function Sessions:TogglePause()
  local s = self:Get()
  if not s then
    Util.Print(L.SESSION_NONE)
    return
  end
  if Logic.IsPaused(s) then
    Logic.Resume(s, Compat.Epoch())
    Util.Print(L.SESSION_RESUMED)
  else
    Logic.Pause(s, Compat.Epoch())
    Util.Print(L.SESSION_PAUSED)
  end
  self:Refresh()
  changed()
end

-- Ends the session; a worthwhile one goes to the history with its worth now. quietly: no chat line
-- (a new session takes its place). byItself: a weapon went on (P36): the chat says so and the window keeps the
-- result for Logic.SESSION_LINGER seconds.
function Sessions:Stop(quietly, byItself)
  local s = self:Get()
  finished = nil
  if not s then
    if not quietly then Util.Print(L.SESSION_NONE) end
    return nil
  end
  local now = Compat.Epoch()
  M().charDb.session = nil
  local record
  if Logic.ShouldKeep(s, now) then
    local _, total = self:Valued(s)
    record = Logic.Record(s, now, total, (M():KindSkill(s.kind)))
    Logic.PushHistory(M().charDb.history, record, Logic.HISTORY_MAX)
  end
  if record and byItself then
    local mine = { record = record }
    finished = mine
    C_Timer.After(Logic.SESSION_LINGER, function()
      if finished ~= mine then return end -- a new session, a stop by hand or × came first
      finished = nil
      changed()
    end)
  end
  if not quietly then
    if record then
      Util.Print(L:F(byItself and "SESSION_STOPPED_WEAPON" or "SESSION_STOPPED", {
        kind = M():KindName(s.kind), time = Logic.Clock(record.duration),
        items = L:P("SESSION_ITEMS", Logic.ItemCount(record.items)), value = Compat.CoinText(record.value),
      }))
    else
      Util.Print(byItself and L.SESSION_STOPPED_WEAPON_EMPTY or L.SESSION_STOPPED_EMPTY)
    end
  end
  self:Refresh()
  changed()
  return record
end

-- The key binding: stops a session, or starts one of the last kind.
function Sessions:Toggle()
  if self:Get() then
    self:Stop()
  else
    self:Start(db().sessions.kind)
  end
end

function Sessions:ClearHistory()
  local history = M().charDb.history
  for i = #history, 1, -1 do history[i] = nil end
  changed()
end

function Sessions:PrintStatus()
  local s = self:Get()
  if not s then
    Util.Print(L.SESSION_NONE)
    return
  end
  local _, total = self:Valued(s)
  Util.Print(L:F(Logic.IsPaused(s) and "SESSION_STATUS_PAUSED" or "SESSION_STATUS", {
    kind = M():KindName(s.kind), time = Logic.Clock(Logic.Elapsed(s, Compat.Epoch())),
    items = L:P("SESSION_ITEMS", Logic.ItemCount(s.items)), value = Compat.CoinText(total),
  }))
end
