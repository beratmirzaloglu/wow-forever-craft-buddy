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

function Widgets.Paint(texture, token, alpha)
  local r, g, b, a = Theme.color(token)
  texture:SetVertexColor(r, g, b, alpha or a)
  texture.craftbuddyToken = token
end

function Widgets.TextColor(fontString, token)
  fontString:SetTextColor(Theme.color(token))
  fontString.craftbuddyToken = token
end

-- A color the game decides (an item quality, a class) rather than a token: Theme.qualityColor,
-- Theme.classColor. The region keeps no token then.
function Widgets.TextColorRGB(fontString, r, g, b)
  fontString:SetTextColor(r, g, b)
  fontString.craftbuddyToken = nil
end

-- Shows a texture painted with a token, or hides it when the token is nil.
function Widgets.PaintOrHide(texture, token, alpha)
  if token then
    Widgets.Paint(texture, token, alpha)
    texture:Show()
  else
    texture.craftbuddyToken = nil
    texture:Hide()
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
function Widgets.SetSurface(frame, fillToken, borderToken, fillAlpha)
  Widgets.PaintOrHide(frame.border, borderToken)
  Widgets.PaintOrHide(frame.fill, fillToken, fillAlpha)
  local inset = borderToken and 1 or 0
  frame.fill:ClearAllPoints()
  frame.fill:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
  frame.fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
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
