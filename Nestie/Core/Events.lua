-- WoW event dispatcher: one hidden frame, one OnEvent, event name -> listener list.
-- Listeners belong to an owner (module, service, string) so they can be removed in bulk.
--
--   ns.Events:On("PLAYER_LEVEL_UP", fn, owner)        -> true, or false if the client lacks the event
--   ns.Events:OnUnit("UNIT_AURA", "player", fn, owner)
--   ns.Events:Off("PLAYER_LEVEL_UP", owner)
--   ns.Events:OffAll(owner)
local ADDON_NAME, ns = ...

local Util = ns.Util
local pairs, ipairs, type, tostring, pcall, unpack = pairs, ipairs, type, tostring, pcall, unpack

---------------------------------------------------------------------------
-- Listener registry, shared with Bus.lua
---------------------------------------------------------------------------

local function ownerName(owner)
  if type(owner) == "string" then return owner end
  if type(owner) == "table" and type(owner.name) == "string" then return owner.name end
  return "anonymous"
end

local Registry = {}
Registry.__index = Registry

-- kind prefixes error sources ("event", "message"); onChange(name) runs after a list changes.
local function NewRegistry(kind, onChange)
  return setmetatable({ kind = kind, lists = {}, onChange = onChange }, Registry)
end

-- Lists are copy-on-write so a dispatch in progress is never disturbed by Add/Remove.
function Registry:Add(name, fn, owner, unit)
  owner = owner or fn
  local entry = {
    fn = fn,
    owner = owner,
    unit = unit,
    active = true,
    source = self.kind .. ":" .. name .. ":" .. ownerName(owner),
  }
  local old = self.lists[name]
  local list = {}
  if old then
    for i = 1, #old do list[i] = old[i] end
  end
  list[#list + 1] = entry
  self.lists[name] = list
  if self.onChange and not self.onChange(name) then
    self:Remove(name, owner)
    return nil
  end
  return entry
end

-- Removes the listeners of `name` that match `owner` (the owner, or the function itself).
function Registry:Remove(name, owner)
  local old = self.lists[name]
  if not old then return end
  local list, changed = {}, false
  for i = 1, #old do
    local e = old[i]
    if e.owner == owner or e.fn == owner then
      e.active = false
      changed = true
    else
      list[#list + 1] = e
    end
  end
  if not changed then return end
  self.lists[name] = (#list > 0) and list or nil
  if self.onChange then self.onChange(name) end
end

function Registry:RemoveOwner(owner)
  local names = {}
  for name in pairs(self.lists) do names[#names + 1] = name end
  for _, name in ipairs(names) do self:Remove(name, owner) end
end

function Registry:Has(name)
  return self.lists[name] ~= nil
end

function Registry:Dispatch(name, ...)
  local list = self.lists[name]
  if not list then return end
  local arg1 = ...
  for i = 1, #list do
    local e = list[i]
    if e.active and (e.unit == nil or e.unit == arg1) then
      Util.SafeCallAs(e.source, e.fn, ...)
    end
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local Events = {}
ns.Events = Events
Events.NewRegistry = NewRegistry

local frame = CreateFrame("Frame")
local registry

-- (Re)registers `event` on the frame to match its listeners. Returns false when the client
-- rejects the event name (it does not exist in this build). Forever errors on unregistering an
-- event it does not know as well (TRADE_SKILL_UPDATE, 3.4.2 user report), so that is protected too:
-- unprotected, it threw out of On() for such an event and out of every later OffAll of its owner.
local function sync(event)
  local list = registry.lists[event]
  pcall(frame.UnregisterEvent, frame, event)
  if not list then return true end

  local units, unitCount, allUnit = {}, 0, true
  for _, e in ipairs(list) do
    if e.unit then
      if not units[e.unit] then
        units[e.unit] = true
        unitCount = unitCount + 1
      end
    else
      allUnit = false
    end
  end

  if allUnit and unitCount <= 2 and frame.RegisterUnitEvent then
    local unitList = {}
    for u in pairs(units) do unitList[#unitList + 1] = u end
    return (pcall(frame.RegisterUnitEvent, frame, event, unpack(unitList)))
  end
  return (pcall(frame.RegisterEvent, frame, event))
end

registry = NewRegistry("event", sync)

frame:SetScript("OnEvent", function(_, event, ...)
  registry:Dispatch(event, ...)
end)

function Events:On(event, fn, owner)
  return registry:Add(event, fn, owner) ~= nil
end

function Events:OnUnit(event, unit, fn, owner)
  return registry:Add(event, fn, owner, unit) ~= nil
end

function Events:Off(event, owner)
  registry:Remove(event, owner)
end

function Events:OffAll(owner)
  registry:RemoveOwner(owner)
end

function Events:Has(event)
  return registry:Has(event)
end
