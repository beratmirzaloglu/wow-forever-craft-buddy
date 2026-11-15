-- SortableList (04 §3, docs/16-FEATURE-INFOBAR.md §Sayfa): entries the player switches on and off and
-- puts in order. Each row: a Toggle, a glyph or game icon, the name, and ▲ ▼ buttons (the first
-- cannot go up, the last cannot go down).
--
--   local list = ns.UI.SortableList:Create(parent, {
--     onToggle = function(id, on) end,         -- the row's switch
--     onMove = function(id, delta) end,        -- ▲ -1, ▼ +1
--   })
--   list:SetEntries({ { id = "coords", icon = "compass", textKey = "INFOBAR_ELEMENT_COORDS", on = true }, … })
--                                             -- in order; the list keeps no data of its own: the
--                                             -- caller sets the entries again after a change
--   list:GetHeight()                          -- rows × Theme.size.rowCompact, set by SetEntries
--   list:SetEnabled(false)                    -- dimmed, nothing can be switched or moved
--   list:GetRow(id)
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local UI = ns.UI
local ipairs, math_pi, math_max = ipairs, math.pi, math.max

local SortableList = {}
UI.SortableList = SortableList

local Methods = {}

local function call(list, name, ...)
  local fn = list.opts[name]
  if fn and list.enabled then Util.SafeCallKeep("widgets:sortable:" .. name, fn, ...) end
end

local function newRow(list)
  local space = Theme.space
  local row = CreateFrame("Frame", nil, list)
  row:SetHeight(Theme.size.rowCompact)
  row.toggle = UI.Toggle:Create(row, {
    get = function() return row.entry ~= nil and row.entry.on == true end,
    set = function(on)
      if not list.enabled then return end
      row.entry.on = on -- shows at once; the caller sets the entries again
      call(list, "onToggle", row.entry.id, on)
    end,
  })
  row.toggle:SetPoint("LEFT", row, "LEFT", 0, 0)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(Theme.icon.inline, Theme.icon.inline)
  row.icon:SetPoint("LEFT", row.toggle, "RIGHT", space[3], 0)
  row.down = UI.IconButton:Create(row, { icon = "edge-arrow", tooltipKey = "SORT_DOWN",
    onClick = function() call(list, "onMove", row.entry.id, 1) end })
  row.down.icon:SetRotation(math_pi)
  row.down:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  row.up = UI.IconButton:Create(row, { icon = "edge-arrow", tooltipKey = "SORT_UP",
    onClick = function() call(list, "onMove", row.entry.id, -1) end })
  row.up:SetPoint("RIGHT", row.down, "LEFT", -space[1], 0)
  row.label = row:CreateFontString(nil, "OVERLAY")
  row.label:SetFontObject(Theme.font("body"))
  row.label:SetJustifyH("LEFT")
  row.label:SetWordWrap(false)
  Widgets.TextColor(row.label, "text.primary")
  row.label:SetPoint("LEFT", row.icon, "RIGHT", space[2], 0)
  row.label:SetPoint("RIGHT", row.up, "LEFT", -space[2], 0)
  row.line = Widgets.Line(row, "ARTWORK", "border.subtle")
  row.line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
  row.line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
  return row
end

local function bind(list, row, entry, first, last)
  row.entry = entry
  if Widgets.IsThemeIcon(entry.icon) then
    row.icon:SetTexture(Theme.texture(entry.icon))
    Widgets.Paint(row.icon, entry.on and "text.secondary" or "text.muted")
  else
    row.icon:SetTexture(entry.icon)
    row.icon:SetVertexColor(1, 1, 1, 1)
    row.icon.craftbuddyToken = nil
  end
  if entry.textKey then
    UI.Text.Set(row.label, entry.textKey)
  else
    UI.Text.Clear(row.label)
    row.label:SetText(entry.text or "")
  end
  Widgets.TextColor(row.label, entry.on and "text.primary" or "text.secondary")
  row.toggle:Refresh()
  row.toggle:SetEnabled(list.enabled)
  row.up:SetEnabled(list.enabled and not first)
  row.down:SetEnabled(list.enabled and not last)
  row.line:SetShown(not last)
end

function Methods:SetEntries(entries)
  self.entries = entries
  local height = Theme.size.rowCompact
  for i, entry in ipairs(entries) do
    local row = self.rows[i]
    if not row then
      row = newRow(self)
      self.rows[i] = row
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(i - 1) * height)
    row:SetPoint("RIGHT", self, "RIGHT", 0, 0)
    bind(self, row, entry, i == 1, i == #entries)
    row:Show()
  end
  for i = #entries + 1, #self.rows do
    self.rows[i].entry = nil
    self.rows[i]:Hide()
  end
  self:SetHeight(math_max(1, #entries * height))
end

function Methods:SetEnabled(enabled)
  self.enabled = enabled ~= false
  self:SetAlpha(self.enabled and 1 or Theme.alpha.locked)
  if self.entries then self:SetEntries(self.entries) end
end

function Methods:IsEnabled()
  return self.enabled
end

function Methods:GetRow(id)
  for _, row in ipairs(self.rows) do
    if row.entry and row.entry.id == id then return row end
  end
end

function SortableList:Create(parent, opts)
  local list = CreateFrame("Frame", nil, parent)
  Widgets.Mix(list, Methods)
  list.opts, list.rows, list.enabled = opts or {}, {}, true
  list:SetHeight(1)
  return list
end
