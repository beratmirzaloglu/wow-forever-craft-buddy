-- Gear advisor lines on item tooltips (docs/20-FEATURE-GEAR.md §Tooltip, ADR-028): one line per
-- scale of the class (or the active one only), the change against what the item would replace:
--
--   Nestie · Leveling                +12.4%
--   Nestie · Fury ●                   +8.1%
--   Nestie · Protection               −3.0%
--
-- Through TooltipDataProcessor, the client's supported hook for item tooltips, on GameTooltip and
-- ItemRefTooltip only (not the comparison tooltips of worn items). The hook goes in the first time
-- the setting is on and cannot come out again: it checks the setting and safe mode each time and
-- does a cache lookup (Module.lua) for everything else.
local ADDON_NAME, ns = ...

local Compat, Util, Theme = ns.Compat, ns.Util, ns.UI.Theme
local L = ns.L
local ipairs, pcall, type = ipairs, pcall, type

local Gear = ns.Modules.Gear
local M = Gear.Module

local Tooltip = {}
Gear.Tooltip = Tooltip

local installed = false

local function wanted()
  return M:IsEnabled() and M.db.tooltip.enabled ~= false and not ns.Integrations:IsSafeMode()
end

local function rgb(token)
  local r, g, b = Theme.color(token)
  return r, g, b
end

-- The note under the lines for an item the player cannot use yet (or ever).
local function reasonText(r)
  if r.reason == "armor" and r.reasonLevel then return L:F("GEAR_REASON_ARMOR_LEVEL", { level = r.reasonLevel }) end
  if r.reason == "level" then return L:F("GEAR_REASON_LEVEL", { level = r.reasonLevel }) end
  return L["GEAR_REASON_" .. (r.reason or "weapon"):upper()]
end

-- The lines Nestie adds for an item: { { left, right, rightToken } }, nil to add none.
function Tooltip.Lines(link)
  local r = M:Evaluate(link)
  if not r or r.worn then return nil end
  local lines = {}
  local never = not r.usable
    and (r.reason == "weapon" or r.reason == "class" or (r.reason == "armor" and not r.reasonLevel))
  if not never then
    local all = M.db.tooltip.allScales ~= false
    for _, s in ipairs(r.results) do
      if all or s.active then
        local p = s.percent
        local token = p == "new" and "gear.up" or (type(p) == "number" and (p > 0 and "gear.up" or p < 0 and "gear.down"))
          or "text.muted"
        local left = L:F(s.active and all and "GEAR_LINE_ACTIVE" or "GEAR_LINE", { scale = s.name })
        lines[#lines + 1] = { left, Gear.PercentText(p), token }
      end
    end
  end
  if not r.usable then lines[#lines + 1] = { reasonText(r), nil, "text.muted" } end
  return lines
end

local function onTooltip(tooltip)
  if not wanted() then return end
  if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
  local ok, _, link = pcall(tooltip.GetItem, tooltip)
  if not ok or type(link) ~= "string" or Compat.IsSecret(link) then return end
  local lines = Tooltip.Lines(link)
  if not lines then return end
  for _, line in ipairs(lines) do
    if line[2] then
      local lr, lg, lb = rgb("text.secondary")
      local rr, rg, rb = rgb(line[3])
      tooltip:AddDoubleLine(line[1], line[2], lr, lg, lb, rr, rg, rb)
    else
      local r, g, b = rgb(line[3])
      tooltip:AddLine(line[1], r, g, b, true)
    end
  end
end

-- Puts the hook in the first time the tooltip lines are wanted.
function Tooltip:Refresh()
  if installed or not wanted() then return end
  installed = Compat.AddItemTooltipCall(function(tooltip) Util.SafeCallAs("gear:tooltip", onTooltip, tooltip) end)
end

function Tooltip:IsInstalled()
  return installed
end
