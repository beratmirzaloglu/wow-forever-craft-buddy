-- Pure rules of the Combat Text module (docs/23-FEATURE-COMBATTEXT.md): the fonts it offers for the
-- game's damage numbers, their size and motion, and which client settings it wants.
-- No WoW API: every input is a parameter (tests/combattext_spec.lua).
local ADDON_NAME, ns = ...

local ipairs, pairs, type, tonumber = ipairs, pairs, type, tonumber
local math_floor, math_max, math_min = math.floor, math.max, math.min

ns.Modules.CombatText = ns.Modules.CombatText or {}
local Logic = {}
ns.Modules.CombatText.Logic = Logic

-- "game": the client's own font, left as it is. The others ship in Media/Fonts under the OFL
-- (ADR-039); each has digits that read at a glance and every Turkish letter (tests/fonts_spec.lua).
Logic.GAME = "game"
-- name: the family's own name (not translated); textKey: the name and its look for the dropdown.
Logic.FONTS = {
  { id = "anton", name = "Anton", file = "Anton-Regular.ttf", textKey = "COMBATTEXT_FONT_ANTON" }, -- tall, bold, narrow
  { id = "russo", name = "Russo One", file = "RussoOne-Regular.ttf", textKey = "COMBATTEXT_FONT_RUSSO" }, -- rounded
  { id = "bangers", name = "Bangers", file = "Bangers-Regular.ttf", textKey = "COMBATTEXT_FONT_BANGERS" }, -- comic book
  { id = "archivo", name = "Archivo Black", file = "ArchivoBlack-Regular.ttf", textKey = "COMBATTEXT_FONT_ARCHIVO" }, -- wide, heavy
  { id = "inter", name = "Inter", file = "Inter-SemiBold.ttf", textKey = "COMBATTEXT_FONT_INTER" }, -- Nestie's own
}
Logic.DEFAULT_FONT = "anton"
local BY_ID = {}
for _, font in ipairs(Logic.FONTS) do BY_ID[font.id] = font end

-- The client settings behind the size and the motion of the numbers over targets, newest name
-- first: a 12.0 hotfix renamed them with _v2 (V80).
Logic.CVARS = {
  scale = { "WorldTextScale_v2", "WorldTextScale" },
  direction = { "floatingCombatTextCombatDamageDirectionalScale_v2", "floatingCombatTextCombatDamageDirectionalScale" },
}
-- Size in percent of the client's own (1.0); the slider's range and step.
Logic.SCALE = { min = 50, max = 200, step = 10, default = 100 }
-- Directional scale 0: the numbers rise straight up instead of flying off to the sides.
Logic.STRAIGHT_UP = "0"
-- The scrolling text about the player keeps its size and gets a black outline.
Logic.OUTLINE = "OUTLINE"

-- A saved font made safe: a known font id, or "game".
function Logic.NormalizeFont(id)
  if BY_ID[id] then return id end
  return Logic.GAME
end

-- The file of a font id ("Anton-Regular.ttf"), nil for "game" and unknown ids.
function Logic.FontFile(id)
  local font = BY_ID[id]
  return font and font.file or nil
end

-- The family name of a font id ("Anton"), nil for "game" and unknown ids.
function Logic.FontName(id)
  local font = BY_ID[id]
  return font and font.name or nil
end

-- Whether two font paths name the same file (the client may hand back "/" or another case).
function Logic.SameFile(a, b)
  return type(a) == "string" and type(b) == "string" and a:gsub("/", "\\"):lower() == b:gsub("/", "\\"):lower()
end

-- The locale key naming a font id ("COMBATTEXT_FONT_ANTON"; "game" and unknown ids: the game's).
function Logic.FontKey(id)
  local font = BY_ID[id]
  return font and font.textKey or "COMBATTEXT_FONT_GAME"
end

-- A size in percent clamped to the slider and snapped to its step; nil when not a number.
function Logic.NormalizeScale(percent)
  percent = tonumber(percent)
  if not percent then return nil end
  local s = Logic.SCALE
  percent = math_max(s.min, math_min(s.max, percent))
  return s.min + math_floor((percent - s.min) / s.step + 0.5) * s.step
end

-- The CVar value for a size: 120 -> "1.2", 100 -> "1".
function Logic.ScaleValue(percent)
  local text = ("%.2f"):format(Logic.NormalizeScale(percent) / 100)
  return (text:gsub("0+$", ""):gsub("%.$", ""))
end

-- The size a CVar value stands for, in percent ("1.25" -> 130 on the slider's steps); nil when
-- the value is not a number.
function Logic.ScalePercent(value)
  local number = tonumber(value)
  if not number then return nil end
  return Logic.NormalizeScale(number * 100)
end

-- Whether Nestie styles the combat text at all: the module on, out of safe mode, the switch on.
function Logic.Active(enabled, safeMode, styled)
  return enabled == true and not safeMode and styled == true
end

-- The font in use for a choice: the chosen one while active, otherwise the game's.
function Logic.Effective(active, id)
  if not active then return Logic.GAME end
  return Logic.NormalizeFont(id)
end

-- Whether the numbers over targets wait for the next login: the font the client loaded at login
-- differs from the one in effect now (V79).
function Logic.Pending(loaded, effective)
  return Logic.NormalizeFont(loaded) ~= Logic.NormalizeFont(effective)
end

-- The CVar values Nestie wants now: name -> value. A CVar left out is the client's own.
--   s = { active, scale (percent or nil: the client's own), straightUp, scaleCVar, directionCVar }
--   (the CVar names the client knows, nil when it has none)
function Logic.Wanted(s)
  local wanted = {}
  if not s.active then return wanted end
  local scale = Logic.NormalizeScale(s.scale)
  if scale and s.scaleCVar then wanted[s.scaleCVar] = Logic.ScaleValue(scale) end
  if s.straightUp and s.directionCVar then wanted[s.directionCVar] = Logic.STRAIGHT_UP end
  return wanted
end

-- Whether two { name = value } maps hold the same values (what Nestie wants, what it holds).
function Logic.SameValues(a, b)
  for name, value in pairs(a) do
    if b[name] ~= value then return false end
  end
  for name in pairs(b) do
    if a[name] == nil then return false end
  end
  return true
end
