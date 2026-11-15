-- Panel (04 §3): a rounded surface with a 1 px rim.
--   window  bg.window, border.strong, radius window   (the main window, dialogs)
--   raised  bg.raised, border.subtle, radius card     (cards, flyouts, row groups)
--   flat    no fill,   border.subtle, radius card     (grouping without a background)
--
--   local panel = ns.UI.Panel:Create(parent, { variant = "raised" })
--
-- In the classic theme (ADR-081) a panel shows the game's art (UI/Widgets/Skin.lua): a window is a dialog unless
-- opts.classic names another look ("window": the panel frame with its title strip, the main window; "tooltip": the
-- small floating panels), a raised panel is an inset; opts.classic = false keeps the modern shape.
local ADDON_NAME, ns = ...

local Widgets = ns.UI.Widgets

local Panel = {}
ns.UI.Panel = Panel

Panel.VARIANTS = {
  window = { fill = "bg.window", border = "border.strong", radius = "window", classic = "dialog" },
  raised = { fill = "bg.raised", border = "border.subtle", radius = "card", classic = "inset" },
  flat = { border = "border.subtle", radius = "card" },
}

local Methods = {}

function Methods:SetVariant(variant)
  local v = Panel.VARIANTS[variant] or Panel.VARIANTS.raised
  self.variant = Panel.VARIANTS[variant] and variant or "raised"
  Widgets.SetSurface(self, v.fill, v.border)
end

function Panel:Create(parent, opts)
  opts = opts or {}
  local v = Panel.VARIANTS[opts.variant] or Panel.VARIANTS.raised
  local panel = CreateFrame("Frame", opts.name, parent)
  Widgets.Mix(panel, Methods)
  Widgets.Surface(panel, v.radius)
  local classic = opts.classic
  if classic == nil then classic = v.classic end
  panel.skinKind = classic or nil
  panel:SetVariant(opts.variant)
  return panel
end
