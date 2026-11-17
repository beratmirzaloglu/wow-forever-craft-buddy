-- Shared pieces of the widget kit (docs/04-UI-UX.md §3): rounded surfaces with a 1 px border,
-- painting with Theme tokens, and widgets that re-measure themselves after a language change.
-- Every widget is a factory (ns.UI.Button:Create(parent, opts)) plus methods mixed into its frame.
local ADDON_NAME, ns = ...

local Theme, Util = ns.UI.Theme, ns.Util
local pairs, type = pairs, type

local Widgets = {}
ns.UI.Widgets = Widgets

-- Copies a widget's methods onto its frame.
function Widgets.Mix(frame, methods)
  for k, v in pairs(methods) do frame[k] = v end
  return frame
end

---------------------------------------------------------------------------
-- Painting. The token is kept on the region (craftbuddyToken) for tests and /fstack-style debugging.
---------------------------------------------------------------------------

-- Every painted region is remembered (weakly) with its token, so a theme change repaints it with the new palette
-- (Widgets.RepaintAll); a region whose colour was set some other way since (craftbuddyToken changed) is left alone.
local painted = setmetatable({}, { __mode = "k" }) -- texture -> { token, alpha }
local colored = setmetatable({}, { __mode = "k" }) -- font string -> token

function Widgets.Paint(texture, token, alpha)
  local r, g, b, a = Theme.color(token)
  texture:SetVertexColor(r, g, b, alpha or a)
  texture.craftbuddyToken = token
  painted[texture] = { token, alpha }
end

-- The token is the role ("text.secondary"); the colour drawn can differ by theme and font (Theme.textToken: the
-- classic theme's gold titles and labels).
function Widgets.TextColor(fontString, token)
  local font = fontString.GetFontObject and fontString:GetFontObject() or nil
  fontString:SetTextColor(Theme.color(Theme.textToken(token, font)))
  fontString.craftbuddyToken = token
  colored[fontString] = token
end

-- A color the game decides (an item quality, a class) rather than a token: Theme.qualityColor,
-- Theme.classColor. The region keeps no token then.
function Widgets.TextColorRGB(fontString, r, g, b)
  fontString:SetTextColor(r, g, b)
  fontString.craftbuddyToken = nil
  colored[fontString] = nil
end

-- Takes a token's colour off a texture: drawn as it is again.
function Widgets.Unpaint(texture)
  texture:SetVertexColor(1, 1, 1, 1)
  texture.craftbuddyToken = nil
  painted[texture] = nil
end

-- Shows a texture painted with a token, or hides it when the token is nil.
function Widgets.PaintOrHide(texture, token, alpha)
  if token then
    Widgets.Paint(texture, token, alpha)
    texture:Show()
  else
    texture.craftbuddyToken = nil
    painted[texture] = nil
    texture:Hide()
  end
end

-- Paints every remembered region again with the palette in use (a theme change).
function Widgets.RepaintAll()
  for texture, entry in pairs(painted) do
    if texture.craftbuddyToken == entry[1] then
      local r, g, b, a = Theme.color(entry[1])
      texture:SetVertexColor(r, g, b, entry[2] or a)
    end
  end
  for fontString, token in pairs(colored) do
    if fontString.craftbuddyToken == token then
      local font = fontString.GetFontObject and fontString:GetFontObject() or nil
      fontString:SetTextColor(Theme.color(Theme.textToken(token, font)))
    end
  end
end

---------------------------------------------------------------------------
-- Rounded rectangles: a white 9-slice texture (Media/Textures/rounded-<r>) tinted by token. Without
-- texture slicing (V18) the rectangle is drawn square, which the design allows.
---------------------------------------------------------------------------

local function canSlice()
  return ns.Compat.has.SliceMargins == true and type(Enum) == "table" and Enum.UITextureSliceMode ~= nil
end

-- radius: a Theme.radius key ("control") or pixels; inset: pixels from the frame's edges.
function Widgets.RoundedTexture(frame, layer, radius, inset, subLevel)
  local px = Theme.radius[radius] or radius
  local tex = frame:CreateTexture(nil, layer, nil, subLevel or 0)
  if canSlice() then
    tex:SetTexture(Theme.texture("rounded-" .. px))
    tex:SetTextureSliceMargins(px, px, px, px)
    tex:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
  else
    tex:SetColorTexture(1, 1, 1, 1)
  end
  inset = inset or 0
  tex:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
  tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
  return tex
end

-- frame.border (full size) under frame.fill (1 px in): a filled surface with a 1 px rim.
function Widgets.Surface(frame, radius)
  frame.border = Widgets.RoundedTexture(frame, "BACKGROUND", radius, 0, 0)
  frame.fill = Widgets.RoundedTexture(frame, "BACKGROUND", radius, 1, 1)
  return frame
end

-- fillToken / borderToken nil hide that part. Without a border the fill takes the full size.
-- A frame with a classic look (frame.skinKind, Widgets.SetSkin) shows the game's art instead while the classic theme
-- is in use (UI/Widgets/Skin.lua); the tokens are kept, so the modern surface comes back as it was. No tokens means
-- no surface in either theme (the Info Bar without a background) unless frame.skinAlways; fillAlpha fades the art.
function Widgets.SetSurface(frame, fillToken, borderToken, fillAlpha)
  frame.surfaceTokens = { fillToken, borderToken, fillAlpha }
  local Skin = ns.UI.Skin
  if frame.skinKind and Skin and Skin.Applies(frame) then
    Skin.ShowArt(frame, (fillToken ~= nil or borderToken ~= nil or frame.skinAlways == true), fillAlpha)
    frame.border:Hide()
    frame.fill:Hide()
    frame.border.craftbuddyToken, frame.fill.craftbuddyToken = nil, nil
    return
  end
  if frame.skinKind and Skin then Skin.ShowArt(frame, false) end
  Widgets.PaintOrHide(frame.border, borderToken)
  Widgets.PaintOrHide(frame.fill, fillToken, fillAlpha)
  local inset = borderToken and 1 or 0
  frame.fill:ClearAllPoints()
  frame.fill:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
  frame.fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
end

-- Gives a surface a classic look (UI/Widgets/Skin.lua: "window", "dialog", "tooltip", "menu", "inset", "well");
-- nil takes it away. Painted at once with the tokens it last had.
function Widgets.SetSkin(frame, kind)
  local Skin = ns.UI.Skin
  if frame.skinKind == kind then return end
  if frame.skinKind and Skin then Skin.ShowArt(frame, false) end
  frame.skinKind = kind
  local t = frame.surfaceTokens
  if t then Widgets.SetSurface(frame, t[1], t[2], t[3]) end
end

-- A 1 px line, crisp at any UI scale.
function Widgets.Line(frame, layer, token)
  local line = frame:CreateTexture(nil, layer or "ARTWORK")
  line:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(line, token or "border.subtle")
  if PixelUtil and PixelUtil.SetHeight then
    PixelUtil.SetHeight(line, 1)
  else
    line:SetHeight(1)
  end
  return line
end

-- Width of a font string's text in pixels (0 when the client cannot tell).
function Widgets.TextWidth(fontString)
  local w = fontString:GetStringWidth()
  if type(w) ~= "number" then return 0 end
  return math.ceil(w)
end

-- Height of a font string's text in pixels, wrapped lines included (0 when the client cannot tell).
function Widgets.TextHeight(fontString)
  local h = fontString:GetStringHeight()
  if type(h) ~= "number" then return 0 end
  return math.ceil(h)
end

-- A thin thumb on a scrolling area's right edge (List, CardPage; 04 §3.0b, P23-3). Hidden while
-- everything fits. indicator:Update(offset, range, height): range is how far it scrolls.
local Indicator = {}

function Indicator:Update(offset, range, height)
  local thumb = self.thumb
  local scrolls = (range or 0) > 0 and (height or 0) > 0
  thumb:SetShown(scrolls)
  if not scrolls then return end
  local total = height + range
  local thumbHeight = math.max(Theme.space[4], math.floor(height * height / total))
  local y = math.floor(math.min(range, math.max(0, offset or 0)) / range * (height - thumbHeight))
  thumb:ClearAllPoints()
  thumb:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", 0, -y)
  thumb:SetHeight(thumbHeight)
end

Widgets.SCROLL_THUMB = 3

function Widgets.ScrollIndicator(frame)
  local indicator = setmetatable({ frame = frame }, { __index = Indicator })
  indicator.thumb = frame:CreateTexture(nil, "OVERLAY")
  indicator.thumb:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(indicator.thumb, "border.strong")
  indicator.thumb:SetWidth(Widgets.SCROLL_THUMB)
  indicator.thumb:Hide()
  return indicator
end

-- Relays a frame out once its size has stopped changing (user report 2026-11-17: the frame rate fell while the
-- window was being resized, every page laying itself out, the guide working out its whole way, on every frame).
-- heavy(frame) runs RESIZE_SETTLE seconds after the last size change; quick(frame), when given, at every change (only
-- cheap placing). Both are skipped while the frame is not shown.
Widgets.RESIZE_SETTLE = 0.15
function Widgets.OnResized(frame, heavy, quick)
  local token = 0
  frame:SetScript("OnSizeChanged", function(self)
    if quick then quick(self) end
    token = token + 1
    local mine = token
    C_Timer.After(Widgets.RESIZE_SETTLE, function()
      if mine == token and self:IsVisible() then heavy(self) end
    end)
  end)
end

-- Lights a frame up with accent.soft for `seconds` (the search's "here it is", P23-17); fades out
-- unless motion is reduced.
function Widgets.Flash(frame, seconds)
  local flash = frame.craftbuddyFlash
  if not flash then
    flash = frame:CreateTexture(nil, "OVERLAY")
    flash:SetColorTexture(1, 1, 1, 1)
    flash:SetAllPoints(frame)
    frame.craftbuddyFlash = flash
  end
  Widgets.Paint(flash, "accent.soft")
  flash:SetAlpha(1)
  flash:Show()
  flash.token = (flash.token or 0) + 1
  local token = flash.token
  C_Timer.After(seconds or 1, function()
    if flash.token ~= token then return end
    local group = flash.fade
    if group == nil and Theme.motion.enabled then
      group = flash.CreateAnimationGroup and flash:CreateAnimationGroup() or false
      if group then
        local alpha = group:CreateAnimation("Alpha")
        alpha:SetFromAlpha(1)
        alpha:SetToAlpha(0)
        alpha:SetDuration(Theme.motion.page)
        group:SetScript("OnFinished", function() flash:Hide() end)
      end
      flash.fade = group
    end
    if group and Theme.motion.enabled then
      group:Play()
    else
      flash:Hide()
    end
  end)
end

-- Theme texture names ("lock") are tinted with tokens; game icons (fileIDs, paths) keep their colors.
function Widgets.IsThemeIcon(icon)
  return type(icon) == "string" and not icon:find("[/\\]")
end

-- Fades a frame in (alpha 0 -> its current alpha) with an AnimationGroup; instant when motion is
-- reduced or the client has no animations.
function Widgets.FadeIn(frame, duration)
  if not Theme.motion.enabled then return end
  local group = frame.craftbuddyFade
  if not group then
    group = frame.CreateAnimationGroup and frame:CreateAnimationGroup()
    if not group then return end
    group.alpha = group:CreateAnimation("Alpha")
    group.alpha:SetFromAlpha(0)
    frame.craftbuddyFade = group
  end
  group:Stop()
  group.alpha:SetToAlpha(frame:GetAlpha())
  group.alpha:SetDuration(duration)
  group:Play()
end

---------------------------------------------------------------------------
-- Icon tiles (04 §3.1): rows 28 px, compact rows 20, cards 36. A game icon gets rounded corners
-- (icon-mask) inside a 1 px dark rim; a Theme glyph sits on a bg.selected fill. Locked tiles are
-- desaturated, darkened and show the lock glyph.
---------------------------------------------------------------------------

local ICON_CROP = 0.07 -- trims the border baked into game icons
local GLYPH_SHARE = 0.55 -- a Theme glyph's size in its tile (mockup: 15 of 28)
local LOCK_SHARE = 0.5 -- the lock glyph (mockup: 14 of 28)

local Tile = {}

function Tile:SetTileSize(size)
  self:SetSize(size, size)
  local glyph = math.floor(size * GLYPH_SHARE + 0.5)
  self.glyph:SetSize(glyph, glyph)
  local lock = math.floor(size * LOCK_SHARE + 0.5)
  self.lock:SetSize(lock, lock)
end

-- icon: game fileID / path, or a Theme texture name; nil leaves the tile empty.
function Tile:SetIcon(icon, desaturated)
  local themed = Widgets.IsThemeIcon(icon)
  self.texture:SetShown(icon ~= nil and not themed)
  self.glyph:SetShown(themed)
  Widgets.PaintOrHide(self.fill, themed and "bg.selected" or nil)
  if themed then
    self.glyph:SetTexture(Theme.texture(icon))
    Widgets.Paint(self.glyph, "text.primary")
  elseif icon ~= nil then
    self.texture:SetTexture(icon)
  end
  self.desaturated = desaturated == true
  self.texture:SetDesaturated(self.desaturated)
  self.glyph:SetDesaturated(self.desaturated)
  self.icon = icon
end

-- Classic theme (ADR-081): game icons are square, as the game draws them; the modern theme rounds their corners.
function Tile:ApplyTheme()
  if not self.mask then return end
  local square = Theme.IsClassic()
  if square and self.masked then
    self.texture:RemoveMaskTexture(self.mask)
    self.masked = false
  elseif not square and not self.masked then
    self.texture:AddMaskTexture(self.mask)
    self.masked = true
  end
end

-- A game icon in red, the way the game draws an item the character cannot use yet (bags, merchant).
function Tile:SetUnusable(unusable)
  self.unusable = unusable == true
  if self.unusable then Widgets.Paint(self.texture, "icon.unusable") else Widgets.Unpaint(self.texture) end
end

function Tile:SetLocked(locked)
  self.locked = locked == true
  self.lock:SetShown(self.locked)
  Widgets.PaintOrHide(self.scrim, self.locked and "icon.scrim" or nil)
end

function Widgets.IconTile(parent, size)
  local tile = CreateFrame("Frame", nil, parent)
  Widgets.Mix(tile, Tile)
  tile.rim = Widgets.RoundedTexture(tile, "BACKGROUND", "control", 0)
  Widgets.Paint(tile.rim, "icon.rim")
  tile.fill = Widgets.RoundedTexture(tile, "BACKGROUND", "control", 1, 1)

  tile.texture = tile:CreateTexture(nil, "ARTWORK")
  tile.texture:SetPoint("TOPLEFT", tile, "TOPLEFT", 1, -1)
  tile.texture:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -1, 1)
  tile.texture:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
  local mask = tile.CreateMaskTexture and tile:CreateMaskTexture()
  if mask then
    mask:SetTexture(Theme.texture("icon-mask"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tile.texture)
    tile.texture:AddMaskTexture(mask)
    tile.mask, tile.masked = mask, true
  end

  tile.glyph = tile:CreateTexture(nil, "ARTWORK", nil, 1)
  tile.glyph:SetPoint("CENTER", tile, "CENTER", 0, 0)
  tile.scrim = Widgets.RoundedTexture(tile, "OVERLAY", "control", 1, 0)
  tile.lock = tile:CreateTexture(nil, "OVERLAY", nil, 1)
  tile.lock:SetTexture(Theme.texture("lock"))
  tile.lock:SetPoint("CENTER", tile, "CENTER", 0, 0)
  Widgets.Paint(tile.lock, "text.primary")

  tile:SetTileSize(size)
  tile:SetIcon(nil)
  tile:SetLocked(false)
  tile:ApplyTheme()
  Widgets.FollowTheme(tile, "ApplyTheme")
  return tile
end

---------------------------------------------------------------------------
-- Widgets whose size depends on their text call FollowLanguage(widget); after a language change
-- (UI.Text has refilled the texts by then) each one's Relayout runs. Held weakly.
---------------------------------------------------------------------------

local following = setmetatable({}, { __mode = "k" })

function Widgets.FollowLanguage(widget)
  following[widget] = true
end

function Widgets.RelayoutAll()
  for widget in pairs(following) do
    if widget.Relayout then Util.SafeCallKeep("widgets:relayout", widget.Relayout, widget) end
  end
end

-- Registered after UI/Text.lua's listener (TOC order), so texts are already refilled.
ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", Widgets.RelayoutAll, "UI.Widgets")

---------------------------------------------------------------------------
-- A theme change (Theme.Set, ADR-081): CRAFTBUDDY_THEME_CHANGED repaints every token-painted region, puts each
-- skinned surface in the new theme's look, then runs ApplyTheme on the widgets that asked (FollowTheme): the ones
-- whose look is more than colours (buttons, switches, the main window's frame). The language message that follows
-- re-measures the texts in the new fonts (Widgets.RelayoutAll).
---------------------------------------------------------------------------

local themed = setmetatable({}, { __mode = "k" })
local surfaces = setmetatable({}, { __mode = "k" })

-- method: the name of the widget's method that repaints it for the theme in use ("Paint", "Refresh" …).
function Widgets.FollowTheme(widget, method)
  themed[widget] = method
end

-- Surfaces made by Widgets.Surface are kept to be repainted; ResurfaceAll puts each in the theme's look again.
function Widgets.ResurfaceAll()
  for frame in pairs(surfaces) do
    local t = frame.surfaceTokens
    if t then Widgets.SetSurface(frame, t[1], t[2], t[3]) end
  end
end

local surface = Widgets.Surface
function Widgets.Surface(frame, radius)
  surfaces[frame] = true
  return surface(frame, radius)
end

function Widgets.ApplyThemeAll()
  Widgets.RepaintAll()
  Widgets.ResurfaceAll()
  for widget, method in pairs(themed) do
    local fn = widget[method]
    if type(fn) == "function" then Util.SafeCallKeep("widgets:theme", fn, widget) end
  end
end

ns.Bus:Listen("CRAFTBUDDY_THEME_CHANGED", function() Widgets.ApplyThemeAll() end, "UI.Widgets")
