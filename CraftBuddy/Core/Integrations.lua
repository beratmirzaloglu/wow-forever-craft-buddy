-- Soft integrations with other addons and safe mode (docs/12-COMPATIBILITY.md §3, §5).
--
--   ns.Integrations:Register({
--     id = "tomtom", labelKey = "COMPAT_TOMTOM", addon = "TomTom",
--     detect  = function() return ns.Compat.IsAddOnLoaded("TomTom") and type(TomTom) == "table" end,
--     enable  = function() ... end,
--     disable = function() ... end,
--     detail  = function() return "..." end,   -- optional: extra state text for /craftbuddy debug addons
--   })
--
-- Detection runs at PLAYER_LOGIN (every addon loaded) and again on ADDON_LOADED for
-- load-on-demand addons. Each step runs protected; users can switch any integration off.
-- Hooks into Blizzard UI (tooltips, the world map, nameplates) must check IsSafeMode() before installing and in
-- their callbacks, and follow CRAFTBUDDY_SAFE_MODE_CHANGED.
local ADDON_NAME, ns = ...

local Util = ns.Util
local ipairs, type = ipairs, type

local Integrations = {}
ns.Integrations = Integrations

local OWNER = "Integrations"

-- Popular addons with a known touch point, listed by /craftbuddy debug addons (docs/12 §4).
Integrations.KNOWN_ADDONS = {
  "Questie", "TomTom", "Details", "Auctionator", "ElvUI", "SexyMap", "BasicMinimap",
  "MinimapButtonButton", "MBB", "HandyNotes", "GatherMate2", "Leatrix_Plus", "Leatrix_Maps", "OpenMap",
  "Bartender4", "Dominos", "Titan", "ChocolateBar", "DBM-Core", "BigWigs", "RXPGuides",
  "Guidelime", "TipTac", "idTip", "!BugGrabber", "BugSack", "Baganator", "Bagnon", "Pawn", "ForeverGear",
  "OneForAll", "ForeverLevelingBiS",
}

-- States: "pending" (before login), "active", "not_detected", "user_disabled", "safe_mode", "error"
local entries, byId = {}, {}
local started = false

function Integrations:IsSafeMode()
  return ns.DB:IsReady() and ns.DB:Get("safeMode") == true
end

local function userEnabled(id)
  return ns.DB:Get("settings.integrations." .. id) ~= false
end

local function wantedState(entry)
  if Integrations:IsSafeMode() then return "safe_mode" end
  if not userEnabled(entry.id) then return "user_disabled" end
  local ok, found = Util.SafeCallAs("integration:" .. entry.id .. ":detect", entry.def.detect)
  if not ok then return "error" end
  return found and "active" or "not_detected"
end

local function refresh(entry)
  local want = wantedState(entry)
  local def = entry.def
  if want == "active" and entry.state ~= "active" then
    local ok = true
    if def.enable then ok = Util.SafeCallAs("integration:" .. entry.id .. ":enable", def.enable) end
    entry.state = ok and "active" or "error"
  elseif want ~= "active" and entry.state == "active" then
    if def.disable then Util.SafeCallAs("integration:" .. entry.id .. ":disable", def.disable) end
    entry.state = want
  else
    entry.state = want
  end
end

function Integrations:Register(def)
  assert(type(def) == "table" and type(def.id) == "string", "integration needs an id")
  assert(not byId[def.id], "integration already registered: " .. def.id)
  assert(type(def.detect) == "function", "integration needs a detect function")
  local entry = { id = def.id, def = def, state = "pending" }
  entries[#entries + 1] = entry
  byId[def.id] = entry
  if started then refresh(entry) end
  return entry
end

-- PLAYER_LOGIN: detect everything, then keep watching for load-on-demand addons.
function Integrations:Init()
  started = true
  for _, entry in ipairs(entries) do refresh(entry) end
  ns.Events:On("ADDON_LOADED", function(name)
    if name == ADDON_NAME then return end
    for _, entry in ipairs(entries) do
      if entry.state == "not_detected" then refresh(entry) end
    end
  end, OWNER)
  if self:IsSafeMode() then Util.Print(ns.L.SAFE_MODE_ACTIVE) end
end

function Integrations:GetState(id)
  local entry = byId[id]
  return entry and entry.state
end

-- { { id, labelKey, state, detail }, ... } in registration order, for settings and debug output.
-- detail is the integration's own state text (def.detail) while it is active, else nil.
function Integrations:List()
  local list = {}
  for i, entry in ipairs(entries) do
    local detail
    if entry.state == "active" and entry.def.detail then
      local ok, text = Util.SafeCallAs("integration:" .. entry.id .. ":detail", entry.def.detail)
      if ok and type(text) == "string" then detail = text end
    end
    list[i] = { id = entry.id, labelKey = entry.def.labelKey, state = entry.state, detail = detail }
  end
  return list
end

-- User switch (Settings → Compatibility). Persists and applies immediately.
function Integrations:SetEnabled(id, enabled)
  local entry = byId[id]
  if not entry then return false end
  ns.DB:Set("settings.integrations." .. id, enabled and true or false)
  if started then refresh(entry) end
  return true
end

-- Safe mode switches every integration and hook off, and stays on across /reload until turned
-- off, so even login-time hooks can be ruled out (ADR-013).
function Integrations:SetSafeMode(on)
  on = on and true or false
  if on == self:IsSafeMode() then return false end
  ns.DB:Set("safeMode", on)
  if started then
    for _, entry in ipairs(entries) do refresh(entry) end
  end
  ns.Bus:Send("CRAFTBUDDY_SAFE_MODE_CHANGED", on)
  Util.Print(on and ns.L.SAFE_MODE_ON or ns.L.SAFE_MODE_OFF)
  return true
end

-- Loaded addons from KNOWN_ADDONS, for /craftbuddy debug addons.
function Integrations:LoadedKnownAddons()
  local found = {}
  for _, name in ipairs(self.KNOWN_ADDONS) do
    if ns.Compat.IsAddOnLoaded(name) then found[#found + 1] = name end
  end
  return found
end
