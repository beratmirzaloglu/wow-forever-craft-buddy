-- Conveniences page (docs/13-FEATURE-CONVENIENCES.md "Sayfa", 04 §4.6b, 25 §4, mockup "Kolaylıklar"): the
-- one place for the module's settings, as feature cards (UI/Shell/SettingRows.lua) in sections:
--
--   Conveniences
--   CraftBuddy handles it at vendors, when you loot and when someone asks
--   [At vendors|Loot|Social|General]
--   AT VENDORS ────────────────────────────────────────────
--   ┌ [⚒] Auto-repair                                 [●] ┐
--   │      Repairs your gear when you open a vendor       │
--   │ Pay with                [Guild first|Guild only|My gold] │
--   │ Keep at least                        ──●────── 25 gold │
--   └──────────────────────────────────────────────────────┘
--   ┌ [▢] Auto-sell junk                              [ ] ┐   switched off: only the header
--   └──────────────────────────────────────────────────────┘
--   … Best food at vendors · LOOT: Fast loot, Confirm bind-on-pickup loot · SOCIAL: Decline
--   duels, Accept group invites, Accept resurrection · GAME: Sound follows your device, Mouse circle, Game bars
--   (stance, pet, bag, micro menu … each Shown / On hover / Hidden in combat / Hidden) · GENERAL
--
-- A card's switch turns its feature on; while off the card folds to its header. The guild choices are
-- locked outside a guild and without the rank's repair right, the description says what happens then.
-- A loaded addon that does the same (Scrap, Leatrix Plus …) gets a warning band whose button turns
-- CraftBuddy's side off. Every change goes through M:Write, so the page (and the module) hear
-- CRAFTBUDDY_SETTINGS_CHANGED.
local ADDON_NAME, ns = ...

local L = ns.L
local Compat = ns.Compat
local UI = ns.UI
local ipairs, pairs, type, table_sort = ipairs, pairs, type, table.sort

local Conveniences = ns.Modules.Conveniences
local Logic, M = Conveniences.Logic, Conveniences.Module

local Page = {}
Conveniences.Page = Page

local LISTEN_OWNER = "Conveniences.Page"
local PATH = "modules.Conveniences."

local frame -- the built page, nil until it is first shown

---------------------------------------------------------------------------
-- Groups
---------------------------------------------------------------------------

local function write(key)
  return function(value) M:Write(key, value) end
end

-- Why the guild bank cannot pay now (a locale key), or nil when it can be chosen.
function Page.GuildBlock()
  local guild = Compat.GetGuildRepairInfo()
  if not guild.inGuild then return "CONV_NO_GUILD" end
  if not guild.canRepair then return "CONV_NO_RIGHT" end
end

local function sourceDesc()
  local block = Page.GuildBlock()
  local source = M:Settings().repair.source
  if block and source == "guildOnly" then return L:F("CONV_SOURCE_NOTHING", { reason = L[block] }) end
  if block and source ~= "own" then return L:F("CONV_SOURCE_FALLBACK", { reason = L[block] }) end
  return L.CONV_REPAIR_SOURCE_DESC
end

-- The "keep at least" slider's value: "Off" or "25 gold".
local function keepText(gold)
  if gold <= 0 then return L.CONV_KEEP_OFF end
  return L:F("CONV_KEEP_GOLD", { n = gold })
end

-- The band about other addons doing the same; shown only while one is loaded. Its button turns the
-- feature off here.
local function otherRow(feature, key, card)
  return UI.SettingRows.OtherAddons(function() return M:OtherAddons(feature) end, key,
    function() M:Write((card or feature) .. ".enabled", false) end)
end

-- Item IDs of a junk list in ID order.
local function listed(set)
  local ids = {}
  for id in pairs(set) do ids[#ids + 1] = id end
  table_sort(ids)
  return ids
end

-- "NEVER SELL · 2" and its item list; a drop moves the item onto this list.
local function listRow(list, titleKey, emptyKey)
  return { type = "custom",
    create = function(row)
      local box = CreateFrame("Frame", nil, row)
      box.header = UI.SectionHeader:Create(box, { textKey = titleKey, count = 0 })
      box.header:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
      box.header:SetPoint("RIGHT", box, "RIGHT", 0, 0)
      box.items = UI.ItemDropList:Create(box, {
        dropKey = "ITEMLIST_DROP", emptyKey = emptyKey,
        onDrop = function(itemID) M:SetListed(itemID, list) end,
        onRemove = function(itemID) M:SetListed(itemID, nil) end,
      })
      box.items:SetPoint("TOPLEFT", box.header, "BOTTOMLEFT", 0, -UI.Theme.space[1])
      box.items:SetPoint("RIGHT", box, "RIGHT", 0, 0)
      box.list = list
      return box
    end,
    layout = function(box, locked)
      local ids = listed(M:Settings().junk[list])
      box.header:SetCount(#ids)
      box.items:SetItems(ids)
      box.items:SetEnabled(not locked)
      local height = box.header:GetHeight() + UI.Theme.space[1] + box.items:GetHeight()
      box:SetHeight(height)
      return height
    end }
end

-- The upgrade sources for the reward marks: Automatic, then every source CraftBuddy knows (ForeverGear, Pawn,
-- Forever Leveling BiS, OneForAll).
function Page.UpgradeOptions()
  local options = { { value = "auto", textKey = "CONV_REWARDS_AUTO" } }
  for _, src in ipairs(ns.Services.Upgrades:List()) do
    options[#options + 1] = { value = src.id, text = src.labelKey and L[src.labelKey] or src.label }
  end
  return options
end

-- The game bars' modes (Bars.lua): four do not fit a segmented control, so each piece picks from a dropdown.
local BAR_MODE_OPTIONS = {
  { value = "shown", textKey = "CONV_BARS_MODE_SHOWN" },
  { value = "mouseover", textKey = "CONV_BARS_MODE_MOUSEOVER" },
  { value = "combat", textKey = "CONV_BARS_MODE_COMBAT" },
  { value = "hidden", textKey = "CONV_BARS_MODE_HIDDEN" },
}

-- An action bar's row shows only when the client has that bar (Action Bar 6-8 may be missing on a client, V154).
local ACTION_BAR = {}
for _, piece in ipairs(Logic.ACTION_BARS) do ACTION_BAR[piece] = true end

-- "All action bars": each on its own, or one mode for all eight (then their own rows are locked and show it).
local ALL_ACTION_OPTIONS = { { value = "separate", textKey = "CONV_BARS_MODE_SEPARATE" } }
for _, option in ipairs(BAR_MODE_OPTIONS) do ALL_ACTION_OPTIONS[#ALL_ACTION_OPTIONS + 1] = option end

local function separate() return Conveniences.Bars:AllActionMode() == "separate" end

local function barRow(piece)
  local key = "CONV_BARS_" .. piece:upper()
  return { type = "select", labelKey = key, descKey = key .. "_DESC", options = BAR_MODE_OPTIONS,
    get = function() return Conveniences.Bars:ModeOf(piece) end, set = write("bars." .. piece),
    visible = ACTION_BAR[piece] and function() return Conveniences.Bars:FrameOf(piece) ~= nil end or nil,
    enabled = ACTION_BAR[piece] and separate or nil }
end

local function allActionRow()
  return { type = "select", labelKey = "CONV_BARS_ACTIONALL", descKey = "CONV_BARS_ACTIONALL_DESC",
    options = ALL_ACTION_OPTIONS, get = function() return Conveniences.Bars:AllActionMode() end,
    set = write("bars.actionAll"), visible = function() return Conveniences.Bars:FrameOf("action1") ~= nil end }
end

-- The game bars card's rows: the other addons, every piece, then what Edit Mode and safe mode do.
local function barRows()
  local rows = { otherRow("bars", "CONV_OTHER_BARS"), allActionRow() }
  for _, piece in ipairs(Logic.BAR_PIECES) do rows[#rows + 1] = barRow(piece) end
  rows[#rows + 1] = { type = "info", labelKey = "CONV_BARS_EDIT_MODE", descKey = "CONV_BARS_EDIT_MODE_DESC" }
  rows[#rows + 1] = { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "CONV_BARS_SAFE_MODE_DESC",
    visible = function() return ns.Integrations:IsSafeMode() end }
  return rows
end

local function relayout()
  if frame then frame:Relayout() end
end

-- The glows card's rows: the other addons, the kinds, combat and the wide angle, then the gather key.
local function glowRows()
  local Glows = Conveniences.Glows
  local KeyCapture = UI.KeyCapture
  local function glows() return M:Settings().glows end
  local function hasKey() local key = glows().key return type(key) == "string" and key ~= "" end
  return {
    UI.SettingRows.OtherAddons(function() return Glows:OtherAddons() end, "GLOWS_OTHER", function() M:Write("glows.enabled", false) end),
    { type = "toggle", labelKey = "GLOWS_QUEST", descKey = "GLOWS_QUEST_DESC", get = function() return glows().quest ~= false end,
      set = write("glows.quest") },
    { type = "toggle", labelKey = "GLOWS_ORE", get = function() return Glows.Switch("ore", true) end, set = write("glows.ore") },
    { type = "toggle", labelKey = "GLOWS_HERB", get = function() return Glows.Switch("herb", true) end, set = write("glows.herb") },
    { type = "toggle", labelKey = "GLOWS_CHEST", get = function() return glows().chest == true end, set = write("glows.chest") },
    { type = "toggle", labelKey = "GLOWS_COMBAT", descKey = "GLOWS_COMBAT_DESC",
      get = function() return glows().combat == true end, set = write("glows.combat") },
    { type = "toggle", labelKey = "GLOWS_WIDE", descKey = "GLOWS_WIDE_DESC",
      get = function() return glows().wide ~= false end, set = write("glows.wide") },
    -- the gather key (Glows.lua)
    { type = "value", labelKey = "GLOWS_KEY", descKey = "GLOWS_KEY_DESC",
      value = function()
        if KeyCapture:IsCapturing() then return L.FISHING_KEY_WAITING end
        return hasKey() and Compat.GetBindingText(glows().key) or L.FISHING_KEY_NONE
      end },
    { type = "button", labelKey = "GLOWS_SET_KEY", descKey = "ENCHANT_SET_KEY_DESC", buttonKey = "FISHING_SET_KEY_BUTTON",
      onClick = function()
        KeyCapture:Start(relayout, function(key) return Glows:SetKey(key) end)
        relayout()
      end },
    { type = "button", labelKey = "GLOWS_CLEAR_KEY", buttonKey = "ACTION_REMOVE",
      onClick = function() Glows:SetKey(nil); relayout() end, visible = hasKey },
    { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "GLOWS_SAFE_MODE_DESC",
      visible = function() return ns.Integrations:IsSafeMode() end },
  }
end

-- Every card in page order.
function Page.Groups()
  -- the page's tabs (user request 2026-11-22), named by the moment they work in (4.0, ADR-095): at vendors · when
  -- looting · in quests · when someone asks · on screen · General (its own tab: under every tab it read as part of
  -- each, 1.3.0-alpha.1 feedback)
  local VENDOR, QUESTS, SOCIAL, GAME = "CONV_SECTION_VENDOR", "CONV_SECTION_QUESTS", "CONV_SECTION_SOCIAL", "CONV_SECTION_GAME"
  local LOOT = "CONV_SECTION_LOOT"
  return {
    { id = "repair", titleKey = "CONV_REPAIR_TITLE", descKey = "CONV_REPAIR_DESC", icon = "hammer", section = VENDOR,
      switch = { get = function() return M:Settings().repair.enabled == true end, set = write("repair.enabled") },
      rows = {
        otherRow("repair", "CONV_OTHER_REPAIR"),
        { type = "segmented", labelKey = "CONV_REPAIR_SOURCE", desc = sourceDesc,
          options = {
            { value = "guildFirst", textKey = "CONV_SOURCE_GUILD_FIRST" },
            { value = "guildOnly", textKey = "CONV_SOURCE_GUILD_ONLY" },
            { value = "own", textKey = "CONV_SOURCE_OWN" },
          },
          get = function() return M:Settings().repair.source end, set = write("repair.source"),
          optionEnabled = function(value)
            if value == "own" then return true end
            local block = Page.GuildBlock()
            return block == nil, block
          end },
        { type = "range", labelKey = "CONV_REPAIR_KEEP", descKey = "CONV_REPAIR_KEEP_DESC",
          min = 0, max = Logic.KEEP_MAX, step = 1, format = keepText,
          get = function() return tonumber(M:Settings().repair.keep) or 0 end, set = write("repair.keep") },
      } },
    { id = "junk", titleKey = "CONV_JUNK_TITLE", descKey = "CONV_JUNK_DESC", icon = "bag", section = VENDOR,
      switch = { get = function() return M:Settings().junk.enabled == true end, set = write("junk.enabled") },
      rows = {
        otherRow("junk", "CONV_OTHER_JUNK"),
        { type = "toggle", labelKey = "CONV_JUNK_BUYBACK",
          desc = function() return L:F("CONV_JUNK_BUYBACK_DESC", { count = Logic.BUYBACK_SLOTS }) end,
          get = function() return M:Settings().junk.buybackSafe ~= false end, set = write("junk.buybackSafe") },
        listRow("never", "CONV_JUNK_NEVER", "CONV_JUNK_NEVER_EMPTY"),
        listRow("always", "CONV_JUNK_ALWAYS", "CONV_JUNK_ALWAYS_EMPTY"),
      } },
    -- The best food and drink at a vendor (Food.lua, P22-5)
    { id = "food", titleKey = "CONV_FOOD_TITLE", descKey = "CONV_FOOD_DESC", icon = "food", section = VENDOR,
      switch = { get = function() return M:Settings().food.enabled == true end, set = write("food.enabled") }, rows = {} },
    { id = "loot", titleKey = "CONV_LOOT_TITLE", descKey = "CONV_LOOT_DESC", icon = "bolt", section = LOOT,
      switch = { get = function() return M:Settings().loot.enabled == true end, set = write("loot.enabled") },
      rows = {
        otherRow("loot", "CONV_OTHER_LOOT"),
        { type = "info", labelKey = "CONV_LOOT_GAME_OFF", descKey = "CONV_LOOT_GAME_OFF_DESC",
          visible = function() return not Compat.IsAutoLootDefault() end },
      } },
    { id = "bop", titleKey = "CONV_BOP_TITLE", descKey = "CONV_BOP_DESC", icon = "lock", section = LOOT,
      switch = { get = function() return M:Settings().bop.enabled == true end, set = write("bop.enabled") },
      rows = {} },
    -- The glows (Glows.lua): from the Mining and Herbalism pages' settings on 2026-11-24 (user request)
    { id = "glows", titleKey = "GLOWS_CARD", descKey = "GLOWS_DESC", icon = "glow", section = LOOT,
      switch = { get = function() return M:Settings().glows.enabled == true end, set = write("glows.enabled") },
      rows = glowRows() },
    -- Quest automation (Quests.lua, ADR-093)
    { id = "questAccept", titleKey = "CONV_QUEST_ACCEPT_TITLE", descKey = "CONV_QUEST_ACCEPT_DESC", icon = "quest", section = QUESTS,
      switch = { get = function() return M:Settings().questAccept.enabled == true end, set = write("questAccept.enabled") },
      rows = { otherRow("questAccept", "CONV_OTHER_QUESTS") } },
    { id = "questTurnIn", titleKey = "CONV_QUEST_TURNIN_TITLE", descKey = "CONV_QUEST_TURNIN_DESC", icon = "check", section = QUESTS,
      switch = { get = function() return M:Settings().questTurnIn.enabled == true end, set = write("questTurnIn.enabled") },
      rows = { otherRow("questTurnIn", "CONV_OTHER_QUESTS") } },
    { id = "rewards", titleKey = "CONV_REWARDS_TITLE", descKey = "CONV_REWARDS_DESC", icon = "quest", section = QUESTS,
      switch = { get = function() return M:Settings().rewards.enabled == true end, set = write("rewards.enabled") },
      rows = {
        { type = "select", labelKey = "CONV_REWARDS_SOURCE", descKey = "CONV_REWARDS_SOURCE_DESC",
          options = Page.UpgradeOptions(),
          get = function() return M:Settings().rewards.source or "auto" end, set = write("rewards.source"),
          optionEnabled = function(value)
            if value == "auto" then return true end
            return ns.Services.Upgrades:IsAvailable(value), "CONV_REWARDS_SOURCE_MISSING"
          end },
        { type = "info", labelKey = "CONV_REWARDS_NOW", desc = function()
          local id = ns.Services.Upgrades:Resolve(M:Settings().rewards.source)
          return id and L:F("CONV_REWARDS_USING", { source = ns.Services.Upgrades:Name(id) }) or L.CONV_REWARDS_NONE
        end },
      } },
    -- Social answers (Social.lua, P22-4)
    { id = "duel", titleKey = "CONV_DUEL_TITLE", descKey = "CONV_DUEL_DESC", icon = "sword", section = SOCIAL,
      switch = { get = function() return M:Settings().duel.enabled == true end, set = write("duel.enabled") },
      rows = {} },
    { id = "invite", titleKey = "CONV_INVITE_TITLE", descKey = "CONV_INVITE_DESC", icon = "chat", section = SOCIAL,
      switch = { get = function() return M:Settings().invite.enabled == true end, set = write("invite.enabled") },
      rows = {
        { type = "segmented", labelKey = "CONV_INVITE_FROM", descKey = "CONV_INVITE_FROM_DESC",
          options = {
            { value = "friends", textKey = "CONV_INVITE_FRIENDS" },
            { value = "guild", textKey = "CONV_INVITE_GUILD" },
            { value = "both", textKey = "CONV_INVITE_BOTH" },
          },
          get = function() return M:Settings().invite.from end, set = write("invite.from") },
      } },
    { id = "resurrect", titleKey = "CONV_RESURRECT_TITLE", descKey = "CONV_RESURRECT_DESC", icon = "spark", section = SOCIAL,
      switch = { get = function() return M:Settings().resurrect.enabled == true end, set = write("resurrect.enabled") },
      rows = { otherRow("resurrect", "CONV_OTHER_RESURRECT") } },
    -- The sound follows the computer's output device (Audio.lua)
    { id = "audio", titleKey = "CONV_AUDIO_TITLE", descKey = "CONV_AUDIO_DESC", icon = "sound", section = GAME,
      switch = { get = function() return M:Settings().audio.enabled == true end, set = write("audio.enabled") },
      rows = {
        otherRow("audio", "CONV_OTHER_AUDIO"),
        { type = "info", labelKey = "CONV_AUDIO_SYSTEM", descKey = "CONV_AUDIO_SYSTEM_DESC",
          visible = function() return not Compat.SoundFollowsSystem() end },
        { type = "button", labelKey = "CONV_AUDIO_NOW", descKey = "CONV_AUDIO_NOW_DESC", buttonKey = "CONV_AUDIO_NOW_BUTTON",
          onClick = function() Conveniences.Audio:RestartNow() end },
      } },
    -- A ring around the mouse pointer (Cursor.lua)
    { id = "cursor", titleKey = "CONV_CURSOR_TITLE", descKey = "CONV_CURSOR_DESC", icon = "target", section = GAME,
      switch = { get = function() return M:Settings().cursor.enabled == true end, set = write("cursor.enabled") },
      rows = {
        { type = "range", labelKey = "CONV_CURSOR_SIZE", min = Conveniences.Cursor.MIN, max = Conveniences.Cursor.MAX, step = 4,
          format = function(v) return L:F("VALUE_PX", { value = v }) end,
          get = function() return Conveniences.Cursor.Size(M:Settings().cursor.size) end, set = write("cursor.size") },
        { type = "segmented", labelKey = "CONV_CURSOR_COLOR",
          options = {
            { value = "accent", textKey = "CONV_CURSOR_COLOR_ACCENT" }, { value = "class", textKey = "CONV_CURSOR_COLOR_CLASS" },
            { value = "white", textKey = "CONV_CURSOR_COLOR_WHITE" },
          },
          get = function() return M:Settings().cursor.color or "accent" end, set = write("cursor.color") },
        { type = "toggle", labelKey = "CONV_CURSOR_COMBAT", descKey = "CONV_CURSOR_COMBAT_DESC",
          get = function() return M:Settings().cursor.combat == true end, set = write("cursor.combat") },
      } },
    -- The game's own bars: shown, on hover, hidden in combat or hidden (Bars.lua, ADR-084)
    { id = "bars", titleKey = "CONV_BARS_TITLE", descKey = "CONV_BARS_DESC", icon = "layout", section = GAME,
      switch = { get = function() return M:Settings().bars.enabled == true end, set = write("bars.enabled") },
      rows = barRows() },
    { id = "general", titleKey = "SETTINGS_GENERAL", section = "SETTINGS_GENERAL", rows = { -- its own tab (alpha.1 feedback)
        { type = "toggle", labelKey = "CONV_QUICK_MENU", descKey = "CONV_QUICK_MENU_DESC",
          get = function() return M:Settings().quickMenu == true end, set = write("quickMenu") },
        { type = "toggle", labelKey = "CONV_SUMMARY", descKey = "CONV_SUMMARY_DESC",
          get = function() return M:Settings().summary ~= false end, set = write("summary") },
        { type = "info", labelKey = "CONV_SHIFT_SKIP", descKey = "CONV_SHIFT_SKIP_DESC" },
        { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "CONV_SAFE_MODE_DESC",
          visible = function() return ns.Integrations:IsSafeMode() end },
      } },
  }
end

---------------------------------------------------------------------------
-- The page (UI/Shell/CardPage.lua)
---------------------------------------------------------------------------

local Methods = {}

-- The item list of a junk list ("never" | "always"), for tests and debugging.
function Methods:GetItemList(list)
  local card = self:GetCard("junk")
  for _, row in ipairs(card and card.rows or {}) do
    if row.custom and row.custom.list == list then return row.custom.items end
  end
end

function Page:GetFrame()
  return frame
end

-- The cards the window's search looks through (P23-17).
function M:GetSearchGroups()
  return Page.Groups()
end

function M:CreatePage(parent)
  frame = UI.CardPage:Create(parent, { titleKey = "MODULE_CONVENIENCES_TITLE", subtitleKey = "CONV_SUBTITLE", groups = Page.Groups(),
    tabs = true })
  UI.Widgets.Mix(frame, Methods)
  return frame
end

-- While shown: settings and safe mode, the guild state, addons that load later (the other-addon
-- lines) and the game's Auto Loot option (CVAR_UPDATE).
function M:OnPageShow()
  if frame then frame:Listen(LISTEN_OWNER, { "PLAYER_GUILD_UPDATE", "GUILD_ROSTER_UPDATE", "ADDON_LOADED", "CVAR_UPDATE" }) end
end

function M:OnPageHide()
  if frame then frame:Unlisten(LISTEN_OWNER) end
end
