-- Professions page (docs/24-FEATURE-PROFESSIONS.md §Sayfa): the module's features as setting cards
-- (UI/Shell/CardPage.lua):
--
--   Professions
--   One-key fishing, a sound enhancer and gathering sessions
--   ┌ ONE-KEY FISHING ────────────────────────────── [●] ┐
--   │ Key: F · Set key · Remove key · Put on a lure first   │
--   └────────────────────────────────────────────────────┘
--   ┌ SOUND ENHANCER ─────────────────────────────── [●] ┐
--   │ Volume while fishing · Quiet music and ambience · …   │
--   └────────────────────────────────────────────────────┘
--   ┌ LURE REMINDER ──────────────────────────────── [●] ┐
--   │ How it works                                          │
--   └────────────────────────────────────────────────────┘
--   ┌ SKINNABLE CORPSES ──────────────────────────── [●] ┐
--   │ Grey when your skill is too low · How it works         │
--   └────────────────────────────────────────────────────┘
--   ┌ GATHERING SESSION ─────────────────────────────────┐
--   │ Kind · Start | Now · Pause · Stop · Window · Value …  │
--   └────────────────────────────────────────────────────┘
--   ┌ HISTORY ───────────────────────────────────────────┐
--   │ [icon] Fishing · 10/26 14:02 · 42:10      3g 12s       │
--   └────────────────────────────────────────────────────┘
--
-- Settings go through DB:Set, so the features and the page hear CRAFTBUDDY_SETTINGS_CHANGED; the key
-- comes from the player's key bindings (UPDATE_BINDINGS), the session from CRAFTBUDDY_SESSION_CHANGED.
local ADDON_NAME, ns = ...

local L = ns.L
local UI = ns.UI
local Compat, Util = ns.Compat, ns.Util
local ipairs, tonumber, math_floor, math_min, table_concat, string_format =
  ipairs, tonumber, math.floor, math.min, table.concat, string.format

local Professions = ns.Modules.Professions
local Logic = Professions.Logic
local M = Professions.Module

local Page = {}
Professions.Page = Page

local LISTEN_OWNER = "Professions.Page"
local PATH = M.PATH
Page.HISTORY_ROWS = 10
Page.TOOLTIP_ITEMS = 8

local frame -- the built page, nil until it is first shown

local function write(key)
  return function(value) ns.DB:Set(PATH .. key, value) end
end

local function on(group, field)
  return function() return M.db[group][field] ~= false end
end

local function session() return Professions.Sessions:Get() end

-- Whose word the guide's Upgrades tab takes (Services/Upgrades, P35): automatic, then each source; one that is not
-- there now (not loaded, switched off in Compatibility, the Gear module off) cannot be picked.
local function upgradeOptions()
  local options = { { value = "auto", textKey = "GUIDE_UPGRADES_AUTO" } }
  for _, source in ipairs(ns.Services.Upgrades:List()) do
    options[#options + 1] = { value = source.id, textKey = source.labelKey, text = source.label }
  end
  return options
end

local function upgradesDesc()
  local id = ns.Services.Upgrades:Resolve(M.db.guide.upgrades)
  if not id then return L.GUIDE_UPGRADES_SOURCE_NONE end
  return L:F("GUIDE_UPGRADES_SOURCE_DESC", { source = ns.Services.Upgrades:Name(id) })
end

local function relayout()
  if frame then frame:Relayout() end
end

-- "F, Shift-G" or nil.
local function keyText()
  local shown = {}
  for i, key in ipairs(Professions.Fishing:GetKeys()) do shown[i] = Compat.GetBindingText(key) end
  if #shown == 0 then return nil end
  return table_concat(shown, L.LIST_COMMA)
end

-- "10/26 14:02" (EN) / "26.10 14:02" (TR) for a time since the epoch.
function Page.When(epoch)
  local t = date("*t", tonumber(epoch) or 0)
  return L:F("SESSION_WHEN", {
    day = string_format("%02d", t.day), month = string_format("%02d", t.month),
    hour = string_format("%02d", t.hour), minute = string_format("%02d", t.min),
  })
end

-- "Fishing · 42 items · 3g 12s" for the session of the moment.
local function nowText()
  local s = session()
  if not s then return "" end
  local _, total = Professions.Sessions:Valued(s)
  return L:F(Logic.IsPaused(s) and "SESSION_NOW_PAUSED" or "SESSION_NOW", {
    kind = M:KindName(s.kind), items = L:P("SESSION_ITEMS", Logic.ItemCount(s.items)), value = Compat.CoinText(total),
  })
end

---------------------------------------------------------------------------
-- History rows (a custom row: one line per stopped session)
---------------------------------------------------------------------------

local function historyLine(box, i)
  local Theme, Widgets = UI.Theme, UI.Widgets
  local line = CreateFrame("Frame", nil, box)
  line:SetHeight(Theme.size.rowCompact)
  line.icon = Widgets.IconTile(line, Theme.icon.category)
  line.icon:SetPoint("LEFT", line, "LEFT", 0, 0)
  line.value = line:CreateFontString(nil, "OVERLAY")
  line.value:SetFontObject(Theme.font("numeric"))
  line.value:SetJustifyH("RIGHT")
  line.value:SetPoint("RIGHT", line, "RIGHT", 0, 0)
  Widgets.TextColor(line.value, "text.primary")
  line.text = line:CreateFontString(nil, "OVERLAY")
  line.text:SetFontObject(Theme.font("body"))
  line.text:SetJustifyH("LEFT")
  line.text:SetWordWrap(false)
  line.text:SetPoint("LEFT", line.icon, "RIGHT", Theme.space[2], 0)
  line.text:SetPoint("RIGHT", line.value, "LEFT", -Theme.space[2], 0)
  Widgets.TextColor(line.text, "text.secondary")
  line:EnableMouse(true)
  UI.Tooltip:Attach(line, function()
    local r = line.record
    if not r then return nil end
    local lines = { { M:KindName(r.kind), "text.primary" } }
    local valued = Logic.Valued(r.items, 0, function() return 0 end)
    for n, item in ipairs(valued) do
      if n > Page.TOOLTIP_ITEMS then break end
      local name = Compat.GetItemDisplay(item.itemID)
      lines[#lines + 1] = { name or L:F("ITEM_ID", { id = item.itemID }), "text.secondary",
        right = Util.FormatNumber(item.count), rightToken = "text.primary" }
    end
    if (r.money or 0) > 0 then lines[#lines + 1] = { L:F("SESSION_MONEY", { value = Compat.CoinText(r.money) }), "text.secondary" } end
    if r.skillFrom and r.skillTo and r.skillTo > r.skillFrom then
      lines[#lines + 1] = { L:F("SESSION_SKILL_HISTORY", { from = r.skillFrom, to = r.skillTo }), "text.secondary" }
    end
    local hit = r.kind == "fishing" and Logic.HitRate(r.catches, r.casts)
    if hit then
      lines[#lines + 1] = { L:F("SESSION_HIT_RATE", { percent = L:F("VALUE_PERCENT", { value = hit }) }), "text.muted" }
    end
    return lines
  end, "ANCHOR_RIGHT")
  box.lines[i] = line
  return line
end

local function historyRow()
  return { type = "custom",
    create = function(row)
      local box = CreateFrame("Frame", nil, row)
      box.lines = {}
      box.empty = row:CreateFontString(nil, "OVERLAY")
      box.empty:SetFontObject(UI.Theme.font("body"))
      box.empty:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
      UI.Widgets.TextColor(box.empty, "text.muted")
      UI.Text.Set(box.empty, "SESSION_HISTORY_EMPTY")
      return box
    end,
    layout = function(box)
      local history = M.charDb.history or {}
      local shown = math_min(#history, Page.HISTORY_ROWS)
      local lineHeight = UI.Theme.size.rowCompact
      for i = 1, shown do
        local r = history[i]
        local line = box.lines[i] or historyLine(box, i)
        line.record = r
        line.icon:SetIcon(M:KindIcon(r.kind))
        line.text:SetText(L:F("SESSION_HISTORY_LINE", {
          kind = M:KindName(r.kind), when = Page.When(r.started), time = Logic.Clock(r.duration),
          items = L:P("SESSION_ITEMS", Logic.ItemCount(r.items)),
        }))
        local perHour = Logic.PerHour(r.value, r.duration)
        line.value:SetText(perHour and L:F("SESSION_HISTORY_VALUE", { value = Compat.CoinText(r.value), rate = Compat.CoinText(perHour) })
          or Compat.CoinText(r.value))
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -(i - 1) * lineHeight)
        line:SetPoint("RIGHT", box, "RIGHT", 0, 0)
        line:Show()
      end
      for i = shown + 1, #box.lines do
        box.lines[i].record = nil
        box.lines[i]:Hide()
      end
      box.empty:SetShown(shown == 0)
      local height = shown > 0 and shown * lineHeight or UI.Widgets.TextHeight(box.empty)
      box:SetHeight(height)
      return height
    end }
end

---------------------------------------------------------------------------
-- Where to fish (a custom row): the area the player is in, a search, and where the chosen fish is caught
---------------------------------------------------------------------------

Page.where = { query = "", selected = nil } -- the search and the fish picked from it

-- "59%", "0.4%"
local function chanceText(chance)
  return L:F("VALUE_PERCENT", { value = Util.FormatNumber(chance, chance < 1 and 1 or 0) })
end

local function skillText(base)
  local min, clean = Logic.SkillRange(base)
  return L:F("WHERE_SKILL", { min = min, clean = clean })
end

-- "Here · Elwynn Forest: skill 1 · no getaways 25 · Raw Brilliant Smallfish 59%, …"
function Page.HereText()
  local Where = Professions.Where
  local map, rows = Where:Here()
  if not map then return L.WHERE_HERE_UNKNOWN end
  local mapName = Compat.GetMapName(map) or L:F("WHERE_MAP_ID", { id = map })
  local first = rows[1]
  if not first then return L:F("WHERE_HERE_NONE", { map = mapName }) end
  local fish = {}
  for i, f in ipairs(first.fish) do
    fish[i] = L:F("WHERE_FISH", { name = Where:ItemName(f.itemID), chance = chanceText(f.chance) })
  end
  return L:F("WHERE_HERE", { map = mapName, skill = skillText(first.base), fish = table_concat(fish, L.LIST_COMMA) })
end

-- One line: icon, text, detail on the right and (results) a waypoint button.
local function whereLine(box, i)
  local Theme, Widgets = UI.Theme, UI.Widgets
  local line = CreateFrame("Button", nil, box)
  line:SetHeight(Theme.size.rowCompact)
  line.icon = Widgets.IconTile(line, Theme.icon.category)
  line.icon:SetPoint("LEFT", line, "LEFT", 0, 0)
  line.go = UI.IconButton:Create(line, { icon = "waypoint", tooltipKey = "ACTION_WAYPOINT",
    onClick = function() Professions.Where:Go(line.row, line.title) end })
  line.go:SetPoint("RIGHT", line, "RIGHT", 0, 0)
  line.detail = line:CreateFontString(nil, "OVERLAY")
  line.detail:SetFontObject(Theme.font("caption"))
  line.detail:SetJustifyH("RIGHT")
  Widgets.TextColor(line.detail, "text.muted")
  line.text = line:CreateFontString(nil, "OVERLAY")
  line.text:SetFontObject(Theme.font("body"))
  line.text:SetJustifyH("LEFT")
  line.text:SetWordWrap(false)
  line.text:SetPoint("LEFT", line.icon, "RIGHT", Theme.space[2], 0)
  line.text:SetPoint("RIGHT", line.detail, "LEFT", -Theme.space[2], 0)
  line:SetScript("OnClick", function()
    if line.pick then
      Page.where.selected = line.pick
      relayout()
    end
  end)
  UI.Tooltip:Attach(line, function() return line.tip end, "ANCHOR_RIGHT")
  box.lines[i] = line
  return line
end

local function placeText(row)
  local Where = Professions.Where
  if row.kind == "hole" then
    return L:F("WHERE_HOLE_PLACE", { hole = row.name, map = Compat.GetMapName(row.map) or L:F("WHERE_MAP_ID", { id = row.map }) })
  end
  return Where:PlaceName(row.area, row.map)
end

local function distanceText(row)
  return ns.Services.Display.Distance(row.yards) or L.WHERE_FAR
end

-- What the lines show now: { { icon, text, detail, pick = itemID } } suggestions, or result rows, and the
-- title above them (nil without one).
local function whereEntries()
  local Where, state = Professions.Where, Page.where
  local entries = {}
  if state.selected then
    local itemName = Where:ItemName(state.selected)
    for i, r in ipairs(Where:Rows(state.selected)) do
      local place = placeText(r)
      entries[i] = {
        icon = r.kind == "hole" and "fish" or "map", text = place, row = r, dim = not r.reachable,
        title = L:F("WHERE_WAYPOINT_TITLE", { fish = itemName, place = place }),
        detail = L:F("WHERE_DETAIL", { skill = skillText(r.base), chance = chanceText(r.chance), distance = distanceText(r) }),
        tip = { { place, "text.primary" }, { skillText(r.base), "text.secondary" },
          { L:F("WHERE_TIP_CHANCE", { chance = chanceText(r.chance) }), "text.secondary" },
          r.reachable and { distanceText(r), "text.muted" } or { L:F("WHERE_OUT_OF_REACH", { skill = Where:Skill() or 0 }), "warning" } },
      }
    end
    return entries, itemName, #entries == 0 and L.WHERE_NONE or nil
  end
  if state.query ~= "" then
    for i, id in ipairs(Where:Search(state.query)) do
      local _, _, icon = Compat.GetItemDisplay(id)
      entries[i] = { icon = icon or "fish", text = Where:ItemName(id), detail = "", pick = id }
    end
    return entries, nil, #entries == 0 and L.WHERE_NOT_FOUND or nil
  end
  return entries, nil, L.WHERE_HINT
end

local function whereRow()
  return { type = "custom",
    create = function(row)
      local Theme, Widgets = UI.Theme, UI.Widgets
      local box = CreateFrame("Frame", nil, row)
      box.lines = {}
      local function text(token, color, wrap)
        local fs = box:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(Theme.font(token))
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(wrap == true)
        Widgets.TextColor(fs, color)
        return fs
      end
      box.here = text("body", "text.secondary", true)
      box.here:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
      box.here:SetPoint("RIGHT", box, "RIGHT", 0, 0)
      box.search = UI.SearchBox:Create(box, { placeholderKey = "WHERE_SEARCH", onChange = function(value)
        Page.where.query, Page.where.selected = value or "", nil
        relayout()
      end })
      box.title = text("strong", "text.primary")
      box.note = text("caption", "text.muted", true)
      return box
    end,
    layout = function(box)
      local Theme = UI.Theme
      local space = Theme.space
      box.here:SetText(Page.HereText())
      local y = UI.Widgets.TextHeight(box.here) + space[2]
      box.search:ClearAllPoints()
      box.search:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -y)
      box.search:SetPoint("RIGHT", box, "RIGHT", 0, 0)
      box.search:SetHeight(Theme.size.control)
      y = y + Theme.size.control + space[2]
      local entries, title, note = whereEntries()
      box.title:SetShown(title ~= nil)
      if title then
        box.title:SetText(title)
        box.title:ClearAllPoints()
        box.title:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -y)
        y = y + UI.Widgets.TextHeight(box.title) + space[1]
      end
      local lineHeight = Theme.size.rowCompact
      for i, e in ipairs(entries) do
        local line = box.lines[i] or whereLine(box, i)
        line.icon:SetIcon(e.icon, e.dim)
        line.text:SetText(e.text)
        UI.Widgets.TextColor(line.text, e.dim and "text.muted" or "text.primary")
        line.detail:SetText(e.detail or "")
        line.row, line.title, line.pick, line.tip = e.row, e.title, e.pick, e.tip
        line.go:SetShown(e.row ~= nil)
        line.detail:ClearAllPoints()
        line.detail:SetPoint("RIGHT", e.row and line.go or line, e.row and "LEFT" or "RIGHT", e.row and -space[1] or 0, 0)
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -y)
        line:SetPoint("RIGHT", box, "RIGHT", 0, 0)
        line:Show()
        y = y + lineHeight
      end
      for i = #entries + 1, #box.lines do
        box.lines[i].row, box.lines[i].pick, box.lines[i].tip = nil, nil, nil
        box.lines[i]:Hide()
      end
      box.note:SetShown(note ~= nil)
      if note then
        box.note:SetText(note)
        box.note:ClearAllPoints()
        box.note:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -y)
        box.note:SetPoint("RIGHT", box, "RIGHT", 0, 0)
        y = y + UI.Widgets.TextHeight(box.note)
      end
      box:SetHeight(y)
      return y
    end }
end

---------------------------------------------------------------------------
-- Cards
---------------------------------------------------------------------------

local function kindOptions()
  local options = {}
  for i, kind in ipairs(Logic.KINDS) do
    local prof = Logic.KIND_PROFESSION[kind]
    options[i] = { value = kind, textKey = prof and ("PROF_" .. prof) or "SESSION_KIND_ALL" }
  end
  return options
end

-- The session kind of the profession page on screen (Prof:MINING -> "mining"), or nil off a gathering page: there
-- the page is the kind, and the card has no "Kind" to pick (user report 2026-11-13).
function Page.PageKind()
  local ProfPage = Professions.ProfPage
  local key = ProfPage and ProfPage:GetShown()
  if not key then return nil end
  for kind, prof in pairs(Logic.KIND_PROFESSION) do
    if prof == key then return kind end
  end
  return nil
end

local function startKind()
  return Page.PageKind() or M.db.sessions.kind
end

-- The fishing-only rows: on the Fishing page, or where no page says the kind.
local function fishingRows()
  local kind = Page.PageKind()
  return kind == nil or kind == "fishing"
end

function Page.ResetPlace()
  Professions.Hud:ResetPlace()
end

-- Every card in page order.
function Page.Groups()
  local Fishing, Sessions, Skinning = Professions.Fishing, Professions.Sessions, Professions.Skinning
  local safe = function() return ns.Integrations:IsSafeMode() end
  local FISHING, SESSIONS = "PROF_SECTION_FISHING", "PROF_SECTION_SESSIONS"
  return {
    { id = "oneKey", titleKey = "FISHING_CARD", descKey = "FISHING_HOW_DESC", icon = "fish", section = FISHING,
      switch = { get = on("oneKey", "enabled"), set = write("oneKey.enabled") },
      rows = {
        UI.SettingRows.OtherAddons(function() return M:OtherAddons() end, "FISHING_OTHER", function() write("oneKey.enabled")(false) end),
        { type = "value", labelKey = "FISHING_KEY",
          value = function()
            if Fishing:IsCapturing() then return L.FISHING_KEY_WAITING end
            return keyText() or L.FISHING_KEY_NONE
          end },
        { type = "button", labelKey = "FISHING_SET_KEY", descKey = "FISHING_SET_KEY_DESC", buttonKey = "FISHING_SET_KEY_BUTTON",
          onClick = function()
            Fishing:CaptureKey(relayout)
            relayout()
          end },
        { type = "button", labelKey = "FISHING_CLEAR_KEY", descKey = "FISHING_CLEAR_KEY_DESC", buttonKey = "ACTION_REMOVE",
          onClick = function() Fishing:ClearKeys() end,
          visible = function() return keyText() ~= nil end },
        { type = "toggle", labelKey = "FISHING_LURE", descKey = "FISHING_LURE_DESC",
          get = function() return M.db.oneKey.lure == true end, set = write("oneKey.lure") },
        { type = "info", labelKey = "FISHING_LURE_UNAVAILABLE", descKey = "FISHING_LURE_UNAVAILABLE_DESC",
          visible = function() return M.db.oneKey.lure == true and not Fishing:CanApplyLure() end },
        { type = "info", labelKey = "FISHING_NOT_KNOWN", descKey = "FISHING_NOT_KNOWN_DESC",
          visible = function() return (select(2, Fishing:GetSpell())) == nil end },
        { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "PROFESSIONS_SAFE_MODE_DESC", visible = safe },
      } },
    { id = "sound", titleKey = "FISHING_SOUND_CARD", descKey = "FISHING_SOUND_DESC", icon = "sound", section = FISHING,
      switch = { get = function() return M.db.sound.enabled == true end, set = write("sound.enabled") },
      rows = {
        UI.SettingRows.OtherAddons(function() return Fishing:SoundOwners() end, "FISHING_SOUND_OTHER", function() write("sound.enabled")(false) end),
        { type = "range", labelKey = "FISHING_SOUND_VOLUME", descKey = "FISHING_SOUND_VOLUME_DESC", min = 0, max = 100, step = 5,
          format = UI.Slider.Percent,
          get = function() return tonumber(M.db.sound.volume) or 100 end, set = write("sound.volume") },
        { type = "toggle", labelKey = "FISHING_SOUND_QUIET", descKey = "FISHING_SOUND_QUIET_DESC",
          get = on("sound", "quiet"), set = write("sound.quiet") },
        { type = "toggle", labelKey = "FISHING_SOUND_BACKGROUND", descKey = "FISHING_SOUND_BACKGROUND_DESC",
          get = on("sound", "background"), set = write("sound.background") },
        { type = "info", labelKey = "FISHING_SOUND_HOW", desc = function()
          return L:F("FISHING_SOUND_HOW_DESC", { seconds = Logic.SOUND_LINGER })
        end },
      } },
    { id = "where", titleKey = "WHERE_CARD", section = FISHING,
      visible = function() return Professions.Where:Data() ~= nil end,
      rows = {
        whereRow(),
        { type = "info", labelKey = "WHERE_SOURCE", descKey = "WHERE_SOURCE_DESC" },
      } },
    { id = "lure", titleKey = "LURE_CARD", descKey = "LURE_DESC", icon = "fish", section = FISHING,
      switch = { get = function() return M.db.lure.enabled == true end, set = write("lure.enabled") }, rows = {
        { type = "toggle", labelKey = "LURE_SOUND", descKey = "LURE_SOUND_DESC",
          get = function() return M.db.lure.sound ~= false end, set = write("lure.sound") },
      } },
    { id = "skinning", titleKey = "SKINNING_CARD", descKey = "SKINNING_DESC", icon = "pelt", section = SESSIONS,
      switch = { get = function() return M.db.skinning.enabled == true end, set = write("skinning.enabled") },
      rows = {
        UI.SettingRows.OtherAddons(function() return Skinning:OtherAddons() end, "SKINNING_OTHER"),
        { type = "toggle", labelKey = "SKINNING_LOW", descKey = "SKINNING_LOW_DESC",
          get = on("skinning", "low"), set = write("skinning.low") },
        -- the skinning key (Skinning.lua)
        { type = "value", labelKey = "SKINNING_KEY", descKey = "SKINNING_KEY_DESC",
          value = function()
            if Fishing:IsCapturing() then return L.FISHING_KEY_WAITING end
            local key = M.db.skinning.key
            return type(key) == "string" and key ~= "" and Compat.GetBindingText(key) or L.FISHING_KEY_NONE
          end },
        { type = "button", labelKey = "SKINNING_SET_KEY", descKey = "ENCHANT_SET_KEY_DESC", buttonKey = "FISHING_SET_KEY_BUTTON",
          onClick = function()
            Fishing:CaptureKey(relayout, function(key) return Skinning:SetKey(key) end)
            relayout()
          end },
        { type = "button", labelKey = "SKINNING_CLEAR_KEY", buttonKey = "ACTION_REMOVE",
          onClick = function() Skinning:SetKey(nil); relayout() end,
          visible = function() local key = M.db.skinning.key return type(key) == "string" and key ~= "" end },
        { type = "info", labelKey = "SKINNING_HOW", descKey = "SKINNING_HOW_DESC" },
        { type = "info", labelKey = "SKINNING_NOT_KNOWN", descKey = "SKINNING_NOT_KNOWN_DESC",
          visible = function() return not Skinning:Knows() end },
        { type = "info", labelKey = "SKINNING_REACH_OFF", descKey = "SKINNING_REACH_OFF_DESC",
          visible = function() return Skinning:ReachOff() end },
        { type = "info", labelKey = "SKINNING_PLATES_OFF", descKey = "SKINNING_PLATES_OFF_DESC",
          visible = function() return Skinning:PlatesOff() end },
        { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "PROFESSIONS_SAFE_MODE_DESC", visible = safe },
      } },
    { id = "tracking", titleKey = "TRACKING_CARD", descKey = "TRACKING_DESC", icon = "spark", section = SESSIONS,
      switch = { get = function() return M.db.tracking.enabled == true end, set = write("tracking.enabled") },
      rows = {
        { type = "button", labelKey = "TRACKING_POSITION", buttonKey = "TRACKING_MOVE",
          desc = function() return Professions.Tracking:IsEditing() and L.TRACKING_POSITION_EDITING or L.TRACKING_POSITION_DESC end,
          onClick = function() Professions.Tracking:SetEditing(not Professions.Tracking:IsEditing()) end },
        { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "PROFESSIONS_SAFE_MODE_DESC", visible = safe },
      } },
    { id = "fishAlerts", titleKey = "FISH_ALERTS_CARD", descKey = "FISH_ALERTS_DESC", icon = "bell", section = FISHING,
      switch = { get = function() return M.db.fishAlerts.enabled == true end, set = write("fishAlerts.enabled") },
      rows = {
        UI.SettingRows.OtherAddons(function() return Professions.FishAlerts:OtherAddons() end, "FISH_ALERTS_OTHER", function() write("fishAlerts.enabled")(false) end),
        { type = "toggle", labelKey = "FISH_ALERTS_CATCH", get = function() return M.db.fishAlerts.catch ~= false end, set = write("fishAlerts.catch") },
        { type = "toggle", labelKey = "FISH_ALERTS_ESCAPE", get = function() return M.db.fishAlerts.escape ~= false end, set = write("fishAlerts.escape") },
        { type = "range", labelKey = "FISH_ALERTS_RECAST", descKey = "FISH_ALERTS_RECAST_DESC", min = 0, max = 30, step = 1,
          get = function() return tonumber(M.db.fishAlerts.recast) or 0 end, set = write("fishAlerts.recast") },
        { type = "toggle", labelKey = "FISH_ALERTS_VOICE", descKey = "FISH_ALERTS_VOICE_DESC",
          get = function() return M.db.fishAlerts.voice == true end, set = write("fishAlerts.voice") },
        { type = "button", labelKey = "FISH_ALERTS_TRY", buttonKey = "FISH_ALERTS_TRY_BUTTON",
          onClick = function() Professions.FishAlerts:Alert("catch") end },
      } },
    { id = "outfit", titleKey = "OUTFIT_CARD", descKey = "OUTFIT_DESC", icon = "armor", section = FISHING,
      switch = { get = function() return M.db.outfit.enabled == true end, set = write("outfit.enabled") },
      rows = {
        { type = "button", labelKey = "OUTFIT_SAVE", descKey = "OUTFIT_SAVE_DESC", buttonKey = "OUTFIT_SAVE_BUTTON",
          onClick = function() Professions.Outfit:Save(); relayout() end },
        { type = "button", labelKey = "OUTFIT_WEAR", buttonKey = "OUTFIT_WEAR_BUTTON",
          desc = function() return Professions.Outfit:IsWearing() and L.OUTFIT_WEARING or L.OUTFIT_NOT_WEARING end,
          visible = function() return Professions.Outfit:HasSet() end,
          onClick = function()
            if Professions.Outfit:IsWearing() then Professions.Outfit:TakeOff() else Professions.Outfit:PutOn() end
            relayout()
          end },
      } },
    { id = "glows", titleKey = "GLOWS_CARD", descKey = "GLOWS_DESC", icon = "glow", section = SESSIONS,
      switch = { get = function() return M.db.glows.enabled == true end, set = write("glows.enabled") },
      rows = {
        UI.SettingRows.OtherAddons(function() return Professions.Glows:OtherAddons() end, "GLOWS_OTHER", function() write("glows.enabled")(false) end),
        { type = "toggle", labelKey = "GLOWS_ORE", get = function() return M:Switch("glows.ore", true) end, set = write("glows.ore") },
        { type = "toggle", labelKey = "GLOWS_HERB", get = function() return M:Switch("glows.herb", true) end, set = write("glows.herb") },
        { type = "toggle", labelKey = "GLOWS_QUEST", get = function() return M.db.glows.quest ~= false end, set = write("glows.quest") },
        { type = "toggle", labelKey = "GLOWS_CHEST", get = function() return M.db.glows.chest == true end, set = write("glows.chest") },
        { type = "toggle", labelKey = "GLOWS_COMBAT", descKey = "GLOWS_COMBAT_DESC",
          get = function() return M.db.glows.combat == true end, set = write("glows.combat") },
        { type = "toggle", labelKey = "GLOWS_WIDE", descKey = "GLOWS_WIDE_DESC",
          get = function() return M.db.glows.wide ~= false end, set = write("glows.wide") },
        -- the gather key (Glows.lua)
        { type = "value", labelKey = "GLOWS_KEY", descKey = "GLOWS_KEY_DESC",
          value = function()
            if Fishing:IsCapturing() then return L.FISHING_KEY_WAITING end
            local key = M.db.glows.key
            return type(key) == "string" and key ~= "" and Compat.GetBindingText(key) or L.FISHING_KEY_NONE
          end },
        { type = "button", labelKey = "GLOWS_SET_KEY", descKey = "ENCHANT_SET_KEY_DESC", buttonKey = "FISHING_SET_KEY_BUTTON",
          onClick = function()
            Fishing:CaptureKey(relayout, function(key) return Professions.Glows:SetKey(key) end)
            relayout()
          end },
        { type = "button", labelKey = "GLOWS_CLEAR_KEY", buttonKey = "ACTION_REMOVE",
          onClick = function() Professions.Glows:SetKey(nil); relayout() end,
          visible = function() local key = M.db.glows.key return type(key) == "string" and key ~= "" end },
        { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "PROFESSIONS_SAFE_MODE_DESC", visible = safe },
      } },
    { id = "session", titleKey = "SESSION_CARD", section = SESSIONS,
      rows = {
        { type = "select", labelKey = "SESSION_KIND", descKey = "SESSION_KIND_DESC", options = kindOptions(),
          get = function() return M.db.sessions.kind end, set = write("sessions.kind"),
          visible = function() return Page.PageKind() == nil end },
        { type = "button", labelKey = "SESSION_START_ROW", descKey = "SESSION_START_DESC", buttonKey = "SESSION_START", variant = "primary",
          onClick = function() Sessions:Start(startKind()) end,
          visible = function() return session() == nil end },
        { type = "value", labelKey = "SESSION_NOW_ROW", value = nowText, visible = function() return session() ~= nil end },
        { type = "button", labelKey = "SESSION_PAUSE_ROW", buttonKey = "SESSION_PAUSE",
          onClick = function() Sessions:TogglePause() end,
          visible = function() local s = session() return s ~= nil and not Logic.IsPaused(s) end },
        { type = "button", labelKey = "SESSION_PAUSE_ROW", buttonKey = "SESSION_RESUME",
          onClick = function() Sessions:TogglePause() end,
          visible = function() local s = session() return s ~= nil and Logic.IsPaused(s) end },
        { type = "button", labelKey = "SESSION_STOP_ROW", descKey = "SESSION_STOP_DESC", buttonKey = "SESSION_STOP",
          onClick = function() Sessions:Stop() end,
          visible = function() return session() ~= nil end },
        { type = "toggle", labelKey = "SESSION_HUD", descKey = "SESSION_HUD_DESC",
          get = on("hud", "enabled"), set = write("hud.enabled") },
        { type = "toggle", labelKey = "SESSION_AUTO_START", descKey = "SESSION_AUTO_START_DESC",
          get = function() return M.db.sessions.autoStart == true end, set = write("sessions.autoStart"), visible = fishingRows },
        { type = "toggle", labelKey = "SESSION_AUTO_STOP", descKey = "SESSION_AUTO_STOP_DESC",
          get = function() return M.db.sessions.autoStop ~= false end, set = write("sessions.autoStop"), visible = fishingRows },
        { type = "segmented", labelKey = "SESSION_PRICE",
          desc = function()
            return ns.Services.Prices:HasAuction() and L.SESSION_PRICE_DESC_AUCTIONATOR or L.SESSION_PRICE_DESC_VENDOR
          end,
          options = {
            { value = "auction", textKey = "SESSION_PRICE_AUCTION" },
            { value = "vendor", textKey = "SESSION_PRICE_VENDOR" },
          },
          get = function() return M.db.sessions.price end, set = write("sessions.price") },
        { type = "toggle", labelKey = "INFOBAR_LOCK", descKey = "SESSION_LOCK_DESC",
          get = function() return M.db.hudPlace.locked == true end, set = write("hudPlace.locked") },
        { type = "range", labelKey = "INFOBAR_SCALE", min = 70, max = 150, step = 5, format = UI.Slider.Percent,
          get = function() return math_floor((tonumber(M.db.hud.scale) or 1) * 100 + 0.5) end,
          set = function(percent) ns.DB:Set(PATH .. "hud.scale", percent / 100) end },
        { type = "button", labelKey = "INFOBAR_RESET_PLACE", descKey = "SESSION_RESET_PLACE_DESC", buttonKey = "ACTION_RESET",
          onClick = function() Page.ResetPlace() end },
      } },
    { id = "history", titleKey = "SESSION_HISTORY_CARD", section = SESSIONS,
      rows = {
        historyRow(),
        { type = "button", labelKey = "SESSION_HISTORY_CLEAR", descKey = "SESSION_HISTORY_CLEAR_DESC", buttonKey = "ACTION_CLEAR",
          onClick = function() Sessions:ClearHistory() end,
          visible = function() return #(M.charDb.history or {}) > 0 end },
      } },
    -- The enchant button's key (Guide.lua; user request 2026-11-13), on the Enchanting page only.
    { id = "enchantKey", titleKey = "ENCHANT_KEY_CARD", descKey = "ENCHANT_KEY_CARD_DESC", icon = "bolt",
      section = "PROF_SECTION_SKILL",
      visible = function()
        local ProfPage = Professions.ProfPage
        return ProfPage ~= nil and ProfPage:GetShown() == "ENCHANTING"
      end,
      rows = {
        { type = "value", labelKey = "ENCHANT_KEY",
          value = function()
            if Fishing:IsCapturing() then return L.FISHING_KEY_WAITING end
            local key = Professions.Guide.EnchantKey()
            return key and Compat.GetBindingText(key) or L.FISHING_KEY_NONE
          end },
        { type = "button", labelKey = "ENCHANT_SET_KEY", descKey = "ENCHANT_SET_KEY_DESC", buttonKey = "FISHING_SET_KEY_BUTTON",
          onClick = function()
            Fishing:CaptureKey(relayout, function(key) return Professions.Guide:SetEnchantKey(key) end)
            relayout()
          end },
        { type = "button", labelKey = "ENCHANT_CLEAR_KEY", descKey = "ENCHANT_CLEAR_KEY_DESC", buttonKey = "ACTION_REMOVE",
          onClick = function() Professions.Guide:SetEnchantKey(nil); relayout() end,
          visible = function() return Professions.Guide.EnchantKey() ~= nil end },
      } },
    { id = "guide", titleKey = "GUIDE_CARD", descKey = "GUIDE_DESC", icon = "flask", section = "PROF_SECTION_SKILL",
      switch = { get = on("guide", "enabled"), set = write("guide.enabled") },
      rows = {
        { type = "toggle", labelKey = "GUIDE_ROUTE", descKey = "GUIDE_ROUTE_DESC",
          get = function() return M.db.guide.route ~= false end, set = write("guide.route") },
        { type = "toggle", labelKey = "QUEUE_BUTTON_CARD", descKey = "QUEUE_BUTTON_DESC",
          get = function() return M.db.guide.queueButton ~= false end, set = write("guide.queueButton") },
        { type = "select", labelKey = "GUIDE_UPGRADES_SOURCE", desc = upgradesDesc, options = upgradeOptions(),
          get = function() return M.db.guide.upgrades or "auto" end, set = write("guide.upgrades"),
          optionEnabled = function(value)
            if value == "auto" then return true end
            return ns.Services.Upgrades:IsAvailable(value), "GUIDE_UPGRADES_SOURCE_OFF"
          end },
        { type = "button", labelKey = "INFOBAR_RESET_PLACE", descKey = "GUIDE_RESET_PLACE_DESC", buttonKey = "ACTION_RESET",
          onClick = function() Professions.Guide:ResetPlace() end },
      } },
  }
end

function Page:GetFrame()
  return frame
end

-- The cards the window's search looks through (P23-17).
function M:GetSearchGroups()
  return Page.Groups()
end

function M:CreatePage(parent)
  frame = UI.CardPage:Create(parent, { titleKey = "MODULE_PROFESSIONS_TITLE", subtitleKey = "PROFESSIONS_SUBTITLE", groups = Page.Groups() })
  return frame
end

-- While shown: settings, safe mode, key bindings, learned spells, addons that load later, the
-- session and the upgrade sources (the guide card's "Upgrades from").
function M:OnPageShow()
  if not frame then return end
  frame:Listen(LISTEN_OWNER, { "UPDATE_BINDINGS", "SPELLS_CHANGED", "ADDON_LOADED", "SKILL_LINES_CHANGED" })
  ns.Bus:Listen(Professions.Sessions.MESSAGE, function() frame:Schedule() end, LISTEN_OWNER)
  ns.Bus:Listen("CRAFTBUDDY_ZONE_CHANGED", function() frame:Schedule() end, LISTEN_OWNER) -- "Here" and the distances
  ns.Bus:Listen(ns.Services.Upgrades.MESSAGE, function() frame:Schedule() end, LISTEN_OWNER) -- a source came or went
end

-- Leaving the page ends moving the tracking reminder.
function M:OnPageHide()
  if frame then frame:Unlisten(LISTEN_OWNER) end
  Professions.Tracking:SetEditing(false)
end
