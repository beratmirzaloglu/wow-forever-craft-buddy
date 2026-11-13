-- Localization: the L proxy, language switching without /reload, plurals, game terms.
-- Spec: docs/11-LOCALIZATION.md §5–6. The language is a CraftBuddy setting, not GetLocale(): the
-- client has no trTR locale.
--
--   L.KEY                                text in the active language (enUS fallback, else the key)
--   L:F("LOCK_LEVEL", { level = 20 })    named placeholders
--   L:P("WEAPONS_LEARNABLE", 9)          plural form; {count} is filled in, formatted per language
--   L:Term("PROF_TAILORING")            game term: English when gameTerms == "original" in trTR
--   L:Term("SUB_CLASS_TRAINER", { class = L:Term("CLASS_MAGE") })   a term with placeholders
--   L:Original("PROF_TAILORING")        always the enUS text (placeholders as with Term)
--   ns.Locale:Set("trTR")                applies instantly, persists, sends CRAFTBUDDY_LANGUAGE_CHANGED
--   ns.Locale:SetPseudo(true)            pseudo-localization (/craftbuddy debug locale long), session only
local ADDON_NAME, ns = ...

local pairs, type, tostring = pairs, type, tostring
local string_rep, math_ceil = string.rep, math.ceil

local Locale = {}
ns.Locale = Locale

local BASE = "enUS"
local ALIASES = { tr = "trTR", en = "enUS", trtr = "trTR", enus = "enUS", engb = "enUS" }

-- Key-binding globals (Bindings.xml) and the L key that names each one.
local BINDING_GLOBALS = {
  BINDING_HEADER_CRAFTBUDDY = "BINDING_HEADER",
  BINDING_NAME_CRAFTBUDDY_TOGGLE = "BINDING_TOGGLE",
  BINDING_NAME_CRAFTBUDDY_FISHING = "BINDING_FISHING",
  BINDING_NAME_CRAFTBUDDY_SESSION = "BINDING_SESSION",
  ["BINDING_NAME_CLICK CraftBuddyEnchantButton:LeftButton"] = "BINDING_ENCHANT",
}

local dictionaries = {}
local current = BASE
local gameTerms = "translated"
local warned = {}
local accessed = {}

-- Runs on every L lookup, so it reads the saved flag directly instead of via DB:Get.
local function debugEnabled()
  local saved = ns.DB and ns.DB.global
  local settings = saved and saved.settings
  return settings ~= nil and settings.debug == true
end

-- Reports a missing key once per session, in debug mode only.
local function reportMissing(key, lang)
  local id = lang .. ":" .. key
  if warned[id] or not debugEnabled() then return end
  warned[id] = true
  local dict = dictionaries[current] or dictionaries[BASE] or {}
  local template = dict.LOCALE_MISSING_KEY or "{key} ({lang})"
  ns.Util.Print((template:gsub("{key}", key):gsub("{lang}", lang)))
end

-- Raw dictionary value (string or plural table) for `key`, with the enUS fallback.
local function lookup(key)
  if debugEnabled() then accessed[key] = true end
  local dict = dictionaries[current]
  local value = dict and dict[key]
  if value == nil and current ~= BASE then
    reportMissing(key, current)
    local base = dictionaries[BASE]
    value = base and base[key]
  end
  if value == nil then reportMissing(key, BASE) end
  return value
end

local function asText(value, key)
  if type(value) == "table" then value = value.other end
  if value == nil then return key end
  return value
end

local function fill(template, args)
  if not args then return template end
  return (template:gsub("{([%w_]+)}", function(name)
    local v = args[name]
    if v == nil then return nil end
    return tostring(v)
  end))
end

---------------------------------------------------------------------------
-- Pseudo-localization (11 §8). While it is on, every template grows by PSEUDO_GROWTH and is
-- wrapped in markers before its placeholders are filled, so overflow shows up and text that
-- bypasses L stays unmarked. Placeholders, plurals and game terms work as usual.
---------------------------------------------------------------------------

Locale.PSEUDO_GROWTH = 0.35

local pseudo = false
local pseudoCache = {}

-- What a reader sees of a template: no {placeholders}, |c…|r colours, |T…|t or |A…|a icons.
local function visibleText(text)
  return (text:gsub("{[%w_]+}", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    :gsub("|T.-|t", ""):gsub("|A.-|a", ""))
end

-- "Silah Eğitmenleri" -> "[!! Silah Eğitmenleri ~~~~~~ !!]": PSEUDO_GROWTH more characters as ~,
-- rounded up. Text without letters (separators, a lone placeholder) is returned unchanged.
function Locale.PseudoText(text)
  if type(text) ~= "string" then return text end
  local visible = visibleText(text)
  if not visible:find("%a") then return text end
  local _, chars = visible:gsub("[^\128-\191]", "") -- UTF-8 characters, not bytes
  return "[!! " .. text .. " " .. string_rep("~", math_ceil(chars * Locale.PSEUDO_GROWTH)) .. " !!]"
end

-- The template to fill: the dictionary text, pseudo-localized while that mode is on.
local function template(text)
  if not pseudo then return text end
  local cached = pseudoCache[text]
  if not cached then
    cached = Locale.PseudoText(text)
    pseudoCache[text] = cached
  end
  return cached
end

-- CLDR-style plural category; Turkish never inflects a noun after a number.
local function pluralCategory(lang, count)
  if lang == "trTR" then return "other" end
  return (count == 1) and "one" or "other"
end

---------------------------------------------------------------------------
-- The L proxy
---------------------------------------------------------------------------

local methods = {}

function methods:F(key, args)
  return fill(template(asText(lookup(key), key)), args)
end

function methods:P(key, count, args)
  local value = lookup(key)
  local form
  if type(value) == "table" then
    form = value[pluralCategory(current, count)] or value.other
  end
  form = form or asText(value, key)
  local merged = {}
  if args then
    for k, v in pairs(args) do merged[k] = v end
  end
  merged.count = ns.Util.FormatNumber(count)
  return fill(template(form), merged)
end

function methods:Original(key, args)
  local base = dictionaries[BASE]
  return fill(template(asText(base and base[key], key)), args)
end

function methods:Term(key, args)
  if current ~= BASE and gameTerms == "original" then
    return methods.Original(self, key, args)
  end
  return fill(template(asText(lookup(key), key)), args)
end

local L = setmetatable({}, {
  __index = function(_, key)
    local method = methods[key]
    if method then return method end
    return template(asText(lookup(key), key))
  end,
  __newindex = function()
    error("CraftBuddy: L is read-only; add texts to Locales/*.lua", 2)
  end,
})
ns.L = L

---------------------------------------------------------------------------
-- Locale API
---------------------------------------------------------------------------

function Locale:Register(lang, entries)
  local dict = dictionaries[lang]
  if not dict then
    dict = {}
    dictionaries[lang] = dict
  end
  for k, v in pairs(entries) do dict[k] = v end
end

function Locale:Get()
  return current
end

function Locale:GetGameTerms()
  return gameTerms
end

function Locale:IsAvailable(lang)
  return dictionaries[lang] ~= nil
end

-- "tr", "TR", "trTR" -> "trTR"; nil when unknown.
function Locale:Normalize(input)
  if type(input) ~= "string" then return nil end
  local lang = ALIASES[input:lower()] or input
  if dictionaries[lang] then return lang end
  return nil
end

-- Registered languages, base language first.
function Locale:GetLanguages()
  local list = { BASE }
  for lang in pairs(dictionaries) do
    if lang ~= BASE then list[#list + 1] = lang end
  end
  table.sort(list, function(a, b)
    if a == BASE then return true end
    if b == BASE then return false end
    return a < b
  end)
  return list
end

-- A language's own name, always written in that language ("Türkçe", "English").
function Locale:GetLanguageName(lang)
  local dict = dictionaries[lang]
  return (dict and dict.LANGUAGE_NAME) or lang
end

-- Raw dictionary, for tests and /craftbuddy debug locale.
function Locale:GetDictionary(lang)
  return dictionaries[lang]
end

local function applyBindingNames()
  for global, key in pairs(BINDING_GLOBALS) do
    _G[global] = L[key]
  end
end

local function apply(lang)
  current = lang
  applyBindingNames()
end

-- Applies the saved language (or English while none is chosen) without persisting anything.
-- Runs at ADDON_LOADED, after DB:Init().
function Locale:Init()
  local DB = ns.DB
  local saved = DB:Get("settings.language")
  apply(self:Normalize(saved) or BASE)
  gameTerms = (DB:Get("settings.gameTerms") == "original") and "original" or "translated"
end

-- User choice: persists, applies instantly, notifies listeners and confirms in chat.
function Locale:Set(input)
  local lang = self:Normalize(input)
  if not lang then return false end
  apply(lang)
  ns.DB:Set("settings.language", lang)
  ns.Bus:Send("CRAFTBUDDY_LANGUAGE_CHANGED", lang, gameTerms)
  ns.Util.Print(L.LANGUAGE_SET)
  return true
end

-- mode: "translated" | "original"
function Locale:SetGameTerms(mode)
  if mode ~= "translated" and mode ~= "original" then return false end
  gameTerms = mode
  ns.DB:Set("settings.gameTerms", mode)
  ns.Bus:Send("CRAFTBUDDY_LANGUAGE_CHANGED", current, gameTerms)
  return true
end

function Locale:IsPseudo()
  return pseudo
end

-- Pseudo-localization on or off. Applies instantly like a language change
-- (CRAFTBUDDY_LANGUAGE_CHANGED) and is not saved: a /reload turns it off.
function Locale:SetPseudo(on)
  on = on and true or false
  if on == pseudo then return false end
  pseudo = on
  pseudoCache = {}
  applyBindingNames()
  ns.Bus:Send("CRAFTBUDDY_LANGUAGE_CHANGED", current, gameTerms)
  return true
end

-- { missing = { lang = {keys} }, unused = {keys} }. "unused" covers keys never read this
-- session, and is only collected while debug mode is on.
function Locale:Report()
  local base = dictionaries[BASE] or {}
  local report = { missing = {}, unused = {} }
  for lang, dict in pairs(dictionaries) do
    if lang ~= BASE then
      local missing = {}
      for key in pairs(base) do
        if dict[key] == nil then missing[#missing + 1] = key end
      end
      table.sort(missing)
      report.missing[lang] = missing
    end
  end
  for key in pairs(base) do
    if not accessed[key] then report.unused[#report.unused + 1] = key end
  end
  table.sort(report.unused)
  return report
end
