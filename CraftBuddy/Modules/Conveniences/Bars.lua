-- Game bars (docs/13-FEATURE-CONVENIENCES.md §Oyun çubukları, ADR-025, ADR-084, ADR-091, user requests 2026-11-15
-- and 2026-11-19): the client's eight action bars, stance bar, pet bar, bag bar, micro menu, XP bar, quest tracker and
-- minimap buttons, each on its own shown, shown under the mouse, hidden in combat, or hidden. The card starts off and every piece starts shown; while it is off or
-- every piece is shown CraftBuddy touches nothing (ADR-072).
--
--   ┌──────────────┐       mouseover: alpha 0, buttons keep the mouse ─► OnEnter hook ─► drawn
--   │ ▣ ▣ ▣ ▣ ▣ ▣  │ ◄──── hidden:    alpha 0, buttons give the mouse up (key bindings still work)
--   └──────────────┘       combat:    alpha 0 while fighting
--
-- Only the alpha and the mouse of the client's frames change, never Hide, SetParent or a point: the client shows,
-- moves and re-parents these frames itself (Edit Mode, the vehicle bar), and an alpha sits on top of all that. A
-- hidden piece gives its buttons' mouse up, so nothing invisible catches a click; a protected frame (the stance and
-- pet buttons) is left as it is in combat and caught up after it.
--
-- The client also sets these frames' alpha itself (Edit Mode's layout after a loading screen, its opacity setting,
-- the vehicle bar). Nestie's Interface page did not see that, so a piece "on hover" sometimes stayed drawn with the
-- pointer nowhere near it (user report 2026-11-15). Each touched frame's SetAlpha is now followed (hooksecurefunc):
-- the client's value becomes the piece's own alpha, and a piece CraftBuddy holds hidden goes back to 0 at once.
--
-- The XP bar's containers fade themselves in and out with an Alpha animation (StatusTrackingBarContainerTemplate's
-- FadeInAnimation, setToFinalAlpha): it sets the alpha without SetAlpha, so the hook above never saw it, and a
-- container held at 0 looked faded out to the client, which faded it in again at the next bar change (user report
-- 2026-11-19: the XP bar "hidden" came back now and then). For such a piece (Bars.INNER) CraftBuddy follows the
-- root's animations too (OnFinished, OnStop: the root goes back to the alpha CraftBuddy holds, and the client's final
-- alpha becomes its own), and holds what is inside the root as well (its child frames, the bars, and its textures,
-- the frame art), so nothing shows while the client's fade plays. Holding only the inside (1.0.0-alpha.3) was not
-- enough on Forever: the bar stayed drawn (user report 2026-11-19, after /reload).
--
-- Frames inside a piece that stay the client's (user report 2026-11-21: "Request Stop" could not be clicked, and it
-- hid with the action bars "on hover"): the taxi's and vehicle's leave button sits in MainActionBar (Forever's
-- Blizzard_ActionBar VehicleLeaveButton.xml: parent="MainActionBar"). Its mouse is never taken and it ignores the
-- bar's alpha while the piece is touched (SetIgnoreParentAlpha, given back after), so it shows and clicks whenever the
-- client shows it.
--
-- The mouse is followed by events, not every frame: an OnEnter hook (HookScript) on the piece's buttons draws it at
-- once, and only while the pointer is over a piece a 0.2 s timer looks whether it has left.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local ipairs, pairs, next, pcall, type, table_concat = ipairs, pairs, next, pcall, type, table.concat

local Conveniences = ns.Modules.Conveniences
local Logic = Conveniences.Logic

local Bars = {}
Conveniences.Bars = Bars

local OWNER = "Conveniences.Bars"
local SOURCE = "conveniences:bars"
Bars.WATCH = 0.2 -- seconds between looks while the pointer is over a piece
Bars.DEPTH = 4 -- frames under a piece that are walked (its buttons sit two or three deep)
Bars.KEEP = { "MainMenuBarVehicleLeaveButton" } -- frames inside a piece CraftBuddy leaves as they are (above)

-- The frames of each piece by the names the client gives them (V56): a piece is one or more frames, and of each
-- frame's names the first one found wins. The micro menu's own frame comes first: its container also holds the
-- queue eye.
Bars.FRAMES = {
  -- Edit Mode's Action Bar 1-8 (V154); the main bar was MainMenuBar before the client named it MainActionBar.
  action1 = { { "MainActionBar", "MainMenuBar" } },
  action2 = { { "MultiBarBottomLeft" } },
  action3 = { { "MultiBarBottomRight" } },
  action4 = { { "MultiBarRight" } },
  action5 = { { "MultiBarLeft" } },
  action6 = { { "MultiBar5" } },
  action7 = { { "MultiBar6" } },
  action8 = { { "MultiBar7" } },
  stance = { { "StanceBar", "StanceBarFrame", "ShapeshiftBarFrame" } },
  pet = { { "PetActionBar", "PetActionBarFrame" } },
  bags = { { "BagsBar" } },
  micro = { { "MicroMenu", "MicroMenuContainer" } },
  xpbar = { { "MainStatusTrackingBarContainer", "StatusTrackingBarManager" }, { "SecondaryStatusTrackingBarContainer" } },
  tracker = { { "ObjectiveTrackerFrame", "QuestWatchFrame" } },
  zoom = { { "Minimap.ZoomIn", "MinimapZoomIn" }, { "Minimap.ZoomOut", "MinimapZoomOut" } },
  clock = { { "TimeManagerClockButton" } },
  calendar = { { "GameTimeFrame" } },
}

-- Pieces whose root frames the client animates (an Alpha animation on the root): CraftBuddy follows the root's
-- animations and holds the alpha of the root's child frames and textures as well as the root's.
Bars.INNER = { xpbar = true }

-- Pieces whose mouse frames come later: the quest tracker gets its modules after login
-- (ObjectiveTrackerFrame:AddModule) and its quest blocks as quests are tracked (module:AddBlock). These client
-- methods are followed with hooksecurefunc, and a frame later the piece's new frames get their OnEnter hook (under
-- the mouse) or give up the mouse (hidden). Without it, hovering the tracker's quests never brought it back (game
-- test, 2026-10-23).
Bars.LATER = { tracker = { "AddModule", "AddBlock" } }

local active = false
local modes = {} -- piece -> mode while active
local linked = false -- "All action bars" has a mode: the action bars show and hide together
local ACTION = {}
for _, piece in ipairs(Logic.ACTION_BARS) do ACTION[piece] = true end
local hovered = {} -- piece -> true while the pointer is over it (mouseover pieces)
local alphas = {} -- frame -> its own alpha (before CraftBuddy touched it, or the client's latest)
local held = {} -- frame -> the alpha CraftBuddy holds it at; nil while the frame is the client's own
local holding = {} -- root -> { frame = true } whose alpha CraftBuddy holds for it (the root, or its insides)
local alphaHooked = {} -- frame -> true whose SetAlpha is followed
local animHooked = {} -- animation group -> true whose end is followed (Bars.INNER roots)
local writing = false -- CraftBuddy's own SetAlpha is running
local muted = {} -- frame (a piece's root) -> { frame = true } whose mouse CraftBuddy took
local hooked = {} -- frame -> piece whose OnEnter is hooked
local following = {} -- frame -> true whose method that hands out new frames is hooked (Bars.LATER)
local pending = {} -- piece -> { frame = true } the client handed out, waiting a frame for CraftBuddy
local editing = false
local editHooked = false
local inCombat = false
local waiting = false -- a protected frame waits for the end of combat
local keptAlpha = {} -- a Bars.KEEP frame -> whether it ignored its parent's alpha before CraftBuddy set it
local listening = false
local ticker

local function M() return Conveniences.Module end

-- The frames of a piece found now, and their names.
local function rootsOf(piece)
  local roots, names = {}, {}
  for _, alternatives in ipairs(Bars.FRAMES[piece] or {}) do
    local frame, name = Compat.GetUIFrame(alternatives)
    if frame then roots[#roots + 1], names[#names + 1] = frame, name end
  end
  return roots, names
end

-- Whether a frame is one of Bars.KEEP.
local function kept(frame)
  for _, name in ipairs(Bars.KEEP) do
    if _G[name] == frame then return true end
  end
  return false
end

-- Calls fn on a frame and the frames under it (Bars.DEPTH deep), leaving Bars.KEEP and what is under them out.
local function each(frame, fn, depth)
  if kept(frame) then return end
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

local function write(root, alpha)
  writing = true
  pcall(root.SetAlpha, root, alpha)
  writing = false
end

-- The client set a held frame's alpha itself: that value is the frame's own from now on, and a frame CraftBuddy
-- holds hidden goes back to 0.
local function onClientAlpha(root, alpha)
  if writing or held[root] == nil then return end
  if type(alpha) == "number" then alphas[root] = alpha end
  if held[root] == 0 then
    if alpha ~= 0 then write(root, 0) end
  else
    held[root] = alphas[root]
  end
end

-- Follows a frame's SetAlpha, once per frame. The hook stays while the card is off and then does nothing.
local function followAlpha(root)
  if alphaHooked[root] or type(root.SetAlpha) ~= "function" then return end
  local ok = pcall(hooksecurefunc, root, "SetAlpha", function(self, alpha)
    Util.SafeCallAs(SOURCE, onClientAlpha, self, alpha)
  end)
  if ok then alphaHooked[root] = true end
end

-- Follows the end of a root's animations (Bars.INNER), once per animation group: the client's final alpha is the
-- root's own, and a root CraftBuddy holds hidden goes back to 0. The hooks stay while the card is off and then do
-- nothing.
local function followAnimations(root)
  local ok, groups = pcall(function() return { root:GetAnimationGroups() } end)
  if not ok then return end
  for _, group in ipairs(groups) do
    if not animHooked[group] and type(group.HookScript) == "function" then
      local done = function() Util.SafeCallAs(SOURCE, onClientAlpha, root, ask(root, "GetAlpha")) end
      if pcall(group.HookScript, group, "OnFinished", done) then
        pcall(group.HookScript, group, "OnStop", done)
        animHooked[group] = true
      end
    end
  end
end

local function setAlpha(root, visible)
  if alphas[root] == nil then alphas[root] = ask(root, "GetAlpha") or 1 end
  followAlpha(root)
  local want = Logic.BarAlpha(visible, alphas[root])
  held[root] = want
  if ask(root, "GetAlpha") ~= want then write(root, want) end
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

-- The frames whose alpha CraftBuddy holds for a root: the root itself, and for a Bars.INNER piece its child frames and
-- its own textures too.
local function alphaTargets(piece, root)
  if not Bars.INNER[piece] then return { root } end
  followAnimations(root)
  local out = { root }
  pcall(function()
    for _, child in ipairs({ root:GetChildren() }) do out[#out + 1] = child end
    for _, region in ipairs({ root:GetRegions() }) do out[#out + 1] = region end
  end)
  return out
end

-- Gives a frame its own alpha back and forgets it.
local function release(frame)
  held[frame] = nil
  if alphas[frame] ~= nil then
    write(frame, alphas[frame])
    alphas[frame] = nil
  end
end

-- Whether a frame sits under root (a few parents up).
local function under(frame, root)
  local parent = ask(frame, "GetParent")
  for _ = 1, Bars.DEPTH do
    if parent == nil then return false end
    if parent == root then return true end
    parent = ask(parent, "GetParent")
  end
  return false
end

-- Keeps the Bars.KEEP frames under a touched root drawn whatever the root's alpha (on), or gives them back.
local function keepDrawn(root, on)
  for _, name in ipairs(Bars.KEEP) do
    local frame = _G[name]
    if type(frame) == "table" and type(frame.SetIgnoreParentAlpha) == "function" and under(frame, root) then
      if blocked(frame) then
        waiting = true
      elseif on and keptAlpha[frame] == nil then
        keptAlpha[frame] = ask(frame, "IsIgnoringParentAlpha") == true
        pcall(frame.SetIgnoreParentAlpha, frame, true)
      elseif not on and keptAlpha[frame] ~= nil then
        pcall(frame.SetIgnoreParentAlpha, frame, keptAlpha[frame])
        keptAlpha[frame] = nil
      end
    end
  end
end

-- Gives a root (and the frames held for it) its own alpha and mouse back and forgets them.
local function restore(root)
  keepDrawn(root, false)
  for frame in pairs(holding[root] or {}) do release(frame) end
  holding[root] = nil
  release(root)
  setMouse(root, true)
end

-- Puts a piece into the state its mode asks for now (Logic.BarState).
local function apply(piece)
  local state = Logic.BarState({ mode = active and modes[piece] or "shown", hovered = hovered[piece], editing = editing,
    inCombat = inCombat })
  for _, root in ipairs((rootsOf(piece))) do
    if not state.touched then
      restore(root)
    else
      setMouse(root, state.mouse)
      keepDrawn(root, true)
      local list = holding[root] or {}
      holding[root] = list
      for _, frame in ipairs(alphaTargets(piece, root)) do
        list[frame] = true
        setAlpha(frame, state.visible)
      end
    end
  end
end

local function applyAll()
  waiting = false
  for _, piece in ipairs(Logic.BAR_PIECES) do Util.SafeCallAs(SOURCE, apply, piece) end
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

-- The pieces shown and hidden with a piece: all eight action bars while they are linked, else the piece alone.
local function peers(piece)
  if linked and ACTION[piece] then return Logic.ACTION_BARS end
  return { piece }
end

-- Whether the pointer is over a piece (over any of its peers while the action bars are linked).
local function over(piece)
  for _, p in ipairs(peers(piece)) do
    for _, root in ipairs((rootsOf(p))) do
      if ask(root, "IsMouseOver") == true then return true end
    end
  end
  return false
end

-- While the pointer is over a piece: has it left? Then the piece goes and, with none left, the timer stops.
local function watch()
  local any = false
  for piece in pairs(hovered) do
    if active and modes[piece] == "mouseover" and over(piece) then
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
  for _, p in ipairs(peers(piece)) do
    if modes[p] == "mouseover" and not hovered[p] then
      hovered[p] = true
      apply(p)
    end
  end
  if not ticker then
    ticker = C_Timer.NewTicker(Bars.WATCH, function() Util.SafeCallAs(SOURCE, watch) end)
  end
end

-- Hooks OnEnter of every frame under root that takes the mouse, once per frame.
local function hookTree(piece, root)
  each(root, function(frame)
    if hooked[frame] or ask(frame, "IsMouseEnabled") ~= true or type(frame.HookScript) ~= "function" then return end
    local ok = pcall(frame.HookScript, frame, "OnEnter", function(self) Util.SafeCallAs(SOURCE, onEnter, self) end)
    if ok then hooked[frame] = piece end
  end)
end

local later

-- Hooks, once per frame under root, the client methods that hand a piece new frames (Bars.LATER). The hook only asks
-- for later(); it stays while the card is off and then does nothing.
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

-- Whether a piece's new frames need CraftBuddy: an OnEnter hook under the mouse, the mouse taken while hidden.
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

-- A frame after the client handed a piece a new frame (never inside the client's own call): the piece is walked
-- again, the new frame too in case the client put it somewhere else, and a hidden piece's new frames give up the
-- mouse.
later = function(piece, new)
  local list = pending[piece]
  if not list then
    list = {}
    pending[piece] = list
    C_Timer.After(0, function()
      pending[piece] = nil
      if not wantsNew(piece) then return end
      Util.SafeCallAs(SOURCE, hookPiece, piece)
      for frame in pairs(list) do
        if modes[piece] == "mouseover" then Util.SafeCallAs(SOURCE, hookTree, piece, frame) end
        Util.SafeCallAs(SOURCE, followTree, piece, frame)
      end
      Util.SafeCallAs(SOURCE, apply, piece)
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
  if not active then return end
  applyAll()
  -- Leaving Edit Mode the client lays its systems out again after this callback; one more look a frame later.
  if not now then C_Timer.After(0, function() if active and not editing then applyAll() end end) end
end

-- EventRegistry's Edit Mode callbacks, registered once; they do nothing while CraftBuddy is quiet.
local function watchEditMode()
  if editHooked then return end
  local registry = Compat.Resolve("EventRegistry")
  if type(registry) ~= "table" or type(registry.RegisterCallback) ~= "function" then return end
  local handler = function() Util.SafeCallAs(SOURCE, onEditMode) end
  editHooked = pcall(registry.RegisterCallback, registry, "EditMode.Enter", handler, Bars)
    and pcall(registry.RegisterCallback, registry, "EditMode.Exit", handler, Bars)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------

local function onCombat(now)
  inCombat = now
  if active and Logic.BarsWantCombat(modes) then applyAll() end
end

local function onRegenEnabled()
  inCombat = false
  if waiting or (active and Logic.BarsWantCombat(modes)) then applyAll() end
  Bars.Listen()
end

-- The end of combat while active or while a protected frame waits; its start while a piece hides for it; the end of
-- a loading screen while active (the client lays its bars out again then).
function Bars.Listen()
  local wantEnd = active or waiting
  local wantStart = active and Logic.BarsWantCombat(modes)
  local Events = ns.Events
  if wantEnd and not listening then
    listening = true
    Events:On("PLAYER_REGEN_ENABLED", function() Util.SafeCallAs(SOURCE, onRegenEnabled) end, OWNER)
  elseif not wantEnd and listening then
    listening = false
    Events:OffAll(OWNER)
    return
  end
  Events:Off("PLAYER_REGEN_DISABLED", OWNER)
  Events:Off("PLAYER_ENTERING_WORLD", OWNER)
  if wantStart then
    Events:On("PLAYER_REGEN_DISABLED", function() Util.SafeCallAs(SOURCE, onCombat, true) end, OWNER)
  end
  if active then
    Events:On("PLAYER_ENTERING_WORLD", function() if active then Util.SafeCallAs(SOURCE, applyAll) end end, OWNER)
  end
end

-- The card's settings now: on (the module on, the card switched on, not in safe mode) and each piece's mode.
local function wanted()
  local m = M()
  local s = m:Settings().bars or {}
  local out, link = Logic.BarModes(s)
  return Logic.BarsActive(m:IsEnabled() and s.enabled == true, ns.Integrations:IsSafeMode(), out), out, link
end

-- Follows the settings, safe mode and the module: touches the pieces that ask for it and gives the others back.
function Bars:Refresh(off)
  local on, want, link = wanted()
  active = on and not off
  modes = active and want or {}
  linked = active and link or false
  editing = active and Compat.IsEditModeOpen() or false
  inCombat = Compat.InCombat()
  for _, piece in ipairs(Logic.BAR_PIECES) do
    if modes[piece] ~= "mouseover" then hovered[piece] = nil end
  end
  if not next(hovered) then stopWatch() end
  applyAll()
  if active then
    watchEditMode()
    for _, piece in ipairs(Logic.BAR_PIECES) do
      if wantsNew(piece) then Util.SafeCallAs(SOURCE, hookPiece, piece) end
    end
  end
  Bars.Listen()
end

-- The module switched off: every piece is the client's own again.
function Bars:Stop()
  self:Refresh(true)
end

---------------------------------------------------------------------------
-- Test and debug access
---------------------------------------------------------------------------

-- active, watching (the pointer timer runs), editing.
function Bars:State()
  return active, ticker ~= nil, editing
end

-- A piece's mode as it applies ("shown" | "mouseover" | "combat" | "hidden"): an action bar follows "All action
-- bars" while that has a mode.
function Bars:ModeOf(piece)
  return (Logic.BarModes(M():Settings().bars))[piece]
end

-- "All action bars" as saved ("separate" | a mode).
function Bars:AllActionMode()
  return Logic.ActionAllMode((M():Settings().bars or {}).actionAll)
end

-- The first frame CraftBuddy uses for a piece and the names of all it found, nil when the client has none (V56).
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

-- For /craftbuddy debug bars: each root of a piece with its name, alpha, child frames and those shown.
function Bars:Inside(piece)
  local roots, names = rootsOf(piece)
  local out = {}
  for i, root in ipairs(roots) do
    local children, shown = 0, 0
    pcall(function()
      for _, child in ipairs({ root:GetChildren() }) do
        children = children + 1
        if ask(child, "IsShown") == true then shown = shown + 1 end
      end
    end)
    out[#out + 1] = { name = names[i], alpha = ask(root, "GetAlpha"), children = children, shown = shown }
  end
  return out
end

-- Number of frames whose mouse CraftBuddy holds for a piece.
function Bars:MutedCount(piece)
  local n = 0
  for _, root in ipairs((rootsOf(piece))) do
    for _ in pairs(muted[root] or {}) do n = n + 1 end
  end
  return n
end
