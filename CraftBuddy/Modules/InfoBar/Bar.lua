-- The Info Bar on the screen (docs/16-FEATURE-INFOBAR.md §Çubuk): one row of elements, each a
-- glyph and a value, on a window-coloured panel that the player drags (UI.Movable, kept in
-- modules.InfoBar.place) and locks.
--
--   [⌖ 28.7, 70.6] [◎ 2g 2s] [⛨ 87%] [▮ 158 ms] [◔ 281 fps]
--
-- Values follow events (gold, durability, bags, position) and one 1 s ticker that only runs while
-- latency, FPS or the clock is shown; a value is written only when it changed. While the bar is
-- hidden nothing listens and nothing ticks. Hover shows details in CraftBuddyTooltip, a left click on
-- gold or bags opens the bags and on durability the character panel (out of combat), a right
-- click opens a small menu.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, pairs, tonumber, math_floor = ipairs, pairs, tonumber, math.floor

local InfoBar = ns.Modules.InfoBar
local Logic = InfoBar.Logic

local Bar = {}
InfoBar.Bar = Bar

local NAME = "CraftBuddyInfoBar"
local OWNER = "InfoBar.Bar" -- listeners and the ticker while shown
Bar.TICK = 1
Bar.DEFAULT_PLACE = { point = "TOP", relPoint = "TOP", x = 0, y = -4 }
UI.Movable:Declare("modules.InfoBar.place", { labelKey = "MODULE_INFOBAR_TITLE", icon = "bars", default = Bar.DEFAULT_PLACE, size = { 300, 24 } })

local LEVEL_TOKENS = { normal = "text.primary", warning = "warning", danger = "danger" }

local bar -- the frame, built the first time it shows
local live = false
local ticker
local sessionMoney -- gold when the bar first showed this session

local function M() return InfoBar.Module end
local function db() return InfoBar.Module.db end

---------------------------------------------------------------------------
-- Elements: what each one reads, shows and does
--   read() -> text, colour token     tooltip() -> lines     click() (left button)
---------------------------------------------------------------------------

local function hint(key)
  return { L[key], "text.muted" }
end

local ELEMENTS = {}

ELEMENTS.coords = {
  icon = "compass",
  read = function()
    local pos = ns.Services.Position:Get()
    if not (pos and pos.live and pos.x) then return L.INFOBAR_NONE, "text.muted" end
    return Util.FormatCoords(pos.x, pos.y), "text.primary"
  end,
  tooltip = function()
    local zone, sub = Compat.GetZoneNames()
    local lines = { { L.INFOBAR_ELEMENT_COORDS, "text.primary" } }
    if zone then lines[#lines + 1] = { sub and (zone .. L.LIST_SEPARATOR .. sub) or zone, "text.secondary" } end
    local pos = ns.Services.Position:Get()
    if not (pos and pos.live) then lines[#lines + 1] = { L.INFOBAR_NO_POSITION, "text.secondary" } end
    return lines
  end,
}

-- Gold with two decimals and the gold coin: "3,02" for 3 g 2 s (user request).
local function moneyText(copper)
  return Logic.GoldText(copper, L.DECIMAL_SEPARATOR) .. Compat.COIN_ICONS.gold
end

ELEMENTS.money = {
  icon = "coin",
  read = function()
    local copper = Compat.GetMoney()
    if not copper then return L.INFOBAR_NONE, "text.muted" end
    return moneyText(copper), "text.primary"
  end,
  tooltip = function()
    local lines = { { L.INFOBAR_ELEMENT_MONEY, "text.primary" } }
    local copper = Compat.GetMoney()
    if copper and sessionMoney then
      local diff = copper - sessionMoney
      local key = diff > 0 and "INFOBAR_SESSION_UP" or diff < 0 and "INFOBAR_SESSION_DOWN" or "INFOBAR_SESSION_SAME"
      lines[#lines + 1] = { L:F(key, { money = moneyText(diff < 0 and -diff or diff) }), "text.secondary" }
    end
    lines[#lines + 1] = hint("INFOBAR_HINT_BAGS")
    return lines
  end,
  click = function() Compat.ToggleBags() end,
}

ELEMENTS.durability = {
  icon = "armor",
  read = function()
    local d = Logic.Durability(Compat.GetDurabilitySlots())
    if not d then return L.INFOBAR_NONE, "text.muted" end
    local value = db().durabilityMode == "lowest" and d.lowest or d.percent
    return L:F("INFOBAR_PERCENT", { value = value }), LEVEL_TOKENS[Logic.Level("durability", d.lowest)]
  end,
  tooltip = function()
    local lines = { { L.INFOBAR_ELEMENT_DURABILITY, "text.primary" } }
    local d = Logic.Durability(Compat.GetDurabilitySlots())
    if d then
      lines[#lines + 1] = { L:F("INFOBAR_DURABILITY_SUMMARY", { overall = d.percent, lowest = d.lowest }), "text.secondary" }
      for _, w in ipairs(d.weak) do
        lines[#lines + 1] = { Compat.GetEquippedItemName(w.slot) or L:F("INFOBAR_SLOT", { slot = w.slot }), "text.secondary",
          right = L:F("INFOBAR_PERCENT", { value = w.percent }), rightToken = LEVEL_TOKENS[Logic.Level("durability", w.percent)] }
      end
    end
    lines[#lines + 1] = hint("INFOBAR_HINT_CHARACTER")
    return lines
  end,
  click = function() Compat.ToggleCharacter() end,
}

ELEMENTS.bags = {
  icon = "bag",
  read = function()
    local free, total = Compat.GetBagSpace()
    if not free then return L.INFOBAR_NONE, "text.muted" end
    local token = free == 0 and "danger" or (free < 5 and "warning" or "text.primary")
    return L:F("INFOBAR_BAGS", { free = free, total = total }), token
  end,
  tooltip = function()
    local free, total = Compat.GetBagSpace()
    local lines = { { L.INFOBAR_ELEMENT_BAGS, "text.primary" } }
    if free then lines[#lines + 1] = { L:F("INFOBAR_BAGS_DETAIL", { free = free, total = total }), "text.secondary" } end
    lines[#lines + 1] = hint("INFOBAR_HINT_BAGS")
    return lines
  end,
  click = function() Compat.ToggleBags() end,
}

ELEMENTS.latency = {
  icon = "signal", ticks = true,
  read = function()
    local ms = Logic.Latency(Compat.GetLatency())
    if not ms then return L.INFOBAR_NONE, "text.muted" end
    return L:F("INFOBAR_MS", { value = ms }), LEVEL_TOKENS[Logic.Level("latency", ms)]
  end,
  tooltip = function()
    local home, world = Compat.GetLatency()
    local unknown = L.INFOBAR_NONE
    return {
      { L.INFOBAR_ELEMENT_LATENCY, "text.primary" },
      { L:F("INFOBAR_LATENCY_DETAIL", { home = home or unknown, world = world or unknown }), "text.secondary" },
    }
  end,
}

ELEMENTS.fps = {
  icon = "gauge", ticks = true,
  read = function()
    local fps = Compat.GetFramerate()
    if not fps then return L.INFOBAR_NONE, "text.muted" end
    fps = math_floor(fps + 0.5)
    return L:F("INFOBAR_FPS", { value = fps }), LEVEL_TOKENS[Logic.Level("fps", fps)]
  end,
  tooltip = function() return { { L.INFOBAR_ELEMENT_FPS, "text.primary" } } end,
}

local function clockText(h, m)
  return Logic.FormatClock(h, m, db().clock24 ~= false, L.INFOBAR_AM, L.INFOBAR_PM)
end

ELEMENTS.clock = {
  icon = "clock", ticks = true,
  read = function()
    local text = Logic.ClockPick(db().clockShow, clockText(Compat.GetLocalTime()), clockText(Compat.GetRealmTime()),
      L.LIST_SEPARATOR)
    if not text then return L.INFOBAR_NONE, "text.muted" end
    return text, "text.primary"
  end,
  tooltip = function()
    local lines = { { L.INFOBAR_ELEMENT_CLOCK, "text.primary" } }
    local realm = clockText(Compat.GetRealmTime())
    if realm then lines[#lines + 1] = { L:F("INFOBAR_REALM_TIME", { time = realm }), "text.secondary" } end
    return lines
  end,
}
-- "2 h 15 m", "12 m", "0:45": a duration in the language's units.
local function durationText(seconds)
  local h, m, s = Logic.SplitDuration(seconds)
  if h > 0 then return L:F("INFOBAR_DURATION_HM", { h = h, m = m }) end
  if m > 0 then return L:F("INFOBAR_DURATION_M", { m = m }) end
  return L:F("INFOBAR_DURATION_S", { s = s })
end

-- Experience this session (P14-4): gained XP and the reading it was last counted from.
local xpSession = { gained = 0, since = nil, last = nil }

local function countXp(leveled)
  local cur, max = Compat.GetXP()
  if not cur then return end
  if xpSession.last then xpSession.gained = xpSession.gained + Logic.XpGain(xpSession.last, cur, leveled) end
  xpSession.last = { cur = cur, max = max }
  xpSession.since = xpSession.since or GetTime()
end

local function xpRate()
  return Logic.XpRate(xpSession.gained, xpSession.since and (GetTime() - xpSession.since))
end

ELEMENTS.xp = {
  icon = "star",
  read = function()
    local cur, max, rested = Compat.GetXP()
    if not cur then return L.INFOBAR_XP_MAX, "text.muted" end
    if db().xpMode == "level" then
      local left = Logic.TimeToLevel(cur, max, xpRate())
      if left then return durationText(left), "text.primary" end
    end
    local percent = L:F("INFOBAR_PERCENT", { value = Logic.XpPercent(cur, max) })
    if rested and rested > 0 then
      return L:F("INFOBAR_XP_RESTED", { percent = percent, rested = L:F("INFOBAR_PERCENT", { value = Logic.XpPercent(rested, max) }) }),
        "text.primary"
    end
    return percent, "text.primary"
  end,
  tooltip = function()
    local lines = { { L.INFOBAR_ELEMENT_XP, "text.primary" } }
    local cur, max, rested = Compat.GetXP()
    if not cur then
      lines[#lines + 1] = { L.INFOBAR_XP_MAX_DETAIL, "text.secondary" }
      return lines
    end
    lines[#lines + 1] = { L:F("INFOBAR_XP_DETAIL", { cur = Util.FormatNumber(cur), max = Util.FormatNumber(max),
      percent = L:F("INFOBAR_PERCENT", { value = Logic.XpPercent(cur, max) }) }), "text.secondary" }
    if rested and rested > 0 then
      lines[#lines + 1] = { L:F("INFOBAR_XP_RESTED_DETAIL", { rested = Util.FormatNumber(rested) }), "text.secondary" }
    end
    local rate = xpRate()
    if rate then
      lines[#lines + 1] = { L:F("INFOBAR_XP_RATE", { rate = Util.FormatNumber(rate) }), "text.secondary" }
      lines[#lines + 1] = { L:F("INFOBAR_XP_TO_LEVEL", { time = durationText(Logic.TimeToLevel(cur, max, rate)) }), "text.secondary" }
    else
      lines[#lines + 1] = { L.INFOBAR_XP_NO_RATE, "text.muted" }
    end
    return lines
  end,
}

local function supplyOf()
  local class = ns.Services.Player:GetClass()
  return class and Logic.SUPPLIES[class]
end

-- count, itemID (nil for projectiles) of the class's supply; nil when the class keeps none.
local function supplyCount(supply)
  if supply.projectiles then return Compat.CountProjectiles(), nil end
  local counts = {}
  for _, id in ipairs(supply.items) do counts[id] = Compat.GetItemCount(id) end
  local id = Logic.SupplyItem(supply, counts)
  return counts[id] or 0, id, counts
end

ELEMENTS.supply = {
  icon = "flask",
  read = function()
    local supply = supplyOf()
    if not supply then return L.INFOBAR_NONE, "text.muted" end
    local count = supplyCount(supply)
    return Util.FormatNumber(count), LEVEL_TOKENS[Logic.SupplyLevel(supply, count)]
  end,
  tooltip = function()
    local lines = { { L.INFOBAR_ELEMENT_SUPPLY, "text.primary" } }
    local supply = supplyOf()
    if not supply then
      lines[#lines + 1] = { L.INFOBAR_SUPPLY_NONE, "text.secondary" }
    elseif supply.projectiles then
      lines[#lines + 1] = { L:F("INFOBAR_SUPPLY_AMMO", { count = Util.FormatNumber(Compat.CountProjectiles()) }), "text.secondary" }
    else
      local _, _, counts = supplyCount(supply)
      for _, id in ipairs(supply.items) do
        lines[#lines + 1] = { Compat.GetItemName(id) or L:F("INFOBAR_ITEM", { id = id }), "text.secondary",
          right = Util.FormatNumber(counts[id] or 0), rightToken = LEVEL_TOKENS[Logic.SupplyLevel(supply, counts[id] or 0)] }
      end
    end
    lines[#lines + 1] = hint("INFOBAR_HINT_BAGS")
    return lines
  end,
  click = function() Compat.ToggleBags() end,
}

Bar.HEARTHSTONE = 6948

ELEMENTS.hearth = {
  icon = "home", ticks = true,
  read = function()
    local left = Compat.GetItemCooldownLeft(Bar.HEARTHSTONE)
    if not left then return L.INFOBAR_NONE, "text.muted" end
    if left <= 0 then return L.INFOBAR_HEARTH_READY, "success" end
    return durationText(left), "text.secondary"
  end,
  tooltip = function()
    local lines = { { Compat.GetItemName(Bar.HEARTHSTONE) or L.INFOBAR_ELEMENT_HEARTH, "text.primary" } }
    local place = Compat.GetBindLocation()
    if place then lines[#lines + 1] = { L:F("INFOBAR_HEARTH_BOUND", { place = place }), "text.secondary" } end
    return lines
  end,
}

-- The profession with the highest skill (C5-4): "Tailoring 142/150", in the warning colour at a rank's cap.
local function mainProfession()
  local best
  for _, p in ipairs(ns.Services.Player:GetProfessions()) do
    if p.key ~= "FISHING" and p.key ~= "COOKING" and p.key ~= "FIRST_AID" and (not best or (p.rank or 0) > (best.rank or 0)) then
      best = p
    end
  end
  return best or ns.Services.Player:GetProfessions()[1]
end

ELEMENTS.profession = {
  icon = "hammer",
  read = function()
    local p = mainProfession()
    if not p then return L.INFOBAR_NONE, "text.muted" end
    local atCap = p.rank and p.max and p.rank >= p.max and p.max < 300
    return L:F("INFOBAR_PROFESSION", { name = L:Term("PROF_" .. p.key), rank = p.rank or 0, max = p.max or 300 }),
      atCap and "warning" or "text.primary"
  end,
  tooltip = function()
    local lines = { { L.INFOBAR_ELEMENT_PROFESSION, "text.primary" } }
    for _, p in ipairs(ns.Services.Player:GetProfessions()) do
      local atCap = p.rank and p.max and p.rank >= p.max and p.max < 300
      lines[#lines + 1] = { L:Term("PROF_" .. p.key), "text.secondary", right = (p.rank or 0) .. " / " .. (p.max or 300),
        rightToken = atCap and "warning" or "text.primary" }
    end
    lines[#lines + 1] = hint("INFOBAR_HINT_PROFESSION")
    return lines
  end,
  click = function()
    local p = mainProfession()
    UI.MainFrame:Open(p and ("Prof:" .. p.key) or nil)
  end,
}

-- The next recipe cooldown of this character (C5-4): its name and the time left, or Ready.
local function nextCooldown()
  local me = ns.Services.Characters:Me()
  local best
  for spell, cd in pairs(me and me.cooldowns or {}) do
    if type(cd) == "table" and cd.ready and (not best or cd.ready < best.ready) then best = { spell = spell, ready = cd.ready, name = cd.name } end
  end
  return best
end

ELEMENTS.cooldown = {
  icon = "clock", ticks = true,
  read = function()
    local cd = nextCooldown()
    if not cd then return L.INFOBAR_NONE, "text.muted" end
    local left = cd.ready - time()
    if left <= 0 then return L:F("INFOBAR_COOLDOWN_READY", { name = cd.name or "?" }), "success" end
    return durationText(left), "text.secondary"
  end,
  tooltip = function()
    local lines = { { L.INFOBAR_ELEMENT_COOLDOWN, "text.primary" } }
    local me = ns.Services.Characters:Me()
    for spell, cd in pairs(me and me.cooldowns or {}) do
      local left = (cd.ready or 0) - time()
      lines[#lines + 1] = { cd.name or Compat.GetSpellName(spell) or "?", "text.secondary",
        right = left <= 0 and L.INFOBAR_HEARTH_READY or durationText(left), rightToken = left <= 0 and "success" or "text.primary" }
    end
    if #lines == 1 then lines[#lines + 1] = { L.INFOBAR_COOLDOWN_NONE, "text.muted" } end
    lines[#lines + 1] = hint("INFOBAR_HINT_CHARACTERS")
    return lines
  end,
  click = function() UI.MainFrame:Open("Characters") end,
}

-- Your layer (docs/27-FEATURE-LAYERS.md): read from the NPCs around you by Services/Layers while this element shows.
local function layerText(map, id)
  local n = ns.Services.Layers:Number(map, id)
  return n and L:F("LAYERS_LAYER", { n = n }) or L.LAYERS_LAYER_UNKNOWN
end

ELEMENTS.layer = {
  icon = "layers",
  read = function()
    local here = ns.Services.Layers:Get()
    if not here then return L.INFOBAR_NONE, "text.muted" end
    return layerText(here.map, here.id), "text.primary"
  end,
  tooltip = function()
    local Layers = ns.Services.Layers
    local lines = { { L.INFOBAR_ELEMENT_LAYER, "text.primary" } }
    local here = Layers:Get()
    if here then
      lines[#lines + 1] = { L:F("INFOBAR_LAYER_DETAIL", { zone = Compat.GetMapName(here.map) or "?", id = here.id,
        count = #Layers:Known(here.map) }), "text.secondary" }
    else
      lines[#lines + 1] = { L.INFOBAR_LAYER_UNKNOWN, "text.secondary" }
    end
    for _, p in ipairs(Layers:GetPeers()) do
      local same = here and p.map == here.map
      lines[#lines + 1] = { (p.invite and Compat.ShortName(p.invite)) or p.name, "text.secondary",
        right = (p.id and p.id > 0) and (same and layerText(p.map, p.id) or (p.zone or "?")) or L.INFOBAR_NONE,
        rightToken = same and p.id == here.id and "success" or "text.primary" }
    end
    lines[#lines + 1] = hint("INFOBAR_HINT_LAYERS")
    return lines
  end,
  click = function() UI.MainFrame:Open("Layers") end,
}

Bar.ELEMENTS = ELEMENTS

-- An element's text and colour token now (the page's preview reads them too).
function Bar.Read(id)
  local ok, text, token = Util.SafeCallAs("infobar:" .. id, ELEMENTS[id].read)
  if not ok or text == nil then return L.INFOBAR_NONE, "text.muted" end
  return text, token or "text.primary"
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------

local function locked()
  return bar ~= nil and bar:IsLocked()
end

local function openMenu(owner)
  if not Compat.has.ContextMenu then return end
  local Menu = UI.QuickMenu
  local isLocked = locked()
  MenuUtil.CreateContextMenu(owner or bar, function(_, root)
    Menu.Styled(root:CreateTitle(L.MODULE_INFOBAR_TITLE))
    Menu.Styled(root:CreateButton(isLocked and L.NAV_UNLOCK or L.NAV_LOCK, function() bar:SetLocked(not isLocked) end))
    Menu.Styled(root:CreateButton(L.INFOBAR_MENU_SETTINGS, function() UI.MainFrame:Open("InfoBar") end))
    Menu.Styled(root:CreateButton(L.INFOBAR_MENU_HIDE, function() ns.DB:Set(M().PATH .. "bar.enabled", false) end))
  end)
end

-- The hover lines of an element, with the mouse hints last.
local function tooltipLines(el)
  local ok, lines = Util.SafeCallAs("infobar:tooltip", ELEMENTS[el.id].tooltip)
  lines = ok and lines or {}
  lines[#lines + 1] = { locked() and L.NAV_HINT_LOCKED or L.NAV_HINT, "text.muted" }
  return lines
end

local function newElement(id)
  local size = Theme.size
  local el = CreateFrame("Button", nil, bar)
  el.id = id
  el:SetHeight(size.infoBarHeight)
  el:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  el.icon = el:CreateTexture(nil, "ARTWORK")
  el.icon:SetTexture(Theme.texture(ELEMENTS[id].icon))
  el.icon:SetSize(size.infoBarIcon, size.infoBarIcon)
  el.icon:SetPoint("LEFT", el, "LEFT", 0, 0)
  Widgets.Paint(el.icon, "text.secondary")
  el.value = el:CreateFontString(nil, "OVERLAY")
  el.value:SetFontObject(bar.outlined and Theme.outlinedFont("numeric") or Theme.font("numeric"))
  el.value:SetJustifyH("LEFT")
  el.value:SetWordWrap(false)
  el.value:SetPoint("LEFT", el.icon, "RIGHT", Theme.space[1], 0)
  el:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      Util.SafeCallAs("infobar:menu", openMenu, self)
    elseif ELEMENTS[self.id].click then
      Util.SafeCallAs("infobar:click", ELEMENTS[self.id].click)
    end
  end)
  UI.Tooltip:Attach(el, tooltipLines, "ANCHOR_BOTTOM")
  bar:AddDragHandle(el)
  return el
end

-- The thin line in the middle of the gap after the i-th element (settings bar.dividers, user request), made once.
Bar.DIVIDER_ALPHA = 0.8 -- text.muted at this: seen on the window colour and on the game world alike

local function divider(i)
  bar.dividers = bar.dividers or {}
  local d = bar.dividers[i]
  if d then return d end
  d = bar:CreateTexture(nil, "ARTWORK")
  d:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(d, "text.muted", Bar.DIVIDER_ALPHA)
  bar.dividers[i] = d
  return d
end

-- Lays the shown elements out from the left and sizes the bar; with dividers on, a line between every two.
local function layout()
  local pad, gap = Theme.space[2], Theme.space[3]
  local lines = M().db.bar.dividers == true
  local lineWidth = Logic.DividerWidth(M().db.bar.dividerWidth)
  local x = pad
  local shown = 0
  for i, id in ipairs(bar.order) do
    local el = bar.elements[id]
    local width = Theme.size.infoBarIcon + Theme.space[1] + Widgets.TextWidth(el.value)
    el:SetWidth(width)
    el:ClearAllPoints()
    el:SetPoint("LEFT", bar, "LEFT", x, 0)
    x = x + width + gap
    if lines and i < #bar.order then
      local d = divider(i)
      d:ClearAllPoints()
      d:SetPoint("TOP", bar, "TOPLEFT", x - gap / 2, -Theme.space[2])
      d:SetPoint("BOTTOM", bar, "BOTTOMLEFT", x - gap / 2, Theme.space[2])
      d:SetWidth(lineWidth)
      d:Show()
      shown = i
    end
  end
  for i, d in ipairs(bar.dividers or {}) do
    if i > shown then d:Hide() end
  end
  bar:SetWidth(x - gap + pad)
end

-- Reads one element again; true when its text changed (the bar then needs a new layout).
local function update(id)
  local el = bar.elements[id]
  if not (el and el:IsShown()) then return false end
  local text, token = Bar.Read(id)
  if token ~= el.token then
    el.token = token
    Widgets.TextColor(el.value, token)
  end
  if text == el.text then return false end
  el.text = text
  el.value:SetText(text)
  return true
end

local function updateAll()
  if not bar then return end
  for _, id in ipairs(bar.order) do update(id) end
  layout()
end

local function updateOne(id)
  if bar and update(id) then layout() end
end

local function tick()
  local changed = false
  for _, id in ipairs(bar.order) do
    if ELEMENTS[id].ticks and update(id) then changed = true end
  end
  if changed then layout() end
end

local function applyLook()
  local d = db().bar
  bar:SetScale(Logic.ClampScale(d.scale))
  local alpha = (tonumber(d.background) or 85) / 100
  Widgets.SetSurface(bar, alpha > 0 and "bg.window" or nil, alpha > 0 and "border.strong" or nil, alpha)
  local outline = Logic.TextOutline(d.textOutline, d.background)
  bar.outlined = outline
  for _, el in pairs(bar.elements) do
    el.value:SetFontObject(outline and Theme.outlinedFont("numeric") or Theme.font("numeric"))
  end
end

local function build()
  bar = UI.Panel:Create(UIParent, { variant = "window", name = NAME, classic = "tooltip" })
  bar:Hide()
  bar:SetFrameStrata("MEDIUM")
  bar:SetHeight(Theme.size.infoBarHeight)
  UI.Movable:Attach(bar, { key = M().PATH .. "place", default = Bar.DEFAULT_PLACE })
  bar:SetScript("OnMouseUp", function(self, button)
    if button == "RightButton" then Util.SafeCallAs("infobar:menu", openMenu, self) end
  end)
  bar.elements, bar.order = {}, {}
end

---------------------------------------------------------------------------
-- Showing and hiding
---------------------------------------------------------------------------

local function goLive(order)
  local wantsTicker, wantsPosition, wantsLayer = false, false, false
  for _, id in ipairs(order) do
    if ELEMENTS[id].ticks then wantsTicker = true end
    if id == "coords" then wantsPosition = true end
    if id == "layer" then wantsLayer = true end
  end
  if not live then
    live = true
    ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", updateAll, OWNER)
    ns.Events:On("PLAYER_MONEY", function() updateOne("money") end, OWNER)
    ns.Events:On("UPDATE_INVENTORY_DURABILITY", function() updateOne("durability") end, OWNER)
    ns.Events:On("PLAYER_EQUIPMENT_CHANGED", function() updateOne("durability") end, OWNER)
    ns.Events:On("BAG_UPDATE_DELAYED", function()
      updateOne("bags")
      updateOne("supply")
    end, OWNER)
    ns.Events:On("PLAYER_XP_UPDATE", function()
      countXp(false)
      updateOne("xp")
    end, OWNER)
    ns.Events:On("PLAYER_LEVEL_UP", function()
      countXp(true)
      updateOne("xp")
    end, OWNER)
    ns.Events:On("UPDATE_EXHAUSTION", function() updateOne("xp") end, OWNER)
    countXp(false)
  end
  if wantsPosition then
    ns.Bus:Listen("CRAFTBUDDY_POSITION_CHANGED", function() updateOne("coords") end, OWNER)
    ns.Services.Position:Acquire(OWNER)
  else
    ns.Bus:Unlisten("CRAFTBUDDY_POSITION_CHANGED", OWNER)
    ns.Services.Position:Release(OWNER)
  end
  local Layers = ns.Services.Layers
  ns.Bus:Unlisten(Layers.MESSAGE, OWNER) -- a refresh while live must not listen twice
  ns.Bus:Unlisten(Layers.PEERS, OWNER)
  if wantsLayer then
    ns.Bus:Listen(Layers.MESSAGE, function() updateOne("layer") end, OWNER)
    ns.Bus:Listen(Layers.PEERS, function() updateOne("layer") end, OWNER)
    Layers:Acquire(OWNER)
  else
    Layers:Release(OWNER)
  end
  if wantsTicker and not ticker then
    ticker = C_Timer.NewTicker(Bar.TICK, function() Util.SafeCallAs("infobar:tick", tick) end)
  elseif not wantsTicker and ticker then
    ticker:Cancel()
    ticker = nil
  end
end

local function goQuiet()
  if not live then return end
  live = false
  ns.Bus:UnlistenAll(OWNER)
  ns.Events:OffAll(OWNER)
  ns.Services.Position:Release(OWNER)
  ns.Services.Layers:Release(OWNER)
  if ticker then
    ticker:Cancel()
    ticker = nil
  end
end

local function hide()
  goQuiet()
  if not bar then return end
  for _, el in pairs(bar.elements) do
    if UI.Tooltip:IsOwnedBy(el) then UI.Tooltip:Hide() end
  end
  bar:Hide()
end

-- Shows the bar with the elements switched on, or hides it (16 §Çubuk, Logic.Visible).
function Bar:Refresh()
  local m = M()
  local order = m:IsEnabled() and m:ShownElements() or {}
  local visible = Logic.Visible({
    module = m:IsEnabled(), enabled = m.db.bar.enabled == true, safeMode = ns.Integrations:IsSafeMode(),
    hideInCombat = m.db.bar.hideInCombat == true, inCombat = Compat.InCombat(), count = #order,
  })
  if not visible then return hide() end
  if not bar then build() end
  if not sessionMoney then sessionMoney = Compat.GetMoney() end
  local wanted = {}
  for _, id in ipairs(order) do
    wanted[id] = true
    if not bar.elements[id] then bar.elements[id] = newElement(id) end
    bar.elements[id]:Show()
  end
  for id, el in pairs(bar.elements) do
    if not wanted[id] then
      el:Hide()
      el.text = nil
    end
  end
  bar.order = order
  applyLook()
  goLive(order)
  bar:ApplyPlace()
  updateAll()
  layout() -- a look setting (the dividers) changes no text
  bar:Show()
end

---------------------------------------------------------------------------
-- Test access
---------------------------------------------------------------------------

function Bar:GetFrame()
  return bar
end

function Bar:IsShown()
  return bar ~= nil and bar:IsShown() == true
end

-- The element frame of an id, nil before the bar first showed it (tests).
function Bar:GetElement(id)
  return bar and bar.elements[id]
end

-- live: listeners on; ticking: the 1 s ticker runs (tests).
function Bar:IsLive()
  return live, ticker ~= nil
end
