-- Pure rules of the Interface module (docs/18-FEATURE-INTERFACE.md): the pieces of the client's own
-- interface it can tuck away, their modes, and what a piece looks like now. No WoW API: every
-- input is a parameter (tests/interface_spec.lua).
local ADDON_NAME, ns = ...

local ipairs, type = ipairs, type

ns.Modules.Interface = ns.Modules.Interface or {}
local Logic = {}
ns.Modules.Interface.Logic = Logic

-- Every piece in page order: the bars, then the minimap's buttons (P14-5). The minimap's tracking
-- button is never one of them: Nestie's own menu lives there.
Logic.PIECES = { "bags", "micro", "xpbar", "tracker", "zoom", "clock", "calendar" }

-- "shown": the client's own look, Nestie touches nothing. "mouseover": drawn only while the
-- pointer is over its place. "combat": drawn out of combat only (P14-5). "hidden": not drawn and
-- takes no clicks.
Logic.MODES = { "shown", "mouseover", "combat", "hidden" }
local KNOWN = {}
for _, mode in ipairs(Logic.MODES) do KNOWN[mode] = true end

-- A saved mode made safe: anything unknown is "shown".
function Logic.NormalizeMode(mode)
  return KNOWN[mode] and mode or "shown"
end

-- What a piece looks like now: visible (drawn), mouse (its buttons take clicks), and touched
-- (false: give the piece its own alpha and mouse back). While Edit Mode is open every piece shows,
-- so it can be found and moved.
--   s = { mode, hovered, editing, inCombat }
function Logic.State(s)
  local mode = Logic.NormalizeMode(s.mode)
  if mode == "shown" or s.editing then return { visible = true, mouse = true, touched = false } end
  if mode == "hidden" then return { visible = false, mouse = false, touched = true } end
  -- In combat a protected frame's mouse cannot change, so a piece hidden for the fight keeps it.
  if mode == "combat" then return { visible = s.inCombat ~= true, mouse = true, touched = true } end
  -- Under the mouse it keeps its mouse: it is drawn the moment the pointer arrives, before a click.
  return { visible = s.hovered == true, mouse = true, touched = true }
end

-- Whether Nestie has anything to do at all: the module on, not in safe mode, and some piece not
-- left as the client shows it. modes = { bags = mode, micro = mode, … }.
function Logic.Active(enabled, safeMode, modes)
  if not enabled or safeMode or type(modes) ~= "table" then return false end
  for _, piece in ipairs(Logic.PIECES) do
    if Logic.NormalizeMode(modes[piece]) ~= "shown" then return true end
  end
  return false
end

-- Whether any piece follows combat (then the start and end of combat are listened to).
function Logic.WantsCombat(modes)
  for _, piece in ipairs(Logic.PIECES) do
    if Logic.NormalizeMode(modes[piece]) == "combat" then return true end
  end
  return false
end
