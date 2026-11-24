-- Beacons on nameplates (docs/04-UI-UX.md §4.2b, docs/24-FEATURE-PROFESSIONS.md §Deri yüzülebilir ceset,
-- ADR-065): a soft glow with a glyph in the middle and a few twinkling sparks, hung under a unit's
-- nameplate so it sits on the unit itself (the skinnable corpse mark). As with UI.NameplateMarkers only
-- CraftBuddy's own frame goes on the nameplate; the nameplate is only read (parent and anchor), so it works
-- with Blizzard's nameplates and with nameplate addons alike.
--
--   ns.UI.NameplateBeacons:Set("nameplate3", { icon = "pelt", token = "skin.ready", glow = "skin.glow" })
--   ns.UI.NameplateBeacons:Set("nameplate3", { icon = "pelt", token = "skin.low", glow = "skin.low", calm = true })
--   ns.UI.NameplateBeacons:Set("softinteract", spec, plate)  -- on a nameplate found another way (by the unit's GUID)
--   ns.UI.NameplateBeacons:Set("nameplate3", { file = 131035, hidePlate = true, token = "skin.ready", glow = "skin.glow" })
--   cursor: the cursor the game shows over the unit now, drawn as it is (what the game's soft target icon shows: grey
--   from afar, coloured in reach), else file: a game texture drawn as it is, else the icon (Theme.size.beaconFile);
--   glowless: no glow, no sparks (the grey hide from afar stays as the game draws it);
--   hidePlate: the nameplate's own unit frame is see-through while the beacon is on it, and the beacon sits where the
--   game's soft target icon sits (user request 2026-11-22: "keep the coloured hide on top, lose the nameplate and the
--   mark under it"). Only Blizzard's unit frame (plate.UnitFrame) and only its alpha, put back when the beacon goes
--   (and before a fight, by the caller); a nameplate addon's own frames are left alone.
--   scale: the whole beacon this many times (an ore vein's, Conveniences/Glows.lua); strong: a second, wider halo
--   under the glow and a brighter breath, for a big object the game already brightens
--                                                          -- false when the unit has no nameplate
--   ns.UI.NameplateBeacons:Clear("nameplate3")   :ClearAll()   :Get(unit)   :Count()
--
--        ✦
--      ░░▒▒░░        the glow breathes (Theme.motion.beaconPulse), one spark at a time shines and fades
--   ✦ ░▒[hide]▒░     (beaconTwinkle); a calm beacon (the player cannot use it yet) is dim and still, and
--      ░░▒▒░░  ✦     so is every beacon while motion is reduced
--
-- AnimationGroups do the motion, so nothing runs per frame. The beacon ignores the nameplate's alpha
-- (far nameplates fade) but follows its scale, sits just below the nameplate's own level so its name
-- stays readable, and takes no mouse.
local ADDON_NAME, ns = ...

local Theme, Widgets, Util, Compat = ns.UI.Theme, ns.UI.Widgets, ns.Util, ns.Compat
local pairs, ipairs, pcall, type, tostring = pairs, ipairs, pcall, type, tostring
local math_max, math_floor, table_remove = math.max, math.floor, table.remove

local Beacons = {}
ns.UI.NameplateBeacons = Beacons

-- Where the sparks sit around the glyph (shares of Theme.size.beaconSparkReach, y up), their size (share of
-- beaconSpark) and when each first shines (share of beaconTwinkle): never two at once, never in step.
Beacons.SPARKS = {
  { x = -1, y = 0.5, size = 1, delay = 0 },
  { x = 1, y = 0.7, size = 0.75, delay = 0.9 },
  { x = 0.8, y = -0.65, size = 0.9, delay = 1.8 },
}
-- The glow's alpha: breathing between low and high; still at rest (reduced motion) or calm.
Beacons.GLOW = { low = 0.4, high = 0.85, rest = 0.65, calm = 0.3 }
Beacons.STRONG = { low = 0.7, high = 1, rest = 0.9, halo = 0.55, haloSize = 2 } -- a strong beacon: its glow, its halo
Beacons.GLYPH_CALM = Theme.alpha.locked -- a calm beacon's hide
Beacons.SPARK_REST = 0.7 -- a spark while motion is reduced
-- Where the game puts its soft target icon on a nameplate (Blizzard_NamePlates.xml SoftTargetFrame: 24 px, its bottom
-- 8 px below the nameplate's top); Platynator puts its own the same way. A beacon on top centres on that spot, so its
-- bigger copy covers whichever icon is drawn there (user report 2026-11-22: two hides with Platynator).
Beacons.GAME_ICON = { size = 24, sink = 8 }
Beacons.ON_TOP_LEVELS = 10 -- frame levels above the nameplate for a beacon on top

local active = {} -- unit -> beacon
local pool = {}

local function round(n) return math_floor(n + 0.5) end

local function animate(region)
  return region.CreateAnimationGroup and region:CreateAnimationGroup() or false
end

local function alpha(group, from, to, duration, order, delay, smoothing)
  local a = group:CreateAnimation("Alpha")
  a:SetFromAlpha(from)
  a:SetToAlpha(to)
  a:SetDuration(duration)
  a:SetOrder(order)
  if delay then a:SetStartDelay(delay) end
  if smoothing then a:SetSmoothing(smoothing) end
  return a
end

-- The glow breathes in and out.
local function pulse(glow, strong)
  local group = animate(glow)
  if not group then return false end
  local G = strong and Beacons.STRONG or Beacons.GLOW
  alpha(group, G.low, G.high, Theme.motion.beaconPulse, 1, nil, "IN_OUT")
  group:SetLooping("BOUNCE")
  return group
end

-- A spark waits its turn, grows in as it shines, fades, then rests as long as it shone.
local function twinkle(spark, delay)
  local group = animate(spark)
  if not group then return false end
  local t = Theme.motion.beaconTwinkle
  alpha(group, 0, 1, t * 0.4, 1, delay, "OUT")
  local grow = group:CreateAnimation("Scale")
  grow:SetScaleFrom(0.4, 0.4)
  grow:SetScaleTo(1, 1)
  grow:SetDuration(t * 0.4)
  grow:SetOrder(1)
  grow:SetStartDelay(delay)
  alpha(group, 1, 0, t * 0.6, 2, nil, "IN")
  alpha(group, 0, 0, t, 3)
  group:SetLooping("REPEAT")
  return group
end

local function newBeacon()
  local size = Theme.size
  local b = CreateFrame("Frame", nil, UIParent)
  b:EnableMouse(false)
  b:SetSize(size.beaconGlow, size.beaconGlow)
  b.glow = b:CreateTexture(nil, "ARTWORK")
  b.glow:SetTexture(Theme.texture("glow"))
  b.glow:SetBlendMode("ADD")
  b.glow:SetAllPoints(b)
  b.halo = b:CreateTexture(nil, "BORDER")
  b.halo:SetTexture(Theme.texture("glow"))
  b.halo:SetBlendMode("ADD")
  b.halo:SetSize(size.beaconGlow * Beacons.STRONG.haloSize, size.beaconGlow * Beacons.STRONG.haloSize)
  b.halo:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.halo:Hide()
  b.shadow = b:CreateTexture(nil, "OVERLAY", nil, 0)
  b.shadow:SetSize(size.beaconGlyph, size.beaconGlyph)
  b.shadow:SetPoint("CENTER", b, "CENTER", 1, -1)
  b.glyph = b:CreateTexture(nil, "OVERLAY", nil, 1)
  b.glyph:SetSize(size.beaconGlyph, size.beaconGlyph)
  b.glyph:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.sparks = {}
  for i, s in ipairs(Beacons.SPARKS) do
    local spark = b:CreateTexture(nil, "OVERLAY", nil, 2)
    spark:SetTexture(Theme.texture("spark"))
    spark:SetBlendMode("ADD")
    local px = math_max(1, round(size.beaconSpark * s.size))
    spark:SetSize(px, px)
    spark:SetPoint("CENTER", b, "CENTER", round(s.x * size.beaconSparkReach), round(s.y * size.beaconSparkReach))
    spark:SetAlpha(0)
    b.sparks[i] = spark
  end
  return b
end

-- Starts or stops the motion to match the beacon and the motion setting; still regions get their rest alpha.
local function setMotion(b, moving)
  if moving then
    if b.pulse == nil or b.pulseStrong ~= b.strong then
      if b.pulse then b.pulse:Stop() end
      b.pulse, b.pulseStrong = pulse(b.glow, b.strong), b.strong
    end
    if b.twinkles == nil then
      b.twinkles = {}
      for i, spark in ipairs(b.sparks) do
        b.twinkles[i] = twinkle(spark, Beacons.SPARKS[i].delay * Theme.motion.beaconTwinkle)
      end
    end
  end
  moving = moving and b.pulse ~= false
  if b.pulse then
    if moving then b.pulse:Play() else b.pulse:Stop() end
  end
  for i, spark in ipairs(b.sparks) do
    local group = b.twinkles and b.twinkles[i]
    if group then
      if moving then group:Play() else group:Stop() end
    end
    spark:SetAlpha((moving or b.calm) and 0 or Beacons.SPARK_REST)
    spark:SetShown(not b.calm)
  end
  local G = b.strong and Beacons.STRONG or Beacons.GLOW
  b.glow:SetAlpha(b.calm and Beacons.GLOW.calm or (moving and G.low or G.rest))
  b.moving = moving
end

local function paint(b, spec, unit)
  b.calm = spec.calm == true
  b.strong = spec.strong == true and not b.calm
  b:SetScale(spec.scale or 1)
  b.halo:SetShown(b.strong)
  Widgets.Paint(b.halo, spec.glow or spec.token or "accent", Beacons.STRONG.halo)
  b.icon, b.file = spec.icon, spec.file
  local game = spec.cursor or spec.file -- a game texture, drawn as it is
  local glyphSize = game and Theme.size.beaconFile or Theme.size.beaconGlyph
  b.cursor = spec.cursor and Compat.SetCursorTexture(b.glyph, unit) or false
  b.glyph:SetSize(glyphSize, glyphSize) -- after the cursor: an atlas may bring its own size
  b.shadow:SetSize(glyphSize, glyphSize)
  if b.cursor then
    Widgets.Unpaint(b.glyph)
  elseif spec.file then
    b.glyph:SetTexture(spec.file)
    Widgets.Unpaint(b.glyph)
  else
    b.glyph:SetTexture(Theme.texture(spec.icon or "spark"))
    Widgets.Paint(b.glyph, spec.token or "accent")
  end
  b.shadow:SetTexture(Theme.texture(spec.icon or "spark"))
  b.shadow:SetShown(not game)
  Widgets.Paint(b.shadow, "beacon.shadow")
  Widgets.Paint(b.glow, spec.glow or spec.token or "accent")
  for _, spark in ipairs(b.sparks) do Widgets.Paint(spark, spec.token or "accent") end
  b.glyph:SetAlpha((b.calm and not game) and Beacons.GLYPH_CALM or 1)
  b.shadow:SetAlpha(b.calm and Beacons.GLYPH_CALM or 1)
  setMotion(b, not b.calm and Theme.motion.enabled)
  b.glowless = spec.glowless == true
  b.glow:SetShown(not b.glowless)
  if b.glowless then
    b.halo:Hide()
    for _, spark in ipairs(b.sparks) do spark:Hide() end
  end
end

-- The nameplate's own unit frame back as it was.
local function showPlate(b)
  if b.hidden then Compat.ShowPlateUnitFrame(b.hidden, b.hiddenAlpha) end
  b.hidden, b.hiddenAlpha = nil, nil
end

-- The nameplate's own unit frame see-through (again: the game may have shown it since).
local function hidePlate(b, plate)
  local uf, before = Compat.HidePlateUnitFrame(plate)
  if uf and b.hidden ~= uf then
    showPlate(b)
    b.hidden, b.hiddenAlpha = uf, before
  end
end

-- Hangs the beacon under the nameplate (or, over a see-through one, where the game's soft target icon sits), one
-- level below it (FrameLevel can be secret: then the default).
local function attach(b, plate, onTop)
  b:SetParent(plate)
  b:ClearAllPoints()
  if onTop then
    b:SetPoint("CENTER", plate, "TOP", 0, Beacons.GAME_ICON.size / 2 - Beacons.GAME_ICON.sink)
  else
    b:SetPoint("CENTER", plate, "CENTER", 0, -Theme.size.beaconDrop)
  end
  if b.SetIgnoreParentAlpha then b:SetIgnoreParentAlpha(true) end
  -- on top: over the nameplate and what a nameplate addon hangs on it (the icon there shows the same, smaller); else
  -- just below the nameplate, so its name stays readable
  local ok, level = pcall(plate.GetFrameLevel, plate)
  if ok and type(level) == "number" and not Compat.IsSecret(level) then
    b:SetFrameLevel(onTop and level + Beacons.ON_TOP_LEVELS or math_max(level - 1, 0))
  end
end

-- On top: when a nameplate addon already shows the cursor's icon there (Platynator), only the glow goes behind that
-- icon and CraftBuddy's own hide stays hidden; with no icon there, CraftBuddy's bigger hide shows where the game's sits
-- (user request 2026-11-22: "if Platynator's icon shows, hide ours; if not, show it"). Looked at on every update: the
-- addon shows its icon only for the corpse in front.
local function place(b, plate, unit)
  local other = Compat.FindPlateCursorIcon(plate, unit, b) or false
  if other ~= b.other then
    b.other = other
    b:ClearAllPoints()
    local ok, level = pcall(plate.GetFrameLevel, plate)
    if not (ok and type(level) == "number" and not Compat.IsSecret(level)) then level = nil end
    if other then
      b:SetPoint("CENTER", other, "CENTER", 0, 0)
      if level then b:SetFrameLevel(math_max(level - 1, 0)) end -- the glow behind their icon
    else
      b:SetPoint("CENTER", plate, "TOP", 0, Beacons.GAME_ICON.size / 2 - Beacons.GAME_ICON.sink)
      if level then b:SetFrameLevel(level + Beacons.ON_TOP_LEVELS) end
    end
  end
  b.glyph:SetShown(not other)
end

-- Puts (or updates) the beacon of a unit; false when the unit has no nameplate we may use.
function Beacons:Set(unit, spec, plate)
  plate = plate or Compat.GetNamePlate(unit)
  if not plate then
    self:Clear(unit)
    return false
  end
  local b = active[unit]
  local fresh = b == nil
  if fresh then
    b = table_remove(pool) or newBeacon()
    active[unit] = b
  end
  local key = (spec.icon or "") .. "|" .. (spec.token or "") .. "|" .. (spec.glow or "") .. "|"
    .. tostring(spec.calm == true) .. "|" .. tostring(Theme.motion.enabled) .. "|" .. tostring(spec.scale or 1) .. "|"
    .. tostring(spec.strong == true) .. "|" .. tostring(spec.file or "") .. "|" .. tostring(spec.glowless == true)
    .. "|" .. tostring(spec.cursor and Compat.UnitCursorTexture(unit) or "")
  local onTop = spec.hidePlate == true
  local ok = Util.SafeCallAs("nameplates:beacon", function()
    if b.plate ~= plate or b.onTop ~= onTop then
      if b.plate ~= plate then showPlate(b) end
      attach(b, plate, onTop)
      b.plate, b.onTop, b.other = plate, onTop, nil
      fresh = true
    end
    if onTop then hidePlate(b, plate) else showPlate(b) end
    if b.key ~= key then
      paint(b, spec, unit)
      b.key = key
    end
    if onTop then place(b, plate, unit) else b.glyph:Show() end
    b:Show()
    if fresh then Widgets.FadeIn(b, Theme.motion.page) end
  end)
  if not ok then
    self:Clear(unit)
    return false
  end
  return true
end

function Beacons:Clear(unit)
  local b = active[unit]
  if not b then return end
  active[unit] = nil
  if b.moving then setMotion(b, false) end
  showPlate(b)
  b:Hide()
  b:ClearAllPoints()
  b:SetParent(UIParent)
  b.plate, b.key, b.onTop, b.other = nil, nil, nil, nil
  b.glyph:Show()
  pool[#pool + 1] = b
end

function Beacons:ClearAll()
  for unit in pairs(active) do self:Clear(unit) end
end

-- The beacon of a unit, nil without one (tests, /craftbuddy debug skinning).
function Beacons:Get(unit)
  return active[unit]
end

function Beacons:Count()
  local n = 0
  for _ in pairs(active) do n = n + 1 end
  return n
end
