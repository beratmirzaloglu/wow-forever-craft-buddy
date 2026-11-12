-- Badge (04 §3): 16 px high, overline type, a soft fill with the variant's color for the text.
--   neutral, accent, success, warning, danger
--
--   ns.UI.Badge:Create(parent, { variant = "accent", textKey = "BADGE_NEAREST" })
--   badge:SetTextKey("LOCK_LEVEL", { level = 20 })   -- follows the language
--   badge:SetLabel("10s")                              -- dynamic text
local ADDON_NAME, ns = ...

local Theme, Widgets = ns.UI.Theme, ns.UI.Widgets

local Badge = {}
ns.UI.Badge = Badge

Badge.VARIANTS = {
  neutral = { fill = "bg.selected", text = "text.secondary" },
  accent = { fill = "accent.soft", text = "accent" },
  success = { fill = "success.soft", text = "success" },
  warning = { fill = "warning.soft", text = "warning" },
  danger = { fill = "danger.soft", text = "danger" },
}
local PADDING = 6 -- 04 / mockup: 0 6px

local Methods = {}

function Methods:SetVariant(variant)
  self.variant = Badge.VARIANTS[variant] and variant or "neutral"
  local v = Badge.VARIANTS[self.variant]
  Widgets.SetSurface(self, v.fill, nil)
  Widgets.TextColor(self.label, v.text)
end

function Methods:Fit()
  self.fitWidth = Widgets.TextWidth(self.label) + 2 * PADDING
  self:SetWidth(self.fitWidth)
end
Methods.Relayout = Methods.Fit

function Methods:SetTextKey(key, args)
  ns.UI.Text.Set(self.label, key, args)
  self:Fit()
end

function Methods:SetLabel(text)
  ns.UI.Text.Clear(self.label)
  self.label:SetText(text)
  self:Fit()
end

-- opts: variant, textKey + textArgs | text
function Badge:Create(parent, opts)
  opts = opts or {}
  local badge = CreateFrame("Frame", nil, parent)
  Widgets.Mix(badge, Methods)
  badge:SetHeight(Theme.size.badge)
  Widgets.Surface(badge, "badge")
  badge.label = badge:CreateFontString(nil, "OVERLAY")
  badge.label:SetFontObject(Theme.font("overline"))
  badge.label:SetPoint("CENTER", badge, "CENTER", 0, 0)
  badge:SetVariant(opts.variant)
  if opts.textKey then
    badge:SetTextKey(opts.textKey, opts.textArgs)
  else
    badge:SetLabel(opts.text or "")
  end
  Widgets.FollowLanguage(badge)
  return badge
end
