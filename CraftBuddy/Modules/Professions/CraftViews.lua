-- The crafting tabs of a profession page (docs/26 §4.3 #2, §10.2–§10.4, §11.1, §12.3, ui-mockup-v4.html §9–§10,
-- C3-1 … C3-4): Guide · Shopping · Profit · Queue. They live in CraftBuddy's own window and listen only while shown.
--
-- Guide: the whole way from the skill now to 300 (Logic.FullPath over Data/Recipes): the step you are on as a large
-- card (recipe × crafts, the skill range, its reagents with what you have, its cost, "Queue n" and "Show in the trade
-- window"), then the next steps as a time line, a trainer step at every rank's cap. Costs come from the cheapest
-- source (Prices:Cost); "Gather" counts what players gather as free. What the products bring back from a vendor is
-- taken off (net); auction sales only when the player asks (craft.auctionSale, off).
-- Shopping: every reagent the whole way needs, what the bags and the bank hold, what is missing and what that costs;
-- "Send to Auctionator" makes a shopping list there when Auctionator is loaded.
-- Profit: the known recipes by profit (sale − reagents); a row queues it.
-- Queue: the crafts waiting for this profession; "Craft next" while its trade window is open. A row is dragged to
-- another place (the top one is crafted first), its count typed in its box, ✕ takes it out. Under them every reagent
-- the queue needs, what the bags and the bank hold, what is missing and what that costs; "Send to Auctionator".
-- A guide step's row has its own "Queue n" button (the caption shows how many wait); the step you are on also "Craft n"
-- while its trade window is open. Hovering a recipe or a reagent shows its game tooltip under CraftBuddy's.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, pairs, next, type, tonumber, tostring, math_floor, math_max, math_min = ipairs, pairs, next, type, tonumber, tostring, math.floor, math.max, math.min

local Professions = ns.Modules.Professions
local Logic = Professions.Logic
local ProfPage = Professions.ProfPage
local Queue = Professions.Queue

local CraftViews = {}
Professions.CraftViews = CraftViews

CraftViews.TIMELINE = 12 -- next steps shown under the card
CraftViews.WIDTH = 560 -- before the window has laid the view out
local ROW = 40
local ICON = 28

local function M() return Professions.Module end
local function db() return M().db.craft end

---------------------------------------------------------------------------
-- The numbers
---------------------------------------------------------------------------

-- What a reagent costs in the guide (Prices:Guide: the cheapest source, else an estimate flagged in `estimates`).
local function costFn(mode, estimates)
  local Prices = ns.Services.Prices
  return function(id)
    local price, estimated = Prices:Guide(id, mode)
    if estimated then estimates[id] = true end
    return price
  end
end

-- Whether the trade window is open on this profession's line.
local function windowOn(line)
  local _, _, _, open = Compat.GetTradeSkillRecipes()
  return open ~= nil and open == line
end

local function lineOf(key)
  local prof = ns.Data.ProfessionByKey[key]
  return prof and prof.skillLine
end

-- The book or quest a rank up to cap is learned from (Data/Recipes/Sources ranks: Cooking, First Aid, Fishing), or nil:
-- a trainer teaches it.
function CraftViews.RankOf(line, cap)
  local sources = Professions.Missing and Professions.Missing:Sources() -- loaded once
  for _, rank in ipairs(sources and sources.ranks and sources.ranks[line] or {}) do
    if rank.max == cap then return rank end
  end
  return nil
end

-- The trainers of the faction who teach a rank only some teach (step.trainers), as places; and the nearest of them.
function CraftViews.RankPlaces(step)
  local src = Professions.Missing and Professions.Missing:Sources()
  if not (src and step.trainers) then return {}, nil end
  local P = Logic.Places(src, ns.Services.Player:GetFactionCode())
  local places, neutral = {}, {}
  for _, id in ipairs(step.trainers) do
    local n = src.npcs and src.npcs[id]
    if P.friendly(id) then
      -- the faction's own first (a capital), the neutral ones (Booty Bay, Gadgetzan) after: the pick when the
      -- character's position is not known yet
      local list = (n and n[5] == "AH") and neutral or places
      list[#list + 1] = P.npc("trainer", id)
    end
  end
  for _, p in ipairs(neutral) do places[#places + 1] = p end
  return places, Professions.Missing.Target({ places = places }, ns.Services.Position:Get())
end

local function zoneOf(p)
  return p.dungeon or (p.m and Compat.GetMapName(p.m)) or "?"
end

-- What a profession at its rank's cap is told, when only some trainers teach the next rank (Expert, Artisan): the
-- nearest of them, its zone and the level it asks; nil otherwise (a trainer anywhere, or a book or quest).
function CraftViews.AtCapText(line, max)
  local nextCap = Logic.CapAfter(max or 0)
  local rank = CraftViews.RankOf(line, nextCap)
  if not (rank and rank.t) then return nil end
  local _, best = CraftViews.RankPlaces({ trainers = rank.t })
  if not best then return nil end
  local text = L:F("PROFPAGE_AT_CAP_TRAINER", { rank = L:Term(Logic.RANK_KEYS[max] or "RANK_EXPERT"), name = best.name,
    zone = zoneOf(best) })
  if (rank.level or 0) > 0 then text = text .. " " .. L:F("PROFPAGE_AT_CAP_LEVEL", { level = rank.level }) end
  return text
end

-- The learn step's title, caption and hint: a trainer, a book or a quest.
function CraftViews.LearnText(step)
  local rank = L:Term(step.rankKey)
  if step.trainers then -- Expert and Artisan: only some trainers (user report 2026-11-17)
    local places, best = CraftViews.RankPlaces(step)
    if best then
      local caption = L:F("GUIDE_LEARN_TRAINER_CAPTION", { at = step.at, zone = zoneOf(best) })
      if (step.level or 0) > 0 then caption = caption .. L.LIST_SEPARATOR .. L:F("GUIDE_LEARN_LEVEL", { level = step.level }) end
      local names = {}
      for i, p in ipairs(places) do names[i] = L:F("GUIDE_LEARN_TRAINER_ITEM", { name = p.name, zone = zoneOf(p) }) end
      return L:F("GUIDE_LEARN_TRAINER_TITLE", { rank = rank, name = best.name }), caption,
        L:F("GUIDE_LEARN_TRAINER_HINT", { rank = rank, list = table.concat(names, L.LIST_COMMA) }), best
    end
  end
  if step.book then
    return L:F("GUIDE_LEARN_BOOK_TITLE", { rank = rank, book = step.book }), L:F("GUIDE_LEARN_BOOK_CAPTION", { at = step.at }),
      L.GUIDE_LEARN_BOOK_HINT
  elseif step.quest then
    return L:F("GUIDE_LEARN_QUEST_TITLE", { rank = rank }), L:F("GUIDE_LEARN_QUEST_CAPTION", { at = step.at }),
      L.GUIDE_LEARN_QUEST_HINT
  end
  return L:F("GUIDE_LEARN_TITLE", { rank = rank }), L:F("GUIDE_LEARN_CAPTION", { at = step.at }), L.GUIDE_LEARN_HINT
end

-- The specializations the character can still take on a profession line (Data/Recipes/Sources specs, Logic.OpenSpecs):
-- the spell known or the last quest finished takes a group away.
function CraftViews.OpenSpecs(line)
  local src = Professions.Missing and Professions.Missing:Sources()
  local groups = src and src.specs and src.specs[line]
  if not groups then return {} end
  local Player = ns.Services.Player
  return Logic.OpenSpecs(groups, function(spell) return Player:KnowsSpell(spell) end, Compat.IsQuestDone)
end

-- A specialization's name (a game term: "Armorsmith").
function CraftViews.SpecName(key)
  return L:Term("PSPEC_" .. key)
end

-- The option of any line that a spell belongs to (Master Swordsmith asks for Weaponsmith first), or nil.
local function specOfSpell(spell)
  local src = Professions.Missing and Professions.Missing:Sources()
  for _, groups in pairs(src and src.specs or {}) do
    for _, g in ipairs(groups) do
      for _, o in ipairs(g.options) do
        if o.spell == spell then return o end
      end
    end
  end
  return nil
end

-- Each choice of a specialization step: { option, name, places, best (the nearest giver of its first quest),
-- later (the giver of the quest it leads to, Engineering's pledge) }.
function CraftViews.SpecChoices(group)
  local src = Professions.Missing and Professions.Missing:Sources()
  local out = {}
  if not src then return out end
  local faction = ns.Services.Player:GetFactionCode()
  for _, o in ipairs(group.options) do
    local places = Logic.SpecPlaces(src, o, faction)
    local later
    for _, p in ipairs(places) do if p.later then later = later or p end end
    out[#out + 1] = { option = o, name = CraftViews.SpecName(o.key), places = places,
      best = Professions.Missing.Target({ places = places, spec = true }, ns.Services.Position:Get()), later = later }
  end
  return out
end

-- The specialization step's title, caption, hint and choices: "Specialize: Armorsmith or Weaponsmith".
function CraftViews.SpecText(step)
  local g = step.group
  local choices = CraftViews.SpecChoices(g)
  local names = {}
  for i, c in ipairs(choices) do names[i] = c.name end
  local title = L:F("GUIDE_SPEC_TITLE", { list = table.concat(names, L.LIST_OR) })
  local caption = L:F("GUIDE_SPEC_CAPTION", { at = step.at })
  if (g.level or 0) > 0 then
    local level = L:F("GUIDE_LEARN_LEVEL", { level = g.level })
    local now = ns.Services.Player:GetLevel()
    if now and now < g.level then level = Theme.wrap("warning", level) end
    caption = caption .. L.LIST_SEPARATOR .. level
  end
  local lines = {}
  local first = specOfSpell(g.after)
  if first then lines[#lines + 1] = L:F("GUIDE_SPEC_ONLY", { spec = CraftViews.SpecName(first.key) }) end
  lines[#lines + 1] = #choices > 1 and L.GUIDE_SPEC_HINT or L.GUIDE_SPEC_HINT_ONE
  for _, c in ipairs(choices) do
    local p = c.best
    if p then
      local line = L:F("GUIDE_SPEC_ITEM", { spec = c.name, quest = p.title or "?", name = p.name, zone = zoneOf(p) })
      if c.later then
        line = line .. L.LIST_SEPARATOR .. L:F("GUIDE_SPEC_ITEM_AFTER", { quest = c.later.title or "?", name = c.later.name,
          zone = zoneOf(c.later) })
      end
      lines[#lines + 1] = line
    end
  end
  return title, caption, table.concat(lines, "\n"), choices
end

-- Compute's answer is kept until what it depends on changes (the profession, its skill, the mode, how sales count,
-- the recipes known, item data or the characters arriving: Invalidate) or CACHE_SECONDS pass (auction prices move
-- without telling). A relayout for a new size reuses it (user report 2026-11-17: frame rate fell while resizing).
CraftViews.CACHE_SECONDS = 30
local cache, generation = {}, 0
function CraftViews.Invalidate() generation = generation + 1 end

local function knownCount(set)
  if not set then return -1 end
  local n = 0
  for _ in pairs(set) do n = n + 1 end
  return n
end

-- Everything the Guide and Shopping tabs show for a profession.
function CraftViews.Compute(key)
  local entry = ns.Services.Player:GetProfession(key)
  local specs = {}
  for i, g in ipairs(CraftViews.OpenSpecs(lineOf(key))) do specs[i] = g.need end
  local stamp = table.concat({ generation, tostring(entry and entry.rank), tostring(entry and entry.max), db().mode or "",
    tostring(db().auctionSale), tostring(M():BandagesOnly(lineOf(key))), knownCount(ns.Services.Characters:KnownSet(lineOf(key))), table.concat(specs, ",") }, ":")
  local hit = cache[key]
  if hit and hit.stamp == stamp and GetTime() - hit.at < CraftViews.CACHE_SECONDS then return hit.data end
  local data = CraftViews.ComputeNow(key)
  cache[key] = { stamp = stamp, at = GetTime(), data = data }
  return data
end

-- What the character's known recipes make, for "make it yourself" (Logic.MakeCover, Logic.CheapestEach): item ->
-- { { spell, made, reagents, line } }. Every profession it has but Mining (its smelting is SmeltCover's: the ore in
-- the bags) and the gathering ones; only recipes the profession window showed as known.
local GATHERING_LINES = { [186] = true, [182] = true, [393] = true, [356] = true }
function CraftViews.Makeable()
  local out = {}
  for _, p in ipairs(ns.Services.Player:GetProfessions()) do
    local prof = ns.Data.ProfessionByKey[p.key]
    local line = prof and prof.skillLine
    local set = line and not GATHERING_LINES[line] and ns.Services.Characters:KnownSet(line)
    if set then
      for _, r in ipairs(M():RecipesFor(line)) do
        if r.item and set[r.spell] and #(r.reagents or {}) > 0 then
          out[r.item] = out[r.item] or {}
          table.insert(out[r.item], { spell = r.spell, made = r.made or 1, reagents = r.reagents, line = line })
        end
      end
    end
  end
  return out
end

-- A reagent's price that counts making it from a known recipe when that is cheaper (Logic.CheapestEach), kept per call.
local function withMaking(priceOf, makes)
  if next(makes) == nil then return priceOf end
  local seen = {}
  return function(id)
    local v = seen[id]
    if v == nil then
      v = makes[id] and Logic.CheapestEach(id, makes, priceOf) or priceOf(id)
      seen[id] = v or false
    end
    return v or nil
  end
end
CraftViews.WithMaking = withMaking

function CraftViews.ComputeNow(key)
  local line = lineOf(key)
  local entry = ns.Services.Player:GetProfession(key)
  local rank, max = entry and entry.rank or 1, entry and entry.max or 75
  local recipes = M():GuideRecipes(line)
  local set = ns.Services.Characters:KnownSet(line)
  local estimates = {}
  -- a reagent the character makes itself for less counts at that price (user report 2026-11-26: Bolts of Linen Cloth)
  local priceOf = withMaking(costFn(db().mode, estimates), CraftViews.Makeable())
  local auctionSale = db().auctionSale == true
  local path = Logic.FullPath({ recipes = recipes, from = rank, max = max, to = Logic.SKILL_TOP, priceOf = priceOf,
    known = function(r) return set ~= nil and set[r.spell] == true end,
    sellOf = function(id) return (ns.Services.Prices:Sale(id, auctionSale)) end,
    -- the hand-picked recipes lead only when asked for (ADR-086): "Cheapest" is the cheapest way
    prefer = db().mode == "recommended" and Logic.GuidePrefer(ns.Data.Guides.Crafting[key]) or nil,
    rankOf = function(cap) return CraftViews.RankOf(line, cap) end,
    specs = CraftViews.OpenSpecs(line) })
  local estimated = 0
  for _ in pairs(estimates) do estimated = estimated + 1 end
  return { key = key, line = line, rank = rank, max = max, learned = entry ~= nil, path = path, noData = #recipes == 0,
    knowsRecipes = set ~= nil, estimates = estimates, estimated = estimated, priceOf = priceOf,
    bandages = M():BandagesOnly(line) }
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------

local function fontString(parent, token, color, wrap)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(wrap == true)
  Widgets.TextColor(fs, color)
  return fs
end

local function itemName(id)
  local name, quality, icon = Compat.GetItemDisplay(id)
  if not name then Compat.RequestItem(id) end
  return name, quality, icon
end

local function recipeTitle(recipe)
  local name, quality, icon
  if recipe.item then name, quality, icon = itemName(recipe.item) end
  name = name or Compat.GetSpellName(recipe.spell) or ("#" .. tostring(recipe.spell))
  return name, quality, icon or Compat.GetSpellIcon(recipe.spell)
end

-- A row's or the guide card's tooltip: the name in its quality's colour, then more lines ({ text, token, wrap }).
local function nameTip(name, quality, ...)
  local lines = { { name or "?", quality and ("quality." .. quality) or "text.primary" } }
  for i = 1, select("#", ...) do
    local line = select(i, ...)
    if line and line[1] and line[1] ~= "" then lines[#lines + 1] = line end
  end
  return lines
end

local function coin(copper)
  return Compat.CoinText(math_floor((copper or 0) + 0.5)) or tostring(copper)
end

-- A plain list row: icon, title, caption, a value at the right, and an optional ghost button.
local function newRow(parent, area)
  local row = CreateFrame("Button", nil, parent)
  row:SetHeight(ROW)
  row.bg = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  Widgets.PaintOrHide(row.bg, nil)
  row.icon = Widgets.IconTile(row, ICON)
  row.icon:SetPoint("LEFT", row, "LEFT", Theme.space[2], 0)
  row.title = fontString(row, "body", "text.primary")
  row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", Theme.space[3], 0)
  row.caption = fontString(row, "caption", "text.muted")
  row.caption:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
  row.value = fontString(row, "numeric", "text.secondary")
  row.value:SetJustifyH("RIGHT")
  row.value:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
  row.title:SetPoint("RIGHT", row.value, "LEFT", -Theme.space[3], 0)
  row.caption:SetPoint("RIGHT", row.value, "LEFT", -Theme.space[3], 0)
  row:SetScript("OnEnter", function() if row.onClick or row.drag then Widgets.PaintOrHide(row.bg, "bg.hover") end end)
  row:SetScript("OnLeave", function() Widgets.PaintOrHide(row.bg, nil) end)
  row:SetScript("OnClick", function(_, button) if row.onClick then row.onClick(button) end end)
  -- row.tip(row) -> lines, row.tipItem: the game's tooltip of that item under CraftBuddy's (set per use, cleared by
  -- nextRow)
  UI.Tooltip:Attach(row, function() return row.tip and row.tip(row) or nil end, "ANCHOR_RIGHT")
  row:HookScript("OnEnter", function()
    if row.tipItem and row.tip and not (row.view and row.view.dragging) then UI.Tooltip:ShowItemUnder(row.tipItem) end
  end)
  row.area = area
  if area then area:Wheel(row) end
  return row
end

-- A button at the row's right ("Queue 69"), the value moving to its left; made on first use.
local function setAction(row, key, args, fn)
  if not row.action then
    row.action = UI.Button:Create(row, { variant = "secondary", textKey = key, onClick = function()
      if row.onAction then row.onAction() end
    end })
    row.action:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
    if row.area then row.area:Wheel(row.action) end
  end
  row.action:SetTextKey(key, args)
  row.action:SetEnabled(fn ~= nil)
  row.onAction = fn
  row.action:Show()
  row.value:ClearAllPoints()
  row.value:SetPoint("RIGHT", row.action, "LEFT", -Theme.space[3], 0)
end

-- A Craft button (the guide's step card and rows): "Craft n" while the trade window is open on the profession and no
-- other Craft click is making something, "Stop" while one makes its recipe. what() -> spell, count of the moment.
local function craftOrStop(button, what)
  local spell, count = what()
  if not spell then return end
  if button.stop then
    local ok, why = Queue:Stop()
    if not ok then Util.Print(L:F("CRAFT_STOP_FAILED", { reason = tostring(why) })) end
    return
  end
  local ok, why = Queue:Craft(spell, count, button.line)
  if not ok then Util.Print(L:F("QUEUE_FAILED", { reason = tostring(why) })) end
end

local function newCraftButton(parent, view, variant, what)
  local button
  button = UI.Button:Create(parent, { variant = variant, textKey = "GUIDE_CRAFT", onClick = function()
    craftOrStop(button, what)
  end })
  UI.Tooltip:Attach(button, function()
    if button:IsEnabled() then return nil end
    return { { L:F("QUEUE_OPEN_WINDOW", { profession = L:Term("PROF_" .. view.key) }), "text.secondary", true } }
  end, "ANCHOR_TOP")
  if view.area then view.area:Wheel(button) end
  return button
end

-- Its text and state for a recipe: Stop while a Craft click makes it, else Craft n.
local function bindCraft(button, spell, count, line)
  button.line = line
  button.stop = Queue:IsCrafting(spell)
  if button.stop then
    button:SetTextKey("CRAFT_STOP")
    button:SetEnabled(true)
  else
    button:SetTextKey(Queue.Picks(line) and "GUIDE_PICK" or "GUIDE_CRAFT", { n = count })
    button:SetEnabled(windowOn(line) and not Queue:IsCrafting())
  end
end

-- A row's Craft button left of its action button (setAction first), the value moving to its left; made on first use.
local function setCraft(row, view, spell, count)
  if not row.craft then
    row.craft = newCraftButton(row, view, "secondary", function() return row.craftSpell, row.craftCount end)
  end
  row.craftSpell, row.craftCount = spell, count
  bindCraft(row.craft, spell, count, view.line)
  row.craft:ClearAllPoints()
  if row.action and row.action:IsShown() then
    row.craft:SetPoint("RIGHT", row.action, "LEFT", -Theme.space[2], 0)
  else
    row.craft:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
  end
  row.craft:Show()
  row.value:ClearAllPoints()
  row.value:SetPoint("RIGHT", row.craft, "LEFT", -Theme.space[3], 0)
end

local function rowPool(view)
  view.rows, view.used = view.rows or {}, 0
end

local function nextRow(view)
  view.used = view.used + 1
  local row = view.rows[view.used]
  if not row then
    row = newRow(view.area.child, view.area)
    view.rows[view.used] = row
  end
  row.onClick, row.onAction, row.drag, row.tip, row.tipItem = nil, nil, nil, nil, nil
  if row.action then row.action:Hide() end
  if row.remove then row.remove:Hide() end
  if row.craft then row.craft:Hide() end
  if row.count then row.count:Hide() end
  row.value:ClearAllPoints()
  row.value:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
  row:SetAlpha(1)
  row.icon:SetIcon(nil)
  row.icon:SetLocked(false)
  Widgets.Paint(row.icon.rim, "icon.rim")
  Widgets.TextColor(row.title, "text.primary")
  Widgets.TextColor(row.value, "text.secondary")
  row:Show()
  return row
end

local function hideRest(view)
  for i = view.used + 1, #view.rows do view.rows[i]:Hide() end
end

local function placeRow(view, row, y)
  row.top = y -- from the list's top (the Queue tab's drop line)
  row:ClearAllPoints()
  row:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  row:SetPoint("RIGHT", view.area.child, "RIGHT", 0, 0)
  return y + ROW + 2
end

local function newView(parent)
  local view = CreateFrame("Frame", nil, parent)
  view.area = UI.ScrollArea:Create(view)
  view.area:SetAllPoints(view)
  Widgets.OnResized(view, function() if view.key then view:Relayout() end end)
  Widgets.FollowLanguage(view)
  return view
end

-- A note band (neutral or warning) across the view.
local function newNote(view)
  local note = CreateFrame("Frame", nil, view.area.child)
  Widgets.Surface(note, "control")
  note.text = fontString(note, "caption", "text.secondary", true)
  note.text:SetPoint("TOPLEFT", note, "TOPLEFT", Theme.space[3], -Theme.space[3])
  return note
end

local function showNote(view, note, y, key, args, warn)
  if not key then
    note:Hide()
    return y
  end
  Widgets.SetSurface(note, warn and "warning.soft" or "bg.raised", warn and "warning.rim" or "border.subtle")
  UI.Text.Set(note.text, key, args)
  note.text:SetWidth(math_max(60, view.area.child:GetWidth() - 2 * Theme.space[3]))
  note:ClearAllPoints()
  note:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  note:SetPoint("RIGHT", view.area.child, "RIGHT", 0, 0)
  note:SetHeight(Widgets.TextHeight(note.text) + 2 * Theme.space[3])
  note:Show()
  return y + note:GetHeight() + Theme.space[3]
end

local function listenWhileShown(view, events)
  local owner = "Professions.CraftViews." .. tostring(view)
  view.listenOwner = owner
  local function again() if view:IsVisible() and view.key then view:Schedule() end end
  local function changed() CraftViews.Invalidate(); again() end -- what the way is worked out from changed
  for _, msg in ipairs({ "CRAFTBUDDY_PLAYER_CHANGED", ns.Services.Characters.MESSAGE, "CRAFTBUDDY_SETTINGS_CHANGED" }) do
    ns.Bus:Listen(msg, changed, owner)
  end
  ns.Bus:Listen(Queue.MESSAGE, again, owner)
  for _, e in ipairs(events or {}) do
    ns.Events:On(e, e == "ITEM_DATA_LOAD_RESULT" and changed or again, owner)
  end
end

local function stopListening(view)
  if view.listenOwner then
    ns.Bus:UnlistenAll(view.listenOwner)
    ns.Events:OffAll(view.listenOwner)
  end
end

local function schedule(view)
  if view.pending then return end
  view.pending = true
  C_Timer.After(0.1, function()
    view.pending = false
    if view.key then Util.SafeCall(view.Relayout, view) end
  end)
end

---------------------------------------------------------------------------
-- Guide
---------------------------------------------------------------------------

local function reagentLine(recipe, crafts)
  local parts = {}
  for _, r in ipairs(recipe.reagents) do
    local name = itemName(r.itemID) or ("#" .. r.itemID)
    local need = r.count * crafts
    local have = Compat.GetItemCountAll(r.itemID)
    local mark = have >= need and Theme.iconMarkup("check", "success") or Theme.iconMarkup("close", "warning")
    parts[#parts + 1] = L:F("GUIDE_REAGENT", { mark = mark, name = name, have = math_min(have, need), need = need })
  end
  return table.concat(parts, L.LIST_SEPARATOR)
end

-- " · 11 in the queue" after a step's caption, or "".
local function queuedNote(spell)
  local n = Queue:Queued(spell)
  return n > 0 and (L.LIST_SEPARATOR .. Theme.wrap("accent", L:F("GUIDE_IN_QUEUE", { n = n }))) or ""
end

local function buildHero(view)
  local hero = CreateFrame("Frame", nil, view.area.child)
  Widgets.Surface(hero, "card")
  hero.wash = Widgets.RoundedTexture(hero, "BACKGROUND", "card", 1, 2)
  hero.overline = fontString(hero, "overline", "accent")
  hero.overline:SetPoint("TOPLEFT", hero, "TOPLEFT", Theme.space[4], -Theme.space[4])
  hero.icon = Widgets.IconTile(hero, Theme.icon.card)
  hero.icon:SetPoint("TOPLEFT", hero.overline, "BOTTOMLEFT", 0, -Theme.space[2])
  hero.title = fontString(hero, "heading", "text.primary")
  hero.title:SetPoint("TOPLEFT", hero.icon, "TOPRIGHT", Theme.space[3], -1)
  hero.caption = fontString(hero, "caption", "text.secondary")
  hero.caption:SetPoint("TOPLEFT", hero.title, "BOTTOMLEFT", 0, -3)
  hero.cost = fontString(hero, "numeric", "text.primary")
  hero.cost:SetJustifyH("RIGHT")
  hero.cost:SetPoint("TOPRIGHT", hero, "TOPRIGHT", -Theme.space[4], -(Theme.space[4] + 18))
  hero.costLabel = fontString(hero, "caption", "text.muted")
  hero.costLabel:SetJustifyH("RIGHT")
  hero.costLabel:SetPoint("TOPRIGHT", hero.cost, "BOTTOMRIGHT", 0, -2)
  hero.title:SetPoint("RIGHT", hero.cost, "LEFT", -Theme.space[3], 0)
  hero.caption:SetPoint("RIGHT", hero.costLabel, "LEFT", -Theme.space[3], 0)
  hero.reagents = fontString(hero, "caption", "text.secondary", true)
  hero.reagents:SetPoint("TOPLEFT", hero.icon, "BOTTOMLEFT", 0, -Theme.space[3]) -- its width: layoutHero
  -- the recipe's icon and name: its tooltip (and the game's tooltip of what it makes) on hover
  hero.hover = CreateFrame("Frame", nil, hero)
  hero.hover:SetPoint("TOPLEFT", hero.icon, "TOPLEFT", 0, 0)
  hero.hover:SetPoint("BOTTOM", hero.icon, "BOTTOM", 0, 0)
  hero.hover:SetPoint("RIGHT", hero.title, "RIGHT", 0, 0)
  hero.hover:EnableMouse(true)
  view.area:Wheel(hero.hover)
  UI.Tooltip:Attach(hero.hover, function() return hero.tip end, "ANCHOR_RIGHT")
  hero.hover:HookScript("OnEnter", function() if hero.tip and hero.tipItem then UI.Tooltip:ShowItemUnder(hero.tipItem) end end)
  -- crafts the step's count from the open trade window (the client stops when the reagents run out); Stop meanwhile
  hero.craft = newCraftButton(hero, view, "primary", function()
    local s = hero.step
    if s and s.kind == "make" then return s.recipe.spell, s.crafts end
  end)
  hero.queue = UI.Button:Create(hero, { variant = "secondary", textKey = "GUIDE_QUEUE", onClick = function()
    local s = hero.step
    if s and s.kind == "make" then
      view.added[s.recipe.spell .. ":" .. s.from] = true
      Queue:Add(s.recipe.spell, s.crafts, view.line, (recipeTitle(s.recipe)))
      Widgets.Flash(hero.queue, 0.4)
    end
  end })
  hero.way = UI.Button:Create(hero, { variant = "primary", textKey = "GUIDE_SHOW_WAY", onClick = function()
    local p, title = hero.wayPlace, hero.wayTitle
    if p then ns.Services.Waypoints:Set({ m = p.m, x = p.x / 100, y = p.y / 100 }, title) end
  end })
  hero.ways = {} -- a specialization step: one "Go" per choice (specWays)
  return hero
end

-- The specialization step's buttons: one per choice that has a quest giver, each setting the waypoint to it.
local function specWays(hero, choices)
  local shown = 0
  for _, c in ipairs(choices) do
    if c.best then
      shown = shown + 1
      local b = hero.ways[shown]
      if not b then
        b = UI.Button:Create(hero, { variant = shown == 1 and "primary" or "secondary", icon = "target", textKey = "GUIDE_SPEC_WAY",
          onClick = function(self)
            local p = self.place
            if p then ns.Services.Waypoints:Set({ m = p.m, x = p.x / 100, y = p.y / 100 }, self.wayTitle) end
          end })
        hero.ways[shown] = b
      end
      b.place = c.best
      b.wayTitle = L:F("GUIDE_SPEC_WAYPOINT", { spec = c.name, quest = c.best.title or "?" })
      b:SetTextKey("GUIDE_SPEC_WAY", { spec = c.name })
      b:Show()
    end
  end
  for i = shown + 1, #hero.ways do hero.ways[i]:Hide() end
  return shown
end

-- Lays the specialization buttons out from y (under the hint), wrapping at the card's width; returns the height used.
local function layoutWays(hero, n, y, width)
  local space = Theme.space
  local x, rows = space[4], 1
  for i = 1, n do
    local b = hero.ways[i]
    local w = b:GetWidth()
    if x > space[4] and x + w > width - space[4] then x, rows = space[4], rows + 1 end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", hero, "TOPLEFT", x, -(y + space[3] + (rows - 1) * (Theme.size.control + space[2])))
    x = x + w + space[2]
  end
  return n > 0 and (space[3] + rows * Theme.size.control + (rows - 1) * space[2]) or 0
end

local function layoutHero(view, hero, step, index, total, y)
  hero.step = step
  local width = view.area.child:GetWidth()
  UI.Text.SetUpper(hero.overline, "GUIDE_NOW", { n = index, total = total })
  local ways = 0
  if step.kind == "spec" then
    hero.icon:SetIcon(nil)
    hero.icon.glyph:SetTexture(Theme.texture("star"))
    hero.icon.glyph:SetSize(Theme.icon.category, Theme.icon.category)
    Widgets.Paint(hero.icon.glyph, "accent")
    hero.icon.glyph:Show()
    local title, caption, hint, choices = CraftViews.SpecText(step)
    hero.title:SetText(title)
    Widgets.TextColor(hero.title, "accent")
    hero.caption:SetText(caption)
    hero.cost:SetText("")
    hero.costLabel:SetText("")
    hero.reagents:SetText(hint)
    hero.queue:Hide()
    hero.craft:Hide()
    hero.way:Hide()
    hero.tip, hero.tipItem = nil, nil
    ways = specWays(hero, choices)
  elseif step.kind == "learn" then
    hero.icon:SetIcon(nil)
    hero.icon.glyph:SetTexture(Theme.texture("star"))
    hero.icon.glyph:SetSize(Theme.icon.category, Theme.icon.category)
    Widgets.Paint(hero.icon.glyph, "accent")
    hero.icon.glyph:Show()
    local title, caption, hint, place = CraftViews.LearnText(step)
    hero.title:SetText(title)
    Widgets.TextColor(hero.title, "accent")
    hero.caption:SetText(caption)
    hero.cost:SetText("")
    hero.costLabel:SetText("")
    hero.reagents:SetText(hint)
    hero.queue:Hide()
    hero.craft:Hide()
    hero.tip, hero.tipItem = nil, nil
    hero.wayPlace, hero.wayTitle = place, title
    hero.way:SetShown(place ~= nil)
  else
    local name, quality, icon = recipeTitle(step.recipe)
    hero.icon.glyph:Hide()
    hero.icon:SetIcon(icon)
    hero.title:SetText(L:F("GUIDE_MAKE_TITLE", { name = name, n = step.crafts }))
    Widgets.TextColor(hero.title, quality and ("quality." .. quality) or "text.primary")
    local caption = L:F("GUIDE_RANGE", { from = step.from, to = step.to })
    if not step.known then
      caption = caption .. L.LIST_SEPARATOR .. (step.recipe.source == "trainer"
        and L:F("GUIDE_FROM_TRAINER", { price = coin(step.learnCost or step.recipe.price or 0) }) or L.GUIDE_NOT_KNOWN)
    end
    if step.recommended then caption = caption .. L.LIST_SEPARATOR .. L.GUIDE_RECOMMENDED end
    -- the count reaches the end 9 times in 10 (Logic.SURE_Z); the average says how often fewer do
    if step.average and step.average < step.crafts then
      caption = caption .. L.LIST_SEPARATOR .. L:F("GUIDE_OFTEN_ENOUGH", { n = step.average })
    end
    hero.caption:SetText(caption .. queuedNote(step.recipe.spell))
    -- what the step costs to buy (reagents and the trainer); what the products sell back for is shown under it, not
    -- taken off (user report 2026-11-17: "2-3 gold" on the guide, 8 gold spent: the net had the sales taken off)
    hero.cost:SetText(coin(step.cost + (step.learnCost or 0)))
    hero.costLabel:SetText(step.sell > 0 and L:F("GUIDE_NET", { sell = coin(step.sell) }) or L.GUIDE_REAGENTS_COST)
    hero.costLabel:SetWidth(math_min(Widgets.TextWidth(hero.costLabel) + 2, width * 0.35))
    local reagents = reagentLine(step.recipe, step.crafts)
    if step.cheaper then
      reagents = Theme.wrap("warning", L:F("GUIDE_CHEAPER", { name = (recipeTitle(step.cheaper)) })) .. "\n" .. reagents
    end
    hero.reagents:SetText(reagents)
    local queued = view.added[step.recipe.spell .. ":" .. step.from]
    if queued then hero.queue:SetTextKey("GUIDE_QUEUED") else hero.queue:SetTextKey("GUIDE_QUEUE", { n = step.crafts }) end
    hero.queue:SetEnabled(not queued)
    hero.queue:Show()
    -- Craft only for a recipe the character knows; it waits for the trade window of this profession
    if step.known == true then
      bindCraft(hero.craft, step.recipe.spell, step.crafts, view.line)
      hero.craft:Show()
      hero.queue:ClearAllPoints()
      hero.queue:SetPoint("LEFT", hero.craft, "RIGHT", Theme.space[2], 0)
    else
      hero.craft:Hide()
    end
    hero.tip = nameTip(name, quality, { reagentLine(step.recipe, step.crafts), "text.secondary", true })
    hero.tipItem = step.recipe.item
    hero.way:Hide()
  end
  if step.kind ~= "spec" then
    for _, b in ipairs(hero.ways) do b:Hide() end
  end
  hero.reagents:SetWidth(math_max(60, width - 2 * Theme.space[4]))
  local h = Theme.space[4] + Widgets.TextHeight(hero.overline) + Theme.space[2] + Theme.icon.card + Theme.space[3]
    + Widgets.TextHeight(hero.reagents)
  local button = (hero.craft:IsShown() and hero.craft) or (hero.queue:IsShown() and hero.queue)
    or (hero.way:IsShown() and hero.way) or nil
  if ways > 0 then
    h = h + layoutWays(hero, ways, h, width)
  elseif button then
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", hero, "TOPLEFT", Theme.space[4], -(h + Theme.space[3]))
    h = h + Theme.space[3] + Theme.size.control
  end
  h = h + Theme.space[4]
  Widgets.SetSurface(hero, "bg.raised", "accent.rim")
  Widgets.PaintOrHide(hero.wash, "accent.soft")
  hero:ClearAllPoints()
  hero:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  hero:SetWidth(width)
  hero:SetHeight(h)
  hero:Show()
  return y + h + Theme.space[4]
end

local function guideRelayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = CraftViews.WIDTH end
  view.area.child:SetWidth(width - Theme.space[2])
  local c = CraftViews.Compute(view.key)
  view.line, view.data = c.line, c
  view.added = view.added or {}
  for k in pairs(view.added) do
    if Queue:Queued(tonumber(k:match("^(%d+):"))) == 0 then view.added[k] = nil end
  end
  local path = c.path
  rowPool(view)
  local y = 0
  -- top: summary and the mode
  local steps = #path.steps
  if c.rank >= Logic.SKILL_TOP then
    view.summary:SetText(L.GUIDE_DONE_ALL)
  else
    -- a line per rank cap, each from the skill now (user request 2026-12-18: "to 150 this much, to 225 this much, to
    -- 300 this much"); a gap ends the way there (user report 2026-11-16: "132-300" over a way that stopped at 285)
    local lines = {}
    for i, m in ipairs(Logic.PathMilestones(path)) do
      local line = L:F("GUIDE_SUMMARY", { from = c.rank, to = m.to, steps = m.steps, cost = coin(m.cost) })
      if m.sell > 0 then line = line .. L.LIST_SEPARATOR .. L:F("GUIDE_SUMMARY_BACK", { sell = coin(m.sell) }) end
      lines[i] = line
    end
    local text = table.concat(lines, "\n")
    view.summary:SetText(text)
  end
  -- row 1: how the way is chosen; row 2: where it goes and what it costs (as the Profit tab)
  view.mode:ClearAllPoints()
  view.mode:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  view.mode:Refresh()
  if view.bandages then -- First Aid: beside the mode, under it when the window is too narrow for both
    view.bandages:Refresh()
    view.bandages:ClearAllPoints()
    if view.mode:GetWidth() + Theme.space[4] + view.bandages:GetWidth() <= view.area.child:GetWidth() then
      view.bandages:SetPoint("LEFT", view.mode, "RIGHT", Theme.space[4], 0)
    else
      y = y + Theme.size.control + Theme.space[2]
      view.bandages:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -(y + (Theme.size.control - view.bandages:GetHeight()) / 2))
    end
  end
  y = y + Theme.size.control + Theme.space[3]
  view.summary:SetWidth(view.area.child:GetWidth())
  view.summary:ClearAllPoints()
  view.summary:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  y = y + Widgets.TextHeight(view.summary) + Theme.space[3]
  -- notes
  local noteKey, noteArgs, warn
  if c.noData then
    noteKey = "GUIDE_NO_DATA"
  elseif not c.learned then
    noteKey, noteArgs = "GUIDE_NOT_LEARNED", { profession = L:Term("PROF_" .. view.key) }
  elseif not c.knowsRecipes then
    noteKey, noteArgs = "GUIDE_OPEN_WINDOW", { profession = L:Term("PROF_" .. view.key) }
  elseif path.gap then
    noteKey, noteArgs, warn = c.bandages and "GUIDE_BANDAGES_GAP" or "GUIDE_GAP", { skill = path.gap }, true
  end
  y = showNote(view, view.note, y, noteKey, noteArgs, warn)
  y = showNote(view, view.note2, y, c.estimated > 0 and "GUIDE_ESTIMATES" or nil, { n = c.estimated })
  if c.rank > 1 and c.rank < Logic.SKILL_TOP then
    local done = nextRow(view)
    done.icon.glyph:SetTexture(Theme.texture("check"))
    done.icon.glyph:SetSize(Theme.icon.inline, Theme.icon.inline)
    Widgets.Paint(done.icon.glyph, "success")
    done.icon.glyph:Show()
    done.title:SetText(L:F("GUIDE_DONE_RANGE", { to = c.rank }))
    Widgets.TextColor(done.title, "text.muted")
    done.caption:SetText("")
    done.value:SetText("")
    y = placeRow(view, done, y)
  end
  if steps > 0 then
    y = layoutHero(view, view.hero, path.steps[1], 1, steps, y)
    for i = 2, math_min(steps, CraftViews.TIMELINE + 1) do
      local s = path.steps[i]
      local row = nextRow(view)
      if s.kind == "learn" or s.kind == "spec" then
        row.icon.glyph:SetTexture(Theme.texture("star"))
        row.icon.glyph:SetSize(Theme.icon.inline, Theme.icon.inline)
        Widgets.Paint(row.icon.glyph, "accent")
        row.icon.glyph:Show()
        local title, caption, hint
        if s.kind == "spec" then
          title, caption, hint = CraftViews.SpecText(s)
          row.tip = function() return { { title, "accent" }, { hint, "text.secondary", wrap = true } } end
        else
          title, caption = CraftViews.LearnText(s)
        end
        row.title:SetText(title)
        Widgets.TextColor(row.title, "accent")
        row.caption:SetText(caption)
        row.value:SetText("")
      else
        local name, quality, icon = recipeTitle(s.recipe)
        row.icon.glyph:Hide()
        row.icon:SetIcon(icon)
        row.title:SetText(L:F("GUIDE_MAKE_TITLE", { name = name, n = s.crafts }))
        Widgets.TextColor(row.title, quality and ("quality." .. quality) or "text.primary")
        local caption = L:F("GUIDE_RANGE", { from = s.from, to = s.to })
        if not s.known then
          caption = caption .. L.LIST_SEPARATOR .. (s.recipe.source == "trainer" and L.GUIDE_TRAINER_SHORT or L.GUIDE_NOT_KNOWN)
        end
        row.caption:SetText(caption .. queuedNote(s.recipe.spell))
        row.value:SetText(coin(s.cost + (s.learnCost or 0)))
        local reagents = reagentLine(s.recipe, s.crafts)
        row.tip = function() return nameTip(name, quality, { reagents, "text.secondary", true }) end
        row.tipItem = s.recipe.item
        -- once queued, the button says so until the recipe leaves the queue (user report 2026-11-16: clicks
        -- without feedback queued 6 × 69 knives)
        local stepKey = s.recipe.spell .. ":" .. s.from
        if view.added[stepKey] then
          setAction(row, "GUIDE_QUEUED", nil, nil)
        else
          setAction(row, "GUIDE_QUEUE_SHORT", { n = s.crafts }, function()
            view.added[stepKey] = true
            Queue:Add(s.recipe.spell, s.crafts, view.line, name)
            Widgets.Flash(row, 0.3)
          end)
        end
        if s.known == true then setCraft(row, view, s.recipe.spell, s.crafts) end
      end
      y = placeRow(view, row, y)
    end
    if steps > CraftViews.TIMELINE + 1 then
      local more = nextRow(view)
      more.icon:Hide()
      more.title:SetText(L:F("GUIDE_MORE", { n = steps - CraftViews.TIMELINE - 1 }))
      Widgets.TextColor(more.title, "text.muted")
      more.caption:SetText("")
      more.value:SetText("")
      y = placeRow(view, more, y)
      more.icon:Show()
    end
  else
    view.hero:Hide()
  end
  hideRest(view)
  view.area:SetContentHeight(y + Theme.space[4])
end

-- First Aid's "Only bandages" (M:GuideRecipes): the page's Path and the panel beside the profession window have one
-- each, on the same setting.
function CraftViews.BandagesToggle(parent)
  local toggle = UI.Toggle:Create(parent, { labelKey = "GUIDE_BANDAGES_ONLY",
    get = function() return db().bandagesOnly == true end,
    set = function(on) ns.DB:Set(M().PATH .. "craft.bandagesOnly", on) end })
  UI.Tooltip:Attach(toggle, "GUIDE_BANDAGES_ONLY_TIP", "ANCHOR_TOP")
  return toggle
end

local function createGuide(parent, key)
  local view = newView(parent)
  view.key = key
  view.summary = fontString(view.area.child, "body", "text.secondary", true)
  view.mode = UI.Segmented:Create(view.area.child, {
    options = {
      { value = "cheapest", textKey = "GUIDE_MODE_CHEAPEST", tooltip = "GUIDE_MODE_CHEAPEST_TIP" },
      { value = "recommended", textKey = "GUIDE_MODE_RECOMMENDED", tooltip = "GUIDE_MODE_RECOMMENDED_TIP" },
      { value = "gather", textKey = "GUIDE_MODE_GATHER", tooltip = "GUIDE_MODE_GATHER_TIP" },
    },
    get = function() return db().mode end,
    set = function(v) ns.DB:Set(M().PATH .. "craft.mode", v) end })
  if lineOf(key) == M().FIRST_AID then view.bandages = CraftViews.BandagesToggle(view.area.child) end
  view.note, view.note2 = newNote(view), newNote(view)
  view.hero = buildHero(view)
  view.Relayout = guideRelayout
  view.Schedule = schedule
  return view
end

---------------------------------------------------------------------------
-- Shopping
---------------------------------------------------------------------------

-- Auctionator's shopping list API (docs/12 §3: only its public API, after checking it is there).
local function auctionatorList()
  local api = type(Auctionator) == "table" and type(Auctionator.API) == "table" and Auctionator.API.v1
  if type(api) == "table" and type(api.CreateShoppingList) == "function" and type(api.ConvertToSearchString) == "function" then
    return api
  end
end

-- Auctionator's search terms for what a list misses at the auction house, or nil without Auctionator (on).
function CraftViews.AuctionTerms(list)
  local api = auctionatorList()
  if not api or ns.Integrations:GetState("auctionator") ~= "active" then return nil end
  local terms = {}
  for _, e in ipairs(CraftViews.AuctionNeeds(list)) do
    if e.missing > 0 then
      local item = itemName(e.itemID)
      if item then
        local ok, term = Util.SafeCallAs("integration:auctionator:list", api.ConvertToSearchString, ns.Services.Prices.CALLER,
          { searchString = item, isExact = true, quantity = e.missing })
        if ok and term then terms[#terms + 1] = term end
      end
    end
  end
  return terms, api
end

-- Makes (or replaces: Auctionator overwrites a list of the same name) a shopping list of what a list misses.
function CraftViews.SendToAuctionator(name, list)
  local terms, api = CraftViews.AuctionTerms(list)
  if not terms or #terms == 0 then return false end
  return (Util.SafeCallAs("integration:auctionator:list", api.CreateShoppingList, ns.Services.Prices.CALLER, name, terms))
end

-- Deletes a shopping list CraftBuddy made, when Auctionator has one of that name (its DeleteShoppingList and
-- GetAllShoppingListNames, where there). -> true when it was there and went.
function CraftViews.DeleteAuctionatorList(name)
  local api = auctionatorList()
  if not api or type(api.DeleteShoppingList) ~= "function" or type(api.GetAllShoppingListNames) ~= "function" then return false end
  local ok, names = pcall(api.GetAllShoppingListNames, ns.Services.Prices.CALLER)
  if not ok or type(names) ~= "table" then return false end
  for _, n in ipairs(names) do
    if n == name then
      return (Util.SafeCallKeep("integration:auctionator:list", api.DeleteShoppingList, ns.Services.Prices.CALLER, name))
    end
  end
  return false
end

-- The smelting recipes this character can use: item -> { made, reagents }, the lowest skill's when several make it;
-- {} without Mining. Known ones only (the client tells them once the smelting window has been open); before that only
-- what Mining itself teaches (Smelt Copper): a trainer's smelt the character may not have learned is not counted
-- (user report 2026-11-17: "smelt 88" Bronze it could not smelt).
local MINING = 186
function CraftViews.Smeltable()
  local entry = ns.Services.Player:GetProfession("MINING")
  if not entry then return {} end
  local set = ns.Services.Characters:KnownSet(MINING)
  local out, best = {}, {}
  for _, r in ipairs(M():RecipesFor(MINING)) do
    local learn = r.learn or r.yellow or 1
    local usable = (set and set[r.spell]) or (not set and r.source == "profession" and learn <= (entry.rank or 0))
    if r.item and #r.reagents > 0 and usable and (not best[r.item] or learn < best[r.item]) then
      best[r.item] = learn
      out[r.item] = { made = r.made or 1, reagents = r.reagents, spell = r.spell }
    end
  end
  return out
end

-- A list's missing bars that the ore in the bags and bank covers (Logic.SmeltCover).
local function coverBySmelting(list)
  return Logic.SmeltCover(list, CraftViews.Smeltable(), Compat.GetItemCountAll)
end

-- A list's reagents that a known recipe makes for less than they cost to buy (Logic.MakeCover), then the bars the ore
-- covers. have(itemID) -> count (bags, bank, alts; the queue adds what its crafts make).
local function cover(list, have)
  local Prices = ns.Services.Prices
  local mode = db().mode
  Logic.MakeCover(list, CraftViews.Makeable(), function(id) return (Prices:Cost(id, mode)) end, have)
  return coverBySmelting(list)
end
CraftViews.Cover = cover

-- What of a list to look for at the auction house: what is missing and not cheaper at a vendor (user report
-- 2026-11-26: Coarse Thread went to Auctionator; a vendor sells it for 10 copper). -> entries
function CraftViews.AuctionNeeds(list)
  local Prices, mode, out = ns.Services.Prices, db().mode, {}
  for _, e in ipairs(list or {}) do
    if e.missing > 0 then
      local _, source = Prices:Cost(e.itemID, mode)
      if source ~= "vendor" and source ~= "gather" then out[#out + 1] = e end
    end
  end
  return out
end

-- What a list of reagents costs to buy: the missing ones at the cheapest price, and how many are missing.
local function missingCost(list, priceOf)
  local cost, missing = 0, 0
  for _, e in ipairs(list) do
    if e.missing > 0 then
      missing = missing + 1
      cost = cost + e.missing * priceOf(e.itemID)
    end
  end
  return cost, missing
end

-- A row for each reagent of a Logic.ShoppingList: have/need, where it is bought, alts' count, what is missing.
local function reagentRows(view, list, y)
  local Prices, Chars = ns.Services.Prices, ns.Services.Characters
  for _, e in ipairs(list) do
    local row = nextRow(view)
    local name, quality, icon = itemName(e.itemID)
    row.icon.glyph:Hide()
    row.icon:SetIcon(icon)
    row.title:SetText(name or ("#" .. e.itemID))
    Widgets.TextColor(row.title, quality and ("quality." .. quality) or "text.primary")
    row.tip = function() return nameTip(itemName(e.itemID) or ("#" .. e.itemID), quality) end
    row.tipItem = e.itemID
    if e.make then
      -- a click queues that craft at the top (user report 2026-11-28: "make 6" only said so, nothing was queued)
      local make = { itemID = e.itemID, spell = e.make.spell, line = e.make.line, casts = e.make.casts }
      row.onClick = function()
        CraftViews.QueueMakes({ make })
        Widgets.Flash(row, 0.3)
      end
      row.tip = function()
        return nameTip(itemName(e.itemID) or ("#" .. e.itemID), quality, { L.SHOP_MAKE_CLICK, "text.secondary", true })
      end
    end
    local _, source = Prices:Cost(e.itemID, db().mode)
    local where = source and L["SHOP_SOURCE_" .. source:upper()] or L.SHOP_SOURCE_UNKNOWN
    local caption = L:F("SHOP_HAVE", { have = e.have, need = e.need }) .. L.LIST_SEPARATOR .. where
    local alts = Chars:AltCount(e.itemID)
    if alts > 0 then caption = caption .. L.LIST_SEPARATOR .. L:F("SHOP_ALTS", { n = alts }) end
    if e.make then
      -- made from a known recipe for less than it costs to buy (Logic.MakeCover)
      local text = L:F("SHOP_MAKE", { n = e.make.casts * e.make.made })
      if e.make.save and e.make.save > 0 then text = text .. L.LIST_SEPARATOR .. L:F("SHOP_MAKE_SAVE", { save = coin(e.make.save) }) end
      caption = caption .. L.LIST_SEPARATOR .. Theme.wrap("accent", text)
    end
    if e.from and #e.from > 0 then
      local names = {}
      for i, id in ipairs(e.from) do names[i] = itemName(id) or ("#" .. id) end
      caption = caption .. L.LIST_SEPARATOR .. L:F("SHOP_FOR", { list = table.concat(names, L.LIST_COMMA) })
    end
    if (e.smelt or 0) > 0 then
      -- the smelts, not the bars (Smelt Bronze makes 2), and the smelts they need first (user request 2026-11-17)
      local text = (e.made or 1) > 1 and L:F("SHOP_SMELT_MAKES", { casts = e.casts, made = e.made, n = e.smelt })
        or L:F("SHOP_SMELT", { n = e.smelt })
      if e.first and #e.first > 0 then
        local parts = {}
        for i, f in ipairs(e.first) do parts[i] = L:F("SHOP_SMELT_ITEM", { name = itemName(f.itemID) or ("#" .. f.itemID), n = f.casts }) end
        text = text .. L.LIST_SEPARATOR .. L:F("SHOP_SMELT_FIRST", { list = table.concat(parts, L.LIST_COMMA) })
      end
      caption = caption .. L.LIST_SEPARATOR .. Theme.wrap("accent", text)
    end
    row.caption:SetText(caption)
    if e.missing > 0 then
      row.value:SetText(L:F("SHOP_MISSING", { n = e.missing }))
      Widgets.TextColor(row.value, "warning")
    elseif e.make then
      row.value:SetText(L:F("SHOP_MAKE_SHORT", { n = e.make.casts * e.make.made }))
      Widgets.TextColor(row.value, "accent")
    else
      local done = Theme.iconMarkup("check", "success") -- ✓ is not in the game font
      row.value:SetText(done)
    end
    y = placeRow(view, row, y)
  end
  return y
end

local function shoppingRelayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = CraftViews.WIDTH end
  view.area.child:SetWidth(width - Theme.space[2])
  local c = CraftViews.Compute(view.key)
  local Chars = ns.Services.Characters
  local function have(id) return Compat.GetItemCountAll(id) + (Chars:AltCount(id)) end
  local list = cover(Logic.ShoppingList(c.path.reagents, have), have)
  view.list = list
  rowPool(view)
  local cost, missing = missingCost(list, c.priceOf)
  local y = 0
  view.summary:SetText(#list == 0 and L.SHOP_NOTHING or L:F("SHOP_SUMMARY", { n = #list, missing = missing, cost = coin(cost) }))
  view.summary:ClearAllPoints()
  view.summary:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -(y + 6))
  view.send:ClearAllPoints()
  view.send:SetPoint("TOPRIGHT", view.area.child, "TOPRIGHT", 0, -y)
  view.send:SetShown(auctionatorList() ~= nil and #CraftViews.AuctionNeeds(list) > 0)
  view.summary:SetPoint("RIGHT", view.area.child, "RIGHT", -(view.send:IsShown() and view.send:GetWidth() + Theme.space[3] or 0), 0)
  y = y + Theme.size.control + Theme.space[3]
  y = showNote(view, view.note, y, "SHOP_COUNTED")
  y = reagentRows(view, list, y)
  hideRest(view)
  view.area:SetContentHeight(y + Theme.space[4])
end

local function createShopping(parent, key)
  local view = newView(parent)
  view.key = key
  view.summary = fontString(view.area.child, "body", "text.secondary")
  view.send = UI.Button:Create(view.area.child, { variant = "secondary", textKey = "SHOP_SEND", onClick = function()
    local name = L:F("SHOP_LIST_NAME", { profession = L:Term("PROF_" .. view.key) })
    if CraftViews.SendToAuctionator(name, view.list or {}) then
      Util.Print(L:F("SHOP_SENT", { name = name }))
    end
  end })
  view.note = newNote(view)
  view.Relayout = shoppingRelayout
  view.Schedule = schedule
  return view
end

---------------------------------------------------------------------------
-- Profit
---------------------------------------------------------------------------

local function profitRelayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = CraftViews.WIDTH end
  view.area.child:SetWidth(width - Theme.space[2])
  local line = lineOf(view.key)
  view.line = line
  local set = ns.Services.Characters:KnownSet(line)
  local learnable = db().profitScope == "learnable"
  local entry = ns.Services.Player:GetProfession(view.key)
  local rank = entry and entry.rank or 1
  local known = {}
  for _, r in ipairs(M():RecipesFor(line)) do
    local isKnown = set and set[r.spell]
    if learnable then
      if not isKnown and r.source == "trainer" and (r.learn or r.yellow or 1) <= rank then known[#known + 1] = r end
    elseif isKnown then
      known[#known + 1] = r
    end
  end
  local Prices = ns.Services.Prices
  -- only prices that are known: an estimate here would show a profit or a loss that is not there
  local priceOf = function(id) return (Prices:Cost(id, "cheapest")) end
  local auctionSale = db().auctionSale == true
  local rows = Logic.ProfitList(known, priceOf, function(id) return (Prices:Sale(id, auctionSale)) end)
  rowPool(view)
  local y = 0
  local inner = view.area.child:GetWidth()
  -- row 1: which recipes (left), how sales are priced (right)
  view.scope:ClearAllPoints()
  view.scope:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  view.scope:Refresh()
  view.auction:ClearAllPoints()
  view.auction:SetPoint("RIGHT", view.area.child, "TOPRIGHT", -(view.auction:GetWidth() - view.auction.track:GetWidth()) - 2,
    -(y + Theme.size.control / 2))
  view.auction:SetPoint("TOP", view.area.child, "TOP", 0, -(y + (Theme.size.control - view.auction:GetHeight()) / 2))
  view.auction:Refresh()
  y = y + Theme.size.control + Theme.space[3]
  -- row 2: what the list is and how sales are priced, in words
  view.summary:SetWidth(inner)
  view.summary:SetText(L:F(learnable and "PROFIT_SUMMARY_LEARNABLE" or "PROFIT_SUMMARY", { n = #rows }) .. "\n"
    .. Theme.wrap("text.muted", auctionSale and L.PROFIT_SALES_AUCTION or L.PROFIT_SALES_VENDOR))
  view.summary:ClearAllPoints()
  view.summary:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  y = y + Widgets.TextHeight(view.summary) + Theme.space[3]
  local best = rows[1]
  local noteKey, warn
  if not set and not learnable then noteKey = "PROFIT_OPEN_WINDOW"
  elseif not Prices:HasAuction() then noteKey = "PROFIT_NO_AUCTIONATOR"
  elseif best and not best.unknown and best.profit <= 0 then noteKey, warn = "PROFIT_NONE", true end
  y = showNote(view, view.note, y, noteKey, { profession = L:Term("PROF_" .. view.key) }, warn)
  for _, e in ipairs(rows) do
    local row = nextRow(view)
    local name, quality, icon = recipeTitle(e.recipe)
    row.icon.glyph:Hide()
    row.icon:SetIcon(icon)
    row.title:SetText(name)
    Widgets.TextColor(row.title, quality and ("quality." .. quality) or "text.primary")
    local caption = L:F("PROFIT_CAPTION", { cost = coin(e.cost), sale = e.sale and coin(e.sale) or L.PROFIT_NO_SALE })
    if learnable then caption = caption .. L.LIST_SEPARATOR .. L:F("GUIDE_FROM_TRAINER", { price = coin(e.recipe.price or 0) }) end
    row.caption:SetText(caption)
    if e.unknown then
      row.value:SetText(L.PROFIT_UNKNOWN)
      Widgets.TextColor(row.value, "text.muted")
    else
      row.value:SetText((e.profit >= 0 and "+" or "-") .. coin(math.abs(e.profit)))
      Widgets.TextColor(row.value, e.profit > 0 and "success" or "danger")
    end
    local spell = e.recipe.spell
    row.onClick = not learnable and function() Queue:Add(spell, 1, line, name); Widgets.Flash(row, 0.3) end or nil
    local recipe = e.recipe
    row.tip = function() return nameTip(name, quality, { reagentLine(recipe, 1), "text.secondary", true }) end
    row.tipItem = recipe.item
    y = placeRow(view, row, y)
  end
  hideRest(view)
  view.area:SetContentHeight(y + Theme.space[4])
end

local function createProfit(parent, key)
  local view = newView(parent)
  view.key = key
  view.summary = fontString(view.area.child, "body", "text.secondary", true)
  view.auction = UI.Toggle:Create(view.area.child, { labelKey = "PROFIT_AUCTION_SALE",
    get = function() return db().auctionSale == true end,
    set = function(on) ns.DB:Set(M().PATH .. "craft.auctionSale", on) end })
  view.scope = UI.Segmented:Create(view.area.child, {
    options = { { value = "known", textKey = "PROFIT_SCOPE_KNOWN" }, { value = "learnable", textKey = "PROFIT_SCOPE_LEARNABLE" } },
    get = function() return db().profitScope or "known" end,
    set = function(v) ns.DB:Set(M().PATH .. "craft.profitScope", v) end })
  view.note = newNote(view)
  view.Relayout = profitRelayout
  view.Schedule = schedule
  return view
end

---------------------------------------------------------------------------
-- Upgrades (user request 2026-11-28: the guide panel's Upgrades tab, in the window too, beside Profit)
---------------------------------------------------------------------------

-- What the profession makes (known recipes, and the ones a trainer teaches at the skill now) that the upgrade source
-- (Pawn or ForeverGear, Services/Upgrades) calls an upgrade: the biggest first (Logic.UpgradePlan). Known recipes come
-- from what the character's profession window said last (Characters:KnownSet), so the window need not be open.
CraftViews.UPGRADE_ROWS = 40
CraftViews.UPGRADE_RETRIES = 5 -- the source could not tell yet: asked again a second later, this many times

local gearOf = {}
local function isGear(itemID)
  local g = gearOf[itemID]
  if g == nil then
    local info = Compat.GetItemEquipInfo(itemID)
    g = info ~= nil and not Logic.NOT_GEAR[info.equipLoc]
    gearOf[itemID] = g
  end
  return g
end

-- The source's answer for an item: true, false or nil (not known yet; the client is asked for the item once).
local function upgradeAnswer(view, source, itemID)
  local link = Compat.GetItemLink(itemID)
  if not link then
    view.requested = view.requested or {}
    if not view.requested[itemID] then
      view.requested[itemID] = true
      Compat.RequestItem(itemID)
    end
    return nil
  end
  return ns.Services.Upgrades:Ask(source, link)
end

-- The list for a profession page: rows, total, pending, tooHigh, source (nil: no upgrade addon).
function CraftViews.Upgrades(view, key)
  local Upgrades = ns.Services.Upgrades
  local source = Upgrades:Resolve(M().db.guide.upgrades)
  if not source then return {}, 0, 0, 0, nil end
  local line = lineOf(key)
  local data = M():RecipesFor(line)
  local set = ns.Services.Characters:KnownSet(line) or {}
  local entry = ns.Services.Player:GetProfession(key)
  local rank = entry and entry.rank or 1
  local Prices = ns.Services.Prices
  local priceOf = function(id) return (Prices:Cost(id, "cheapest")) end
  local known = {}
  for _, r in ipairs(data) do
    if set[r.spell] and r.item then
      known[#known + 1] = { spell = r.spell, item = r.item, reagents = r.reagents, source = r.source, price = r.price,
        learn = r.learn, difficulty = Logic.RecipeColor(rank, r.yellow, r.gray) }
    end
  end
  local candidates = Logic.UpgradeCandidates({ recipes = known, data = data, rank = rank,
    known = function(r) return set[r.spell] == true end, priceOf = priceOf, gear = isGear })
  local rows, total, pending, tooHigh = Logic.UpgradePlan(candidates,
    function(itemID) return upgradeAnswer(view, source, itemID) end, CraftViews.UPGRADE_ROWS, {
      pct = function(itemID) return Upgrades:ItemPercent(itemID) end,
      level = Compat.UnitLevel("player"), needs = function(itemID) return select(2, Compat.GetItemLevels(itemID)) end,
      onlyLevel = M().db.guide.onlyLevel == true,
    })
  return rows, total, pending, tooHigh, source
end

local function upgradesRelayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = CraftViews.WIDTH end
  view.area.child:SetWidth(width - Theme.space[2])
  local Upgrades = ns.Services.Upgrades
  local line = lineOf(view.key)
  view.line = line
  local rows, total, pending, tooHigh, source = CraftViews.Upgrades(view, view.key)
  view.source = source
  rowPool(view)
  local y = 0
  local inner = view.area.child:GetWidth()
  view.onlyLevel:SetShown(source ~= nil)
  local scales = source == "pawn" and Upgrades:PawnScales() or {}
  view.scale:SetShown(#scales > 0)
  if source then
    -- row 1: only what my level can wear (left), Pawn's scale (right)
    view.onlyLevel:Refresh()
    view.onlyLevel:ClearAllPoints()
    view.onlyLevel:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -(y + (Theme.size.control - view.onlyLevel:GetHeight()) / 2))
    if #scales > 0 then
      local options, names = { { value = Upgrades.PAWN_BEST, textKey = "UPGRADE_PAWN_BEST" } }, {}
      for _, sc in ipairs(scales) do
        options[#options + 1] = { value = sc.name, text = sc.label }
        names[#names + 1] = sc.name
      end
      local signature = table.concat(names, "\1")
      if signature ~= view.scaleSignature then
        view.scaleSignature = signature
        view.scale:SetOptions(options)
      end
      view.scale:Refresh()
      view.scale:ClearAllPoints()
      view.scale:SetPoint("TOPRIGHT", view.area.child, "TOPRIGHT", 0, -y)
      view.scale:SetWidth(math_min(260, math_max(160, inner / 3)))
    end
    y = y + Theme.size.control + Theme.space[3]
    -- row 2: what the list is, by whose word
    view.summary:SetWidth(inner)
    view.summary:SetText(L:P("UPGRADES_SUMMARY", total, { source = Upgrades:Name(source) or "" }))
    view.summary:ClearAllPoints()
    view.summary:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
    view.summary:Show()
    y = y + Widgets.TextHeight(view.summary) + Theme.space[3]
  else
    view.summary:Hide()
  end
  local noteKey, args
  if not source then noteKey = "GUIDE_UPGRADES_NO_SOURCE"
  elseif #rows == 0 and pending > 0 then noteKey = "GUIDE_UPGRADES_WAIT"
  elseif #rows == 0 and tooHigh > 0 then noteKey, args = "UPGRADES_LEVEL_HIDDEN", { count = tooHigh }
  elseif #rows == 0 then noteKey = "GUIDE_UPGRADES_EMPTY" end
  y = showNote(view, view.note, y, noteKey, args)
  local name = source and Upgrades:Name(source) or nil
  for _, c in ipairs(rows) do
    local row = nextRow(view)
    local r = c.recipe
    local title, quality, icon = recipeTitle(r)
    row.icon.glyph:Hide()
    row.icon:SetIcon(icon)
    row.icon:SetUnusable(c.needs ~= nil) -- red, as the game draws what the character cannot wear yet
    row.title:SetText(title)
    Widgets.TextColor(row.title, "skill." .. (c.color or "trivial"))
    local caption
    if c.known then
      caption = c.cost and L:F("UPGRADES_CRAFT_COST", { cost = coin(c.cost) }) or L.GUIDE_NO_PRICE
    elseif (c.learnCost or 0) > 0 then
      caption = L:F("GUIDE_UPGRADE_LEARN", { value = coin(c.learnCost) })
    else
      caption = L.GUIDE_UPGRADE_LEARN_FREE
    end
    if c.needs then
      caption = caption .. L.LIST_SEPARATOR .. Theme.wrap("danger", L:F("UPGRADES_NEEDS_LEVEL", { level = c.needs }))
    end
    row.caption:SetText(caption)
    local percent, token = Upgrades.PercentLabel(c.pct)
    local mark = percent or Theme.iconMarkup("upgrade", "gear.up") -- no percentage: the upgrade arrow
    row.value:SetText(mark)
    Widgets.TextColor(row.value, token or "gear.up")
    local spell = r.spell
    if c.known then
      row.onClick = function() Queue:Add(spell, 1, line, title); Widgets.Flash(row, 0.3) end
    end
    local up = c
    row.tip = function()
      local lines = Professions.Guide.UpgradeLines(up, name)
      if up.known then lines[#lines + 1] = { L.UPGRADES_CLICK_QUEUE, "text.secondary", true } end
      return lines
    end
    row.tipItem = c.item
    y = placeRow(view, row, y)
  end
  if source and #rows > 0 and total > #rows then
    view.more:SetText(L:P("GUIDE_UPGRADES_MORE", total - #rows))
    view.more:ClearAllPoints()
    view.more:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -(y + Theme.space[2]))
    view.more:Show()
    y = y + Theme.space[2] + Widgets.TextHeight(view.more)
  else
    view.more:Hide()
  end
  hideRest(view)
  view.area:SetContentHeight(y + Theme.space[4])
  -- the source could not tell for some items yet: ask again a moment later, a few times
  if pending > 0 and (view.retries or 0) < CraftViews.UPGRADE_RETRIES then
    view.retries = (view.retries or 0) + 1
    C_Timer.After(1, function() if view:IsVisible() and view.key then view:Schedule() end end)
  elseif pending == 0 then
    view.retries = 0
  end
end

local function createUpgrades(parent, key)
  local view = newView(parent)
  view.key = key
  view.summary = fontString(view.area.child, "body", "text.secondary", true)
  view.more = fontString(view.area.child, "caption", "text.muted")
  view.onlyLevel = UI.Toggle:Create(view.area.child, { labelKey = "GUIDE_UPGRADES_ONLY_LEVEL",
    get = function() return M().db.guide.onlyLevel == true end,
    set = function(on) ns.DB:Set(M().PATH .. "guide.onlyLevel", on) end })
  -- Pawn's scale, the same setting as Missing recipes' and the guide's (Services/Upgrades:PawnScale)
  view.scale = UI.Dropdown:Create(view.area.child, {
    options = { { value = ns.Services.Upgrades.PAWN_BEST, textKey = "UPGRADE_PAWN_BEST" } },
    get = function() return ns.Services.Upgrades:PawnScale() end,
    set = function(v) ns.Services.Upgrades:SetPawnScale(v) end })
  view.scale:Hide()
  view.note = newNote(view)
  -- what the character wears, its level or what it can wear changed, or the source's answers may have: ask again
  view.OnListen = function(self, owner)
    local function again()
      ns.Services.Upgrades:Forget()
      self.retries = 0
      if self:IsVisible() and self.key then self:Schedule() end
    end
    for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "LEARNED_SPELL_IN_SKILL_LINE" }) do
      ns.Events:On(e, again, owner)
    end
    ns.Bus:Listen(ns.Services.Upgrades.MESSAGE, again, owner)
  end
  view.Relayout = upgradesRelayout
  view.Schedule = schedule
  return view
end

---------------------------------------------------------------------------
-- Queue
---------------------------------------------------------------------------

-- Queue rows. Each is in a group (the smelting first, then this profession's crafts) and dragged to another place in
-- it: a thin accent line shows where it lands, the list scrolls while the row is held at its top or bottom edge.
-- The count is typed in the row's box (the profession window's own count box stops at what the bags can make now),
-- ✕ takes the row out. Nothing is laid out again while a row is dragged; once it is dropped, the list is.
CraftViews.DRAG_SCROLL = 320 -- px a second

-- The cursor from the top of the list (the scroll child), or nil. view.CursorY replaces it in tests.
local function cursorY(view)
  if view.CursorY then return view:CursorY() end
  local _, y = Compat.GetCursorPosition()
  local child = view.area.child
  local top = child:GetTop()
  if not (y and top) then return nil end
  local scale = (child:GetEffectiveScale() or 1) / ((UIParent and UIParent:GetEffectiveScale()) or 1)
  if not scale or scale <= 0 then scale = 1 end
  return top - y / scale
end

-- Where the dragged row would land now: gap (rows above the drop line), to (its new place), or nil.
function CraftViews.QueueDropTarget(view, row)
  local y = cursorY(view)
  local rows = row.drag and view.groups[row.drag.group]
  if not (y and rows) then return nil end
  local middles = {}
  for k, r in ipairs(rows) do middles[k] = r.top + ROW / 2 end
  return Logic.QueueDropPlace(middles, row.drag.pos, y)
end

local function edgeScroll(view, elapsed)
  local _, y = Compat.GetCursorPosition()
  local area = view.area
  local top, bottom = area:GetTop(), area:GetBottom()
  if not (y and top and bottom) then return end
  local scale = (area:GetEffectiveScale() or 1) / ((UIParent and UIParent:GetEffectiveScale()) or 1)
  if not scale or scale <= 0 then scale = 1 end
  y = y / scale
  local edge, step = ROW / 2, CraftViews.DRAG_SCROLL * (elapsed or 0)
  if y > top - edge then area:ScrollBy(-step) elseif y < bottom + edge then area:ScrollBy(step) end
end

local function dragTrack(view, elapsed)
  local row = view.dragging
  if not row then return end
  edgeScroll(view, elapsed)
  local gap, to = CraftViews.QueueDropTarget(view, row)
  local rows = view.groups[row.drag.group]
  local line = view.dropLine
  if not gap or to == row.drag.pos then
    line:Hide()
    return
  end
  local y = gap < #rows and rows[gap + 1].top - 2 or rows[#rows].top + ROW
  line:ClearAllPoints()
  line:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  line:SetPoint("RIGHT", view.area.child, "RIGHT", 0, 0)
  line:Show()
end

local function dragStart(row)
  local view = row.view
  if not row.drag or view.dragging then return end
  view.dragging = row
  row:SetAlpha(Theme.alpha.disabled)
  UI.Tooltip:HideFor(row)
  view:SetScript("OnUpdate", function(_, elapsed) Util.SafeCallAs("professions:queue:drag", dragTrack, view, elapsed) end)
end

-- Ends a drag: drop = true moves the row where the line is.
local function dragEnd(view, drop)
  local row = view.dragging
  if not row then return end
  local gap, to
  if drop then gap, to = CraftViews.QueueDropTarget(view, row) end
  view.dragging = nil
  view:SetScript("OnUpdate", nil)
  view.dropLine:Hide()
  row:SetAlpha(1)
  local moved = to ~= nil and to ~= row.drag.pos and Queue:Move(row.drag.line, row.drag.pos, to)
  if view.dirty and not moved then -- something changed while dragging (a moved row lays the list out anyway)
    view.dirty = nil
    view:Schedule()
  end
end

local function dragStop(row)
  if row.view.dragging == row then dragEnd(row.view, true) end
end

-- The row's count box (UI.NumberBox), made on first use: a typed number becomes the row's count.
local function countBox(row)
  if row.count then return row.count end
  row.count = UI.NumberBox:Create(row, { min = 1, max = 9999, tooltipKey = "QUEUE_COUNT_TIP", onChange = function(n)
    if row.queueIndex then Queue:SetCount(row.queueIndex, n) end
  end })
  if row.area then row.area:Wheel(row.count.edit) end
  return row.count
end

-- Binds a pooled row to a queue entry: it = { index, entry }, pos its place in its group (Queue:Move's line), name
-- and quality for its tooltip, item what it makes.
local function bindQueueRow(view, row, it, group, pos, line, name, quality, item)
  row.view = view
  row.drag = { group = group, pos = pos, line = line }
  row.queueIndex, row.queueCount = it.index, it.entry.count
  row.tip = function() return nameTip(name, quality, { row.caption:GetText(), "text.secondary", true },
    { L.QUEUE_DRAG_TIP, "text.muted", true }) end
  row.tipItem = item
  if not row.dragReady then
    row.dragReady = true
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", function(r) Util.SafeCallAs("professions:queue:drag", dragStart, r) end)
    row:SetScript("OnDragStop", function(r) Util.SafeCallAs("professions:queue:drop", dragStop, r) end)
  end
  if not row.remove then
    row.remove = UI.IconButton:Create(row, { icon = "close", tooltipKey = "QUEUE_REMOVE", onClick = function()
      if row.queueIndex then Queue:Remove(row.queueIndex) end
    end })
    row.remove:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
    if row.area then row.area:Wheel(row.remove) end
  end
  row.remove:Show()
  local box = countBox(row)
  box:ClearAllPoints()
  box:SetPoint("RIGHT", row.remove, "LEFT", -Theme.space[2], 0)
  box:SetValue(it.entry.count)
  box:Show()
  row.value:SetText("")
  row.value:ClearAllPoints()
  row.value:SetPoint("RIGHT", box, "LEFT", -Theme.space[3], 0)
  local groups = view.groups
  groups[group] = groups[group] or {}
  groups[group][pos] = row
end

-- Every reagent a line's queue needs (Logic.ShoppingList, covered): what the bags and the bank hold, what is missing.
-- What the queued crafts make counts as had (a queued Bolt of Linen Cloth covers the gloves' bolt).
-- entries: the line's queue entries; bySpell: spell -> recipe.
local function queueShopping(entries, bySpell)
  local produced = {}
  for _, e in ipairs(entries) do
    local recipe = bySpell[e.spell]
    if recipe and recipe.item then
      produced[recipe.item] = (produced[recipe.item] or 0) + (tonumber(e.count) or 0) * (recipe.made or 1)
    end
  end
  local function have(id) return Compat.GetItemCountAll(id) + (produced[id] or 0) end
  return cover(Logic.ShoppingList(Logic.QueueReagents(entries, function(spell) return bySpell[spell] end), have), have)
end

-- The same for a line's queue as it is now (AuctionatorQueue.lua): the list, or nil with nothing queued.
function CraftViews.QueueShopping(line)
  local entries = {}
  for _, it in ipairs(Queue:List(line)) do entries[#entries + 1] = it.entry end
  if #entries == 0 then return nil end
  local bySpell = {}
  for _, r in ipairs(M():RecipesFor(line)) do bySpell[r.spell] = r end
  return queueShopping(entries, bySpell)
end

local function queueRelayout(view)
  if view.dragging then -- the rows stay as they are under the dragged one; laid out once it is dropped
    view.dirty = true
    return
  end
  view.dirty = nil
  view.groups = { smelt = {}, plain = {} }
  local width = view:GetWidth() or 0
  if width <= 0 then width = CraftViews.WIDTH end
  view.area.child:SetWidth(width - Theme.space[2])
  local line = lineOf(view.key)
  view.line = line
  local entries = Queue:List(line)
  local bySpell = {}
  for _, r in ipairs(M():RecipesFor(line)) do bySpell[r.spell] = r end
  rowPool(view)
  local y = 0
  local nextEntry = entries[1] and entries[1].entry
  local open = windowOn(line)
  view.craft.stop = nextEntry ~= nil and Queue:IsCrafting(nextEntry.spell)
  if view.craft.stop then
    view.craft:SetTextKey("CRAFT_STOP")
  elseif nextEntry then
    view.craft:SetTextKey(Queue.Picks(line) and "QUEUE_PICK_NEXT" or "QUEUE_CRAFT_NEXT",
      { name = nextEntry.name or "?", n = nextEntry.count })
  else
    view.craft:SetTextKey("QUEUE_CRAFT")
  end
  view.craft:SetEnabled(view.craft.stop or (nextEntry ~= nil and open and not Queue:IsCrafting()))
  view.craft:ClearAllPoints()
  view.craft:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
  view.clear:ClearAllPoints()
  view.clear:SetPoint("TOPRIGHT", view.area.child, "TOPRIGHT", 0, -y)
  view.clear:SetShown(#entries > 0 or (line ~= MINING and Queue:Count(MINING) > 0))
  y = y + Theme.size.control + Theme.space[3]
  y = showNote(view, view.note, y, (#entries > 0 and not open) and "QUEUE_OPEN_WINDOW" or nil,
    { profession = L:Term("PROF_" .. view.key) })
  -- the smelting queued for this profession's bars: done first, in the smelting window (Mining's line)
  local smelting = line ~= MINING and Queue:List(MINING) or {}
  if #entries == 0 and #smelting == 0 then
    view.empty:Show()
    view.empty:ClearAllPoints()
    view.empty:SetPoint("TOP", view.area.child, "TOP", 0, -(y + Theme.space[6]))
    y = y + Theme.space[6] + view.empty:GetHeight()
  else
    view.empty:Hide()
  end
  if #smelting > 0 then
    y = y + Theme.space[2]
    view.smeltTitle:SetText(Util.Upper(L.QUEUE_SMELTING_FIRST))
    view.smeltTitle:ClearAllPoints()
    view.smeltTitle:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", Theme.space[2], -y)
    view.smeltTitle:Show()
    y = y + Widgets.TextHeight(view.smeltTitle) + Theme.space[2]
  else
    view.smeltTitle:Hide()
  end
  for pos, it in ipairs(smelting) do
    local e = it.entry
    local row = nextRow(view)
    local name, quality, icon
    if e.item then name, quality, icon = itemName(e.item) end
    row.icon.glyph:Hide()
    row.icon:SetIcon(icon or Compat.GetSpellIcon(e.spell))
    row.title:SetText(name or e.name or "?")
    Widgets.TextColor(row.title, quality and ("quality." .. quality) or "text.primary")
    row.caption:SetText(L.QUEUE_SMELTING_WHERE)
    bindQueueRow(view, row, it, "smelt", pos, MINING, name or e.name, quality, e.item)
    y = placeRow(view, row, y)
  end
  local plain = {}
  for pos, it in ipairs(entries) do
    local e = it.entry
    plain[#plain + 1] = e
    local row = nextRow(view)
    local recipe = bySpell[e.spell]
    local name, quality, icon
    if recipe then name, quality, icon = recipeTitle(recipe) end
    row.icon.glyph:Hide()
    row.icon:SetIcon(icon or Compat.GetSpellIcon(e.spell))
    row.title:SetText(name or e.name or "?")
    Widgets.TextColor(row.title, quality and ("quality." .. quality) or "text.primary")
    row.caption:SetText(recipe and reagentLine(recipe, e.count) or "")
    bindQueueRow(view, row, it, "plain", pos, line, name or e.name, quality, recipe and recipe.item)
    y = placeRow(view, row, y)
  end
  local list = queueShopping(plain, bySpell)
  view.list = list
  view.reagents:SetShown(#list > 0)
  view.send:SetShown(#list > 0 and auctionatorList() ~= nil and #CraftViews.AuctionNeeds(list) > 0)
  if #list > 0 then
    local estimates = {}
    local cost, missing = missingCost(list, costFn(db().mode, estimates))
    local estimated = next(estimates) ~= nil
    y = y + Theme.space[3]
    view.reagents:SetText(L:F(estimated and "QUEUE_REAGENTS_ESTIMATE" or "QUEUE_REAGENTS",
      { n = #list, missing = missing, cost = coin(cost) }))
    view.reagents:ClearAllPoints()
    view.reagents:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -(y + 6))
    view.send:ClearAllPoints()
    view.send:SetPoint("TOPRIGHT", view.area.child, "TOPRIGHT", 0, -y)
    view.reagents:SetPoint("RIGHT", view.area.child, "RIGHT", -(view.send:IsShown() and view.send:GetWidth() + Theme.space[3] or 0), 0)
    y = y + Theme.size.control + Theme.space[2]
    -- one click queues every smelt the list counts on, the ore's first (not on its own: the bags change)
    local smelts = list.smelts or {}
    view.smelt:SetShown(#smelts > 0 and line ~= MINING)
    if view.smelt:IsShown() then
      local queued = #smelting > 0
      if queued then view.smelt:SetTextKey("QUEUE_SMELTING_QUEUED") else view.smelt:SetTextKey("QUEUE_SMELTING", { n = #smelts }) end
      view.smelt:SetEnabled(not queued)
      view.smelts = smelts
      view.smelt:ClearAllPoints()
      view.smelt:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
      y = y + Theme.size.control + Theme.space[2]
    end
    -- one click queues the crafts the list makes itself, ahead of what needs them (Logic.MakeCover)
    local makes = list.makes or {}
    view.make:SetShown(#makes > 0)
    if view.make:IsShown() then
      view.makes = makes
      view.make:SetTextKey("QUEUE_MAKE", { n = #makes })
      view.make:ClearAllPoints()
      view.make:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
      y = y + Theme.size.control + Theme.space[2]
    end
    y = reagentRows(view, list, y)
  else
    view.smelt:Hide()
    view.make:Hide()
  end
  hideRest(view)
  view.area:SetContentHeight(y + Theme.space[4])
end

-- Queues the crafts a list makes itself (list.makes, the deepest first), each at the top of its profession's queue so
-- it is crafted before what needs it; a craft already queued gets the casts added, not a second row.
function CraftViews.QueueMakes(makes)
  for i = #makes, 1, -1 do
    local m = makes[i]
    local name = itemName(m.itemID)
    local before = Queue:Count(m.line)
    local e = Queue:Add(m.spell, m.casts, m.line, name)
    if e then e.item = m.itemID end
    local after = Queue:Count(m.line)
    if after > before then Queue:Move(m.line, after, 1) end -- a new row: to the top
  end
end

local function createQueue(parent, key)
  local view = newView(parent)
  view.key = key
  view.craft = UI.Button:Create(view.area.child, { variant = "primary", textKey = "QUEUE_CRAFT", onClick = function()
    if view.craft.stop then
      local ok, why = Queue:Stop()
      if not ok then Util.Print(L:F("CRAFT_STOP_FAILED", { reason = tostring(why) })) end
      return
    end
    local ok, why = Queue:CraftNext(view.line)
    if not ok and why ~= "empty" then Util.Print(L:F("QUEUE_FAILED", { reason = tostring(why) })) end
  end })
  view.clear = UI.Button:Create(view.area.child, { variant = "ghost", textKey = "QUEUE_CLEAR",
    onClick = function()
      Queue:Clear(view.line)
      if view.line ~= MINING then Queue:Clear(MINING) end -- the smelting queued from here goes too
    end })
  view.note = newNote(view)
  view.empty = UI.EmptyState:Create(view.area.child, { variant = "neutral", icon = "hammer",
    titleKey = "QUEUE_EMPTY_TITLE", bodyKey = "QUEUE_EMPTY_BODY" })
  view.reagents = fontString(view.area.child, "body", "text.secondary")
  view.smeltTitle = fontString(view.area.child, "overline", "text.muted")
  view.smelt = UI.Button:Create(view.area.child, { variant = "secondary", textKey = "QUEUE_SMELTING", onClick = function()
    local can = CraftViews.Smeltable()
    for _, s in ipairs(view.smelts or {}) do
      local recipe = can[s.itemID]
      if recipe and recipe.spell then
        local e = Queue:Add(recipe.spell, s.casts, MINING, (itemName(s.itemID)))
        e.item = s.itemID
      end
    end
    Widgets.Flash(view.smelt, 0.4)
  end })
  view.make = UI.Button:Create(view.area.child, { variant = "secondary", textKey = "QUEUE_MAKE", onClick = function()
    CraftViews.QueueMakes(view.makes or {})
    Widgets.Flash(view.make, 0.4)
  end })
  view.send = UI.Button:Create(view.area.child, { variant = "secondary", textKey = "SHOP_SEND", onClick = function()
    -- its own list, apart from the one CraftBuddy keeps for the queue (AuctionatorQueue.lua; user request 2026-12-04:
    -- "a separate list, so the queue list shows too")
    local h, m = Compat.GetLocalTime()
    local name = L:F("QUEUE_SENT_NAME", { profession = L:Term("PROF_" .. view.key),
      time = h and ("%02d:%02d"):format(h, m or 0) or "" })
    if CraftViews.SendToAuctionator(name, view.list or {}) then
      Util.Print(L:F("SHOP_SENT", { name = name }))
    end
  end })
  view.dropLine = view.area.child:CreateTexture(nil, "OVERLAY")
  view.dropLine:SetColorTexture(1, 1, 1, 1)
  Widgets.Paint(view.dropLine, "accent")
  view.dropLine:SetHeight(2)
  view.dropLine:Hide()
  view.CancelDrag = function(self) dragEnd(self, false) end
  view.Relayout = queueRelayout
  view.Schedule = schedule
  return view
end

---------------------------------------------------------------------------
-- Registration: the crafting professions' tabs
---------------------------------------------------------------------------

local function register(id, create, events)
  ProfPage:RegisterView(id, {
    create = function(parent, key) return create(parent, key) end,
    onShow = function(view)
      listenWhileShown(view, events)
      if view.OnListen then view:OnListen(view.listenOwner) end
      view:Relayout()
    end,
    onHide = function(view)
      stopListening(view)
      if view.CancelDrag then view:CancelDrag() end
    end,
  })
end

register("guide", createGuide, { "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "BAG_UPDATE_DELAYED", "ITEM_DATA_LOAD_RESULT" })
register("shopping", createShopping, { "BAG_UPDATE_DELAYED", "ITEM_DATA_LOAD_RESULT" })
register("profit", createProfit, { "ITEM_DATA_LOAD_RESULT" })
register("upgrades", createUpgrades, { "ITEM_DATA_LOAD_RESULT" })
register("queue", createQueue, { "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "BAG_UPDATE_DELAYED", "ITEM_DATA_LOAD_RESULT" })

ProfPage.CRAFT_TABS[1] = { id = "guide", labelKey = "PROFPAGE_TAB_GUIDE", view = "guide" }
ProfPage:AddTab("craft", { id = "shopping", labelKey = "PROFPAGE_TAB_SHOPPING", view = "shopping" }, "guide")
ProfPage:AddTab("craft", { id = "profit", labelKey = "PROFPAGE_TAB_PROFIT", view = "profit" }, "shopping")
ProfPage:AddTab("craft", { id = "queue", labelKey = "PROFPAGE_TAB_QUEUE", view = "queue" }, "profit")

-- Upgrades: only the professions that make gear (Missing.GEAR_PROFESSIONS), beside Profit (ProfPage.LAYOUT).
CraftViews.GEAR_PROFESSIONS = { "BLACKSMITHING", "LEATHERWORKING", "TAILORING", "ENGINEERING" }
for _, key in ipairs(CraftViews.GEAR_PROFESSIONS) do
  ProfPage.EXTRA[key] = ProfPage.EXTRA[key] or {}
  table.insert(ProfPage.EXTRA[key], { id = "upgrades", labelKey = "PROFPAGE_TAB_UPGRADES", view = "upgrades" })
end
