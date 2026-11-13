-- Minimap button (docs/04-UI-UX.md §4.4, 12 §3). When another addon has loaded LibDBIcon-1.0
-- (and LibDataBroker), the button comes from LibDBIcon, so button collectors and minimap addons
-- (MinimapButtonButton, ElvUI, SexyMap) know it. Otherwise CraftBuddy draws its own standard 31 px
-- round button, CraftBuddyMinimapButton, dragged around the minimap's rim.
--
-- Both read settings.minimapButton ({ hide, minimapPos }, minimapPos in degrees, LibDBIcon's own
-- format), so the button keeps its place when it moves from one to the other. Hidden by
-- settings.minimapButton.hide; CraftBuddy's own button also hides in safe mode, so nothing of CraftBuddy
-- sits on the minimap then (/craftbuddy still opens the window).
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local Launcher = ns.UI.Launcher
local L = ns.L
local math_cos, math_sin, math_rad, math_deg, math_sqrt, math_max, math_min, math_atan2 =
  math.cos, math.sin, math.rad, math.deg, math.sqrt, math.max, math.min, math.atan2
local type, tonumber = type, tonumber

local MinimapButton = {}
ns.UI.MinimapButton = MinimapButton

local Pure = {}
MinimapButton.Pure = Pure

MinimapButton.NAME = "CraftBuddyMinimapButton"
MinimapButton.DEFAULT_POS = 215
local OWNER = "UI.MinimapButton"
local SIZE = 31
local RIM = 5 -- pixels outside the minimap's edge (as LibDBIcon)
local SQUARE_CORNER = 10 -- how far square corners are pulled in
-- The standard minimap button art, as LibDBIcon draws it (so skins treat both alike).
local ART = {
  border = "Interface\\Minimap\\MiniMap-TrackingBorder", borderSize = 53,
  background = "Interface\\Minimap\\UI-Minimap-Background", backgroundSize = 20,
  highlight = "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight",
  iconSize = 17,
}

---------------------------------------------------------------------------
-- Pure: where the button sits
---------------------------------------------------------------------------

-- Offset from the minimap's centre for an angle (degrees, 0 = east, counterclockwise). A round
-- minimap ("ROUND" or nil) puts it on a circle; any other shape slides it along the square's edge.
function Pure.Offset(angle, halfWidth, halfHeight, shape)
  local rad = math_rad(tonumber(angle) or MinimapButton.DEFAULT_POS)
  local x, y = math_cos(rad), math_sin(rad)
  local w, h = halfWidth + RIM, halfHeight + RIM
  if shape == nil or shape == "ROUND" then return x * w, y * h end
  local dw, dh = math_sqrt(2 * w * w) - SQUARE_CORNER, math_sqrt(2 * h * h) - SQUARE_CORNER
  return math_max(-w, math_min(x * dw, w)), math_max(-h, math_min(y * dh, h))
end

-- Angle in degrees [0, 360) of point (px, py) seen from (cx, cy).
function Pure.Angle(cx, cy, px, py)
  return math_deg(math_atan2(py - cy, px - cx)) % 360
end

---------------------------------------------------------------------------
-- LibDBIcon
---------------------------------------------------------------------------

local viaLibrary = false -- the "libdbicon" integration is on

function MinimapButton.Library()
  if type(LibStub) ~= "table" then return nil end
  local ok, lib = pcall(LibStub, "LibDBIcon-1.0", true)
  if ok then return lib end
end

local function settings()
  local db = ns.DB:Get("settings.minimapButton")
  if type(db) ~= "table" then
    db = { hide = false, minimapPos = MinimapButton.DEFAULT_POS }
    ns.DB:Set("settings.minimapButton", db)
  end
  return db
end

---------------------------------------------------------------------------
-- CraftBuddy's own button
---------------------------------------------------------------------------

local button

local function place()
  local x, y = Pure.Offset(settings().minimapPos, Minimap:GetWidth() / 2, Minimap:GetHeight() / 2,
    Compat.GetMinimapShape())
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

-- While dragging: follows the cursor around the rim.
local function follow()
  local mx, my = Minimap:GetCenter()
  local scale = Minimap:GetEffectiveScale()
  local px, py = GetCursorPosition()
  if not (mx and my and px and py and scale and scale > 0) then return end
  settings().minimapPos = Pure.Angle(mx, my, px / scale, py / scale)
  place()
end

local function dragTooltip()
  return { { L.LAUNCHER_DRAG, "text.muted" } }
end

local function create()
  button = CreateFrame("Button", MinimapButton.NAME, Minimap)
  button:SetSize(SIZE, SIZE)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture(ART.highlight)

  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetSize(ART.borderSize, ART.borderSize)
  border:SetTexture(ART.border)
  border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
  local background = button:CreateTexture(nil, "BACKGROUND")
  background:SetSize(ART.backgroundSize, ART.backgroundSize)
  background:SetTexture(ART.background)
  background:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -5)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetSize(ART.iconSize, ART.iconSize)
  button.icon:SetTexture(Launcher.ICON)
  button.icon:SetPoint("TOPLEFT", button, "TOPLEFT", 7, -6)

  button:SetScript("OnClick", function(self, mouseButton) Launcher.Click(self, mouseButton) end)
  button:SetScript("OnEnter", function(self)
    if not self.dragging then Launcher.ShowTooltip(self, "ANCHOR_LEFT", dragTooltip()) end
  end)
  button:SetScript("OnLeave", function(self) Launcher.HideTooltip(self) end)
  button:SetScript("OnDragStart", function(self)
    self.dragging = true
    Launcher.HideTooltip(self)
    self:SetScript("OnUpdate", follow)
  end)
  button:SetScript("OnDragStop", function(self)
    self.dragging = false
    self:SetScript("OnUpdate", nil)
    ns.DB:Set("settings.minimapButton.minimapPos", math.floor(settings().minimapPos + 0.5))
  end)
end

---------------------------------------------------------------------------
-- Which button shows
---------------------------------------------------------------------------

function MinimapButton:Refresh()
  if not ns.DB:IsReady() then return end
  local hidden = settings().hide == true
  if viaLibrary then
    local lib = self.Library()
    if lib then
      if hidden then lib:Hide(Launcher.BRAND) else lib:Show(Launcher.BRAND) end
    end
  end
  -- the bin holds CraftBuddy's own button too, unless it is kept out on the minimap
  local inBin = ns.UI.ButtonBin and ns.UI.ButtonBin:IsOn() and ns.UI.ButtonBin.Holds(Launcher.BRAND)
  local own = not hidden and not viaLibrary and not inBin and not ns.Integrations:IsSafeMode() and type(Minimap) == "table"
  if own then
    if not button then create() end
    place()
    button:Show()
  elseif button then
    button:Hide()
  end
end

-- Whether LibDBIcon draws CraftBuddy's button (the "libdbicon" integration).
function MinimapButton.ViaLibrary() return viaLibrary end

-- "own" | "library" | nil: which button is on the minimap (tests, /craftbuddy debug).
function MinimapButton:GetKind()
  if button and button:IsShown() then return "own" end
  if viaLibrary and settings().hide ~= true then return "library" end
  return nil
end

function MinimapButton:GetButton()
  return button
end

-- PLAYER_LOGIN, after integrations (Bootstrap).
function MinimapButton:Init()
  self:Refresh()
  local refresh = function() MinimapButton:Refresh() end
  ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if path == "*" or (type(path) == "string" and path:find("^settings%.minimapButton")) then refresh() end
  end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", refresh, OWNER)
end

ns.Integrations:Register({
  id = "libdbicon",
  labelKey = "COMPAT_LIBDBICON",
  detect = function() return MinimapButton.Library() ~= nil and ns.UI.DataBroker.Library() ~= nil end,
  enable = function()
    local lib, object = MinimapButton.Library(), ns.UI.DataBroker:GetObject()
    local registered = lib.IsRegistered and lib:IsRegistered(Launcher.BRAND)
    if not registered then lib:Register(Launcher.BRAND, object, settings()) end
    ns.UI.DataBroker:Use("libdbicon", true)
    viaLibrary = true
    MinimapButton:Refresh()
  end,
  disable = function()
    local lib = MinimapButton.Library()
    if lib and lib.Hide then Util.SafeCallAs("integration:libdbicon:hide", lib.Hide, lib, Launcher.BRAND) end
    ns.UI.DataBroker:Use("libdbicon", false)
    viaLibrary = false
    MinimapButton:Refresh()
  end,
  detail = function() return L.LIBDBICON_DETAIL end,
})
