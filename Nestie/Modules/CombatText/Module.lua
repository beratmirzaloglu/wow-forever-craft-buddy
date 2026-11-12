-- Combat Text module (docs/23-FEATURE-COMBATTEXT.md, ADR-039): makes the game's own damage numbers
-- easier to read. Forever has no combat log for addons, so Nestie does not draw numbers of its own;
-- it restyles the client's:
--   the numbers over targets: their font (DAMAGE_TEXT_FONT, read as the world loads, so a new
--     font shows at the next login, V79), their size and whether they rise straight up (CVars held
--     by Services/CVarGuard: at once, and given back at logout, ADR-041, V80);
--   the scrolling text about the player (Blizzard_CombatText): its font object, at once (V81).
-- Nothing is touched until the player turns the switch on; turning it off, safe mode or switching
-- the module off gives every value back. The settings page is Page.lua. Also here:
-- /nestie debug combattext.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, pairs, type, tostring, next, table_concat = ipairs, pairs, type, tostring, next, table.concat

ns.Modules.CombatText = ns.Modules.CombatText or {}
local CombatText = ns.Modules.CombatText
local Logic = CombatText.Logic
local GAME = Logic.GAME

local M = ns.ModuleManager:Register("CombatText", {
  order = 37.5, -- next to Threat
  titleKey = "MODULE_COMBATTEXT_TITLE",
  navKey = "MODULE_COMBATTEXT_NAV",
  descKey = "MODULE_COMBATTEXT_DESC",
  icon = "Interface\\Icons\\Ability_Warrior_Cleave",
  navIcon = "burst",
  group = "utility",
  hub = "Screen", -- a tab of the Screen hub (P23-8)
  defaults = {
    styled = false, -- the switch: off, Nestie touches nothing
    damageFont = Logic.DEFAULT_FONT, -- the numbers over targets: Logic.FONTS id or "game"
    selfFont = Logic.DEFAULT_FONT, -- the scrolling text about the player
    straightUp = true, -- the numbers over targets rise straight up
    -- scale: their size in percent; absent, the client's own
  },
})
CombatText.Module = M

M.PATH = "modules.CombatText."

-- Addons that can change the same fonts (12 §4). Only their being loaded is read: whichever sets
-- a font last wins, so the page says to pick one.
CombatText.OTHER_ADDONS = {
  { name = "ElvUI", folder = "ElvUI" },
  { name = "EllesmereUI", folder = "EllesmereUI" },
  { name = "NiceDamage", folder = "NiceDamage" },
  { name = "FontMagic", folder = "FontMagic" },
  { name = "ClassicNumbers", folder = "ClassicNumbers" },
}

local FONT_DIR = ns.UI.Theme.FONT_DIR
local PENDING_OWNER = "CombatText.Pending" -- the end of combat, outside the module's lifecycle
local GUARD_OWNER = "CombatText" -- what this module holds in Services/CVarGuard

-- This session's state: what the client loaded at login and what Nestie changed since.
local state = {
  gameDamageFont = nil, -- DAMAGE_TEXT_FONT before Nestie set it (the game's file)
  loadedFont = GAME, -- the font id the numbers over targets use this session
  damageTouched = false, -- Nestie wrote DAMAGE_TEXT_FONT
  selfOriginal = nil, -- { file, size, flags } of CombatTextFont before Nestie set it
  selfFont = GAME, -- the font id the scrolling text about the player uses now
  selfFailed = false, -- the client did not take the file
  waiting = false, -- CVars wait for the end of combat
}
CombatText.state = state

-- The path of a font id for SetFont, nil for "game".
function CombatText.FontPath(id)
  local file = Logic.FontFile(id)
  return file and (FONT_DIR .. file) or nil
end

function M:IsActive()
  return Logic.Active(self.enabled, ns.Integrations:IsSafeMode(), self.db.styled)
end

-- The font ids in effect now (the chosen ones while active, "game" otherwise).
function M:DamageFont()
  return Logic.Effective(self:IsActive(), self.db.damageFont)
end

function M:SelfFont()
  return Logic.Effective(self:IsActive(), self.db.selfFont)
end

-- Whether the numbers over targets show another font after the next login.
function M:IsPending()
  return Logic.Pending(state.loadedFont, self:DamageFont())
end

-- The CVar names this client knows (nil when it has none of them).
function M:ScaleCVar() return Compat.FindCVar(Logic.CVARS.scale) end
function M:DirectionCVar() return Compat.FindCVar(Logic.CVARS.direction) end

-- The size the slider shows: Nestie's choice, otherwise the client's own.
function M:ScalePercent()
  local chosen = Logic.NormalizeScale(self.db.scale)
  if chosen then return chosen end
  local name = self:ScaleCVar()
  return (name and Logic.ScalePercent(Compat.GetCVar(name))) or Logic.SCALE.default
end

-- The files the page's preview draws with: the fonts in effect, the game's where Nestie has none.
function M:PreviewFiles()
  local damage = CombatText.FontPath(self:DamageFont()) or state.gameDamageFont
  local font = Compat.GetCombatTextFont()
  local selfFile = CombatText.FontPath(self:SelfFont())
    or (state.selfOriginal and state.selfOriginal[1]) or (font and (font:GetFont()))
  return damage, selfFile
end

-- Names of the loaded addons that can change these fonts too, in list order.
function M:OtherAddons()
  local names = {}
  for _, addon in ipairs(CombatText.OTHER_ADDONS) do
    if Compat.IsAddOnLoaded(addon.folder) then names[#names + 1] = addon.name end
  end
  return names
end

---------------------------------------------------------------------------
-- The numbers over targets: DAMAGE_TEXT_FONT (V79)
---------------------------------------------------------------------------

-- Keeps DAMAGE_TEXT_FONT on the font in effect. Untouched until Nestie first wants a font of its
-- own; afterwards "game" puts the game's file back. The client reads it at the next login.
local function applyDamageFont(id)
  local path = CombatText.FontPath(id)
  if path then
    if Compat.SetDamageTextFont(path) then state.damageTouched = true end
  elseif state.damageTouched and state.gameDamageFont then
    Compat.SetDamageTextFont(state.gameDamageFont)
  end
end

---------------------------------------------------------------------------
-- The scrolling text about the player: CombatTextFont (V81)
---------------------------------------------------------------------------

local function giveSelfFontBack(font)
  local original = state.selfOriginal
  if original then
    font:SetFont(original[1], original[2], original[3] or "")
    state.selfOriginal = nil
  end
  state.selfFont = GAME
end

local function applySelfFont(id)
  local font = Compat.GetCombatTextFont()
  if not font then return end
  if id == GAME then return giveSelfFontBack(font) end
  if not state.selfOriginal then
    local file, size, flags = font:GetFont()
    if type(file) ~= "string" or type(size) ~= "number" then return end -- nothing to give back later
    state.selfOriginal = { file, size, flags }
  end
  local path = CombatText.FontPath(id)
  font:SetFont(path, state.selfOriginal[2], Logic.OUTLINE)
  if Logic.SameFile((font:GetFont()), path) then
    state.selfFont, state.selfFailed = id, false
  else
    state.selfFailed = true
    giveSelfFontBack(font)
  end
end

---------------------------------------------------------------------------
-- Size and motion: CVars (V80), held by Services/CVarGuard (ADR-041) and written out of combat
---------------------------------------------------------------------------

-- The CVars this module holds now: name -> value.
function M:HeldCVars()
  local out = {}
  for name, entry in pairs(ns.Services.CVarGuard:Held()) do
    if entry.owner == GUARD_OWNER then out[name] = entry.value end
  end
  return out
end

function M:ApplyCVars()
  if Compat.InCombat() then
    if not state.waiting then
      state.waiting = true
      ns.Events:On("PLAYER_REGEN_ENABLED", function()
        ns.Events:Off("PLAYER_REGEN_ENABLED", PENDING_OWNER)
        state.waiting = false
        M:ApplyCVars()
      end, PENDING_OWNER)
    end
    return
  end
  local wanted = Logic.Wanted({ active = self:IsActive(), scale = self.db.scale, straightUp = self.db.straightUp,
    scaleCVar = self:ScaleCVar(), directionCVar = self:DirectionCVar() })
  if Logic.SameValues(wanted, self:HeldCVars()) then return end
  local Guard = ns.Services.CVarGuard
  Guard:Release(GUARD_OWNER)
  if next(wanted) then Guard:Apply(GUARD_OWNER, wanted) end
end

-- Brings every part in line with the settings: at once for the scrolling text and the CVars, at
-- the next login for the numbers' font.
function M:Apply()
  applyDamageFont(self:DamageFont())
  applySelfFont(self:SelfFont())
  self:ApplyCVars()
end

-- ADDON_LOADED: the numbers' font has to be in place before the world loads (V79).
function M:OnInitialize()
  state.gameDamageFont = Compat.GetDamageTextFont()
  local active = Logic.Active(self.db.enabled ~= false, ns.Integrations:IsSafeMode(), self.db.styled)
  local id = Logic.Effective(active, self.db.damageFont)
  applyDamageFont(id)
  state.loadedFont = state.damageTouched and id or GAME
end

function M:OnEnable()
  ns.Services.Features:RegisterPath({ id = "combattext.styled", owner = self.name, labelKey = "MODULE_COMBATTEXT_TITLE",
    descKey = "COMBATTEXT_NUMBERS_DESC", icon = "burst", page = self.name }, M.PATH .. "styled") -- Overview (P23-13)
  self:Listen("NESTIE_SETTINGS_CHANGED", function(path)
    if path == "*" or (type(path) == "string" and path:sub(1, #M.PATH) == M.PATH) then M:Apply() end
  end)
  self:Listen("NESTIE_SAFE_MODE_CHANGED", function() M:Apply() end)
  -- The scrolling text loads on demand; should it set its font object as it loads, Nestie's goes
  -- back on top (V81).
  self:On("ADDON_LOADED", function(name)
    if name == "Blizzard_CombatText" then applySelfFont(M:SelfFont()) end
  end)
  self:Apply()
end

function M:OnDisable()
  self:Apply() -- not active any more: everything goes back
end

---------------------------------------------------------------------------
-- /nestie debug combattext (V79–V81, docs/09-TESTING.md §0 9z16)
---------------------------------------------------------------------------

local function fontName(id)
  return L[Logic.FontKey(id)]
end

ns.Slash:RegisterDebug("combattext", function()
  local function yesNo(v) return v and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO end
  Util.Print(L:F("DEBUG_COMBATTEXT_STATE", { active = yesNo(M:IsActive()), damage = fontName(M:DamageFont()),
    loaded = fontName(state.loadedFont), self = fontName(state.selfFont), failed = yesNo(state.selfFailed) }))
  local font = Compat.GetCombatTextFont()
  Util.Print(L:F("DEBUG_COMBATTEXT_FILES", { damage = Compat.GetDamageTextFont() or L.DEBUG_VALUE_NONE,
    self = (font and font:GetFont()) or L.DEBUG_VALUE_NONE }))
  local held = ns.Services.CVarGuard:Held()
  for _, key in ipairs({ "scale", "direction" }) do
    local name = Compat.FindCVar(Logic.CVARS[key])
    if name then
      Util.Print(L:F("DEBUG_COMBATTEXT_CVAR", { name = name, value = tostring(Compat.GetCVar(name)),
        original = held[name] and held[name].owner == GUARD_OWNER and held[name].original or L.DEBUG_VALUE_NONE }))
    else
      Util.Print(L:F("DEBUG_COMBATTEXT_NO_CVAR", { list = table_concat(Logic.CVARS[key], L.LIST_COMMA) }))
    end
  end
  if state.waiting then Util.Print(L.DEBUG_COMBATTEXT_WAITING) end
end)
