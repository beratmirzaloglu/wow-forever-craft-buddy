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
--   ▬ ▬ Step 2 of 2                                       ✕
--   Choose a look
--   It changes at once, so try both. You can switch anytime in Settings.
--   ┌──────────────────┐ ┌──────────────────┐
--   │ [dark, gold pill]│ │ [rock, red button]│   the chosen card has the accent rim and a tick
--   │ Modern        [✓]│ │ Classic        [ ]│
--   │ CraftBuddy's own │ │ The game's own    │
--   └──────────────────┘ └──────────────────┘
--                                                  [Back] [Start]
--
-- Next goes to the third step (4.0, ADR-095; a friend found CraftBuddy "too confusing": things happened and nobody
-- said why): what CraftBuddy will do, the features that are on now, each with its switch. It asks nothing (ADR-092: ready
-- on the first install); it shows. Start closes the window and the hint on how to open CraftBuddy follows in the
-- chosen language.
--
--   ▬ ▬ ▬ Step 3 of 3
--   CraftBuddy will do this for you
--   It is all on already. Turn off what you do not want; Settings → Features brings it back.
--   [●] Auto-repair             Repairs your gear when you open a vendor.
--   [●] Skinnable corpses       …                              (the list scrolls)
--                                                  [Back] [Start]
-- ESC and clicks outside do not close it; its ✕ does: on the first step English stays in use, nothing
-- is saved, and the window comes back once more on the next login (hints.languagePrompt counts the
-- showings, at most 2); on the later ones the language and the theme stay. A language set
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
-- The look a first install starts on, ticked on the look step (ADR-092, user decision 2026-11-20): the game's own.
WelcomeDialog.FIRST_THEME = "classic"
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

-- Start on the second step: the window goes and the hint follows.
local function start()
  if dialog:IsShown() then fadeOut() end
  finish() -- the hint comes in the chosen language
end

-- ✕: no choice (the first step: English stays in use, the window may come back next login; the
-- second: the language stays).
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

-- The step bars and "Step n of 2" over the second step: done and current steps in the accent.
WelcomeDialog.STEPS = 3
local OPTION_PAD = Theme.space[3] -- inside a theme card
local CHECK = 18 -- a theme card's tick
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
  dialog.next = UI.Button:Create(dialog, { variant = "primary", textKey = "PRESET_NEXT", onClick = function() showStep(3) end })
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
-- The third step: what is on (4.0, ADR-095)
---------------------------------------------------------------------------

WelcomeDialog.LIST_HEIGHT = 260 -- the list's most height; it scrolls past it
local FEATURE_ROW = 44

local function buildFeatures()
  dialog.featTitle = fontString(dialog, "title", "text.primary")
  dialog.featTitle:SetJustifyH("LEFT")
  dialog.featSubtitle = fontString(dialog, "body", "text.secondary")
  dialog.featSubtitle:SetJustifyH("LEFT")
  dialog.featSubtitle:SetWordWrap(true)
  dialog.featList = UI.ScrollArea:Create(dialog)
  dialog.featRows = {}
  dialog.start = UI.Button:Create(dialog, { variant = "primary", textKey = "PRESET_START", onClick = function() start() end })
  dialog.featBack = UI.Button:Create(dialog, { variant = "ghost", textKey = "PRESET_BACK", onClick = function() showStep(2) end })
  dialog.step3 = { dialog.featTitle, dialog.featSubtitle, dialog.featList, dialog.start, dialog.featBack }
  for _, region in ipairs(dialog.step3) do region:Hide() end
end

local function featureRow(i)
  local row = dialog.featRows[i]
  if row then return row end
  row = CreateFrame("Frame", nil, dialog.featList.child)
  row:SetHeight(FEATURE_ROW)
  row.toggle = UI.Toggle:Create(row, {
    get = function() return row.id ~= nil and ns.Services.Features:IsOn(row.id) end,
    set = function(on) if row.id then ns.Services.Features:Set(row.id, on) end end })
  row.toggle:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -Theme.space[1])
  row.name = fontString(row, "body", "text.primary")
  row.name:SetJustifyH("LEFT")
  row.name:SetPoint("TOPLEFT", row, "TOPLEFT", Theme.space[6] + Theme.space[2], -Theme.space[1])
  row.desc = fontString(row, "caption", "text.secondary")
  row.desc:SetJustifyH("LEFT")
  row.desc:SetWordWrap(true)
  dialog.featList:Wheel(row)
  dialog.featRows[i] = row
  return row
end

-- The features on when the step first shows stay listed (turning one off keeps its row, off).
local function layoutFeatures()
  local pad = Theme.space[6]
  local width = Theme.size.welcomePresets
  dialog:SetWidth(width)
  local inner = width - 2 * pad
  local y = layoutSteps(3, "FEATURES_STEP")
  ns.UI.Text.Set(dialog.featTitle, "FEATURES_STEP_TITLE")
  if not dialog.featIds then
    dialog.featIds = {}
    for _, def in ipairs(ns.Services.Features:List()) do
      if def.listed ~= false and ns.Services.Features:IsOn(def.id) then dialog.featIds[#dialog.featIds + 1] = def end
    end
  end
  ns.UI.Text.Set(dialog.featSubtitle, #dialog.featIds > 0 and "FEATURES_STEP_SUBTITLE" or "FEATURES_STEP_EMPTY")
  dialog.featTitle:ClearAllPoints()
  dialog.featTitle:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  y = y + Widgets.TextHeight(dialog.featTitle) + Theme.space[1]
  dialog.featSubtitle:SetWidth(inner)
  dialog.featSubtitle:ClearAllPoints()
  dialog.featSubtitle:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  y = y + Widgets.TextHeight(dialog.featSubtitle) + Theme.space[4]
  local child = dialog.featList.child
  child:SetWidth(inner)
  local h = 0
  for i, def in ipairs(dialog.featIds) do
    local row = featureRow(i)
    row.id = def.id
    ns.UI.Text.Set(row.name, def.labelKey)
    row.toggle:Refresh()
    if def.descKey then ns.UI.Text.Set(row.desc, def.descKey) else ns.UI.Text.Clear(row.desc) end
    row.desc:SetWidth(inner - Theme.space[6])
    row.desc:ClearAllPoints()
    row.desc:SetPoint("TOPLEFT", row, "TOPLEFT", Theme.space[6] + Theme.space[2], -(Theme.space[1] + 20))
    local rh = math_max(FEATURE_ROW, 20 + Theme.space[1] + Widgets.TextHeight(row.desc) + Theme.space[2])
    row:SetHeight(rh)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -h)
    row:SetPoint("RIGHT", child, "RIGHT", 0, 0)
    row:Show()
    h = h + rh
  end
  for i = #dialog.featIds + 1, #dialog.featRows do dialog.featRows[i]:Hide() end
  dialog.featList:SetContentHeight(h)
  local listHeight = math.min(h, WelcomeDialog.LIST_HEIGHT)
  dialog.featList:ClearAllPoints()
  dialog.featList:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -y)
  dialog.featList:SetSize(inner, math_max(1, listHeight))
  y = y + listHeight + Theme.space[4]
  dialog.start:ClearAllPoints()
  dialog.start:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", -pad, -y)
  dialog.featBack:ClearAllPoints()
  dialog.featBack:SetPoint("RIGHT", dialog.start, "LEFT", -Theme.space[2], 0)
  y = y + Theme.size.control
  dialog:SetHeight(y + pad)
end

function WelcomeDialog:GetFeatureRows()
  local out = {}
  for _, row in ipairs(dialog and dialog.featRows or {}) do if row:IsShown() then out[#out + 1] = row end end
  return out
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
  buildFeatures()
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
  -- The classic theme writes English in the game's font, which cannot draw ğ ş İ (V27): the Turkish lines take a
  -- Turkish-capable copy (1.3.0-alpha.1 report: boxes in "hoş geldin").
  local needsCopy = Theme.IsClassic() and ns.Locale:Get() ~= "trTR"
  for _, pair in ipairs({ { dialog.subtitle, "body" }, { dialog.footers[2], "caption" } }) do
    local fs, token = pair[1], pair[2]
    fs:SetFontObject(Theme.font(token))
    if needsCopy then fs:SetFontObject(Theme.turkishFontFor(fs)) end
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

-- Which step the window shows: 1 the language, 2 the look, 3 what is on.
showStep = function(step)
  dialog.step = step
  ns.Bus:UnlistenAll(OWNER)
  for _, region in ipairs(dialog.step1) do region:SetShown(step == 1) end
  for _, region in ipairs(dialog.step2) do region:SetShown(step == 2) end
  for _, region in ipairs(dialog.step3) do region:SetShown(step == 3) end
  for _, region in ipairs(dialog.bars) do region:SetShown(step > 1) end
  dialog.stepText:SetShown(step > 1)
  if step == 3 then
    layoutFeatures()
    ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", function()
      if dialog:IsShown() and dialog.step == 3 then layoutFeatures() end
    end, OWNER)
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
    local shown = tonumber(ns.DB:Get("hints.languagePrompt")) or 0
    -- a first install (never asked, no language yet) starts on the first-install look
    local first = WelcomeDialog.FIRST_THEME
    if first and shown == 0 and ns.DB:Get("settings.language") == nil and Theme.Current() ~= first then
      Theme.Set(first)
    end
    ns.DB:Set("hints.languagePrompt", shown + 1)
  end
  dialog.featIds = nil -- the third step lists what is on when it is reached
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
