-- The CraftBuddy window goes with the profession window (switch professions.autoOpen, off by default; user request):
-- the profession window opens -> CraftBuddy opens on that profession's page; it closes -> CraftBuddy closes, but only
-- when this opened it (a window the player had open stays). Another profession picked in the profession window
-- turns the page. The client does not always say (TRADE_SKILL_SHOW / TRADE_SKILL_CLOSE, see Guide.lua), so the
-- window's own OnShow / OnHide are followed too; those hooks are put on the first time the switch is on and do
-- nothing while it is off. Nothing listens while off (ADR-072).
-- Closed by the player while the profession window is open, CraftBuddy's window is the player's from then on: opened
-- again by hand, it stays when the profession window closes (user report 2026-11-13).
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local type = type

local Professions = ns.Modules.Professions
local AutoOpen = {}
Professions.AutoOpen = AutoOpen

AutoOpen.WINDOWS = { "ProfessionsFrame", "TradeSkillFrame" } -- the client's profession window, whichever it has

local OWNER, OPEN_OWNER = "Professions.AutoOpen", "Professions.AutoOpen.open"
local watching = false -- TRADE_SKILL_SHOW / CLOSE heard
local open = false -- the profession window is open
local ours = false -- CraftBuddy's window was opened by this, so it closes with the profession window
local line -- the skill line the page was turned to
local hooked = {}
local windowHooked = false

local function on()
  local m = Professions.Module
  return m.enabled and m.db.autoOpen and m.db.autoOpen.enabled == true and not ns.Integrations:IsSafeMode()
end

-- The profession page of the open profession window, or nil while the client does not say which.
local function pageNow()
  local now = Compat.GetTradeSkillLine()
  local prof = now and ns.Data.ProfessionBySkillLine[now]
  return prof and Professions.ProfPage.PageId(prof.key), prof and now
end

-- Another profession in the same window (or the client telling only now): the page follows, if CraftBuddy is open.
local function sync()
  local page, now = pageNow()
  if not page or now == line then return end
  line = now
  local MainFrame = ns.UI.MainFrame
  if MainFrame:IsShown() then MainFrame:Open(page) end
end

local follow -- below
local closing = false -- this closes CraftBuddy's window now

local function opened()
  follow()
  if open then
    sync()
    return
  end
  open = true
  local MainFrame = ns.UI.MainFrame
  local page, now = pageNow()
  line = now
  if MainFrame:IsShown() then
    ours = false
    if page then MainFrame:Open(page) end
  else
    ours = MainFrame:Open(page) == true
  end
  ns.Events:On("TRADE_SKILL_LIST_UPDATE", function() Util.SafeCallAs("professions:autoOpen", sync) end, OPEN_OWNER)
  -- the player closing CraftBuddy meanwhile makes it theirs
  local window = MainFrame:GetWindow()
  if window and not windowHooked and type(window.HookScript) == "function" then
    windowHooked = true
    window:HookScript("OnHide", function() if open and not closing then ours = false end end)
  end
end

local function closed()
  if not open then return end
  open, line = false, nil
  ns.Events:OffAll(OPEN_OWNER)
  local MainFrame = ns.UI.MainFrame
  if ours and MainFrame:IsShown() then
    closing = true
    MainFrame:Close()
    closing = false
  end
  ours = false
end

function follow()
  local window = Compat.GetUIFrame(AutoOpen.WINDOWS)
  if not window or hooked[window] or type(window.HookScript) ~= "function" then return end
  hooked[window] = true
  window:HookScript("OnShow", function()
    if watching then Util.SafeCallAs("professions:autoOpen", opened) end
  end)
  window:HookScript("OnHide", function()
    if open then Util.SafeCallAs("professions:autoOpen", closed) end
  end)
end

-- Follows the settings.
function AutoOpen:Refresh()
  if on() and not watching then
    watching = true
    ns.Events:On("TRADE_SKILL_SHOW", function() Util.SafeCallAs("professions:autoOpen", opened) end, OWNER)
    ns.Events:On("TRADE_SKILL_CLOSE", function() Util.SafeCallAs("professions:autoOpen", closed) end, OWNER)
    ns.Events:On("ADDON_LOADED", follow, OWNER) -- the profession window loads on demand
    follow()
  elseif not on() and watching then
    watching = false
    ns.Events:OffAll(OWNER)
    open, ours, line = false, false, nil -- a window left open stays: turning the switch off closes nothing
    ns.Events:OffAll(OPEN_OWNER)
  end
end

-- For tests and /craftbuddy debug: what it sees now.
function AutoOpen:GetState()
  return { on = on(), watching = watching, open = open, ours = ours, line = line }
end
