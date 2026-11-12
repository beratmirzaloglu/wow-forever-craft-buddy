-- CraftBuddy in the game's Options → AddOns list (V19, docs/12-COMPATIBILITY.md §3): a page with the
-- logo, a line about CraftBuddy and a button that closes the game's Options and opens CraftBuddy's
-- Settings page. Picking CraftBuddy in that list opens CraftBuddy's settings at once. The Options window
-- opens on the page it showed last, so when it reopens on CraftBuddy's page the page just stays with
-- its button (otherwise Options could never be used again).
--
-- Registered once at login through Settings.RegisterCanvasLayoutCategory (the client's supported
-- way, 12 §1); a category cannot be taken out again, so with the "options" integration off or in
-- safe mode the page only names /craftbuddy.
local ADDON_NAME, ns = ...

local Compat, Util, Theme, Widgets = ns.Compat, ns.Util, ns.UI.Theme, ns.UI.Widgets
local UI = ns.UI
local type, pcall = type, pcall

local GameOptions = {}
UI.GameOptions = GameOptions

local active = false
local panel, category
local reopening = false -- the page hid with the Options window: its next show is that window reopening

-- Closes the game's Options window, then opens CraftBuddy's Settings page a frame later (never inside
-- the client's own call).
function GameOptions.OpenCraftBuddy()
  if not active then return false end
  local options = Compat.Resolve("SettingsPanel")
  if type(options) == "table" and type(options.IsShown) == "function" and options:IsShown() then
    if type(HideUIPanel) == "function" then pcall(HideUIPanel, options) else pcall(options.Hide, options) end
  end
  C_Timer.After(0, function() Util.SafeCallAs("gameoptions:open", UI.MainFrame.Open, UI.MainFrame, UI.Sidebar.SETTINGS) end)
  return true
end

local function paint()
  if not panel then return end
  panel.button:SetShown(active)
  UI.Text.Set(panel.body, active and "OPTIONS_PANEL_BODY" or "OPTIONS_PANEL_OFF")
end

local function onShow()
  if reopening then
    reopening = false
    return
  end
  GameOptions.OpenCraftBuddy()
end

-- The page hides when the player picks another category or the Options window closes; only the
-- second makes the next show a reopening.
local function onHide()
  local options = Compat.Resolve("SettingsPanel")
  reopening = not (type(options) == "table" and type(options.IsShown) == "function" and options:IsShown())
end

local function build()
  panel = CreateFrame("Frame")
  panel:Hide() -- the Options window shows it; that first show is the one that counts
  panel.name = ADDON_NAME
  local pad = Theme.space[6]
  panel.logo = panel:CreateTexture(nil, "ARTWORK")
  panel.logo:SetSize(Theme.icon.card, Theme.icon.card)
  panel.logo:SetTexture(Theme.texture("logo"))
  Widgets.Paint(panel.logo, "accent")
  panel.logo:SetPoint("TOPLEFT", panel, "TOPLEFT", pad, -pad)
  panel.title = panel:CreateFontString(nil, "OVERLAY")
  panel.title:SetFontObject(Theme.font("title"))
  Widgets.TextColor(panel.title, "text.primary")
  panel.title:SetText(ADDON_NAME)
  panel.title:SetPoint("LEFT", panel.logo, "RIGHT", Theme.space[3], 0)
  panel.body = panel:CreateFontString(nil, "OVERLAY")
  panel.body:SetFontObject(Theme.font("body"))
  Widgets.TextColor(panel.body, "text.secondary")
  panel.body:SetJustifyH("LEFT")
  panel.body:SetPoint("TOPLEFT", panel.logo, "BOTTOMLEFT", 0, -Theme.space[4])
  panel.body:SetPoint("RIGHT", panel, "RIGHT", -pad, 0)
  panel.button = UI.Button:Create(panel, { variant = "primary", textKey = "OPTIONS_PANEL_OPEN",
    onClick = function() GameOptions.OpenCraftBuddy() end })
  panel.button:SetPoint("TOPLEFT", panel.body, "BOTTOMLEFT", 0, -Theme.space[4])
  panel:SetScript("OnShow", function() Util.SafeCallAs("gameoptions:show", onShow) end)
  panel:SetScript("OnHide", function() Util.SafeCallAs("gameoptions:hide", onHide) end)
  local ok, made = pcall(Settings.RegisterCanvasLayoutCategory, panel, ADDON_NAME)
  if ok and made then
    category = made
    pcall(Settings.RegisterAddOnCategory, made)
  end
end

-- The page and its category (tests).
function GameOptions:GetPanel()
  return panel, category
end

function GameOptions:IsActive()
  return active
end

ns.Integrations:Register({
  id = "options",
  labelKey = "COMPAT_OPTIONS",
  detect = function() return Compat.has.Settings == true end,
  enable = function()
    active = true
    if not panel then build() end
    paint()
  end,
  disable = function()
    active = false
    paint()
  end,
})
