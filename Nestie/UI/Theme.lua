-- Design tokens (docs/04-UI-UX.md §2): colors, fonts, spacing, sizes, radii, motion, textures.
-- No color, font or spacing is hard-coded anywhere else; a missing token is added here and to 04.
--
--   Theme.color("text.secondary")   -> r, g, b, a        Theme.colorHex("accent") -> "e8a84a"
--   Theme.classColor("WARRIOR")     -> r, g, b
--   Theme.font("heading")           -> font object (NestieFontHeading: Inter, ARIALN if it fails)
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
  ["bg.window"] = { 0.059, 0.067, 0.082, 0.96 },
  ["bg.sidebar"] = { 0.075, 0.086, 0.106, 1 },
  ["bg.raised"] = { 0.094, 0.106, 0.133, 1 },
  ["bg.hover"] = { 0.122, 0.137, 0.173, 1 },
  ["bg.selected"] = { 0.149, 0.169, 0.212, 1 },
  ["border.subtle"] = { 1, 1, 1, 0.06 },
  ["border.strong"] = { 1, 1, 1, 0.12 },
  ["text.primary"] = { 0.925, 0.933, 0.949, 1 },
  ["text.secondary"] = { 0.639, 0.663, 0.710, 1 },
  ["text.muted"] = { 0.420, 0.447, 0.502, 1 },
  ["accent"] = { 0.910, 0.659, 0.290, 1 },
  ["accent.soft"] = { 0.910, 0.659, 0.290, 0.14 },
  ["accent.rim"] = { 0.910, 0.659, 0.290, 0.28 }, -- highlight card border
  ["success"] = { 0.373, 0.769, 0.541, 1 },
  ["warning"] = { 0.910, 0.761, 0.353, 1 },
  ["danger"] = { 0.886, 0.427, 0.361, 1 },
  ["success.soft"] = { 0.373, 0.769, 0.541, 0.14 }, -- badge fills
  ["warning.soft"] = { 0.910, 0.761, 0.353, 0.14 },
  ["warning.rim"] = { 0.910, 0.761, 0.353, 0.28 }, -- the notice band's border (P23-5)
  ["danger.soft"] = { 0.886, 0.427, 0.361, 0.14 },
  ["text.onAccent"] = { 0.102, 0.071, 0.024, 1 }, -- text on accent / danger fills (#1A1206)
  ["state.hover"] = { 1, 1, 1, 0.08 }, -- overlay on filled controls
  ["state.pressed"] = { 0, 0, 0, 0.16 },
  ["icon.rim"] = { 0, 0, 0, 0.6 }, -- 1 px frame around game icons
  ["icon.scrim"] = { 0, 0, 0, 0.5 }, -- darkens a locked row's icon under the lock
  ["shadow"] = { 0, 0, 0, 0.4 }, -- under flyouts
  ["faction.alliance"] = { 0.290, 0.498, 0.839, 1 },
  ["faction.horde"] = { 0.784, 0.263, 0.227, 1 },
  -- Nameplate quest marks (docs/15-FEATURE-QUESTS.md): kill gold, loot green, the bar tint orange
  ["quest.kill"] = { 0.910, 0.761, 0.353, 1 },
  ["quest.loot"] = { 0.482, 0.769, 0.498, 1 },
  ["quest.tint"] = { 1, 0.651, 0.302, 1 }, -- light orange health bar of a quest target (opt-in)
  -- Skinnable corpse mark (docs/24 §Deri yüzülebilir ceset, P31): a warm glow with a pale gold hide when the
  -- player can skin it, a grey one when the skill is too low; a shadow under the hide keeps it legible
  ["skin.ready"] = { 1, 0.808, 0.471, 1 },
  ["skin.glow"] = { 1, 0.690, 0.302, 1 },
  ["skin.low"] = { 0.620, 0.639, 0.678, 1 },
  ["beacon.shadow"] = { 0, 0, 0, 0.7 }, -- under a nameplate beacon's glyph
  -- Recipe colours the game uses in its profession window (the skill-up guide, docs/24 §Beceri rehberi)
  ["skill.optimal"] = { 1, 0.502, 0.251, 1 },
  ["skill.medium"] = { 1, 1, 0, 1 },
  ["skill.easy"] = { 0.251, 0.753, 0.251, 1 },
  ["skill.trivial"] = { 0.502, 0.502, 0.502, 1 },
  -- Threat meter (docs/19-FEATURE-THREAT.md): the game damage meter's look where its atlases are missing
  ["meter.body"] = { 0, 0, 0, 0.7 }, -- the window; its alpha is the player's background setting
  ["meter.header"] = { 0.149, 0.133, 0.110, 1 },
  ["meter.track"] = { 0, 0, 0, 0.45 },
  ["meter.shade"] = { 0, 0, 0, 0.3 }, -- the bevel over the top half of a bar
  ["meter.pet"] = { 0.639, 0.663, 0.710, 1 },
  ["meter.mob"] = { 0.420, 0.447, 0.502, 1 }, -- another mob a tank holds (other mobs, 19)
  -- Gear advisor (docs/20-FEATURE-GEAR.md): an upgrade and a downgrade on tooltips, the bag arrow
  ["gear.up"] = { 0.373, 0.851, 0.373, 1 },
  ["gear.down"] = { 0.886, 0.427, 0.361, 1 },
  -- Combat Text preview (docs/23-FEATURE-COMBATTEXT.md): the game's own colors for a hit, a spell,
  -- a heal and damage taken, on a dark stage like the world behind them
  ["sct.hit"] = { 1, 1, 1, 1 },
  ["sct.spell"] = { 1, 0.890, 0.200, 1 },
  ["sct.heal"] = { 0.302, 0.949, 0.302, 1 },
  ["sct.hurt"] = { 1, 0.302, 0.251, 1 },
  ["sct.stage"] = { 0.039, 0.043, 0.055, 0.9 },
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
Theme.radius = { window = 10, card = 8, control = 6, badge = 4 } -- 9-slice: Media/Textures/rounded-<r>
Theme.icon = { inline = 16, category = 20, row = 28, card = 36 }
Theme.size = {
  windowWidth = 720, windowHeight = 520,
  windowMinWidth = 560, windowMinHeight = 380, windowMaxWidth = 960, windowMaxHeight = 720,
  header = 40, footer = 24, sidebar = 168, sidebarItem = 32,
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
  meterHeader = 22, -- threat meter header (19)
  meterSection = 16, -- the threat meter's "Other mobs" title (19)
  toastWidth = 300, -- Toast (P14-2)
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
  "pin", "pin-ring", "edge-arrow", "rounded-4", "rounded-6", "rounded-8", "rounded-10",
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
-- Fonts (04 §2.2, ADR-007, ADR-014). Nestie text is only ever drawn with Nestie font objects:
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
  title = { weight = "semibold", size = 15 },
  heading = { weight = "semibold", size = 13 },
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

-- The font object for a token ("heading" or "font.heading"), made once: NestieFontHeading, ...
function Theme.font(token)
  token = type(token) == "string" and token:gsub("^font%.", "") or token
  local font = fonts[token]
  if font then return font end
  local spec = Theme.FONTS[token] or Theme.FONTS.body
  font = CreateFont("NestieFont" .. token:sub(1, 1):upper() .. token:sub(2))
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

-- true when an Inter weight could not be loaded and ARIALN stands in (after Theme.font ran).
function Theme.UsesFallbackFont(weight)
  if weight then return fallback[weight] == true end
  return next(fallback) ~= nil
end

---------------------------------------------------------------------------
-- Turkish-capable copies of Blizzard fonts, for Nestie rows on Blizzard-drawn surfaces (the
-- quick menu and the other context menus, NestieTooltip lines). The copy keeps the source's color and shadow; its file is
-- Inter Regular at the same size, or ARIALN one size up when Inter does not load.
---------------------------------------------------------------------------

local fontCopies, isCopy, copyCount = {}, {}, 0

-- The Nestie copy for a font string's current font object (a copy stays as it is).
function Theme.turkishFontFor(fontString)
  local source = fontString.GetFontObject and fontString:GetFontObject() or nil
  if source and isCopy[source] then return source end
  source = source or GameFontHighlight
  local key = source or false
  local font = fontCopies[key]
  if font then return font end
  copyCount = copyCount + 1
  font = CreateFont("NestieFontCopy" .. copyCount)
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
