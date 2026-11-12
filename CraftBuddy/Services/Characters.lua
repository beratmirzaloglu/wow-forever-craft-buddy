-- Characters store (docs/26 §4.3 #7, C2-1, C5-1): what every character of the account knows, kept in the account
-- SavedVariables so another character, the tooltips and the Characters page can read it.
--
--   CraftBuddyDB.characters["Name - Realm"] = {
--     class = "MAGE", level = 60, seen = time,
--     professions = { TAILORING = { rank = 142, max = 150 }, ... },
--     recipes = { [skillLine] = { [spellID] = true, ... } },       -- saved when that profession's window is read
--     cooldowns = { [spellID] = { ready = time, line = skillLine } },
--     bags = { [itemID] = n }, bank = { [itemID] = n },             -- reagents, at logout and when the bank opens
--   }
--
--   Characters:Use(owner) / Release(owner)  -- a feature that needs the store; nothing listens while none does
--   Characters:Me() · Get(key) · List() (this character first, then by name) · Key()
--   Characters:Knows(spellID) -> { "Name", ... } of other characters · KnownSet(line) -> { [spell] = true } | nil
--   Characters:ReadTradeSkill()             -- the open profession window: recipes and cooldowns (Services use it)
--
-- CRAFTBUDDY_CHARACTERS_CHANGED(key) after a save.
local ADDON_NAME, ns = ...

local Compat, Util, Events, Bus = ns.Compat, ns.Util, ns.Events, ns.Bus
local ipairs, pairs, type, time, table_sort = ipairs, pairs, type, time, table.sort

local Characters = {}
ns.Services.Characters = Characters

Characters.MESSAGE = "CRAFTBUDDY_CHARACTERS_CHANGED"
local OWNER = "Services.Characters"
local users = {}
local listening = false

local function store()
  return ns.DB:Get("characters") or {}
end

function Characters:Key()
  return Compat.GetPlayerKey()
end

function Characters:Get(key)
  return key and store()[key] or nil
end

function Characters:Me()
  local key = self:Key()
  if not key then return nil end
  local db = store()
  local me = db[key]
  if type(me) ~= "table" then
    me = { professions = {}, recipes = {}, cooldowns = {} }
    db[key] = me
  end
  me.professions, me.recipes, me.cooldowns = me.professions or {}, me.recipes or {}, me.cooldowns or {}
  return me, key
end

-- { { key, name, data, me } } this character first, then by name.
function Characters:List()
  local mine = self:Key()
  local list = {}
  for key, data in pairs(store()) do
    if type(data) == "table" then
      list[#list + 1] = { key = key, name = key:match("^(.-) %- ") or key, data = data, me = key == mine }
    end
  end
  table_sort(list, function(a, b)
    if a.me ~= b.me then return a.me end
    return a.key < b.key
  end)
  return list
end

-- The other characters who know a recipe (by its spell).
function Characters:Knows(spellID)
  local out = {}
  for _, c in ipairs(self:List()) do
    if not c.me then
      for _, set in pairs(c.data.recipes or {}) do
        if set[spellID] then out[#out + 1] = c.name; break end
      end
    end
  end
  return out
end

-- This character's known recipes of a line, nil before its window was ever read.
function Characters:KnownSet(line)
  local me = self:Me()
  return me and line and me.recipes[line] or nil
end

local function changed(key)
  Bus:Send(Characters.MESSAGE, key)
end

-- The professions, level and class now.
function Characters:SaveProfile()
  local me, key = self:Me()
  if not me then return end
  local P = ns.Services.Player
  me.class, me.level, me.seen = P:GetClass(), P:GetLevel(), time()
  local profs = {}
  for _, p in ipairs(P:GetProfessions()) do profs[p.key] = { rank = p.rank, max = p.max } end
  me.professions = profs
  changed(key)
end

-- The open profession window: its known recipes and their cooldowns.
function Characters:ReadTradeSkill()
  local recipes, rank, max, line = Compat.GetTradeSkillRecipes()
  if not (recipes and line) then return false end
  local me, key = self:Me()
  if not me then return false end
  local set, now = {}, time()
  for _, r in ipairs(recipes) do
    if r.spell then
      set[r.spell] = true
      local left = Compat.GetRecipeCooldown(r.spell)
      if left then
        me.cooldowns[r.spell] = { ready = now + left, line = line, name = r.name }
      end
    end
  end
  me.recipes[line] = set
  changed(key)
  return true
end

-- Reagents (every item a recipe in Data/Recipes uses), built once: the items whose counts are kept for the alts.
local reagents
local function reagentIDs()
  if reagents then return reagents end
  reagents = {}
  local data = type(ns.Data.LoadRecipes) == "function" and ns.Data.LoadRecipes() or { lines = {} }
  for _, rows in pairs(data.lines) do
    for _, row in ipairs(rows) do
      local list = row[10] or {}
      for i = 1, #list - 1, 2 do reagents[list[i]] = true end
    end
  end
  return reagents
end

-- The reagents in the bags (and, with the bank open, the bank), kept so the other characters' shopping lists count them.
function Characters:SaveItems(bankOpen)
  local me = self:Me()
  if not me then return end
  local bags, bank = {}, bankOpen and {} or me.bank
  for id in pairs(reagentIDs()) do
    local inBags = Compat.GetItemCount(id)
    if inBags > 0 then bags[id] = inBags end
    if bankOpen then
      local inBank = Compat.GetItemCountAll(id) - inBags
      if inBank > 0 then bank[id] = inBank end
    end
  end
  me.bags, me.bank = bags, bank or {}
end

-- How many of an item the other characters hold (bags and bank, as last seen): total, { "Name 12", ... }.
function Characters:AltCount(itemID)
  local total, who = 0, {}
  for _, c in ipairs(self:List()) do
    if not c.me then
      local n = ((c.data.bags or {})[itemID] or 0) + ((c.data.bank or {})[itemID] or 0)
      if n > 0 then
        total = total + n
        who[#who + 1] = c.name .. " " .. n
      end
    end
  end
  return total, who
end

local function listen()
  if listening then return end
  listening = true
  Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", function(field)
    if field == "professions" or field == "level" then Characters:SaveProfile() end
  end, OWNER)
  local pending = false
  local function read()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
      pending = false
      Util.SafeCallAs("characters:read", Characters.ReadTradeSkill, Characters)
    end)
  end
  Events:On("TRADE_SKILL_SHOW", read, OWNER)
  Events:On("TRADE_SKILL_LIST_UPDATE", read, OWNER)
  Events:On("BANKFRAME_OPENED", function() Util.SafeCallAs("characters:items", Characters.SaveItems, Characters, true) end, OWNER)
  Events:On("PLAYER_LOGOUT", function() Util.SafeCallAs("characters:items", Characters.SaveItems, Characters, false) end, OWNER)
  Characters:SaveProfile()
end

local function stop()
  if not listening then return end
  listening = false
  Bus:UnlistenAll(OWNER)
  Events:OffAll(OWNER)
end

function Characters:Use(owner)
  users[owner] = true
  if ns.DB:IsReady() then listen() end
end

function Characters:Release(owner)
  users[owner] = nil
  if next(users) == nil then stop() end
end

function Characters:IsListening()
  return listening
end
