-- Guides without recipes (docs/26 §10.2, §12.1): where to gather for Mining, Herbalism and Skinning (Data/Guides/
-- Gathering: skill ranges, what you gather, the zones of your side, a waypoint to each); Lockpicking (the cap is five
-- times your level, which lockboxes you can open); Camping on the Cooking page (the campfire kit). Pages in
-- CraftBuddy's own window: they listen only while shown.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, type, tostring, math_max = ipairs, type, tostring, math.max

local Professions = ns.Modules.Professions
local ProfPage = Professions.ProfPage

local GatherGuide = {}
Professions.GatherGuide = GatherGuide
local ROW = 40

-- The step a skill is on (pure): the first whose range holds it, else the last.
function GatherGuide.StepAt(steps, skill)
  skill = skill or 1
  for i, s in ipairs(steps or {}) do
    if skill < s.to then return i end
  end
  return steps and #steps or nil
end

-- What a rogue can open (pure): { { itemID, skill, open } } and the cap now.
function GatherGuide.Lockboxes(boxes, skill, level)
  local cap = (tonumber(level) or 1) * ns.Data.Guides.LOCKPICK_PER_LEVEL
  local out = {}
  for _, b in ipairs(boxes) do out[#out + 1] = { itemID = b.itemID, skill = b.skill, open = (skill or 0) >= b.skill } end
  return out, cap
end

local function fontString(parent, token, color, wrap)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(wrap == true)
  Widgets.TextColor(fs, color)
  return fs
end

local function itemText(ids)
  local names = {}
  for _, id in ipairs(ids) do
    local name = Compat.GetItemDisplay(id)
    if not name then Compat.RequestItem(id) end
    names[#names + 1] = name or ("#" .. id)
  end
  return table.concat(names, L.LIST_SEPARATOR)
end

local function newView(parent, key)
  local view = CreateFrame("Frame", nil, parent)
  view.key = key
  view.area = UI.ScrollArea:Create(view)
  view.area:SetAllPoints(view)
  view.blocks = {}
  view:SetScript("OnSizeChanged", function() view:Relayout() end)
  Widgets.FollowLanguage(view)
  return view
end

-- A block: a card with a title, a caption and up to four buttons (zones).
local function block(view, i)
  local b = view.blocks[i]
  if b then return b end
  b = CreateFrame("Frame", nil, view.area.child)
  Widgets.Surface(b, "card")
  b.title = fontString(b, "heading", "text.primary")
  b.title:SetPoint("TOPLEFT", b, "TOPLEFT", Theme.space[4], -Theme.space[3])
  b.range = fontString(b, "numeric", "text.secondary")
  b.range:SetJustifyH("RIGHT")
  b.range:SetPoint("TOPRIGHT", b, "TOPRIGHT", -Theme.space[4], -Theme.space[3])
  b.title:SetPoint("RIGHT", b.range, "LEFT", -Theme.space[3], 0)
  b.caption = fontString(b, "caption", "text.secondary", true)
  b.caption:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3) -- its width: gatherRelayout
  b.buttons = {}
  view.area:Wheel(b)
  view.blocks[i] = b
  return b
end

local function zoneButton(b, j)
  local btn = b.buttons[j]
  if btn then return btn end
  btn = UI.Button:Create(b, { variant = "ghost", text = "", onClick = function()
    if btn.map then ns.Services.Waypoints:Set({ m = btn.map, x = 0.5, y = 0.5 }, btn.zone) end
  end })
  b.buttons[j] = btn
  return btn
end

---------------------------------------------------------------------------
-- Where to gather
---------------------------------------------------------------------------

local function gatherRelayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = 560 end
  local inner = width - Theme.space[2]
  view.area.child:SetWidth(inner)
  local steps = ns.Data.Guides.Gathering[view.key] or {}
  local entry = ns.Services.Player:GetProfession(view.key)
  local skill = entry and entry.rank or 1
  local now = GatherGuide.StepAt(steps, skill)
  local side = ns.Services.Player:GetFactionCode() or "A"
  view.now = now
  local y = 0
  view.intro:SetWidth(inner)
  view.intro:ClearAllPoints()
  view.intro:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, 0)
  y = Widgets.TextHeight(view.intro) + Theme.space[3]
  for i, s in ipairs(steps) do
    local b = block(view, i)
    local current = i == now
    local done = skill >= s.to
    Widgets.SetSurface(b, current and "bg.raised" or "bg.window", current and "accent.rim" or "border.subtle")
    b.title:SetText(itemText(s.items))
    Widgets.TextColor(b.title, done and "text.muted" or "text.primary")
    b.range:SetText(L:F("GUIDE_RANGE", { from = s.from, to = s.to }))
    b.caption:SetText(current and L.GATHER_NOW or (done and L.GATHER_DONE or ""))
    b.caption:SetWidth(math_max(60, inner - 2 * Theme.space[4]))
    local h = Theme.space[3] + Widgets.TextHeight(b.title) + 3 + Widgets.TextHeight(b.caption) + Theme.space[2]
    local zones = (s.zones[side] or s.zones.A or {})
    local x = Theme.space[4] - Theme.space[2]
    for j, map in ipairs(zones) do
      local btn = zoneButton(b, j)
      btn.map, btn.zone = map, Compat.GetMapName(map) or ("#" .. map)
      btn:SetLabel(btn.zone)
      btn:ClearAllPoints()
      if x + btn:GetWidth() > inner - Theme.space[4] then
        x = Theme.space[4] - Theme.space[2]
        h = h + Theme.size.control
      end
      btn:SetPoint("TOPLEFT", b, "TOPLEFT", x, -h)
      btn:SetShown(not done)
      x = x + btn:GetWidth() + Theme.space[1]
    end
    for j = #zones + 1, #b.buttons do b.buttons[j]:Hide() end
    if not done then h = h + Theme.size.control end
    h = h + Theme.space[3]
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
    b:SetWidth(inner)
    b:SetHeight(h)
    b:Show()
    y = y + h + Theme.space[2]
  end
  for i = #steps + 1, #view.blocks do view.blocks[i]:Hide() end
  view.area:SetContentHeight(y + Theme.space[4])
end

local function createGather(parent, key)
  local view = newView(parent, key)
  view.intro = fontString(view.area.child, "body", "text.secondary", true)
  UI.Text.Set(view.intro, "GATHER_INTRO")
  view.Relayout = gatherRelayout
  return view
end

---------------------------------------------------------------------------
-- Lockpicking
---------------------------------------------------------------------------

local function lockRelayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = 560 end
  local inner = width - Theme.space[2]
  view.area.child:SetWidth(inner)
  local entry = ns.Services.Player:GetProfession("LOCKPICKING")
  local skill = entry and entry.rank or 0
  local level = ns.Services.Player:GetLevel() or 1
  local boxes, cap = GatherGuide.Lockboxes(ns.Data.Guides.Lockboxes, skill, level)
  view.intro:SetWidth(inner)
  UI.Text.Set(view.intro, "LOCK_INTRO", { cap = cap, level = level })
  view.intro:ClearAllPoints()
  view.intro:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, 0)
  local y = Widgets.TextHeight(view.intro) + Theme.space[3]
  view.rows = view.rows or {}
  for i, box in ipairs(boxes) do
    local r = view.rows[i]
    if not r then
      r = CreateFrame("Frame", nil, view.area.child)
      r:SetHeight(ROW)
      r.icon = Widgets.IconTile(r, 26)
      r.icon:SetPoint("LEFT", r, "LEFT", Theme.space[2], 0)
      r.name = fontString(r, "body", "text.primary")
      r.name:SetPoint("LEFT", r.icon, "RIGHT", Theme.space[3], 0)
      r.value = fontString(r, "numeric", "text.secondary")
      r.value:SetJustifyH("RIGHT")
      r.value:SetPoint("RIGHT", r, "RIGHT", -Theme.space[2], 0)
      view.area:Wheel(r)
      view.rows[i] = r
    end
    local name, quality, icon = Compat.GetItemDisplay(box.itemID)
    if not name then Compat.RequestItem(box.itemID) end
    r.icon:SetIcon(icon)
    r.name:SetText(name or ("#" .. box.itemID))
    Widgets.TextColor(r.name, box.open and "text.primary" or "text.muted")
    r.value:SetText(box.open and L.LOCK_CAN or L:F("LOCK_NEEDS", { skill = box.skill }))
    Widgets.TextColor(r.value, box.open and "success" or "text.secondary")
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
    r:SetPoint("RIGHT", view.area.child, "RIGHT", 0, 0)
    r:Show()
    y = y + ROW + 2
  end
  view.tip:SetWidth(inner)
  view.tip:ClearAllPoints()
  view.tip:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -(y + Theme.space[2]))
  y = y + Theme.space[2] + Widgets.TextHeight(view.tip)
  view.area:SetContentHeight(y + Theme.space[4])
end

local function createLock(parent, key)
  local view = newView(parent, key)
  view.intro = fontString(view.area.child, "body", "text.secondary", true)
  view.tip = fontString(view.area.child, "caption", "text.muted", true)
  UI.Text.Set(view.tip, "LOCK_TIP")
  view.Relayout = lockRelayout
  return view
end

---------------------------------------------------------------------------
-- Camping (on the Cooking page)
---------------------------------------------------------------------------

local function campRelayout(view)
  local width = view:GetWidth() or 0
  if width <= 0 then width = 560 end
  local inner = width - Theme.space[2]
  view.area.child:SetWidth(inner)
  local y = 0
  for _, fs in ipairs(view.lines) do
    fs:SetWidth(inner)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", view.area.child, "TOPLEFT", 0, -y)
    y = y + Widgets.TextHeight(fs) + Theme.space[3]
  end
  local wood = Compat.GetItemCount(ns.Data.Guides.SIMPLE_WOOD)
  UI.Text.Set(view.wood, "CAMP_WOOD", { n = wood })
  Widgets.TextColor(view.wood, wood > 0 and "success" or "warning")
  view.area:SetContentHeight(y + Theme.space[4])
end

local function createCamp(parent, key)
  local view = newView(parent, key)
  view.lines = {}
  for i, k in ipairs({ "CAMP_WHAT", "CAMP_KIT", "CAMP_FIRE", "CAMP_STATIONS" }) do
    local fs = fontString(view.area.child, i == 1 and "body" or "caption", i == 1 and "text.primary" or "text.secondary", true)
    UI.Text.Set(fs, k)
    view.lines[#view.lines + 1] = fs
  end
  view.wood = fontString(view.area.child, "body", "success", true)
  view.lines[#view.lines + 1] = view.wood
  view.Relayout = campRelayout
  return view
end

---------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------

local function register(id, create, events)
  local owner = "Professions.GatherGuide." .. id
  ProfPage:RegisterView(id, {
    create = create,
    onShow = function(view)
      local again = function() Util.SafeCall(view.Relayout, view) end
      ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", again, owner)
      for _, e in ipairs(events or {}) do ns.Events:On(e, again, owner) end
      view:Relayout()
    end,
    onHide = function() ns.Bus:UnlistenAll(owner); ns.Events:OffAll(owner) end,
  })
end

register("gather", createGather, { "ITEM_DATA_LOAD_RESULT" })
register("lockpicking", createLock, { "ITEM_DATA_LOAD_RESULT" })
register("camping", createCamp, { "BAG_UPDATE_DELAYED" })

for _, key in ipairs({ "MINING", "HERBALISM", "SKINNING" }) do
  table.insert(ProfPage.TABS[key], 1, { id = "gather", labelKey = "PROFPAGE_TAB_GUIDE", view = "gather" })
end
ProfPage.TABS.LOCKPICKING = { { id = "lockpicking", labelKey = "PROFPAGE_TAB_GUIDE", view = "lockpicking" } }
ProfPage.TABS.COOKING = {}
for i, tab in ipairs(ProfPage.CRAFT_TABS) do ProfPage.TABS.COOKING[i] = tab end
ProfPage.TABS.COOKING[#ProfPage.TABS.COOKING + 1] = { id = "camping", labelKey = "PROFPAGE_TAB_CAMPING", view = "camping" }
