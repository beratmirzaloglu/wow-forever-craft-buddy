-- Combat Text page (docs/23-FEATURE-COMBATTEXT.md "Sayfa", mockup §3l): the module's
-- settings as setting cards (UI/Shell/CardPage.lua), under a preview of the fonts in effect:
--
--   Combat Text
--   Make the game's damage numbers easier to read
--   ┌ PREVIEW ──────────────────────────────────────────────┐
--   │      1486                 │     -158                    │
--   │           742             │          +325               │
--   │   Over targets · Anton    │  Mid-screen · Anton         │
--   └───────────────────────────────────────────────────────┘
--   ┌ DAMAGE NUMBERS ────────────────────────────────── [●] ┐
--   │ Font [Anton · tall ▾] · Size 100% · Rise straight up    │
--   │ Shows at your next login                               │
--   └───────────────────────────────────────────────────────┘
--   ┌ YOUR COMBAT TEXT ─────────────────────────────────────┐
--   │ Font [Anton · tall ▾]                                   │
--   └───────────────────────────────────────────────────────┘
--
-- The switch in the damage numbers card turns the whole module's styling on; while it is off the
-- game's look is untouched, the preview shows the game's fonts and the other cards are locked.
-- Every change goes through DB:Set, so the module and the page hear NESTIE_SETTINGS_CHANGED.
local ADDON_NAME, ns = ...

local Theme, Compat = ns.UI.Theme, ns.Compat
local L = ns.L
local UI = ns.UI
local Widgets = UI.Widgets
local ipairs, type = ipairs, type

local CombatText = ns.Modules.CombatText
local Logic = CombatText.Logic
local M = CombatText.Module

local Page = {}
CombatText.Page = Page

local LISTEN_OWNER = "CombatText.Page"

local frame -- the built page, nil until it is first shown

local function write(key)
  return function(value) ns.DB:Set(M.PATH .. key, value) end
end

local function styled()
  return M.db.styled == true
end

-- The game's font first, then Nestie's, each named with its look.
local FONT_OPTIONS = { { value = Logic.GAME, textKey = Logic.FontKey(Logic.GAME) } }
for _, font in ipairs(Logic.FONTS) do FONT_OPTIONS[#FONT_OPTIONS + 1] = { value = font.id, textKey = font.textKey } end
Page.FONT_OPTIONS = FONT_OPTIONS

---------------------------------------------------------------------------
-- Preview: a dark stage, the numbers over targets on the left (a hit and a spell's critical hit),
-- the text about the player on the right (damage taken, a heal), in the files in effect and the
-- game's colors. Digits only: the client's own words ("Dodge") are English in both languages.
---------------------------------------------------------------------------

-- side, text, color token, size token, x and y from the half's centre (Theme.space steps)
local SAMPLES = {
  { side = "left", text = "1486", token = "sct.spell", size = "sctCrit", x = -Theme.space[3], y = Theme.space[3] },
  { side = "left", text = "742", token = "sct.hit", size = "sctNumber", x = Theme.space[6] + Theme.space[4], y = -Theme.space[3] },
  { side = "right", text = "-158", token = "sct.hurt", size = "sctNumber", x = -Theme.space[4], y = Theme.space[3] },
  { side = "right", text = "+325", token = "sct.heal", size = "sctNumber", x = Theme.space[6], y = -Theme.space[3] },
}

-- Sets a sample's font; the fallback font when the client does not take the file.
local function setSampleFont(fs, file, size)
  if type(file) == "string" and fs:SetFont(file, size, Logic.OUTLINE) ~= false and Logic.SameFile((fs:GetFont()), file) then
    return
  end
  fs:SetFont(Theme.FONT_FILE, size, Logic.OUTLINE)
end

-- "Anton", or "the game's font".
local function fontLabel(id)
  return Logic.FontName(id) or L.COMBATTEXT_GAME_FONT
end

local Stage = {}

-- Draws the samples in the files in effect (kept in self.files: left, right) and names the fonts.
function Stage:Refresh()
  local damageFile, selfFile = M:PreviewFiles()
  self.files = { left = damageFile, right = selfFile }
  for _, sample in ipairs(self.samples) do
    setSampleFont(sample.fs, self.files[sample.side], Theme.size[sample.size])
  end
  self.leftCaption:SetText(L:F("COMBATTEXT_PREVIEW_TARGETS", { font = fontLabel(M:DamageFont()) }))
  self.rightCaption:SetText(L:F("COMBATTEXT_PREVIEW_SELF", { font = fontLabel(M:SelfFont()) }))
end

function Page.CreateStage(parent)
  local stage = CreateFrame("Frame", nil, parent)
  Widgets.Mix(stage, Stage)
  Widgets.Surface(stage, "card")
  Widgets.SetSurface(stage, "sct.stage", "border.subtle")
  stage:SetHeight(Theme.size.sctStage)
  for _, side in ipairs({ "left", "right" }) do
    local half = CreateFrame("Frame", nil, stage)
    if side == "left" then
      half:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
      half:SetPoint("BOTTOMRIGHT", stage, "BOTTOM", 0, 0)
    else
      half:SetPoint("TOPLEFT", stage, "TOP", 0, 0)
      half:SetPoint("BOTTOMRIGHT", stage, "BOTTOMRIGHT", 0, 0)
    end
    local label = half:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(Theme.font("caption"))
    Widgets.TextColor(label, "text.muted")
    label:SetPoint("BOTTOM", half, "BOTTOM", 0, Theme.space[2])
    stage[side .. "Caption"] = label
    stage[side] = half
  end
  stage.divider = stage:CreateTexture(nil, "ARTWORK")
  stage.divider:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(stage.divider, "border.subtle")
  if PixelUtil and PixelUtil.SetWidth then PixelUtil.SetWidth(stage.divider, 1) else stage.divider:SetWidth(1) end
  stage.divider:SetPoint("TOP", stage, "TOP", 0, -Theme.space[3])
  stage.divider:SetPoint("BOTTOM", stage, "BOTTOM", 0, Theme.space[3])
  stage.samples = {}
  for _, def in ipairs(SAMPLES) do
    local fs = stage[def.side]:CreateFontString(nil, "OVERLAY")
    fs:SetFont(Theme.FONT_FILE, Theme.size[def.size], Logic.OUTLINE) -- a font before any text; Refresh sets the real one
    fs:SetText(def.text)
    Widgets.TextColor(fs, def.token)
    fs:SetPoint("CENTER", stage[def.side], "CENTER", def.x, def.y + Theme.space[2]) -- above the caption
    stage.samples[#stage.samples + 1] = { fs = fs, side = def.side, size = def.size }
  end
  return stage
end

local function previewRow()
  return { type = "custom",
    create = function(row) return Page.CreateStage(row) end,
    layout = function(stage)
      stage:Refresh()
      return Theme.size.sctStage
    end }
end

---------------------------------------------------------------------------
-- Cards
---------------------------------------------------------------------------

local function notInClient(descKey, available)
  return function()
    if available() then return L[descKey] end
    return L.COMBATTEXT_NOT_IN_CLIENT
  end
end

local function hasScale() return M:ScaleCVar() ~= nil end
local function hasDirection() return M:DirectionCVar() ~= nil end
local function hasSelfFont() return Compat.GetCombatTextFont() ~= nil end

-- Every card in page order.
function Page.Groups()
  local locked = function() return not styled() end
  return {
    { id = "preview", titleKey = "COMBATTEXT_PREVIEW_TITLE", rows = { previewRow() } },
    { id = "numbers", titleKey = "COMBATTEXT_NUMBERS_TITLE", descKey = "COMBATTEXT_NUMBERS_DESC", icon = "burst",
      switch = { get = styled, set = write("styled") }, rows = {
        UI.SettingRows.OtherAddons(function() return M:OtherAddons() end, "COMBATTEXT_OTHER", function() write("styled")(false) end),
        { type = "select", labelKey = "COMBATTEXT_FONT", descKey = "COMBATTEXT_FONT_DESC", options = FONT_OPTIONS,
          get = function() return Logic.NormalizeFont(M.db.damageFont) end, set = write("damageFont") },
        { type = "info", labelKey = "COMBATTEXT_PENDING", descKey = "COMBATTEXT_PENDING_DESC",
          visible = function() return M:IsPending() end },
        { type = "range", labelKey = "COMBATTEXT_SIZE", desc = notInClient("COMBATTEXT_SIZE_DESC", hasScale),
          min = Logic.SCALE.min, max = Logic.SCALE.max, step = Logic.SCALE.step, format = UI.Slider.Percent,
          get = function() return M:ScalePercent() end, set = write("scale"), enabled = hasScale },
        { type = "toggle", labelKey = "COMBATTEXT_STRAIGHT_UP", desc = notInClient("COMBATTEXT_STRAIGHT_UP_DESC", hasDirection),
          get = function() return M.db.straightUp == true end, set = write("straightUp"), enabled = hasDirection },
        { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "COMBATTEXT_SAFE_MODE_DESC",
          visible = function() return ns.Integrations:IsSafeMode() end },
      } },
    { id = "self", titleKey = "COMBATTEXT_SELF_TITLE", locked = locked, rows = {
        { type = "select", labelKey = "COMBATTEXT_FONT", desc = notInClient("COMBATTEXT_SELF_FONT_DESC", hasSelfFont),
          options = FONT_OPTIONS, enabled = hasSelfFont,
          get = function() return Logic.NormalizeFont(M.db.selfFont) end, set = write("selfFont") },
        { type = "info", labelKey = "COMBATTEXT_SELF_OFF", descKey = "COMBATTEXT_SELF_OFF_DESC",
          visible = function() return Compat.GetCVar("enableFloatingCombatText") == "0" end },
      } },
  }
end

function Page:GetFrame()
  return frame
end

-- The cards the window's search looks through (P23-17).
function M:GetSearchGroups()
  return Page.Groups()
end

function M:CreatePage(parent)
  frame = UI.CardPage:Create(parent, { titleKey = "MODULE_COMBATTEXT_TITLE", subtitleKey = "COMBATTEXT_SUBTITLE",
    groups = Page.Groups() })
  return frame
end

-- While shown: settings, safe mode, addons that load later (the other-addon line) and CVars the
-- game's own options change (the size slider, the line about the text being off).
function M:OnPageShow()
  if frame then frame:Listen(LISTEN_OWNER, { "ADDON_LOADED", "CVAR_UPDATE" }) end
end

function M:OnPageHide()
  if frame then frame:Unlisten(LISTEN_OWNER) end
end
