-- Reminders registry (25 §5.2, ADR-047): every reminder CraftBuddy can show, registered by the module that
-- shows it, for the Reminders page (UI/Shell/RemindersPage.lua), the links on module pages and the
-- toast's right-click menu. The setting itself stays in the module's DB path; the registry only reads
-- and writes it through get / set.
--
--   ns.Services.Reminders:Register({
--     id = "conveniences.food", owner = "Conveniences", section = "items", order = 10,
--     labelKey = "CONV_FOOD_TITLE", descKey = "CONV_FOOD_DESC" | desc = fn,
--     icon = "food",                       -- a Theme glyph or a game icon
--     channel = "toast",                   -- "toast" | "screen" | "chat": where it shows (a badge)
--     get = fn() -> bool, set = fn(bool),
--     rows = { <SettingRows row>, … },     -- under it while it is on
--     page = "Conveniences",               -- the page that links here (optional)
--   })
--   Reminders:List() -- in section order, then order · Reminders:Get(id) · IsOn(id) · Set(id, on)
--   Reminders:UnregisterOwner(owner)       -- ModuleManager, when a module is switched off
--
-- CRAFTBUDDY_REMINDERS_CHANGED tells the page when the list changes. Toasts use one duration for all,
-- settings.toast.duration (it was modules.Services.reminders.duration until 2.0; DB schema 2 copies it, ADR-049).
local ADDON_NAME, ns = ...

local Util = ns.Util
local ipairs, type, tonumber, table_sort = ipairs, type, tonumber, table.sort

local Reminders = {}
ns.Services.Reminders = Reminders

-- Sections in page order: { id, titleKey }.
Reminders.SECTIONS = {
  { id = "items", titleKey = "REMINDERS_SECTION_ITEMS" },
  { id = "professions", titleKey = "REMINDERS_SECTION_PROFESSIONS" },
}
Reminders.DURATION = { min = 5, max = 30, step = 1, default = 12 }

local defs, ids = {}, {} -- id -> def; ids in registration order
local sectionRank = {}
for i, s in ipairs(Reminders.SECTIONS) do sectionRank[s.id] = i end

local function changed()
  ns.Bus:Send("CRAFTBUDDY_REMINDERS_CHANGED")
end

function Reminders:Register(def)
  assert(type(def) == "table" and type(def.id) == "string", "Reminders:Register needs an id")
  if not defs[def.id] then ids[#ids + 1] = def.id end
  def.order = def.order or 100
  defs[def.id] = def
  changed()
end

function Reminders:Unregister(id)
  if not defs[id] then return end
  defs[id] = nil
  for i = #ids, 1, -1 do
    if ids[i] == id then table.remove(ids, i) end
  end
  changed()
end

function Reminders:UnregisterOwner(owner)
  local gone = false
  for i = #ids, 1, -1 do
    local def = defs[ids[i]]
    if def.owner == owner then
      defs[ids[i]] = nil
      table.remove(ids, i)
      gone = true
    end
  end
  if gone then changed() end
end

function Reminders:Get(id)
  return defs[id]
end

-- Every reminder, by section (SECTIONS order, unknown sections last) and order.
function Reminders:List()
  local list = {}
  for i, id in ipairs(ids) do list[i] = defs[id] end
  table_sort(list, function(a, b)
    local ra, rb = sectionRank[a.section] or 99, sectionRank[b.section] or 99
    if ra ~= rb then return ra < rb end
    if a.order ~= b.order then return a.order < b.order end
    return a.id < b.id
  end)
  return list
end

function Reminders:IsOn(id)
  local def = defs[id]
  if not (def and def.get) then return false end
  local ok, on = Util.SafeCallAs("reminders:" .. id, def.get)
  return ok and on == true
end

function Reminders:Set(id, on)
  local def = defs[id]
  if not (def and def.set) then return false end
  return (Util.SafeCallAs("reminders:" .. id, def.set, on == true))
end

-- Seconds a toast stays up.
function Reminders:Duration()
  local d = tonumber(ns.DB:Get("settings.toast.duration"))
  local r = Reminders.DURATION
  if not d then return r.default end
  return math.max(r.min, math.min(r.max, d))
end
