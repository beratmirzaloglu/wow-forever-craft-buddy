-- Craft queue (docs/26 §10.4, §11 #4, C3-4): a plain list of crafts waiting, account-wide (CraftBuddyDB.queue). Not
-- TSM: no groups, no rules. Anything adds to it (the guide's step, a profit row); the trade window panel and the
-- Queue tab craft the next row with one click, the client crafting all of its count (C_TradeSkillUI.CraftRecipe).
-- A row counts down as the casts succeed and leaves at zero.
--
--   Queue:Add(spell, count, line, name) · Remove(index) · Clear(line) · List(line) · Next(line) · Queued(spell)
--   Queue:Move(line, from, to)   -- a row to another place among its line's rows (the Queue tab's drag and drop)
--   Queue:SetCount(index, n)     -- a row's count, typed in the Queue tab
--   Queue:CraftNext(line) · Craft(spell, count, line)   -- from a click only (the client wants a hardware event);
--     on Enchanting it picks the recipe in the window instead (Queue.Picks), the Enchant press casts it
--   Queue:IsCrafting(spell) · Stop()               -- a Craft button turns Stop while its recipe is being made
--
-- CRAFTBUDDY_QUEUE_CHANGED after any change. Casts are heard only from a click until a while after the last one.
local ADDON_NAME, ns = ...

local Compat, Util, Events, Bus = ns.Compat, ns.Util, ns.Events, ns.Bus
local ipairs, type, tonumber, table_remove, table_insert = ipairs, type, tonumber, table.remove, table.insert
local math_max, math_min, math_floor = math.max, math.min, math.floor

local Professions = ns.Modules.Professions
local Queue = {}
Professions.Queue = Queue

Queue.MESSAGE = "CRAFTBUDDY_QUEUE_CHANGED"
Queue.LISTEN = 30 -- seconds the casts are heard after a click or a cast
local OWNER = "Professions.Queue"
local listenUntil = 0
local timerRunning = false
local crafting -- { spell, left, started }: the recipe a Craft click is making, until its count is done or it stops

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

-- Moves a line's row from its place `from` to `to`, both counted among that line's rows (Queue:List(line)); the
-- other lines' rows keep their places in the account-wide list. The order is the crafting order (Next, CraftNext).
-- true when something moved.
function Queue:Move(line, from, to)
  local q = list()
  local slots = {}
  for i, e in ipairs(q) do
    if line == nil or e.line == line then slots[#slots + 1] = i end
  end
  from = tonumber(from)
  if not (from and slots[from]) then return false end
  to = math_max(1, math_min(#slots, math_floor(tonumber(to) or from)))
  if to == from then return false end
  local rows = {}
  for k, i in ipairs(slots) do rows[k] = q[i] end
  table_insert(rows, to, table_remove(rows, from))
  for k, i in ipairs(slots) do q[i] = rows[k] end
  changed()
  return true
end

-- A row's count (index in the whole list), at least one. true when it changed.
function Queue:SetCount(index, n)
  local e = list()[index]
  n = math_floor(tonumber(n) or 0)
  if not e or n < 1 or n == e.count then return false end
  e.count = n
  changed()
  return true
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

-- Whether a cast is of a recipe: the same ID, else the same name (as rowFor).
local function sameRecipe(spellID, recipe)
  if spellID == recipe then return true end
  local name = Compat.GetSpellName(spellID)
  return name ~= nil and name == Compat.GetSpellName(recipe)
end

local function doneCrafting()
  if not crafting then return end
  crafting = nil
  changed()
end

local function onCast(_, _, spellID)
  if Compat.IsSecret(spellID) then return end
  if crafting and sameRecipe(spellID, crafting.spell) then
    crafting.started = true
    crafting.left = crafting.left - 1
    listenUntil = GetTime() + Queue.LISTEN
    if crafting.left <= 0 then crafting = nil end
    if not Queue:Crafted(spellID) then changed() end -- the buttons follow (Crafted tells when a row counted down)
    return
  end
  if Queue:Crafted(spellID) then listenUntil = GetTime() + Queue.LISTEN end
end

-- The making stopped: moved, interrupted, the window closed (a failed cast of another spell is not ours).
local function onStop(_, _, spellID)
  if Compat.IsSecret(spellID) then return end
  if crafting and (spellID == nil or sameRecipe(spellID, crafting.spell)) then doneCrafting() end
end

local function listen()
  listenUntil = GetTime() + Queue.LISTEN
  if timerRunning then return end -- already listening: a second listener would count each cast twice
  timerRunning = true
  Events:OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", onCast, OWNER)
  Events:OnUnit("UNIT_SPELLCAST_INTERRUPTED", "player", onStop, OWNER)
  Events:OnUnit("UNIT_SPELLCAST_FAILED", "player", onStop, OWNER)
  Events:On("TRADE_SKILL_CLOSE", function() doneCrafting() end, OWNER)
  local function check()
    if GetTime() >= listenUntil then
      timerRunning = false
      stopListening()
      doneCrafting()
    else
      C_Timer.After(Queue.LISTEN / 3, check)
    end
  end
  C_Timer.After(Queue.LISTEN / 3, check)
end

-- Casts are heard for a while from now (a queued row counts down as they succeed): the Enchant press calls it too.
function Queue:Listen() listen() end

Queue.ENCHANTING = 333
-- Whether a Craft click picks the recipe in the profession window instead of casting it (line nil: the open window's):
-- Enchanting. An enchant cast without a target does nothing (user report 2026-12-01: the queue's Craft button did
-- nothing on Enchanting while Enchant · E worked); the Enchant press casts the picked recipe on the window's target slot.
function Queue.Picks(line)
  return (line or Compat.GetTradeSkillLine()) == Queue.ENCHANTING
end

-- Crafts a recipe `count` times from a click (the guide's Craft button): a queued row of it counts down as the casts
-- succeed. On Enchanting (Queue.Picks) the recipe is picked in the profession window instead (Guide.Open), and each
-- Enchant press that casts it counts its row down. true, or false and the client's error.
function Queue:Craft(spell, count, line)
  count = math_max(1, math_floor(tonumber(count) or 1))
  listen()
  if Queue.Picks(line) then
    Professions.Guide.Open({ spell = spell })
    return true
  end
  local ok, why = Compat.CraftRecipe(spell, count)
  if ok then
    crafting = { spell = spell, left = count, started = false }
    changed()
  end
  return ok, why
end

-- Whether a Craft click is making this recipe now (spell nil: any). Before its first cast succeeds the click counts;
-- after it, the client's word when it gives one (it repeats the recipe).
function Queue:IsCrafting(spell)
  if not crafting or (spell ~= nil and crafting.spell ~= spell) then return false end
  return not crafting.started or Compat.IsRecipeRepeating() ~= false
end

-- Stops the making after the cast going on (the client's StopRecipeRepeat). true, or false and why.
function Queue:Stop()
  local ok, why = Compat.StopCrafting()
  doneCrafting()
  return ok, why
end

-- Crafts the next row of a line: the client makes all of its count. true, or false and why ("empty", the client's
-- error).
function Queue:CraftNext(line)
  local e = self:Next(line)
  if not e then return false, "empty" end
  return self:Craft(e.spell, e.count, e.line)
end
