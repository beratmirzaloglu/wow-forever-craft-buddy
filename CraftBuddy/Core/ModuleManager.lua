-- Module registry and lifecycle (docs/02-ARCHITECTURE.md "Modül sözleşmesi").
--
--   local M = ns.ModuleManager:Register("Conveniences", { order = 10, titleKey = ..., defaults = {...} })
--   function M:OnInitialize() end   -- ADDON_LOADED: self.db / self.charDb ready, game data not yet
--   function M:OnEnable() end       -- PLAYER_LOGIN or when switched on: subscribe, register features
--   function M:OnDisable() end      -- switched off: subscriptions and registrations (owner = module
--                                   -- name) are removed automatically afterwards
--
-- Modules never reach each other through this registry; shared logic belongs in Services/.
local ADDON_NAME, ns = ...

local Util = ns.Util
local ipairs, pairs, type = ipairs, pairs, type

local ModuleManager = {}
ns.ModuleManager = ModuleManager

-- Sidebar group order; titles come from L["GROUP_" .. upper(id)].
ModuleManager.GROUP_ORDER = { "explore", "character", "utility", "social" }

local modules, byName = {}, {}
local initialized, started = false, false

---------------------------------------------------------------------------
-- Methods every module gets
---------------------------------------------------------------------------

local Module = {}
Module.__index = Module

-- WoW event; ignored while the module is disabled and removed when it is disabled.
function Module:On(event, fn)
  return ns.Events:On(event, function(...)
    if self.enabled then return fn(...) end
  end, self)
end

function Module:OnUnit(event, unit, fn)
  return ns.Events:OnUnit(event, unit, function(...)
    if self.enabled then return fn(...) end
  end, self)
end

function Module:Off(event)
  ns.Events:Off(event, self)
end

-- Internal CRAFTBUDDY_* message; same rules as On.
function Module:Listen(message, fn)
  ns.Bus:Listen(message, function(...)
    if self.enabled then return fn(...) end
  end, self)
end

function Module:Unlisten(message)
  ns.Bus:Unlisten(message, self)
end

function Module:IsEnabled()
  return self.enabled == true
end

---------------------------------------------------------------------------
-- Registry
---------------------------------------------------------------------------

local function sortModules()
  table.sort(modules, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.name < b.name
  end)
end

local function initialize(m)
  local defaults = Util.DeepCopy(m.defaults or {})
  if defaults.enabled == nil then defaults.enabled = true end
  m.db = ns.DB:Slice("global", m.name, defaults)
  m.charDb = ns.DB:Slice("char", m.name, m.charDefaults or {})
  if m.OnInitialize then Util.SafeCallAs("module:" .. m.name .. ":init", m.OnInitialize, m) end
  m.initialized = true
end

function ModuleManager:Register(name, def)
  assert(type(name) == "string" and name ~= "", "ModuleManager:Register needs a name")
  assert(not byName[name], "module already registered: " .. name)
  local m = setmetatable({}, Module)
  for k, v in pairs(def or {}) do m[k] = v end
  m.name = name
  m.order = m.order or 100
  m.group = m.group or "explore"
  m.enabled = false
  modules[#modules + 1] = m
  byName[name] = m
  sortModules()
  -- Late registration (after startup) catches up on the next frame, once the module file has
  -- finished defining OnInitialize/OnEnable.
  if initialized then
    C_Timer.After(0, function()
      if not m.initialized then initialize(m) end
      if started and m.db.enabled ~= false then self:Enable(name) end
    end)
  end
  return m
end

-- ADDON_LOADED, after DB and Locale.
function ModuleManager:InitializeAll()
  initialized = true
  for _, m in ipairs(modules) do
    if not m.initialized then initialize(m) end
  end
end

-- PLAYER_LOGIN: enables every module the user has not switched off.
function ModuleManager:EnableAll()
  started = true
  for _, m in ipairs(modules) do
    if m.db.enabled ~= false then self:Enable(m.name) end
  end
end

-- Registries a module fills while it is enabled (the P23 ones: Features, Reminders); a module that is
-- switched off leaves all of them.
ModuleManager.REGISTRIES = { "Features", "Reminders" }

local function cleanup(m)
  ns.Events:OffAll(m)
  ns.Bus:UnlistenAll(m)
  for _, name in ipairs(ModuleManager.REGISTRIES) do
    local registry = ns.Services[name]
    if registry and registry.UnregisterOwner then registry:UnregisterOwner(m.name) end
  end
end

function ModuleManager:Enable(name)
  local m = byName[name]
  if not m or m.enabled or not m.initialized then return false end
  m.enabled = true
  if m.OnEnable then
    local ok = Util.SafeCallAs("module:" .. name .. ":enable", m.OnEnable, m)
    if not ok then
      -- Half-enabled modules are worse than disabled ones: undo what OnEnable managed to do.
      m.enabled = false
      if m.OnDisable then Util.SafeCallAs("module:" .. name .. ":disable", m.OnDisable, m) end
      cleanup(m)
      return false
    end
  end
  ns.Bus:Send("CRAFTBUDDY_MODULE_CHANGED", name, true)
  return true
end

function ModuleManager:Disable(name)
  local m = byName[name]
  if not m or not m.enabled then return false end
  m.enabled = false
  if m.OnDisable then Util.SafeCallAs("module:" .. name .. ":disable", m.OnDisable, m) end
  cleanup(m)
  ns.Bus:Send("CRAFTBUDDY_MODULE_CHANGED", name, false)
  return true
end

-- User switch (Settings → Modules). Persists and applies immediately; the DB write broadcasts
-- CRAFTBUDDY_SETTINGS_CHANGED("modules.<name>.enabled", value) for the sidebar and menus.
function ModuleManager:SetEnabled(name, enabled)
  local m = byName[name]
  if not m or not m.initialized then return false end
  enabled = enabled and true or false
  ns.DB:Set("modules." .. name .. ".enabled", enabled)
  if not started then return true end
  if enabled then return self:Enable(name) end
  self:Disable(name)
  return true
end

function ModuleManager:Get(name)
  return byName[name]
end

-- Modules sorted by order (a copy; safe to iterate while modules change).
function ModuleManager:List()
  local list = {}
  for i, m in ipairs(modules) do list[i] = m end
  return list
end

-- { { id = "explore", titleKey = "GROUP_EXPLORE", modules = {...} }, ... } in GROUP_ORDER, then
-- unknown groups alphabetically. Disabled modules are left out unless includeDisabled.
function ModuleManager:GetGroups(includeDisabled)
  local byGroup, groups = {}, {}
  for _, m in ipairs(modules) do
    if includeDisabled or m.enabled then
      local g = byGroup[m.group]
      if not g then
        g = { id = m.group, titleKey = "GROUP_" .. m.group:upper(), modules = {} }
        byGroup[m.group] = g
      end
      g.modules[#g.modules + 1] = m
    end
  end
  local rank = {}
  for i, id in ipairs(self.GROUP_ORDER) do rank[id] = i end
  for _, g in pairs(byGroup) do groups[#groups + 1] = g end
  table.sort(groups, function(a, b)
    local ra, rb = rank[a.id] or math.huge, rank[b.id] or math.huge
    if ra ~= rb then return ra < rb end
    return a.id < b.id
  end)
  return groups
end
