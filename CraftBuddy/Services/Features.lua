-- Features registry (25 §5.1, ADR-047): the switch of every feature, registered by the module that owns
-- it, for Overview's feature tiles (UI/Shell/HomePage.lua), Settings → Features (its "recommended", Data/Presets.lua)
-- and the search. The value stays in the module's DB path.
--
--   ns.Services.Features:Register({
--     id = "conveniences.repair", owner = "Conveniences", order = 10,
--     labelKey = "CONV_REPAIR_TITLE", descKey = "CONV_REPAIR_DESC", icon = "hammer",
--     page = "Conveniences",                 -- where the feature is set up
--     get = fn() -> bool, set = fn(bool),
--     listed = false,                        -- optional: not a switch in Settings → Features or the welcome's
--   })                                       --   list (its own page has it); "Turn everything off" still reaches it
--   Features:List() (in the sidebar's order, then order) · Get(id) · IsOn(id) · Set(id, on) · Count()
--   Features:Apply(ids)                      -- switches these on (a preset); unknown ids are skipped
--   Features:UnregisterOwner(owner)         -- ModuleManager, when a module is switched off
--
-- CRAFTBUDDY_FEATURES_CHANGED tells the pages when the list changes.
local ADDON_NAME, ns = ...

local Util = ns.Util
local ipairs, type, table_sort = ipairs, type, table.sort

local Features = {}
ns.Services.Features = Features

local defs, ids = {}, {}

local function changed()
  ns.Bus:Send("CRAFTBUDDY_FEATURES_CHANGED")
end

function Features:Register(def)
  assert(type(def) == "table" and type(def.id) == "string", "Features:Register needs an id")
  if not defs[def.id] then ids[#ids + 1] = def.id end
  def.order = def.order or 100
  defs[def.id] = def
  changed()
end

function Features:UnregisterOwner(owner)
  local gone = false
  for i = #ids, 1, -1 do
    if defs[ids[i]].owner == owner then
      defs[ids[i]] = nil
      table.remove(ids, i)
      gone = true
    end
  end
  if gone then changed() end
end

function Features:Get(id)
  return defs[id]
end

-- Where a module sits in the sidebar: its group, then its order.
local function sidebarRank(m)
  local MM = ns.ModuleManager
  local groupRank = {}
  for i, id in ipairs(MM.GROUP_ORDER) do groupRank[id] = i end
  return (groupRank[m.group] or 99) * 1000 + m.order
end

-- Every feature: in its module's sidebar place, then its own order.
function Features:List()
  local list = {}
  for i, id in ipairs(ids) do list[i] = defs[id] end
  local MM = ns.ModuleManager
  local function rank(def)
    local m = def.owner and MM:Get(def.owner)
    return m and sidebarRank(m) or math.huge
  end
  table_sort(list, function(a, b)
    local ra, rb = rank(a), rank(b)
    if ra ~= rb then return ra < rb end
    if a.order ~= b.order then return a.order < b.order end
    return a.id < b.id
  end)
  return list
end

function Features:IsOn(id)
  local def = defs[id]
  if not (def and def.get) then return false end
  local ok, on = Util.SafeCallAs("features:" .. id, def.get)
  return ok and on == true
end

function Features:Set(id, on)
  local def = defs[id]
  if not (def and def.set) then return false end
  return (Util.SafeCallAs("features:" .. id, def.set, on == true))
end

-- on, total
function Features:Count()
  local on = 0
  for _, id in ipairs(ids) do
    if self:IsOn(id) then on = on + 1 end
  end
  return on, #ids
end

-- A feature whose switch is one DB path (true = on; defaultOn: anything but false is on).
function Features:RegisterPath(def, path, defaultOn)
  def.get = def.get or function() -- a def may read its own way (a switch whose default follows a profession)
    local v = ns.DB:Get(path)
    if defaultOn then return v ~= false end
    return v == true
  end
  def.set = function(on) ns.DB:Set(path, on) end
  self:Register(def)
end

-- Switches every listed feature on; returns how many there were to switch.
function Features:Apply(list)
  local done = 0
  for _, id in ipairs(list or {}) do
    if defs[id] and self:Set(id, true) then done = done + 1 end
  end
  return done
end
