-- WelcomeDialog (docs/04-UI-UX.md §4.8, 11 §2): on the first login, while no language is chosen,
-- a small window asks for one. It is written in both languages at once (the user's language is not
-- known yet), each text from its own dictionary:
--
--   [logo]  Welcome to CraftBuddy / CraftBuddy'ye hoş geldin
--   [ English ]  [ Türkçe ]           (40 px; English is the default: the primary button)
--   You can change this anytime in Settings. / Ayarlar'dan istediğin zaman …
--
-- A choice is saved and applied at once (Locale:Set) and the window turns to its second step (P23-14,
-- 25 §7, ADR-048), now in the chosen language: how to use CraftBuddy.
--
--   ▬ ▬                                                   ✕
--   How would you like to use CraftBuddy?
--   You can switch everything on Overview later.
--   ( ) Simple       Nothing automatic: switch features on when you want them.
--   (●) Recommended  RECOMMENDED · Auto-repair, junk selling, quest marks, … on.
--   ( ) I'll choose  Overview opens; switch each feature yourself.
--   Step 2 of 2                                   [Back] [Start]
--
-- Start applies the preset (Data/Presets.lua through Services/Features.lua; nothing changes for
-- Simple), the window fades out and the hint on how to open CraftBuddy follows in the chosen language.
-- ESC and clicks outside do not close it; its ✕ does: on the first step English stays in use, nothing
-- is saved, and the window comes back once more on the next login (hints.languagePrompt counts the
-- showings, at most 2); on the second the language stays and no preset is applied. A language set
-- elsewhere (/craftbuddy lang) counts as the choice. The long text test (/craftbuddy debug locale long, 11 §8)
-- marks its texts like L's and only redraws the window.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local UI = ns.UI
local L = ns.L
local ipairs, tonumber, math_max = ipairs, tonumber, math.max

local WelcomeDialog = {}
UI.WelcomeDialog = WelcomeDialog

WelcomeDialog.NAME = "CraftBuddyWelcomeDialog"
WelcomeDialog.MAX_PROMPTS = 2
-- English first: it is the default (the primary button, and what ✕ keeps); Turkish is the option.
WelcomeDialog.LANGUAGES = { "enUS", "trTR" }
WelcomeDialog.DEFAULT = "enUS"
local OWNER = "UI.WelcomeDialog"

local dialog
local fromLogin = false -- shown by the first-login rule (then its closing gives the hint)

-- How to open CraftBuddy, once per account.
function WelcomeDialog.ShowHint()
  if ns.DB:Get("hints.welcome") == true then return end
  ns.DB:Set("hints.welcome", true)
  Util.Print(L.HINT_OPEN)
end

-- true when the first-login rule asks for the window now.
function WelcomeDialog.ShouldPrompt()
  if ns.DB:Get("settings.language") ~= nil then return false end
  return (tonumber(ns.DB:Get("hints.languagePrompt")) or 0) < WelcomeDialog.MAX_PROMPTS
end

---------------------------------------------------------------------------
-- Closing
---------------------------------------------------------------------------

local function finish()
  ns.Bus:UnlistenAll(OWNER)
  local hint = fromLogin
  fromLogin = false
  if hint then WelcomeDialog.ShowHint() end
end

-- Fades out (instantly with reduced motion), then hides.
local function fadeOut()
  local group = dialog.fadeOut
  if group == nil then
    group = dialog.CreateAnimationGroup and dialog:CreateAnimationGroup() or false
    if group then
      local alpha = group:CreateAnimation("Alpha")
      alpha:SetFromAlpha(1)
      alpha:SetToAlpha(0)
      alpha:SetDuration(Theme.motion.windowOpen)
      group:SetScript("OnFinished", function() dialog:Hide() end)
    end
    dialog.fadeOut = group
  end
  if group and Theme.motion.enabled then
    group:Stop()
    group:Play()
  else
    dialog:Hide()
  end
end

local showStep -- below

local function choose(lang)
  ns.Bus:UnlistenAll(OWNER) -- Locale:Set below would call back into this
  if ns.DB:Get("settings.language") ~= lang then ns.Locale:Set(lang) end
  showStep(2) -- how to use CraftBuddy, in the chosen language
end

-- Start on the second step: the chosen preset, then the window goes and the hint follows.
local function start()
  local preset
  for _, p in ipairs(ns.Data.Presets) do
    if p.id == dialog.preset then preset = p end
  end
  if preset then
    ns.Services.Features:Apply(preset.features)
    ns.DB:Set("hints.preset", preset.id)
  end
  if dialog:IsShown() then fadeOut() end
  finish() -- the hint comes in the chosen language
  if preset and preset.page then UI.MainFrame:Open(preset.page) end
end

-- ✕: no choice (the first step: English stays in use, the window may come back next login; the
-- second: the language stays, no preset).
local function dismiss()
  dialog:Hide()
  finish()
end

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------

-- Dictionary text is read past L, so it is pseudo-localized here as L would do.
local function pseudo(value)
  if ns.Locale:IsPseudo() then return ns.Locale.PseudoText(value) end
  return value
end

local function text(lang, key)
  local dict = ns.Locale:GetDictionary(lang)
  local value = dict and dict[key]
  if value == nil then return L[key] end
  return pseudo(value)
end

local function fontString(parent, token, colorToken)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("CENTER")
  Widgets.TextColor(fs, colorToken)
  return fs
end

-- The second step: the step bars, a title, the presets as radio cards, Back and Start.
local buildPresets
local OPTION_PAD = Theme.space[3]
local RADIO = 14

local function paintOption(option)
  local on = dialog.preset == option.preset.id
  Widgets.SetSurface(option, on and "bg.raised" or "bg.raised", (on and "accent") or (option.hovered and "border.strong") or "border.strong")
  Widgets.PaintOrHide(option.wash, on and "accent.soft" or nil)
  Widgets.Paint(option.ring, on and "accent" or "text.muted")
  option.dot:SetShown(on)
end

local function paintOptions()
  for _, option in ipairs(dialog.options) do paintOption(option) end
  dialog.note:SetShown(dialog.preset == "recommended")
end

local function newOption(preset)
  local option = CreateFrame("Button", nil, dialog)
  option.preset = preset
  Widgets.Surface(option, "card")
  option.wash = Widgets.RoundedTexture(option, "BACKGROUND", "card", 1, 2)
  option.ring = option:CreateTexture(nil, "ARTWORK")
  option.ring:SetTexture(Theme.texture("pin-ring"))
  option.ring:SetSize(RADIO, RADIO)
  option.ring:SetPoint("TOPLEFT", option, "TOPLEFT", OPTION_PAD, -(OPTION_PAD + 1))
  option.dot = option:CreateTexture(nil, "ARTWORK", nil, 1)
  option.dot:SetTexture(Theme.texture("pin"))
  option.dot:SetSize(RADIO - 7, RADIO - 7)
  option.dot:SetPoint("CENTER", option.ring, "CENTER", 0, 0)
  Widgets.Paint(option.dot, "accent")
  option.title = option:CreateFontString(nil, "OVERLAY")
  option.title:SetFontObject(Theme.font("heading"))
  option.title:SetJustifyH("LEFT")
  Widgets.TextColor(option.title, "text.primary")
  option.title:SetPoint("TOPLEFT", option.ring, "TOPRIGHT", Theme.space[3], 1)
  if preset.recommended then
    option.badge = UI.Badge:Create(option, { variant = "accent", textKey = "PRESET_BADGE" })
    option.badge:SetPoint("LEFT", option.title, "RIGHT", Theme.space[2], 0)
  end
  option.desc = option:CreateFontString(nil, "OVERLAY")
  option.desc:SetFontObject(Theme.font("body"))
  option.desc:SetJustifyH("LEFT")
  option.desc:SetJustifyV("TOP")
  option.desc:SetWordWrap(true)
  Widgets.TextColor(option.desc, "text.secondary")
  option.desc:SetPoint("TOPLEFT", option.title, "BOTTOMLEFT", 0, -2)
  option.desc:SetPoint("RIGHT", option, "RIGHT", -OPTION_PAD, 0)
  option:RegisterForClicks("LeftButtonUp")
  option:SetScript("OnEnter", function() option.hovered = true; paintOption(option) end)
  option:SetScript("OnLeave", function() option.hovered = false; paintOption(option) end)
  option:SetScript("OnClick", function()
    dialog.preset = preset.id
    paintOptions()
  end)
  return option
end

buildPresets = function()
  dialog.bars = {}
  for i = 1, 2 do
    local bar = dialog:CreateTexture(nil, "ARTWORK")
    bar:SetColorTexture(1, 1, 1, 1)
    bar:SetSize(18, 3)
    Widgets.Paint(bar, "accent")
    dialog.bars[i] = bar
  end
  dialog.presetTitle = dialog:CreateFontString(nil, "OVERLAY")
  dialog.presetTitle:SetFontObject(Theme.font("title"))
  dialog.presetTitle:SetJustifyH("LEFT")
  Widgets.TextColor(dialog.presetTitle, "text.primary")
  dialog.presetSubtitle = dialog:CreateFontString(nil, "OVERLAY")
  dialog.presetSubtitle:SetFontObject(Theme.font("body"))
  dialog.presetSubtitle:SetJustifyH("LEFT")
  Widgets.TextColor(dialog.presetSubtitle, "text.secondary")
  dialog.options = {}
  for i, preset in ipairs(ns.Data.Presets) do
    dialog.options[i] = newOption(preset)
    if preset.recommended then dialog.preset = preset.id end
  end
  dialog.note = dialog:CreateFontString(nil, "OVERLAY")
  dialog.note:SetFontObject(Theme.font("caption"))
  dialog.note:SetJustifyH("LEFT")
  dialog.note:SetWordWrap(true)
  Widgets.TextColor(dialog.note, "text.muted")
  dialog.stepText = dialog:CreateFontString(nil, "OVERLAY")
  dialog.stepText:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(dialog.stepText, "text.muted")
  dialog.start = UI.Button:Create(dialog, { variant = "primary", textKey = "PRESET_START", onClick = start })
  dialog.back = UI.Button:Create(dialog, { variant = "ghost", textKey = "PRESET_BACK", onClick = function() showStep(1) end })
  dialog.step2 = { dialog.bars[1], dialog.bars[2], dialog.presetTitle, dialog.presetSubtitle, dialog.note, dialog.stepText,
    dialog.start, dialog.back }
  for _, option in ipairs(dialog.options) do dialog.step2[#dialog.step2 + 1] = option end
  for _, region in ipairs(dialog.step2) do region:Hide() end
end

-- The second step's texts and layout, in the chosen language.
local function layoutPresets()
  local pad = Theme.space[6]
  local width = Theme.size.welcomePresets
  dialog:SetWidth(width)
  local inner = width - 2 * pad
  local y = pad
  dialog.bars[1]:ClearAllPoints()
  dialog.bars[1]:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  dialog.bars[2]:ClearAllPoints()
  dialog.bars[2]:SetPoint("LEFT", dialog.bars[1], "RIGHT", Theme.space[1], 0)
  y = y + 3 + Theme.space[3]
  ns.UI.Text.Set(dialog.presetTitle, "PRESET_TITLE")
  ns.UI.Text.Set(dialog.presetSubtitle, "PRESET_SUBTITLE")
  dialog.presetTitle:ClearAllPoints()
  dialog.presetTitle:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  y = y + Widgets.TextHeight(dialog.presetTitle) + Theme.space[1]
  dialog.presetSubtitle:ClearAllPoints()
  dialog.presetSubtitle:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  y = y + Widgets.TextHeight(dialog.presetSubtitle) + Theme.space[4]
  for _, option in ipairs(dialog.options) do
    ns.UI.Text.Set(option.title, option.preset.titleKey)
    ns.UI.Text.Set(option.desc, option.preset.descKey)
    if option.badge then option.badge:SetTextKey("PRESET_BADGE") end
    option:SetWidth(inner)
    option:ClearAllPoints()
    option:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
    local h = OPTION_PAD + Widgets.TextHeight(option.title) + 2 + Widgets.TextHeight(option.desc) + OPTION_PAD
    option:SetHeight(math_max(h, 2 * OPTION_PAD + RADIO))
    y = y + option:GetHeight() + Theme.space[2]
  end
  ns.UI.Text.Set(dialog.note, "PRESET_NOTE")
  dialog.note:SetWidth(inner)
  dialog.note:ClearAllPoints()
  dialog.note:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  y = y + Widgets.TextHeight(dialog.note) + Theme.space[4]
  ns.UI.Text.Set(dialog.stepText, "PRESET_STEP")
  dialog.start:ClearAllPoints()
  dialog.start:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", -pad, -y)
  dialog.back:ClearAllPoints()
  dialog.back:SetPoint("RIGHT", dialog.start, "LEFT", -Theme.space[2], 0)
  dialog.stepText:ClearAllPoints()
  dialog.stepText:SetPoint("LEFT", dialog, "TOPLEFT", pad, -(y + Theme.size.control / 2))
  y = y + Theme.size.control
  dialog:SetHeight(y + pad)
  paintOptions()
end

local function build()
  local pad = Theme.space[6]
  local width = Theme.size.welcomeWidth
  dialog = UI.Panel:Create(UIParent, { variant = "window", name = WelcomeDialog.NAME })
  dialog:Hide()
  dialog:SetFrameStrata("DIALOG")
  dialog:SetToplevel(true)
  dialog:EnableMouse(true) -- clicks on it do not reach what is under it
  dialog:SetClampedToScreen(true)
  dialog:SetWidth(width)
  dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 0)

  dialog.close = UI.IconButton:Create(dialog, { icon = "close", tooltipKey = "ACTION_CLOSE", onClick = dismiss })
  dialog.close:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", -Theme.space[2], -Theme.space[2])

  dialog.logo = dialog:CreateTexture(nil, "ARTWORK")
  dialog.logo:SetTexture(Theme.texture("logo"))
  dialog.logo:SetSize(Theme.icon.row, Theme.icon.row)
  dialog.logo:SetPoint("TOP", dialog, "TOP", 0, -pad)
  Widgets.Paint(dialog.logo, "accent")

  dialog.title = fontString(dialog, "title", "text.primary")
  dialog.subtitle = fontString(dialog, "body", "text.secondary")

  dialog.buttons = {}
  local gap = Theme.space[3]
  local buttonWidth = (width - 2 * pad - gap) / 2
  for i, lang in ipairs(WelcomeDialog.LANGUAGES) do
    local default = lang == WelcomeDialog.DEFAULT
    local b = UI.Button:Create(dialog, { variant = default and "primary" or "secondary", width = buttonWidth,
      onClick = function() choose(lang) end })
    b:SetHeight(Theme.size.buttonLarge)
    b.label:SetFontObject(Theme.font("heading"))
    b.lang = lang
    -- Hover draws an accent rim over the button's own state (mockup .btn.big:hover).
    if not default then b:HookScript("OnEnter", function(self) if self.enabled then Widgets.Paint(self.border, "accent") end end) end
    dialog.buttons[i] = b
  end

  dialog.footers = {}
  for i = 1, 2 do
    local fs = fontString(dialog, "caption", "text.muted")
    fs:SetWidth(width - 2 * pad)
    dialog.footers[i] = fs
  end
  dialog.step1 = { dialog.logo, dialog.title, dialog.subtitle, dialog.buttons[1], dialog.buttons[2], dialog.footers[1], dialog.footers[2] }
  buildPresets()
end

-- Texts and the vertical layout; again when the long text test is turned on or off.
local function refresh()
  local pad = Theme.space[6]
  local first, second = WelcomeDialog.LANGUAGES[1], WelcomeDialog.LANGUAGES[2]
  dialog.pseudo = ns.Locale:IsPseudo()
  dialog.title:SetText(text(first, "WELCOME_TITLE"))
  dialog.subtitle:SetText(text(second, "WELCOME_TITLE"))
  for _, b in ipairs(dialog.buttons) do
    b:SetLabel(pseudo(ns.Locale:GetLanguageName(b.lang)))
  end
  for i, lang in ipairs({ first, second }) do
    dialog.footers[i]:SetText(text(lang, "WELCOME_FOOTER"))
  end

  -- Top to bottom: logo, title, subtitle, buttons, the two footer lines.
  local y = pad + Theme.icon.row + Theme.space[3]
  dialog.title:ClearAllPoints()
  dialog.title:SetPoint("TOP", dialog, "TOP", 0, -y)
  y = y + Widgets.TextHeight(dialog.title) + Theme.space[1]
  dialog.subtitle:ClearAllPoints()
  dialog.subtitle:SetPoint("TOP", dialog, "TOP", 0, -y)
  y = y + Widgets.TextHeight(dialog.subtitle) + Theme.space[4] + Theme.space[1]
  dialog.buttons[1]:ClearAllPoints()
  dialog.buttons[1]:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  dialog.buttons[2]:ClearAllPoints()
  dialog.buttons[2]:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", -pad, -y)
  y = y + Theme.size.buttonLarge + Theme.space[4]
  for _, fs in ipairs(dialog.footers) do
    fs:ClearAllPoints()
    fs:SetPoint("TOP", dialog, "TOP", 0, -y)
    y = y + math_max(Widgets.TextHeight(fs), Theme.space[3]) + 2
  end
  dialog:SetHeight(y + pad)
end

-- Which step the window shows: 1 the language, 2 how to use CraftBuddy.
showStep = function(step)
  dialog.step = step
  for _, region in ipairs(dialog.step1) do region:SetShown(step == 1) end
  for _, region in ipairs(dialog.step2) do region:SetShown(step == 2) end
  if step == 2 then
    layoutPresets()
  else
    dialog:SetWidth(Theme.size.welcomeWidth)
    refresh()
    -- a language picked again moves on; one set elsewhere too
    ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", function(lang)
      if not dialog:IsShown() or dialog.step ~= 1 then return end
      if dialog.pseudo ~= ns.Locale:IsPseudo() then
        refresh()
      elseif ns.DB:Get("settings.language") ~= nil then
        choose(lang)
      end
    end, OWNER)
  end
end

function WelcomeDialog:GetStep()
  return dialog and dialog.step
end

---------------------------------------------------------------------------
-- Showing
---------------------------------------------------------------------------

-- Shows the window. fromLoginRule: the first-login rule asked (counts as a showing).
function WelcomeDialog:Show(fromLoginRule)
  if not dialog then build() end
  if dialog.pseudo ~= ns.Locale:IsPseudo() then refresh() end -- first showing, or toggled while hidden
  fromLogin = fromLoginRule == true
  if fromLogin then
    ns.DB:Set("hints.languagePrompt", (tonumber(ns.DB:Get("hints.languagePrompt")) or 0) + 1)
  end
  if dialog.fadeOut then dialog.fadeOut:Stop() end
  dialog:SetAlpha(1)
  dialog:Show()
  dialog:Raise()
  Widgets.FadeIn(dialog, Theme.motion.windowOpen)
  -- A language chosen elsewhere (/craftbuddy lang, Settings) answers the question too; the long text
  -- test sends the same message and only redraws.
  showStep(1)
end

function WelcomeDialog:IsShown()
  return dialog ~= nil and dialog:IsShown() == true
end

function WelcomeDialog:GetFrame()
  return dialog
end

-- PLAYER_LOGIN, last (Bootstrap): the window on a first login, else the hint once.
function WelcomeDialog:Init()
  if self.ShouldPrompt() then
    self:Show(true)
  else
    self.ShowHint()
  end
end

ns.Slash:RegisterDebug("welcome", function()
  WelcomeDialog:Show(false)
  Util.Print(L.DEBUG_WELCOME_SHOWN)
end)
