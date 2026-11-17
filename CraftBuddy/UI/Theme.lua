-- Design tokens (docs/04-UI-UX.md §2): colors, fonts, spacing, sizes, radii, motion, textures.
-- No color, font or spacing is hard-coded anywhere else; a missing token is added here and to 04.
--
--   Theme.color("text.secondary")   -> r, g, b, a        Theme.colorHex("accent") -> "e8a84a"
--   Theme.classColor("WARRIOR")     -> r, g, b
--   Theme.font("heading")           -> font object (CraftBuddyFontHeading: Inter, ARIALN if it fails)
--   Theme.space[3] -> 12   Theme.radius.card -> 8   Theme.size.rowHeight -> 44   Theme.icon.row -> 28
--   Theme.motion.enabled            -> false while settings.reduceMotion is on
--   Theme.texture("pin")            -> addon texture path
--
-- Two themes (ADR-081, 04 §2.0): "modern" (CraftBuddy's own dark look) and "classic" (the game's own look: its
-- metal frames, red buttons and gold text, UI/Widgets/Skin.lua). Theme.Use(name) swaps the palette and the fonts;
-- Theme.Set(name) is the player's choice: it is saved (settings.theme) and every frame follows at once, no /reload.
--   Theme.IsClassic()   Theme.Current() -> "modern" | "classic"
local ADDON_NAME, ns = ...

local type, pairs, ipairs, next, string_format, math_floor = type, pairs, ipairs, next, string.format, math.floor

local Theme = {}
ns.UI.Theme = Theme

---------------------------------------------------------------------------
-- Colors (04 §2.1). { r, g, b, a } in 0–1.
---------------------------------------------------------------------------

local MODERN = {
  -- The 4.0 palette (docs/26 §4.4, ui-mockup-v4.html): a calm dark window, a darker sidebar, warm white text and
  -- one gold accent for the main action.
  ["bg.window"] = { 0.063, 0.067, 0.082, 0.97 }, -- #101115
  ["bg.sidebar"] = { 0.047, 0.051, 0.063, 1 }, -- #0C0D10
  ["bg.raised"] = { 0.086, 0.094, 0.114, 1 }, -- #16181D: cards
  ["bg.hover"] = { 0.114, 0.125, 0.149, 1 }, -- #1D2026
  ["bg.selected"] = { 0.149, 0.165, 0.196, 1 }, -- #262A32
  ["border.subtle"] = { 1, 1, 1, 0.07 },
  ["border.strong"] = { 1, 1, 1, 0.12 },
  ["text.primary"] = { 0.957, 0.949, 0.933, 1 }, -- #F4F2EE
  ["text.secondary"] = { 0.663, 0.671, 0.698, 1 }, -- #A9ABB2
  ["text.muted"] = { 0.435, 0.447, 0.482, 1 }, -- #6F727B
  ["text.heading"] = { 0.957, 0.949, 0.933, 1 }, -- classic: the game's gold (Theme.textToken)
  ["accent"] = { 0.949, 0.706, 0.361, 1 }, -- #F2B45C
  ["accent.soft"] = { 0.949, 0.706, 0.361, 0.12 },
  ["accent.rim"] = { 0.949, 0.706, 0.361, 0.32 }, -- highlight card border
  ["success"] = { 0.435, 0.827, 0.604, 1 }, -- #6FD39A
  ["warning"] = { 0.949, 0.765, 0.361, 1 }, -- #F2C35C
  ["danger"] = { 0.933, 0.478, 0.408, 1 }, -- #EE7A68
  ["success.soft"] = { 0.435, 0.827, 0.604, 0.12 }, -- badge fills
  ["success.rim"] = { 0.435, 0.827, 0.604, 0.28 }, -- the "nothing is on" band (Settings → Features)
  ["warning.soft"] = { 0.949, 0.765, 0.361, 0.12 },
  ["warning.rim"] = { 0.949, 0.765, 0.361, 0.3 }, -- the notice band's border (P23-5)
  ["danger.soft"] = { 0.933, 0.478, 0.408, 0.12 },
  ["text.onAccent"] = { 0.106, 0.071, 0.024, 1 }, -- text on accent / danger fills (#1B1206)
  -- One hue per profession (docs/26 §4.4): its icon tile, skill bar and chart
  -- the game's own item qualities and recipe colours (shown as the game shows them, 26 §4.1 #5)
  ["quality.0"] = { 0.616, 0.616, 0.616, 1 }, ["quality.1"] = { 1, 1, 1, 1 }, ["quality.2"] = { 0.118, 1, 0, 1 },
  ["quality.3"] = { 0, 0.439, 0.867, 1 }, ["quality.4"] = { 0.639, 0.208, 0.933, 1 }, ["quality.5"] = { 1, 0.502, 0, 1 },
  ["recipe.optimal"] = { 1, 0.502, 0.251, 1 }, ["recipe.medium"] = { 1, 1, 0, 1 }, ["recipe.easy"] = { 0.251, 0.749, 0.251, 1 },
  ["recipe.trivial"] = { 0.502, 0.502, 0.502, 1 },
  ["prof.ALCHEMY"] = { 0.373, 0.839, 0.769, 1 },
  ["prof.BLACKSMITHING"] = { 0.725, 0.761, 0.812, 1 },
  ["prof.ENCHANTING"] = { 0.780, 0.545, 0.941, 1 },
  ["prof.ENGINEERING"] = { 0.400, 0.639, 0.949, 1 },
  ["prof.HERBALISM"] = { 0.455, 0.812, 0.529, 1 },
  ["prof.LEATHERWORKING"] = { 0.769, 0.478, 0.322, 1 },
  ["prof.MINING"] = { 0.878, 0.584, 0.369, 1 },
  ["prof.SKINNING"] = { 0.812, 0.655, 0.486, 1 },
  ["prof.TAILORING"] = { 0.659, 0.545, 0.961, 1 },
  ["prof.COOKING"] = { 0.941, 0.498, 0.369, 1 },
  ["prof.FIRST_AID"] = { 0.910, 0.420, 0.478, 1 },
  ["prof.FISHING"] = { 0.322, 0.737, 0.824, 1 },
  ["prof.LOCKPICKING"] = { 0.659, 0.682, 0.722, 1 },
  ["state.hover"] = { 1, 1, 1, 0.08 }, -- overlay on filled controls
  ["state.pressed"] = { 0, 0, 0, 0.16 },
  ["icon.rim"] = { 0, 0, 0, 0.6 }, -- 1 px frame around game icons
  ["icon.scrim"] = { 0, 0, 0, 0.5 }, -- darkens a locked row's icon under the lock
  ["icon.unusable"] = { 1, 0.1, 0.1, 1 }, -- an item the character cannot use yet: the game's red bag icon
  ["shadow"] = { 0, 0, 0, 0.4 }, -- under flyouts
  ["faction.alliance"] = { 0.290, 0.498, 0.839, 1 },
  ["faction.horde"] = { 0.784, 0.263, 0.227, 1 },
  -- Skinnable corpse mark (docs/24 §Deri yüzülebilir ceset, P31): a warm glow with a pale gold hide when the
  -- player can skin it, a grey one when the skill is too low; a shadow under the hide keeps it legible
  ["glow.ore"] = { 0.878, 0.584, 0.369, 1 }, ["glow.herb"] = { 0.455, 0.812, 0.529, 1 }, -- Glows (C4-3): the hues
  ["glow.quest"] = { 0.949, 0.765, 0.361, 1 }, ["glow.chest"] = { 0.400, 0.639, 0.949, 1 }, -- of their professions
  ["skin.ready"] = { 1, 0.808, 0.471, 1 },
  ["skin.glow"] = { 1, 0.690, 0.302, 1 },
  ["skin.low"] = { 0.620, 0.639, 0.678, 1 },
  ["beacon.shadow"] = { 0, 0, 0, 0.7 }, -- under a nameplate beacon's glyph
  -- Recipe colours the game uses in its profession window (the skill-up guide, docs/24 §Beceri rehberi)
  ["skill.optimal"] = { 1, 0.502, 0.251, 1 },
  ["skill.medium"] = { 1, 1, 0, 1 },
  ["skill.easy"] = { 0.251, 0.753, 0.251, 1 },
  ["skill.trivial"] = { 0.502, 0.502, 0.502, 1 },
  -- An upgrade (the skill-up guide's arrow, docs/24 §Sekmeler ve yükseltmeler)
  ["gear.up"] = { 0.373, 0.851, 0.373, 1 },
  -- The route's dots (UI/Pins/RouteTrail, 22 §Noktalı yol): one hue per kind of leg
  ["route.walk"] = { 0.949, 0.706, 0.361, 1 }, -- the accent
  ["route.fly"] = { 0.400, 0.639, 0.949, 1 },
  ["route.boat"] = { 0.322, 0.737, 0.824, 1 },
  ["route.zeppelin"] = { 0.933, 0.478, 0.408, 1 }, -- zeppelins and airships
}

-- The classic theme (ADR-081): the game's own colours, from the Forever client's GlobalColor table (wowf 1.60.1):
-- NORMAL_FONT_COLOR #FFD200 (gold), HIGHLIGHT_FONT_COLOR white, VERY_LIGHT_GRAY_COLOR #E5E5E5, LIGHTGRAY_FONT_COLOR
-- #999999, GREEN_FONT_COLOR #19FF19, ORANGE_FONT_COLOR #FF8040, RED_FONT_COLOR #FF2020. Surfaces are mostly the game's
-- own art (UI/Widgets/Skin.lua); these fills are what is still painted: dark wells on the rock, brown tiles, gold
-- hairlines. Every other token (item qualities, professions, routes …) is the modern one.
local CLASSIC_OVERRIDES = {
  ["bg.window"] = { 0.118, 0.098, 0.078, 0.96 }, -- #1E1914, only where the game's art is missing
  ["bg.sidebar"] = { 0.075, 0.063, 0.051, 0.9 },
  ["bg.raised"] = { 0, 0, 0, 0.4 }, -- a dark well on the rock
  ["bg.hover"] = { 1, 0.824, 0, 0.1 },
  ["bg.selected"] = { 0.2, 0.157, 0.094, 1 }, -- #33281A
  ["border.subtle"] = { 0.749, 0.62, 0.376, 0.3 },
  ["border.strong"] = { 0.749, 0.62, 0.376, 0.55 },
  ["text.primary"] = { 1, 1, 1, 1 }, -- HIGHLIGHT_FONT_COLOR
  ["text.secondary"] = { 0.898, 0.898, 0.898, 1 }, -- VERY_LIGHT_GRAY_COLOR
  ["text.muted"] = { 0.6, 0.6, 0.6, 1 }, -- LIGHTGRAY_FONT_COLOR
  ["text.heading"] = { 1, 0.824, 0, 1 }, -- NORMAL_FONT_COLOR
  ["accent"] = { 1, 0.824, 0, 1 },
  ["accent.soft"] = { 1, 0.824, 0, 0.12 },
  ["accent.rim"] = { 1, 0.824, 0, 0.45 },
  ["success"] = { 0.098, 1, 0.098, 1 }, -- GREEN_FONT_COLOR
  ["warning"] = { 1, 0.502, 0.251, 1 }, -- ORANGE_FONT_COLOR
  ["danger"] = { 1, 0.125, 0.125, 1 }, -- RED_FONT_COLOR
  ["success.soft"] = { 0.098, 1, 0.098, 0.12 },
  ["success.rim"] = { 0.098, 1, 0.098, 0.3 },
  ["warning.soft"] = { 1, 0.502, 0.251, 0.12 },
  ["warning.rim"] = { 1, 0.502, 0.251, 0.32 },
  ["danger.soft"] = { 1, 0.125, 0.125, 0.14 },
  ["text.onAccent"] = { 0.1, 0.06, 0, 1 },
  ["icon.rim"] = { 0, 0, 0, 0.8 },
  ["shadow"] = { 0, 0, 0, 0.6 },
  ["route.walk"] = { 1, 0.824, 0, 1 }, -- the accent
}

local CLASSIC = {}
for token, c in pairs(MODERN) do CLASSIC[token] = CLASSIC_OVERRIDES[token] or c end

Theme.THEMES = { "modern", "classic" }
Theme.DEFAULT = "modern"
Theme.palettes = { modern = MODERN, classic = CLASSIC }
Theme.colors = MODERN -- the palette in use (Theme.Use swaps it)
local current = Theme.DEFAULT

local MISSING = { 1, 0, 1, 1 } -- loud magenta: a token that does not exist

-- r, g, b, a of a token.
function Theme.color(token)
  local c = Theme.colors[token] or MISSING
  return c[1], c[2], c[3], c[4]
end

-- "6b7280": the token as hex for |cff…|r text markup (alpha left out).
function Theme.colorHex(token)
  local c = Theme.colors[token] or MISSING
  local function byte(v) return math_floor(v * 255 + 0.5) end
  return string_format("%02x%02x%02x", byte(c[1]), byte(c[2]), byte(c[3]))
end

-- r, g, b of a class ("WARRIOR"), from the client's class colors; accent when unknown.
function Theme.classColor(classFile)
  local color = classFile and C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(classFile)
  color = color or (classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile])
  if type(color) == "table" and color.r then return color.r, color.g, color.b end
  local r, g, b = Theme.color("accent")
  return r, g, b
end

-- r, g, b of an item quality (0 Poor … 5 Legendary) as the game draws item names; text.primary
-- when the quality or the client's color is unknown.
function Theme.qualityColor(quality)
  local r, g, b = ns.Compat.GetQualityColor(quality)
  if r then return r, g, b end
  r, g, b = Theme.color("text.primary")
  return r, g, b
end

-- text wrapped in a token's color markup.
function Theme.wrap(token, text)
  if type(text) ~= "string" then return text end
  return "|cff" .. Theme.colorHex(token) .. text .. "|r"
end

---------------------------------------------------------------------------
-- Spacing, radii, icon sizes, layout sizes (04 §2.3)
---------------------------------------------------------------------------

Theme.space = { [1] = 4, [2] = 8, [3] = 12, [4] = 16, [6] = 24 } -- 4 px grid
Theme.radius = { window = 14, card = 12, control = 8, badge = 6 } -- 9-slice: Media/Textures/rounded-<r>
Theme.icon = { inline = 16, category = 20, row = 28, card = 36 }
Theme.size = {
  windowWidth = 840, windowHeight = 580,
  windowMinWidth = 640, windowMinHeight = 420, windowMaxWidth = 1120, windowMaxHeight = 820,
  header = 52, footer = 24, sidebar = 214, sidebarItem = 34,
  profIcon = 22, profBar = 2, -- a profession in the sidebar: its tinted icon tile and the skill line under it
  pageIcon = 52, skillBar = 8, -- a profession page's header: the icon tile and the skill bar
  rowHeight = 44, rowCompact = 32, contentPadding = 16,
  control = 28, iconButton = 24, toggleWidth = 28, toggleHeight = 16, toggleThumb = 10, badge = 16,
  listHeader = 24, arrow = 12, arrowLarge = 16, emptyWidth = 300,
  flyoutWidth = 240, flyoutPadding = 6, flyoutItem = 28, flyoutHeader = 24, flyoutSeparator = 9,
  segment = 24, segmentPadding = 10, dropdownWidth = 160, chevron = 10,
  segmentDot = 8, segmentGlyph = 12, -- a Segmented choice's mark: a colour dot, a glyph (the guide's filters, P35)
  sliderWidth = 160, sliderTrack = 4, sliderThumb = 12,
  settingRow = 40, -- a settings row without a description (with one: rowHeight)
  buttonLarge = 40, welcomeWidth = 360, welcomePresets = 420, -- WelcomeDialog (04 §4.8, 25 §7)
  exportWidth = 560, exportHeight = 400, copyHeight = 184, -- ExportDialog (04 §4.9); compact: one line to copy
  arrowHud = 24, navPillWidth = 260, navPillMaxWidth = 400, navPillHeight = 36, -- Nav Pill (04 §4.6b, 14)
  routeGlyph = 18, routeCard = 300, routeCardMax = 440, routeStep = 30, routeMark = 17, -- route steps (22 §Nav Pill, mockup 3k)
  infoBarHeight = 24, infoBarIcon = 14, -- Info Bar (16)
  labWidth = 340, labHeight = 328, labSection = 92, labButton = 150, -- the experimental test window (UI/Dev/Lab.lua)
  gearArrow = 14, -- the upgrade arrow on an item button (P15)
  sessionWidth = 248, sessionHeader = 24, sessionItem = 22, -- the gathering session window (24)
  guideWidth = 280, guideArrow = 10, -- the skill-up guide next to the profession window (24); an upgrade's arrow (P35)
  -- the glowing mark under a nameplate (UI.NameplateBeacons, 24 §Deri yüzülebilir ceset): the glow, the glyph,
  -- a spark, how far the sparks sit from the middle and how far below the nameplate the mark hangs
  beaconGlow = 64, beaconGlyph = 20, beaconSpark = 8, beaconSparkReach = 18, beaconDrop = 34,
  tabs = 36, search = 220, searchMin = 140, -- tab rows (Tabs, hubs, Settings); the header's search box (P23-17)
  -- Combat Text preview (23): the stage, a number and a critical hit
  sctStage = 112, sctNumber = 24, sctCrit = 34,
}
Theme.alpha = { disabled = 0.4, locked = 0.55, dim = 0.5 }

---------------------------------------------------------------------------
-- Motion (04 §2.4). Durations in seconds; Theme.motion.enabled is false while the player asked
-- for reduced motion (settings.reduceMotion), and every animation becomes an instant change.
---------------------------------------------------------------------------

Theme.motion = setmetatable({
  windowOpen = 0.12, windowScaleFrom = 0.98,
  page = 0.10,
  flyout = 0.12, flyoutOffset = 6,
  navPill = 0.2, -- the Nav Pill fades in, and out after "You've arrived"
  beaconPulse = 1.4, -- a nameplate beacon's glow breathes in and out over this, each way
  beaconTwinkle = 0.9, -- one spark of the beacon shines and fades over this
}, {
  __index = function(_, key)
    if key == "enabled" then
      return not (ns.DB:IsReady() and ns.DB:Get("settings.reduceMotion") == true)
    end
  end,
})

---------------------------------------------------------------------------
-- Textures (Media/Textures/*.tga, written by tools/textures/gen.lua). White shapes in the alpha
-- channel, tinted with SetVertexColor.
---------------------------------------------------------------------------

Theme.TEXTURES = {
  "app-icon", "pin", "pin-ring", "edge-arrow", "rounded-4", "rounded-6", "rounded-8", "rounded-10", "rounded-12", "rounded-14",
  "logo", "gear", "close", "check", "lock", "arrow", "waypoint", "compass", "icon-mask", "grip", "sword", "bolt",
  "quest", "coin", "armor", "bag", "signal", "gauge", "clock", "bars", "spark", "layout", "target", "star", "flask", "home", "upgrade",
  "search", "back", "map", "walk", "flight", "boat", "zeppelin", "tram", "portal",
  "heart", "burst", "fish", "play", "pause", "stop",
  "bell", "monitor", "hammer", "food", "chat", "sound", "move", "alert", "next", "pelt", "glow", "cursor-ring", "layers",
}

local TEXTURE_DIR = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Textures\\"

-- Texture path for SetTexture: Theme.texture("pin").
function Theme.texture(name)
  return TEXTURE_DIR .. name
end

-- A CraftBuddy texture inline in text (|T...|t), tinted with a token: Theme.iconMarkup("check", "success").
-- Glyphs such as ✓ and ● are not in the game's fonts (Classic theme, chat) and draw as an empty box.
local MARKUP_SOURCE = 64 -- Media/Textures/*.tga are 64 x 64
function Theme.iconMarkup(name, token, size)
  local r, g, b = Theme.color(token or "text.primary")
  local function byte(v) return math.floor(v * 255 + 0.5) end
  size = size or 0 -- 0 = the line's height
  return string.format("|T%s:%d:%d:0:0:%d:%d:0:%d:0:%d:%d:%d:%d|t", Theme.texture(name), size, size,
    MARKUP_SOURCE, MARKUP_SOURCE, MARKUP_SOURCE, MARKUP_SOURCE, byte(r), byte(g), byte(b))
end

---------------------------------------------------------------------------
-- Fonts (04 §2.2, ADR-007, ADR-014). CraftBuddy text is only ever drawn with CraftBuddy font objects:
-- Inter, and Fonts\ARIALN.TTF when Inter cannot be loaded (V28). Never FRIZQT / GameFont*.
---------------------------------------------------------------------------

Theme.FONT_FILE = "Fonts\\ARIALN.TTF" -- the fallback: draws every Turkish letter (V27)
local FALLBACK_SIZE_BONUS = 1 -- ARIALN looks smaller than Inter and Blizzard's fonts at a size

local FONT_DIR = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Fonts\\"
Theme.FONT_DIR = FONT_DIR -- also the Combat Text module's damage number fonts (23)
Theme.FONT_FILES = {
  regular = FONT_DIR .. "Inter-Regular.ttf",
  medium = FONT_DIR .. "Inter-Medium.ttf",
  semibold = FONT_DIR .. "Inter-SemiBold.ttf",
}

-- token -> weight, size (04 §2.2)
Theme.FONTS = {
  display = { weight = "semibold", size = 26 }, -- big numbers: the session timer, a skill on its page
  title = { weight = "semibold", size = 19 },
  heading = { weight = "semibold", size = 14 },
  body = { weight = "regular", size = 12 },
  caption = { weight = "regular", size = 11 },
  overline = { weight = "semibold", size = 10 },
  numeric = { weight = "medium", size = 12 },
  wordmark = { weight = "semibold", size = 14 },
  button = { weight = "semibold", size = 12 },
  label = { weight = "medium", size = 12 }, -- segmented choices
  strong = { weight = "semibold", size = 12 }, -- settings row titles
}
local SHADOW_X, SHADOW_Y, SHADOW_ALPHA = 0, -1, 0.5

-- The classic theme draws with the game's own fonts at the sizes of its font objects (GameFontNormal 12,
-- GameFontNormalLarge 16, GameFontNormalSmall 10, GameFontHighlightSmall 10, NumberFontNormal: ARIALN), with the
-- game's 1 px black shadow. FRIZQT__ cannot draw ğ Ğ ş Ş İ (V27, ADR-014), so in Turkish the classic theme uses
-- ARIALN, the game's other interface font, one size up (like the Inter fallback).
Theme.FRIZ_FILE = "Fonts\\FRIZQT__.TTF"
Theme.CLASSIC_FONTS = {
  display = { size = 24 }, title = { size = 16 }, heading = { size = 14 }, body = { size = 12 },
  caption = { size = 10 }, overline = { size = 10 }, numeric = { size = 12, number = true }, wordmark = { size = 14 },
  button = { size = 12 }, label = { size = 12 }, strong = { size = 12 },
}
local CLASSIC_SHADOW_X, CLASSIC_SHADOW_Y, CLASSIC_SHADOW_ALPHA = 1, -1, 1

local fonts = {}
local fallback = {} -- weight -> true when Inter failed to load
local fontToken = {} -- font object -> token (Theme.textToken)

local function samePath(a, b)
  return type(a) == "string" and a:gsub("/", "\\"):lower() == b:gsub("/", "\\"):lower()
end

-- Sets a font file on a font object; true when the client took it. SetFont may return nothing
-- on some clients, so GetFont tells whether the file stuck (a fresh font object that failed to
-- load reports no file).
local function setFile(font, file, size, flags)
  if font:SetFont(file, size, flags) == false then return false end
  if type(font.GetFont) ~= "function" then return true end
  return samePath(font:GetFont(), file)
end

local function turkish()
  return ns.Locale ~= nil and ns.Locale.Get ~= nil and ns.Locale:Get() == "trTR"
end

local function normalizeToken(token)
  return type(token) == "string" and token:gsub("^font%.", "") or token
end

-- Puts the current theme's file, size, shadow and colour on a token's font object.
local function applyFont(font, token)
  local spec = Theme.FONTS[token] or Theme.FONTS.body
  if current == "classic" then
    local c = Theme.CLASSIC_FONTS[token] or Theme.CLASSIC_FONTS.body
    if c.number or turkish() then
      font:SetFont(Theme.FONT_FILE, c.size + FALLBACK_SIZE_BONUS, "")
    else
      font:SetFont(Theme.FRIZ_FILE, c.size, "")
    end
    font:SetShadowOffset(CLASSIC_SHADOW_X, CLASSIC_SHADOW_Y)
    font:SetShadowColor(0, 0, 0, CLASSIC_SHADOW_ALPHA)
  else
    if fallback[spec.weight] or not setFile(font, Theme.FONT_FILES[spec.weight], spec.size, "") then
      fallback[spec.weight] = true
      font:SetFont(Theme.FONT_FILE, spec.size + FALLBACK_SIZE_BONUS, "")
    end
    font:SetShadowOffset(SHADOW_X, SHADOW_Y)
    font:SetShadowColor(0, 0, 0, SHADOW_ALPHA)
  end
  font:SetTextColor(Theme.color("text.primary"))
end

-- The font object for a token ("heading" or "font.heading"), made once: CraftBuddyFontHeading, ...
function Theme.font(token)
  token = normalizeToken(token)
  local font = fonts[token]
  if font then return font end
  font = CreateFont("CraftBuddyFont" .. token:sub(1, 1):upper() .. token:sub(2))
  applyFont(font, token)
  fonts[token] = font
  fontToken[font] = token
  return font
end

-- The same font with a black outline (CraftBuddyFont<Token>Outline), made once: text over the game world with no
-- panel behind it (the Info Bar at a clear background) stays readable on a light ground.
local outlined = {}
local function applyOutline(font, token)
  local file, size = Theme.font(token):GetFont()
  local spec = Theme.FONTS[token] or Theme.FONTS.body
  font:SetFont(file or Theme.FONT_FILE, size or spec.size, "OUTLINE")
  font:SetShadowOffset(1, -1)
  font:SetShadowColor(0, 0, 0, 1)
  font:SetTextColor(Theme.color("text.primary"))
end

function Theme.outlinedFont(token)
  token = normalizeToken(token)
  local font = outlined[token]
  if font then return font end
  font = CreateFont("CraftBuddyFont" .. token:sub(1, 1):upper() .. token:sub(2) .. "Outline")
  applyOutline(font, token)
  outlined[token] = font
  return font
end

-- Puts the theme's look on every font object made so far (a theme or, in the classic theme, a language change).
-- Font strings follow their font object at once; their colours are the widgets' (Widgets.RepaintAll).
function Theme.ApplyFonts()
  for token, font in pairs(fonts) do applyFont(font, token) end
  for token, font in pairs(outlined) do applyOutline(font, token) end
end

-- The colour a font string in this font really takes for a token. In the classic theme the game's gold
-- (NORMAL_FONT_COLOR) marks titles and labels as it does on the game's own panels: headings take it whatever
-- their token, and controls (labels, buttons) take it in their normal state and turn white on hover or when
-- chosen, like GameFontNormal → GameFontHighlight. Elsewhere the token stays as it is.
Theme.CLASSIC_GOLD_FONTS = { title = true, heading = true, strong = true, overline = true, wordmark = true, display = false }
Theme.CLASSIC_CONTROL_FONTS = { label = true, button = true }
local TEXT_TOKENS = { ["text.primary"] = true, ["text.secondary"] = true, ["text.muted"] = true }
function Theme.textToken(token, fontObject)
  if current ~= "classic" or not TEXT_TOKENS[token] then return token end
  local fontTok = fontObject and fontToken[fontObject]
  if fontTok and Theme.CLASSIC_GOLD_FONTS[fontTok] then return "text.heading" end
  if fontTok and Theme.CLASSIC_CONTROL_FONTS[fontTok] and token == "text.secondary" then return "text.heading" end
  return token
end

-- true when an Inter weight could not be loaded and ARIALN stands in (after Theme.font ran).
function Theme.UsesFallbackFont(weight)
  if weight then return fallback[weight] == true end
  return next(fallback) ~= nil
end

---------------------------------------------------------------------------
-- Turkish-capable copies of Blizzard fonts, for CraftBuddy rows on Blizzard-drawn surfaces (the
-- quick menu and the other context menus, CraftBuddyTooltip lines). The copy keeps the source's color and shadow; its file is
-- Inter Regular at the same size, or ARIALN one size up when Inter does not load.
---------------------------------------------------------------------------

local fontCopies, isCopy, copyCount = {}, {}, 0

-- The CraftBuddy copy for a font string's current font object (a copy stays as it is).
function Theme.turkishFontFor(fontString)
  local source = fontString.GetFontObject and fontString:GetFontObject() or nil
  if source and isCopy[source] then return source end
  source = source or GameFontHighlight
  local key = source or false
  local font = fontCopies[key]
  if font then return font end
  copyCount = copyCount + 1
  font = CreateFont("CraftBuddyFontCopy" .. copyCount)
  if source then font:CopyFontObject(source) end
  local _, size, flags = fontString:GetFont()
  size, flags = size or 12, flags or ""
  if fallback.regular or not setFile(font, Theme.FONT_FILES.regular, size, flags) then
    font:SetFont(Theme.FONT_FILE, size + FALLBACK_SIZE_BONUS, flags)
  end
  fontCopies[key], isCopy[font] = font, true
  return font
end

-- Font objects made so far by Theme.font (debug, tests).
function Theme.FontCount()
  local n = 0
  for _ in pairs(fonts) do n = n + 1 end
  return n
end

---------------------------------------------------------------------------
-- The theme in use (ADR-081, 04 §2.0). Font objects, the palette and every painted region follow a change at
-- once: Theme.Set swaps them, sends CRAFTBUDDY_THEME_CHANGED (Widgets repaint, skinned frames change their art) and
-- then CRAFTBUDDY_LANGUAGE_CHANGED with the language unchanged, so every layout that measures its text runs again
-- for the new fonts (the long text test does the same).
---------------------------------------------------------------------------

-- "modern" | "classic" | nil for anything else ("Classic", " classic " are accepted).
function Theme.Normalize(name)
  if type(name) ~= "string" then return nil end
  name = name:lower():gsub("^%s+", ""):gsub("%s+$", "")
  for _, known in ipairs(Theme.THEMES) do
    if known == name then return known end
  end
  return nil
end

function Theme.Current()
  return current
end

function Theme.IsClassic()
  return current == "classic"
end

-- Applies a theme without saving it or telling anyone: the palette and the font objects. Returns the theme used.
function Theme.Use(name)
  current = Theme.Normalize(name) or Theme.DEFAULT
  Theme.colors = Theme.palettes[current]
  Theme.ApplyFonts()
  return current
end

-- ADDON_LOADED, after the language (Bootstrap): the saved theme, before any frame is built.
function Theme.Init()
  Theme.Use(ns.DB:Get("settings.theme"))
end

-- The player's choice: saved, applied, and every CraftBuddy frame follows without a /reload. false for an
-- unknown name; true (and nothing sent) when it is already the theme in use.
function Theme.Set(name)
  local theme = Theme.Normalize(name)
  if not theme then return false end
  if ns.DB:Get("settings.theme") ~= theme then ns.DB:Set("settings.theme", theme) end
  if theme == current then return true end
  Theme.Use(theme)
  ns.Bus:Send("CRAFTBUDDY_THEME_CHANGED", theme)
  if ns.Locale and ns.Locale.Get then
    ns.Bus:Send("CRAFTBUDDY_LANGUAGE_CHANGED", ns.Locale:Get(), ns.Locale:GetGameTerms())
  end
  return true
end

-- In the classic theme the font file follows the language (FRIZQT in English, ARIALN in Turkish). Registered here,
-- first of all listeners, so the fonts are right before the texts are refilled and measured.
ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", function()
  if current == "classic" then Theme.ApplyFonts() end
end, "UI.Theme")
