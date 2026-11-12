-- Marks on nameplates (docs/15-FEATURE-QUESTS.md §Nameplate görev işareti, ADR-021, ADR-024):
-- Nestie's own small frame on a unit's nameplate, a glyph and an optional number, and when the
-- player asks for it a tinted health bar. The nameplate is only read (to parent and anchor to),
-- so the mark works with Blizzard's nameplates and with Plater, Platynator, ElvUI or Kui alike.
--
--   ns.UI.NameplateMarkers:Set("nameplate3", { icon = "sword", token = "quest.kill", text = "5",
--     position = "left" | "right" | "top", size = 16, gap = 8, tint = "quest.tint" | nil })
--                                                          -- false when the unit has no nameplate
--   ns.UI.NameplateMarkers:Clear("nameplate3")
--   ns.UI.NameplateMarkers:ClearAll()
--
-- The mark is parented to the nameplate, so it hides with it. It anchors to Blizzard's name text
-- when Blizzard's unit frame shows, otherwise to the nameplate itself (an addon replaced the unit
-- frame); every anchor is set inside SafeCall and falls back to the nameplate. It takes no mouse.
--
-- Tint (ADR-024): only Blizzard's own health bar, only its colour. Blizzard colours the bar in
-- CompactUnitFrame_UpdateHealthColor; one hook paints it again after that call while the unit
-- frame is tinted (one table lookup for every other frame). Nothing is written into Blizzard's
-- tables. A nameplate an addon draws is that addon's: it keeps its colour.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local pairs, type, pcall, table_remove = pairs, type, pcall, table.remove

local Markers = {}
ns.UI.NameplateMarkers = Markers

local active = {} -- unit -> marker
local pool = {}

local function newMarker()
  local m = CreateFrame("Frame", nil, UIParent)
  m:EnableMouse(false)
  m.icon = m:CreateTexture(nil, "OVERLAY")
  m.icon:SetPoint("CENTER", m, "CENTER", 0, 0)
  m.text = m:CreateFontString(nil, "OVERLAY")
  m.text:SetFontObject(Theme.font("numeric"))
  m.text:SetShadowOffset(1, -1)
  return m
end

-- What to anchor to on a nameplate: Blizzard's name while its unit frame shows, else the plate.
local function anchorOf(plate)
  local frame = plate.UnitFrame
  local ok, shown = pcall(function() return frame and frame:IsShown() and frame.name end)
  if ok and shown then return shown, true end
  return plate, false
end

-- point, relative point, x and y direction of the gap to the nameplate, per position.
local POINTS = {
  left = { "RIGHT", "LEFT", -1, 0 },
  right = { "LEFT", "RIGHT", 1, 0 },
  top = { "BOTTOM", "TOP", 0, 1 },
}

Markers.GAP = Theme.space[2] -- px between the mark and the nameplate's border when spec.gap is nil

local function place(m, plate, position, gap)
  local anchor = anchorOf(plate)
  local p = POINTS[position] or POINTS.left
  gap = gap or Markers.GAP
  m:ClearAllPoints()
  local ok = pcall(m.SetPoint, m, p[1], anchor, p[2], p[3] * gap, p[4] * gap)
  if not ok then
    m:ClearAllPoints()
    m:SetPoint(p[1], plate, p[2], p[3] * gap, p[4] * gap)
  end
end

-- The glyph sits next to the nameplate and the number on its far side: [5 ⚔]|plate| for the
-- left, |plate|[⚔ 5] for the right and above.
local function layout(m, spec)
  local size = spec.size or Theme.icon.inline
  local gap = Theme.space[1] / 2
  m.icon:SetSize(size, size)
  m.icon:SetTexture(Theme.texture(spec.icon))
  m.glyph = spec.icon
  Widgets.Paint(m.icon, spec.token or "accent")
  m.text:SetText(spec.text or "")
  m.text:SetShown(spec.text ~= nil)
  Widgets.TextColor(m.text, spec.token or "accent")
  local textWidth = spec.text and (Widgets.TextWidth(m.text) + gap) or 0
  m:SetSize(size + textWidth, size)
  m.icon:ClearAllPoints()
  m.text:ClearAllPoints()
  if spec.position == "left" or spec.position == nil then
    m.icon:SetPoint("RIGHT", m, "RIGHT", 0, 0)
    m.text:SetPoint("RIGHT", m.icon, "LEFT", -gap, 0)
  else
    m.icon:SetPoint("LEFT", m, "LEFT", 0, 0)
    m.text:SetPoint("LEFT", m.icon, "RIGHT", gap, 0)
  end
end

---------------------------------------------------------------------------
-- Health bar tint (Blizzard's nameplates only)
---------------------------------------------------------------------------

local tinted = {} -- Blizzard unit frame -> colour token, while tinted
local base = {} -- Blizzard unit frame -> { r, g, b } its bar had before the tint
local hooked = false

-- Blizzard's unit frame of a nameplate while it shows (no addon replaced it) with a health bar.
local function blizzardFrame(plate)
  local ok, frame = pcall(function()
    local f = plate.UnitFrame
    if f and f:IsShown() and f.healthBar then return f end
  end)
  return ok and frame or nil
end

-- A unit another player tagged gives no credit: Blizzard's grey stays.
local function paint(frame)
  local token = tinted[frame]
  if not token or Compat.UnitIsTapDenied(frame.unit) then return end
  frame.healthBar:SetStatusBarColor(Theme.color(token))
end

local function hook()
  if hooked or type(CompactUnitFrame_UpdateHealthColor) ~= "function" then return end
  hooked = true
  hooksecurefunc("CompactUnitFrame_UpdateHealthColor", function(frame)
    if tinted[frame] then Util.SafeCallAs("nameplates:tint", paint, frame) end
  end)
end

local function tint(frame, token)
  if tinted[frame] == token then return end
  if not tinted[frame] then
    local r, g, b = frame.healthBar:GetStatusBarColor()
    base[frame] = { r, g, b }
  end
  tinted[frame] = token
  hook()
  paint(frame)
end

-- Gives the bar Blizzard's colour back: the one Blizzard last set (kept on the bar), else the
-- one it had before the tint.
local function untint(frame)
  if not tinted[frame] then return end
  tinted[frame] = nil
  local bar, c = frame.healthBar, base[frame]
  base[frame] = nil
  local r, g, b = bar.r, bar.g, bar.b
  if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
    if not c then return end
    r, g, b = c[1], c[2], c[3]
  end
  if r and g and b then bar:SetStatusBarColor(r, g, b) end
end

local function setTint(m, plate, token)
  local frame = token and blizzardFrame(plate)
  if m.tinted and m.tinted ~= frame then
    Util.SafeCallAs("nameplates:tint", untint, m.tinted)
    m.tinted = nil
  end
  if frame then
    Util.SafeCallAs("nameplates:tint", tint, frame, token)
    m.tinted = frame
  end
end

---------------------------------------------------------------------------
-- Marks
---------------------------------------------------------------------------

-- Puts (or updates) the mark of a unit; false when the unit has no nameplate we may use.
function Markers:Set(unit, spec)
  local plate = Compat.GetNamePlate(unit)
  if not plate then
    self:Clear(unit)
    return false
  end
  local m = active[unit]
  if not m then
    m = table_remove(pool) or newMarker()
    active[unit] = m
  end
  local ok = Util.SafeCallAs("nameplates:mark", function()
    if m.plate ~= plate then
      m:SetParent(plate)
      m.plate = plate
    end
    layout(m, spec)
    place(m, plate, spec.position, spec.gap)
    m:Show()
  end)
  if not ok then
    self:Clear(unit)
    return false
  end
  setTint(m, plate, spec.tint)
  return true
end

function Markers:Clear(unit)
  local m = active[unit]
  if not m then return end
  active[unit] = nil
  setTint(m, m.plate, nil)
  m:Hide()
  m:ClearAllPoints()
  m:SetParent(UIParent)
  m.plate = nil
  pool[#pool + 1] = m
end

function Markers:ClearAll()
  for unit in pairs(active) do self:Clear(unit) end
end

-- The mark of a unit, nil without one (tests).
function Markers:Get(unit)
  return active[unit]
end

function Markers:Count()
  local n = 0
  for _ in pairs(active) do n = n + 1 end
  return n
end

-- The colour token a Blizzard unit frame is tinted with, nil when it is not (tests).
function Markers:TintOf(frame)
  return tinted[frame]
end
