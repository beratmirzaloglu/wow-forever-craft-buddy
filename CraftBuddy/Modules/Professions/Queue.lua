-- Craft queue (docs/26 §10.4, §11 #4, C3-4): a plain list of crafts waiting, account-wide (CraftBuddyDB.queue). Not
-- TSM: no groups, no rules. Anything adds to it (the guide's step, a profit row); the trade window panel and the
-- Queue tab craft the next row with one click, the client crafting all of its count (C_TradeSkillUI.CraftRecipe).
-- A row counts down as the casts succeed and leaves at zero.
--
--   Queue:Add(spell, count, line, name) · Remove(index) · Clear(line) · List(line) · Next(line) · Queued(spell)
--   Queue:CraftNext(line)   -- from a click only (the client wants a hardware event)
--
-- CRAFTBUDDY_QUEUE_CHANGED after any change. Casts are heard only from a click until a while after the last one.
local ADDON_NAME, ns = ...

local Compat, Util, Events, Bus = ns.Compat, ns.Util, ns.Events, ns.Bus
local ipairs, type, tonumber, table_remove = ipairs, type, tonumber, table.remove

local Professions = ns.Modules.Professions
local Queue = {}
Professions.Queue = Queue

Queue.MESSAGE = "CRAFTBUDDY_QUEUE_CHANGED"
Queue.LISTEN = 30 -- seconds the casts are heard after a click or a cast
local OWNER = "Professions.Queue"
local listenUntil = 0
local timerRunning = false

local function list()
  local q = ns.DB:Get("queue")
  return type(q) == "table" and q or {}
end

local function changed()
  Bus:Send(Queue.MESSAGE)
end

function Queue:List(line)
  local out = {}
  for i, e in ipairs(list()) do
    if line == nil or e.line == line then out[#out + 1] = { index = i, entry = e } end
  end
  return out
end

function Queue:Count(line)
  return #self:List(line)
end

-- How many crafts of a recipe wait in the queue (0 when none).
function Queue:Queued(spell)
  for _, e in ipairs(list()) do
    if e.spell == spell then return e.count end
  end
  return 0
end

function Queue:Add(spell, count, line, name)
  count = math.max(1, math.floor(tonumber(count) or 1))
  local q = list()
  for _, e in ipairs(q) do
    if e.spell == spell then
      e.count = e.count + count
      changed()
      return e
    end
  end
  local e = { spell = spell, count = count, line = line, name = name }
  q[#q + 1] = e
  changed()
  return e
end

function Queue:Remove(index)
  if table_remove(list(), index) then changed() end
end

function Queue:Clear(line)
  local q = list()
  for i = #q, 1, -1 do
    if line == nil or q[i].line == line then table_remove(q, i) end
  end
  changed()
end

function Queue:Next(line)
  for _, e in ipairs(list()) do
    if line == nil or e.line == line then return e end
  end
end

-- The queued row a cast is for: the same spell ID, else the same name (the recipe's spell or its product). The name
-- is a fallback for a client whose cast reports another ID than the recipe crafted (2026-11-16 user report: the count
-- did not go down while crafting).
local function rowFor(q, spellID)
  for i, e in ipairs(q) do
    if e.spell == spellID then return i, e end
  end
  local name = Compat.GetSpellName(spellID)
  if not name then return nil end
  for i, e in ipairs(q) do
    if e.name == name or Compat.GetSpellName(e.spell) == name then return i, e end
  end
end

-- One success of a queued recipe: its count goes down; at zero the row leaves.
function Queue:Crafted(spellID)
  local q = list()
  local i, e = rowFor(q, spellID)
  if not e then return false end
  e.count = e.count - 1
  if e.count <= 0 then table_remove(q, i) end
  changed()
  return true
end

local function stopListening()
  Events:OffAll(OWNER)
end

local function onCast(_, _, spellID)
  if Compat.IsSecret(spellID) then return end
  if Queue:Crafted(spellID) then listenUntil = GetTime() + Queue.LISTEN end
end

local function listen()
  listenUntil = GetTime() + Queue.LISTEN
  if timerRunning then return end -- already listening: a second listener would count each cast twice
  timerRunning = true
  Events:OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", onCast, OWNER)
  local function check()
    if GetTime() >= listenUntil then
      timerRunning = false
      stopListening()
    else
      C_Timer.After(Queue.LISTEN / 3, check)
    end
  end
  C_Timer.After(Queue.LISTEN / 3, check)
end

-- Crafts the next row of a line: the client makes all of its count. true, or false and why ("empty", the client's
-- error).
function Queue:CraftNext(line)
  local e = self:Next(line)
  if not e then return false, "empty" end
  listen()
  return Compat.CraftRecipe(e.spell, e.count)
end
