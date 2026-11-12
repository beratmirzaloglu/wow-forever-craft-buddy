-- The client's bars and minimap buttons, shown, shown under the mouse, hidden in combat, or hidden
-- (docs/18-FEATURE-INTERFACE.md, ADR-025).
--
-- Only the alpha and the mouse of the client's frames change, never Hide, SetParent or a point:
-- the client shows, moves and re-parents these frames itself (Edit Mode, the vehicle bar), and an
-- alpha sits on top of all that. A hidden piece gives its buttons' mouse up, so nothing invisible
-- catches a click; a protected frame is left as it is in combat and caught up after it.
--
-- The mouse is followed by events, not every frame: an OnEnter hook (HookScript) on the piece's
-- buttons draws it at once, and only while the pointer is over a piece a 0.2 s timer looks whether
-- it has left. Combat is followed only while a piece asks for it. While every piece is shown (the
-- default), in safe mode or with the module off, nothing listens, nothing ticks and the frames
-- are the client's own again.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local ipairs, pairs, next, pcall, type, table_concat = ipairs, pairs, next, pcall, type, table.concat

local Interface = ns.Modules.Interface
local Logic = Interface.Logic

local Bars = {}
Interface.Bars = Bars

local OWNER = "Interface.Bars"
Bars.WATCH = 0.2 -- seconds between looks while the pointer is over a piece
Bars.DEPTH = 4 -- frames under a piece that are walked (its buttons sit two or three deep)

-- The frames of each piece by the names the client gives them (V56): a piece is one or more
-- frames, and of each frame's names the first one found wins. The micro menu's own frame comes
-- first: its container also holds the queue eye.
Bars.FRAMES = {
  bags = { { "BagsBar" } },
  micro = { { "MicroMenu", "MicroMenuContainer" } },
  xpbar = { { "MainStatusTrackingBarContainer", "StatusTrackingBarManager" }, { "SecondaryStatusTrackingBarContainer" } },
  tracker = { { "ObjectiveTrackerFrame", "QuestWatchFrame" } },
  zoom = { { "Minimap.ZoomIn", "MinimapZoomIn" }, { "Minimap.ZoomOut", "MinimapZoomOut" } },
  clock = { { "TimeManagerClockButton" } },
  calendar = { { "GameTimeFrame" } },
}

-- Pieces whose mouse frames come later: the quest tracker gets its modules after login
-- (ObjectiveTrackerFrame:AddModule) and its quest blocks as quests are tracked (module:AddBlock).
-- These client methods are followed with hooksecurefunc, and a frame later the piece's new frames
-- get their OnEnter hook (under the mouse) or give up the mouse (hidden). Without it, hovering the
-- tracker's quests never brought it back (game test, 2026-10-23).
Bars.LATER = { tracker = { "AddModule", "AddBlock" } }

local active = false
local modes = {} -- piece -> mode while active
local hovered = {} -- piece -> true while the pointer is over it (mouseover pieces)
local alphas = {} -- frame -> the alpha it had before Nestie touched it
local muted = {} -- frame (a piece's root) -> { frame = true } whose mouse Nestie took
local hooked = {} -- frame -> piece whose OnEnter is hooked
local following = {} -- frame -> true whose method that hands out new frames is hooked (Bars.LATER)
local pending = {} -- piece -> { frame = true } the client handed out, waiting a frame for Nestie
local editing = false
local editHooked = false
local inCombat = false
local waiting = false -- a protected frame waits for the end of combat
local listening = false
local ticker

local function M() return Interface.Module end

-- The frames of a piece found now, and their names.
local function rootsOf(piece)
  local roots, names = {}, {}
  for _, alternatives in ipairs(Bars.FRAMES[piece] or {}) do
    local frame, name = Compat.GetUIFrame(alternatives)
    if frame then roots[#roots + 1], names[#names + 1] = frame, name end
  end
  return roots, names
end

-- Calls fn on a frame and the frames under it (Bars.DEPTH deep).
local function each(frame, fn, depth)
  fn(frame)
  if (depth or 0) >= Bars.DEPTH then return end
  local ok, children = pcall(function() return { frame:GetChildren() } end)
  if not ok then return end
  for _, child in ipairs(children) do each(child, fn, (depth or 0) + 1) end
end

local function ask(frame, method)
  local fn = frame[method]
  if type(fn) ~= "function" then return nil end
  local ok, value = pcall(fn, frame)
  return ok and value or nil
end

local function blocked(frame)
  return Compat.InCombat() and ask(frame, "IsProtected") == true
end

---------------------------------------------------------------------------
-- Alpha and mouse
---------------------------------------------------------------------------

local function setAlpha(root, visible)
  if alphas[root] == nil then alphas[root] = ask(root, "GetAlpha") or 1 end
  local want = visible and alphas[root] or 0
  if ask(root, "GetAlpha") ~= want then pcall(root.SetAlpha, root, want) end
end

-- Takes the mouse from a root's frames (on false) or gives it back (on true).
local function setMouse(root, on)
  local list = muted[root]
  if on then
    if not list then return end
    for frame in pairs(list) do
      if blocked(frame) then
        waiting = true
      else
        pcall(frame.EnableMouse, frame, true)
        list[frame] = nil
      end
    end
    if next(list) == nil then muted[root] = nil end
    return
  end
  list = list or {}
  muted[root] = list
  each(root, function(frame)
    if list[frame] or ask(frame, "IsMouseEnabled") ~= true then return end
    if blocked(frame) then
      waiting = true
    else
      pcall(frame.EnableMouse, frame, false)
      list[frame] = true
    end
  end)
end

-- Gives a root its own alpha and mouse back and forgets them.
local function restore(root)
  if alphas[root] ~= nil then
    pcall(root.SetAlpha, root, alphas[root])
    alphas[root] = nil
  end
  setMouse(root, true)
end

-- Puts a piece into the state its mode asks for now (Logic.State).
local function apply(piece)
  local state = Logic.State({ mode = active and modes[piece] or "shown", hovered = hovered[piece], editing = editing,
    inCombat = inCombat })
  for _, root in ipairs((rootsOf(piece))) do
    if not state.touched then
      restore(root)
    else
      setMouse(root, state.mouse)
      setAlpha(root, state.visible)
    end
  end
end

local function applyAll()
  waiting = false
  for _, piece in ipairs(Logic.PIECES) do Util.SafeCallAs("interface:" .. piece, apply, piece) end
end

---------------------------------------------------------------------------
-- The pointer
---------------------------------------------------------------------------

local function stopWatch()
  if ticker then
    ticker:Cancel()
    ticker = nil
  end
end

local function over(piece)
  for _, root in ipairs((rootsOf(piece))) do
    if ask(root, "IsMouseOver") == true then return true end
  end
  return false
end

-- While the pointer is over a piece: has it left? Then the piece goes and, with none left, the
-- timer stops.
local function watch()
  local any = false
  for piece in pairs(hovered) do
    if over(piece) then
      any = true
    else
      hovered[piece] = nil
      apply(piece)
    end
  end
  if not any then stopWatch() end
end

local function onEnter(frame)
  local piece = hooked[frame]
  if not (active and piece and modes[piece] == "mouseover") or hovered[piece] then return end
  hovered[piece] = true
  apply(piece)
  if not ticker then
    ticker = C_Timer.NewTicker(Bars.WATCH, function() Util.SafeCallAs("interface:watch", watch) end)
  end
end

-- Hooks OnEnter of every frame under root that takes the mouse, once per frame.
local function hookTree(piece, root)
  each(root, function(frame)
    if hooked[frame] or ask(frame, "IsMouseEnabled") ~= true or type(frame.HookScript) ~= "function" then return end
    local ok = pcall(frame.HookScript, frame, "OnEnter", function(self) Util.SafeCallAs("interface:enter", onEnter, self) end)
    if ok then hooked[frame] = piece end
  end)
end

local later

-- Hooks, once per frame under root, the client methods that hand a piece new frames
-- (Bars.LATER). The hook only asks for later(); it stays while the module is off and then does
-- nothing.
local function followTree(piece, root)
  local methods = Bars.LATER[piece]
  if not methods then return end
  each(root, function(frame)
    if following[frame] then return end
    for _, method in ipairs(methods) do
      if type(frame[method]) == "function" then
        local ok = pcall(hooksecurefunc, frame, method, function(_, new) later(piece, new) end)
        if ok then following[frame] = true end
      end
    end
  end)
end

-- Whether a piece's new frames need Nestie: an OnEnter hook under the mouse, the mouse taken
-- while hidden.
local function wantsNew(piece)
  local mode = active and modes[piece]
  return mode == "mouseover" or mode == "hidden"
end

-- Hooks a piece's frames found now (under the mouse) and follows those that hand out more.
local function hookPiece(piece)
  for _, root in ipairs((rootsOf(piece))) do
    if modes[piece] == "mouseover" then hookTree(piece, root) end
    followTree(piece, root)
  end
end

-- A frame after the client handed a piece a new frame (never inside the client's own call): the
-- piece is walked again, the new frame too in case the client put it somewhere else, and a hidden
-- piece's new frames give up the mouse.
later = function(piece, new)
  local list = pending[piece]
  if not list then
    list = {}
    pending[piece] = list
    C_Timer.After(0, function()
      pending[piece] = nil
      if not wantsNew(piece) then return end
      Util.SafeCallAs("interface:hook", hookPiece, piece)
      for frame in pairs(list) do
        if modes[piece] == "mouseover" then Util.SafeCallAs("interface:hook", hookTree, piece, frame) end
        Util.SafeCallAs("interface:hook", followTree, piece, frame)
      end
      Util.SafeCallAs("interface:" .. piece, apply, piece)
    end)
  end
  if type(new) == "table" and type(new.GetChildren) == "function" then list[new] = true end
end

---------------------------------------------------------------------------
-- Edit Mode: every piece shows while it is open
---------------------------------------------------------------------------

local function onEditMode()
  local now = Compat.IsEditModeOpen()
  if now == editing then return end
  editing = now
  if active then applyAll() end
end

-- EventRegistry's Edit Mode callbacks, registered once; they do nothing while Nestie is quiet.
local function watchEditMode()
  if editHooked then return end
  local registry = Compat.Resolve("EventRegistry")
  if type(registry) ~= "table" or type(registry.RegisterCallback) ~= "function" then return end
  local handler = function() Util.SafeCallAs("interface:editmode", onEditMode) end
  editHooked = pcall(registry.RegisterCallback, registry, "EditMode.Enter", handler, Bars)
    and pcall(registry.RegisterCallback, registry, "EditMode.Exit", handler, Bars)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------

-- Combat is heard while a piece hides for it; its end also while a protected frame still waits.
local function onCombat(now)
  inCombat = now
  if active and Logic.WantsCombat(modes) then applyAll() end
end

local function onRegenEnabled()
  inCombat = false
  if waiting or (active and Logic.WantsCombat(modes)) then applyAll() end
  Bars.Listen()
end

function Bars.Listen()
  local wantEnd = active or waiting
  local wantStart = active and Logic.WantsCombat(modes)
  local Events = ns.Events
  if wantEnd and not listening then
    listening = true
    Events:On("PLAYER_REGEN_ENABLED", onRegenEnabled, OWNER)
  elseif not wantEnd and listening then
    listening = false
    Events:OffAll(OWNER)
    return
  end
  Events:Off("PLAYER_REGEN_DISABLED", OWNER)
  if wantStart then
    Events:On("PLAYER_REGEN_DISABLED", function() Util.SafeCallAs("interface:combat", onCombat, true) end, OWNER)
  end
end

-- Follows the settings, safe mode and the module: touches the pieces that ask for it and gives
-- the others back.
function Bars:Refresh()
  local m = M()
  local wanted = {}
  for _, piece in ipairs(Logic.PIECES) do wanted[piece] = Logic.NormalizeMode(m.db[piece]) end
  active = Logic.Active(m:IsEnabled(), ns.Integrations:IsSafeMode(), wanted)
  modes = active and wanted or {}
  editing = active and Compat.IsEditModeOpen() or false
  inCombat = Compat.InCombat()
  for _, piece in ipairs(Logic.PIECES) do
    if modes[piece] ~= "mouseover" then hovered[piece] = nil end
  end
  if not next(hovered) then stopWatch() end
  applyAll()
  if active then
    watchEditMode()
    for _, piece in ipairs(Logic.PIECES) do
      if wantsNew(piece) then Util.SafeCallAs("interface:hook", hookPiece, piece) end
    end
  end
  Bars.Listen()
end

---------------------------------------------------------------------------
-- Test and debug access
---------------------------------------------------------------------------

-- active, watching (the pointer timer runs), editing.
function Bars:State()
  return active, ticker ~= nil, editing
end

-- The first frame Nestie uses for a piece and the names of all it found, nil when the client has
-- none of them (V56).
function Bars:FrameOf(piece)
  local roots, names = rootsOf(piece)
  if #roots == 0 then return nil end
  return roots[1], table_concat(names, ", ")
end

-- Every name a piece's frames are looked for under ("BagsBar", "MicroMenu, MicroMenuContainer").
function Bars:NamesOf(piece)
  local out = {}
  for _, alternatives in ipairs(Bars.FRAMES[piece] or {}) do
    for _, name in ipairs(alternatives) do out[#out + 1] = name end
  end
  return out
end

-- Number of frames whose mouse Nestie holds for a piece.
function Bars:MutedCount(piece)
  local n = 0
  for _, root in ipairs((rootsOf(piece))) do
    for _ in pairs(muted[root] or {}) do n = n + 1 end
  end
  return n
end
