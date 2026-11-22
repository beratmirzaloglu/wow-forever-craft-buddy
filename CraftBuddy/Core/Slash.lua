-- /craftbuddy commands. Command names and syntax stay English; every message comes from L.
-- Later layers add their own entries:
--   ns.Slash:Register("menu", fn, "HELP_MENU")          -- /craftbuddy menu
--   ns.Slash:RegisterDebug("pos", fn)                    -- /craftbuddy debug pos
--   ns.Slash:SetDefault(fn, "HELP_OPEN")                 -- bare /craftbuddy (main window)
local ADDON_NAME, ns = ...

local Util = ns.Util
local L = ns.L
local ipairs, pairs, type, tostring = ipairs, pairs, type, tostring
local table_concat = table.concat

local Slash = {}
ns.Slash = Slash

local commands, commandOrder = {}, {}
local debugCommands, debugOrder = {}, {}
local default

local function list(items)
  return table_concat(items, ", ")
end

function Slash:Register(name, fn, helpKey, usage)
  if not commands[name] then commandOrder[#commandOrder + 1] = name end
  commands[name] = { fn = fn, helpKey = helpKey, usage = usage }
end

function Slash:RegisterDebug(name, fn)
  if not debugCommands[name] then debugOrder[#debugOrder + 1] = name end
  debugCommands[name] = fn
end

function Slash:SetDefault(fn, helpKey)
  default = { fn = fn, helpKey = helpKey }
end

local function helpLine(command, helpKey)
  Util.Print(L:F("HELP_LINE", { command = command, text = L[helpKey] }))
end

function Slash:PrintHelp()
  Util.Print(L.HELP_HEADER)
  if default and default.helpKey then helpLine("/craftbuddy", default.helpKey) end
  for _, name in ipairs(commandOrder) do
    local c = commands[name]
    if c.helpKey then
      local command = "/craftbuddy " .. name
      if c.usage then command = command .. " " .. c.usage end
      helpLine(command, c.helpKey)
    end
  end
end

function Slash:Dispatch(msg)
  msg = Util.Trim(msg or "")
  local name, rest = msg:match("^(%S*)%s*(.-)$")
  name = name:lower()
  if name == "" then
    if default then return default.fn() end
    return self:PrintHelp()
  end
  local c = commands[name]
  if not c then
    Util.Print(L:F("SLASH_UNKNOWN", { command = name }))
    return
  end
  c.fn(rest)
end

---------------------------------------------------------------------------
-- Built-in commands
---------------------------------------------------------------------------

Slash:Register("help", function() Slash:PrintHelp() end, "HELP_HELP")

Slash:Register("lang", function(arg)
  local Locale = ns.Locale
  if arg == "" then
    Util.Print(L:F("LANG_CURRENT", { name = Locale:GetLanguageName(Locale:Get()) }))
    return
  end
  if not Locale:Set(arg) then Util.Print(L:F("LANG_UNKNOWN", { input = arg })) end
end, "HELP_LANG", "<tr|en>")

-- /craftbuddy theme [modern|classic] (ADR-081)
Slash:Register("theme", function(arg)
  local Theme = ns.UI.Theme
  local function name(theme) return theme == "classic" and L.THEME_CLASSIC or L.THEME_MODERN end
  if arg == "" then
    Util.Print(L:F("THEME_CURRENT", { name = name(Theme.Current()) }))
    return
  end
  if Theme.Set(arg) then
    Util.Print(L:F("THEME_SET", { name = name(Theme.Current()) }))
  else
    Util.Print(L:F("THEME_UNKNOWN", { input = arg }))
  end
end, "HELP_THEME", "<modern|classic>")

Slash:Register("safe", function(arg)
  local on = arg:lower() ~= "off"
  if not ns.Integrations:SetSafeMode(on) then
    Util.Print(on and L.SAFE_MODE_ACTIVE or L.SAFE_MODE_ALREADY_OFF)
  end
end, "HELP_SAFE", "[off]")

Slash:Register("reset", function(arg)
  if arg:lower() ~= "confirm" then
    Util.Print(L.RESET_CONFIRM_HINT)
    return
  end
  ns.DB:Reset()
  Util.Print(L.RESET_DONE) -- the player types /reload (Forever blocks ReloadUI from an addon)
end, "HELP_RESET", "[confirm]")

Slash:Register("debug", function(arg)
  local sub, rest = arg:match("^(%S*)%s*(.-)$")
  sub = sub:lower()
  local fn = debugCommands[sub]
  if fn then return fn(rest) end
  if sub == "" then
    Util.Print(L:F("DEBUG_AVAILABLE", { list = list(debugOrder) }))
  else
    Util.Print(L:F("DEBUG_UNKNOWN", { command = sub, list = list(debugOrder) }))
  end
end, "HELP_DEBUG", "<command>")

---------------------------------------------------------------------------
-- Built-in debug commands
---------------------------------------------------------------------------

Slash:RegisterDebug("on", function()
  ns.DB:Set("settings.debug", true)
  Util.Print(L.DEBUG_ON)
end)

Slash:RegisterDebug("off", function()
  ns.DB:Set("settings.debug", false)
  Util.Print(L.DEBUG_OFF)
end)

Slash:RegisterDebug("compat", function()
  local Compat = ns.Compat
  if not Compat.probed then Compat:Probe() end
  if GetBuildInfo then
    local version, build, _, interface = GetBuildInfo()
    Util.Print(L:F("DEBUG_CLIENT", { version = version, build = build, interface = interface }))
  end
  local availableCount, total, missing = Compat:Summary()
  local available = {}
  for _, name in ipairs(Util.Keys(Compat.has)) do
    if Compat.has[name] then available[#available + 1] = name end
  end
  Util.Print(L:F("DEBUG_COMPAT_HEADER", { available = availableCount, total = total }))
  Util.Print(L:F("DEBUG_COMPAT_AVAILABLE", { list = list(available) }))
  if #missing > 0 then Util.Print(L:F("DEBUG_COMPAT_MISSING", { list = list(missing) })) end
end)

Slash:RegisterDebug("errors", function(arg)
  if arg:lower() == "clear" then
    Util.ResetErrors()
    Util.Print(L.DEBUG_ERRORS_CLEARED)
    return
  end
  local errors = Util.GetErrors()
  if #errors == 0 then
    Util.Print(L.DEBUG_ERRORS_NONE)
    return
  end
  Util.Print(L:P("DEBUG_ERRORS_HEADER", #errors))
  for _, e in ipairs(errors) do
    Util.Print(L:F(e.disabled and "DEBUG_ERROR_LINE_DISABLED" or "DEBUG_ERROR_LINE", {
      source = e.source,
      count = e.count,
      time = date("%H:%M:%S", e.last),
    }))
    Util.Print("  " .. tostring(e.message))
  end
end)

Slash:RegisterDebug("locale", function(arg)
  local Locale = ns.Locale
  if (arg or ""):lower() == "long" then
    Locale:SetPseudo(not Locale:IsPseudo())
    Util.Print(Locale:IsPseudo() and L.DEBUG_LOCALE_LONG_ON or L.DEBUG_LOCALE_LONG_OFF)
    return
  end
  Util.Print(L:F("DEBUG_LOCALE_SUMMARY", { lang = Locale:Get(), terms = Locale:GetGameTerms() }))
  local report = Locale:Report()
  for lang, keys in pairs(report.missing) do
    if #keys == 0 then
      Util.Print(L:F("DEBUG_LOCALE_COMPLETE", { lang = lang }))
    else
      Util.Print(L:P("DEBUG_LOCALE_MISSING", #keys, { lang = lang, list = list(keys) }))
    end
  end
  if ns.DB:Get("settings.debug") ~= true then
    Util.Print(L.DEBUG_LOCALE_UNUSED_NEEDS_DEBUG)
  else
    Util.Print(L:P("DEBUG_LOCALE_UNUSED", #report.unused, { list = list(report.unused) }))
  end
end)

Slash:RegisterDebug("addons", function()
  local Integrations = ns.Integrations
  local entries = Integrations:List()
  if #entries == 0 then
    Util.Print(L.DEBUG_ADDONS_NO_INTEGRATIONS)
  else
    Util.Print(L.DEBUG_ADDONS_INTEGRATIONS)
    for _, e in ipairs(entries) do
      Util.Print(L:F(e.detail and "DEBUG_ADDONS_LINE_DETAIL" or "DEBUG_ADDONS_LINE", {
        name = e.labelKey and L[e.labelKey] or e.id,
        state = L["INTEGRATION_STATE_" .. e.state:upper()],
        detail = e.detail,
      }))
    end
  end
  local loaded = Integrations:LoadedKnownAddons()
  if #loaded == 0 then
    Util.Print(L.DEBUG_ADDONS_NONE_LOADED)
  else
    Util.Print(L:F("DEBUG_ADDONS_LOADED", { list = list(loaded) }))
  end
  Util.Print(Integrations:IsSafeMode() and L.DEBUG_SAFE_MODE_ON or L.DEBUG_SAFE_MODE_OFF)
end)

---------------------------------------------------------------------------
-- Registration with the client
---------------------------------------------------------------------------

SLASH_CRAFTBUDDY1 = "/craftbuddy"
SlashCmdList.CRAFTBUDDY = function(msg)
  -- Plain SafeCall: a failing command is reported but stays available for another try.
  Util.SafeCall(Slash.Dispatch, Slash, msg)
end

-- True if another addon (or the game) already owns `command`.
local function commandTaken(command)
  command = command:upper()
  if type(hash_SlashCmdList) == "table" and hash_SlashCmdList[command] then return true end
  for key in pairs(SlashCmdList) do
    if key ~= "CRAFTBUDDY" then
      local i = 1
      local alias = _G["SLASH_" .. key .. i]
      while alias do
        if type(alias) == "string" and alias:upper() == command then return true end
        i = i + 1
        alias = _G["SLASH_" .. key .. i]
      end
    end
  end
  return false
end

-- PLAYER_LOGIN: every addon has registered its commands by now; take /cbuddy only if it is free.
function Slash:Init()
  if not commandTaken("/cbuddy") then SLASH_CRAFTBUDDY2 = "/cbuddy" end
end
