-- The player character: class, level, faction, money, known spells and professions
-- (docs/02-ARCHITECTURE.md "Player"). Values are read at PLAYER_LOGIN and refreshed by events;
-- each change is announced once per frame as CRAFTBUDDY_PLAYER_CHANGED(field), field being
-- "level", "faction", "spells", "money" or "professions" (bursts of SPELLS_CHANGED coalesce).
local ADDON_NAME, ns = ...

local Compat, Bus, Events, Util = ns.Compat, ns.Bus, ns.Events, ns.Util
local L = ns.L
local ipairs, math_max, table_concat, type = ipairs, math.max, table.concat, type

local Player = {}
ns.Services.Player = Player

local OWNER = "Player"
local FIELDS = { "level", "faction", "spells", "money", "professions" }

local state = {} -- class, level, faction, money; nil until read
local professions -- cached list, rebuilt after skill changes

-- Client unit functions always exist in game; the guard keeps startup safe anywhere else.
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  return fn(...)
end

local function readClass()
  local _, classFile = call(UnitClass, "player")
  if classFile == nil or Compat.IsSecret(classFile) then return nil end
  return classFile
end

local function readLevel()
  local level = call(UnitLevel, "player")
  if type(level) ~= "number" or Compat.IsSecret(level) then return nil end
  return level
end

-- "Alliance" | "Horde" | "Neutral". Anything else (Skyborne before choosing, nil while
-- loading, secret) counts as neutral: such a player only sees NPCs friendly to both sides.
local function readFaction()
  local faction = call(UnitFactionGroup, "player")
  if faction == nil or Compat.IsSecret(faction) then return "Neutral" end
  if faction == "Alliance" or faction == "Horde" then return faction end
  return "Neutral"
end

local function readMoney()
  local money = call(GetMoney)
  if type(money) ~= "number" or Compat.IsSecret(money) then return 0 end
  return money
end

---------------------------------------------------------------------------
-- Change announcements
---------------------------------------------------------------------------

local pending, flushScheduled = {}, false

local function flush()
  flushScheduled = false
  for _, field in ipairs(FIELDS) do
    if pending[field] then
      pending[field] = nil
      Bus:Send("CRAFTBUDDY_PLAYER_CHANGED", field)
    end
  end
end

local function changed(field)
  pending[field] = true
  if flushScheduled then return end
  flushScheduled = true
  C_Timer.After(0, function() Util.SafeCallAs("player.flush", flush) end)
end

-- Stores a new value; announces only a real change.
local function set(field, value)
  if state[field] == value then return end
  state[field] = value
  changed(field)
end

---------------------------------------------------------------------------
-- Getters
---------------------------------------------------------------------------

function Player:GetClass()
  state.class = state.class or readClass()
  return state.class
end

function Player:GetLevel()
  state.level = state.level or readLevel()
  return state.level
end

function Player:GetFaction()
  state.faction = state.faction or readFaction()
  return state.faction
end

-- "A" | "H" for NPC faction filters, nil for a neutral player.
function Player:GetFactionCode()
  return ns.Data.Enums.FACTION_CODE[self:GetFaction()]
end

-- Copper.
function Player:GetMoney()
  state.money = state.money or readMoney()
  return state.money
end

function Player:KnowsSpell(spellID)
  return Compat.IsSpellKnown(spellID)
end

-- rank, maxRank of a weapon skill or profession skill line, or nil when unknown (V14).
function Player:GetSkillRank(skillLine)
  return Compat.GetSkillLineRank(skillLine)
end

-- { { key = "ALCHEMY", rank = 145, max = 150 }, ... } in ns.Data.Professions order, {} if none.
-- GetProfessions comes first; professions it leaves out (First Aid, V15) come from the skill list.
local function buildProfessions()
  local found = {}
  for _, p in ipairs(Compat.GetProfessionList()) do
    local prof = ns.Data.ProfessionBySkillLine[p.skillLine]
    if prof and not found[prof.key] then found[prof.key] = { key = prof.key, rank = p.rank, max = p.max } end
  end
  local list = {}
  for _, prof in ipairs(ns.Data.Professions) do
    local entry = found[prof.key]
    if not entry then
      local rank, max = Compat.GetSkillLineRank(prof.skillLine)
      if rank then entry = { key = prof.key, rank = rank, max = max } end
    end
    if entry then list[#list + 1] = entry end
  end
  return list
end

function Player:GetProfessions()
  professions = professions or buildProfessions()
  return professions
end

-- The entry of one profession the player has, or nil.
function Player:GetProfession(key)
  for _, entry in ipairs(self:GetProfessions()) do
    if entry.key == key then return entry end
  end
  return nil
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

function Player:Init()
  state.class, state.level, state.faction, state.money = readClass(), readLevel(), readFaction(), readMoney()
  professions = nil

  -- The event carries the new level; UnitLevel can lag behind it.
  Events:On("PLAYER_LEVEL_UP", function(level)
    set("level", math_max(tonumber(level) or 0, readLevel() or 0))
  end, OWNER)
  Events:On("PLAYER_MONEY", function() set("money", readMoney()) end, OWNER)

  local function spells() changed("spells") end
  for _, event in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED" }) do
    Events:On(event, spells, OWNER)
  end

  local function skills()
    professions = nil
    changed("professions")
  end
  Events:On("SKILL_LINES_CHANGED", skills, OWNER)
  Events:On("CHAT_MSG_SKILL", skills, OWNER)

  local function faction() set("faction", readFaction()) end
  Events:OnUnit("UNIT_FACTION", "player", faction, OWNER)
  Events:On("NEUTRAL_FACTION_SELECT_RESULT", faction, OWNER)
end

---------------------------------------------------------------------------
-- /craftbuddy debug player
---------------------------------------------------------------------------

ns.Slash:RegisterDebug("player", function()
  local class = Player:GetClass()
  Util.Print(L:F("DEBUG_PLAYER", {
    class = class and L:Term("CLASS_" .. class) or "?",
    level = Player:GetLevel() or "?",
    faction = Player:GetFaction(),
    code = Player:GetFactionCode() or "-",
  }))
  local money = Player:GetMoney()
  Util.Print(L:F("DEBUG_PLAYER_MONEY", { money = Compat.CoinText(money) or Util.FormatNumber(money) }))

  professions = nil -- read fresh for the report
  local items = {}
  for _, entry in ipairs(Player:GetProfessions()) do
    items[#items + 1] = L:F("DEBUG_PLAYER_PROFESSION", {
      name = L:Term("PROF_" .. entry.key), rank = entry.rank or "?", max = entry.max or "?",
    })
  end
  if #items > 0 then
    Util.Print(L:F("DEBUG_PLAYER_PROFESSIONS", { list = table_concat(items, ", ") }))
  else
    Util.Print(L.DEBUG_PLAYER_NO_PROFESSIONS)
  end
end)
