-- Design tokens (docs/04-UI-UX.md §2): colors, fonts, spacing, sizes, radii, motion, textures.
-- No color, font or spacing is hard-coded anywhere else; a missing token is added here and to 04.
--
--   Theme.color("text.secondary")   -> r, g, b, a        Theme.colorHex("accent") -> "e8a84a"
--   Theme.classColor("WARRIOR")     -> r, g, b
--   Theme.font("heading")           -> font object (CraftBuddyFontHeading: Inter, ARIALN if it fails)
--   Theme.space[3] -> 12   Theme.radius.card -> 8   Theme.size.rowHeight -> 44   Theme.icon.row -> 28
--   Theme.motion.enabled            -> false while settings.reduceMotion is on
--   Theme.texture("pin")            -> addon texture path
local ADDON_NAME, ns = ...

local type, pairs, string_format, math_floor = type, pairs, string.format, math.floor

local Theme = {}
ns.UI.Theme = Theme

---------------------------------------------------------------------------
-- Colors (04 §2.1). { r, g, b, a } in 0–1.
---------------------------------------------------------------------------

Theme.colors = {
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
  arrowHud = 24, navPillWidth = 260, navPillHeight = 36, -- Nav Pill (04 §4.6b, 14)
  routeGlyph = 18, routeCard = 300, routeStep = 30, routeMark = 17, -- route steps (22 §Nav Pill, mockup 3k)
  infoBarHeight = 24, infoBarIcon = 14, -- Info Bar (16)
  labWidth = 340, labHeight = 328, labSection = 92, labButton = 150, -- the experimental test window (UI/Dev/Lab.lua)
  gearArrow = 14, -- the upgrade arrow on an item button (P15)
  sessionWidth = 248, sessionHeader = 24, sessionItem = 22, -- the gathering session window (24)
  guideWidth = 280, guideArrow = 10, -- the skill-up guide next to the profession window (24); an upgrade's arrow (P35)
  flightWidth = 260, flightRows = 15, -- the flight times window beside the flight map (22): width, rows at most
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
  "search", "back", "map", "walk", "flight", "boat", "zeppelin",
  "heart", "burst", "fish", "play", "pause", "stop",
  "bell", "monitor", "hammer", "food", "chat", "sound", "move", "alert", "next", "pelt", "glow",
}

local TEXTURE_DIR = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Textures\\"

-- Texture path for SetTexture: Theme.texture("pin").
function Theme.texture(name)
  return TEXTURE_DIR .. name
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

local fonts = {}
local fallback = {} -- weight -> true when Inter failed to load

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

-- The font object for a token ("heading" or "font.heading"), made once: CraftBuddyFontHeading, ...
function Theme.font(token)
  token = type(token) == "string" and token:gsub("^font%.", "") or token
  local font = fonts[token]
  if font then return font end
  local spec = Theme.FONTS[token] or Theme.FONTS.body
  font = CreateFont("CraftBuddyFont" .. token:sub(1, 1):upper() .. token:sub(2))
  if not setFile(font, Theme.FONT_FILES[spec.weight], spec.size, "") then
    fallback[spec.weight] = true
    font:SetFont(Theme.FONT_FILE, spec.size + FALLBACK_SIZE_BONUS, "")
  end
  font:SetShadowOffset(SHADOW_X, SHADOW_Y)
  font:SetShadowColor(0, 0, 0, SHADOW_ALPHA)
  font:SetTextColor(Theme.color("text.primary"))
  fonts[token] = font
  return font
end

-- The same font with a black outline (CraftBuddyFont<Token>Outline), made once: text over the game world with no
-- panel behind it (the Info Bar at a clear background) stays readable on a light ground.
local outlined = {}
function Theme.outlinedFont(token)
  token = type(token) == "string" and token:gsub("^font%.", "") or token
  local font = outlined[token]
  if font then return font end
  local base = Theme.font(token)
  font = CreateFont("CraftBuddyFont" .. token:sub(1, 1):upper() .. token:sub(2) .. "Outline")
  local file, size = base:GetFont()
  local spec = Theme.FONTS[token] or Theme.FONTS.body
  font:SetFont(file or Theme.FONT_FILE, size or spec.size, "OUTLINE")
  font:SetShadowOffset(1, -1)
  font:SetShadowColor(0, 0, 0, 1)
  font:SetTextColor(Theme.color("text.primary"))
  outlined[token] = font
  return font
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
