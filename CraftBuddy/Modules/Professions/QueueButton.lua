-- Add to queue in the profession window (user request 2026-11-17): a button at the bottom left of the recipe details,
-- across from the client's Track Recipe box. Part of the skill-up guide: shown while guide.enabled and its row
-- guide.queueButton (on by default under it) are on. Beside it CraftBuddy's own counter (UI.NumberBox: ◀ n ▶, typed,
-- Shift ±10; user request 2026-11-21): the window's count box stops at what the bags can make now (user report
-- 2026-11-21: 44 typed, 7 queued), the counter does not. A click puts the recipe picked there into CraftBuddy's queue
-- (Queue.lua) that many times; a right click takes it out again. The counter starts at one and keeps its number. The button is CraftBuddy's own, parented to the window's recipe details (Compat.GetRecipeForm): nothing
-- of the window is replaced or hooked. It is made the first time the switch is on and the window has loaded; off, it
-- hides and nothing listens (ADR-072).
local ADDON_NAME, ns = ...

local Util, Compat = ns.Util, ns.Compat
local L = ns.L
local ipairs, type, math_max, math_floor, tonumber = ipairs, type, math.max, math.floor, tonumber

local Professions = ns.Modules.Professions
local QueueButton = {}
Professions.QueueButton = QueueButton

local OWNER = "Professions.QueueButton"
QueueButton.MARGIN = 14 -- from the details' left edge, as far as Track Recipe sits from the right one
QueueButton.FALLBACK_Y = 10 -- from the details' bottom when the Track Recipe box is not found

local watching = false
local button, counter

local function on()
  local m = Professions.Module
  local guide = m.db.guide
  return m.enabled and guide and guide.enabled == true and guide.queueButton ~= false and not ns.Integrations:IsSafeMode()
end

-- How many crafts a click queues (pure): the window's count, at least one.
function QueueButton.CountFrom(value)
  return math_max(1, math_floor(tonumber(value) or 1))
end

-- The recipe picked in the window: spell, name, skill line; nil when none is.
local function picked()
  local spell, name = Compat.GetSelectedRecipe()
  if not spell then return nil end
  return spell, name or Compat.GetSpellName(spell) or ("#" .. spell), Compat.GetTradeSkillLine()
end

-- Level with the Track Recipe box, at the details' left.
local function place()
  local form, track = Compat.GetRecipeForm()
  if not form or not button then return end
  local y = QueueButton.FALLBACK_Y
  local bottom = track and track:GetBottom()
  local formBottom = type(form.GetBottom) == "function" and form:GetBottom()
  if type(bottom) == "number" and type(formBottom) == "number" then
    local trackHeight = type(track.GetHeight) == "function" and track:GetHeight() or 0
    y = bottom - formBottom + (trackHeight - button:GetHeight()) / 2
  end
  button:ClearAllPoints()
  button:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", QueueButton.MARGIN, y)
end

local function showTip(self)
  local spell, name = picked()
  local lines = { { L.QUEUE_BUTTON, "text.primary" }, { L.QUEUE_BUTTON_TIP, "text.secondary", true } }
  if spell then
    local queued = Professions.Queue:Queued(spell)
    lines[#lines + 1] = { spacer = true }
    lines[#lines + 1] = { name, "text.primary", right = queued > 0 and L:F("GUIDE_IN_QUEUE", { n = queued }) or L.QUEUE_BUTTON_NONE,
      rightToken = queued > 0 and "success" or "text.muted" }
  end
  ns.UI.Tooltip:Show(self, "ANCHOR_TOP", lines)
end

local function click(self, mouseButton)
  local spell, name, line = picked()
  if not spell then
    Util.Print(L.QUEUE_BUTTON_NOTHING)
    return
  end
  local Queue = Professions.Queue
  if mouseButton == "RightButton" then
    for _, row in ipairs(Queue:List()) do
      if row.entry.spell == spell then
        Queue:Remove(row.index)
        Util.Print(L:F("QUEUE_BUTTON_REMOVED", { name = name }))
        break
      end
    end
  else
    local count = QueueButton.CountFrom(counter and counter:GetValue())
    local e = Queue:Add(spell, count, line, name)
    Util.Print(L:F("QUEUE_BUTTON_ADDED", { name = name, n = count, total = e and e.count or count }))
  end
  ns.UI.Widgets.Flash(self, 0.3)
  if ns.UI.Tooltip:IsOwnedBy(self) then showTip(self) end
end

local function make()
  if button then return button end
  local form = Compat.GetRecipeForm()
  if not form then return nil end
  button = ns.UI.Button:Create(form, { textKey = "QUEUE_BUTTON", onClick = click })
  button:SetFrameLevel((form:GetFrameLevel() or 1) + 5)
  counter = ns.UI.NumberBox:Create(button, { min = 1, max = 9999, value = 1, arrows = true, tooltipKey = "QUEUE_BUTTON_COUNT_TIP" })
  counter:SetPoint("LEFT", button, "RIGHT", ns.UI.Theme.space[2], 0)
  button:HookScript("OnEnter", showTip)
  button:HookScript("OnLeave", function(self) if ns.UI.Tooltip:IsOwnedBy(self) then ns.UI.Tooltip:Hide() end end)
  button:HookScript("OnShow", function() Util.SafeCallAs("professions:queueButton", place) end)
  place()
  return button
end

local function follow()
  if not on() then return end
  if make() then
    button:Show()
    place()
  end
end

-- Follows the settings.
function QueueButton:Refresh()
  if on() and not watching then
    watching = true
    ns.Events:On("ADDON_LOADED", function() Util.SafeCallAs("professions:queueButton", follow) end, OWNER) -- the window loads on demand
    ns.Events:On("TRADE_SKILL_SHOW", function() Util.SafeCallAs("professions:queueButton", follow) end, OWNER)
    follow()
  elseif not on() and watching then
    watching = false
    ns.Events:OffAll(OWNER)
    if button then button:Hide() end
  end
end

-- For tests and /craftbuddy debug.
function QueueButton:GetState()
  return { on = on(), watching = watching, made = button ~= nil, shown = button ~= nil and button:IsShown(),
    count = counter and counter:GetValue() or nil }
end

-- For tests: the counter beside the button.
function QueueButton:GetCounter()
  return counter
end
