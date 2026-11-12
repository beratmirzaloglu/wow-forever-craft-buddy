-- Button bin (user request, ADR-076), off by default: one round button on the minimap's rim holds the minimap buttons
-- of the addons that use LibDBIcon (most do). A click opens a small grid of them; each works as its own button did
-- (its LibDataBroker click, tooltip). The bin is dragged around the rim like any minimap button
-- (settings.buttonBin.pos, degrees).
--
-- Good neighbour (an exception to "never touch another addon's frame", ADR-076): the addons' buttons are never moved,
-- re-parented or changed; they are only hidden while the bin is on (and kept hidden if their library shows them
-- again), and shown again when it is turned off, unless their own setting hides them. Their saved settings are not
-- written. Buttons that do not come from LibDBIcon stay where they are. CraftBuddy's own button goes in the bin too.
local ADDON_NAME, ns = ...

local Theme, Compat, Util, Widgets = ns.UI.Theme, ns.Compat, ns.Util, ns.UI.Widgets
local L = ns.L
local UI = ns.UI
local ipairs, pairs, type, tostring, table_sort = ipairs, pairs, type, tostring, table.sort

local ButtonBin = {}
UI.ButtonBin = ButtonBin

ButtonBin.NAME = "CraftBuddyButtonBin"
ButtonBin.FLYOUT = "CraftBuddyButtonBinFlyout"
ButtonBin.DEFAULT_POS = 250
ButtonBin.COLUMNS = 5
ButtonBin.CELL = 32
local SIZE, ICON = 31, 18
local OWNER = "UI.ButtonBin"

local bin, flyout
local hidden = {} -- buttons the bin hid -> true
local hooked = {} -- buttons with our OnShow hook
local on = false

local function lib() return UI.MinimapButton.Library() end

local function wanted()
  return ns.DB:IsReady() and ns.DB:Get("settings.buttonBin.enabled") == true and not ns.Integrations:IsSafeMode()
    and type(Minimap) == "table"
end

-- The entries (pure enough to test): { { name, icon, coords, object } } from LibDBIcon's buttons, by name.
function ButtonBin.Entries(objects)
  local out = {}
  for name, button in pairs(objects or {}) do
    local object = type(button) == "table" and button.dataObject
    if object then
      out[#out + 1] = { name = name, icon = object.icon, coords = object.iconCoords, object = object, button = button }
    end
  end
  table_sort(out, function(a, b) return tostring(a.name):lower() < tostring(b.name):lower() end)
  return out
end

local function objects()
  local l = lib()
  return l and type(l.objects) == "table" and l.objects or {}
end

-- Hides an addon's button and keeps it hidden while the bin is on.
local function tuck(button)
  if type(button) ~= "table" or not button.Hide then return end
  if not hooked[button] then
    hooked[button] = true
    button:HookScript("OnShow", function(self) if on and hidden[self] then self:Hide() end end)
  end
  hidden[button] = true
  button:Hide()
end

local function untuck()
  for button in pairs(hidden) do
    hidden[button] = nil
    local db = button.db
    if not (type(db) == "table" and db.hide) then button:Show() end
  end
end

local function tuckAll()
  for _, e in ipairs(ButtonBin.Entries(objects())) do tuck(e.button) end
end

---------------------------------------------------------------------------
-- The flyout: a grid of the buttons
---------------------------------------------------------------------------

local function entryTooltip(cell)
  local object = cell.entry and cell.entry.object
  if not object then return end
  if type(object.OnTooltipShow) == "function" and GameTooltip then
    GameTooltip:SetOwner(cell, "ANCHOR_LEFT")
    Util.SafeCallKeep("buttonbin:tooltip", object.OnTooltipShow, GameTooltip)
    GameTooltip:Show()
  elseif type(object.OnEnter) == "function" then
    Util.SafeCallKeep("buttonbin:enter", object.OnEnter, cell)
  else
    UI.Tooltip:Show(cell, { { cell.entry.name, "text.primary" } }, "ANCHOR_LEFT")
  end
end

local function entryLeave(cell)
  local object = cell.entry and cell.entry.object
  if object and type(object.OnLeave) == "function" then Util.SafeCallKeep("buttonbin:leave", object.OnLeave, cell) end
  if GameTooltip and GameTooltip:IsOwned(cell) then GameTooltip:Hide() end
  if UI.Tooltip:IsOwnedBy(cell) then UI.Tooltip:Hide() end
end

local function newCell(i)
  local cell = CreateFrame("Button", nil, flyout)
  cell:SetSize(ButtonBin.CELL, ButtonBin.CELL)
  cell:RegisterForClicks("AnyUp")
  cell.bg = Widgets.RoundedTexture(cell, "BACKGROUND", "control", 0)
  Widgets.PaintOrHide(cell.bg, nil)
  cell.icon = cell:CreateTexture(nil, "ARTWORK")
  cell.icon:SetSize(ButtonBin.CELL - 8, ButtonBin.CELL - 8)
  cell.icon:SetPoint("CENTER", cell, "CENTER", 0, 0)
  cell:SetScript("OnEnter", function(self) Widgets.PaintOrHide(self.bg, "bg.hover"); entryTooltip(self) end)
  cell:SetScript("OnLeave", function(self) Widgets.PaintOrHide(self.bg, nil); entryLeave(self) end)
  cell:SetScript("OnClick", function(self, mouseButton)
    local object = self.entry and self.entry.object
    if object and type(object.OnClick) == "function" then
      Util.SafeCallKeep("buttonbin:click", object.OnClick, self, mouseButton)
    end
    if mouseButton == "LeftButton" then ButtonBin:Close() end
  end)
  flyout.cells[i] = cell
  return cell
end

local function buildFlyout()
  flyout = UI.Panel:Create(UIParent, { variant = "window", name = ButtonBin.FLYOUT })
  flyout:SetFrameStrata("DIALOG")
  flyout:SetClampedToScreen(true)
  flyout:EnableMouse(true)
  flyout.cells = {}
  flyout.empty = flyout:CreateFontString(nil, "OVERLAY")
  flyout.empty:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(flyout.empty, "text.muted")
  flyout.empty:SetPoint("CENTER", flyout, "CENTER", 0, 0)
  table.insert(UISpecialFrames, ButtonBin.FLYOUT)
  flyout:Hide()
end

function ButtonBin:Open()
  if not bin then return end
  if not flyout then buildFlyout() end
  tuckAll() -- a button made since
  local entries = ButtonBin.Entries(objects())
  if UI.MinimapButton:GetKind() ~= "library" and ns.DB:Get("settings.minimapButton.hide") ~= true then
    local Launcher = UI.Launcher -- CraftBuddy's own button, when it is not LibDBIcon's
    table.insert(entries, 1, { name = Launcher.BRAND, icon = Launcher.ICON, object = {
      OnClick = function(frame, mouseButton) Launcher.Click(frame, mouseButton) end,
      OnEnter = function(frame) Launcher.ShowTooltip(frame, "ANCHOR_LEFT") end,
      OnLeave = function(frame) Launcher.HideTooltip(frame) end } })
  end
  local pad, cell = Theme.space[2], ButtonBin.CELL
  for i, e in ipairs(entries) do
    local c = flyout.cells[i] or newCell(i)
    c.entry = e
    c.icon:SetTexture(e.icon)
    if type(e.coords) == "table" then c.icon:SetTexCoord(e.coords[1], e.coords[2], e.coords[3], e.coords[4])
    else c.icon:SetTexCoord(0, 1, 0, 1) end
    local col, row = (i - 1) % ButtonBin.COLUMNS, math.floor((i - 1) / ButtonBin.COLUMNS)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", flyout, "TOPLEFT", pad + col * (cell + 2), -(pad + row * (cell + 2)))
    c:Show()
  end
  for i = #entries + 1, #flyout.cells do flyout.cells[i]:Hide() end
  local cols = math.max(1, math.min(#entries, ButtonBin.COLUMNS))
  local rows = math.max(1, math.ceil(#entries / ButtonBin.COLUMNS))
  flyout:SetSize(2 * pad + cols * (cell + 2) - 2, 2 * pad + rows * (cell + 2) - 2)
  flyout.empty:SetShown(#entries == 0)
  UI.Text.Set(flyout.empty, "BIN_EMPTY")
  if #entries == 0 then flyout:SetSize(160, 40) end
  -- beside the bin, towards the screen's middle
  local bx, by = bin:GetCenter()
  local sx, sy = UIParent:GetCenter()
  flyout:ClearAllPoints()
  flyout:SetPoint((by or 0) > (sy or 0) and "TOP" or "BOTTOM" .. ((bx or 0) > (sx or 0) and "RIGHT" or "LEFT"), bin,
    ((by or 0) > (sy or 0) and "BOTTOM" or "TOP") .. ((bx or 0) > (sx or 0) and "LEFT" or "RIGHT"), 0, 0)
  flyout:Show()
end

function ButtonBin:Close()
  if flyout then flyout:Hide() end
end

---------------------------------------------------------------------------
-- The bin on the minimap
---------------------------------------------------------------------------

local function settings()
  local db = ns.DB:Get("settings.buttonBin")
  if type(db) ~= "table" then
    ns.DB:Set("settings.buttonBin", { enabled = false, pos = ButtonBin.DEFAULT_POS })
    db = ns.DB:Get("settings.buttonBin")
  end
  return db
end

local function place()
  local x, y = UI.MinimapButton.Pure.Offset(settings().pos or ButtonBin.DEFAULT_POS, Minimap:GetWidth() / 2,
    Minimap:GetHeight() / 2, Compat.GetMinimapShape())
  bin:ClearAllPoints()
  bin:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function follow()
  local mx, my = Minimap:GetCenter()
  local scale = Minimap:GetEffectiveScale()
  local px, py = GetCursorPosition()
  if not (mx and my and px and py and scale and scale > 0) then return end
  settings().pos = UI.MinimapButton.Pure.Angle(mx, my, px / scale, py / scale)
  place()
end

local function create()
  bin = CreateFrame("Button", ButtonBin.NAME, Minimap)
  bin:SetSize(SIZE, SIZE)
  bin:SetFrameStrata("MEDIUM")
  bin:SetFrameLevel(8)
  bin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  bin:RegisterForDrag("LeftButton")
  bin:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local border = bin:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT", bin, "TOPLEFT", 0, 0)
  local background = bin:CreateTexture(nil, "BACKGROUND")
  background:SetSize(20, 20)
  background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  background:SetPoint("TOPLEFT", bin, "TOPLEFT", 7, -5)
  bin.icon = bin:CreateTexture(nil, "ARTWORK")
  bin.icon:SetSize(ICON, ICON)
  bin.icon:SetTexture(Theme.texture("layout"))
  Widgets.Paint(bin.icon, "accent")
  bin.icon:SetPoint("TOPLEFT", bin, "TOPLEFT", 7, -6)
  bin:SetScript("OnClick", function()
    if flyout and flyout:IsShown() then ButtonBin:Close() else ButtonBin:Open() end
  end)
  bin:SetScript("OnEnter", function(self)
    if not self.dragging then
      UI.Tooltip:Show(self, { { L.BIN_TITLE, "text.primary" }, { L.BIN_HINT, "text.muted" } }, "ANCHOR_LEFT")
    end
  end)
  bin:SetScript("OnLeave", function(self) if UI.Tooltip:IsOwnedBy(self) then UI.Tooltip:Hide() end end)
  bin:SetScript("OnDragStart", function(self)
    self.dragging = true
    ButtonBin:Close()
    if UI.Tooltip:IsOwnedBy(self) then UI.Tooltip:Hide() end
    self:SetScript("OnUpdate", follow)
  end)
  bin:SetScript("OnDragStop", function(self)
    self.dragging = false
    self:SetScript("OnUpdate", nil)
    ns.DB:Set("settings.buttonBin.pos", math.floor((settings().pos or ButtonBin.DEFAULT_POS) + 0.5))
  end)
end

function ButtonBin:Refresh()
  local want = wanted()
  if want and not on then
    on = true
    if not bin then create() end
    place()
    bin:Show()
    tuckAll()
    local l = lib()
    if l and type(l.RegisterCallback) == "function" then
      pcall(l.RegisterCallback, ButtonBin, "LibDBIcon_IconCreated", function(_, button)
        if on then tuck(button) end
      end)
    end
  elseif not want and on then
    on = false
    local l = lib()
    if l and type(l.UnregisterCallback) == "function" then pcall(l.UnregisterCallback, ButtonBin, "LibDBIcon_IconCreated") end
    ButtonBin:Close()
    if bin then bin:Hide() end
    untuck()
  elseif on then
    place()
  end
  if UI.MinimapButton then UI.MinimapButton:Refresh() end
end

function ButtonBin:IsOn() return on end
function ButtonBin:GetButton() return bin end
function ButtonBin:GetFlyout() return flyout end

function ButtonBin:Init()
  self:Refresh()
  ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if path == "*" or (type(path) == "string" and path:find("^settings%.buttonBin")) then ButtonBin:Refresh() end
  end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", function() ButtonBin:Refresh() end, OWNER)
end
