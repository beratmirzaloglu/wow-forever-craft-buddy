-- Quests page (docs/15-FEATURE-QUESTS.md "Sayfa", mockup "Görevler"): the module's settings as setting
-- cards (UI/Shell/CardPage.lua):
--
--   Quests
--   Nestie helps at quest givers and out in the world
--   ┌ AUTO-ACCEPT ───────────────────────────────────── [●] ┐
--   │ Skip grey quests                                   [●] │
--   │ Accept shared quests                               [ ] │
--   │ Start escort quests                                [ ] │
--   └───────────────────────────────────────────────────────┘
--   ┌ AUTO TURN-IN ──────────────────────────────────── [●] ┐
--   │ Quests that cost gold                              [ ] │
--   │ Reward choice: left to you                             │
--   └───────────────────────────────────────────────────────┘
--   ┌ QUEST MARKS ON NAMEPLATES ─────────────────────── [●] ┐
--   │ Kill targets · Loot targets · Number left               │
--   │ Place [Left | Right | Above] · Size · Distance          │
--   │ Orange health bar                                  [ ] │
--   └───────────────────────────────────────────────────────┘
--   ┌ GENERAL ──────────────────────────────────────────────┐
--   │ Hold Shift to skip                                     │
--   └───────────────────────────────────────────────────────┘
--
-- The cards are feature cards (25 §4.1) in two sections, At quest givers (accept, turn-in, rewards)
-- and In the world (nameplate marks), then General. A card's switch turns its feature on; while off
-- the card folds to its header. A loaded addon that automates quests too (Questie, Leatrix Plus …)
-- gets a warning band in the General card, one that marks nameplates or rewards too (Questie) one in
-- that card, its button turning Nestie's side off; one that draws the nameplates (EllesmereUI,
-- Plater …) a line saying the tint stays off its bars. Every change goes through DB:Set, so the page
-- hears NESTIE_SETTINGS_CHANGED.
local ADDON_NAME, ns = ...

local L = ns.L
local UI = ns.UI
local tonumber, table_concat = tonumber, table.concat

local Quests = ns.Modules.Quests
local M = Quests.Module

local Page = {}
Quests.Page = Page

local LISTEN_OWNER = "Quests.Page"
local PATH = "modules.Quests."

local frame -- the built page, nil until it is first shown

local function write(key)
  return function(value) ns.DB:Set(PATH .. key, value) end
end

local function pixels(value)
  return L:F("VALUE_PX", { value = value })
end

local function toggle(labelKey, descKey, key)
  return { type = "toggle", labelKey = labelKey, descKey = descKey,
    get = function()
      local group, field = key:match("^(%w+)%.(%w+)$")
      return M.db[group][field] == true
    end,
    set = write(key) }
end

-- Every card in page order.
function Page.Groups()
  local GIVERS, WORLD = "QUESTS_SECTION_GIVERS", "QUESTS_SECTION_WORLD"
  local function other(kind, key, turnOff)
    return UI.SettingRows.OtherAddons(function() return M:OtherAddons(kind) end, key, turnOff)
  end
  return {
    { id = "accept", titleKey = "QUESTS_ACCEPT_TITLE", descKey = "QUESTS_ACCEPT_DESC", icon = "quest", section = GIVERS,
      switch = { get = function() return M.db.accept.enabled == true end, set = write("accept.enabled") },
      rows = {
        toggle("QUESTS_SKIP_TRIVIAL", "QUESTS_SKIP_TRIVIAL_DESC", "accept.skipTrivial"),
        toggle("QUESTS_SHARED", "QUESTS_SHARED_DESC", "accept.shared"),
        toggle("QUESTS_ESCORT", "QUESTS_ESCORT_DESC", "accept.escort"),
      } },
    { id = "turnIn", titleKey = "QUESTS_TURNIN_TITLE", descKey = "QUESTS_TURNIN_DESC", icon = "check", section = GIVERS,
      switch = { get = function() return M.db.turnIn.enabled == true end, set = write("turnIn.enabled") },
      rows = {
        toggle("QUESTS_PAY_GOLD", "QUESTS_PAY_GOLD_DESC", "turnIn.payGold"),
        { type = "info", labelKey = "QUESTS_REWARD_CHOICE", descKey = "QUESTS_REWARD_CHOICE_DESC" },
      } },
    { id = "rewards", titleKey = "QUESTS_REWARDS_TITLE", section = GIVERS, rows = {
        other("rewards", "QUESTS_OTHER_REWARDS", function() write("rewards.value")(false) end),
        toggle("QUESTS_REWARD_VALUE", "QUESTS_REWARD_VALUE_DESC", "rewards.value"),
        { type = "info", labelKey = "QUESTS_REWARD_UPGRADES", descKey = "QUESTS_REWARD_UPGRADES_DESC",
          visible = function() return ns.Compat.IsAddOnLoaded("Pawn") end },
      } },
    { id = "nameplates", titleKey = "QUESTS_NAMEPLATES_TITLE", descKey = "QUESTS_NAMEPLATES_DESC", icon = "target", section = WORLD,
      switch = { get = function() return M.db.nameplates.enabled == true end, set = write("nameplates.enabled") },
      rows = {
        other("nameplates", "QUESTS_OTHER_NAMEPLATES", function() write("nameplates.enabled")(false) end),
        toggle("QUESTS_MARK_KILL", "QUESTS_MARK_KILL_DESC", "nameplates.kill"),
        toggle("QUESTS_MARK_LOOT", "QUESTS_MARK_LOOT_DESC", "nameplates.loot"),
        toggle("QUESTS_MARK_COUNT", "QUESTS_MARK_COUNT_DESC", "nameplates.count"),
        { type = "segmented", labelKey = "QUESTS_MARK_POSITION",
          options = {
            { value = "left", textKey = "QUESTS_POS_LEFT" },
            { value = "right", textKey = "QUESTS_POS_RIGHT" },
            { value = "top", textKey = "QUESTS_POS_TOP" },
          },
          get = function() return M.db.nameplates.position end, set = write("nameplates.position") },
        { type = "range", labelKey = "QUESTS_MARK_SIZE", min = 12, max = 24, step = 2,
          get = function() return tonumber(M.db.nameplates.size) or 16 end, set = write("nameplates.size") },
        { type = "range", labelKey = "QUESTS_MARK_OFFSET", descKey = "QUESTS_MARK_OFFSET_DESC", min = 0, max = 24, step = 2,
          format = pixels, get = function() return tonumber(M.db.nameplates.offset) or 8 end, set = write("nameplates.offset") },
        toggle("QUESTS_MARK_TINT", "QUESTS_MARK_TINT_DESC", "nameplates.tint"),
        { type = "info", labelKey = "QUESTS_TINT_OTHER_TITLE",
          desc = function() return L:F("QUESTS_TINT_OTHER_PLATES", { addons = table_concat(M:OtherAddons("plates"), L.LIST_COMMA) }) end,
          visible = function() return #M:OtherAddons("plates") > 0 end },
      } },
    { id = "general", titleKey = "SETTINGS_GENERAL", section = "SETTINGS_GENERAL", rows = {
        other("automation", "QUESTS_OTHER_AUTOMATION", function()
          write("accept.enabled")(false)
          write("turnIn.enabled")(false)
        end),
        { type = "info", labelKey = "QUESTS_SHIFT_SKIP", descKey = "QUESTS_SHIFT_SKIP_DESC" },
        { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "QUESTS_SAFE_MODE_DESC",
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
  frame = UI.CardPage:Create(parent, { titleKey = "MODULE_QUESTS_TITLE", subtitleKey = "QUESTS_SUBTITLE", groups = Page.Groups() })
  return frame
end

-- While shown: settings, safe mode and addons that load later (the other-addon line).
function M:OnPageShow()
  if frame then frame:Listen(LISTEN_OWNER, { "ADDON_LOADED" }) end
end

function M:OnPageHide()
  if frame then frame:Unlisten(LISTEN_OWNER) end
end
