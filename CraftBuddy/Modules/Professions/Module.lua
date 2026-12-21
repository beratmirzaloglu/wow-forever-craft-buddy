-- Professions module (docs/24-FEATURE-PROFESSIONS.md, ADR-041): one-key fishing with the lure on
-- the key (ADR-067), the sound enhancer and the lure reminder (Fishing.lua), gathering sessions with their history and skill
-- (Sessions.lua), the session window (Hud.lua), where to fish (Where.lua), the skill-up guide (Guide.lua), the
-- skinnable corpse mark (Skinning.lua) and the gathering tracking reminder (Tracking.lua). The page (Page.lua) is where the player sets all of it. Each feature listens only
-- while it is switched on; none works in safe mode.
-- Also here: the public API behind the key bindings, /craftbuddy session and /craftbuddy debug fishing
-- (V82–V86).
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local L = ns.L
local ipairs, type, table_concat = ipairs, type, table.concat

ns.Modules.Professions = ns.Modules.Professions or {}
local Professions = ns.Modules.Professions
local Logic = Professions.Logic

local M = ns.ModuleManager:Register("Professions", {
  order = 31,
  titleKey = "MODULE_PROFESSIONS_TITLE",
  navKey = "MODULE_PROFESSIONS_NAV",
  descKey = "MODULE_PROFESSIONS_DESC",
  icon = "Interface\\Icons\\Trade_Fishing",
  navIcon = "fish",
  group = "character",
  navHidden = true, -- its cards live on the profession pages (ProfPage.lua, C1-4)
  -- Ready on the first install (ADR-092, user decision 2026-11-20): the helpers most players want start on;
  -- "auto" follows the character's profession (M:Switch) until the player sets it.
  defaults = {
    oneKey = { enabled = true, lure = false }, -- does nothing until the player sets a key; lure: the key puts a lure
      -- on the pole first (ADR-067); key: CraftBuddy's fishing key (ADR-070, never written to the key bindings);
      -- adopted: an older CraftBuddy's CRAFTBUDDY_FISHING key was looked for once
    sound = { enabled = true, volume = 100, quiet = true, background = true }, -- only while fishing, then back (ADR-041)
    lure = { enabled = true, sound = true }, -- a reminder on the cast when the pole has no lure; sound: with a small sound
    guide = { enabled = true, route = true, queueButton = true, filter = "all", upgrades = "auto", onlyLevel = false, enchantKey = nil, enchantQuiet = true, auctionatorQueue = true }, -- the cheapest skill-ups beside
      -- the profession window; route: the whole way to the cap (P21-4b); filter: the tab shown (Logic.GUIDE_FILTERS,
      -- P35); upgrades: whose word the Upgrades tab takes ("auto" | an upgrade source's id, Services/Upgrades)
      -- enchantQuiet: the game's sound effects hush for a moment while the Enchant button presses for you
      -- auctionatorQueue: Auctionator keeps a shopping list of what the queue misses (AuctionatorQueue.lua)
    autoOpen = { enabled = false }, -- the CraftBuddy window opens and closes with the profession window (AutoOpen.lua)
    guidePlace = { locked = false }, -- UI.Movable; no x and y: beside the profession window
    skinning = { enabled = true, low = true, key = false }, -- a skinnable corpse glows (P31); low: a grey mark when the skill is too low;
      -- key: the skinning key (Skinning.lua)
    tracking = { enabled = true }, -- an icon while Find Herbs or Find Minerals is off (Tracking.lua)
    trackingPlace = { point = "CENTER", relPoint = "CENTER", x = 0, y = 120, locked = false }, -- UI.Movable
    sessions = { kind = "fishing", autoStart = true, autoStop = true, price = "auction" }, -- price: "auction" |
      -- "vendor"; autoStop: a weapon in the main hand ends a fishing session (P36, user request)
    fishLevel = { lure = "auto" }, -- the Level up tab's lure: "auto" (the strongest in the bags) | 0 | 25 | 50 | 75 | 100
    hud = { enabled = true, scale = 1.0 },
    tooltips = { enabled = true }, -- guide needs and who knows a recipe on item tooltips (Tooltips.lua, C3-6)
    disenchantTip = { enabled = "auto" }, -- the disenchant value line on gear tooltips (Tooltips.lua); auto: Enchanting
    nodes = { enabled = false }, -- node memory (Nodes.lua, C4-2): off by default (user decision)
    minimapRoute = { enabled = false }, -- remembered nodes and a loop through them on the minimap (UI/Pins/MinimapTrail.lua)
    altDisenchant = { enabled = "auto" }, -- Alt + click in the bags disenchants (AltDisenchant.lua); auto: Enchanting
    deWindow = { enabled = "auto" }, -- the disenchant list beside the profession window (DisenchantPanel.lua); auto: Enchanting
    outfit = { enabled = false }, -- set = { [slot] = itemID }, before = what was worn (Outfit.lua)
    missing = { kind = "all", onlyNow = false, hidePercent = false, sortUpgrade = false }, -- the Missing recipes tab (Missing.lua): its kind tab and switch
    fishAlerts = { enabled = false, catch = true, escape = true, recast = 8, voice = false }, -- FishAlerts.lua (C4-4)
    craft = { mode = "cheapest", auctionSale = false, profitScope = "known", bandagesOnly = false }, -- the guide's costs (C3-1): "cheapest" | "recommended" (Data/Guides first, ADR-086) | "gather";
      -- auctionSale: count auction sales of the products (docs/26 §12.3: off, only the vendor's price is sure)
      -- bandagesOnly: First Aid's guides make nothing but bandages (M:GuideRecipes)
    hudPlace = { point = "CENTER", relPoint = "CENTER", x = -320, y = 160, locked = false }, -- UI.Movable
  },
  charDefaults = { history = {} }, -- and `session` while one runs (Sessions.lua)
})
Professions.Module = M

M.PATH = "modules.Professions."

-- Switches whose default follows the character's profession (ADR-092): "auto" is on while this character knows it.
-- (The glows' ore and herb switches moved to Conveniences with the glows: Conveniences/Glows.lua, Glows.Switch.)
M.AUTO_PROFESSION = { ["disenchantTip.enabled"] = "ENCHANTING", ["altDisenchant.enabled"] = "ENCHANTING",
  ["deWindow.enabled"] = "ENCHANTING" }

-- Whether a switch under the module's settings is on (path "disenchantTip.enabled"): true / false as the player set it; "auto"
-- while this character knows the profession M.AUTO_PROFESSION names; nil as defaultOn says.
function M:Switch(path, defaultOn)
  local v = self.db
  for part in path:gmatch("[^%.]+") do
    if type(v) ~= "table" then v = nil break end
    v = v[part] -- (false stays false)
  end
  if v == "auto" then
    local key = M.AUTO_PROFESSION[path]
    return key ~= nil and ns.Services.Player:GetProfession(key) ~= nil
  end
  if v == nil then return defaultOn == true end
  return v == true
end
M.BINDING = "CRAFTBUDDY_FISHING"

-- The recipes of a skill line (Data/Recipes through Services/Recipes, P21-4b), decoded on first use and kept, as the
-- character's faction learns them (Logic.ForFaction: a recipe only the other side's trainers teach is not a trainer
-- recipe here; its trainers' sides come from Data/Recipes/Sources.lua).
local recipesByLine = {}
function M:RecipesFor(line)
  if not line then return {} end
  local faction = ns.Services.Player:GetFactionCode()
  local key = line .. ":" .. tostring(faction)
  local list = recipesByLine[key]
  if list then return list end
  local Logic = Professions.Logic
  local friendly
  local src = faction and Professions.Missing and Professions.Missing:Sources()
  if src and src.npcs then
    friendly = function(id)
      local n = src.npcs[id]
      if not (n and n[5]) then return n and false or nil end -- hostile, or not known
      return n[5] == "AH" or n[5] == faction
    end
  end
  list = {}
  local lists = ns.Services.Recipes:Trainers(line)
  for i, row in ipairs(ns.Services.Recipes:Rows(line)) do list[i] = Logic.ForFaction(Logic.DecodeRecipe(row, lists), friendly) end
  recipesByLine[key] = list
  return list
end

-- First Aid's "Only bandages" (user request 2026-12-21): the way without the potions and antidotes the profession also
-- makes. One switch for the page's Path and the panel beside the profession window.
M.FIRST_AID = 129
function M:BandagesOnly(line)
  return line == M.FIRST_AID and self.db.craft ~= nil and self.db.craft.bandagesOnly == true
end

-- The recipes the skill-up guides may use on a line: all of them, or First Aid's bandages while the switch is on.
function M:GuideRecipes(line)
  local list = self:RecipesFor(line)
  if not self:BandagesOnly(line) then return list end
  return Professions.Logic.RecipesMaking(list, ns.Data.Guides.Bandages)
end

-- Addons with a one-key fishing of their own (docs/24 §Sayfa). Only their being loaded is read.
Professions.OTHER_ADDONS = {
  { name = "Forever OneKey Fishing", folder = "ForeverOneKeyFishing" },
  { name = "Forever OneKey Fishing", folder = "BudgetFishing" },
  { name = "Fishing-OneKey", folder = "Fishing-Onekey" },
  { name = "Angleur", folder = "Angleur" },
  { name = "Angleur", folder = "Angleur_Camelot" },
  { name = "Fishing Buddy", folder = "FishingBuddy" },
}

-- Names of the loaded addons with a one-key fishing, each once.
function M:OtherAddons()
  local names, seen = {}, {}
  for _, addon in ipairs(Professions.OTHER_ADDONS) do
    if not seen[addon.name] and Compat.IsAddOnLoaded(addon.folder) then
      names[#names + 1] = addon.name
      seen[addon.name] = true
    end
  end
  return names
end

-- The name of a session kind in the language of the moment.
function M:KindName(kind)
  local prof = Logic.KIND_PROFESSION[kind]
  if prof then return L:Term("PROF_" .. prof) end
  return L.SESSION_KIND_ALL
end

-- The icon of a session kind: the profession's own.
function M:KindIcon(kind)
  local prof = ns.Data.ProfessionByKey[Logic.KIND_PROFESSION[kind] or ""]
  if prof then return Compat.GetSpellIcon(prof.spell) or prof.iconFallback end
  return Logic.KIND_ICON.all
end

-- The skill line of a session kind (Data.Professions), or nil for "all".
function M:KindSkillLine(kind)
  local prof = ns.Data.ProfessionByKey[Logic.KIND_PROFESSION[kind] or ""]
  return prof and prof.skillLine
end

-- rank, max of a session kind's profession, or nil (not learned, "all", V14).
function M:KindSkill(kind)
  local line = self:KindSkillLine(kind)
  if not line then return nil end
  return ns.Services.Player:GetSkillRank(line)
end

local function refreshAll()
  Professions.Fishing:Refresh()
  Professions.Sessions:Refresh()
  Professions.Hud:Refresh()
  Professions.Guide:Refresh()
  Professions.AutoOpen:Refresh()
  Professions.QueueButton:Refresh()
  Professions.Skinning:Refresh()
  Professions.Tracking:Refresh()
  Professions.Tooltips:Refresh()
  Professions.Nodes:Refresh()
  Professions.FishAlerts:Refresh()
  Professions.Outfit:Refresh()
  Professions.AltDisenchant:Refresh()
  Professions.DePanel:Refresh()
  Professions.AuctionatorQueue:Refresh()
  Professions.RecipeVendors:Refresh()
  Professions.Items:Refresh()
  if ns.UI.MinimapTrail then ns.UI.MinimapTrail:Refresh() end
end

function M:OnEnable()
  local Features = ns.Services.Features -- Overview and the presets (P23-13)
  Features:RegisterPath({ id = "professions.sound", owner = self.name, order = 1, section = "gathering", labelKey = "FISHING_SOUND_CARD",
    descKey = "FISHING_SOUND_DESC", icon = "sound", page = "Prof:FISHING" }, M.PATH .. "sound.enabled")
  Features:RegisterPath({ id = "professions.lure", owner = self.name, order = 2, section = "gathering", labelKey = "LURE_CARD",
    descKey = "LURE_DESC", icon = "fish", page = "Prof:FISHING" }, M.PATH .. "lure.enabled")
  Features:RegisterPath({ id = "professions.guide", owner = self.name, order = 3, section = "crafting", labelKey = "GUIDE_CARD",
    descKey = "GUIDE_DESC", icon = "flask", page = self.name }, M.PATH .. "guide.enabled")
  Features:RegisterPath({ id = "professions.autoOpen", owner = self.name, order = 3.5, section = "crafting", labelKey = "AUTOOPEN_CARD",
    descKey = "AUTOOPEN_DESC", icon = "layout", page = "Settings" }, M.PATH .. "autoOpen.enabled")
  Features:RegisterPath({ id = "professions.skinning", owner = self.name, order = 4, section = "gathering", labelKey = "SKINNING_CARD",
    descKey = "SKINNING_DESC", icon = "pelt", page = "Prof:SKINNING" }, M.PATH .. "skinning.enabled")
  Features:RegisterPath({ id = "professions.tracking", owner = self.name, order = 5, section = "gathering", labelKey = "TRACKING_CARD",
    descKey = "TRACKING_DESC", icon = "spark", page = "Prof:MINING" }, M.PATH .. "tracking.enabled")
  Features:RegisterPath({ id = "professions.tooltips", owner = self.name, order = 6, section = "crafting", labelKey = "TOOLTIPS_CARD",
    descKey = "TOOLTIPS_DESC", icon = "bag", page = "Settings" }, M.PATH .. "tooltips.enabled")
  Features:RegisterPath({ id = "professions.disenchantTip", owner = self.name, order = 6.5, section = "crafting", labelKey = "DETIP_CARD",
    descKey = "DETIP_DESC", icon = "spark", page = "Settings",
    get = function() return M:Switch("disenchantTip.enabled") end }, M.PATH .. "disenchantTip.enabled")
  Features:RegisterPath({ id = "professions.nodes", owner = self.name, order = 7, section = "gathering", labelKey = "NODES_CARD",
    descKey = "NODES_DESC", icon = "map", page = "Prof:MINING" }, M.PATH .. "nodes.enabled")
  Features:RegisterPath({ id = "professions.fishAlerts", owner = self.name, order = 3, section = "gathering", labelKey = "FISH_ALERTS_CARD",
    descKey = "FISH_ALERTS_DESC", icon = "bell", page = "Prof:FISHING" }, M.PATH .. "fishAlerts.enabled")
  Features:RegisterPath({ id = "professions.altDisenchant", owner = self.name, order = 11, section = "crafting", labelKey = "ALTDE_CARD",
    descKey = "ALTDE_DESC", icon = "spark", page = "Prof:ENCHANTING", listed = false, -- its switch: the Enchanting page only
    get = function() return M:Switch("altDisenchant.enabled") end }, M.PATH .. "altDisenchant.enabled")
  Features:RegisterPath({ id = "professions.deWindow", owner = self.name, order = 11.5, section = "crafting", labelKey = "DEPANEL_CARD",
    descKey = "DEPANEL_DESC", icon = "spark", page = "Prof:ENCHANTING", listed = false, -- its switch: the Enchanting page only
    get = function() return M:Switch("deWindow.enabled") end }, M.PATH .. "deWindow.enabled")
  Features:RegisterPath({ id = "professions.minimapRoute", owner = self.name, order = 7.5, section = "gathering", labelKey = "TRAIL_CARD",
    descKey = "TRAIL_DESC", icon = "map", page = "Prof:MINING" }, M.PATH .. "minimapRoute.enabled")
  self:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path)
    if path == "*" or (type(path) == "string" and path:sub(1, #M.PATH) == M.PATH) then refreshAll() end
  end)
  self:Listen("CRAFTBUDDY_SAFE_MODE_CHANGED", refreshAll)
  refreshAll()
end

function M:OnDisable()
  Professions.Fishing:Stop()
  Professions.Sessions:Quiet()
  Professions.Hud:Refresh()
  Professions.Guide:Refresh()
  Professions.AutoOpen:Refresh()
  Professions.QueueButton:Refresh()
  Professions.Skinning:Stop()
  Professions.Tracking:Stop()
  Professions.Tooltips:Refresh()
  Professions.Nodes:Refresh()
  Professions.FishAlerts:Refresh()
  Professions.Outfit:Refresh()
  Professions.AltDisenchant:Refresh()
  Professions.DePanel:Refresh()
  Professions.AuctionatorQueue:Refresh()
  Professions.RecipeVendors:Refresh()
  if ns.UI.MinimapTrail then ns.UI.MinimapTrail:Refresh() end
end

---------------------------------------------------------------------------
-- Key bindings (Bindings.xml) and /craftbuddy session
---------------------------------------------------------------------------

-- The fishing key when CraftBuddy has no override on it: in combat it does nothing; otherwise it says
-- why it did not cast and puts the override on for the next press.
ns.Core.SetApiHandler("FishingKey", function()
  if not M:IsEnabled() or Compat.InCombat() then return end
  Professions.Fishing:Explain()
end)

ns.Core.SetApiHandler("ToggleSession", function()
  if not M:IsEnabled() then return end
  Professions.Sessions:Toggle()
end)

-- /craftbuddy session [start [kind] | stop | pause]
ns.Slash:Register("session", function(arg)
  if not M:IsEnabled() then
    Util.Print(L.SESSION_MODULE_OFF)
    return
  end
  local Sessions = Professions.Sessions
  local verb, rest = (arg or ""):lower():match("^(%S*)%s*(.-)$")
  if verb == "start" then
    local kind = rest ~= "" and rest or M.db.sessions.kind
    if not Logic.IsKind(kind) then
      Util.Print(L:F("SESSION_UNKNOWN_KIND", { kind = kind, list = table_concat(Logic.KINDS, ", ") }))
      return
    end
    Sessions:Start(kind)
  elseif verb == "stop" then
    Sessions:Stop()
  elseif verb == "pause" then
    Sessions:TogglePause()
  else
    Sessions:PrintStatus()
  end
end, "HELP_SESSION", "[start [fishing|mining|herbalism|skinning|all] | stop | pause]")

---------------------------------------------------------------------------
-- /craftbuddy debug fishing (V82–V86, docs/09-TESTING.md §0 9z17)
---------------------------------------------------------------------------

Professions.DEBUG_APIS = {
  "SetOverrideBindingSpell", "SetOverrideBinding", "SetOverrideBindingClick", "ClearOverrideBindings", "GetBindingKey",
  "C_CVar.SetCVar", "UnitChannelInfo", "GetWeaponEnchantInfo", "C_Item.IsUsableItem",
  "IsFishingLoot", "GetLootSlotLink", "Auctionator.API.v1",
}

-- "On · next: Nightcrawlers · on the pole: no · passed over: none" (V134).
local function lureLine(Fishing)
  local state = Fishing:GetLureState()
  local function item(id) return Compat.GetItemDisplay(id) or tostring(id) end
  local skipped = {}
  for i, id in ipairs(state.skipped) do skipped[i] = item(id) end
  local lured = state.lured == true and L.DEBUG_VALUE_YES or state.lured == false and L.DEBUG_VALUE_NO or L.DEBUG_VALUE_NONE
  return L:F("DEBUG_FISHING_LURE", {
    state = state.failed and L.DEBUG_FISHING_LURE_FAILED or (state.on and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO),
    lure = state.next and item(state.next) or (state.pending and L:F("DEBUG_FISHING_LURE_PENDING", { name = item(state.pending) }))
      or L.DEBUG_VALUE_NONE,
    lured = lured,
    skipped = #skipped > 0 and table_concat(skipped, L.LIST_COMMA) or L.DEBUG_VALUE_NONE,
    keyDown = Compat.UsesKeyDown() == false and L.DEBUG_VALUE_NO or L.DEBUG_VALUE_YES,
  })
end

-- /craftbuddy debug guide: what the skill-up guide sees (V135).
ns.Slash:RegisterDebug("guide", function()
  local s = Professions.Guide:GetState()
  local function yes(v) return v and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO end
  Util.Print(L:F("DEBUG_GUIDE_STATE", {
    on = yes(s.on), open = yes(s.open), dismissed = yes(s.dismissed), shown = yes(s.shown), moved = yes(s.moved),
    failed = yes(s.failed),
  }))
  Util.Print(L:F("DEBUG_GUIDE_WINDOW", {
    window = s.window or L.DEBUG_VALUE_NONE, windowShown = yes(s.windowShown), book = yes(s.book), crafting = yes(s.crafting),
    recipes = s.recipes or L.DEBUG_VALUE_NONE, skill = s.rank and (s.rank .. "/" .. tostring(s.max)) or L.DEBUG_VALUE_NONE,
    line = s.line or L.DEBUG_VALUE_NONE, open = yes(Compat.CanOpenRecipe()),
  }))
  Util.Print(L:F("DEBUG_GUIDE_UPGRADES", {
    filter = s.filter, setting = tostring(M.db.guide.upgrades),
    source = s.source and ns.Services.Upgrades:Name(s.source) or L.DEBUG_VALUE_NONE, count = s.upgrades or 0,
    waiting = s.waiting or 0,
  }))
end)

ns.Slash:RegisterDebug("fishing", function()
  local Fishing = Professions.Fishing
  local id, name = Fishing:GetSpell()
  local keys = Fishing:GetKeys()
  local shown = {}
  for i, key in ipairs(keys) do shown[i] = Compat.GetBindingText(key) end
  Util.Print(L:F("DEBUG_FISHING_STATE", {
    spell = name and L:F("DEBUG_FISHING_SPELL", { name = name, id = id }) or L.DEBUG_VALUE_NONE,
    keys = #shown > 0 and table_concat(shown, L.LIST_COMMA) or L.DEBUG_VALUE_NONE,
    pole = Fishing.PoleEquipped() and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO, mode = Fishing:GetMode(),
  }))
  for _, key in ipairs(keys) do
    Util.Print(L:F("DEBUG_FISHING_KEY", { key = key, action = Compat.GetBindingAction(key, true) or L.DEBUG_VALUE_NONE }))
  end
  Util.Print(L:F("DEBUG_FISHING_SOFT", { guid = Compat.GetSoftInteractGUID() or L.DEBUG_VALUE_NONE }))
  Util.Print(lureLine(Fishing))
  local CVarGuard = ns.Services.CVarGuard
  Util.Print(L:F("DEBUG_FISHING_HELD", {
    interact = CVarGuard:IsHeld(Fishing.INTERACT_OWNER) and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO,
    sound = CVarGuard:IsHeld(Fishing.SOUND_OWNER) and L.DEBUG_VALUE_YES or L.DEBUG_VALUE_NO,
  }))
  local found, missing = {}, {}
  for _, path in ipairs(Professions.DEBUG_APIS) do
    local list = Compat.Resolve(path) ~= nil and found or missing
    list[#list + 1] = path
  end
  Util.Print(L:F("DEBUG_COMPAT_AVAILABLE", { list = #found > 0 and table_concat(found, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
  Util.Print(L:F("DEBUG_COMPAT_MISSING", { list = #missing > 0 and table_concat(missing, L.LIST_COMMA) or L.DEBUG_VALUE_NONE }))
end)
