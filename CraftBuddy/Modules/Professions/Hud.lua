-- The session window on the screen (docs/24-FEATURE-PROFESSIONS.md §Oturum penceresi): what the
-- running gathering session has brought so far.
--
--   ┌ [icon] Fishing ───────────── 42:10  ⏸ ■ ┐
--   │ Catches 42 · 60/h · 89% hit             │
--   │ Value 3g 12s · 4g 45s/h                 │
--   │ Fishing 150/225 · +12                   │   the profession's skill, gained this session
--   │ [item]23 [item]12 [item]7 [item]2       │   the most valuable items, with counts
--   └─────────────────────────────────────────┘
--
-- Shown while a session exists (setting hud.enabled), dragged (UI.Movable, modules.Professions.
-- hudPlace), locked and scaled; right-click: pause, stop, lock, settings. A one-second ticker runs
-- the clock only while it shows a running session; the rest paints on CRAFTBUDDY_SESSION_CHANGED.
-- A fishing session that stopped by itself (a weapon went on, P36) stays a minute (Sessions:Finished): the title
-- says it ended, the clock stands at its length, × in place of stop and pause closes it at once.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, tonumber, math_min, math_max, table_concat = ipairs, tonumber, math.min, math.max, table.concat

local Professions = ns.Modules.Professions
local Logic = Professions.Logic

local Hud = {}
Professions.Hud = Hud

local NAME = "CraftBuddySessionHud"
local OWNER = "Professions.Hud"
Hud.DEFAULT_PLACE = { point = "CENTER", relPoint = "CENTER", x = -320, y = 160 }
UI.Movable:Declare("modules.Professions.hudPlace", { labelKey = "SESSION_CARD", icon = "fish", default = Hud.DEFAULT_PLACE, size = { 248, 104 } })
Hud.SCALE_MIN, Hud.SCALE_MAX = 0.7, 1.5
Hud.TICK = 1 -- seconds between clock updates

local hud -- the frame, built the first time it shows
local ticker
local listening = false -- the session's messages (while the module is on)
local hearingItems = false
local ITEMS_OWNER = "Professions.Hud.items"

Hud.RECAP = 1.5 -- seconds the just-caught item's tile shines (catch recap, docs/26 §12.4)
local function M() return Professions.Module end
local function db() return Professions.Module.db end
local function sessions() return Professions.Sessions end

-- What the window shows: the session, or the one that stopped by itself as a stopped session (its record's
-- numbers, the clock at its length), and whether it is that one.
local function shown()
  local s = sessions():Get()
  if s then return s, false end
  local r = sessions():Finished()
  if not r then return nil end
  return { kind = r.kind, catches = r.catches, casts = r.casts, items = r.items, money = r.money,
    skillStart = r.skillFrom, elapsed = r.duration }, true
end
Hud.Shown = shown

local function fontString(parent, token, colorToken, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  Widgets.TextColor(fs, colorToken)
  return fs
end

local function locked()
  return hud ~= nil and hud:IsLocked()
end

local function openMenu(owner)
  if not Compat.has.ContextMenu then return end
  local Menu, s, isLocked = UI.QuickMenu, sessions():Get(), locked()
  MenuUtil.CreateContextMenu(owner or hud, function(_, root)
    Menu.Styled(root:CreateTitle(s and M():KindName(s.kind) or L.SESSION_HUD_TITLE))
    if s then
      Menu.Styled(root:CreateButton(Logic.IsPaused(s) and L.SESSION_RESUME or L.SESSION_PAUSE,
        function() sessions():TogglePause() end))
      Menu.Styled(root:CreateButton(L.SESSION_STOP, function() sessions():Stop() end))
    end
    Menu.Styled(root:CreateButton(isLocked and L.NAV_UNLOCK or L.NAV_LOCK, function() hud:SetLocked(not isLocked) end))
    Menu.Styled(root:CreateButton(L.SESSION_MENU_SETTINGS, function() UI.MainFrame:Open("Professions") end))
  end)
end

-- An item tile with its count, and the item in its tooltip.
local function newItem()
  local size = Theme.size.sessionItem
  local tile = Widgets.IconTile(hud, size)
  tile.count = fontString(tile, "caption", "text.primary", "RIGHT")
  tile.count:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", 1, -1)
  tile:EnableMouse(true)
  UI.Tooltip:Attach(tile, function()
    local item = tile.item
    if not item then return nil end
    local name = Compat.GetItemDisplay(item.itemID)
    local lines = { { name or L:F("ITEM_ID", { id = item.itemID }), "text.primary" } }
    lines[#lines + 1] = { L:F("SESSION_ITEM_COUNT", { count = Util.FormatNumber(item.count) }), "text.secondary" }
    if item.each > 0 then
      local key = item.from == "auction" and "SESSION_ITEM_EACH_AUCTION"
        or item.from == "estimate" and "SESSION_ITEM_EACH_ESTIMATE" or "SESSION_ITEM_EACH_VENDOR"
      lines[#lines + 1] = { L:F(key, { value = Compat.CoinText(item.each) }), "text.secondary" }
      lines[#lines + 1] = { L:F("SESSION_ITEM_TOTAL", { value = Compat.CoinText(item.total) }), "accent" }
    else
      lines[#lines + 1] = { L.SESSION_ITEM_NO_PRICE, "text.muted" }
    end
    return lines
  end, "ANCHOR_TOP")
  return tile
end

local function build()
  local space, size = Theme.space, Theme.size
  hud = UI.Panel:Create(UIParent, { variant = "window", name = NAME, classic = "tooltip" })
  hud:Hide()
  hud:SetFrameStrata("MEDIUM")
  hud:SetClampedToScreen(true)
  hud:SetWidth(size.sessionWidth)
  UI.Movable:Attach(hud, { key = M().PATH .. "hudPlace", default = Hud.DEFAULT_PLACE })

  hud.header = CreateFrame("Frame", nil, hud)
  hud.header:SetPoint("TOPLEFT", hud, "TOPLEFT", space[2], -space[2])
  hud.header:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -space[1], -space[2])
  hud.header:SetHeight(size.sessionHeader)
  hud.header:EnableMouse(true)
  hud:AddDragHandle(hud.header)
  hud.icon = Widgets.IconTile(hud.header, Theme.icon.category)
  hud.icon:SetPoint("LEFT", hud.header, "LEFT", 0, 0)
  hud.stop = UI.IconButton:Create(hud.header, { icon = "stop", tooltipKey = "SESSION_STOP",
    onClick = function()
      if sessions():Get() then
        Util.SafeCallAs("professions:stop", sessions().Stop, sessions())
      else
        Util.SafeCallAs("professions:stop", sessions().Dismiss, sessions()) -- the ended session's ×
      end
    end })
  hud.stop:SetPoint("RIGHT", hud.header, "RIGHT", 0, 0)
  hud.pause = UI.IconButton:Create(hud.header, { icon = "pause", tooltipKey = "SESSION_PAUSE",
    onClick = function() Util.SafeCallAs("professions:pause", sessions().TogglePause, sessions()) end })
  hud.pause:SetPoint("RIGHT", hud.stop, "LEFT", 0, 0)
  hud.clock = fontString(hud.header, "numeric", "text.primary", "RIGHT")
  hud.clock:SetPoint("RIGHT", hud.pause, "LEFT", -space[1], 0)
  hud.title = fontString(hud.header, "strong", "text.primary")
  hud.title:SetPoint("LEFT", hud.icon, "RIGHT", space[2], 0)
  hud.title:SetPoint("RIGHT", hud.clock, "LEFT", -space[2], 0)

  hud.count = fontString(hud, "body", "text.secondary")
  hud.count:SetPoint("TOPLEFT", hud.header, "BOTTOMLEFT", 0, -space[1])
  hud.count:SetPoint("RIGHT", hud, "RIGHT", -space[2], 0)
  hud.value = fontString(hud, "body", "text.secondary")
  hud.value:SetPoint("TOPLEFT", hud.count, "BOTTOMLEFT", 0, -space[1])
  hud.value:SetPoint("RIGHT", hud, "RIGHT", -space[2], 0)
  hud.skill = fontString(hud, "body", "text.secondary")
  hud.skill:SetPoint("TOPLEFT", hud.value, "BOTTOMLEFT", 0, -space[1])
  hud.skill:SetPoint("RIGHT", hud, "RIGHT", -space[2], 0)
  hud.items = {}

  hud:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" then Util.SafeCallAs("professions:menu", openMenu, self) end
  end)
  hud.header:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then Util.SafeCallAs("professions:menu", openMenu, hud.header) end
  end)
  UI.Tooltip:Attach(hud.header, function()
    local lines = { { L.SESSION_HUD_TITLE, "text.primary" } }
    if not sessions():Get() and sessions():Finished() then lines[#lines + 1] = { L.SESSION_HUD_ENDED_HINT, "text.secondary", true } end
    lines[#lines + 1] = { locked() and L.NAV_HINT_LOCKED or L.NAV_HINT, "text.muted" }
    return UI.Tooltip.Signature(lines, "SESSION_HUD_TITLE")
  end, "ANCHOR_TOP")
end

---------------------------------------------------------------------------
-- Painting
---------------------------------------------------------------------------

local function countLine(s, elapsed)
  local parts = { L:F("SESSION_COUNT_" .. s.kind:upper(), { count = Util.FormatNumber(s.catches or 0) }) }
  local perHour = Logic.PerHour(s.catches or 0, elapsed)
  if perHour then parts[#parts + 1] = L:F("SESSION_PER_HOUR", { value = Util.FormatNumber(perHour) }) end
  if s.kind == "fishing" then
    local hit = Logic.HitRate(s.catches, s.casts)
    if hit then parts[#parts + 1] = L:F("SESSION_HIT_RATE", { percent = L:F("VALUE_PERCENT", { value = hit }) }) end
  end
  return table_concat(parts, L.LIST_SEPARATOR)
end

-- "Fishing 150/225 · +12 · Expert at the trainer", or nil without the profession. The session's
-- start rank is filled in once the client knows it.
local function skillLine(s)
  local rank, max = M():KindSkill(s.kind)
  if not rank then return nil end
  if s.skillStart == nil then s.skillStart = rank end
  local parts = { L:F("SESSION_SKILL", { name = M():KindName(s.kind), rank = rank, max = max or rank }) }
  local gain = Logic.SkillGain(s.skillStart, rank)
  if gain > 0 then parts[#parts + 1] = L:F("SESSION_SKILL_GAIN", { count = gain }) end
  local nextRank = Logic.NextRank(rank, max, ns.Services.Player:GetLevel(), ns.Data.ProfessionTiers)
  if nextRank then parts[#parts + 1] = L:F("SESSION_SKILL_TRAIN", { rank = L:Term("RANK_" .. nextRank) }) end
  return table_concat(parts, L.LIST_SEPARATOR)
end

local function valueLine(total, elapsed)
  local text = L:F("SESSION_VALUE", { value = Compat.CoinText(total) })
  local perHour = Logic.PerHour(total, elapsed)
  if perHour then text = text .. L.LIST_SEPARATOR .. L:F("SESSION_PER_HOUR", { value = Compat.CoinText(perHour) }) end
  return text
end

-- The clock and the two lines; the worth as last valued (Hud:Paint values the items again).
local function paintClock(s)
  local elapsed = Logic.Elapsed(s, Compat.Epoch())
  hud.clock:SetText(Logic.Clock(elapsed))
  hud.count:SetText(countLine(s, elapsed))
  hud.value:SetText(valueLine(hud.total or 0, elapsed))
end

-- Paints the session: title, clock, lines and the item tiles at today's prices; sizes the window.
function Hud:Paint()
  local s, ended = shown()
  if not (hud and s) then return end
  local space, size = Theme.space, Theme.size
  local paused = Logic.IsPaused(s)
  hud.icon:SetIcon(M():KindIcon(s.kind))
  local title = M():KindName(s.kind)
  if ended then
    title = L:F("SESSION_TITLE_ENDED", { kind = title })
  elseif paused then
    title = L:F("SESSION_TITLE_PAUSED", { kind = title })
  end
  hud.title:SetText(title)
  Widgets.TextColor(hud.clock, paused and "text.muted" or "text.primary")
  hud.pause:SetShown(not ended)
  hud.pause:SetIcon(paused and "play" or "pause")
  UI.Tooltip:Attach(hud.pause, paused and "SESSION_RESUME" or "SESSION_PAUSE", "ANCHOR_TOP")
  hud.stop:SetIcon(ended and "close" or "stop")
  UI.Tooltip:Attach(hud.stop, ended and "ACTION_CLOSE" or "SESSION_STOP", "ANCHOR_TOP")
  hud.clock:ClearAllPoints()
  hud.clock:SetPoint("RIGHT", ended and hud.stop or hud.pause, "LEFT", -Theme.space[1], 0)
  local valued, total = sessions():Valued(s)
  hud.total = total
  paintClock(s)
  local skill = skillLine(s)
  hud.skill:SetText(skill or "")
  hud.skill:SetShown(skill ~= nil)
  local itemsBelow = skill and hud.skill or hud.value
  local shown = math_min(#valued, Logic.TOP_ITEMS)
  for i = #hud.items + 1, shown do hud.items[i] = newItem() end
  local tileSize = size.sessionItem
  for i, tile in ipairs(hud.items) do
    local item = valued[i]
    if i <= shown and item then
      local _, _, icon = Compat.GetItemDisplay(item.itemID)
      tile:SetIcon(icon)
      tile.count:SetText(Util.FormatNumber(item.count))
      tile.item = item
      local last = sessions().lastCatch
      if last and last.itemID == item.itemID and last ~= tile.flashed and GetTime() - last.at < Hud.RECAP then
        tile.flashed = last
        Widgets.Flash(tile, Hud.RECAP)
      end
      tile:ClearAllPoints()
      tile:SetPoint("TOPLEFT", itemsBelow, "BOTTOMLEFT", (i - 1) * (tileSize + space[1]), -space[2])
      tile:Show()
    else
      tile.item = nil
      tile:Hide()
    end
  end
  local height = space[2] + size.sessionHeader + space[1] + Widgets.TextHeight(hud.count) + space[1]
    + Widgets.TextHeight(hud.value) + space[2]
  if skill then height = height + Widgets.TextHeight(hud.skill) + space[1] end
  if shown > 0 then height = height + tileSize + space[2] end
  hud:SetHeight(math_max(height, size.sessionHeader + 2 * space[2]))
end

---------------------------------------------------------------------------
-- Showing and hiding
---------------------------------------------------------------------------

local function tick()
  Util.SafeCallAs("professions:hud", Hud.Paint, Hud)
end

-- Every second: the clock and the rates only.
local function tickClock()
  local s = sessions():Get()
  if hud and s then Util.SafeCallAs("professions:clock", paintClock, s) end
end

local function clock(on)
  if on and not ticker then
    ticker = C_Timer.NewTicker(Hud.TICK, tickClock)
  elseif not on and ticker then
    ticker:Cancel()
    ticker = nil
  end
end

local function goLive()
  if listening then return end
  listening = true
  ns.Bus:Listen(Professions.Sessions.MESSAGE, function() Hud:Refresh() end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", tick, OWNER)
end

local function goQuiet()
  if not listening then return end
  listening = false
  ns.Bus:UnlistenAll(OWNER)
end

-- While shown: an item's icon and price arrive once the client's cache loads it, and a skill-up.
local function hearItems(on)
  if on and not hearingItems then
    hearingItems = ns.Events:On("ITEM_DATA_LOAD_RESULT", tick, ITEMS_OWNER) and true or false
    ns.Events:On("SKILL_LINES_CHANGED", tick, ITEMS_OWNER)
  elseif not on and hearingItems then
    hearingItems = false
    ns.Events:OffAll(ITEMS_OWNER)
  end
end

local function clampScale(scale)
  return math_min(Hud.SCALE_MAX, math_max(Hud.SCALE_MIN, tonumber(scale) or 1))
end

-- Shows the window while a session exists and the settings allow it; else hides it and stops
-- listening. The session message is heard while the module is on, so a new session shows it.
function Hud:Refresh()
  local m = M()
  local s = m:IsEnabled() and shown()
  local visible = s and db().hud.enabled ~= false and not ns.Integrations:IsSafeMode()
  if m:IsEnabled() then goLive() else goQuiet() end
  if not visible then
    clock(false)
    hearItems(false)
    if hud then
      if UI.Tooltip:IsOwnedBy(hud.header) then UI.Tooltip:Hide() end
      hud:Hide()
    end
    return
  end
  if not hud then build() end
  hud:SetScale(clampScale(db().hud.scale))
  hud:ApplyPlace()
  hud:Show()
  hearItems(true)
  self:Paint()
  clock(not Logic.IsPaused(s))
end

-- Back to the default place (the lock stays).
function Hud:ResetPlace()
  if hud then return hud:ResetPlace() end
  local place, default = db().hudPlace, Hud.DEFAULT_PLACE
  place.point, place.relPoint, place.x, place.y = default.point, default.relPoint, default.x, default.y
end

---------------------------------------------------------------------------
-- Test access
---------------------------------------------------------------------------

function Hud:GetFrame()
  return hud
end

function Hud:IsShown()
  return hud ~= nil and hud:IsShown() == true
end

function Hud:IsTicking()
  return ticker ~= nil
end
