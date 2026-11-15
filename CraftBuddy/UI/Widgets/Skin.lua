-- The classic theme's art (ADR-081, docs/04-UI-UX.md §2.0): CraftBuddy drawn with the game's own frames, so it looks
-- like the windows of World of Warcraft: Forever itself. Nothing here is CraftBuddy's own picture: every piece is a
-- texture or atlas the game's interface uses, with the layout the game uses for it (Forever's interface source,
-- Gethe/wow-ui-source `forever` branch, and its atlas tables, wowf 1.60.1):
--
--   window   the panel frame (DefaultPanelTemplate): "ButtonFrameTemplateNoPortrait" nine-slice (the metal frame,
--            Forever's "-c60" art), UI-Background-Rock tiled under it, the title strip's streaks, a gold title
--   dialog   a dialog (StaticPopup, DialogBorderDarkTemplate): the "Dialog" nine-slice, UI-DialogBox-Background-Dark
--   tooltip  a tooltip (GameTooltip): "TooltipDefaultLayout", its centre in TOOLTIP_DEFAULT_BACKGROUND_COLOR
--   menu     a dropdown menu (MenuStyle1): common-dropdown-bg
--   inset    a panel's inner area (InsetFrameTemplate): UI-Background-Marble and the inner border
--   input    a text box (InputBoxTemplate): common-search-border left, middle, right
--
-- and the controls: the red panel button (UIPanelButtonTemplate: UI-Panel-Button-Up/Down/Disabled/Highlight; a tall
-- one the 128-RedButton atlas), the red close button (RedButton-Exit), the check box (UICheckButtonTemplate), the
-- dropdown (WowStyle1DropdownTemplate: common-dropdown-textholder + common-dropdown-a-button), the slider
-- (UISliderTemplate: the "SliderBar" nine-slice and UI-SliderBar-Button-Horizontal) and the settings list's
-- selection (Options_List_Active / Options_List_Hover).
--
-- A surface gets a classic look with Widgets.SetSkin(frame, kind); Widgets.SetSurface then shows this art instead of
-- the rounded shapes while the classic theme is in use. Pieces are made the first time they are shown, so a player
-- on the modern theme never creates one. Where the client lacks the nine-slice helper or an atlas (other clients,
-- the offline tests) the surface keeps its modern shape in the classic colours.
local ADDON_NAME, ns = ...

local Theme, Widgets = ns.UI.Theme, ns.UI.Widgets
local ipairs, pairs, type, pcall, unpack = ipairs, pairs, type, pcall, unpack
local math_min = math.min

local Skin = {}
ns.UI.Skin = Skin

Skin.ART = {
  rock = "Interface\\FrameGeneral\\UI-Background-Rock",
  marble = "Interface\\FrameGeneral\\UI-Background-Marble",
  dialogBg = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
  streaks = "_UI-Frame-TopTileStreaks",
  windowLayout = "ButtonFrameTemplateNoPortrait",
  dialogLayout = "Dialog",
  tooltipLayout = "TooltipDefaultLayout",
  insetLayout = "InsetFrameTemplate",
  menu = "common-dropdown-bg",
  input = { left = "common-search-border-left", middle = "common-search-border-middle", right = "common-search-border-right" },
  button = {
    up = "Interface\\Buttons\\UI-Panel-Button-Up", down = "Interface\\Buttons\\UI-Panel-Button-Down",
    disabled = "Interface\\Buttons\\UI-Panel-Button-Disabled", highlight = "Interface\\Buttons\\UI-Panel-Button-Highlight",
  },
  bigButton = "128-RedButton", -- -Left, _-Center, -Right; -Pressed, -Disabled; 128-RedButton-Highlight
  close = { normal = "RedButton-Exit", pushed = "RedButton-exit-pressed", disabled = "RedButton-Exit-Disabled",
    highlight = "RedButton-Highlight" },
  check = {
    up = "Interface\\Buttons\\UI-CheckBox-Up", down = "Interface\\Buttons\\UI-CheckBox-Down",
    highlight = "Interface\\Buttons\\UI-CheckBox-Highlight", check = "Interface\\Buttons\\UI-CheckBox-Check",
    checkDisabled = "Interface\\Buttons\\UI-CheckBox-Check-Disabled",
  },
  dropdown = { holder = "common-dropdown-textholder", arrow = "common-dropdown-a-button" },
  sliderLayout = "UniqueCornersLayout", sliderKit = "SliderBar",
  sliderThumb = "Interface\\Buttons\\UI-SliderBar-Button-Horizontal",
  listActive = "Options_List_Active", listHover = "Options_List_Hover",
}

-- UIPanelButtonTemplate's pieces of UI-Panel-Button-*: 12 px ends, 22 px high (SecureUIPanelTemplates.xml).
local BUTTON_HEIGHT, BUTTON_END = 22, 12
local BUTTON_COORDS = { left = { 0, 0.09375, 0, 0.6875 }, middle = { 0.09375, 0.53125, 0, 0.6875 },
  right = { 0.53125, 0.625, 0, 0.6875 }, highlight = { 0, 0.625, 0, 0.6875 } }
local BIG_BUTTON = 32 -- from this height on, a button takes the tall 128-RedButton art
Skin.CHECK_SIZE = 26 -- the check box (UICheckButtonTemplate is 32 with a wide margin; the game shows it at 26–32)
Skin.SLIDER_HEIGHT = 17 -- UISliderTemplate
Skin.THUMB_SIZE = 32
Skin.TOOLTIP_BG = { 0.09, 0.09, 0.188, 1 } -- TOOLTIP_DEFAULT_BACKGROUND_COLOR (#171730)
-- The window's frame (DefaultPanelTemplate, ButtonFrameTemplate without a portrait): the title strip, the rock's
-- inset under the metal, where the inner areas start, the close button.
Skin.WINDOW = { title = 21, bgLeft = 7, bgRight = 2, bgBottom = 2, insetLeft = 9, insetTop = 24, insetRight = 6,
  insetBottom = 4, close = 28, closeX = 0, closeY = 3, titleTop = 5 }

---------------------------------------------------------------------------
-- What the client has
---------------------------------------------------------------------------

local atlasCache = {}

function Skin.HasAtlas(name)
  local known = atlasCache[name]
  if known ~= nil then return known end
  local ok, info = false, nil
  if type(C_Texture) == "table" and type(C_Texture.GetAtlasInfo) == "function" then
    ok, info = pcall(C_Texture.GetAtlasInfo, name)
  end
  known = ok and info ~= nil
  atlasCache[name] = known
  return known
end

local function hasNineSlice(layout)
  if not (type(NineSliceUtil) == "table" and type(NineSliceUtil.ApplyLayout) == "function"
    and type(NineSliceUtil.GetLayout) == "function") then
    return false
  end
  local ok, found = pcall(NineSliceUtil.GetLayout, layout)
  return ok and found ~= nil
end

local KIND_NEEDS = {
  window = function() return hasNineSlice(Skin.ART.windowLayout) end,
  dialog = function() return hasNineSlice(Skin.ART.dialogLayout) end,
  tooltip = function() return hasNineSlice(Skin.ART.tooltipLayout) end,
  inset = function() return hasNineSlice(Skin.ART.insetLayout) end,
  menu = function() return Skin.HasAtlas(Skin.ART.menu) end,
  input = function() return Skin.HasAtlas(Skin.ART.input.middle) end,
}

-- true when a kind of surface can be drawn with the game's art on this client.
function Skin.Supports(kind)
  local need = KIND_NEEDS[kind]
  return need ~= nil and need() == true
end

-- Whether this frame shows the game's art now: the classic theme is in use and the client has the art.
function Skin.Applies(frame)
  return Theme.IsClassic() and frame.skinKind ~= nil and Skin.Supports(frame.skinKind)
end

-- Whether the controls (buttons, check boxes …) take the game's art now.
function Skin.Controls()
  return Theme.IsClassic()
end

---------------------------------------------------------------------------
-- Surfaces
---------------------------------------------------------------------------

local NINE_PIECES = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge",
  "BottomEdge", "LeftEdge", "RightEdge", "Center" }

local function tiled(frame, file, layer, subLevel)
  local tex = frame:CreateTexture(nil, layer, nil, subLevel)
  tex:SetTexture(file, "REPEAT", "REPEAT")
  tex:SetHorizTile(true)
  tex:SetVertTile(true)
  return tex
end

-- The nine-slice pieces are made on the frame itself (NineSliceUtil names them TopLeftCorner …): their layers
-- (BORDER, the window's OVERLAY) keep them under the frame's text, and its child frames draw above them.
local function nineSlice(frame, layoutName, regions)
  NineSliceUtil.ApplyLayout(frame, NineSliceUtil.GetLayout(layoutName))
  for _, name in ipairs(NINE_PIECES) do
    local piece = rawget(frame, name)
    if type(piece) == "table" then regions[#regions + 1] = piece end
  end
end

local BUILD = {}

function BUILD.window(frame, regions)
  local w = Skin.WINDOW
  local bg = tiled(frame, Skin.ART.rock, "BACKGROUND", -6)
  bg:SetPoint("TOPLEFT", frame, "TOPLEFT", w.bgLeft, -w.title)
  bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -w.bgRight, w.bgBottom)
  regions[#regions + 1] = bg
  if Skin.HasAtlas(Skin.ART.streaks) then
    local streaks = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
    streaks:SetAtlas(Skin.ART.streaks, true)
    streaks:SetHorizTile(true)
    streaks:SetPoint("TOPLEFT", frame, "TOPLEFT", w.bgLeft, -w.title)
    streaks:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -w.bgRight, -w.title)
    regions[#regions + 1] = streaks
  end
  nineSlice(frame, Skin.ART.windowLayout, regions)
  -- the title in the strip, over the metal (GameFontNormal: gold)
  local title = frame:CreateFontString(nil, "OVERLAY", nil, 7)
  title:SetFontObject(Theme.font("label"))
  title:SetPoint("TOP", frame, "TOP", 0, -w.titleTop)
  title:SetPoint("LEFT", frame, "LEFT", 30, 0)
  title:SetPoint("RIGHT", frame, "RIGHT", -30, 0)
  title:SetWordWrap(false)
  Widgets.TextColor(title, "text.heading")
  title:SetText(frame.skinTitle or "")
  frame.skinTitleText = title
  regions[#regions + 1] = title
end

function BUILD.dialog(frame, regions)
  local bg = tiled(frame, Skin.ART.dialogBg, "BACKGROUND", -5)
  bg:SetPoint("TOPLEFT", frame, "TOPLEFT", 7, -7)
  bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -7, 7)
  regions[#regions + 1] = bg
  nineSlice(frame, Skin.ART.dialogLayout, regions)
end

function BUILD.tooltip(frame, regions)
  nineSlice(frame, Skin.ART.tooltipLayout, regions)
  if frame.Center then frame.Center:SetVertexColor(Skin.TOOLTIP_BG[1], Skin.TOOLTIP_BG[2], Skin.TOOLTIP_BG[3], 0.95) end
end

function BUILD.menu(frame, regions)
  local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
  bg:SetAtlas(Skin.ART.menu)
  bg:SetPoint("TOPLEFT", frame, "TOPLEFT", -10, 3) -- MenuStyle1Mixin:Generate
  bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 10, -3)
  bg:SetAlpha(0.925)
  regions[#regions + 1] = bg
end

function BUILD.inset(frame, regions)
  local bg = tiled(frame, Skin.ART.marble, "BACKGROUND", -5)
  bg:SetAllPoints(frame)
  regions[#regions + 1] = bg
  nineSlice(frame, Skin.ART.insetLayout, regions)
end

function BUILD.input(frame, regions)
  local art = Skin.ART.input
  local h = 20 -- InputBoxVisualTemplate
  local left = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
  left:SetAtlas(art.left)
  left:SetSize(8, h)
  left:SetPoint("LEFT", frame, "LEFT", 0, 0)
  local right = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
  right:SetAtlas(art.right)
  right:SetSize(8, h)
  right:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
  local middle = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
  middle:SetAtlas(art.middle)
  middle:SetHeight(h)
  middle:SetPoint("LEFT", left, "RIGHT", 0, 0)
  middle:SetPoint("RIGHT", right, "LEFT", 0, 0)
  regions[#regions + 1] = left
  regions[#regions + 1] = middle
  regions[#regions + 1] = right
end

-- Shows or hides a skinned surface's art, making it the first time it is shown.
function Skin.ShowArt(frame, shown, alpha)
  local art = frame.skinArt
  if shown and (not art or art.kind ~= frame.skinKind) then
    if art then for _, region in ipairs(art.regions) do region:Hide() end end
    art = { kind = frame.skinKind, regions = {} }
    local build = BUILD[frame.skinKind]
    if build then build(frame, art.regions) end
    frame.skinArt = art
  end
  -- what only the modern look has (a window's soft shadow) steps aside while the game's art shows
  for _, region in ipairs(frame.skinModernOnly or {}) do region:SetShown(shown ~= true) end
  if not art then return end
  for _, region in ipairs(art.regions) do
    region:SetShown(shown == true)
    region:SetAlpha(alpha or 1)
  end
end

-- The gold title in a classic window's strip (the main window: "CraftBuddy").
function Skin.SetTitle(frame, text)
  frame.skinTitle = text
  if frame.skinTitleText then frame.skinTitleText:SetText(text or "") end
end

---------------------------------------------------------------------------
-- Controls
---------------------------------------------------------------------------

-- The red panel button. state: "normal" | "hover" | "pressed". The label turns gold → white on hover, grey when
-- disabled (GameFontNormal / GameFontHighlight / GameFontDisable).
local function buildButton(b, tall)
  local art = {}
  art.tall = tall
  for _, part in ipairs({ "left", "middle", "right" }) do
    local tex = b:CreateTexture(nil, "BACKGROUND", nil, 2)
    art[part] = tex
  end
  if tall then
    art.left:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    art.left:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
    art.right:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
    art.right:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
  else
    local h = math_min(BUTTON_HEIGHT, b:GetHeight() or BUTTON_HEIGHT)
    art.left:SetSize(BUTTON_END, h)
    art.left:SetPoint("LEFT", b, "LEFT", 0, 0)
    art.right:SetSize(BUTTON_END, h)
    art.right:SetPoint("RIGHT", b, "RIGHT", 0, 0)
    art.left:SetTexCoord(unpack(BUTTON_COORDS.left))
    art.middle:SetTexCoord(unpack(BUTTON_COORDS.middle))
    art.right:SetTexCoord(unpack(BUTTON_COORDS.right))
  end
  art.middle:SetPoint("TOPLEFT", art.left, "TOPRIGHT", 0, 0)
  art.middle:SetPoint("BOTTOMRIGHT", art.right, "BOTTOMLEFT", 0, 0)
  art.highlight = b:CreateTexture(nil, "ARTWORK", nil, 1)
  art.highlight:SetBlendMode("ADD")
  if tall then
    art.highlight:SetAtlas(Skin.ART.bigButton .. "-Highlight")
    art.highlight:SetAllPoints(b)
  else
    art.highlight:SetTexture(Skin.ART.button.highlight)
    art.highlight:SetTexCoord(unpack(BUTTON_COORDS.highlight))
    art.highlight:SetPoint("TOPLEFT", art.left, "TOPLEFT", 0, 0)
    art.highlight:SetPoint("BOTTOMRIGHT", art.right, "BOTTOMRIGHT", 0, 0)
  end
  if not b.skinButtons then
    b.skinButtons = {}
    -- a button made 28 px high and raised to 40 later (the welcome window's) takes the tall art then; a width
    -- change re-cuts the tall ends
    b:HookScript("OnSizeChanged", function(self)
      local last = self.skinButtonLast
      if last and last.show then Skin.PanelButton(self, true, last.state, last.enabled) end
    end)
  end
  b.skinButtons[tall] = art
  return art
end

-- The tall button's ends at the button's height, cut when they would not fit its width (ThreeSliceButtonMixin's
-- UpdateScale, Blizzard_SharedXML: the bigger end gives up the width first, else both evenly).
local function sizeTall(art, b)
  if not (type(C_Texture) == "table" and C_Texture.GetAtlasInfo) then return end
  local li = C_Texture.GetAtlasInfo(Skin.ART.bigButton .. "-Left")
  local ri = C_Texture.GetAtlasInfo(Skin.ART.bigButton .. "-Right")
  local h, w = b:GetHeight() or 0, b:GetWidth() or 0
  if not (li and ri and li.height and li.height > 0 and h > 0) then return end
  local scale = h / li.height
  local left, right = li.width * scale, ri.width * scale
  local newLeft, newRight = left, right
  if left + right > w then
    local extra = left + right - w
    if left - extra > right then
      newLeft = left - extra
    elseif right - extra > left then
      newRight = right - extra
    else
      if left ~= right then
        extra = extra - math.abs(left - right)
        newLeft = math_min(left, right)
        newRight = newLeft
      end
      newLeft, newRight = newLeft - extra / 2, newRight - extra / 2
    end
  end
  newLeft, newRight = math.max(1, newLeft), math.max(1, newRight)
  art.left:SetTexCoord(0, newLeft / left, 0, 1)
  art.left:SetWidth(newLeft)
  art.right:SetTexCoord(1 - newRight / right, 1, 0, 1)
  art.right:SetWidth(newRight)
end

local function setButtonArt(b, art, state, enabled)
  if art.tall then
    local suffix = (not enabled and "-Disabled") or (state == "pressed" and "-Pressed") or ""
    art.left:SetAtlas(Skin.ART.bigButton .. "-Left" .. suffix)
    art.middle:SetAtlas("_" .. Skin.ART.bigButton .. "-Center" .. suffix)
    art.right:SetAtlas(Skin.ART.bigButton .. "-Right" .. suffix)
    art.middle:SetHorizTile(true)
    sizeTall(art, b) -- after SetAtlas, which resets the texture coordinates
  else
    local file = (not enabled and Skin.ART.button.disabled) or (state == "pressed" and Skin.ART.button.down)
      or Skin.ART.button.up
    art.left:SetTexture(file)
    art.middle:SetTexture(file)
    art.right:SetTexture(file)
  end
  art.highlight:SetShown(enabled and state == "hover")
end

-- Paints a frame as the red panel button (or hides that art: show = false). Returns the label's colour token.
function Skin.PanelButton(b, show, state, enabled)
  local tall = (b:GetHeight() or 0) >= BIG_BUTTON and Skin.HasAtlas(Skin.ART.bigButton .. "-Left")
  for kind, art in pairs(b.skinButtons or {}) do
    if not show or kind ~= tall then
      art.left:Hide(); art.middle:Hide(); art.right:Hide(); art.highlight:Hide()
    end
  end
  b.skinButtonLast = { show = show, state = state, enabled = enabled }
  if not show then return end
  local art = (b.skinButtons and b.skinButtons[tall]) or buildButton(b, tall)
  art.left:Show(); art.middle:Show(); art.right:Show()
  setButtonArt(b, art, state, enabled)
  if not enabled then return "text.muted" end
  return state == "normal" and "text.heading" or "text.primary"
end

-- The red close button (UIPanelCloseButton): its own normal, pushed, disabled and highlight art.
function Skin.CloseButton(b, show, state, enabled)
  local art = b.skinClose
  if not show then
    if art then art.base:Hide(); art.highlight:Hide() end
    return false
  end
  if not Skin.HasAtlas(Skin.ART.close.normal) then return false end
  if not art then
    art = {}
    art.base = b:CreateTexture(nil, "ARTWORK", nil, 2)
    art.base:SetAllPoints(b)
    art.highlight = b:CreateTexture(nil, "ARTWORK", nil, 3)
    art.highlight:SetAllPoints(b)
    art.highlight:SetAtlas(Skin.ART.close.highlight)
    art.highlight:SetBlendMode("ADD")
    b.skinClose = art
  end
  local close = Skin.ART.close
  art.base:SetAtlas((not enabled and close.disabled) or (state == "pressed" and close.pushed) or close.normal)
  art.base:Show()
  art.highlight:SetShown(enabled and state == "hover")
  return true
end

-- The check box (UICheckButtonTemplate) on a Toggle's track frame.
function Skin.CheckBox(frame, show, checked, hovered, pressed, enabled)
  local art = frame.skinCheck
  if not show then
    if art then for _, tex in pairs(art) do tex:Hide() end end
    return
  end
  if not art then
    local c = Skin.ART.check
    art = {}
    art.box = frame:CreateTexture(nil, "ARTWORK", nil, 1)
    art.highlight = frame:CreateTexture(nil, "ARTWORK", nil, 2)
    art.highlight:SetTexture(c.highlight)
    art.highlight:SetBlendMode("ADD")
    art.check = frame:CreateTexture(nil, "ARTWORK", nil, 3)
    for _, tex in pairs(art) do tex:SetAllPoints(frame) end
    frame.skinCheck = art
  end
  local c = Skin.ART.check
  art.box:SetTexture(pressed and enabled and c.down or c.up)
  art.box:Show()
  art.highlight:SetShown(enabled and hovered)
  art.check:SetTexture(enabled and c.check or c.checkDisabled)
  art.check:SetShown(checked)
end

-- The dropdown's box and arrow (WowStyle1DropdownTemplate). state: "normal" | "hover" | "pressed"; open: its menu.
function Skin.Dropdown(dd, show, state, open, enabled)
  local art = dd.skinDropdown
  if not show or not Skin.HasAtlas(Skin.ART.dropdown.holder) then
    if art then art.holder:Hide(); art.arrow:Hide() end
    return false
  end
  if not art then
    art = {}
    art.holder = dd:CreateTexture(nil, "BACKGROUND", nil, 2)
    art.holder:SetAtlas(Skin.ART.dropdown.holder)
    art.holder:SetPoint("TOPLEFT", dd, "TOPLEFT", -8, 7)
    art.holder:SetPoint("BOTTOMRIGHT", dd, "BOTTOMRIGHT", 8, -9)
    art.arrow = dd:CreateTexture(nil, "OVERLAY", nil, 1)
    art.arrow:SetPoint("RIGHT", dd, "RIGHT", 1, -3)
    dd.skinDropdown = art
  end
  local a = Skin.ART.dropdown.arrow
  local atlas = (not enabled and a .. "-disabled") or (state == "pressed" and a .. "-pressed")
    or (state == "hover" and a .. "-hover") or (open and a .. "-open") or a
  art.arrow:SetAtlas(atlas, true)
  art.holder:Show()
  art.arrow:Show()
  return true
end

-- The slider's bar and thumb (UISliderTemplate) on the Slider frame; returns the thumb texture to use.
function Skin.SliderBar(s, show)
  local art = s.skinSlider
  if not show or not hasNineSlice(Skin.ART.sliderLayout) then
    if art then for _, region in ipairs(art.regions) do region:Hide() end end
    return nil
  end
  if not art then
    art = { regions = {} }
    local holder = CreateFrame("Frame", nil, s)
    holder:SetPoint("LEFT", s, "LEFT", 0, 0)
    holder:SetPoint("RIGHT", s, "RIGHT", 0, 0)
    holder:SetHeight(Skin.SLIDER_HEIGHT)
    holder:SetFrameLevel(math.max(0, (s:GetFrameLevel() or 1) - 1))
    NineSliceUtil.ApplyLayout(holder, NineSliceUtil.GetLayout(Skin.ART.sliderLayout), Skin.ART.sliderKit)
    art.regions[1] = holder
    art.thumb = s:CreateTexture(nil, "OVERLAY")
    art.thumb:SetTexture(Skin.ART.sliderThumb)
    art.thumb:SetSize(Skin.THUMB_SIZE, Skin.THUMB_SIZE)
    s.skinSlider = art
  end
  for _, region in ipairs(art.regions) do region:Show() end
  return art.thumb
end

-- A settings-list item's selection (the game's Settings category list): active, hover or nothing.
function Skin.ListHighlight(item, show, selected, hovered)
  local tex = item.skinList
  if not show or not Skin.HasAtlas(Skin.ART.listActive) then
    if tex then tex:Hide() end
    return false
  end
  if not tex then
    tex = item:CreateTexture(nil, "BACKGROUND", nil, 1)
    tex:SetAllPoints(item)
    item.skinList = tex
  end
  if selected or hovered then
    tex:SetAtlas(selected and Skin.ART.listActive or Skin.ART.listHover)
    tex:Show()
  else
    tex:Hide()
  end
  return true
end
