-- Button bin (user request, ADR-076), off by default: one round button on the minimap's rim holds the minimap buttons
-- of the addons that use LibDBIcon (most do). A click opens a small grid of them; each works as its own button did
-- (its LibDataBroker click, tooltip). The bin is dragged around the rim like any minimap button
-- (settings.buttonBin.pos, degrees).
--
-- Good neighbour (an exception to "never touch another addon's frame", ADR-076): the addons' buttons are never moved,
-- re-parented or changed; they are only hidden while the bin is on (and kept hidden if their library shows them
-- again), and shown again when it is turned off, unless their own setting hides them. Their saved settings are not
-- written. Buttons that do not come from LibDBIcon stay where they are. CraftBuddy's own button goes in the bin too.
--
-- Other buttons (user request 2026-11-13: BuffGlow, GearQuest...): an addon that draws its own minimap button, not
-- through LibDBIcon, goes in the bin too: a named Button on the minimap (or its backdrop), the size of a minimap
-- button, that does something on a click; not Blizzard's and not a map pin (ButtonBin.IsLoose). It is only hidden the
-- same way; in the grid a click is its own click (Button:Click) and its tooltip is its own. If its addon hides it
-- meanwhile (its own setting), it stays hidden after. A rescan runs when the bin opens and after an addon loads.
--
-- A button its own addon hides (its own setting: LibDBIcon's db.hide or LibDBIcon:Hide, or the addon hiding its own
-- button) is not in the grid, at once and without a /reload (user report 2026-11-19: it stayed in the grid until a
-- /reload). LibDBIcon's Hide and Show are followed (hooksecurefunc) and an open grid is drawn again.
--
-- Choosing (user request 2026-11-13): "Choose" in the grid (or a right-click on the bin, or Settings → Choose) shows
-- every button, the ones kept out dimmed; a click moves a button in or out of the bin. Kept-out buttons stay on the
-- minimap as their addon placed them (settings.buttonBin.out[name] = true).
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
ButtonBin.RESCAN = 2 -- seconds after an addon loads before looking for new buttons
ButtonBin.CHOOSE_WIDTH = 200 -- the grid is at least this wide while choosing, for the line on top
local SIZE, ICON = 31, 18
local OWNER = "UI.ButtonBin"

local bin, flyout
local hidden = {} -- buttons the bin hid -> true
local hooked = {} -- buttons with our OnShow hook
local on = false
local choosing = false -- the grid shows every button; a click moves it in or out
local loose = {} -- other addons' own buttons found on the minimap -> true
local ownHidden = {} -- buttons their addon hid while in the bin (loose ones, and LibDBIcon:Hide)
local libHooked = {} -- LibDBIcon tables whose Hide and Show are followed
local tucking = false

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
      out[#out + 1] = { key = name, name = name, icon = object.icon, coords = object.iconCoords, object = object,
        button = button }
    end
  end
  table_sort(out, function(a, b) return tostring(a.name):lower() < tostring(b.name):lower() end)
  return out
end

-- Whether the bin holds the button called name (not kept out on the minimap).
function ButtonBin.Holds(name)
  local out = ns.DB:IsReady() and ns.DB:Get("settings.buttonBin.out")
  return not (type(out) == "table" and out[name] == true)
end

-- Moves a button in or out of the bin (a new table, so the change is seen).
function ButtonBin:SetHeld(name, held)
  local out = {}
  for k, v in pairs(ns.DB:Get("settings.buttonBin.out") or {}) do if v == true then out[k] = true end end
  out[name] = (not held) or nil
  ns.DB:Set("settings.buttonBin.out", out)
end

-- Frame names that are Blizzard's minimap parts or other kinds of frames, not addon buttons.
ButtonBin.NOT_BUTTONS = { "MiniMap", "Minimap", "GameTime", "TimeManager", "QueueStatus", "GarrisonLandingPage",
  "ExpansionLandingPage", "AddonCompartment", "LibDBIcon10_", "CraftBuddy", "HybridMinimap", "MiniMapTracking" }
ButtonBin.MIN_SIZE, ButtonBin.MAX_SIZE = 14, 44

-- Whether a frame on the minimap is another addon's own button (pure).
function ButtonBin.IsLoose(name, width, height, clickable)
  if type(name) ~= "string" or name == "" or not clickable then return false end
  for _, prefix in ipairs(ButtonBin.NOT_BUTTONS) do
    if name:sub(1, #prefix) == prefix then return false end
  end
  local lower = name:lower()
  if lower:find("pin", 1, true) or lower:find("node", 1, true) or lower:find("arrow", 1, true) then return false end
  if name:find("%d$") and not lower:find("minimap", 1, true) then return false end -- numbered: pins, markers
  local w, h = tonumber(width) or 0, tonumber(height) or 0
  return w >= ButtonBin.MIN_SIZE and w <= ButtonBin.MAX_SIZE and h >= ButtonBin.MIN_SIZE and h <= ButtonBin.MAX_SIZE
end

-- A readable name from a button's frame name: "BuffGlowMinimapButton" -> "BuffGlow" (pure).
function ButtonBin.LooseName(name)
  local out = tostring(name or "")
  for _, suffix in ipairs({ "MinimapButton", "MiniMapButton", "MinimapIcon", "MiniMapIcon", "Minimap", "MiniMap",
    "MapButton", "Button", "Icon", "Frame" }) do
    local cut = out:gsub("[_%-]?" .. suffix .. "$", "")
    if cut ~= "" then out = cut end
  end
  out = out:gsub("^[_%-]+", ""):gsub("[_%-]+$", "")
  return out ~= "" and out or tostring(name or "")
end

local function script(frame, kind)
  local ok, fn = pcall(frame.GetScript, frame, kind)
  return ok and type(fn) == "function" and fn or nil
end

local function clickable(frame)
  return script(frame, "OnClick") or script(frame, "OnMouseUp") or script(frame, "OnMouseDown")
end

-- The icon a button shows: its icon field, its normal texture or its first artwork texture.
local function looseIcon(button)
  local tex = type(button.icon) == "table" and button.icon or type(button.Icon) == "table" and button.Icon or nil
  if not (tex and tex.GetTexture and tex:GetTexture()) and button.GetNormalTexture then
    local normal = button:GetNormalTexture()
    if normal and normal.GetTexture and normal:GetTexture() then tex = normal end
  end
  if not (tex and tex.GetTexture and tex:GetTexture()) and button.GetRegions then
    tex = nil
    for _, region in ipairs({ button:GetRegions() }) do
      if region.GetObjectType and region:GetObjectType() == "Texture" and region.GetDrawLayer
        and region:GetDrawLayer() == "ARTWORK" and region:GetTexture() then tex = region break end
    end
  end
  if not tex then return "Interface\\Icons\\INV_Misc_QuestionMark" end
  local ulx, uly, llx, lly, urx = tex:GetTexCoord()
  local coords = (ulx and urx and uly and lly) and { ulx, urx, uly, lly } or nil
  return tex:GetTexture(), coords
end

-- The other addons' buttons on the minimap: { { key, name, icon, coords, loose = button } }.
local function looseEntries()
  local out = {}
  for _, parent in ipairs({ Minimap, MinimapBackdrop }) do
    if type(parent) == "table" and parent.GetChildren then
      for _, child in ipairs({ parent:GetChildren() }) do
        local name = child.GetName and child:GetName()
        if child ~= bin and type(name) == "string" and (loose[child] or (child:IsShown() and child.GetObjectType
          and child:GetObjectType() == "Button" and ButtonBin.IsLoose(name, child:GetWidth(), child:GetHeight(),
          clickable(child)))) then
          loose[child] = true
          local icon, coords = looseIcon(child)
          out[#out + 1] = { key = name, name = ButtonBin.LooseName(name), icon = icon, coords = coords, loose = child,
            button = child }
        end
      end
    end
  end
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
    button:HookScript("OnShow", function(self)
      ownHidden[self] = nil
      if on and hidden[self] then tucking = true; self:Hide(); tucking = false end
    end)
    if loose[button] then -- its addon hiding it (its own setting) is remembered, so it stays hidden after
      hooksecurefunc(button, "Hide", function(self)
        if not tucking and hidden[self] then ownHidden[self] = true; ButtonBin:Redraw() end
      end)
      if type(button.SetShown) == "function" then
        hooksecurefunc(button, "SetShown", function(self, shown)
          if not tucking and hidden[self] and not shown then ownHidden[self] = true; ButtonBin:Redraw() end
        end)
      end
    end
  end
  hidden[button] = true
  tucking = true
  button:Hide()
  tucking = false
end

local function untuck()
  for button in pairs(hidden) do
    hidden[button] = nil
    local db = button.db
    if not (type(db) == "table" and db.hide) and not ownHidden[button] then button:Show() end
    ownHidden[button] = nil
  end
end

-- A button kept out: shown again (unless its own setting hides it).
local function release(button)
  if not hidden[button] then return end
  hidden[button] = nil
  local db = button.db
  if not (type(db) == "table" and db.hide) and not ownHidden[button] then button:Show() end
  ownHidden[button] = nil
end

-- Whether a button's own addon hides it now (its own setting), so the grid leaves it out.
local function addonHides(e)
  local b = e.button
  if type(b) ~= "table" then return false end
  if ownHidden[b] then return true end
  if type(b.db) == "table" and b.db.hide then return true end
  if not hidden[b] and type(b.IsShown) == "function" then -- kept out on the minimap: hidden there by its addon
    local ok, shown = pcall(b.IsShown, b)
    if ok and shown == false then return true end
  end
  return false
end

-- Every button the bin can hold, LibDBIcon's and the others', by name.
function ButtonBin:AllEntries()
  local out = ButtonBin.Entries(objects())
  for _, e in ipairs(looseEntries()) do out[#out + 1] = e end
  table_sort(out, function(a, b) return tostring(a.name):lower() < tostring(b.name):lower() end)
  return out
end

local function tuckAll()
  for _, e in ipairs(ButtonBin:AllEntries()) do
    if ButtonBin.Holds(e.key) then tuck(e.button) else release(e.button) end
  end
end

---------------------------------------------------------------------------
-- The flyout: a grid of the buttons
---------------------------------------------------------------------------

local function entryTooltip(cell)
  local e = cell.entry
  if not e then return end
  local object = e.object
  if choosing then
    local held = ButtonBin.Holds(e.key)
    UI.Tooltip:Show(cell, "ANCHOR_LEFT", { { cell.entry.name, "text.primary" },
      { held and L.BIN_IN or L.BIN_OUT, held and "accent" or "text.muted" },
      { held and L.BIN_TIP_OUT or L.BIN_TIP_IN, "text.secondary" } })
    return
  end
  if e.loose then -- its own tooltip, moved beside the cell
    local enter = script(e.loose, "OnEnter")
    if enter then Util.SafeCallKeep("buttonbin:enter", enter, e.loose) end
    if GameTooltip and GameTooltip:IsShown() and GameTooltip:IsOwned(e.loose) then
      GameTooltip:ClearAllPoints()
      GameTooltip:SetPoint("BOTTOMRIGHT", cell, "TOPLEFT", 0, 0)
    elseif not enter then
      UI.Tooltip:Show(cell, "ANCHOR_LEFT", { { e.name, "text.primary" } })
    end
    return
  end
  if type(object.OnTooltipShow) == "function" and GameTooltip then
    GameTooltip:SetOwner(cell, "ANCHOR_LEFT")
    Util.SafeCallKeep("buttonbin:tooltip", object.OnTooltipShow, GameTooltip)
    GameTooltip:Show()
  elseif type(object.OnEnter) == "function" then
    Util.SafeCallKeep("buttonbin:enter", object.OnEnter, cell)
  else
    UI.Tooltip:Show(cell, "ANCHOR_LEFT", { { cell.entry.name, "text.primary" } })
  end
end

local function entryLeave(cell)
  local e = cell.entry
  local leave = e and e.loose and script(e.loose, "OnLeave")
  if leave then Util.SafeCallKeep("buttonbin:leave", leave, e.loose) end
  if e and e.loose and GameTooltip and GameTooltip:IsOwned(e.loose) then GameTooltip:Hide() end
  local object = e and e.object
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
  cell.check = cell:CreateTexture(nil, "OVERLAY")
  cell.check:SetSize(12, 12)
  cell.check:SetTexture(Theme.texture("check"))
  cell.check:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", 0, 0)
  Widgets.Paint(cell.check, "accent")
  cell:SetScript("OnEnter", function(self) Widgets.PaintOrHide(self.bg, "bg.hover"); entryTooltip(self) end)
  cell:SetScript("OnLeave", function(self) Widgets.PaintOrHide(self.bg, nil); entryLeave(self) end)
  cell:SetScript("OnClick", function(self, mouseButton)
    if choosing then
      if self.entry then ButtonBin:SetHeld(self.entry.key, not ButtonBin.Holds(self.entry.key)) end
      return
    end
    local b = self.entry and self.entry.loose
    if b then -- its own click
      if script(b, "OnClick") and b.Click then Util.SafeCallKeep("buttonbin:click", b.Click, b, mouseButton)
      else
        local down, up = script(b, "OnMouseDown"), script(b, "OnMouseUp")
        if down then Util.SafeCallKeep("buttonbin:click", down, b, mouseButton) end
        if up then Util.SafeCallKeep("buttonbin:click", up, b, mouseButton) end
      end
    end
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
  flyout = UI.Panel:Create(UIParent, { variant = "window", name = ButtonBin.FLYOUT, classic = "tooltip" })
  flyout:SetFrameStrata("DIALOG")
  flyout:SetClampedToScreen(true)
  flyout:EnableMouse(true)
  flyout.cells = {}
  flyout.empty = flyout:CreateFontString(nil, "OVERLAY")
  flyout.empty:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(flyout.empty, "text.muted")
  flyout.empty:SetPoint("CENTER", flyout, "CENTER", 0, 0)
  flyout.hint = flyout:CreateFontString(nil, "OVERLAY")
  flyout.hint:SetFontObject(Theme.font("caption"))
  flyout.hint:SetJustifyH("LEFT")
  flyout.hint:SetWordWrap(true)
  Widgets.TextColor(flyout.hint, "text.secondary")
  flyout.choose = UI.Button:Create(flyout, { variant = "ghost", textKey = "BIN_CHOOSE", onClick = function()
    ButtonBin:Choose(not choosing)
  end })
  table.insert(UISpecialFrames, ButtonBin.FLYOUT)
  flyout:HookScript("OnHide", function() choosing = false end)
  flyout:Hide()
end

-- Shows the grid choosing (true) or using (false) the buttons.
function ButtonBin:Choose(yes)
  choosing = yes == true
  if flyout and flyout:IsShown() or choosing then self:Open() end
end

function ButtonBin:IsChoosing() return choosing end

function ButtonBin:Open()
  if not bin then return end
  if not flyout then buildFlyout() end
  tuckAll() -- a button made since
  local entries = {}
  for _, e in ipairs(ButtonBin:AllEntries()) do
    if (choosing or ButtonBin.Holds(e.key)) and not addonHides(e) then entries[#entries + 1] = e end
  end
  if not UI.MinimapButton.ViaLibrary() and ns.DB:Get("settings.minimapButton.hide") ~= true
    and (choosing or ButtonBin.Holds(UI.Launcher.BRAND)) then
    local Launcher = UI.Launcher -- CraftBuddy's own button, when it is not LibDBIcon's
    table.insert(entries, 1, { key = Launcher.BRAND, name = Launcher.BRAND, icon = Launcher.ICON, object = {
      OnClick = function(frame, mouseButton) Launcher.Click(frame, mouseButton) end,
      OnEnter = function(frame) Launcher.ShowTooltip(frame, "ANCHOR_LEFT") end,
      OnLeave = function(frame) Launcher.HideTooltip(frame) end } })
  end
  local pad, cell = Theme.space[2], ButtonBin.CELL
  local cols = math.max(1, math.min(#entries, ButtonBin.COLUMNS))
  local gridW = cols * (cell + 2) - 2
  local width = math.max(gridW, choosing and ButtonBin.CHOOSE_WIDTH or 0)
  -- choosing: a line on top saying what a click does
  local top = pad
  flyout.hint:SetShown(choosing)
  if choosing then
    flyout.hint:ClearAllPoints()
    flyout.hint:SetPoint("TOPLEFT", flyout, "TOPLEFT", pad, -pad)
    flyout.hint:SetWidth(width)
    UI.Text.Set(flyout.hint, "BIN_CHOOSE_HINT")
    top = pad + (flyout.hint:GetStringHeight() or 12) + Theme.space[2]
  end
  for i, e in ipairs(entries) do
    local c = flyout.cells[i] or newCell(i)
    c.entry = e
    local held = ButtonBin.Holds(e.key)
    c.icon:SetDesaturated(choosing and not held)
    c.icon:SetAlpha((choosing and not held) and Theme.alpha.disabled or 1)
    c.check:SetShown(choosing and held)
    c.icon:SetTexture(e.icon)
    if type(e.coords) == "table" then c.icon:SetTexCoord(e.coords[1], e.coords[2], e.coords[3], e.coords[4])
    else c.icon:SetTexCoord(0, 1, 0, 1) end
    local col, row = (i - 1) % ButtonBin.COLUMNS, math.floor((i - 1) / ButtonBin.COLUMNS)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", flyout, "TOPLEFT", pad + col * (cell + 2), -(top + row * (cell + 2)))
    c:Show()
  end
  for i = #entries + 1, #flyout.cells do flyout.cells[i]:Hide() end
  local rows = math.max(1, math.ceil(#entries / ButtonBin.COLUMNS))
  local gridH = #entries == 0 and 24 or rows * (cell + 2) - 2
  flyout.empty:ClearAllPoints()
  flyout.empty:SetPoint("TOP", flyout, "TOP", 0, -(top + 6))
  flyout.empty:SetShown(#entries == 0)
  UI.Text.Set(flyout.empty, "BIN_EMPTY")
  if #entries == 0 then width = math.max(width, 160) end
  -- the footer: Choose / Done
  flyout.choose:SetTextKey(choosing and "BIN_DONE" or "BIN_CHOOSE")
  flyout.choose:ClearAllPoints()
  flyout.choose:SetPoint("TOPRIGHT", flyout, "TOPLEFT", pad + width, -(top + gridH + Theme.space[1]))
  flyout:SetSize(2 * pad + width, top + gridH + Theme.space[1] + flyout.choose:GetHeight() + pad)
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

-- Draws an open grid again a frame from now (a button's addon hid or showed it), once however often it is asked.
local redrawing = false
function ButtonBin:Redraw()
  if redrawing or not (flyout and flyout:IsShown()) then return end
  redrawing = true
  C_Timer.After(0, function()
    redrawing = false
    if on and flyout and flyout:IsShown() then Util.SafeCallAs("buttonbin:redraw", ButtonBin.Open, ButtonBin) end
  end)
end

-- Follows LibDBIcon's Hide and Show (an addon hiding or showing its button from its own settings), once per library.
-- The hooks stay while the bin is off and then do nothing.
local function followLibrary(l)
  if libHooked[l] then return end
  libHooked[l] = true
  for _, method in ipairs({ "Hide", "Show", "Refresh" }) do
    if type(l[method]) == "function" then
      pcall(hooksecurefunc, l, method, function(_, name)
        if not on then return end
        local b = type(l.objects) == "table" and l.objects[name]
        if type(b) ~= "table" then return end
        if method == "Hide" then ownHidden[b] = true
        elseif method == "Show" then ownHidden[b] = nil end
        ButtonBin:Redraw()
      end)
    end
  end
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
  bin:SetScript("OnClick", function(_, mouseButton)
    if mouseButton == "RightButton" then
      if flyout and flyout:IsShown() and choosing then ButtonBin:Close() else ButtonBin:Choose(true) end
    elseif flyout and flyout:IsShown() and not choosing then ButtonBin:Close()
    else ButtonBin:Choose(false); ButtonBin:Open() end
  end)
  bin:SetScript("OnEnter", function(self)
    if not self.dragging then
      UI.Tooltip:Show(self, "ANCHOR_LEFT", { { L.BIN_TITLE, "text.primary" }, { L.BIN_HINT, "text.muted" } })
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

-- Looks for new buttons a moment from now (once, however often it is asked meanwhile).
local pending = false
function ButtonBin:Rescan()
  if pending then return end
  pending = true
  C_Timer.After(ButtonBin.RESCAN, function()
    pending = false
    if on then Util.SafeCallAs("buttonbin:rescan", tuckAll) end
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
    if l then followLibrary(l) end
    if l and type(l.RegisterCallback) == "function" then
      pcall(l.RegisterCallback, ButtonBin, "LibDBIcon_IconCreated", function(_, button)
        if on then tuck(button) end
      end)
    end
    -- addons that make their own button at login or later: look again a moment after
    ButtonBin:Rescan()
    ns.Events:On("ADDON_LOADED", function() ButtonBin:Rescan() end, OWNER)
    ns.Events:On("PLAYER_ENTERING_WORLD", function() ButtonBin:Rescan() end, OWNER)
  elseif not want and on then
    on = false
    local l = lib()
    if l and type(l.UnregisterCallback) == "function" then pcall(l.UnregisterCallback, ButtonBin, "LibDBIcon_IconCreated") end
    ns.Events:OffAll(OWNER)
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
    if path == "*" or (type(path) == "string" and path:find("^settings%.buttonBin")) then
      ButtonBin:Refresh()
      if on then tuckAll() end
      if flyout and flyout:IsShown() then ButtonBin:Open() end
    end
  end, OWNER)
  ns.Bus:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", function() ButtonBin:Refresh() end, OWNER)
end
