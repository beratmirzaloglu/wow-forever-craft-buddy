-- WelcomeDialog (docs/04-UI-UX.md §4.8, 11 §2): on the first login, while no language is chosen,
-- a small window asks for one. It is written in both languages at once (the user's language is not
-- known yet), each text from its own dictionary:
--
--   [logo]  Welcome to CraftBuddy / CraftBuddy'ye hoş geldin
--   [ English ]  [ Türkçe ]           (40 px; English is the default: the primary button)
--   You can change this anytime in Settings. / Ayarlar'dan istediğin zaman …
--
-- A choice is saved and applied at once (Locale:Set) and the window turns to its second step, now in the chosen
-- language: the look (ADR-081). Two cards side by side, each with a small picture drawn from its own theme's pieces;
-- a click applies the theme at once (the window itself changes, so the player sees it), Next goes on.
--
--   ▬ ▬ ▬ Step 2 of 3                                     ✕
--   Choose a look
--   It changes at once, so try both. You can switch anytime in Settings.
--   ┌──────────────────┐ ┌──────────────────┐
--   │ [dark, gold pill]│ │ [rock, red button]│   the chosen card has the accent rim and a tick
--   │ Modern        [✓]│ │ Classic        [ ]│
--   │ CraftBuddy's own │ │ The game's own    │
--   └──────────────────┘ └──────────────────┘
--                                                   [Back] [Next]
--
-- The third step (P23-14, 25 §7, ADR-048): how to use CraftBuddy.
--
--   ▬ ▬ ▬ Step 3 of 3                                     ✕
--   What do you do?
--   I'll switch a few features on for what you pick. The rest stays off.
--   [⛏] Gathering        session, skinnable corpses, tracking …   [✓]   cards you tick, in the
--   [⚒] Crafting         guide, trade window panel, tooltips …    [ ]   interest's colour; the
--   [🐟] Fishing          one-key fishing, sound, catch alerts      [✓]   character's kinds of
--   [⚡] Everyday help    auto-repair, junk, the info bar           [ ]   profession start ticked
--   Every switch is in Settings → Features.
--   [Turn nothing on]                                [Back] [Start]
--
-- Start switches on the ticked interests' features (Data/Presets.lua through Services/Features.lua);
-- "Turn nothing on" leaves everything off. The window fades out and the hint on how to open CraftBuddy follows in the chosen language.
-- ESC and clicks outside do not close it; its ✕ does: on the first step English stays in use, nothing
-- is saved, and the window comes back once more on the next login (hints.languagePrompt counts the
-- showings, at most 2); on the later ones the language and the theme stay and no preset is applied. A language set
-- elsewhere (/craftbuddy lang) counts as the choice. The long text test (/craftbuddy debug locale long, 11 §8)
-- marks its texts like L's and only redraws the window.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local UI = ns.UI
local L = ns.L
local ipairs, pairs, tonumber, math_max = ipairs, pairs, tonumber, math.max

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
  showStep(2) -- the look, in the chosen language
end

-- The interests that start chosen: the kinds of profession the character has.
function WelcomeDialog.Preselect(presets, professions)
  local have = {}
  for _, p in ipairs(professions or {}) do
    local prof = ns.Data.ProfessionByKey[p.key]
    have[p.key] = true
    if prof then have[prof.group] = true end
  end
  local chosen = {}
  for _, preset in ipairs(presets) do
    for _, kind in ipairs(preset.kinds or {}) do
      if have[kind] then chosen[preset.id] = true end
    end
  end
  return chosen
end

-- The features the chosen interests switch on, each once, in interest order.
function WelcomeDialog.FeaturesFor(presets, chosen)
  local out, seen = {}, {}
  for _, preset in ipairs(presets) do
    if chosen[preset.id] then
      for _, id in ipairs(preset.features) do
        if not seen[id] then seen[id] = true; out[#out + 1] = id end
      end
    end
  end
  return out
end

-- Start on the second step: the chosen interests' features, then the window goes and the hint follows.
-- none: "Turn nothing on".
local function start(none)
  local chosen = none and {} or dialog.chosen
  local ids = {}
  for _, preset in ipairs(ns.Data.Presets) do if chosen[preset.id] then ids[#ids + 1] = preset.id end end
  ns.Services.Features:Apply(WelcomeDialog.FeaturesFor(ns.Data.Presets, chosen))
  ns.DB:Set("hints.preset", table.concat(ids, ","))
  if dialog:IsShown() then fadeOut() end
  finish() -- the hint comes in the chosen language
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

-- The second step: the step bars, a title, the interests as cards you tick, "Turn nothing on" and Start.
local buildPresets
local OPTION_PAD = Theme.space[3]
local CHECK = 18

local function paintOption(option)
  local on = dialog.chosen[option.preset.id] == true
  local hue = option.preset.hue
  Widgets.SetSurface(option, "bg.raised", (on and hue) or (option.hovered and "border.strong") or "border.subtle")
  Widgets.PaintOrHide(option.wash, on and hue or nil, 0.1)
  Widgets.SetSurface(option.check, on and hue or nil, on and nil or "border.strong")
  option.tick:SetShown(on)
end

local function paintOptions()
  for _, option in ipairs(dialog.options) do paintOption(option) end
  local any = false
  for _ in pairs(dialog.chosen) do any = true end
  dialog.start:SetEnabled(any)
end

local function newOption(preset)
  local option = CreateFrame("Button", nil, dialog)
  option.preset = preset
  Widgets.Surface(option, "card")
  option.wash = Widgets.RoundedTexture(option, "BACKGROUND", "card", 1, 2)
  option.tile = CreateFrame("Frame", nil, option)
  option.tile:SetSize(Theme.icon.card - 4, Theme.icon.card - 4)
  option.tile:SetPoint("LEFT", option, "LEFT", OPTION_PAD, 0)
  Widgets.Surface(option.tile, "control")
  Widgets.SetSurface(option.tile, preset.hue, nil, 0.16)
  option.icon = option.tile:CreateTexture(nil, "ARTWORK")
  option.icon:SetTexture(Theme.texture(preset.icon))
  option.icon:SetSize(Theme.icon.category, Theme.icon.category)
  option.icon:SetPoint("CENTER", option.tile, "CENTER", 0, 0)
  Widgets.Paint(option.icon, preset.hue)
  option.check = CreateFrame("Frame", nil, option)
  option.check:SetSize(CHECK, CHECK)
  option.check:SetPoint("RIGHT", option, "RIGHT", -OPTION_PAD, 0)
  Widgets.Surface(option.check, "badge")
  option.tick = option.check:CreateTexture(nil, "ARTWORK")
  option.tick:SetTexture(Theme.texture("check"))
  option.tick:SetSize(CHECK - 6, CHECK - 6)
  option.tick:SetPoint("CENTER", option.check, "CENTER", 0, 0)
  Widgets.Paint(option.tick, "text.onAccent")
  option.title = option:CreateFontString(nil, "OVERLAY")
  option.title:SetFontObject(Theme.font("heading"))
  option.title:SetJustifyH("LEFT")
  Widgets.TextColor(option.title, "text.primary")
  option.title:SetPoint("TOPLEFT", option.tile, "TOPRIGHT", Theme.space[3], 0)
  option.desc = option:CreateFontString(nil, "OVERLAY")
  option.desc:SetFontObject(Theme.font("caption"))
  option.desc:SetJustifyH("LEFT")
  option.desc:SetJustifyV("TOP")
  option.desc:SetWordWrap(true)
  Widgets.TextColor(option.desc, "text.secondary")
  option.desc:SetPoint("TOPLEFT", option.title, "BOTTOMLEFT", 0, -2)
  option.desc:SetPoint("RIGHT", option.check, "LEFT", -Theme.space[3], 0)
  option:RegisterForClicks("LeftButtonUp")
  option:SetScript("OnEnter", function() option.hovered = true; paintOption(option) end)
  option:SetScript("OnLeave", function() option.hovered = false; paintOption(option) end)
  option:SetScript("OnClick", function()
    dialog.chosen[preset.id] = not dialog.chosen[preset.id] or nil
    paintOptions()
  end)
  return option
end

-- The step bars and "Step n of 3" over the second and third steps: done and current steps in the accent.
WelcomeDialog.STEPS = 3
local function buildSteps()
  dialog.bars = {}
  for i = 1, WelcomeDialog.STEPS do
    local bar = dialog:CreateTexture(nil, "ARTWORK")
    bar:SetColorTexture(1, 1, 1, 1)
    bar:SetSize(18, 3)
    dialog.bars[i] = bar
  end
  dialog.stepText = dialog:CreateFontString(nil, "OVERLAY")
  dialog.stepText:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(dialog.stepText, "text.muted")
end

-- Places the bars and the step text at the top; returns the y under them.
local function layoutSteps(step, key)
  local pad = Theme.space[6]
  for i, bar in ipairs(dialog.bars) do
    bar:ClearAllPoints()
    if i == 1 then
      bar:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -pad)
    else
      bar:SetPoint("LEFT", dialog.bars[i - 1], "RIGHT", Theme.space[1], 0)
    end
    Widgets.Paint(bar, i <= step and "accent" or "border.strong")
    bar:Show()
  end
  ns.UI.Text.Set(dialog.stepText, key)
  dialog.stepText:ClearAllPoints()
  dialog.stepText:SetPoint("LEFT", dialog.bars[#dialog.bars], "RIGHT", Theme.space[2], 0)
  dialog.stepText:Show()
  return pad + 3 + Theme.space[4]
end

---------------------------------------------------------------------------
-- The second step: the look (ADR-081)
---------------------------------------------------------------------------

local THEME_PREVIEW = 76 -- the picture's height in a theme card
local THEME_GAP = Theme.space[3]

-- A colour of a theme's own palette (the pictures show their theme whatever the theme in use).
local function paletteColor(theme, token)
  local c = Theme.palettes[theme][token]
  return c[1], c[2], c[3], c[4]
end

local function solid(parent, layer, sub)
  local tex = parent:CreateTexture(nil, layer, nil, sub)
  tex:SetColorTexture(1, 1, 1, 1)
  return tex
end

-- Modern: the dark window, the sidebar, a selected row with its gold bar, a gold button and a switch.
local function modernPicture(pic)
  local bg = Widgets.RoundedTexture(pic, "ARTWORK", "control", 0, 1)
  bg:SetVertexColor(paletteColor("modern", "bg.window"))
  local side = solid(pic, "ARTWORK", 2)
  side:SetPoint("TOPLEFT", pic, "TOPLEFT", 3, -3)
  side:SetPoint("BOTTOMLEFT", pic, "BOTTOMLEFT", 3, 3)
  side:SetWidth(44)
  side:SetVertexColor(paletteColor("modern", "bg.sidebar"))
  local row = Widgets.RoundedTexture(pic, "ARTWORK", "badge", 0, 3)
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", pic, "TOPLEFT", 7, -14)
  row:SetSize(36, 10)
  row:SetVertexColor(paletteColor("modern", "bg.selected"))
  local mark = solid(pic, "ARTWORK", 4)
  mark:SetPoint("LEFT", row, "LEFT", 0, 0)
  mark:SetSize(2, 6)
  mark:SetVertexColor(paletteColor("modern", "accent"))
  for i = 1, 2 do
    local line = solid(pic, "ARTWORK", 3)
    line:SetPoint("TOPLEFT", pic, "TOPLEFT", 58, -10 - (i - 1) * 10)
    line:SetSize(i == 1 and 56 or 38, 4)
    line:SetVertexColor(paletteColor("modern", i == 1 and "text.primary" or "text.muted"))
  end
  local button = Widgets.RoundedTexture(pic, "ARTWORK", "badge", 0, 3)
  button:ClearAllPoints()
  button:SetPoint("BOTTOMLEFT", pic, "BOTTOMLEFT", 58, 10)
  button:SetSize(46, 16)
  button:SetVertexColor(paletteColor("modern", "accent"))
  local switch = Widgets.RoundedTexture(pic, "ARTWORK", 8, 0, 3)
  switch:ClearAllPoints()
  switch:SetPoint("LEFT", button, "RIGHT", Theme.space[2], 0)
  switch:SetSize(24, 14)
  switch:SetVertexColor(paletteColor("modern", "accent"))
end

-- Classic: the game's rock, a red panel button, a check box and gold text, drawn with the game's own textures.
local function classicPicture(pic)
  local art = ns.UI.Skin.ART
  local edge = solid(pic, "ARTWORK", 0)
  edge:SetAllPoints(pic)
  edge:SetVertexColor(paletteColor("classic", "border.strong"))
  local rock = pic:CreateTexture(nil, "ARTWORK", nil, 1)
  rock:SetTexture(art.rock, "REPEAT", "REPEAT")
  rock:SetHorizTile(true)
  rock:SetVertTile(true)
  rock:SetPoint("TOPLEFT", pic, "TOPLEFT", 1, -1)
  rock:SetPoint("BOTTOMRIGHT", pic, "BOTTOMRIGHT", -1, 1)
  for i = 1, 2 do
    local line = solid(pic, "ARTWORK", 3)
    line:SetPoint("TOPLEFT", pic, "TOPLEFT", 10, -10 - (i - 1) * 10)
    line:SetSize(i == 1 and 64 or 44, 4)
    line:SetVertexColor(paletteColor("classic", i == 1 and "text.heading" or "text.secondary"))
  end
  local pieces = { { 0, 0.09375 }, { 0.09375, 0.53125 }, { 0.53125, 0.625 } }
  local x, widths = 10, { 12, 40, 12 }
  for i, coords in ipairs(pieces) do
    local tex = pic:CreateTexture(nil, "ARTWORK", nil, 3)
    tex:SetTexture(art.button.up)
    tex:SetTexCoord(coords[1], coords[2], 0, 0.6875)
    tex:SetSize(widths[i], 22)
    tex:SetPoint("BOTTOMLEFT", pic, "BOTTOMLEFT", x, 7)
    x = x + widths[i]
  end
  local box = pic:CreateTexture(nil, "ARTWORK", nil, 3)
  box:SetTexture(art.check.up)
  box:SetSize(24, 24)
  box:SetPoint("BOTTOMLEFT", pic, "BOTTOMLEFT", x + Theme.space[2], 6)
  local check = pic:CreateTexture(nil, "ARTWORK", nil, 4)
  check:SetTexture(art.check.check)
  check:SetAllPoints(box)
end

local function paintThemeCard(card)
  local on = Theme.Current() == card.theme
  Widgets.SetSurface(card, "bg.raised", (on and "accent") or (card.hovered and "border.strong") or "border.subtle")
  Widgets.PaintOrHide(card.wash, on and "accent" or nil, 0.08)
  Widgets.SetSurface(card.check, on and "accent" or nil, on and nil or "border.strong")
  card.tick:SetShown(on)
end

local function paintThemeCards()
  for _, card in ipairs(dialog.themeCards) do paintThemeCard(card) end
end

local function newThemeCard(theme)
  local card = CreateFrame("Button", nil, dialog)
  card.theme = theme
  Widgets.Surface(card, "card")
  card.wash = Widgets.RoundedTexture(card, "BACKGROUND", "card", 1, 2)
  card.picture = CreateFrame("Frame", nil, card)
  card.picture:SetPoint("TOPLEFT", card, "TOPLEFT", OPTION_PAD, -OPTION_PAD)
  card.picture:SetPoint("TOPRIGHT", card, "TOPRIGHT", -OPTION_PAD, -OPTION_PAD)
  card.picture:SetHeight(THEME_PREVIEW)
  if theme == "classic" then classicPicture(card.picture) else modernPicture(card.picture) end
  card.check = CreateFrame("Frame", nil, card)
  card.check:SetSize(CHECK, CHECK)
  card.check:SetPoint("TOPRIGHT", card.picture, "BOTTOMRIGHT", 0, -Theme.space[3])
  Widgets.Surface(card.check, "badge")
  card.tick = card.check:CreateTexture(nil, "ARTWORK")
  card.tick:SetTexture(Theme.texture("check"))
  card.tick:SetSize(CHECK - 6, CHECK - 6)
  card.tick:SetPoint("CENTER", card.check, "CENTER", 0, 0)
  Widgets.Paint(card.tick, "text.onAccent")
  card.title = card:CreateFontString(nil, "OVERLAY")
  card.title:SetFontObject(Theme.font("heading"))
  card.title:SetJustifyH("LEFT")
  Widgets.TextColor(card.title, "text.primary")
  card.title:SetPoint("TOPLEFT", card.picture, "BOTTOMLEFT", 0, -Theme.space[3])
  card.title:SetPoint("RIGHT", card.check, "LEFT", -Theme.space[2], 0)
  card.desc = card:CreateFontString(nil, "OVERLAY")
  card.desc:SetFontObject(Theme.font("caption"))
  card.desc:SetJustifyH("LEFT")
  card.desc:SetJustifyV("TOP")
  card.desc:SetWordWrap(true)
  Widgets.TextColor(card.desc, "text.secondary")
  card.desc:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -2)
  card.desc:SetPoint("RIGHT", card, "RIGHT", -OPTION_PAD, 0)
  card:RegisterForClicks("LeftButtonUp")
  card:SetScript("OnEnter", function() card.hovered = true; paintThemeCard(card) end)
  card:SetScript("OnLeave", function() card.hovered = false; paintThemeCard(card) end)
  card:SetScript("OnClick", function()
    if Theme.Current() ~= theme then Theme.Set(theme) end -- the window repaints, then relays itself out
    paintThemeCards()
  end)
  return card
end

local function buildThemes()
  dialog.themeTitle = dialog:CreateFontString(nil, "OVERLAY")
  dialog.themeTitle:SetFontObject(Theme.font("title"))
  dialog.themeTitle:SetJustifyH("LEFT")
  Widgets.TextColor(dialog.themeTitle, "text.primary")
  dialog.themeSubtitle = dialog:CreateFontString(nil, "OVERLAY")
  dialog.themeSubtitle:SetFontObject(Theme.font("body"))
  dialog.themeSubtitle:SetJustifyH("LEFT")
  dialog.themeSubtitle:SetWordWrap(true)
  Widgets.TextColor(dialog.themeSubtitle, "text.secondary")
  dialog.themeCards = {}
  for i, theme in ipairs(Theme.THEMES) do dialog.themeCards[i] = newThemeCard(theme) end
  dialog.next = UI.Button:Create(dialog, { variant = "primary", textKey = "THEME_NEXT", onClick = function() showStep(3) end })
  dialog.themeBack = UI.Button:Create(dialog, { variant = "ghost", textKey = "PRESET_BACK", onClick = function() showStep(1) end })
  dialog.step2 = { dialog.themeTitle, dialog.themeSubtitle, dialog.next, dialog.themeBack }
  for _, card in ipairs(dialog.themeCards) do dialog.step2[#dialog.step2 + 1] = card end
  for _, region in ipairs(dialog.step2) do region:Hide() end
end

-- The second step's texts and layout, in the chosen language and the theme in use.
local function layoutThemes()
  local pad = Theme.space[6]
  local width = Theme.size.welcomePresets
  dialog:SetWidth(width)
  local inner = width - 2 * pad
  local y = layoutSteps(2, "THEME_STEP")
  ns.UI.Text.Set(dialog.themeTitle, "THEME_TITLE")
  ns.UI.Text.Set(dialog.themeSubtitle, "THEME_SUBTITLE")
  dialog.themeTitle:ClearAllPoints()
  dialog.themeTitle:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  y = y + Widgets.TextHeight(dialog.themeTitle) + Theme.space[1]
  dialog.themeSubtitle:SetWidth(inner)
  dialog.themeSubtitle:ClearAllPoints()
  dialog.themeSubtitle:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  y = y + Widgets.TextHeight(dialog.themeSubtitle) + Theme.space[4]
  local cardWidth = math.floor((inner - THEME_GAP) / 2)
  local tallest = 0
  for i, card in ipairs(dialog.themeCards) do
    local key = card.theme == "classic" and "THEME_CLASSIC" or "THEME_MODERN"
    ns.UI.Text.Set(card.title, key)
    ns.UI.Text.Set(card.desc, key .. "_DESC")
    card:SetWidth(cardWidth)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad + (i - 1) * (cardWidth + THEME_GAP), -y)
    local h = OPTION_PAD + THEME_PREVIEW + Theme.space[3] + math_max(Widgets.TextHeight(card.title), CHECK) + 2
      + Widgets.TextHeight(card.desc) + OPTION_PAD
    tallest = math_max(tallest, h)
  end
  for _, card in ipairs(dialog.themeCards) do card:SetHeight(tallest) end
  y = y + tallest + Theme.space[4]
  dialog.next:ClearAllPoints()
  dialog.next:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", -pad, -y)
  dialog.themeBack:ClearAllPoints()
  dialog.themeBack:SetPoint("RIGHT", dialog.next, "LEFT", -Theme.space[2], 0)
  y = y + Theme.size.control
  dialog:SetHeight(y + pad)
  paintThemeCards()
end

---------------------------------------------------------------------------
-- The third step: how to use CraftBuddy
---------------------------------------------------------------------------

buildPresets = function()
  dialog.presetTitle = dialog:CreateFontString(nil, "OVERLAY")
  dialog.presetTitle:SetFontObject(Theme.font("title"))
  dialog.presetTitle:SetJustifyH("LEFT")
  Widgets.TextColor(dialog.presetTitle, "text.primary")
  dialog.presetSubtitle = dialog:CreateFontString(nil, "OVERLAY")
  dialog.presetSubtitle:SetFontObject(Theme.font("body"))
  dialog.presetSubtitle:SetJustifyH("LEFT")
  dialog.presetSubtitle:SetWordWrap(true)
  Widgets.TextColor(dialog.presetSubtitle, "text.secondary")
  dialog.chosen = WelcomeDialog.Preselect(ns.Data.Presets, ns.Services.Player:GetProfessions())
  dialog.options = {}
  for i, preset in ipairs(ns.Data.Presets) do dialog.options[i] = newOption(preset) end
  dialog.note = dialog:CreateFontString(nil, "OVERLAY")
  dialog.note:SetFontObject(Theme.font("caption"))
  dialog.note:SetJustifyH("LEFT")
  dialog.note:SetWordWrap(true)
  Widgets.TextColor(dialog.note, "text.muted")
  dialog.start = UI.Button:Create(dialog, { variant = "primary", textKey = "PRESET_START", onClick = function() start(false) end })
  dialog.none = UI.Button:Create(dialog, { variant = "ghost", textKey = "PRESET_NONE", onClick = function() start(true) end })
  dialog.back = UI.Button:Create(dialog, { variant = "ghost", textKey = "PRESET_BACK", onClick = function() showStep(2) end })
  dialog.step3 = { dialog.presetTitle, dialog.presetSubtitle, dialog.note, dialog.start, dialog.none, dialog.back }
  for _, option in ipairs(dialog.options) do dialog.step3[#dialog.step3 + 1] = option end
  for _, region in ipairs(dialog.step3) do region:Hide() end
end

-- The third step's texts and layout, in the chosen language.
local function layoutPresets()
  local pad = Theme.space[6]
  local width = Theme.size.welcomePresets
  dialog:SetWidth(width)
  local inner = width - 2 * pad
  local y = layoutSteps(3, "PRESET_STEP")
  ns.UI.Text.Set(dialog.presetTitle, "PRESET_TITLE")
  ns.UI.Text.Set(dialog.presetSubtitle, "PRESET_SUBTITLE")
  dialog.presetTitle:ClearAllPoints()
  dialog.presetTitle:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  y = y + Widgets.TextHeight(dialog.presetTitle) + Theme.space[1]
  dialog.presetSubtitle:SetWidth(inner)
  dialog.presetSubtitle:ClearAllPoints()
  dialog.presetSubtitle:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  y = y + Widgets.TextHeight(dialog.presetSubtitle) + Theme.space[4]
  for _, option in ipairs(dialog.options) do
    ns.UI.Text.Set(option.title, option.preset.titleKey)
    ns.UI.Text.Set(option.desc, option.preset.descKey)
    option:SetWidth(inner)
    option:ClearAllPoints()
    option:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
    local h = OPTION_PAD + Widgets.TextHeight(option.title) + 2 + Widgets.TextHeight(option.desc) + OPTION_PAD
    option:SetHeight(math_max(h, 2 * OPTION_PAD + Theme.icon.card - 4))
    y = y + option:GetHeight() + Theme.space[2]
  end
  ns.UI.Text.Set(dialog.note, "PRESET_NOTE")
  dialog.note:SetWidth(inner)
  dialog.note:ClearAllPoints()
  dialog.note:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  y = y + Widgets.TextHeight(dialog.note) + Theme.space[4]
  dialog.start:ClearAllPoints()
  dialog.start:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", -pad, -y)
  dialog.back:ClearAllPoints()
  dialog.back:SetPoint("RIGHT", dialog.start, "LEFT", -Theme.space[2], 0)
  dialog.none:ClearAllPoints()
  dialog.none:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad - Theme.space[3], -y)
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
  dialog.logo:SetTexture(Theme.texture("app-icon")) -- full colour, never tinted
  dialog.logo:SetSize(Theme.icon.card, Theme.icon.card)
  dialog.logo:SetPoint("TOP", dialog, "TOP", 0, -pad)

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
  buildSteps()
  buildThemes()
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

-- Which step the window shows: 1 the language, 2 the look, 3 how to use CraftBuddy.
showStep = function(step)
  dialog.step = step
  ns.Bus:UnlistenAll(OWNER)
  for _, region in ipairs(dialog.step1) do region:SetShown(step == 1) end
  for _, region in ipairs(dialog.step2) do region:SetShown(step == 2) end
  for _, region in ipairs(dialog.step3) do region:SetShown(step == 3) end
  for _, region in ipairs(dialog.bars) do region:SetShown(step > 1) end
  dialog.stepText:SetShown(step > 1)
  if step == 3 then
    layoutPresets()
  elseif step == 2 then
    layoutThemes()
    -- a theme chosen here (or elsewhere) changes the fonts: the step is measured again in them
    ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", function()
      if dialog:IsShown() and dialog.step == 2 then layoutThemes() end
    end, OWNER)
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
