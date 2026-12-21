-- Pure rules of the Professions module (docs/24-FEATURE-PROFESSIONS.md): what the fishing key does,
-- which game options the sound enhancer and the bobber reach set, and the gathering session's
-- counting, values, rates and history. No WoW API: every input is a parameter
-- (tests/professions_spec.lua).
local ADDON_NAME, ns = ...

local ipairs, pairs, next, type, tonumber = ipairs, pairs, next, type, tonumber
local math_floor, math_ceil, math_max, math_min, table_sort, string_format = math.floor, math.ceil, math.max, math.min, table.sort, string.format

ns.Modules.Professions = ns.Modules.Professions or {}
local Logic = {}
ns.Modules.Professions.Logic = Logic

-- Fishing in every rank and client the addon may meet, highest first: the first one known is cast.
Logic.FISHING_SPELLS = { 131474, 88868, 51294, 33095, 18248, 7732, 7731, 7620 }

-- Session kinds in menu order; each but "all" is a gathering profession (Data.Professions key).
Logic.KINDS = { "fishing", "mining", "herbalism", "skinning", "all" }
Logic.KIND_PROFESSION = { fishing = "FISHING", mining = "MINING", herbalism = "HERBALISM", skinning = "SKINNING" }
Logic.KIND_ICON = { all = "Interface\\Icons\\INV_Misc_Bag_10" }

-- The game options one-key fishing holds while the line is out, so the interact key finds the bobber
-- (ADR-041; the values ForeverOneKeyFishing tried on Forever). Missing ones are skipped.
Logic.INTERACT_CVARS = {
  SoftTargetInteract = "3",
  SoftTargetInteractArc = "2",
  SoftTargetInteractRange = "50",
  SoftTargetInteractRangeIsHard = "0",
  SoftTargetIconInteract = "1",
}

-- Fishing lures, the strongest first: item ID and the bonus to Fishing. A lure is a temporary enchant
-- on the pole (GetWeaponEnchantInfo, V87).
Logic.LURES = {
  { item = 6533, bonus = 100 }, -- Aquadynamic Fish Attractor
  { item = 6532, bonus = 75 }, -- Bright Baubles
  { item = 7307, bonus = 75 }, -- Flesh Eating Worm
  { item = 6530, bonus = 50 }, -- Nightcrawlers
  { item = 6811, bonus = 50 }, -- Aquadynamic Fish Lens
  { item = 6529, bonus = 25 }, -- Shiny Bauble
}
Logic.POLE_CLASS, Logic.POLE_SUBCLASS = 2, 20 -- Weapon / Fishing Pole
Logic.LURE_EVERY = 120 -- seconds between two reminders while lures wait in the bags
Logic.LURE_WAIT = 10 -- seconds a lure the fishing key put on gets to show on the pole (its cast included)
Logic.LURE_TRIES = 2 -- presses a lure gets before the key passes it over (it cannot go on: skill, a broken cast)

Logic.SOUND_LINGER = 20 -- seconds after the last line before the sound goes back
Logic.GATHER_WINDOW = 3 -- seconds from a gathering cast to its loot window
Logic.HISTORY_MAX = 30
Logic.KEEP_SECONDS = 60 -- a session without loot is kept from this long on
Logic.RATE_SECONDS = 60 -- rates per hour show from this long on
Logic.TOP_ITEMS = 6

-- The key capture's key strings and mouse buttons (UI/KeyCapture.lua, shared with Conveniences' glows).
Logic.KeyString = ns.UI.KeyCapture.KeyString
Logic.MouseKey = ns.UI.KeyCapture.MouseKey

---------------------------------------------------------------------------
-- One-key fishing
---------------------------------------------------------------------------

-- What the player's fishing keys do now (ADR-041, ADR-067, ADR-070):
--   "off"  no override: the key does what the player's key bindings say (a skill, or CraftBuddy's binding, which
--          only explains)
--   "cast" the key casts Fishing
--   "lure" the pole has no lure and one waits in the bags: the key puts it on (Logic.LureToApply)
--   "reel" the line is out: the key is the game's interact key
-- s = { enabled, safeMode, inCombat, keys (count), spell (name or nil), channeling, pole (a fishing pole in the
-- main hand), lure (item or nil) }. Without the pole the key is the player's own again (ADR-070).
function Logic.KeyMode(s)
  if not s.enabled or s.safeMode or s.inCombat or (tonumber(s.keys) or 0) == 0 or not s.spell then return "off" end
  if s.channeling then return "reel" end
  if not s.pole then return "off" end
  if s.lure then return "lure" end
  return "cast"
end

-- The keys that fish (ADR-070): the one the player set in CraftBuddy (kept in CraftBuddy's settings, never written to
-- the key bindings) first, then the ones bound to CraftBuddy's fishing action in the game's Key Bindings, each once.
function Logic.FishingKeys(own, bound)
  local keys, seen = {}, {}
  if type(own) == "string" and own ~= "" then
    keys[1], seen[own] = own, true
  end
  for _, key in ipairs(bound or {}) do
    if not seen[key] then
      keys[#keys + 1], seen[key] = key, true
    end
  end
  return keys
end

-- A list of spell IDs as a set.
function Logic.SpellSet(list)
  local set = {}
  for _, id in ipairs(list) do set[id] = true end
  return set
end

-- Whether a cast is Fishing: by its ID, else by its name in the client's language (names: a set).
function Logic.IsFishingCast(spellID, name, ids, names)
  if spellID ~= nil and ids[spellID] then return true end
  return name ~= nil and names[name] == true
end

---------------------------------------------------------------------------
-- Lure reminder
---------------------------------------------------------------------------

-- The strongest lure in the bags: itemID, count; nil when there is none. countOf(itemID) -> count.
function Logic.BestLure(countOf)
  for _, lure in ipairs(Logic.LURES) do
    local count = tonumber(countOf(lure.item)) or 0
    if count > 0 then return lure.item, count end
  end
  return nil
end

-- What to say on a cast: "lure" (one waits in the bags; again every LURE_EVERY seconds), "empty"
-- (none in the bags; once, until a lure is on the pole again) or nil.
-- s = { enabled, pole (a fishing pole in the main hand), lured (an enchant on it), best (BestLure's
-- item), now, last (the last reminder), told (the empty bags were told) }
function Logic.LureReminder(s)
  if not s.enabled or not s.pole or s.lured then return nil end
  if s.best then
    if s.last == nil or (tonumber(s.now) or 0) - s.last >= Logic.LURE_EVERY then return "lure" end
    return nil
  end
  if not s.told then return "empty" end
  return nil
end

Logic.LURE_END_GRACE = 1 -- seconds after the lure's time is up before the pole is looked at
Logic.LURE_END_RECENT = 120 -- seconds: a lure that runs out this long after the last cast is told (still fishing)

-- When to look whether the lure on the pole ran out: its remaining seconds and a little more, or nil (no lure, or
-- its time not known).
function Logic.LureEndDelay(remaining)
  remaining = tonumber(remaining)
  if not remaining or remaining <= 0 then return nil end
  return remaining + Logic.LURE_END_GRACE
end

-- Whether to tell that the lure ran out (user request 2026-11-21): the reminder is on, the pole is still in hand
-- without a lure, and the player was fishing a moment ago.
-- s = { enabled, pole, lured (true, false, nil: not known), now, lastCast }
function Logic.LureEnded(s)
  if not s.enabled or not s.pole or s.lured ~= false or not s.lastCast then return false end
  return (tonumber(s.now) or 0) - s.lastCast <= Logic.LURE_END_RECENT
end

---------------------------------------------------------------------------
-- Lure on the key (ADR-067)
---------------------------------------------------------------------------

-- The lure the fishing key puts on the pole now, or nil: none while the pole has one or it is not known
-- (lured nil), without a pole, and while the last one is still on its way (pending: when the key put it
-- on). The strongest lure in the bags that the character can use and that the key has not passed over.
-- s = { enabled, pole, lured (true, false or nil), pending, now, countOf(itemID) -> count,
--       usable(itemID) -> false when the client says it cannot be used, skipped = { [itemID] = true } }
function Logic.LureToApply(s)
  if not s.enabled or not s.pole or s.lured ~= false then return nil end
  if s.pending and (tonumber(s.now) or 0) - s.pending < Logic.LURE_WAIT then return nil end
  local skipped = s.skipped or {}
  for _, lure in ipairs(Logic.LURES) do
    if not skipped[lure.item] and (tonumber(s.countOf(lure.item)) or 0) > 0
      and (s.usable == nil or s.usable(lure.item) ~= false) then
      return lure.item
    end
  end
  return nil
end

-- What became of a lure the key put on, LURE_WAIT seconds later or once the pole changed: "landed" (a
-- lure is on the pole), "retry" (not on it; the key tries it again) or "skip" (not on it after
-- LURE_TRIES presses; the key passes it over). nil while the pole's lure is not known.
function Logic.LureOutcome(lured, tries)
  if lured == true then return "landed" end
  if lured ~= false then return nil end
  if (tonumber(tries) or 0) >= Logic.LURE_TRIES then return "skip" end
  return "retry"
end

---------------------------------------------------------------------------
-- Skill
---------------------------------------------------------------------------

-- Points gained since the session began.
function Logic.SkillGain(start, now)
  if type(start) ~= "number" or type(now) ~= "number" then return 0 end
  return math_max(0, now - start)
end

-- The next rank the trainer can teach now (Data.ProfessionTiers: the cap `max` rises at `at` from
-- `level` on), or nil. The same rule as the trainer reminder of the Services module.
function Logic.NextRank(rank, max, level, tiers)
  if type(rank) ~= "number" then return nil end
  for _, tier in ipairs(tiers or {}) do
    if max == tier.max and rank >= tier.at and (tonumber(level) or 0) >= tier.level then return tier.next end
  end
  return nil
end

---------------------------------------------------------------------------
-- Sound enhancer
---------------------------------------------------------------------------

-- The sound options while fishing, so the bobber's splash (an effect sound) stands out: effects at
-- full. s = { volume (percent of the master volume), quiet (music, ambience, dialog and the effects
-- that talk over the splash off: pets, emotes, error speech), background (sound while the game is in
-- the background) }.
function Logic.SoundCVars(s)
  local volume = math_min(100, math_max(0, tonumber(s.volume) or 100)) / 100
  local values = {
    Sound_EnableAllSound = "1",
    Sound_EnableSFX = "1",
    Sound_SFXVolume = "1",
    Sound_MasterVolume = string_format("%.2f", volume),
  }
  if s.quiet ~= false then
    values.Sound_MusicVolume, values.Sound_AmbienceVolume, values.Sound_DialogVolume = "0", "0", "0"
    values.Sound_EnablePetSounds, values.Sound_EnableEmoteSounds, values.Sound_EnableErrorSpeech = "0", "0", "0"
  end
  if s.background ~= false then values.Sound_EnableSoundWhenGameIsInBG = "1" end
  return values
end

---------------------------------------------------------------------------
-- Sessions
---------------------------------------------------------------------------

function Logic.IsKind(kind)
  for _, k in ipairs(Logic.KINDS) do
    if k == kind then return true end
  end
  return false
end

-- A new running session. now: seconds since the epoch.
function Logic.NewSession(kind, now)
  return { kind = kind, started = now, elapsed = 0, resumed = now, items = {}, catches = 0, casts = 0, money = 0 }
end

-- Seconds the session has run (pauses left out).
function Logic.Elapsed(session, now)
  local running = session.resumed and math_max(0, (now or 0) - session.resumed) or 0
  return (tonumber(session.elapsed) or 0) + running
end

function Logic.IsPaused(session)
  return session.resumed == nil
end

function Logic.Pause(session, now)
  if session.resumed then
    session.elapsed = Logic.Elapsed(session, now)
    session.resumed = nil
  end
end

function Logic.Resume(session, now)
  if not session.resumed then session.resumed = now end
end

-- Where a loot window comes from. s = { fishing (IsFishingLoot), gather = { kind, at } (the last
-- gathering cast), now (same clock as gather.at) } -> "fishing" | "mining" | "herbalism" |
-- "skinning" | "other".
function Logic.SourceOf(s)
  if s.fishing then return "fishing" end
  local g = s.gather
  if g and g.kind and (tonumber(s.now) or 0) - (tonumber(g.at) or 0) <= Logic.GATHER_WINDOW then return g.kind end
  return "other"
end

-- Whether a session of `kind` counts loot from `source`.
function Logic.Counts(kind, source)
  if kind == "all" then return true end
  return kind ~= nil and kind == source
end

-- Whether a session counts the casts of Fishing.
function Logic.CountsCasts(kind)
  return kind == "fishing" or kind == "all"
end

-- Stopping by itself (P36, user request 2026-11-11): a fishing session ends when a weapon that is not a fishing pole
-- goes in the main hand (classID, subClassID of that item; nil for an empty hand, which ends nothing). The window
-- then shows the result for SESSION_LINGER seconds and closes.
Logic.SESSION_LINGER = 60
function Logic.WeaponEndsSession(kind, classID, subClassID)
  return kind == "fishing" and classID == Logic.POLE_CLASS and subClassID ~= Logic.POLE_SUBCLASS
end

function Logic.AddItem(session, itemID, count)
  count = tonumber(count) or 1
  if count <= 0 then return end
  session.items[itemID] = (session.items[itemID] or 0) + count
end

-- The session's items with values, most valuable first: { { itemID, count, each, total, from } },
-- total copper (items and money). priceOf(itemID) -> copper, from (or nil: the item counts 0).
function Logic.Valued(items, money, priceOf)
  local list, total = {}, tonumber(money) or 0
  for itemID, count in pairs(items or {}) do
    local each, from = priceOf(itemID)
    each = tonumber(each) or 0
    local value = each * count
    list[#list + 1] = { itemID = itemID, count = count, each = each, total = value, from = from }
    total = total + value
  end
  table_sort(list, function(a, b)
    if a.total ~= b.total then return a.total > b.total end
    if a.count ~= b.count then return a.count > b.count end
    return a.itemID < b.itemID
  end)
  return list, total
end

-- Number of items in all.
function Logic.ItemCount(items)
  local n = 0
  for _, count in pairs(items or {}) do n = n + count end
  return n
end

-- amount per hour, or nil while the session is too young to tell.
function Logic.PerHour(amount, seconds)
  seconds = tonumber(seconds) or 0
  if seconds < Logic.RATE_SECONDS then return nil end
  return math_floor((tonumber(amount) or 0) * 3600 / seconds + 0.5)
end

-- Catches per cast in whole percent, or nil before the first cast.
function Logic.HitRate(catches, casts)
  casts = tonumber(casts) or 0
  if casts <= 0 then return nil end
  return math_min(100, math_floor((tonumber(catches) or 0) * 100 / casts + 0.5))
end

-- A duration as a clock: "42:10", "1:02:05".
function Logic.Clock(seconds)
  seconds = math_max(0, math_floor(tonumber(seconds) or 0))
  local h, m, s = math_floor(seconds / 3600), math_floor(seconds / 60) % 60, seconds % 60
  if h > 0 then return string_format("%d:%02d:%02d", h, m, s) end
  return string_format("%d:%02d", m, s)
end

-- Whether a stopped session is worth a line in the history: some loot, or long enough.
function Logic.ShouldKeep(session, now)
  if next(session.items or {}) ~= nil or (tonumber(session.money) or 0) > 0 then return true end
  return Logic.Elapsed(session, now) >= Logic.KEEP_SECONDS
end

-- The history line of a stopped session; value: its worth at the prices of the moment; skill: the
-- profession's rank now (nil without one).
function Logic.Record(session, now, value, skill)
  local items = {}
  for itemID, count in pairs(session.items or {}) do items[itemID] = count end
  return {
    kind = session.kind, started = session.started, duration = Logic.Elapsed(session, now), items = items,
    catches = session.catches or 0, casts = session.casts or 0, money = session.money or 0, value = tonumber(value) or 0,
    skillFrom = session.skillStart, skillTo = skill, zone = session.zone,
  }
end

-- Gold per hour by place (C4-1): the history's records of a kind (or of every kind with "all"), summed per zone; a
-- place shows once its sessions add up to Logic.RATE_SECONDS. -> { { zone, perHour, value, seconds, sessions } },
-- the best first.
function Logic.ZoneRates(history, kind)
  local by, order = {}, {}
  for _, r in ipairs(history or {}) do
    if r.zone and (kind == "all" or r.kind == kind) then
      local z = by[r.zone]
      if not z then
        z = { zone = r.zone, value = 0, seconds = 0, sessions = 0 }
        by[r.zone] = z
        order[#order + 1] = z
      end
      z.value = z.value + (tonumber(r.value) or 0) + (tonumber(r.money) or 0)
      z.seconds = z.seconds + (tonumber(r.duration) or 0)
      z.sessions = z.sessions + 1
    end
  end
  local out = {}
  for _, z in ipairs(order) do
    if z.seconds >= Logic.RATE_SECONDS then
      z.perHour = Logic.PerHour(z.value, z.seconds) or 0
      out[#out + 1] = z
    end
  end
  table_sort(out, function(a, b)
    if a.perHour ~= b.perHour then return a.perHour > b.perHour end
    return a.zone < b.zone
  end)
  return out
end

-- Node memory (C4-2): a gathered node joins the list of its map, or counts again when one is already this close
-- (map units, 0–1). nodes = { { x, y, kind, seen } }; returns the node.
Logic.NODE_NEAR = 0.006
Logic.NODES_PER_MAP = 400
function Logic.RememberNode(nodes, x, y, kind, now)
  for _, n in ipairs(nodes) do
    if n.kind == kind then
      local dx, dy = n.x - x, n.y - y
      if dx * dx + dy * dy <= Logic.NODE_NEAR * Logic.NODE_NEAR then
        n.seen, n.last = (n.seen or 1) + 1, now
        return n
      end
    end
  end
  local n = { x = x, y = y, kind = kind, seen = 1, last = now }
  nodes[#nodes + 1] = n
  if #nodes > Logic.NODES_PER_MAP then table.remove(nodes, 1) end
  return n
end

-- The node of a kind nearest to a point, and its distance in map units; nil when none.
function Logic.NearestNode(nodes, x, y, kind)
  local best, bestD
  for _, n in ipairs(nodes or {}) do
    if kind == nil or n.kind == kind then
      local dx, dy = n.x - x, n.y - y
      local d = dx * dx + dy * dy
      if not bestD or d < bestD then best, bestD = n, d end
    end
  end
  return best, bestD and math.sqrt(bestD) or nil
end

-- Puts a record on top of the history and drops the oldest past max.
function Logic.PushHistory(history, record, max)
  table.insert(history, 1, record)
  max = tonumber(max) or Logic.HISTORY_MAX
  for i = #history, max + 1, -1 do history[i] = nil end
  return history
end

---------------------------------------------------------------------------
-- Where to fish (P21-3, Data.LoadFishing)
--   data.areas[areaID] = { uiMapID, base skill, { itemID, chance, ... } }
--   data.holes = { { name, { itemID, chance, ... }, { [uiMapID] = { x, y, ... } } } }
---------------------------------------------------------------------------

Logic.CLEAN_AFTER = 95 -- skill over an area's base from which no fish gets away (CMaNGOS: chance = skill - base + 5)
Logic.SEARCH_MAX = 6
Logic.WHERE_MAX = 8
Logic.HERE_FISH = 3 -- fish named for the area the player is in
Logic.HERE_MIN_CHANCE = 1 -- percent

-- The skill an area's catches start from (at least 1) and the one from which none gets away.
function Logic.SkillRange(base)
  base = tonumber(base) or 0
  return math_max(1, base), math_max(1, base + Logic.CLEAN_AFTER)
end

local function chanceIn(loot, itemID)
  for i = 1, #loot, 2 do
    if loot[i] == itemID then return loot[i + 1] end
  end
  return nil
end

-- Items whose name holds `query` (lower-cased by `lower`), those starting with it first, then by name; at most
-- `max`. nameOf(itemID) -> the name shown.
function Logic.FishSearch(items, query, nameOf, lower, max)
  query = lower(query or "")
  if query == "" then return {} end
  local found = {}
  for itemID in pairs(items) do
    local name = nameOf(itemID) or ""
    local at = lower(name):find(query, 1, true)
    if at then found[#found + 1] = { itemID = itemID, name = name, first = at == 1 } end
  end
  table_sort(found, function(a, b)
    if a.first ~= b.first then return a.first end
    if a.name ~= b.name then return a.name < b.name end
    return a.itemID < b.itemID
  end)
  local out = {}
  for i = 1, math_min(#found, tonumber(max) or Logic.SEARCH_MAX) do out[i] = found[i].itemID end
  return out
end

-- The lowest base skill of the areas on a map (a fishing hole asks its water's skill), or nil.
function Logic.MapSkill(data, map)
  local best
  for _, a in pairs(data.areas) do
    if a[1] == map and (best == nil or a[2] < best) then best = a[2] end
  end
  return best
end

-- Where an item is caught: { kind = "area", area, map, base, chance } for open water and
-- { kind = "hole", name, map, base, chance, spots } for a fishing hole on a map.
function Logic.WhereRows(data, itemID)
  local rows = {}
  for area, a in pairs(data.areas) do
    local chance = chanceIn(a[3], itemID)
    if chance then rows[#rows + 1] = { kind = "area", area = area, map = a[1], base = a[2], chance = chance } end
  end
  for _, h in ipairs(data.holes) do
    local chance = chanceIn(h[2], itemID)
    if chance then
      for map, spots in pairs(h[3]) do
        rows[#rows + 1] = { kind = "hole", name = h[1], map = map, base = Logic.MapSkill(data, map), chance = chance,
          spots = spots }
      end
    end
  end
  return rows
end

-- Sorts rows for a player with `skill` (nil: unknown, every row counts as within reach): the ones the skill
-- catches from first, then the nearer (row.yards; nil = another continent, last), then the likelier.
function Logic.SortWhere(rows, skill)
  local function reach(r)
    if skill == nil then return true end
    return skill >= (Logic.SkillRange(r.base))
  end
  table_sort(rows, function(a, b)
    local ra, rb = reach(a), reach(b)
    if ra ~= rb then return ra end
    if (a.yards ~= nil) ~= (b.yards ~= nil) then return a.yards ~= nil end
    if a.yards and b.yards and a.yards ~= b.yards then return a.yards < b.yards end
    if a.chance ~= b.chance then return a.chance > b.chance end
    return (a.area or 0) < (b.area or 0)
  end)
  for _, r in ipairs(rows) do r.reachable = reach(r) end
  return rows
end

-- The spot of `spots` ({ x, y, ... }, 0-100) nearest to (px, py) on the same map, as x, y; the first one without a
-- position.
function Logic.NearestSpot(spots, px, py)
  local bx, by, best
  for i = 1, #spots - 1, 2 do
    local x, y = spots[i], spots[i + 1]
    local d = px and py and ((x - px) ^ 2 + (y - py) ^ 2) or 0
    if best == nil or d < best then bx, by, best = x, y, d end
  end
  return bx, by
end

-- Every fishing hole spot on a map, from all kinds: { x, y, ... } (water to aim an area's waypoint at).
function Logic.MapSpots(data, map)
  local out = {}
  for _, h in ipairs(data.holes) do
    local spots = h[3][map]
    if spots then
      for i = 1, #spots do out[#out + 1] = spots[i] end
    end
  end
  return out
end

-- The areas on a map with their likeliest fish: { { area, base, fish = { { itemID, chance }, ... } } }, the
-- lowest base first; at most HERE_FISH fish from HERE_MIN_CHANCE on.
function Logic.HereRows(data, map)
  local rows = {}
  for area, a in pairs(data.areas) do
    if a[1] == map then
      local fish = {}
      for i = 1, #a[3], 2 do
        if #fish < Logic.HERE_FISH and a[3][i + 1] >= Logic.HERE_MIN_CHANCE then
          fish[#fish + 1] = { itemID = a[3][i], chance = a[3][i + 1] }
        end
      end
      rows[#rows + 1] = { area = area, base = a[2], fish = fish }
    end
  end
  table_sort(rows, function(a, b)
    if a.base ~= b.base then return a.base < b.base end
    return a.area < b.area
  end)
  return rows
end

---------------------------------------------------------------------------
-- Skill-up guide (P21-4): the known recipe that gives a skill point for the least gold now
---------------------------------------------------------------------------

-- The odds of a skill point per craft, by the colour the client gives a recipe. Orange always gives one;
-- yellow and green fall from about one to none across their range (the client tells the colour, not where
-- in it the skill is), so their middle is taken.
Logic.SKILLUP_CHANCE = { optimal = 1, medium = 0.75, easy = 0.25, trivial = 0 }
Logic.GUIDE_ROWS = 6

-- The guide's tabs (P35, ADR-068): every colour, one colour, or what the profession makes that is an upgrade.
Logic.GUIDE_FILTERS = { "all", "optimal", "medium", "easy", "upgrades" }
Logic.GUIDE_COLORS = { "optimal", "medium", "easy" }

local function worthACraft(r)
  return (Logic.SKILLUP_CHANCE[r.difficulty] or 0) > 0 and #(r.reagents or {}) > 0
end

-- The recipes worth a craft now, cheapest point first: { { recipe, chance, cost, perPoint, canMake, unknown } }
-- (cost: copper of one craft's reagents; perPoint: cost / chance; unknown: a reagent has no price; canMake: crafts
-- the bags hold the reagents for). priceOf(itemID) -> copper or nil; have(itemID) -> count. At most `max`;
-- color ("optimal", "medium", "easy") keeps that colour only. opts (ADR-087, the same scoring as the route):
--   chanceOf(recipe) -> odds of a point | nil (the recipe's thresholds; nil: the colour's SKILLUP_CHANCE)
--   sellOf(itemID) -> copper | nil: what a product sells back for (back, per craft; shown, it does not rank)
function Logic.SkillUpPlan(recipes, priceOf, have, max, color, opts)
  local out = {}
  local chanceOf = opts and opts.chanceOf or function() return nil end
  local sellOf = opts and opts.sellOf or function() return nil end
  for _, r in ipairs(recipes or {}) do
    local chance = Logic.SKILLUP_CHANCE[r.difficulty] or 0
    if worthACraft(r) and (color == nil or r.difficulty == color) then
      local exact = chanceOf(r)
      if type(exact) == "number" and exact > 0 then chance = exact end
      local cost, unknown, canMake = 0, false, nil
      for _, reagent in ipairs(r.reagents) do
        local price = priceOf(reagent.itemID)
        if price then cost = cost + price * reagent.count else unknown = true end
        local n = math_floor((tonumber(have(reagent.itemID)) or 0) / reagent.count)
        if canMake == nil or n < canMake then canMake = n end
      end
      local back = (r.item and sellOf(r.item) or 0) * (r.made or 1)
      out[#out + 1] = { recipe = r, chance = chance, cost = cost, back = back, perPoint = cost / chance,
        canMake = canMake or 0, unknown = unknown }
    end
  end
  table_sort(out, function(a, b)
    if a.unknown ~= b.unknown then return not a.unknown end
    if a.perPoint ~= b.perPoint then return a.perPoint < b.perPoint end
    if a.chance ~= b.chance then return a.chance > b.chance end
    return (a.recipe.name or "") < (b.recipe.name or "")
  end)
  for i = #out, (tonumber(max) or Logic.GUIDE_ROWS) + 1, -1 do out[i] = nil end
  return out
end

-- How many recipes worth a craft each colour has: { optimal = n, medium = n, easy = n }.
function Logic.ColorCounts(recipes)
  local counts = { optimal = 0, medium = 0, easy = 0 }
  for _, r in ipairs(recipes or {}) do
    if worthACraft(r) and counts[r.difficulty] then counts[r.difficulty] = counts[r.difficulty] + 1 end
  end
  return counts
end

---------------------------------------------------------------------------
-- Upgrades (P35, docs/24-FEATURE-PROFESSIONS.md §Yükseltmeler, ADR-068): what the profession makes that is better
-- than what the character wears, by the upgrade source the player picked (Services/Upgrades).
---------------------------------------------------------------------------

Logic.UPGRADE_ROWS = 8
-- Equip slots that are not worn gear: no upgrade source is asked about them.
Logic.NOT_GEAR = { INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true, INVTYPE_NON_EQUIP_IGNORE = true }

-- One craft's reagents in copper, or nil when one has no price.
local function reagentCost(reagents, priceOf)
  local cost = 0
  for _, r in ipairs(reagents or {}) do
    local price = priceOf(r.itemID)
    if not price then return nil end
    cost = cost + price * r.count
  end
  return cost
end

-- The recipes that make gear: the known ones (the profession window's), then the ones a trainer (or the profession)
-- teaches at the skill now, each item once: { { recipe, item, known, color, cost, learnCost } }.
-- opts = { recipes (window), data (Logic.DecodeRecipe rows), rank, known(dataRecipe) -> bool, priceOf(itemID),
-- gear(itemID) -> bool }. color: the window's for a known recipe, Logic.RecipeColor at the skill for the others.
function Logic.UpgradeCandidates(opts)
  local out, seen = {}, {}
  local gear, priceOf = opts.gear, opts.priceOf
  for _, r in ipairs(opts.recipes or {}) do
    if r.item and not seen[r.item] and gear(r.item) then
      seen[r.item] = true
      out[#out + 1] = { recipe = r, item = r.item, known = true, color = r.difficulty, cost = reagentCost(r.reagents, priceOf) }
    end
  end
  local rank = tonumber(opts.rank)
  if rank then
    for _, r in ipairs(opts.data or {}) do
      local teaches = r.source == "trainer" or r.source == "profession"
      if r.item and not seen[r.item] and teaches and (r.learn or r.yellow or 1) <= rank and not opts.known(r) and gear(r.item) then
        seen[r.item] = true
        out[#out + 1] = { recipe = r, item = r.item, known = false, color = Logic.RecipeColor(rank, r.yellow, r.gray),
          cost = reagentCost(r.reagents, priceOf), learnCost = r.price or 0 }
      end
    end
  end
  return out
end

-- The candidates whose item is an upgrade, the biggest upgrade first (user request 2026-11-17), then known ones,
-- then the cheaper craft (no price last): the first `max`, how many there are, how many the source could not tell
-- yet and how many were left out for the character's level. check(itemID) -> true | false | nil. opts (optional):
-- pct(itemID) -> the upgrade percentage or nil (those without one come after the ones with); level (the
-- character's), needs(itemID) -> the level the item needs or nil; onlyLevel: leave out what needs a higher level.
-- c.needs is set on an item that needs a higher level than the character's.
function Logic.UpgradePlan(candidates, check, max, opts)
  opts = opts or {}
  local level, needsOf, pct = tonumber(opts.level), opts.needs, opts.pct
  local out, pending, tooHigh = {}, 0, 0
  for i, c in ipairs(candidates or {}) do
    local answer = check(c.item)
    if answer == true then
      local needs = level and needsOf and tonumber(needsOf(c.item)) or nil
      c.needs = (needs and needs > level) and needs or nil
      if c.needs and opts.onlyLevel then
        tooHigh = tooHigh + 1
      else
        c.order = i
        c.pct = pct and tonumber(pct(c.item)) or nil
        out[#out + 1] = c
      end
    elseif answer == nil then
      pending = pending + 1
    end
  end
  table_sort(out, function(a, b)
    if (a.pct == nil) ~= (b.pct == nil) then return a.pct ~= nil end
    if a.pct and a.pct ~= b.pct then return a.pct > b.pct end
    if a.known ~= b.known then return a.known end
    if (a.cost == nil) ~= (b.cost == nil) then return a.cost ~= nil end
    if a.cost and a.cost ~= b.cost then return a.cost < b.cost end
    return a.order < b.order
  end)
  local total = #out
  for i = total, (tonumber(max) or Logic.UPGRADE_ROWS) + 1, -1 do out[i] = nil end
  return out, total, pending, tooHigh
end

---------------------------------------------------------------------------
-- Skill-up route (P21-4b, docs/24-FEATURE-PROFESSIONS.md §Yol planı, ADR-053): the cheapest way from the skill
-- now to the rank's cap, point by point, over every recipe the character knows or can learn from a trainer
-- (Data/Recipes: the client's thresholds, CMaNGOS's trainers and recipe items).
---------------------------------------------------------------------------

Logic.SOURCE = { [0] = "unknown", "trainer", "item", "profession" }
Logic.CHEAPER = 0.6 -- a recipe this share of the recommended one's cost per point (or less) is pointed out
Logic.ROUTE_ROWS = 8

-- A Data/Recipes row as a table. trainerLists: the line's Data/Recipes trainers (who teaches a trainer recipe: its
-- row's 11th field indexes them; the 12th, a recipe item it also has).
function Logic.DecodeRecipe(row, trainerLists)
  local reagents = {}
  local list = row[10] or {}
  for i = 1, #list - 1, 2 do reagents[#reagents + 1] = { itemID = list[i], count = list[i + 1] } end
  local source = Logic.SOURCE[row[7]] or "unknown"
  return {
    spell = row[1], item = row[2] ~= 0 and row[2] or nil, made = row[3], learn = row[4] > 0 and row[4] or nil,
    yellow = row[5], gray = row[6], source = source,
    price = source == "trainer" and row[8] or nil, recipeItem = source == "item" and row[8] or nil,
    ups = row[9] or 1, reagents = reagents,
    trainers = source == "trainer" and row[11] and trainerLists and trainerLists[row[11]] or nil,
    altItem = source == "trainer" and (row[12] or 0) > 0 and row[12] or nil,
  }
end

-- A recipe as a character of a faction learns it (pure): a trainer recipe only trainers of the other side teach
-- (user report 2026-11-21: Barbecued Buzzard Wing, only Slagg in Hammerfall, was shown at Stormwind's trainer) is
-- learned from its recipe item when it has one, else from nowhere CraftBuddy knows. friendly(npc) -> bool | nil
-- (nil: the trainer's side is not known, it counts). The recipe itself is not changed; a copy when it must be.
function Logic.ForFaction(recipe, friendly)
  if recipe.source ~= "trainer" or not recipe.trainers or not friendly then return recipe end
  for _, id in ipairs(recipe.trainers) do
    if friendly(id) ~= false then return recipe end
  end
  local copy = {}
  for k, v in pairs(recipe) do copy[k] = v end
  copy.price, copy.trainers, copy.otherSide = nil, nil, recipe.trainers
  if recipe.altItem then
    copy.source, copy.recipeItem = "item", recipe.altItem
  else
    copy.source = "unknown"
  end
  return copy
end

-- Where green starts: halfway from yellow to gray (the client's rule).
function Logic.GreenAt(yellow, gray)
  return math_floor((yellow + gray) / 2)
end

-- The colour a recipe has at a skill: "optimal" (orange), "medium" (yellow), "easy" (green), "trivial" (gray).
function Logic.RecipeColor(skill, yellow, gray)
  if skill < yellow then return "optimal" end
  if skill < Logic.GreenAt(yellow, gray) then return "medium" end
  if skill < gray then return "easy" end
  return "trivial"
end

-- The odds of a point per craft at a skill: one while orange, then falling to none at gray.
function Logic.SkillChance(skill, yellow, gray)
  if skill >= gray then return 0 end
  if skill < yellow or gray <= yellow then return 1 end
  return (gray - skill) / (gray - yellow)
end

-- One craft's reagents in copper, or nil when one has no price.
local function craftCost(recipe, priceOf)
  return reagentCost(recipe.reagents, priceOf)
end

-- The cheapest route from skill `from` to `to`:
--   { steps = { { from, to, recipe, crafts, cost, learnCost } }, cost, crafts, learnCost, reagents = { [itemID] = n },
--     gap = skill | nil, unpriced = n }
-- opts = { recipes = { decoded }, from, to, priceOf(itemID) -> copper | nil, known(recipe) -> bool,
--          paid = { [recipe] = true } (trainer recipes bought earlier on the way) }
-- A recipe counts when the character knows it, or a trainer (or the profession itself) teaches it at that skill.
-- At each point the recipe with the least expected cost per point wins: what a craft's reagents cost / (odds ×
-- points per craft). What the products sell back for is shown (FullPath: sell, net) but does not choose (ADR-087:
-- counting it chose 69 knives for 5 points, a near-gray recipe whose product sells back almost all of its cost). A trainer's price is paid once, the first time its recipe is used; each trainer
-- recipe the route buys is tried without (the most expensive first, Logic.ROUTE_TRIES), and stays out when the
-- whole route, its price included, comes out cheaper. gap: the first point no usable recipe covers.
Logic.ROUTE_TRIES = 12
-- A recipe near gray (less than this chance of a point a craft) is not picked while one with more is there: it is
-- cheap per point on paper but asks for dozens of crafts (user reports 2026-11-16: 69 knives for 5 points, 78
-- grinding stones for 9). Guides switch recipes when one turns green, too.
Logic.MIN_CHANCE = 0.3
-- A step's crafts are enough to reach its end this often, not on average (user report 2026-11-16: "craft 20 and you
-- are at 85" left a friend at 83-84; the average reaches it about 6 times in 10 on a yellow recipe). The normal
-- approximation of a sum of geometric draws: mean + Z × sd, Z = 1.28 for 90 %.
Logic.SURE_Z = 1.28

-- Crafts that reach a step's end with SURE_Z confidence: mean and var of the crafts its points take.
function Logic.SureCrafts(mean, var)
  return math_ceil(mean + Logic.SURE_Z * math.sqrt(var or 0) - 1e-9)
end

local function routePass(opts, usable, left)
  local prefer = opts.prefer or function() return nil end
  local plan = { steps = {}, cost = 0, crafts = 0, learnCost = 0, reagents = {} }
  local paid, step = opts.paid, nil
  for skill = opts.from, (opts.to or opts.from) - 1 do
    -- [1]: recipes with at least MIN_CHANCE a craft, [2]: any; the first that has one wins
    local tiers = { {}, {} }
    local wanted = prefer(skill)
    for _, u in ipairs(usable) do
      if u.learn <= skill and not left[u.recipe] then
        local chance = Logic.SkillChance(skill, u.recipe.yellow, u.recipe.gray) * (u.recipe.ups or 1)
        if chance > 0 then
          local per = u.cost / chance
          local isWanted = wanted and (wanted[u.recipe.item or 0] or wanted[u.recipe.spell])
          for t = (chance >= Logic.MIN_CHANCE) and 1 or 2, 2 do
            local tier = tiers[t]
            if not tier.best or per < tier.bestPer or (per == tier.bestPer and chance > tier.bestChance)
              or (per == tier.bestPer and chance == tier.bestChance and u.recipe.spell < tier.best.recipe.spell) then
              tier.best, tier.bestPer, tier.bestChance = u, per, chance
            end
            if isWanted and (not tier.pick or per < tier.pickPer) then
              tier.pick, tier.pickPer, tier.pickChance = u, per, chance
            end
          end
        end
      end
    end
    local tier = tiers[1].best and tiers[1] or tiers[2]
    local best, bestPer, bestChance = tier.best, tier.bestPer, tier.bestChance
    -- the guide's recommended recipe at this skill, when usable (and not near gray while a better one is there)
    local pick, pickPer, pickChance = tier.pick, tier.pickPer, tier.pickChance
    local cheaper -- a recipe much cheaper than the recommended one now (docs/26 §11.1: "X is 40 % cheaper now")
    if pick then
      if best ~= pick and bestPer < pickPer * Logic.CHEAPER then cheaper = best.recipe end
      best, bestPer, bestChance = pick, pickPer, pickChance
    end
    if not best then
      plan.gap = skill
      break
    end
    local crafts = 1 / bestChance
    local p = math_min(1, bestChance)
    local var = (1 - p) / (p * p) -- a geometric draw: crafts until the point comes
    if not step or step.recipe ~= best.recipe then
      step = { from = skill, to = skill + 1, recipe = best.recipe, crafts = 0, cost = 0, learnCost = 0,
        known = best.known, unitCost = best.cost, recommended = pick ~= nil, cheaper = cheaper }
      if not best.known and not paid[best.recipe] then
        paid[best.recipe] = true
        step.learnCost = best.recipe.price or 0
        plan.learnCost = plan.learnCost + step.learnCost
      end
      plan.steps[#plan.steps + 1] = step
    else
      step.to = skill + 1
    end
    step.crafts = step.crafts + crafts
    step.var = (step.var or 0) + var
  end
  -- what the route costs in the end: whole crafts at their net cost, and the trainers
  local total = plan.learnCost
  for _, st in ipairs(plan.steps) do total = total + Logic.SureCrafts(st.crafts, st.var) * st.unitCost end
  plan.total = total
  return plan
end

function Logic.RoutePlan(opts)
  local priceOf, known = opts.priceOf, opts.known or function() return false end
  local usable, unpriced = {}, 0
  for _, r in ipairs(opts.recipes or {}) do
    local isKnown = known(r) == true
    if isKnown or r.source == "trainer" or r.source == "profession" then
      local cost = craftCost(r, priceOf)
      if cost then
        usable[#usable + 1] = { recipe = r, cost = cost, known = isKnown,
          learn = isKnown and 0 or (r.learn or r.yellow) }
      else
        unpriced = unpriced + 1
      end
    end
  end
  local before = opts.paid or {}
  local function pass(left)
    local paid = {}
    for r in pairs(before) do paid[r] = true end
    local p = routePass({ from = opts.from, to = opts.to, prefer = opts.prefer, paid = paid }, usable, left)
    p.paid = paid
    return p
  end
  local left = {}
  local plan = pass(left)
  local tries = {}
  for _, st in ipairs(plan.steps) do
    if st.learnCost > 0 and not st.recommended then tries[#tries + 1] = st end
  end
  table_sort(tries, function(x, y) return x.learnCost > y.learnCost end)
  for i = 1, math_min(#tries, Logic.ROUTE_TRIES) do
    local r = tries[i].recipe
    left[r] = true
    local without = pass(left)
    if without.total < plan.total and (without.gap or math.huge) >= (plan.gap or math.huge) then
      plan = without
    else
      left[r] = nil
    end
  end
  for r in pairs(plan.paid) do before[r] = true end -- FullPath: bought once for the whole way
  plan.paid = nil
  plan.unpriced = unpriced
  for _, s in ipairs(plan.steps) do
    s.average = math_ceil(s.crafts - 1e-9) -- what the step takes on average
    s.crafts = Logic.SureCrafts(s.crafts, s.var)
    s.cost = s.crafts * s.unitCost
    plan.cost = plan.cost + s.cost
    plan.crafts = plan.crafts + s.crafts
    for _, r in ipairs(s.recipe.reagents) do
      plan.reagents[r.itemID] = (plan.reagents[r.itemID] or 0) + r.count * s.crafts
    end
  end
  plan.cost = plan.cost + plan.learnCost
  return plan
end

---------------------------------------------------------------------------
-- The whole way to 300 (docs/26 §11.1, C3-1): the route rank by rank, a trainer step at each cap
---------------------------------------------------------------------------

Logic.RANK_CAPS = { 75, 150, 225, 300 }
Logic.RANK_KEYS = { [75] = "RANK_JOURNEYMAN", [150] = "RANK_EXPERT", [225] = "RANK_ARTISAN" } -- the rank learned AT that cap
Logic.SKILL_TOP = 300

-- The cap after a skill: 75, 150, 225 or 300.
function Logic.CapAfter(skill)
  for _, cap in ipairs(Logic.RANK_CAPS) do
    if skill < cap then return cap end
  end
  return Logic.SKILL_TOP
end

-- The whole way from the skill now to `to` (300): make steps from Logic.RoutePlan, rank by rank, and a "learn" step
-- wherever the skill meets a rank's cap the character has not trained past.
--   opts = { recipes, from, max (the cap now), to, priceOf, known, sellOf(itemID) -> copper | nil,
--            prefer(skill) -> { [itemID or spell] = true } | nil (Data/Guides/Crafting: the recommended recipes),
--            rankOf(cap) -> sources.ranks entry for the rank up to cap | nil (Cooking, First Aid: a book, then a quest),
--            specs = Logic.OpenSpecs(...) | nil (the specializations still open: a step where the skill reaches one) }
--   -> { steps = { { kind = "make", from, to, recipe, crafts, cost, learnCost, known, sell, net }
--                | { kind = "learn", at, rankKey, book = name | nil, item = itemID | nil, quest = true | nil }
--                | { kind = "spec", at, group = sources.specs entry } },
--        cost, sell, net, crafts, reagents, gap }
-- sell: what the products bring back for sure (sellOf × made × crafts); net = cost − sell.
function Logic.FullPath(opts)
  local to = opts.to or Logic.SKILL_TOP
  local skill, max = opts.from or 1, opts.max or Logic.CapAfter(opts.from or 1)
  local path = { steps = {}, cost = 0, sell = 0, net = 0, crafts = 0, reagents = {}, from = skill, to = to }
  local sellOf = opts.sellOf or function() return nil end
  local paid = {} -- a trainer recipe bought under one rank is not bought again under the next
  -- the specializations ahead, by skill (one passed already is not a step: Missing recipes keeps it)
  local specs = {}
  for _, g in ipairs(opts.specs or {}) do
    if g.need >= skill and g.need < to then specs[#specs + 1] = g end
  end
  table_sort(specs, function(a, b) return a.need < b.need end)
  local nextSpec = 1
  while skill < to do
    if skill >= max then
      local key = Logic.RANK_KEYS[max]
      if not key then break end
      local step = { kind = "learn", at = max, rankKey = key }
      max = math_min(Logic.SKILL_TOP, max + 75)
      -- not every rank comes from a trainer (user report 2026-11-14: "learn Expert at a trainer", no book)
      local rank = opts.rankOf and opts.rankOf(max)
      if rank and rank.item then
        step.book, step.item = rank.name, rank.item
      elseif rank and rank.q then
        step.quest = true
      elseif rank and rank.t then -- Expert, Artisan: only some trainers (Data/Recipes/RankTrainers.lua)
        step.trainers, step.level = rank.t, rank.level
      end
      path.steps[#path.steps + 1] = step
    end
    -- a specialization opens here (after the rank, when both come at one cap: Leatherworking at 225)
    while specs[nextSpec] and specs[nextSpec].need <= skill do
      path.steps[#path.steps + 1] = { kind = "spec", at = specs[nextSpec].need, group = specs[nextSpec] }
      nextSpec = nextSpec + 1
    end
    local segTo = math_min(max, to)
    if specs[nextSpec] and specs[nextSpec].need < segTo then segTo = specs[nextSpec].need end
    local plan = Logic.RoutePlan({ recipes = opts.recipes, from = skill, to = segTo, priceOf = opts.priceOf, known = opts.known,
      prefer = opts.prefer, paid = paid })
    for _, s in ipairs(plan.steps) do
      s.kind = "make"
      local each = s.recipe.item and sellOf(s.recipe.item) or nil
      s.sell = each and each * (s.recipe.made or 1) * s.crafts or 0
      s.net = s.cost + (s.learnCost or 0) - s.sell
      path.steps[#path.steps + 1] = s
      path.sell = path.sell + s.sell
    end
    path.cost = path.cost + plan.cost
    path.crafts = path.crafts + plan.crafts
    for id, n in pairs(plan.reagents) do path.reagents[id] = (path.reagents[id] or 0) + n end
    if plan.gap then
      path.gap = plan.gap
      break
    end
    skill = segTo
  end
  path.net = path.cost - path.sell
  return path
end

-- The way in parts, one per rank cap (user request 2026-12-18: "to 150 this much, to 225 this much, to 300 this
-- much", line by line): each cap past the path's start and before its end (its gap, else its `to`), then the end.
-- Each part counts from the start, not from the part before: { { to, steps, cost, sell } }; cost is what the steps
-- cost to buy (reagents and the trainer, as path.cost), sell what their products bring back (as path.sell). A learn or
-- specialization step at a cap belongs to the way past it; the last part has every step.
function Logic.PathMilestones(path)
  local from, last = path.from or 1, path.gap or path.to or Logic.SKILL_TOP
  local marks = {}
  for _, cap in ipairs(Logic.RANK_CAPS) do
    if cap > from and cap < last then marks[#marks + 1] = cap end
  end
  marks[#marks + 1] = last
  local out, i, steps, cost, sell = {}, 1, 0, 0, 0
  local all = path.steps or {}
  for n, mark in ipairs(marks) do
    while all[i] do
      local s = all[i]
      local inside
      if n == #marks then
        inside = true
      elseif s.kind == "learn" or s.kind == "spec" then
        inside = s.at < mark
      else
        inside = s.to <= mark
      end
      if not inside then break end
      steps = steps + 1
      if s.kind ~= "learn" and s.kind ~= "spec" then
        cost = cost + (s.cost or 0) + (s.learnCost or 0)
        sell = sell + (s.sell or 0)
      end
      i = i + 1
    end
    out[#out + 1] = { to = mark, steps = steps, cost = cost, sell = sell }
  end
  return out
end

---------------------------------------------------------------------------
-- Specializations (user request 2026-11-24: "Armorsmith opens with a quest in Blacksmithing: send me there")
---------------------------------------------------------------------------

-- The specialization groups a character can still take (pure): none of the group's options is known (the spell, or a
-- finished last quest of it), and the spell the group asks first is known (Master Swordsmith: Weaponsmith).
--   groups = sources.specs[line]; knows(spell) -> bool; done(questID) -> bool | nil
function Logic.OpenSpecs(groups, knows, done)
  local function has(o)
    if knows(o.spell) then return true end
    for _, q in ipairs(done and (o.after or o.q) or {}) do
      if done(q[1]) then return true end
    end
    return false
  end
  local out = {}
  for _, g in ipairs(groups or {}) do
    local taken = false
    for _, o in ipairs(g.options) do
      if has(o) then taken = true end
    end
    if not taken and (g.after == nil or knows(g.after)) then out[#out + 1] = g end
  end
  return out
end

-- Whether a quest's races ("A" | "H" | "AH") let a faction take it.
local function questFor(side, faction)
  return faction == nil or side == nil or side:find(faction, 1, true) ~= nil
end

-- Where a specialization's quests are got, for a faction (pure): the givers of its first quest (any of them; the
-- page goes to the nearest) and, after them, the givers of the quest it leads to (later = true: Engineering's pledge
-- at a master). place = { kind = "quest", name, m, x, y, npc, quest, title, later }
function Logic.SpecPlaces(src, option, faction)
  local P = Logic.Places(src, faction)
  local quests = src.quests or {}
  local places, seen = {}, {}
  for _, field in ipairs({ "q", "after" }) do
    for _, q in ipairs(option[field] or {}) do
      local info = quests[q[1]]
      if info and questFor(q[2], faction) and P.friendly(info[2]) and not seen[info[2] .. ":" .. field] then
        seen[info[2] .. ":" .. field] = true
        local p = P.npc("quest", info[2], { quest = q[1], title = info[1], later = field == "after" or nil })
        if p then places[#places + 1] = p end
      end
    end
  end
  return places
end

-- The index of the step the skill is on now (the first make step, or the learn step at the cap), or nil.
function Logic.PathNow(path)
  return path and path.steps[1] and 1 or nil
end

-- What the whole path needs that the character does not have: { { itemID, need, have, missing } } by missing, most first.
function Logic.ShoppingList(reagents, have)
  local list = {}
  for id, need in pairs(reagents or {}) do
    local n = tonumber(have(id)) or 0
    list[#list + 1] = { itemID = id, need = need, have = math_min(n, need), missing = math_max(0, need - n) }
  end
  table_sort(list, function(a, b)
    if (a.missing > 0) ~= (b.missing > 0) then return a.missing > 0 end
    if a.need ~= b.need then return a.need > b.need end
    return a.itemID < b.itemID
  end)
  return list
end

-- What the character can make itself for less than it costs to buy (user report 2026-11-26: the queue had 90 Bolts
-- of Linen Cloth bought at the auction house; two Linen Cloth make one for less). list: Logic.ShoppingList entries;
-- makes: item -> { { spell, made, reagents = { { itemID, count } }, line } } (known recipes, CraftViews.Makeable);
-- priceOf(itemID) -> copper | nil (the cheapest way to buy); have(itemID) -> count.
-- An entry still missing whose item a recipe makes for less a piece (reagents at priceOf / made) than priceOf, or
-- that cannot be bought at all, gets make = { spell, line, casts, made, each, buy, save } and missing 0; the
-- reagents of those casts join the list (an entry already there needs more; a new one has from = { itemID }) and are
-- looked at the same way, MAKE_DEPTH steps down. list.makes: every make, the deepest first (made first).
Logic.MAKE_DEPTH = 2
Logic.COOLDOWN_SPELLS = { -- once a day or so: not a way to make dozens (Mooncloth, the transmutes, Refined Salt)
  [18560] = true, [17187] = true, [11479] = true, [11480] = true, [17559] = true, [17560] = true, [17561] = true,
  [17562] = true, [17563] = true, [17564] = true, [17565] = true, [17566] = true, [19566] = true,
}

function Logic.MakeCover(list, makes, priceOf, have)
  local byItem = {}
  for _, e in ipairs(list) do byItem[e.itemID] = e end
  local function count(id) return tonumber(have(id)) or 0 end
  -- the cheapest recipe for one piece, or nil when a reagent has no price
  local function best(id)
    local pick, pickEach
    for _, r in ipairs(makes[id] or {}) do
      if not Logic.COOLDOWN_SPELLS[r.spell] then
        local total = 0
        for _, g in ipairs(r.reagents or {}) do
          local p = g.itemID ~= id and priceOf(g.itemID) or nil
          if not p then total = nil break end
          total = total + p * g.count
        end
        if total and #(r.reagents or {}) > 0 then
          local each = total / (r.made or 1)
          if not pickEach or each < pickEach then pick, pickEach = r, each end
        end
      end
    end
    return pick, pickEach
  end
  local made, order = {}, {}
  local function need(id, n, from, depth)
    local e = byItem[id]
    if e then
      e.need = e.need + n
    else
      e = { itemID = id, need = n, from = {} }
      byItem[id], list[#list + 1] = e, e
    end
    if from then
      e.from = e.from or {}
      e.from[#e.from + 1] = from
    end
    local h = count(id)
    e.have = math_min(h, e.need)
    e.missing = math_max(0, e.need - h - (e.make and e.make.casts * e.make.made or 0))
    e.depth = math_max(e.depth or 0, depth)
  end
  local function consider(e, depth)
    if e.missing <= 0 or made[e.itemID] or depth >= Logic.MAKE_DEPTH then return end
    local r, each = best(e.itemID)
    if not r then return end
    local buy = priceOf(e.itemID)
    if buy and each >= buy then return end
    made[e.itemID] = true
    local per = r.made or 1
    local casts = math.ceil(e.missing / per)
    e.make = { spell = r.spell, line = r.line, casts = casts, made = per, each = math_floor(each + 0.5), buy = buy,
      save = buy and math_floor((buy - each) * e.missing + 0.5) or nil }
    e.missing = 0
    order[#order + 1] = { itemID = e.itemID, spell = r.spell, line = r.line, casts = casts, depth = depth }
    for _, g in ipairs(r.reagents) do
      need(g.itemID, g.count * casts, e.itemID, depth + 1)
      consider(byItem[g.itemID], depth + 1)
    end
  end
  local start = {}
  for i, e in ipairs(list) do start[i] = e end
  for _, e in ipairs(start) do consider(e, 0) end
  table_sort(list, function(a, b)
    if (a.missing > 0) ~= (b.missing > 0) then return a.missing > 0 end
    if a.need ~= b.need then return a.need > b.need end
    return a.itemID < b.itemID
  end)
  table_sort(order, function(x, y)
    if x.depth ~= y.depth then return x.depth > y.depth end
    return x.itemID < y.itemID
  end)
  list.makes = order
  return list
end

-- What one piece of an item costs at the cheapest (pure): bought (priceOf) or made by one of makes' recipes from
-- bought reagents (one step down), whichever is less. For the guide's route and costs.
function Logic.CheapestEach(id, makes, priceOf)
  local buy = priceOf(id)
  for _, r in ipairs(makes and makes[id] or {}) do
    if not Logic.COOLDOWN_SPELLS[r.spell] and #(r.reagents or {}) > 0 then
      local total = 0
      for _, g in ipairs(r.reagents) do
        local p = g.itemID ~= id and priceOf(g.itemID) or nil
        if not p then total = nil break end
        total = total + p * g.count
      end
      if total then
        local each = total / (r.made or 1)
        if not buy or each < buy then buy = each end
      end
    end
  end
  return buy
end

-- What the character can smelt itself (user request 2026-11-16: 10 Copper Ore in the bags did not count against the
-- 50 Copper Bars the queue needs). list: Logic.ShoppingList entries; smelt: item -> { made, reagents = { { itemID,
-- count } } } of the recipes the character can use (Mining's, known); have(itemID) -> count in the bags and bank.
-- Ore (and bars, Bronze from Copper and Tin) not needed elsewhere in the list is smelted up to SMELT_DEPTH steps
-- down; each entry gets smelt = how many of its missing come from that (bars, not casts: Smelt Bronze makes 2) and
-- casts = how many smelts of it that takes, and missing goes down by it.
Logic.SMELT_DEPTH = 2

function Logic.SmeltCover(list, smelt, have)
  local pool, needed = {}, {}
  local casts, depthOf = {}, {} -- smelts per made item (all steps), and how far down each was reached
  for _, e in ipairs(list) do needed[e.itemID] = e.need end
  local function avail(id)
    if pool[id] == nil then pool[id] = math_max(0, (tonumber(have(id)) or 0) - (needed[id] or 0)) end
    return pool[id]
  end
  local function copy(t)
    local out = {}
    for k, v in pairs(t) do out[k] = v end
    return out
  end
  local take
  -- one batch of a smelt recipe from the pool (all or nothing); depth: steps already gone down
  local function batch(id, depth)
    local s = smelt[id]
    if not s or depth >= Logic.SMELT_DEPTH then return false end
    local saved, savedCasts = copy(pool), copy(casts)
    for _, r in ipairs(s.reagents) do
      if not take(r.itemID, r.count, depth + 1) then
        for k in pairs(pool) do pool[k] = saved[k] end
        for k in pairs(casts) do casts[k] = savedCasts[k] end
        return false
      end
    end
    pool[id] = avail(id) + (s.made or 1)
    casts[id] = (casts[id] or 0) + 1
    if not depthOf[id] or depth > depthOf[id] then depthOf[id] = depth end
    return true
  end
  function take(id, n, depth)
    while avail(id) < n do
      if not batch(id, depth) then return false end
    end
    pool[id] = pool[id] - n
    return true
  end
  for _, e in ipairs(list) do
    if e.missing > 0 and smelt[e.itemID] then
      local before = copy(casts)
      local got, n = 0, 0
      while got < e.missing and batch(e.itemID, 0) do
        local made = smelt[e.itemID].made or 1
        pool[e.itemID] = pool[e.itemID] - made
        got, n = got + made, n + 1
      end
      got = math_min(got, e.missing)
      if got > 0 then
        e.smelt, e.casts, e.made, e.missing = got, n, smelt[e.itemID].made or 1, e.missing - got
        e.first = {} -- the smelts this one needs first: { { itemID, casts } }
        for id, c in pairs(casts) do
          local more = c - (before[id] or 0)
          if id ~= e.itemID and more > 0 then e.first[#e.first + 1] = { itemID = id, casts = more } end
        end
        table_sort(e.first, function(x, y) return x.itemID < y.itemID end)
      end
    end
  end
  -- every smelt in the order it can be done: the deepest (ore to bar) first
  local order = {}
  for id, c in pairs(casts) do order[#order + 1] = { itemID = id, casts = c, depth = depthOf[id] or 0 } end
  table_sort(order, function(x, y)
    if x.depth ~= y.depth then return x.depth > y.depth end
    return x.itemID < y.itemID
  end)
  list.smelts = order
  return list
end

-- Where a dragged queue row lands (the Queue tab): middles = the group's rows' middles from the top of the list,
-- top to bottom (growing down), from = the dragged row's place, y = the cursor from the same top.
-- -> gap (how many rows are above the cursor: the drop line sits under that many, 0 … #middles), to (the row's new
-- place for Queue:Move; to == from: it stays).
function Logic.QueueDropPlace(middles, from, y)
  local gap = 0
  for _, m in ipairs(middles) do
    if m < y then gap = gap + 1 end
  end
  local to = gap < from and gap + 1 or gap
  return gap, math.max(1, math.min(#middles, to))
end

-- Every reagent a queue needs: entries = { { spell, count } }, recipeOf(spell) -> recipe | nil.
-- -> { [itemID] = n } (for Logic.ShoppingList); a queued recipe with no data adds nothing.
function Logic.QueueReagents(entries, recipeOf)
  local reagents = {}
  for _, e in ipairs(entries or {}) do
    local recipe = recipeOf(e.spell)
    for _, r in ipairs(recipe and recipe.reagents or {}) do
      reagents[r.itemID] = (reagents[r.itemID] or 0) + r.count * (tonumber(e.count) or 0)
    end
  end
  return reagents
end

-- Known recipes by profit (C3-3): { { recipe, cost, sale, profit, unknown } }, the best first; a recipe whose
-- reagents or product have no price comes last.
function Logic.ProfitList(recipes, priceOf, saleOf)
  local out = {}
  for _, r in ipairs(recipes) do
    if r.item and #(r.reagents or {}) > 0 then
      local cost, unknown = 0, false
      for _, reagent in ipairs(r.reagents) do
        local p = priceOf(reagent.itemID)
        if p then cost = cost + p * reagent.count else unknown = true end
      end
      local each = saleOf(r.item)
      local sale = each and each * (r.made or 1) or nil
      out[#out + 1] = { recipe = r, cost = cost, sale = sale, unknown = unknown or sale == nil,
        profit = (sale or 0) - cost }
    end
  end
  table_sort(out, function(a, b)
    if a.unknown ~= b.unknown then return not a.unknown end
    if a.profit ~= b.profit then return a.profit > b.profit end
    return a.recipe.spell < b.recipe.spell
  end)
  return out
end

-- Where a route ends: the cap now, or (at the cap) nothing until the next rank is trained.
function Logic.RouteTarget(rank, max)
  if type(rank) ~= "number" or type(max) ~= "number" or rank >= max then return nil end
  return max
end

---------------------------------------------------------------------------
-- Skinnable corpse mark (docs/24-FEATURE-PROFESSIONS.md §Deri yüzülebilir ceset, ADR-065)
---------------------------------------------------------------------------

-- The interact key's soft targeting the mark holds (Services/CVarGuard.lua, shared with Conveniences' glows).
Logic.InteractReach = ns.Services.CVarGuard.InteractReach

-- The Skinning skill a corpse of a level needs, as the classic server rules it (CMaNGOS Spell::CheckCast):
-- below 100 skill (level − 10) × 10, from 100 on level × 5; at least 1. nil for an unknown level (a boss, "??").
function Logic.SkinningRequired(level, skill)
  level = tonumber(level)
  if not level or level <= 0 then return nil end
  local need = (tonumber(skill) or 0) < 100 and (level - 10) * 10 or level * 5
  return math_max(need, 1)
end

-- The game's cursors over a corpse to skin: the skinning knife, and the greyed one when the player cannot
-- (skill too low, no Skinning). Interface\Cursor\Skin.blp and UnableSkin.blp (wowf 1.60.1).
Logic.SKIN_CURSOR_FILES = { [131035] = "skin", [131062] = "unable" }
-- Cursors with "skin" in their name that are not a beast's hide: mechanical corpses (Engineering) and the
-- insignia of a fallen player in a battleground.
Logic.NOT_HIDE_CURSORS = { "engineer", "alliance", "horde" }

-- "skin", "unable" or nil for the cursor the client paints over a unit (Compat.UnitCursorTexture): a file ID,
-- a file path ("Interface\\Cursor\\UnableSkin") or an atlas name.
function Logic.CursorKind(file)
  if type(file) == "number" then return Logic.SKIN_CURSOR_FILES[file] end
  if type(file) ~= "string" then return nil end
  local name = file:lower()
  if not name:find("skin", 1, true) then return nil end
  for _, other in ipairs(Logic.NOT_HIDE_CURSORS) do
    if name:find(other, 1, true) then return nil end
  end
  return name:find("unable", 1, true) and "unable" or "skin"
end

-- What the mark shows on a unit: "ready" (the player can skin it now), "low" (skinnable, the skill is too
-- low) or nil (not a corpse to skin). corpse = { dead, player, line, cursor, level }: line what its tooltip
-- says (Compat.UnitSkinnable: "leather" is Skinnable; "herb", "rock" and "bolts" belong to other
-- professions), cursor Logic.CursorKind of the game's cursor over it. skill: the player's Skinning, nil
-- when not learned. The tooltip decides when it has a line; the cursor stands in when it has none. The
-- level decides the skill; without one (a boss) the greyed cursor does.
function Logic.SkinVerdict(corpse, skill)
  if type(skill) ~= "number" or type(corpse) ~= "table" then return nil end
  if corpse.dead ~= true or corpse.player == true then return nil end
  local skinnable
  if corpse.line ~= nil then
    skinnable = corpse.line == "leather"
  else
    skinnable = corpse.cursor == "skin" or corpse.cursor == "unable"
  end
  if not skinnable then return nil end
  local need = Logic.SkinningRequired(corpse.level, skill)
  if need then return skill >= need and "ready" or "low" end
  return corpse.cursor == "unable" and "low" or "ready"
end

---------------------------------------------------------------------------
-- What disenchanting gives (docs/26 §10.5, the classic rules): by item level and quality, the dust, essence and shard
-- with their odds; armor leans to dust, weapons to essence. Used for "disenchant or sell?".
---------------------------------------------------------------------------

-- { max item level, dust, essence, shard (green's rare one and blue's) }
Logic.DE_TIERS = {
  { 15, 10940, 10938, 10978 }, { 20, 10940, 10939, 10978 }, { 25, 10940, 10998, 10978 }, { 30, 11083, 11082, 11084 },
  { 35, 11083, 11134, 11138 }, { 40, 11137, 11135, 11139 }, { 45, 11137, 11174, 11177 }, { 50, 11176, 11175, 11178 },
  { 55, 11176, 16202, 14343 }, { 999, 16204, 16203, 14344 },
}
Logic.NEXUS_CRYSTAL = 20725

-- { { itemID, chance, count } } a disenchant gives on average, or {} for what cannot be disenchanted.
function Logic.DisenchantYield(itemLevel, quality, isWeapon)
  itemLevel = tonumber(itemLevel) or 0
  if itemLevel <= 0 or not quality or quality < 2 or quality > 4 then return {} end
  local tier
  for _, t in ipairs(Logic.DE_TIERS) do
    if itemLevel <= t[1] then tier = t; break end
  end
  if quality == 2 then
    local dust, essence = isWeapon and 0.2 or 0.75, isWeapon and 0.75 or 0.2
    return { { itemID = tier[2], chance = dust, count = 1.5 }, { itemID = tier[3], chance = essence, count = 1.5 },
      { itemID = tier[4], chance = 0.05, count = 1 } }
  elseif quality == 3 then
    return { { itemID = tier[4], chance = 1, count = 1 } }
  end
  if itemLevel >= 56 then return { { itemID = Logic.NEXUS_CRYSTAL, chance = 1, count = 1 } } end
  return { { itemID = tier[4], chance = 1, count = 3 } }
end

-- The average worth of a disenchant (copper), or nil when a part has no price.
function Logic.DisenchantValue(yield, priceOf)
  local total = 0
  for _, y in ipairs(yield) do
    local p = priceOf(y.itemID)
    if not p then return nil end
    total = total + p * y.chance * y.count
  end
  return math_floor(total + 0.5)
end


-- The recommended recipes (Data/Guides/Crafting: a list of made item IDs or spells) as RoutePlan's prefer(skill).
function Logic.GuidePrefer(list)
  if not list or #list == 0 then return nil end
  local set = {}
  for _, id in ipairs(list) do set[id] = true end
  return function() return set end
end

-- The recipes that make one of these items, in their order (First Aid's "Only bandages"). items: a list of item IDs;
-- itemOf(recipe) -> what a recipe without an item of its own makes | nil (a window recipe the client told no product of).
function Logic.RecipesMaking(recipes, items, itemOf)
  local set, out = {}, {}
  for _, id in ipairs(items or {}) do set[id] = true end
  for _, r in ipairs(recipes or {}) do
    local item = r.item or (itemOf and itemOf(r))
    if item and set[item] then out[#out + 1] = r end
  end
  return out
end

-- A loop through gathering nodes (docs/26 §12.2): nearest neighbour from the first, then 2-opt until no swap shortens
-- it (at most `rounds` passes). points = { { x, y } } in one plane; returns the visiting order (indexes).
function Logic.NodeRoute(points, rounds)
  local n = #points
  if n == 0 then return {} end
  local function d(a, b)
    local dx, dy = points[a].x - points[b].x, points[a].y - points[b].y
    return math.sqrt(dx * dx + dy * dy)
  end
  local order, used = { 1 }, { [1] = true }
  for _ = 2, n do
    local last, best, bestD = order[#order], nil, nil
    for j = 1, n do
      if not used[j] then
        local dj = d(last, j)
        if not bestD or dj < bestD then best, bestD = j, dj end
      end
    end
    order[#order + 1] = best
    used[best] = true
  end
  for _ = 1, rounds or 8 do
    local improved = false
    for i = 1, n - 2 do
      for k = i + 1, n - 1 do
        local a, b, c, e = order[i], order[i + 1], order[k], order[k + 1]
        if d(a, b) + d(c, e) > d(a, c) + d(b, e) + 1e-9 then
          local lo, hi = i + 1, k
          while lo < hi do order[lo], order[hi] = order[hi], order[lo]; lo, hi = lo + 1, hi - 1 end
          improved = true
        end
      end
    end
    if not improved then break end
  end
  return order
end

-- The length of a loop through points in that order.
function Logic.RouteLength(points, order)
  local total = 0
  for i = 1, #order do
    local a, b = points[order[i]], points[order[i % #order + 1]]
    local dx, dy = a.x - b.x, a.y - b.y
    total = total + math.sqrt(dx * dx + dy * dy)
  end
  return total
end


-- Where to level Fishing (user request, 0.2.0-test.9; reworked 2026-11-21). The server (CMaNGOS mangos-classic,
-- GameObject::Use and Player::UpdateFishingSkill):
--   a fish is caught when skill >= the water's base and a d100 roll <= skill - base + 5, so from base + 95 none gets
--   away; skill is the whole Fishing skill: the rank and the lure, the pole and gear on it;
--   the points come from the pure rank alone, about one every rank / 44 catches (Logic.FishingCatchesPerPoint), the
--   water does not matter.
-- So every clean water levels as fast as any other: the nearest clean ones come first (the higher base, the better
-- fish, when they are as near); then the ones that catch most. A lure adds to the skill: more waters are clean.
-- areas = { [areaID] = { uiMapID, base, loot } }, skill (with the lure), rank (without, nil: as skill)
-- near(map) -> yards from the player, or nil (another continent, no position)
-- -> { { area, map, base, chance, clean, lure (clean only with the lure), yards } }, one per map, at most max.
function Logic.LevelWaters(areas, skill, max, near, rank)
  skill = tonumber(skill) or 0
  rank = tonumber(rank) or skill
  local byMap = {}
  for area, a in pairs(areas or {}) do
    local base = a[2]
    local chance = skill >= base and math_max(0, math_min(100, skill - base + 5)) or 0
    if chance > 0 then
      local row = { area = area, map = a[1], base = base, chance = chance, clean = chance >= 100 }
      row.lure = row.clean and rank - base + 5 < 100
      local have = byMap[a[1]]
      if not have or (row.clean and not have.clean) or (row.clean == have.clean and row.base > have.base) then
        byMap[a[1]] = row
      end
    end
  end
  local out = {}
  for _, r in pairs(byMap) do
    r.yards = near and near(r.map) or nil
    out[#out + 1] = r
  end
  table_sort(out, function(x, y)
    if x.clean ~= y.clean then return x.clean end
    if not x.clean and x.chance ~= y.chance then return x.chance > y.chance end
    if (x.yards ~= nil) ~= (y.yards ~= nil) then return x.yards ~= nil end
    -- as near: within Logic.LEVEL_NEAR yards the better fish first
    if x.yards and y.yards and math.abs(x.yards - y.yards) > Logic.LEVEL_NEAR then return x.yards < y.yards end
    if x.base ~= y.base then return x.base > y.base end
    if x.yards and y.yards and x.yards ~= y.yards then return x.yards < y.yards end
    return x.area < y.area
  end)
  for i = #out, (max or 8) + 1, -1 do out[i] = nil end
  return out
end
Logic.LEVEL_NEAR = 400 -- yards: two waters this close in distance count as as near

-- About how many catches a point of Fishing takes at a rank (CMaNGOS's guess at the retail curve: 1 up to 75, then
-- rank / 44, from 300 rank / 31; a lucky catch counts twice now and then, so a little fewer).
function Logic.FishingCatchesPerPoint(rank)
  rank = tonumber(rank) or 0
  if rank < 75 then return 1 end
  return math_floor(rank <= 300 and rank / 44 or rank / 31)
end

-- The next skill at which better waters stop losing fish: the smallest base + 95 above the skill, and that base.
function Logic.NextCleanSkill(areas, skill)
  local best
  for _, a in pairs(areas or {}) do
    local at = a[2] + Logic.CLEAN_AFTER
    if at > (skill or 0) and (not best or at < best) then best = at end
  end
  return best
end

---------------------------------------------------------------------------
-- Missing recipes (Missing.lua, docs/24 §Eksik tarifler, user request 2026-11-13)
---------------------------------------------------------------------------

Logic.MISSING_KINDS = { "trainer", "vendor", "drop", "quest" } -- the page's tabs after "all"; objects count as drops

-- Whether a friendly-to value ("A" | "H" | "AH" | nil: hostile) lets a faction ("A" | "H") deal with someone.
local function friendly(f, faction)
  return type(f) == "string" and (faction == nil or f:find(faction, 1, true) ~= nil)
end

-- The recipes of a profession the character does not know yet, each with where to get it (pure).
--   o = { rows = M:RecipesFor(line) (decoded), known = { [spell] = true } | nil, rank, max (the rank's cap),
--         faction = "A" | "H", sources = ns.Data.LoadRecipeSources(),
--         seen = { [recipe item] = { n, m, x, y, price, costs, line, name } }, knownName(name) -> true,
--         specs = Logic.OpenSpecs(...) | nil, level = character level | nil }
-- The specializations still open come after the ranks: entry.spec = { group, option }, kind "quest", its quest givers.
-- Also: the books, quests or the few trainers that open the profession's ranks still ahead (sources.ranks, each one whose cap max is
-- below; entry.rank = the step, first in the list, the next one first), and recipes a vendor was seen selling that CraftBuddy's data does not have (Forever's
-- own, entry.recipe = { item, name }; left out when knownName says the character knows it).
-- -> entries, counts. entry = { recipe, item, kind (the main one), kinds = { kind = true }, places = { place },
--    skill, now (the rank allows it now), world (creatures that drop it, when it is a world drop) }
--    place = { kind, name, m, x, y, dungeon, npc | object | quest, giver, seen = true, price, costs }
-- counts = { all = n, trainer = n, vendor = n, drop = n, quest = n }. Recipes learned with the profession, known
-- ones and ones nobody can get (no trainer, no source) are left out; trainers come as candidates (the page picks
-- the nearest); vendors and quest givers of the other faction are left out.
-- Where an item or a recipe is got, as places on the map (pure; MissingRecipes, ProfessionItems): helpers over the
-- shipped sources for a faction. e = { kinds = {}, places = {} }.
function Logic.Places(src, faction)
  local npcs, objects, quests = src.npcs or {}, src.objects or {}, src.quests or {}
  local P = {}
  function P.npc(kind, id, extra)
    local n = npcs[id]
    if not n then return nil end
    local p = { kind = kind, name = n[1], m = n[2], x = n[3], y = n[4], dungeon = n[6], npc = id }
    for k, v in pairs(extra or {}) do p[k] = v end
    return p
  end
  function P.add(e, p)
    if p then
      e.places[#e.places + 1] = p
      e.kinds[p.kind] = true
    end
  end
  function P.friendly(id) return friendly(npcs[id] and npcs[id][5], faction) end
  function P.vendors(e, list)
    for _, id in ipairs(list or {}) do
      if P.friendly(id) then P.add(e, P.npc("vendor", id)) end
    end
  end
  function P.questGivers(e, list)
    for _, id in ipairs(list or {}) do
      local q = quests[id]
      if q and P.friendly(q[2]) then P.add(e, P.npc("quest", q[2], { quest = id, title = q[1] })) end
    end
  end
  -- every source an item has (items[item]: vendors, quests, droppers, objects, a world drop)
  function P.item(e, s)
    if not s then return end
    P.vendors(e, s.v)
    P.questGivers(e, s.q)
    for _, id in ipairs(s.d or {}) do P.add(e, P.npc("drop", id)) end
    for _, id in ipairs(s.o or {}) do
      local ob = objects[id]
      if ob then P.add(e, { kind = "drop", name = ob[1], m = ob[2], x = ob[3], y = ob[4], dungeon = ob[5], object = id }) end
    end
    if s.w then
      e.world = s.w
      e.kinds.drop = true
    end
  end
  return P
end

function Logic.MissingRecipes(o)
  local src = o.sources or {}
  local items, npcs = src.items or {}, src.npcs or {}
  local trainers = src.trainers or {}
  local out = {}
  local P = Logic.Places(src, o.faction)
  local npcPlace, place, vendors, questGivers = P.npc, P.add, P.vendors, P.questGivers
  local function seenPlace(seen)
    return { kind = "vendor", name = seen.n, m = seen.m, x = seen.x, y = seen.y, seen = true, price = seen.price,
      costs = seen.costs }
  end
  local entries = {}
  -- the next rank's book or quest
  for _, step in ipairs((src.ranks or {})[o.line] or {}) do
    if o.max and o.max < step.max then
      local e = { rank = step, recipe = { item = step.item, name = step.name }, item = step.item, kinds = {}, places = {},
        skill = step.need }
      if step.item then
        vendors(e, (items[step.item] or {}).v)
      elseif step.t then -- Expert or Artisan: only these trainers teach it (Data/Recipes/RankTrainers.lua)
        for _, id in ipairs(step.t) do
          if P.friendly(id) then place(e, npcPlace("trainer", id)) end
        end
      else
        questGivers(e, step.q)
        e.recipe.name = e.places[1] and e.places[1].title or nil
      end
      entries[#entries + 1] = e -- every rank still ahead: Expert's book and Artisan's quest (user report 2026-11-14)
    end
  end
  -- the specializations still open (o.specs: Logic.OpenSpecs), one row per choice
  for _, g in ipairs(o.specs or {}) do
    for _, opt in ipairs(g.options) do
      local e = { spec = { group = g, option = opt }, recipe = {}, kinds = {}, places = {}, skill = g.need }
      for _, p in ipairs(Logic.SpecPlaces(src, opt, o.faction)) do place(e, p) end
      e.recipe.name = e.places[1] and e.places[1].title or nil
      entries[#entries + 1] = e
    end
  end
  -- what vendors were seen selling that the data has not; a rank's book is not a recipe (user report 2026-11-21:
  -- Expert Fishing - The Bass and You, seen at Old Man Heming, stayed after it was read): the ranks above show it
  -- while it is still ahead
  local inData = {}
  for _, r in ipairs(o.rows or {}) do
    if r.recipeItem then inData[r.recipeItem] = true end
  end
  for _, steps in pairs(src.ranks or {}) do
    for _, step in ipairs(steps) do
      if step.item then inData[step.item] = true end
    end
  end
  for item, seen in pairs(o.seen or {}) do
    if not inData[item] and seen.line == o.line and seen.name and not (o.knownName and o.knownName(seen.name)) then
      local e = { recipe = { item = item, name = seen.name }, item = item, kinds = {}, places = {}, skill = seen.skill }
      place(e, seenPlace(seen))
      entries[#entries + 1] = e
    end
  end
  for _, r in ipairs(o.rows or {}) do
    local known = o.known and o.known[r.spell]
    if not known and r.source ~= "profession" then
      local e = { recipe = r, item = r.recipeItem, kinds = {}, places = {}, skill = r.learn or r.yellow or 1 }
      local function add(p) place(e, p) end
      if r.source == "trainer" then
        -- the trainers who teach this recipe (Data/Recipes), else the profession's
        for _, id in ipairs(r.trainers or trainers[o.line] or {}) do
          if friendly(npcs[id] and npcs[id][5], o.faction) then add(npcPlace("trainer", id)) end
        end
        if #e.places == 0 then e.kinds.trainer = true end -- a trainer teaches it, the data knows none near
      elseif r.recipeItem then
        local seen = o.seen and o.seen[r.recipeItem]
        if seen then add(seenPlace(seen)) end
        P.item(e, items[r.recipeItem])
      end
      entries[#entries + 1] = e
    end
  end
  for _, e in ipairs(entries) do
    for _, kind in ipairs(Logic.MISSING_KINDS) do
      if e.kinds[kind] then e.kind = e.kind or kind end
    end
    if e.kind then
      e.now = e.skill == nil or (o.rank or 0) >= e.skill -- a skill CraftBuddy does not know: shown as learnable
      if e.spec and o.level and o.level < (e.spec.group.level or 0) then e.now = false end
      out[#out + 1] = e
    end
  end
  table.sort(out, function(a, b)
    if (a.rank ~= nil) ~= (b.rank ~= nil) then return a.rank ~= nil end
    if (a.spec ~= nil) ~= (b.spec ~= nil) then return a.spec ~= nil end -- the ranks, the specializations, the recipes
    if a.now ~= b.now then return a.now end
    if (a.skill or 0) ~= (b.skill or 0) then return (a.skill or 0) < (b.skill or 0) end
    if (a.recipe.spell or 0) ~= (b.recipe.spell or 0) then return (a.recipe.spell or 0) < (b.recipe.spell or 0) end
    return (a.item or 0) < (b.item or 0)
  end)
  return out, Logic.MissingCounts(out, false)
end

---------------------------------------------------------------------------
-- Profession items (Items.lua, docs/24 §Meslek eşyaları, user request 2026-11-14)
---------------------------------------------------------------------------

Logic.ITEM_KINDS = { equip = 1, use = 2, enchant = 3 } -- the list's order

-- The items that make a profession easier (pure): gear that raises its skill while worn, lures, glove enchantments,
-- each with where it is got.
--   o = { line, faction, sources (ns.Data.LoadRecipeSources: profItems, items, npcs, objects, quests),
--         crafted = { [item] = { line, learn } } (who makes it), enchantRecipe(spell) -> recipe row | nil,
--         owned(item) -> bool }
-- -> { { item, spell (an enchantment), bonus (nil: unknown, read in game), kind, slot, level, quality, name, forever,
--        places, kinds, world, craft = { line, learn }, owned } } gear first, then lures, then enchantments; the
--    biggest bonus first.
function Logic.ProfessionItems(o)
  local src = o.sources or {}
  local P = Logic.Places(src, o.faction)
  local out = {}
  for _, r in ipairs((src.profItems or {})[o.line] or {}) do
    local e = { kind = r[3], bonus = r[2] > 0 and r[2] or nil, slot = r[4], level = r[5], quality = r[6], name = r[7],
      forever = r[8] == true, places = {}, kinds = {} }
    if e.kind == "enchant" then
      e.spell = r[1]
      local recipe = o.enchantRecipe and o.enchantRecipe(r[1])
      if recipe then
        e.craft = { line = 333, learn = recipe.learn or recipe.yellow }
        if recipe.recipeItem then P.item(e, (src.items or {})[recipe.recipeItem]) end
      else
        e.craft = { line = 333 }
      end
    else
      e.item = r[1]
      P.item(e, (src.items or {})[r[1]])
      e.craft = o.crafted and o.crafted[r[1]] or nil
      e.owned = o.owned and o.owned(r[1]) == true or false
    end
    out[#out + 1] = e
  end
  table.sort(out, function(a, b)
    local ka, kb = Logic.ITEM_KINDS[a.kind] or 9, Logic.ITEM_KINDS[b.kind] or 9
    if ka ~= kb then return ka < kb end
    if (a.bonus or 0) ~= (b.bonus or 0) then return (a.bonus or 0) > (b.bonus or 0) end
    return (a.item or a.spell or 0) < (b.item or b.spell or 0)
  end)
  return out
end

-- How many entries each tab has (pure); onlyNow: only those learnable now (the switch; user report 2026-11-13: the
-- counts did not follow it).
function Logic.MissingCounts(entries, onlyNow)
  local counts = { all = 0, trainer = 0, vendor = 0, drop = 0, quest = 0 }
  for _, e in ipairs(entries) do
    if not onlyNow or e.now then
      counts.all = counts.all + 1
      for _, kind in ipairs(Logic.MISSING_KINDS) do
        if e.kinds[kind] then counts[kind] = counts[kind] + 1 end
      end
    end
  end
  return counts
end

-- The entries a tab and the "learnable now" switch show (pure).
-- What a recipe makes, by where it is worn (user request 2026-11-17: All · Weapon · Head · … under Missing recipes'
-- source tabs): the slot groups in the order the row shows them; "other" is what is not worn (consumables, bags,
-- reagents). A rank's row has none: it shows under All only.
Logic.SLOT_KINDS = { "weapon", "head", "shoulder", "chest", "wrist", "hands", "waist", "legs", "feet", "back", "offhand",
  "jewelry", "other" }
Logic.EQUIP_KIND = {
  INVTYPE_WEAPON = "weapon", INVTYPE_2HWEAPON = "weapon", INVTYPE_WEAPONMAINHAND = "weapon", INVTYPE_WEAPONOFFHAND = "weapon",
  INVTYPE_RANGED = "weapon", INVTYPE_RANGEDRIGHT = "weapon", INVTYPE_THROWN = "weapon",
  INVTYPE_HEAD = "head", INVTYPE_SHOULDER = "shoulder", INVTYPE_CHEST = "chest", INVTYPE_ROBE = "chest", INVTYPE_BODY = "chest",
  INVTYPE_WRIST = "wrist", INVTYPE_HAND = "hands", INVTYPE_WAIST = "waist", INVTYPE_LEGS = "legs", INVTYPE_FEET = "feet",
  INVTYPE_CLOAK = "back", INVTYPE_SHIELD = "offhand", INVTYPE_HOLDABLE = "offhand",
  INVTYPE_NECK = "jewelry", INVTYPE_FINGER = "jewelry", INVTYPE_TRINKET = "jewelry",
}
-- Enchanting makes no item: the slot an enchant goes on, from its name ("Enchant Bracer - Minor Stamina").
Logic.ENCHANT_KIND = { ["2H Weapon"] = "weapon", Weapon = "weapon", Bracer = "wrist", Chest = "chest", Cloak = "back",
  Boots = "feet", Gloves = "hands", Shield = "offhand" }

-- The slot group of a recipe: by the made item's equip location, else an enchant's name, else "other".
function Logic.SlotKind(equipLoc, spellName)
  local kind = equipLoc and Logic.EQUIP_KIND[equipLoc]
  if kind then return kind end
  local target = type(spellName) == "string" and spellName:match("^Enchant (.-) %-")
  return target and Logic.ENCHANT_KIND[target] or "other"
end

-- The entries of one slot group ("all" or nil: every one), and how many each group has: { all = n, weapon = n, … }.
function Logic.SlotFilter(entries, slot)
  local out, counts = {}, { all = #entries }
  for _, e in ipairs(entries) do
    if e.slot then counts[e.slot] = (counts[e.slot] or 0) + 1 end
    if slot == nil or slot == "all" or e.slot == slot then out[#out + 1] = e end
  end
  return out, counts
end

function Logic.MissingFilter(entries, kind, onlyNow)
  local out = {}
  for _, e in ipairs(entries) do
    if (kind == nil or kind == "all" or e.kinds[kind]) and (not onlyNow or e.now) then out[#out + 1] = e end
  end
  return out
end
