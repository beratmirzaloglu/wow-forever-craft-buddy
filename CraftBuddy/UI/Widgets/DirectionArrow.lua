-- DirectionArrow (04 §3): a small arrow from the player towards a target, turned by where the
-- player faces (SetRotation), so "up" means straight ahead. 12 px in rows, 16 px when large,
-- 24 px on the HUD (Nav Pill).
-- Hidden while the game gives no facing (dungeons). One shared driver turns every visible arrow
-- when the facing changes; it runs only while some arrow with a bearing is shown.
--
--   local arrow = ns.UI.DirectionArrow:Create(parent, { size = "large" })
--   arrow:SetBearing(result.bearing)   -- radians from north, counterclockwise (Geo); nil hides it
local ADDON_NAME, ns = ...

local Theme, Widgets, Compat, Util = ns.UI.Theme, ns.UI.Widgets, ns.Compat, ns.Util
local pairs, next = pairs, next

local DirectionArrow = {}
ns.UI.DirectionArrow = DirectionArrow

local active = setmetatable({}, { __mode = "k" }) -- arrows with a bearing that may be on screen
local driver
local lastFacing

local Methods = {}

-- Points the arrow for a facing; without a bearing or a facing only the frame stays.
function Methods:Apply(facing)
  if self.bearing == nil or facing == nil then
    self.rotation = nil
    self.texture:Hide()
    return
  end
  self.rotation = ns.Services.Geo.Pure.RelativeBearing(self.bearing, facing)
  self.texture:SetRotation(self.rotation)
  self.texture:Show()
end

function Methods:SetBearing(bearing)
  self.bearing = bearing
  if bearing == nil then
    active[self] = nil
  else
    active[self] = true
    DirectionArrow.Wake()
  end
  self:Apply(Compat.GetPlayerFacing())
end

function Methods:GetBearing()
  return self.bearing
end

-- One driver step: turns the visible arrows when the facing changed (or always with force) and
-- forgets the hidden ones; stops itself once none is left.
function DirectionArrow.Tick(force)
  local facing = Compat.GetPlayerFacing()
  for arrow in pairs(active) do
    if not arrow:IsVisible() then
      active[arrow] = nil
    elseif force or facing ~= lastFacing then
      arrow:Apply(facing)
    end
  end
  lastFacing = facing
  if next(active) == nil and driver then driver:Hide() end
end

function DirectionArrow.Wake()
  if not driver then
    driver = CreateFrame("Frame")
    driver:SetScript("OnUpdate", function() Util.SafeCallAs("directionarrow:tick", DirectionArrow.Tick) end)
  end
  driver:Show()
end

-- true while the driver runs (tests, /craftbuddy debug).
function DirectionArrow.IsRunning()
  return driver ~= nil and driver:IsShown() == true
end

local function onShow(self)
  if self.bearing ~= nil then
    active[self] = true
    DirectionArrow.Wake()
    self:Apply(Compat.GetPlayerFacing())
  end
end

local SIZES = { large = "arrowLarge", hud = "arrowHud" }

-- opts: size ("small" | "large" | "hud"), token (default text.secondary)
function DirectionArrow:Create(parent, opts)
  opts = opts or {}
  local size = Theme.size[SIZES[opts.size] or "arrow"]
  local arrow = CreateFrame("Frame", nil, parent)
  Widgets.Mix(arrow, Methods)
  arrow:SetSize(size, size)
  arrow.texture = arrow:CreateTexture(nil, "ARTWORK")
  arrow.texture:SetAllPoints(arrow)
  arrow.texture:SetTexture(Theme.texture("arrow"))
  Widgets.Paint(arrow.texture, opts.token or "text.secondary")
  arrow:SetScript("OnShow", onShow)
  arrow:Apply(nil)
  return arrow
end
