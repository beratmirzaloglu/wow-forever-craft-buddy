-- EmptyState (04 §3, §5): a calm message in place of an empty list. A 36 px round icon, a title
-- (heading), one line of explanation (body, secondary, wrapped) and an optional button, centered.
-- Variants color the icon: neutral, accent, success, warning, danger.
--
--   local es = ns.UI.EmptyState:Create(parent, {
--     variant = "success", icon = "check",
--     titleKey = "EMPTY_ALL_KNOWN_TITLE", bodyKey = "EMPTY_ALL_KNOWN_BODY",
--     action = { textKey = "…", onClick = fn },        -- optional
--   })
--   es:SetPoint("CENTER", parent, "CENTER", 0, 0)      -- 300 px wide (opts.width); height from content
--   es:Set({ ... })                                     -- the same fields, to show another state
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets

local EmptyState = {}
ns.UI.EmptyState = EmptyState

EmptyState.VARIANTS = {
  neutral = { fill = "bg.selected", icon = "text.secondary" },
  accent = { fill = "accent.soft", icon = "accent" },
  success = { fill = "success.soft", icon = "success" },
  warning = { fill = "warning.soft", icon = "warning" },
  danger = { fill = "danger.soft", icon = "danger" },
}
local GLYPH = 18 -- icon glyph on the 36 px disc (mockup)

local Methods = {}

-- Stacks icon, title, body and button from the top and sets the height.
function Methods:Layout()
  local width = self:GetWidth()
  self.title:SetWidth(width)
  self.body:SetWidth(width)
  local y = Theme.icon.card + Theme.space[3]
  self.title:ClearAllPoints()
  self.title:SetPoint("TOP", self, "TOP", 0, -y)
  y = y + Widgets.TextHeight(self.title)
  self.body:ClearAllPoints()
  if self.body:IsShown() then
    y = y + Theme.space[1]
    self.body:SetPoint("TOP", self, "TOP", 0, -y)
    y = y + Widgets.TextHeight(self.body)
  end
  if self.action and self.action:IsShown() then
    y = y + Theme.space[4]
    self.action:ClearAllPoints()
    self.action:SetPoint("TOP", self, "TOP", 0, -y)
    y = y + Theme.size.control
  end
  self:SetHeight(y)
end
Methods.Relayout = Methods.Layout

-- opts: variant, icon (Theme texture name), titleKey (+ titleArgs), bodyKey (+ bodyArgs),
--       action = { textKey, onClick, variant }
function Methods:Set(opts)
  local v = EmptyState.VARIANTS[opts.variant] or EmptyState.VARIANTS.neutral
  Widgets.Paint(self.disc, v.fill)
  self.glyph:SetTexture(Theme.texture(opts.icon or "compass"))
  Widgets.Paint(self.glyph, v.icon)

  ns.UI.Text.Set(self.title, opts.titleKey, opts.titleArgs)
  if opts.bodyKey then
    ns.UI.Text.Set(self.body, opts.bodyKey, opts.bodyArgs)
    self.body:Show()
  else
    ns.UI.Text.Clear(self.body)
    self.body:SetText("")
    self.body:Hide()
  end

  local action = opts.action
  self.onAction = action and action.onClick
  if action then
    if not self.action then
      self.action = ns.UI.Button:Create(self, {
        variant = action.variant or "secondary", textKey = action.textKey,
        onClick = function()
          if self.onAction then Util.SafeCallKeep("widgets:emptystate", self.onAction) end
        end,
      })
    else
      self.action:SetTextKey(action.textKey, action.textArgs)
    end
    self.action:Show()
  elseif self.action then
    self.action:Hide()
  end
  self:Layout()
end

function EmptyState:Create(parent, opts)
  opts = opts or {}
  local es = CreateFrame("Frame", nil, parent)
  Widgets.Mix(es, Methods)
  es:SetWidth(opts.width or Theme.size.emptyWidth)

  es.disc = es:CreateTexture(nil, "ARTWORK")
  es.disc:SetTexture(Theme.texture("pin"))
  es.disc:SetSize(Theme.icon.card, Theme.icon.card)
  es.disc:SetPoint("TOP", es, "TOP", 0, 0)
  es.glyph = es:CreateTexture(nil, "ARTWORK", nil, 1)
  es.glyph:SetSize(GLYPH, GLYPH)
  es.glyph:SetPoint("CENTER", es.disc, "CENTER", 0, 0)

  es.title = es:CreateFontString(nil, "OVERLAY")
  es.title:SetFontObject(Theme.font("heading"))
  es.title:SetJustifyH("CENTER")
  Widgets.TextColor(es.title, "text.primary")
  es.body = es:CreateFontString(nil, "OVERLAY")
  es.body:SetFontObject(Theme.font("body"))
  es.body:SetJustifyH("CENTER")
  es.body:SetWordWrap(true)
  Widgets.TextColor(es.body, "text.secondary")

  es:Set(opts)
  Widgets.FollowLanguage(es)
  return es
end
