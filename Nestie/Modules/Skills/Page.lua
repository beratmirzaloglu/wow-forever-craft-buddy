-- Skills page (docs/17-FEATURE-SKILLS.md "Sayfa", mockup "Yetenekler"): the missing buff reminder's
-- settings as setting cards (UI/Shell/CardPage.lua):
--
--   Skills
--   Reminders for your buffs and abilities
--   ┌ MISSING BUFFS ─────────────────────────────────── [●] ┐
--   │ Icon size · Position [Move] · Warn before they run out │
--   │ Show in combat · while mounted · while resting          │
--   └────────────────────────────────────────────────────────┘
--   ┌ MY BUFFS ──────────────┐ ┌ GROUP BUFFS ───────────┐
--   │ [▣] Arcane Intellect [●] │ │ [▣] Arcane Intellect [●] │   one row per buff the player knows,
--   │ [▣] Frost Armor      [●] │ │     mana users only      │   named and drawn by the client
--   └────────────────────────┘ └────────────────────────┘
--   ┌ WEAPON ENCHANTS ───────┐ ┌ TRACKING ABILITIES ────┐
--   │ [▣] Poisons          [●] │ │ [▣] Find Herbs       [●] │   off in the minimap's tracking menu (P30-6)
--   └────────────────────────┘ └────────────────────────┘
--   ┌ ADDED BY HAND ─────────┐
--   │ [ Drop a spell or item ] │   (UI.ItemDropList, spells too)
--   └────────────────────────┘
--
-- Every card but the first is dimmed while the reminder is off. Choices are the character's
-- (M:SetOn, M:AddCustom), the rest the account's (DB:Set); both tell NESTIE_SETTINGS_CHANGED.
local ADDON_NAME, ns = ...

local L = ns.L
local UI = ns.UI
local ipairs, select, tonumber, math_floor = ipairs, select, tonumber, math.floor

local Skills = ns.Modules.Skills
local M, Display = Skills.Module, Skills.Display

local Page = {}
Skills.Page = Page

local LISTEN_OWNER = "Skills.Page"
local PATH = M.PATH

local frame -- the built page, nil until it is first shown

local function write(key)
  return function(value) ns.DB:Set(PATH .. key, value) end
end

local function reminderOff()
  return M.db.buffs.enabled ~= true
end

-- The class's entries of one kind ("self" | "group" | "weapon" | "track"), the ones for every class too.
local function defsOf(kind)
  local out = {}
  local class = ns.Services.Player:GetClass()
  for _, def in ipairs(ns.Data.Buffs) do
    if Skills.ForClass(def, class) and def[kind] then out[#out + 1] = def end
  end
  return out
end

local function anyKnown(kind)
  for _, def in ipairs(defsOf(kind)) do
    if M:IsKnown(def.id) then return true end
  end
  return false
end

local HANDS = { both = "BUFFS_HANDS_BOTH", main = "BUFFS_HANDS_MAIN" }

-- One switch per buff: the client's name and icon, shown once the player knows it.
local NONE = { track = { "BUFFS_TRACKING_NONE", "BUFFS_TRACKING_NONE_DESC" } }

local function buffRows(kind)
  local rows = {}
  for _, def in ipairs(defsOf(kind)) do
    local descKey = (kind == "group" and def.manaOnly and "BUFFS_MANA_ONLY") or (kind == "weapon" and HANDS[def.hands]) or nil
    rows[#rows + 1] = { type = "toggle", descKey = descKey,
      label = function() return (M:DefDisplay(def)) end,
      icon = function() return select(2, M:DefDisplay(def)) end,
      visible = function() return M:IsKnown(def.id) end,
      get = function() return M:IsOn(kind, def) end,
      set = function(on) M:SetOn(kind, def, on) end }
  end
  local none = NONE[kind] or { "BUFFS_NONE_KNOWN", "BUFFS_NONE_KNOWN_DESC" }
  rows[#rows + 1] = { type = "info", labelKey = none[1], descKey = none[2],
    visible = function() return not anyKnown(kind) end }
  return rows
end

local function customRow()
  return { type = "custom",
    create = function(row)
      return UI.ItemDropList:Create(row, {
        spells = true, dropKey = "BUFFS_CUSTOM_DROP", emptyKey = "BUFFS_CUSTOM_EMPTY",
        onDrop = function(id, _, kind) M:AddCustom(kind, id) end,
        onRemove = function(id, kind) M:RemoveCustom(kind, id) end,
      })
    end,
    layout = function(list, locked)
      list:SetItems(M:GetCustom())
      list:SetEnabled(not locked)
      return list:GetHeight()
    end }
end

local function expiringText(minutes)
  if minutes == 0 then return L.BUFFS_EXPIRING_OFF end
  return L:F("BUFFS_MINUTES_LONG", { n = minutes })
end

-- Every card in page order.
function Page.Groups()
  return {
    { id = "buffs", titleKey = "BUFFS_TITLE", descKey = "BUFFS_DESC", icon = "spark",
      switch = { get = function() return not reminderOff() end, set = write("buffs.enabled") },
      rows = {
        UI.SettingRows.OtherAddons(function() return M:OtherAddons() end, "BUFFS_OTHER", function() write("buffs.enabled")(false) end),
        { type = "range", labelKey = "BUFFS_SIZE", min = 24, max = 64, step = 4,
          get = function() return tonumber(M.db.buffs.size) or 36 end, set = write("buffs.size") },
        { type = "button", labelKey = "BUFFS_POSITION", buttonKey = "BUFFS_MOVE",
          desc = function() return Display:IsEditing() and L.BUFFS_POSITION_EDITING or L.BUFFS_POSITION_DESC end,
          onClick = function()
            Display:SetEditing(not Display:IsEditing())
            if frame then frame:Schedule() end
          end },
        { type = "range", labelKey = "BUFFS_EXPIRING", descKey = "BUFFS_EXPIRING_DESC", min = 0, max = 10, step = 1,
          format = expiringText,
          get = function() return math_floor((tonumber(M.db.buffs.expiring) or 0) / 60 + 0.5) end,
          set = function(minutes) ns.DB:Set(PATH .. "buffs.expiring", minutes * 60) end },
        { type = "toggle", labelKey = "BUFFS_IN_COMBAT", descKey = "BUFFS_IN_COMBAT_DESC",
          get = function() return M.db.buffs.inCombat == true end, set = write("buffs.inCombat") },
        { type = "toggle", labelKey = "BUFFS_MOUNTED",
          get = function() return M.db.buffs.mounted == true end, set = write("buffs.mounted") },
        { type = "toggle", labelKey = "BUFFS_RESTING", descKey = "BUFFS_RESTING_DESC",
          get = function() return M.db.buffs.resting ~= false end, set = write("buffs.resting") },
      } },
    { id = "self", titleKey = "BUFFS_SELF", locked = reminderOff, rows = buffRows("self"),
      visible = function() return #defsOf("self") > 0 end },
    { id = "group", titleKey = "BUFFS_GROUP", locked = reminderOff, rows = buffRows("group"),
      visible = function() return #defsOf("group") > 0 end },
    { id = "weapon", titleKey = "BUFFS_WEAPON", locked = reminderOff, rows = buffRows("weapon"),
      visible = function() return #defsOf("weapon") > 0 end },
    { id = "track", titleKey = "BUFFS_TRACKING", descKey = "BUFFS_TRACKING_DESC", icon = "compass", locked = reminderOff,
      rows = buffRows("track") },
    { id = "custom", titleKey = "BUFFS_CUSTOM", locked = reminderOff, rows = { customRow() } },
    { id = "general", titleKey = "SETTINGS_GENERAL", rows = {
        { type = "info", labelKey = "BUFFS_NO_CAST", descKey = "BUFFS_NO_CAST_DESC" },
        { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "BUFFS_SAFE_MODE_DESC",
          visible = function() return ns.Integrations:IsSafeMode() end },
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
  frame = UI.CardPage:Create(parent, { titleKey = "MODULE_SKILLS_TITLE", subtitleKey = "SKILLS_SUBTITLE", groups = Page.Groups() })
  return frame
end

-- While shown: settings, safe mode, newly learned spells (a buff row appears), a new tracking ability and
-- addons that load later (the other-addon line).
function M:OnPageShow()
  if frame then frame:Listen(LISTEN_OWNER, { "SPELLS_CHANGED", "ADDON_LOADED", "MINIMAP_UPDATE_TRACKING" }) end
end

-- Leaving the page ends "Move".
function M:OnPageHide()
  if frame then frame:Unlisten(LISTEN_OWNER) end
  Display:SetEditing(false)
end
