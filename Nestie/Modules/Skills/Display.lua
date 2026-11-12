-- The missing buff reminder on the screen (docs/17-FEATURE-SKILLS.md §Gösterim): a row of icons a
-- little above the middle of the screen, one per entry of Logic.Missing, each with a caption under
-- it: time left ("4m") when it is about to run out, how many group members miss it ("3"), the hand
-- of a weapon without its enchant ("Main"). An icon about to run out has a warning rim.
--
-- The row takes no mouse, so clicks go through to the world (UI.Movable, mouse = "editing");
-- "Set position" on the page starts the editing mode: the row shows sample icons with an outline
-- and is dragged; the place is kept in modules.Skills.place.
local ADDON_NAME, ns = ...

local Theme, Widgets, Compat = ns.UI.Theme, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, tonumber, tostring, math_max = ipairs, tonumber, tostring, math.max

local Skills = ns.Modules.Skills
local Logic = Skills.Logic

local Display = {}
Skills.Display = Display

local NAME = "NestieBuffReminder"
Display.DEFAULT_PLACE = { point = "CENTER", relPoint = "CENTER", x = 0, y = 120 }
UI.Movable:Declare("modules.Skills.place", { labelKey = "BUFFS_TITLE", icon = "spark", default = Display.DEFAULT_PLACE, size = { 120, 52 } })
Display.SAMPLE_ICON = 134400 -- question mark, when the class has nothing to show in editing mode

local frame -- built the first time it shows
local tiles = {}
local current = {} -- the last list from the module
local shown = false

local function M() return Skills.Module end

local function iconOf(entry)
  if entry.custom then return entry.custom.icon or Display.SAMPLE_ICON end
  local _, icon = M():DefDisplay(entry.def)
  return icon or Display.SAMPLE_ICON
end

local function captionOf(entry)
  if entry.remaining then
    return Logic.Remaining(entry.remaining, function(key, n) return L:F(key, { n = n }) end)
  end
  if entry.count then return tostring(entry.count) end
  if entry.hand then return entry.hand == "off" and L.BUFFS_HAND_OFF or L.BUFFS_HAND_MAIN end
  return ""
end

-- In editing mode with nothing missing: the class's first known buffs, or question marks.
local function samples()
  local out = {}
  for _, def in ipairs(M():GetDefs()) do
    if #out < 3 and (def.self or def.weapon) then out[#out + 1] = { def = def, reason = "missing" } end
  end
  while #out < 3 do out[#out + 1] = { custom = { icon = Display.SAMPLE_ICON }, reason = "missing" } end
  return out
end

local function newTile()
  local tile = Widgets.IconTile(frame, M().db.buffs.size)
  tile.caption = frame:CreateFontString(nil, "OVERLAY")
  tile.caption:SetFontObject(Theme.font("caption"))
  tile.caption:SetPoint("TOP", tile, "BOTTOM", 0, -Theme.space[1])
  Widgets.TextColor(tile.caption, "text.primary")
  return tile
end

local function build()
  frame = CreateFrame("Frame", NAME, UIParent)
  frame:SetFrameStrata("MEDIUM")
  frame:SetSize(1, 1)
  UI.Movable:Attach(frame, {
    key = M().PATH .. "place", default = Display.DEFAULT_PLACE, mouse = "editing",
    onEditing = function() Display:Render() end,
  })
end

-- Lays the icons out from the left and sizes the row.
function Display:Render()
  if not frame then return end
  local editing = frame:IsEditing()
  local list = (editing and #current == 0) and samples() or current
  if #list == 0 or not (shown or editing) then
    for _, tile in ipairs(tiles) do
      tile:Hide()
      tile.caption:Hide()
    end
    frame:Hide()
    return
  end
  local size = math_max(1, tonumber(M().db.buffs.size) or 36)
  local gap = Theme.space[1]
  for i, entry in ipairs(list) do
    local tile = tiles[i]
    if not tile then
      tile = newTile()
      tiles[i] = tile
    end
    tile:SetTileSize(size)
    tile:SetIcon(iconOf(entry))
    Widgets.Paint(tile.rim, entry.reason == "expiring" and "warning" or "icon.rim")
    tile.caption:SetText(captionOf(entry))
    tile:ClearAllPoints()
    tile:SetPoint("TOPLEFT", frame, "TOPLEFT", (i - 1) * (size + gap), 0)
    tile:Show()
    tile.caption:Show()
    tile.entry = entry
  end
  for i = #list + 1, #tiles do
    tiles[i]:Hide()
    tiles[i].caption:Hide()
    tiles[i].entry = nil
  end
  frame:SetSize(#list * size + (#list - 1) * gap, size + Theme.space[1] + Widgets.TextHeight(tiles[1].caption))
  frame:ApplyPlace()
  frame:Show()
end

-- The module's list (Logic.Missing); an empty list hides the row.
function Display:Show(list)
  if not frame then build() end
  current, shown = list or {}, true
  self:Render()
end

-- Nothing to remind of right now (the editing mode, if on, keeps showing samples).
function Display:Hide()
  shown = false
  if frame then self:Render() end
end

-- "Set position" on the page.
function Display:SetEditing(editing)
  if not frame then build() end
  frame:SetEditing(editing)
end

function Display:IsEditing()
  return frame ~= nil and frame:IsEditing()
end

---------------------------------------------------------------------------
-- Test access
---------------------------------------------------------------------------

function Display:GetFrame()
  return frame
end

function Display:IsShown()
  return frame ~= nil and frame:IsShown() == true
end

-- Shown tiles in order: { tile = Tile, entry, caption = text } (tests).
function Display:GetTiles()
  local out = {}
  for _, tile in ipairs(tiles) do
    if tile:IsShown() then out[#out + 1] = { tile = tile, entry = tile.entry, caption = tile.caption:GetText() } end
  end
  return out
end
