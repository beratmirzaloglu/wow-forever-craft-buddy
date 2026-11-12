-- Fishing outfit (docs/26 §12.4, Forever Fishing's "Auto Equip"), off by default: the player saves the pole, hat,
-- gloves and boots they fish in; a fishing session puts them on and its end puts back what was worn before. Buttons do
-- the same by hand. Only outside combat (the client does not change gear in combat); nothing listens while it is off.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, type, next = ipairs, type, next

local Professions = ns.Modules.Professions
local Outfit = {}
Professions.Outfit = Outfit

Outfit.SLOTS = { 16, 1, 10, 8 } -- main hand (the pole), head, hands, feet
local OWNER = "Professions.Outfit"
local listening = false

local function db() return Professions.Module.db.outfit end

-- What changes to put a set on (pure): set = { [slot] = itemID }, worn(slot) -> itemID. -> { { slot, itemID } }.
function Outfit.Changes(set, worn)
  local out = {}
  for _, slot in ipairs(Outfit.SLOTS) do
    local want = set and set[slot]
    if want and worn(slot) ~= want then out[#out + 1] = { slot = slot, itemID = want } end
  end
  return out
end

function Outfit:Save()
  local set = {}
  for _, slot in ipairs(Outfit.SLOTS) do set[slot] = Compat.GetEquippedItemID(slot) end
  db().set = set
  Util.Print(L.OUTFIT_SAVED)
end

function Outfit:HasSet()
  return type(db().set) == "table" and next(db().set) ~= nil
end

local function wear(set)
  if Compat.InCombat() then return false end
  for _, c in ipairs(Outfit.Changes(set, Compat.GetEquippedItemID)) do Compat.EquipItem(c.itemID) end
  return true
end

-- Puts the fishing outfit on, remembering what was worn.
function Outfit:PutOn()
  if not self:HasSet() or db().before then return false end
  local before = {}
  for _, slot in ipairs(Outfit.SLOTS) do before[slot] = Compat.GetEquippedItemID(slot) end
  if wear(db().set) then db().before = before end
  return true
end

-- Puts back what was worn before the outfit.
function Outfit:TakeOff()
  local before = db().before
  if not before then return false end
  if wear(before) then db().before = nil end
  return true
end

function Outfit:IsWearing() return db().before ~= nil end

local function onSession()
  local s = Professions.Sessions:Get()
  if s and s.kind == "fishing" then Outfit:PutOn() elseif not s then Outfit:TakeOff() end
end

function Outfit:Refresh()
  local m = Professions.Module
  local on = m.enabled and db().enabled == true and not ns.Integrations:IsSafeMode()
  if on and not listening then
    listening = true
    ns.Bus:Listen(Professions.Sessions.MESSAGE, function() Util.SafeCallAs("professions:outfit", onSession) end, OWNER)
  elseif not on and listening then
    listening = false
    ns.Bus:UnlistenAll(OWNER)
  end
end
