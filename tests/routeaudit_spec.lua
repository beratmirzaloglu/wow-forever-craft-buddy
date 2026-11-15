-- Every route over the shipped travel data holds together (user report 2026-11-13: another addon's shortest path on
-- Forever gave routes with missing or wrong steps; CraftBuddy's must not). For both factions, from every place (flight
-- points and docks) to every place, Services/Routing must find a route whose legs chain end to start
-- from the start to the goal, keep walks and flights on one continent, use only the faction's flight points and
-- transports, have times above zero that add up, never walk twice in a row and never be slower than walking straight.

local env = T.WoW.NewEnv()
local ns = T.WoW.Load(env, { "Core/Init.lua", "Services/Routing.lua", "Data/Travel/Generated.lua" })
local Pure = ns.Services.Routing.Pure
local data = ns.Data.LoadTravel()

local SPEED = Pure.WalkSpeed(60)
local walker = Pure.Walker(data.walk)
local TARGETS = math.huge -- goals per start: every place (the step below is 1)

local function yards(a, b)
  return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2)
end

local function label(p)
  return string.format("%s (%s %d)", tostring(p.name), p.kind or "?", p.c or -1)
end

-- What is wrong with a route from a to b for a faction, or nil.
local function problem(r, a, b, faction)
  if not r then
    -- only an island (Teldrassil) is out of reach, for a faction with no boat to it
    if walker.islands[a.z] or walker.islands[b.z] then return nil end
    if a.c == b.c then return "no route on one continent" end
    return "no route"
  end
  local legs = r.legs
  if #legs == 0 then return "no legs" end
  if yards(legs[1].from, a) > Pure.NEAR or legs[1].from.c ~= a.c then return "does not start at the start" end
  if yards(legs[#legs].to, b) > Pure.NEAR or legs[#legs].to.c ~= b.c then return "does not end at the goal" end
  local total = 0
  for i, leg in ipairs(legs) do
    if not (leg.seconds and leg.seconds > 0) then return "leg " .. i .. " takes no time" end
    total = total + leg.seconds
    if (leg.kind == "walk" or leg.kind == "fly") and leg.from.c ~= leg.to.c then
      return "leg " .. i .. " (" .. leg.kind .. ") crosses continents"
    end
    if leg.kind == "walk" and not (walker:Yards(leg.from, leg.to) < math.huge) then
      return "leg " .. i .. " walks where there is no way on foot (" .. tostring(leg.from.z) .. " -> " .. tostring(leg.to.z) .. ")"
    end
    if leg.kind == "fly" then
      if leg.from.kind ~= "flight" or leg.to.kind ~= "flight" then return "a flight off a flight point" end
      for _, p in ipairs({ leg.from, leg.to }) do
        if not Pure.CanFly(data.flights[p.id].f, faction) then return "a flight point of the other faction" end
      end
    elseif leg.kind ~= "walk" then
      if not (leg.t and Pure.CanBoard(leg.t.f, faction)) then return "a transport of the other faction" end
      if leg.from.kind ~= "dock" or leg.to.kind ~= "dock" or leg.from.t ~= leg.t or leg.to.t ~= leg.t then
        return "a ride off its own docks"
      end
    end
    local nextLeg = legs[i + 1]
    if nextLeg then
      if yards(leg.to, nextLeg.from) > Pure.NEAR or leg.to.c ~= nextLeg.from.c then
        return "leg " .. i .. " ends where leg " .. (i + 1) .. " does not start"
      end
      if leg.kind == "walk" and nextLeg.kind == "walk" and leg.to.kind ~= "gate" then return "two walks in a row" end
    end
  end
  if math.abs(total - r.seconds) > 1 then return "the legs add up to " .. total .. ", not " .. r.seconds end
  if a.c == b.c and r.seconds > Pure.WalkSeconds(a, b, SPEED, walker) + 1 then return "slower than walking" end
  return nil
end

describe("Routes over the shipped travel data", function()
  -- every second flight point known: a character who has not flown everywhere yet
  local half = {}
  local ids = {}
  for id in pairs(data.flights) do ids[#ids + 1] = id end
  table.sort(ids)
  for i, id in ipairs(ids) do if i % 2 == 0 then half[id] = true end end

  for _, case in ipairs({ { "A", nil }, { "H", nil }, { "A", half }, { "H", half } }) do
    local faction, known = case[1], case[2]
    it("hold together for " .. (faction == "A" and "the Alliance" or "the Horde")
      .. (known and ", knowing half the flight points" or ""), function()
      local places = Pure.Places(data, faction, known, walker)
      local all = {}
      local seen = {}
      for _, side in ipairs({ "A", "H" }) do -- goals: every place of either faction, each spot once
        for _, p in ipairs(Pure.Places(data, side, nil, walker)) do
          local key = p.c .. ":" .. math.floor(p.wx) .. ":" .. math.floor(p.wy)
          if not seen[key] then
            seen[key] = true
            all[#all + 1] = p
          end
        end
      end
      local step = math.max(1, math.floor(#all / TARGETS))
      local failures, checked = {}, 0
      for _, a in ipairs(places) do
        for j = 1, #all, step do
          local b = all[j]
          if a ~= b and yards(a, b) > Pure.NEAR then
            local from = { c = a.c, wx = a.wx, wy = a.wy, z = a.z, kind = "start", name = a.name }
            local to = { c = b.c, wx = b.wx, wy = b.wy, z = b.z, kind = "goal", name = b.name }
            local why = problem(Pure.Route(places, from, to, SPEED, walker), from, to, faction)
            checked = checked + 1
            if why and #failures < 15 then failures[#failures + 1] = label(a) .. " -> " .. label(b) .. ": " .. why end
          end
        end
      end
      expect(checked > 3000).toBe(true)
      expect(failures).toEqual({})
    end)
  end
end)
