-- The next step of each profession (4.0, ADR-095; the Today page, the quick menu): one thing to do now, in words, and
-- one button that does it or takes you there.
--
--   NextStep.For("TAILORING") -> { key, kind, title, detail, action = { textKey, run = fn } } | nil
--     kind: "make" (the guide's step: a recipe × crafts), "learn" (a rank at a trainer, a book or a quest), "spec"
--           (a specialization's quest: Armorsmith or Weaponsmith),
--           "open" (open the profession window once so CraftBuddy knows the recipes), "fish" (the nearest clean
--           water), "gather" (the zones of the gathering guide's step), "done" (300)
--   NextStep.All() -> the character's professions' steps, in the sidebar's order
--
-- Nothing listens here: the callers ask while they are shown. The work is the views' own (CraftViews.Compute,
-- FishLevel.Best, Data/Guides/Gathering), so the page and Today never disagree.
local ADDON_NAME, ns = ...

local Compat = ns.Compat
local L = ns.L
local ipairs, tostring = ipairs, tostring

local Professions = ns.Modules.Professions
local NextStep = {}
Professions.NextStep = NextStep
NextStep.TOP = 300

local function pageOf(key) return Professions.ProfPage.PageId(key) end

local function openPage(key)
  return { textKey = "TODAY_OPEN", run = function() ns.UI.MainFrame:Open(pageOf(key)) end }
end

local function itemNames(ids, max)
  local out = {}
  for i, id in ipairs(ids or {}) do
    if i > (max or 2) then break end
    local name = Compat.GetItemDisplay(id)
    if not name then Compat.RequestItem(id) end
    out[#out + 1] = name or ("#" .. tostring(id))
  end
  return table.concat(out, L.LIST_SEPARATOR)
end

local function craftStep(key)
  local CV = Professions.CraftViews
  if not CV then return nil end
  local ok, data = ns.Util.SafeCallKeep("nextstep:" .. key, CV.Compute, key)
  if not ok or not data or data.noData then return nil end
  local term = L:Term("PROF_" .. key)
  if not data.knowsRecipes then
    return { key = key, kind = "open", title = L:F("TODAY_OPEN_WINDOW", { profession = term }),
      detail = L.TODAY_OPEN_WINDOW_DETAIL, action = openPage(key) }
  end
  local step = data.path and data.path.steps and data.path.steps[1]
  if not step then
    return { key = key, kind = "done", title = L:F("TODAY_DONE", { profession = term }), detail = "" }
  end
  if step.kind == "learn" then
    return { key = key, kind = "learn", title = CV.LearnText(step) or L.PROFPAGE_AT_CAP,
      detail = CV.AtCapText(data.line, data.max) or "", action = openPage(key) }
  end
  if step.kind == "spec" then -- a specialization's quest: the page has a button for each choice
    local title, caption = CV.SpecText(step)
    return { key = key, kind = "spec", title = title, detail = caption, action = openPage(key) }
  end
  local recipe = step.recipe
  local name = recipe.item and Compat.GetItemDisplay(recipe.item) or Compat.GetSpellName(recipe.spell)
    or ("#" .. tostring(recipe.spell))
  local cost = (step.cost or 0) + (step.learnCost or 0)
  local detail = L:F("GUIDE_RANGE", { from = step.from, to = step.to })
  if cost > 0 then detail = detail .. L.LIST_SEPARATOR .. L:F("TODAY_COST", { cost = Compat.CoinText(cost) }) end
  return { key = key, kind = "make", title = L:F("GUIDE_MAKE_TITLE", { name = name, n = step.crafts }), detail = detail,
    action = { textKey = "TODAY_ADD_LIST", run = function()
      Professions.Queue:Add(recipe.spell, step.crafts, data.line, name)
    end } }
end

local function fishStep()
  local FL = Professions.FishLevel
  local best = FL and FL.Best and FL.Best()
  if not best then return nil end
  local state = best.clean and L.FISHLEVEL_CLEAN or L:F("FISHLEVEL_CHANCE", { chance = math.floor(best.chance or 0) })
  local where = ns.Services.Display.Distance(best.yards)
  return { key = "FISHING", kind = "fish", title = L:F("FISHLEVEL_NOW_TITLE", { place = best.place }),
    detail = where and (state .. L.LIST_SEPARATOR .. where) or state,
    action = { textKey = "ACTION_DIRECTIONS", run = function()
      ns.Services.Waypoints:Set({ m = best.map, x = best.x / 100, y = best.y / 100 }, best.place)
    end } }
end

local function gatherStep(key, rank)
  local steps = ns.Data.Guides and ns.Data.Guides.Gathering and ns.Data.Guides.Gathering[key]
  if not steps or #steps == 0 then return nil end
  local s = steps[Professions.GatherGuide.StepAt(steps, rank or 1)]
  if not s then return nil end
  local side = ns.Services.Player:GetFactionCode() or "A"
  local map = (s.zones[side] or s.zones.A or {})[1]
  local zone = map and (Compat.GetMapName(map) or ("#" .. map))
  if not zone then return nil end
  return { key = key, kind = "gather", title = L:F("TODAY_GATHER", { items = itemNames(s.items), zone = zone }),
    detail = L:F("GUIDE_RANGE", { from = s.from, to = s.to }),
    action = { textKey = "ACTION_DIRECTIONS", run = function()
      ns.Services.Waypoints:Set({ m = map, x = 0.5, y = 0.5 }, zone)
    end } }
end

function NextStep.For(key)
  local entry = ns.Services.Player:GetProfession(key)
  if not entry then return nil end
  if (entry.rank or 0) >= NextStep.TOP then
    return { key = key, kind = "done", title = L:F("TODAY_DONE", { profession = L:Term("PROF_" .. key) }), detail = "" }
  end
  if key == "FISHING" then return fishStep() end
  if key == "MINING" or key == "HERBALISM" or key == "SKINNING" then return gatherStep(key, entry.rank) end
  if key == "LOCKPICKING" then return nil end
  return craftStep(key)
end

function NextStep.All()
  local out = {}
  for _, p in ipairs(ns.Services.Player:GetProfessions()) do
    if ns.UI.MainFrame:IsRegistered(pageOf(p.key)) then
      local step = NextStep.For(p.key)
      if step then
        step.rank, step.max = p.rank, p.max
        out[#out + 1] = step
      end
    end
  end
  return out
end
