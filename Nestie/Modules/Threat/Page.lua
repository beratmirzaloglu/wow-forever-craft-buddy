-- Threat page (docs/19-FEATURE-THREAT.md "Sayfa", mockup "Tehdit"): the module's settings as
-- setting cards (UI/Shell/CardPage.lua), under a preview (P23-16, 25 §9): while the meter is off, a
-- sample meter with a SAMPLE badge; while it is on, when it shows.
--
--   Threat
--   Who the mob is after, in the game's damage meter look
--   ┌ PREVIEW ──────────────────────────────────────────────┐
--   │ ┌ Threat · Preview ─────────── SAMPLE ┐                 │
--   │ │ 1. Thrall ████████████████████ 100% │                 │
--   │ │ 2. You    ██████████████████   92%  │                 │
--   │ └─────────────────────────────────────┘                 │
--   └───────────────────────────────────────────────────────┘
--   ┌ THREAT METER ──────────────────────────────────── [●] ┐
--   │ Show [In combat | Always] · Rows · Width · Row height    │
--   │ Value [Percent | Threat and percent] · Pets              │
--   │ Other mobs · Mob rows                                    │
--   │ Lock · Scale · Background · Preview · Reset position     │
--   └───────────────────────────────────────────────────────┘
--   ┌ PULL WARNING ──────────────────────────────────── [●] ┐
--   │ Warn from · Sound                                        │
--   └───────────────────────────────────────────────────────┘
--
-- The meter card's switch shows the meter; while off the cards are dimmed and locked. Every change
-- goes through DB:Set, so the meter and the page hear NESTIE_SETTINGS_CHANGED.
local ADDON_NAME, ns = ...

local Theme, Widgets, Compat = ns.UI.Theme, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, math_floor, math_min, tonumber, tostring = ipairs, math.floor, math.min, tonumber, tostring

local Threat = ns.Modules.Threat
local M = Threat.Module
local Logic = Threat.Logic
local WHITE = "Interface\\Buttons\\WHITE8X8"

local Page = {}
Threat.Page = Page

local LISTEN_OWNER = "Threat.Page"
local PATH = M.PATH

local frame -- the built page, nil until it is first shown

local function write(key)
  return function(value) ns.DB:Set(PATH .. key, value) end
end

local function meterOn()
  return M.db.meter.enabled == true
end

local function pixels(value)
  return L:F("VALUE_PX", { value = value })
end

local function number(key, fallback)
  return function()
    local group, field = key:match("^(%w+)%.(%w+)$")
    return tonumber(M.db[group][field]) or fallback
  end
end

---------------------------------------------------------------------------
-- The sample meter (P23-16): the meter's rows with the sample data, sized like the meter
---------------------------------------------------------------------------

local SampleMethods = {}

local function sampleRowFrame(sample)
  local row = CreateFrame("Frame", nil, sample)
  row.bar = CreateFrame("StatusBar", nil, row)
  row.bar:SetStatusBarTexture(WHITE)
  row.bar:SetMinMaxValues(0, 1)
  row.bar:SetAllPoints(row)
  row.track = row.bar:CreateTexture(nil, "BACKGROUND")
  row.track:SetTexture(WHITE)
  row.track:SetAllPoints(row.bar)
  Widgets.Paint(row.track, "meter.track")
  row.left = row.bar:CreateFontString(nil, "OVERLAY")
  row.left:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(row.left, "text.primary")
  row.left:SetPoint("LEFT", row, "LEFT", Theme.space[1], 0)
  row.right = row.bar:CreateFontString(nil, "OVERLAY")
  row.right:SetFontObject(Theme.font("numeric"))
  Widgets.TextColor(row.right, "text.primary")
  row.right:SetPoint("RIGHT", row, "RIGHT", -Theme.space[1], 0)
  return row
end

-- Paints the sample with the meter's settings; -> the height.
function SampleMethods:Refresh()
  local d = M.db.meter
  local count = tonumber(d.rows) or 5
  local rowHeight = tonumber(d.rowHeight) or 20
  local width = tonumber(d.width) or 240
  local available = self:GetParent() and self:GetParent():GetWidth() or 0
  if available > 0 then width = math_min(width, available) end
  local entries = Logic.Sample(Compat.UnitName("player") or L.THREAT_YOU, ns.Services.Player:GetClass())
  local rows = Logic.Rows(entries, count)
  local warn = M.db.warn
  self.title:SetText(L:F("THREAT_TITLE_MOB", { mob = L.THREAT_PREVIEW_MOB }))
  local y = Theme.size.badge + 2 * Theme.space[1]
  self.header:SetHeight(y)
  for i, r in ipairs(rows) do
    local row = self.rows[i] or sampleRowFrame(self)
    self.rows[i] = row
    local e = r.entry
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
    row:SetSize(width, rowHeight - 1)
    row.bar:SetValue(Logic.Fill(e))
    local level = e.isPlayer and warn.enabled ~= false and Logic.Level(e, warn.at)
    if level then
      row.bar:SetStatusBarColor(Theme.color(level))
      row.colorToken = level
    else
      row.bar:SetStatusBarColor(Theme.classColor(e.class))
      row.colorToken = "class:" .. tostring(e.class)
    end
    row.left:SetText(L:F("THREAT_ROW_NAME", { rank = r.rank, name = e.name or L.THREAT_UNKNOWN }))
    row.right:SetText(L:F("VALUE_PERCENT", { value = math_floor(e.scaled + 0.5) }))
    row:Show()
    y = y + rowHeight
  end
  for i = #rows + 1, #self.rows do self.rows[i]:Hide() end
  self.count = #rows
  self:SetSize(width, y)
  return y
end

function Page.CreateSample(parent)
  local sample = CreateFrame("Frame", nil, parent)
  Widgets.Mix(sample, SampleMethods)
  sample.rows = {}
  sample.body = sample:CreateTexture(nil, "BACKGROUND")
  sample.body:SetTexture(WHITE)
  sample.body:SetAllPoints(sample)
  Widgets.Paint(sample.body, "meter.body")
  sample.header = CreateFrame("Frame", nil, sample)
  sample.header:SetPoint("TOPLEFT", sample, "TOPLEFT", 0, 0)
  sample.header:SetPoint("RIGHT", sample, "RIGHT", 0, 0)
  sample.header.fill = sample.header:CreateTexture(nil, "BACKGROUND", nil, 1)
  sample.header.fill:SetTexture(WHITE)
  sample.header.fill:SetAllPoints(sample.header)
  Widgets.Paint(sample.header.fill, "meter.header")
  sample.title = sample.header:CreateFontString(nil, "OVERLAY")
  sample.title:SetFontObject(Theme.font("caption"))
  Widgets.TextColor(sample.title, "text.primary")
  sample.title:SetPoint("LEFT", sample.header, "LEFT", Theme.space[1], 0)
  sample.badge = UI.Badge:Create(sample.header, { variant = "accent", textKey = "BADGE_SAMPLE" })
  sample.badge:SetPoint("RIGHT", sample.header, "RIGHT", -Theme.space[1], 0)
  return sample
end

local sample

local function meterOff()
  return not meterOn()
end

local function previewRows()
  return {
    { type = "custom", visible = meterOff,
      create = function(row)
        sample = Page.CreateSample(row)
        return sample
      end,
      layout = function(s) return s:Refresh() end },
    { type = "info", labelKey = "THREAT_PREVIEW_ON", visible = meterOn,
      desc = function()
        if M.db.meter.showWhen == "always" then return L.THREAT_PREVIEW_ON_ALWAYS end
        return L.THREAT_PREVIEW_ON_COMBAT
      end },
  }
end

function Page:GetSample()
  return sample
end

-- Puts the meter back where it starts (the lock stays).
function Page.ResetPlace()
  local meter = Threat.Meter:GetFrame()
  if meter then return meter:ResetPlace() end
  local place, default = M.db.place, Threat.Meter.DEFAULT_PLACE
  place.point, place.relPoint, place.x, place.y = default.point, default.relPoint, default.x, default.y
end

-- Every card in page order.
function Page.Groups()
  local locked = function() return not meterOn() end
  return {
    { id = "preview", titleKey = "THREAT_PREVIEW", rows = previewRows() },
    { id = "meter", titleKey = "THREAT_METER_CARD", descKey = "THREAT_METER_DESC", icon = "target",
      switch = { get = meterOn, set = write("meter.enabled") },
      rows = {
        UI.SettingRows.OtherAddons(function() return M:OtherAddons() end, "THREAT_OTHER", function() write("meter.enabled")(false) end),
        { type = "segmented", labelKey = "THREAT_SHOW_WHEN",
          options = {
            { value = "combat", textKey = "THREAT_SHOW_COMBAT" },
            { value = "always", textKey = "THREAT_SHOW_ALWAYS" },
          },
          get = function() return M.db.meter.showWhen end, set = write("meter.showWhen") },
        { type = "range", labelKey = "THREAT_ROWS", min = 3, max = 10, step = 1,
          get = number("meter.rows", 5), set = write("meter.rows") },
        { type = "range", labelKey = "THREAT_WIDTH", min = 160, max = 360, step = 20, format = pixels,
          get = number("meter.width", 240), set = write("meter.width") },
        { type = "range", labelKey = "THREAT_ROW_HEIGHT", min = 16, max = 28, step = 2, format = pixels,
          get = number("meter.rowHeight", 20), set = write("meter.rowHeight") },
        { type = "segmented", labelKey = "THREAT_VALUE", descKey = "THREAT_VALUE_DESC",
          options = {
            { value = "percent", textKey = "THREAT_VALUE_PERCENT" },
            { value = "both", textKey = "THREAT_VALUE_POINTS" },
          },
          get = function() return M.db.meter.value end, set = write("meter.value") },
        { type = "toggle", labelKey = "THREAT_PETS", descKey = "THREAT_PETS_DESC",
          get = function() return M.db.meter.pets ~= false end, set = write("meter.pets") },
        { type = "toggle", labelKey = "THREAT_MOBS", descKey = "THREAT_MOBS_DESC",
          get = function() return M.db.meter.mobs ~= false end, set = write("meter.mobs") },
        { type = "range", labelKey = "THREAT_MOB_ROWS", min = 1, max = 6, step = 1,
          get = number("meter.mobRows", 3), set = write("meter.mobRows"),
          enabled = function() return M.db.meter.mobs ~= false end },
        { type = "toggle", labelKey = "INFOBAR_LOCK", descKey = "THREAT_LOCK_DESC",
          get = function() return M.db.place.locked == true end, set = write("place.locked") },
        { type = "range", labelKey = "INFOBAR_SCALE", min = 70, max = 150, step = 5, format = UI.Slider.Percent,
          get = function() return math_floor((tonumber(M.db.meter.scale) or 1) * 100 + 0.5) end,
          set = function(percent) ns.DB:Set(PATH .. "meter.scale", percent / 100) end },
        { type = "range", labelKey = "INFOBAR_BACKGROUND", min = 0, max = 100, step = 5, format = UI.Slider.Percent,
          get = number("meter.background", 70), set = write("meter.background") },
        { type = "button", labelKey = "THREAT_PREVIEW", descKey = "THREAT_PREVIEW_DESC", buttonKey = "THREAT_PREVIEW_BUTTON",
          onClick = function() Threat.Meter:SetPreview(not Threat.Meter:IsPreview()) end },
        { type = "button", labelKey = "INFOBAR_RESET_PLACE", descKey = "THREAT_RESET_PLACE_DESC", buttonKey = "ACTION_RESET",
          onClick = function() Page.ResetPlace() end },
        { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "THREAT_SAFE_MODE_DESC",
          visible = function() return ns.Integrations:IsSafeMode() end },
      } },
    { id = "warn", titleKey = "THREAT_WARN_CARD", descKey = "THREAT_WARN_DESC", icon = "alert", locked = locked,
      switch = { get = function() return M.db.warn.enabled ~= false end, set = write("warn.enabled") },
      rows = {
        { type = "range", labelKey = "THREAT_WARN_AT", descKey = "THREAT_WARN_AT_DESC", min = 50, max = 100, step = 5,
          format = UI.Slider.Percent, get = number("warn.at", 90), set = write("warn.at") },
        { type = "toggle", labelKey = "THREAT_WARN_SOUND", descKey = "THREAT_WARN_SOUND_DESC",
          get = function() return M.db.warn.sound ~= false end, set = write("warn.sound") },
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
  frame = UI.CardPage:Create(parent, { titleKey = "MODULE_THREAT_TITLE", subtitleKey = "THREAT_SUBTITLE", groups = Page.Groups() })
  return frame
end

-- While shown: settings, safe mode and addons that load later (the other-addon line). Leaving the
-- page ends the preview.
function M:OnPageShow()
  if frame then frame:Listen(LISTEN_OWNER, { "ADDON_LOADED" }) end
end

function M:OnPageHide()
  if frame then frame:Unlisten(LISTEN_OWNER) end
  if Threat.Meter:IsPreview() then Threat.Meter:SetPreview(false) end
end
