-- Info Bar page (docs/16-FEATURE-INFOBAR.md "Sayfa", mockup "Bilgi çubuğu"): the module's settings as
-- setting cards (UI/Shell/CardPage.lua), under a live preview of the bar (Preview.lua, P23-16):
--
--   Info Bar
--   Coordinates, gold, durability, latency and FPS in one line
--   ┌ PREVIEW ──────────────────────────────────────────────┐
--   │ [⌖ 28.7, 70.6  ◎ 2g 2s  ⛨ 87%]  [+ Bags] [+ Clock]      │
--   └───────────────────────────────────────────────────────┘
--   ┌ BAR ───────────────────────────────────────────── [●] ┐
--   │ Lock · Scale · Background · Hide in combat · Reset position │
--   └───────────────────────────────────────────────────────┘
--   ┌ ELEMENTS ─────────────────────────────────────────────┐
--   │ [●] ⌖ Coordinates                               ▲ ▼  │
--   │ [●] ◎ Gold                                      ▲ ▼  │   (UI.SortableList)
--   └───────────────────────────────────────────────────────┘
--   ┌ ELEMENT OPTIONS ──────────────────────────────────────┐
--   │ Durability [All items | Weakest] · Gold only · 24-hour clock │
--   └───────────────────────────────────────────────────────┘
--
-- The bar card's switch shows the bar; while off every card is dimmed and locked. Every change goes
-- through DB:Set, so the bar and the page hear CRAFTBUDDY_SETTINGS_CHANGED.
local ADDON_NAME, ns = ...

local L = ns.L
local UI = ns.UI
local Util = ns.Util
local ipairs, math_floor, tonumber = ipairs, math.floor, tonumber

local InfoBar = ns.Modules.InfoBar
local Logic, M = InfoBar.Logic, InfoBar.Module

local Page = {}
InfoBar.Page = Page

local LISTEN_OWNER = "InfoBar.Page"
local PATH = M.PATH
Page.TICK = 1 -- the preview's values while the page shows

local frame -- the built page, nil until it is first shown
local preview -- the preview card's strip
local ticker

local function write(key)
  return function(value) ns.DB:Set(PATH .. key, value) end
end

local function barOn()
  return M.db.bar.enabled == true
end

-- The elements card's list: every element in bar order, with its glyph and switch.
local function elementEntries()
  local entries, shown = {}, M.db.elements.shown
  for _, id in ipairs(Logic.NormalizeOrder(M.db.elements.order)) do
    entries[#entries + 1] = { id = id, icon = InfoBar.Bar.ELEMENTS[id].icon, textKey = "INFOBAR_ELEMENT_" .. id:upper(),
      on = shown[id] == true }
  end
  return entries
end

local function elementsRow()
  return { type = "custom",
    create = function(row)
      local list = UI.SortableList:Create(row, {
        onToggle = function(id, on) M:SetShown(id, on) end,
        onMove = function(id, delta) M:MoveElement(id, delta) end,
      })
      return list
    end,
    layout = function(list, locked)
      list:SetEnabled(not locked)
      list:SetEntries(elementEntries())
      return list:GetHeight()
    end }
end

local function previewRow()
  return { type = "custom",
    create = function(row)
      preview = InfoBar.Preview.Create(row)
      return preview
    end,
    layout = function(strip, locked) return strip:Refresh(locked) end }
end

-- Puts the bar back at the top centre (the lock stays).
function Page.ResetPlace()
  local bar = InfoBar.Bar:GetFrame()
  if bar then return bar:ResetPlace() end
  local place, default = M.db.place, InfoBar.Bar.DEFAULT_PLACE
  place.point, place.relPoint, place.x, place.y = default.point, default.relPoint, default.x, default.y
end

-- Every card in page order.
function Page.Groups()
  local locked = function() return not barOn() end
  return {
    { id = "preview", titleKey = "INFOBAR_PREVIEW_TITLE", rows = { previewRow() }, locked = locked },
    { id = "bar", titleKey = "INFOBAR_BAR_TITLE", descKey = "INFOBAR_BAR_DESC", icon = "bars",
      switch = { get = barOn, set = write("bar.enabled") },
      rows = {
        UI.SettingRows.OtherAddons(function() return M:OtherAddons() end, "INFOBAR_OTHER", function() write("bar.enabled")(false) end),
        { type = "toggle", labelKey = "INFOBAR_LOCK", descKey = "INFOBAR_LOCK_DESC",
          get = function() return M.db.place.locked == true end, set = write("place.locked") },
        { type = "range", labelKey = "INFOBAR_SCALE", min = 70, max = 150, step = 5, format = UI.Slider.Percent,
          get = function() return math_floor(Logic.ClampScale(M.db.bar.scale) * 100 + 0.5) end,
          set = function(percent) ns.DB:Set(PATH .. "bar.scale", percent / 100) end },
        { type = "range", labelKey = "INFOBAR_BACKGROUND", min = 0, max = 100, step = 5, format = UI.Slider.Percent,
          get = function() return tonumber(M.db.bar.background) or 85 end, set = write("bar.background") },
        { type = "segmented", labelKey = "INFOBAR_OUTLINE", descKey = "INFOBAR_OUTLINE_DESC",
          options = {
            { value = "auto", textKey = "INFOBAR_OUTLINE_AUTO" }, { value = "on", textKey = "INFOBAR_OUTLINE_ON" },
            { value = "off", textKey = "INFOBAR_OUTLINE_OFF" },
          },
          get = function() return M.db.bar.textOutline or "auto" end, set = write("bar.textOutline") },
        { type = "toggle", labelKey = "INFOBAR_DIVIDERS", descKey = "INFOBAR_DIVIDERS_DESC",
          get = function() return M.db.bar.dividers == true end, set = write("bar.dividers") },
        { type = "range", labelKey = "INFOBAR_DIVIDER_WIDTH", min = 1, max = 4, step = 1,
          format = function(v) return L:F("VALUE_PX", { value = v }) end,
          get = function() return Logic.DividerWidth(M.db.bar.dividerWidth) end, set = write("bar.dividerWidth"),
          visible = function() return M.db.bar.dividers == true end },
        { type = "toggle", labelKey = "INFOBAR_HIDE_IN_COMBAT",
          get = function() return M.db.bar.hideInCombat == true end, set = write("bar.hideInCombat") },
        { type = "button", labelKey = "INFOBAR_RESET_PLACE", descKey = "INFOBAR_RESET_PLACE_DESC", buttonKey = "ACTION_RESET",
          onClick = function() Page.ResetPlace() end },
      } },
    { id = "elements", titleKey = "INFOBAR_ELEMENTS_TITLE", rows = { elementsRow() }, locked = locked },
    { id = "options", titleKey = "INFOBAR_OPTIONS_TITLE", locked = locked, rows = {
        { type = "segmented", labelKey = "INFOBAR_ELEMENT_DURABILITY", descKey = "INFOBAR_DURABILITY_MODE_DESC",
          options = {
            { value = "overall", textKey = "INFOBAR_DURABILITY_OVERALL" },
            { value = "lowest", textKey = "INFOBAR_DURABILITY_LOWEST" },
          },
          get = function() return M.db.durabilityMode end, set = write("durabilityMode") },
        { type = "toggle", labelKey = "INFOBAR_CLOCK_24",
          get = function() return M.db.clock24 ~= false end, set = write("clock24") },
        { type = "select", labelKey = "INFOBAR_CLOCK_SHOW", descKey = "INFOBAR_CLOCK_SHOW_DESC",
          options = {
            { value = "local", textKey = "INFOBAR_CLOCK_LOCAL" }, { value = "realm", textKey = "INFOBAR_CLOCK_REALM" },
            { value = "both", textKey = "INFOBAR_CLOCK_BOTH" },
          },
          get = function() return M.db.clockShow or "local" end, set = write("clockShow") },
        { type = "segmented", labelKey = "INFOBAR_XP_MODE", descKey = "INFOBAR_XP_MODE_DESC",
          options = {
            { value = "percent", textKey = "INFOBAR_XP_PERCENT" },
            { value = "level", textKey = "INFOBAR_XP_LEVEL" },
          },
          get = function() return M.db.xpMode end, set = write("xpMode") },
      } },
  }
end

function Page:GetFrame()
  return frame
end

function Page:GetPreview()
  return preview
end

local function tick()
  if preview and preview:IsVisible() and preview:Tick() and frame then frame:Schedule() end
end

-- The cards the window's search looks through (P23-17).
function M:GetSearchGroups()
  return Page.Groups()
end

function M:CreatePage(parent)
  frame = UI.CardPage:Create(parent, { titleKey = "MODULE_INFOBAR_TITLE", subtitleKey = "INFOBAR_SUBTITLE", groups = Page.Groups() })
  return frame
end

-- While shown: settings, safe mode and addons that load later (the other-addon line).
-- The preview's values follow once a second.
function M:OnPageShow()
  if frame then frame:Listen(LISTEN_OWNER, { "ADDON_LOADED" }) end
  if not ticker then ticker = C_Timer.NewTicker(Page.TICK, function() Util.SafeCallAs("infobar:preview", tick) end) end
end

function M:OnPageHide()
  if frame then frame:Unlisten(LISTEN_OWNER) end
  if ticker then
    ticker:Cancel()
    ticker = nil
  end
end

-- The preview's ticker runs (tests).
function Page:IsTicking()
  return ticker ~= nil
end
