-- The threat meter on the screen (docs/19-FEATURE-THREAT.md §Görünüm, ADR-026). It looks like the
-- game's own damage meter: the header bar and the shadowed bar track are the client's damage meter
-- atlases (ui-damagemeters-*; Forever draws its own art under those names), the bars are class
-- coloured with the stock bevel, the rank and name sit on the left and the threat on the right.
-- Without those atlases the same shapes are drawn with Theme tokens.
--
--   ┌ Threat · Hogger ───────────────────┐
--   │ [◆] 1. Thrall                 100% │
--   │ [◆] 2. Berat                   92% │   the player's bar turns warning / danger
--   │ OTHER MOBS                         │
--   │ [◆] Gnoll → Anduin             71% │   on a group member who is not the tank: warning
--   └────────────────────────────────────┘
--
-- Other mobs (meter.mobs): the client tells threat only for a mob it has a unit for, so the other
-- mobs of the fight come from the nameplates shown; each row says whom the mob attacks (its
-- class icon) and the player's threat on it (Logic.MobRows). A mob turning to the player sounds
-- the warning too.
--
-- Values follow the threat events, gathered into one read per Meter.DELAY. Only while the player
-- follows a friendly target's mob (nothing reports that mob's threat) a Meter.FOLLOW ticker reads
-- again, in combat. While the meter is hidden nothing listens and nothing ticks.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type, tonumber, math_floor, math_min = ipairs, pairs, type, tonumber, math.floor, math.min

local Threat = ns.Modules.Threat
local Logic = Threat.Logic

local Meter = {}
Threat.Meter = Meter

local NAME = "NestieThreatMeter"
local OWNER = "Threat.Meter"
Meter.DELAY = 0.2 -- seconds: a burst of threat events makes one read
Meter.FOLLOW = 0.5 -- seconds between reads while following a friendly target's mob in combat
Meter.DEFAULT_PLACE = { point = "CENTER", relPoint = "CENTER", x = 320, y = -120 }
UI.Movable:Declare("modules.Threat.place", { labelKey = "THREAT_METER_CARD", icon = "target", default = Meter.DEFAULT_PLACE, size = { 240, 122 } })
Meter.WARNING_SOUND = "RAID_WARNING"
Meter.SCALE_MIN, Meter.SCALE_MAX = 0.7, 1.5

-- The game's damage meter art (Blizzard Style); each is checked once with Compat.HasAtlas.
Meter.ATLAS = {
  header = "ui-damagemeters-header-bar",
  track = "ui-damagemeters-bar-shadowbg",
  edge = "ui-damagemeters-bar-shadowedge",
}
local WHITE = "Interface\\Buttons\\WHITE8X8"
local CLASS_ICONS = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local PET_ICON = "Interface\\Icons\\Ability_Hunter_BeastTraining"

local meter -- the frame, built the first time it shows
local live = false
local listeningMobs = false -- the events of other mobs are heard (meter.mobs while live)
local pending = false
local follower
local preview = false
local lastLevel -- the player's last warning level (Logic.ShouldSound)
local atlas = {} -- name -> true when the client has it (read at build)

local function M() return Threat.Module end
local function db() return Threat.Module.db end
local function mobsOn() return db().meter.mobs ~= false end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------

local function clampScale(scale)
  local s = tonumber(scale) or 1
  if s < Meter.SCALE_MIN then return Meter.SCALE_MIN end
  if s > Meter.SCALE_MAX then return Meter.SCALE_MAX end
  return s
end

-- A texture drawn with an atlas when the client has it, else a white texture painted with a token.
local function art(texture, key, token)
  if atlas[key] then
    texture:SetAtlas(Meter.ATLAS[key])
    texture.nestieToken = nil
    return true
  end
  texture:SetTexture(WHITE)
  Widgets.Paint(texture, token)
  return false
end

local function locked()
  return meter ~= nil and meter:IsLocked()
end

local function openMenu(owner)
  if not Compat.has.ContextMenu then return end
  local Menu = UI.QuickMenu
  local isLocked = locked()
  MenuUtil.CreateContextMenu(owner or meter, function(_, root)
    Menu.Styled(root:CreateTitle(L.THREAT_METER_TITLE))
    Menu.Styled(root:CreateButton(isLocked and L.NAV_UNLOCK or L.NAV_LOCK, function() meter:SetLocked(not isLocked) end))
    Menu.Styled(root:CreateButton(L.THREAT_MENU_SETTINGS, function() UI.MainFrame:Open("Threat") end))
    Menu.Styled(root:CreateButton(L.THREAT_MENU_HIDE, function() ns.DB:Set(M().PATH .. "meter.enabled", false) end))
  end)
end

local function newRow()
  local row = CreateFrame("Frame", nil, meter)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.bar = CreateFrame("StatusBar", nil, row)
  row.bar:SetStatusBarTexture(WHITE)
  row.bar:SetMinMaxValues(0, 1)
  -- The stock track sits 2 px outside the fill on every side, its edge highlight over the fill.
  row.track = row.bar:CreateTexture(nil, "BACKGROUND")
  row.track:SetPoint("TOPLEFT", row.bar, "TOPLEFT", -2, 2)
  row.track:SetPoint("BOTTOMRIGHT", row.bar, "BOTTOMRIGHT", 2, -2)
  art(row.track, "track", "meter.track")
  if atlas.edge then
    row.edge = row.bar:CreateTexture(nil, "OVERLAY", nil, 6)
    row.edge:SetAllPoints(row.track)
    row.edge:SetAtlas(Meter.ATLAS.edge)
  end
  -- The bevel the stock fill art bakes in: a shade over the top of the filled part.
  local fill = row.bar:GetStatusBarTexture()
  if fill then
    row.shade = row.bar:CreateTexture(nil, "ARTWORK", nil, 2)
    row.shade:SetTexture(WHITE)
    row.shade:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
    row.shade:SetPoint("BOTTOMRIGHT", fill, "RIGHT", 0, 0)
    Widgets.Paint(row.shade, "meter.shade")
  end
  row.left = row.bar:CreateFontString(nil, "OVERLAY")
  row.left:SetFontObject(Theme.font("body"))
  row.left:SetJustifyH("LEFT")
  row.left:SetWordWrap(false)
  row.right = row.bar:CreateFontString(nil, "OVERLAY")
  row.right:SetFontObject(Theme.font("numeric"))
  row.right:SetJustifyH("RIGHT")
  row.right:SetPoint("RIGHT", row.bar, "RIGHT", -Theme.space[1], 0)
  row.left:SetPoint("LEFT", row.bar, "LEFT", Theme.space[1], 0)
  row.left:SetPoint("RIGHT", row.right, "LEFT", -Theme.space[1], 0)
  Widgets.TextColor(row.left, "text.primary")
  Widgets.TextColor(row.right, "text.primary")
  return row
end

-- Puts a row y pixels below the window's top.
local function placeRow(row, y, rowHeight)
  local pad, gap = Theme.space[1], Theme.space[1]
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", meter, "TOPLEFT", pad + 2, -y)
  row:SetPoint("TOPRIGHT", meter, "TOPRIGHT", -(pad + 2), -y)
  row:SetHeight(rowHeight)
  row.icon:SetSize(rowHeight, rowHeight)
  row.icon:ClearAllPoints()
  row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
  row.bar:ClearAllPoints()
  row.bar:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", gap, 0)
  row.bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
end

-- Sizes the window and lays its rows out from the settings: the threat rows, then (meter.mobs)
-- the other mobs under their title.
local function layout()
  local m = db().meter
  local size, pad, gap = Theme.size, Theme.space[1], Theme.space[1]
  local width = tonumber(m.width) or 240
  local rowHeight = tonumber(m.rowHeight) or 20
  local count = tonumber(m.rows) or 5
  local mobCount = mobsOn() and (tonumber(m.mobRows) or 3) or 0
  local y = size.meterHeader + pad
  for i = #meter.rows + 1, count do meter.rows[i] = newRow() end
  for i, row in ipairs(meter.rows) do
    placeRow(row, y + (i - 1) * (rowHeight + gap), rowHeight)
    if i > count then row:Hide() end
  end
  y = y + count * (rowHeight + gap)
  meter.mobTitle:ClearAllPoints()
  meter.mobTitle:SetPoint("TOPLEFT", meter, "TOPLEFT", pad + 2, -(y + gap))
  meter.mobTitle:SetShown(mobCount > 0)
  if mobCount > 0 then y = y + size.meterSection end
  for i = #meter.mobRows + 1, mobCount do meter.mobRows[i] = newRow() end
  for i, row in ipairs(meter.mobRows) do
    placeRow(row, y + (i - 1) * (rowHeight + gap), rowHeight)
    if i > mobCount then row:Hide() end
  end
  y = y + mobCount * (rowHeight + gap)
  meter:SetSize(width, y - gap + pad)
  meter.count, meter.mobCount = count, mobCount
end

local function applyLook()
  local m = db().meter
  meter:SetScale(clampScale(m.scale))
  local alpha = (tonumber(m.background) or 70) / 100
  Widgets.Paint(meter.body, "meter.body", alpha)
  meter.body:SetShown(alpha > 0)
end

local function build()
  atlas = {}
  for key, name in pairs(Meter.ATLAS) do atlas[key] = Compat.HasAtlas(name) end
  meter = CreateFrame("Frame", NAME, UIParent)
  meter:Hide()
  meter:SetFrameStrata("MEDIUM")
  meter:SetClampedToScreen(true)
  meter.body = meter:CreateTexture(nil, "BACKGROUND")
  meter.body:SetTexture(WHITE)
  meter.body:SetAllPoints()
  meter.header = CreateFrame("Frame", nil, meter)
  meter.header:SetPoint("TOPLEFT", meter, "TOPLEFT", 0, 0)
  meter.header:SetPoint("TOPRIGHT", meter, "TOPRIGHT", 0, 0)
  meter.header:SetHeight(Theme.size.meterHeader)
  meter.header.bg = meter.header:CreateTexture(nil, "BACKGROUND", nil, 1)
  meter.header.bg:SetAllPoints()
  art(meter.header.bg, "header", "meter.header")
  meter.title = meter.header:CreateFontString(nil, "OVERLAY")
  meter.title:SetFontObject(Theme.font("strong"))
  meter.title:SetJustifyH("LEFT")
  meter.title:SetWordWrap(false)
  meter.title:SetPoint("LEFT", meter.header, "LEFT", Theme.space[2], 0)
  meter.title:SetPoint("RIGHT", meter.header, "RIGHT", -Theme.space[2], 0)
  Widgets.TextColor(meter.title, "text.primary")
  meter.empty = meter:CreateFontString(nil, "OVERLAY")
  meter.empty:SetFontObject(Theme.font("caption"))
  meter.empty:SetPoint("TOP", meter.header, "BOTTOM", 0, -Theme.space[2])
  Widgets.TextColor(meter.empty, "text.muted")
  meter.mobTitle = meter:CreateFontString(nil, "OVERLAY")
  meter.mobTitle:SetFontObject(Theme.font("overline"))
  Widgets.TextColor(meter.mobTitle, "text.muted")
  UI.Text.SetUpper(meter.mobTitle, "THREAT_MOBS_TITLE")
  meter.rows = {}
  meter.mobRows = {}
  UI.Movable:Attach(meter, { key = M().PATH .. "place", default = Meter.DEFAULT_PLACE })
  meter:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" then Util.SafeCallAs("threat:menu", openMenu, self) end
  end)
  UI.Tooltip:Attach(meter.header, function()
    return { { L.THREAT_METER_TITLE, "text.primary" }, { locked() and L.NAV_HINT_LOCKED or L.NAV_HINT, "text.muted" } }
  end, "ANCHOR_TOP")
  meter:AddDragHandle(meter.header)
  meter.header:EnableMouse(true)
  meter.header:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then Util.SafeCallAs("threat:menu", openMenu, meter.header) end
  end)
end

---------------------------------------------------------------------------
-- Painting
---------------------------------------------------------------------------

local function setIcon(row, entry)
  local coords = entry.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[entry.class]
  if coords then
    row.icon:SetTexture(CLASS_ICONS)
    row.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
  else
    row.icon:SetTexture(PET_ICON)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  end
end

local function valueText(entry)
  local percent = L:F("VALUE_PERCENT", { value = math_floor(entry.scaled + 0.5) })
  if db().meter.value ~= "both" or not entry.value then return percent end
  return L:F("THREAT_VALUE_BOTH", { points = Util.FormatNumber(Logic.ThreatPoints(entry.value)), percent = percent })
end

-- Paints the rows; level is the player's warning level (Logic.Level).
local function paint(rows, level)
  for i = 1, meter.count do
    local row, r = meter.rows[i], rows[i]
    if r then
      local e = r.entry
      setIcon(row, e)
      row.bar:SetValue(Logic.Fill(e))
      local fill = row.bar:GetStatusBarTexture()
      if e.isPlayer and level then
        row.bar:SetStatusBarColor(Theme.color(level))
        row.colorToken = level
      elseif e.class then
        row.bar:SetStatusBarColor(Theme.classColor(e.class))
        row.colorToken = "class:" .. e.class
      else
        row.bar:SetStatusBarColor(Theme.color("meter.pet"))
        row.colorToken = "meter.pet"
      end
      if fill and row.shade then row.shade:SetShown(Logic.Fill(e) > 0) end
      row.left:SetText(L:F("THREAT_ROW_NAME", { rank = r.rank, name = e.name or L.THREAT_UNKNOWN }))
      row.right:SetText(valueText(e))
      row.entry = e
      row:Show()
    else
      row.entry = nil
      row:Hide()
    end
  end
end

-- Paints the other mobs' rows (Logic.MobRows): whom each attacks, the player's threat on it.
local function paintMobs(rows)
  for i = 1, meter.mobCount do
    local row, r = meter.mobRows[i], rows[i]
    if r then
      local mob = r.mob
      setIcon(row, { class = mob.targetClass })
      local fill = math_min(1, (mob.scaled or 0) / 100)
      row.bar:SetValue(fill)
      local token = r.alert or "meter.mob"
      row.bar:SetStatusBarColor(Theme.color(token))
      row.colorToken = token
      if row.shade then row.shade:SetShown(fill > 0) end
      row.left:SetText(L:F("THREAT_MOB_ROW", { mob = mob.name or L.THREAT_UNKNOWN, target = mob.target or L.THREAT_UNKNOWN }))
      row.right:SetText(mob.scaled and L:F("VALUE_PERCENT", { value = math_floor(mob.scaled + 0.5) }) or L.THREAT_MOB_OFF_LIST)
      row.mob = r
      row:Show()
    else
      row.mob = nil
      row:Hide()
    end
  end
end

-- Reads the other mobs of the fight from the nameplates shown (not the one the rows are about):
-- mobs attacking someone of the group, and whether the player counts as the tank.
local function gatherMobs(source, entries)
  local tanksShown
  for _, e in ipairs(entries) do
    if e.tanking then tanksShown = e.unit end
  end
  local function tank(unit)
    return Logic.IsTank(Compat.UnitGroupRole(unit), tanksShown ~= nil and Compat.UnitIsUnit(unit, tanksShown))
  end
  local mobs = {}
  for _, unit in ipairs(Compat.GetNamePlateUnits()) do
    if not (source and Compat.UnitIsUnit(unit, source)) and Compat.UnitIsAttackable(unit) then
      local victim = unit .. "target"
      if Compat.UnitInGroup(victim) then
        local _, scaled = Compat.GetThreat("player", unit)
        local onPlayer = Compat.UnitIsUnit(victim, "player")
        mobs[#mobs + 1] = { unit = unit, name = Compat.UnitName(unit), target = Compat.UnitName(victim),
          targetClass = Compat.UnitClassFile(victim), onPlayer = onPlayer, onTank = not onPlayer and tank(victim),
          scaled = scaled }
      end
    end
  end
  return mobs, tank("player")
end

-- Reads the threat table now: source unit, entries.
local function gather()
  local source = Logic.Source({
    target = Compat.UnitIsAttackable("target"), targetTarget = Compat.UnitIsAttackable("targettarget"),
  })
  if not source then return nil, {} end
  local entries = {}
  for _, unit in ipairs(Compat.GetThreatUnits(db().meter.pets ~= false)) do
    local tanking, scaled, raw, value = Compat.GetThreat(unit, source)
    if scaled then
      entries[#entries + 1] = { unit = unit, name = Compat.UnitName(unit), class = Compat.UnitClassFile(unit),
        tanking = tanking, scaled = scaled, raw = raw, value = value, isPlayer = unit == "player" }
    end
  end
  return source, entries
end

local function follow(source)
  local want = live and source == "targettarget" and Compat.InCombat()
  if want and not follower then
    follower = C_Timer.NewTicker(Meter.FOLLOW, function() Util.SafeCallAs("threat:follow", Meter.Update, Meter) end)
  elseif not want and follower then
    follower:Cancel()
    follower = nil
  end
end

-- Reads and paints the meter once.
function Meter:Update()
  if not (meter and meter:IsShown()) then return end
  local source, entries, mob, mobs, playerTank
  if preview then
    local player = ns.Services.Player
    entries = Logic.Sample(Compat.UnitName("player") or L.THREAT_YOU, player:GetClass())
    mob = L.THREAT_PREVIEW_MOB
    mobs = Logic.SampleMobs()
  else
    source, entries = gather()
    mob = source and Compat.UnitName(source)
    if meter.mobCount > 0 then mobs, playerTank = gatherMobs(source, entries) end
  end
  meter.title:SetText(mob and L:F("THREAT_TITLE_MOB", { mob = mob }) or L.THREAT_METER_TITLE)
  local rows = Logic.Rows(entries, meter.count)
  local mobRows = Logic.MobRows(mobs, playerTank, meter.mobCount)
  local warn = db().warn
  local level
  for _, e in ipairs(entries) do
    if e.isPlayer and warn.enabled ~= false then level = Logic.Level(e, warn.at) end
  end
  paint(rows, level)
  paintMobs(mobRows)
  if not preview then
    -- A mob turning to the player sounds like pulling the shown one.
    local heard = level
    if warn.enabled ~= false and mobRows[1] and mobRows[1].alert == "danger" then heard = "danger" end
    if warn.sound ~= false and Logic.ShouldSound(lastLevel, heard) then Compat.PlaySound(Meter.WARNING_SOUND) end
    lastLevel = heard
  end
  local empty = #rows == 0 and (source and L.THREAT_NO_DATA or L.THREAT_NO_TARGET) or nil
  meter.empty:SetText(empty or "")
  meter.empty:SetShown(empty ~= nil)
  follow(source)
end

local function schedule()
  if pending then return end
  pending = true
  C_Timer.After(Meter.DELAY, function()
    pending = false
    Util.SafeCallAs("threat:update", Meter.Update, Meter)
  end)
end
Meter.Schedule = schedule

---------------------------------------------------------------------------
-- Showing and hiding
---------------------------------------------------------------------------

-- UNIT_TARGET while other mobs show: the target's, and a mob with a nameplate turning to someone.
local function onUnitTarget(unit)
  if unit == "target" or (type(unit) == "string" and unit:find("^nameplate")) then schedule() end
end

-- Listens while the meter shows; the other mobs' events only with meter.mobs.
local function goLive()
  local mobs = mobsOn()
  if live and listeningMobs == mobs then return end
  local Events = ns.Events
  Events:OffAll(OWNER)
  ns.Bus:UnlistenAll(OWNER)
  live, listeningMobs = true, mobs
  Events:On("UNIT_THREAT_LIST_UPDATE", schedule, OWNER)
  Events:On("UNIT_THREAT_SITUATION_UPDATE", schedule, OWNER)
  Events:On("PLAYER_TARGET_CHANGED", schedule, OWNER)
  if mobs then
    Events:On("UNIT_TARGET", onUnitTarget, OWNER)
    Events:On("NAME_PLATE_UNIT_ADDED", schedule, OWNER)
    Events:On("NAME_PLATE_UNIT_REMOVED", schedule, OWNER)
  else
    Events:OnUnit("UNIT_TARGET", "target", schedule, OWNER)
  end
  Events:On("GROUP_ROSTER_UPDATE", schedule, OWNER)
  Events:On("UNIT_PET", schedule, OWNER)
  ns.Bus:Listen("NESTIE_LANGUAGE_CHANGED", schedule, OWNER)
end

local function goQuiet()
  if not live then return end
  live, listeningMobs = false, false
  ns.Events:OffAll(OWNER)
  ns.Bus:UnlistenAll(OWNER)
  follow(nil)
  lastLevel = nil
end

-- Shows the meter with the settings, or hides it (Logic.Visible).
function Meter:Refresh()
  local m = M()
  local visible = Logic.Visible({
    module = m:IsEnabled(), enabled = m.db.meter.enabled == true, safeMode = ns.Integrations:IsSafeMode(),
    showWhen = m.db.meter.showWhen, inCombat = Compat.InCombat(), preview = preview,
  })
  if not visible then
    goQuiet()
    if meter then
      if UI.Tooltip:IsOwnedBy(meter.header) then UI.Tooltip:Hide() end
      meter:Hide()
    end
    return
  end
  if not meter then build() end
  layout()
  applyLook()
  meter:ApplyPlace()
  meter:Show()
  if preview then goQuiet() else goLive() end
  self:Update()
end

-- The sample rows on (until switched off or the page closes), so the meter can be placed and
-- styled out of combat.
function Meter:SetPreview(on)
  preview = on == true
  self:Refresh()
end

function Meter:IsPreview()
  return preview
end

---------------------------------------------------------------------------
-- Test access
---------------------------------------------------------------------------

function Meter:GetFrame()
  return meter
end

function Meter:IsShown()
  return meter ~= nil and meter:IsShown() == true
end

-- live: listeners on; following: the follow ticker runs.
function Meter:IsLive()
  return live, follower ~= nil
end
