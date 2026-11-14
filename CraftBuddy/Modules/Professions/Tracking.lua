-- Gathering tracking reminder (docs/24-FEATURE-PROFESSIONS.md §Takip hatırlatıcısı): an icon a little above the
-- middle of the screen while Find Herbs or Find Minerals is known and off in the minimap's tracking menu. Out of
-- combat, alive and off a flight path only. A click on an icon casts it (user request 2026-11-13, as BuffGlow does): each
-- icon has the client's secure action button over it (Compat.CreateSpellButton, type = spell), made out of combat. A
-- secure button cannot be hidden or moved in combat, so the reminder goes away at PLAYER_REGEN_DISABLED itself (before
-- the lockdown), not a moment later, and nothing is drawn until the fight ends. "Set position" on the page drags them
-- (UI.Movable, modules.Professions.trackingPlace); the buttons let the mouse through while moving.
--
-- Listens only while the reminder is on, the module is enabled and safe mode is off.
local ADDON_NAME, ns = ...

local Theme, Widgets, Compat, Util = ns.UI.Theme, ns.UI.Widgets, ns.Compat, ns.Util
local UI = ns.UI
local ipairs = ipairs

local Professions = ns.Modules.Professions
local Tracking = {}
Professions.Tracking = Tracking

-- The gathering tracking abilities (spell IDs; the tracking menu lists Find Herbs as 2383, V11).
Tracking.SPELLS = { 2383, 2580 } -- Find Herbs (Herbalism), Find Minerals (Mining)
Tracking.SIZE = 36
Tracking.DELAY = 0.3 -- tracking and spell events come in bursts
Tracking.DEFAULT_PLACE = { point = "CENTER", relPoint = "CENTER", x = 0, y = 120 }
Tracking.OWNER = "Professions.Tracking"
Tracking.EVENTS = { "MINIMAP_UPDATE_TRACKING", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_CONTROL_LOST",
  "PLAYER_CONTROL_GAINED" }

UI.Movable:Declare("modules.Professions.trackingPlace", { labelKey = "TRACKING_CARD", icon = "spark",
  default = Tracking.DEFAULT_PLACE, size = { 80, 40 } })

Tracking.HIDE_NOW = { PLAYER_REGEN_DISABLED = true }
-- A gold glow breathes around each icon (user report 2026-11-13: the icon looked faint): this much of the icon's size
-- around it, between these alphas; still at Glow.rest when motion is reduced.
Tracking.GLOW = { size = 2.2, low = 0.25, high = 1, rest = 0.7 } -- events that hide the reminder at once (secure buttons)

local frame -- built the first time it shows
local tiles = {}
local listening, pending = false, false
local current = {}

local function M() return Professions.Module end

-- The entries of the tracking list (Compat.GetTrackingSpells) that are a gathering ability and off (pure;
-- tests/professions_tracking_spec.lua). list = { { spellID, name, active } } or nil when it cannot be read.
function Tracking.Missing(list, spells)
  local want = {}
  for _, id in ipairs(spells or Tracking.SPELLS) do want[id] = true end
  local out = {}
  for _, entry in ipairs(list or {}) do
    if entry.spellID and want[entry.spellID] and not entry.active then out[#out + 1] = entry end
  end
  return out
end

local function wanted()
  local m = M()
  return m and m:IsEnabled() and m.db.tracking.enabled == true and not ns.Integrations:IsSafeMode()
end

local function build()
  frame = CreateFrame("Frame", nil, UIParent)
  frame:SetFrameStrata("MEDIUM")
  frame:SetSize(1, 1)
  UI.Movable:Attach(frame, {
    key = M().PATH .. "trackingPlace", default = Tracking.DEFAULT_PLACE, mouse = "editing",
    onEditing = function() Tracking:Render() end,
  })
end

-- A click on the tile casts its spell: the secure button over it, made (and changed) out of combat only.
function Tracking.Clickable(tile, spellID, editing)
  if Compat.InCombat() then return end
  local spell = Compat.GetSpellName(spellID) or spellID
  if not tile.cast then
    tile.cast = Compat.CreateSpellButton(frame, spell)
    if not tile.cast then return end
    tile.cast:SetFrameLevel(tile:GetFrameLevel() + 2)
    tile.cast:HookScript("OnEnter", function(self)
      if self.spellID then
        UI.Tooltip:Show(self, "ANCHOR_BOTTOM", { { Compat.GetSpellName(self.spellID) or "?", "text.primary" },
          { ns.L.TRACKING_CLICK, "text.muted" } })
      end
    end)
    tile.cast:HookScript("OnLeave", function(self) if UI.Tooltip:IsOwnedBy(self) then UI.Tooltip:Hide() end end)
  elseif tile.cast.spellID ~= spellID then
    tile.cast:SetAttribute("spell", spell)
  end
  tile.cast.spellID = spellID
  tile.cast:ClearAllPoints()
  tile.cast:SetAllPoints(tile)
  tile.cast:EnableMouse(not editing) -- moving drags the frame under it
  tile.cast:Show()
end

function Tracking:Render()
  if not frame then return end
  if Compat.InCombat() then return end -- secure buttons on it: nothing moves or hides in combat (hidden before)
  local editing = frame:IsEditing()
  local list = current
  if editing and #list == 0 then list = { { spellID = Tracking.SPELLS[1] } } end
  if #list == 0 then
    for _, tile in ipairs(tiles) do
      tile:Hide()
      if tile.cast then tile.cast:Hide() end
    end
    frame:Hide()
    return
  end
  local size = Tracking.SIZE
  local gap = Theme.space[1]
  for i, entry in ipairs(list) do
    local tile = tiles[i]
    if not tile then
      tile = Widgets.IconTile(frame, size)
      tile.glow = tile:CreateTexture(nil, "BACKGROUND", nil, -1)
      tile.glow:SetTexture(Theme.texture("glow"))
      tile.glow:SetBlendMode("ADD")
      tile.glow:SetPoint("CENTER", tile, "CENTER", 0, 0)
      Widgets.Paint(tile.glow, "accent")
      local group = tile.glow.CreateAnimationGroup and tile.glow:CreateAnimationGroup()
      if group then
        local a = group:CreateAnimation("Alpha")
        a:SetFromAlpha(Tracking.GLOW.low)
        a:SetToAlpha(Tracking.GLOW.high)
        a:SetDuration(Theme.motion.beaconPulse / 2)
        a:SetSmoothing("IN_OUT")
        group:SetLooping("BOUNCE")
        tile.pulse = group
      end
      tiles[i] = tile
    end
    tile.glow:SetSize(size * Tracking.GLOW.size, size * Tracking.GLOW.size)
    if tile.pulse and Theme.motion.enabled then
      if not tile.pulse:IsPlaying() then tile.pulse:Play() end
    else
      tile.glow:SetAlpha(Tracking.GLOW.rest)
    end
    tile:SetTileSize(size)
    tile:SetIcon(Compat.GetSpellIcon(entry.spellID))
    tile:ClearAllPoints()
    tile:SetPoint("TOPLEFT", frame, "TOPLEFT", (i - 1) * (size + gap), 0)
    tile:Show()
    Tracking.Clickable(tile, entry.spellID, editing)
  end
  for i = #list + 1, #tiles do
    tiles[i]:Hide()
    if tiles[i].cast then tiles[i].cast:Hide() end
  end
  frame:SetSize(#list * size + (#list - 1) * gap, size)
  frame:ApplyPlace()
  frame:Show()
end

-- Reads the tracking menu and shows what is missing.
function Tracking:Scan()
  pending = false
  local state = Compat.GetPlayerState()
  if not wanted() or state.combat or state.dead or state.taxi then
    current = {}
  else
    current = Tracking.Missing(Compat.GetTrackingSpells())
  end
  if #current > 0 and not frame then build() end
  self:Render()
end

local function schedule()
  if pending then return end
  pending = true
  C_Timer.After(Tracking.DELAY, function() Util.SafeCallAs("tracking:scan", Tracking.Scan, Tracking) end)
end

-- Starts or stops listening to match the settings.
function Tracking:Refresh()
  local on = wanted()
  if on and not listening then
    for _, event in ipairs(Tracking.EVENTS) do
      if Tracking.HIDE_NOW[event] then
        ns.Events:On(event, function()
          current = {}
          Util.SafeCallAs("tracking:scan", Tracking.Render, Tracking)
        end, Tracking.OWNER)
      else
        ns.Events:On(event, schedule, Tracking.OWNER)
      end
    end
    listening = true
  elseif not on and listening then
    ns.Events:OffAll(Tracking.OWNER)
    listening = false
  end
  self:Scan()
end

function Tracking:Stop()
  if listening then ns.Events:OffAll(Tracking.OWNER) end
  listening = false
  current = {}
  self:Render()
end

-- "Set position" on the page.
function Tracking:SetEditing(editing)
  if not frame then build() end
  frame:SetEditing(editing)
end

function Tracking:IsEditing()
  return frame ~= nil and frame:IsEditing()
end

---------------------------------------------------------------------------
-- Test access
---------------------------------------------------------------------------

function Tracking:IsListening() return listening end
function Tracking:GetFrame() return frame end

function Tracking:GetShown()
  local out = {}
  for _, tile in ipairs(tiles) do
    if tile:IsShown() then out[#out + 1] = tile end
  end
  return out
end

-- Forget everything (tests).
function Tracking:Reset()
  self:Stop()
  frame, tiles, pending = nil, {}, false
end

