-- Gathering route on the minimap (docs/26 §12.2), switch professions.minimapRoute, off by default: the nodes node
-- memory remembered on this map (Professions.Nodes, for the gathering professions the character has) as small dots in
-- their profession's colour, joined by a thin, half-clear loop (Logic.NodeRoute: nearest neighbour + 2-opt, worked out
-- when the nodes or the map change, not per frame). Its own unnamed layer on the Minimap (as MinimapPins); the
-- Minimap's size, shape and place are only read. It moves at most 15 times a second while the position changes, and
-- not at all while the switch is off.
local ADDON_NAME, ns = ...

local Theme, Compat, Util, Widgets = ns.UI.Theme, ns.Compat, ns.Util, ns.UI.Widgets
local ipairs, pairs = ipairs, pairs

local MinimapTrail = {}
ns.UI.MinimapTrail = MinimapTrail

MinimapTrail.INTERVAL = 1 / 15
MinimapTrail.DOT = 6
MinimapTrail.LINE = 2
MinimapTrail.LINE_ALPHA = 0.45
MinimapTrail.MAX_NODES = 80 -- the nearest ones; a longer loop would not fit a minimap anyway
local OWNER = "UI.MinimapTrail"

local layer, driver
local dots, lines = {}, {}
local points, order, mapID -- the route: world points, the loop
local since = 0

local function wanted()
  local m = ns.ModuleManager:Get("Professions")
  return m and m.enabled and m.db.minimapRoute and m.db.minimapRoute.enabled == true and Minimap ~= nil
    and not ns.Integrations:IsSafeMode()
end

local KINDS = { mining = "MINING", herbalism = "HERBALISM" }

-- The route for a map: the remembered nodes of the player's gathering professions, nearest MAX_NODES.
function MinimapTrail:Build(uiMapID, px, py)
  points, order, mapID = {}, {}, uiMapID
  local all = ns.DB:Get("nodes") or {}
  local list = {}
  for _, n in ipairs(all[uiMapID] or {}) do
    local key = KINDS[n.kind]
    if key and ns.Services.Player:GetProfession(key) then list[#list + 1] = n end
  end
  table.sort(list, function(a, b)
    local da = (a.x - px) ^ 2 + (a.y - py) ^ 2
    local db = (b.x - px) ^ 2 + (b.y - py) ^ 2
    return da < db
  end)
  for i = 1, math.min(#list, MinimapTrail.MAX_NODES) do
    local n = list[i]
    local c, wx, wy = ns.Services.Geo:ToWorld(uiMapID, n.x, n.y)
    if c then points[#points + 1] = { x = wx, y = wy, c = c, kind = n.kind } end
  end
  order = ns.Modules.Professions.Logic.NodeRoute(points)
  return #points
end

local function dot(i)
  local t = dots[i]
  if t then return t end
  t = layer:CreateTexture(nil, "OVERLAY")
  t:SetTexture(Theme.texture("pin"))
  t:SetSize(MinimapTrail.DOT, MinimapTrail.DOT)
  dots[i] = t
  return t
end

local function line(i)
  local l = lines[i]
  if l then return l end
  l = layer:CreateLine(nil, "ARTWORK")
  l:SetThickness(MinimapTrail.LINE)
  l:SetColorTexture(1, 1, 1, 1)
  lines[i] = l
  return l
end

local function hideAll()
  for _, t in pairs(dots) do t:Hide() end
  for _, l in pairs(lines) do l:Hide() end
end

function MinimapTrail:Update()
  local pos = ns.Services.Position:Get()
  if not (pos and pos.live and pos.wx and pos.uiMapID) then return hideAll() end
  if pos.uiMapID ~= mapID then self:Build(pos.uiMapID, pos.x or 0.5, pos.y or 0.5) end
  local Geo = ns.Services.Geo.Pure
  local radius = Compat.GetMinimapRadius()
  local half = (Minimap:GetWidth() or 0) / 2
  if not radius or half <= 0 then return hideAll() end
  local rotate = Compat.GetCVar("rotateMinimap") == "1"
  local facing = rotate and Compat.GetPlayerFacing() or nil
  local shape = Compat.GetMinimapShape()
  local placed = {}
  for i, p in ipairs(points) do
    if p.c == pos.continentID then
      local x, y = Geo.MinimapOffset(pos.wx, pos.wy, p.x, p.y, radius, half, rotate, facing)
      local _, _, onEdge = Geo.ClampToEdge(x, y, half, shape)
      if not onEdge then placed[i] = { x = x, y = y } end
    end
    local t = dot(i)
    if placed[i] then
      t:ClearAllPoints()
      t:SetPoint("CENTER", layer, "CENTER", placed[i].x, placed[i].y)
      Widgets.Paint(t, p.kind == "mining" and "prof.MINING" or "prof.HERBALISM")
      t:Show()
    else
      t:Hide()
    end
  end
  for i = #points + 1, #dots do dots[i]:Hide() end
  local n = #order
  for i = 1, n do
    local a, b = placed[order[i]], placed[order[i % n + 1]]
    local l = line(i)
    if a and b and n > 1 then
      l:SetStartPoint("CENTER", layer, a.x, a.y)
      l:SetEndPoint("CENTER", layer, b.x, b.y)
      Widgets.Paint(l, "accent", MinimapTrail.LINE_ALPHA)
      l:Show()
    else
      l:Hide()
    end
  end
  for i = n + 1, #lines do lines[i]:Hide() end
end

function MinimapTrail:Refresh()
  if wanted() then
    if not layer then
      layer = CreateFrame("Frame", nil, Minimap)
      layer:SetAllPoints(Minimap)
      layer:SetFrameLevel(Minimap:GetFrameLevel() + 4)
      driver = CreateFrame("Frame", nil, layer)
    end
    layer:Show()
    mapID = nil
    ns.Services.Position:Acquire(OWNER)
    ns.Bus:Listen("CRAFTBUDDY_NODES_CHANGED", function() mapID = nil end, OWNER)
    driver:SetScript("OnUpdate", function(_, elapsed)
      since = since + elapsed
      if since < MinimapTrail.INTERVAL then return end
      since = 0
      Util.SafeCallAs("minimaptrail", MinimapTrail.Update, MinimapTrail)
    end)
  elseif layer then
    driver:SetScript("OnUpdate", nil)
    ns.Services.Position:Release(OWNER)
    ns.Bus:UnlistenAll(OWNER)
    hideAll()
    layer:Hide()
  end
end

function MinimapTrail:GetRoute() return points, order end
