-- Toast (04 §3, P14-2): a short note on the screen that goes by itself: an icon, a title, one or
-- two lines and at most one action. One at a time; a new one takes the old one's place. The player
-- drags it where they like (UI.Movable, settings.toastPlace) and closes it with ×.
--
--   ns.UI.Toast:Show({
--     key = "conveniences.food",          -- who showed it (ToastFor tells whether it is still up)
--     icon = 133964 | "food",             -- a game icon or a Theme glyph
--     title = "Food running low", text = "3 Conjured Bread left",
--     action = { textKey = "ACTION_OPEN", onClick = fn },
--     duration = 12,                      -- seconds (default: settings.toast.duration); the pointer holds it
--     reminder = "conveniences.food",     -- the reminder it comes from (P23-9): right-click turns it off
--   })
--   ns.UI.Toast:Hide()
--
-- Built the first time one shows. No ticker: one C_Timer per toast.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local UI = ns.UI
local type, tonumber, math_max = type, tonumber, math.max

local Toast = {}
UI.Toast = Toast

Toast.DEFAULT_PLACE = { point = "TOP", relPoint = "TOP", x = 0, y = -140 }
Toast.DURATION = 12
Toast.AFTER_HOVER = 4 -- seconds it stays once the pointer left it

local frame, timer
local current -- the spec shown now

local function stop()
  if timer then
    timer:Cancel()
    timer = nil
  end
end

local function hideLater(seconds)
  stop()
  timer = C_Timer.NewTimer(seconds, function()
    timer = nil
    Toast:Hide()
  end)
end

local function build()
  local size, pad = Theme.size, Theme.space[3]
  frame = UI.Panel:Create(UIParent, { variant = "window", name = "CraftBuddyToast" })
  frame:Hide()
  frame:SetFrameStrata("HIGH")
  frame:SetWidth(size.toastWidth)
  frame.icon = Widgets.IconTile(frame, Theme.icon.row)
  frame.icon:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -pad)
  frame.close = UI.IconButton:Create(frame, { icon = "close", tooltipKey = "ACTION_CLOSE", onClick = function() Toast:Hide() end })
  frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Theme.space[1], -Theme.space[1])
  frame.title = frame:CreateFontString(nil, "OVERLAY")
  frame.title:SetFontObject(Theme.font("strong"))
  frame.title:SetJustifyH("LEFT")
  frame.title:SetWordWrap(false)
  frame.title:SetPoint("TOPLEFT", frame.icon, "TOPRIGHT", Theme.space[2], 0)
  frame.title:SetPoint("RIGHT", frame.close, "LEFT", -Theme.space[1], 0)
  Widgets.TextColor(frame.title, "text.primary")
  frame.text = frame:CreateFontString(nil, "OVERLAY")
  frame.text:SetFontObject(Theme.font("body"))
  frame.text:SetJustifyH("LEFT")
  frame.text:SetJustifyV("TOP")
  frame.text:SetWordWrap(true)
  frame.text:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -Theme.space[1]) -- its width: layout()
  Widgets.TextColor(frame.text, "text.secondary")
  frame.action = UI.Button:Create(frame, { variant = "secondary", textKey = "ACTION_DIRECTIONS",
    onClick = function()
      local spec = current
      Toast:Hide()
      if spec and spec.action and spec.action.onClick then Util.SafeCallKeep("toast:action", spec.action.onClick) end
    end })
  frame.action:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -pad, pad)
  UI.Movable:Attach(frame, { key = "settings.toastPlace", default = Toast.DEFAULT_PLACE })
  frame:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" then Util.SafeCallKeep("toast:menu", Toast.OpenMenu, Toast) end
  end)
  frame:SetScript("OnEnter", stop)
  frame:SetScript("OnLeave", function() if frame:IsShown() then hideLater(Toast.AFTER_HOVER) end end)
end

local function layout()
  local pad = Theme.space[3]
  -- an explicit width: a wrapped text measured on two anchors before they resolve reads as one line
  frame.text:SetWidth(math_max(40, (frame:GetWidth() or 0) - 2 * pad - Theme.icon.row - Theme.space[2]))
  local textHeight = frame.text:GetText() ~= "" and Widgets.TextHeight(frame.text) or 0
  local body = Widgets.TextHeight(frame.title) + Theme.space[1] + textHeight
  local height = pad + math_max(Theme.icon.row, body) + pad + Theme.space[1] -- a little more room under the words
  if frame.action:IsShown() then height = height + Theme.size.control + Theme.space[2] end
  frame:SetHeight(height)
end

function Toast:Show(spec)
  if type(spec) ~= "table" then return end
  if not frame then build() end
  current = spec
  frame.icon:SetIcon(spec.icon)
  frame.title:SetText(spec.title or "")
  frame.text:SetText(spec.text or "")
  local action = spec.action
  if action then
    frame.action:SetTextKey(action.textKey or "ACTION_DIRECTIONS")
    frame.action:Show()
  else
    frame.action:Hide()
  end
  layout()
  frame:ApplyPlace()
  frame:Show()
  Widgets.FadeIn(frame, Theme.motion.page)
  hideLater(tonumber(spec.duration) or Toast.Duration())
end

-- Seconds a toast stays: the Reminders page's setting (settings.toast.duration).
function Toast.Duration()
  local Reminders = ns.Services.Reminders
  return Reminders and Reminders:Duration() or Toast.DURATION
end

-- Right-click (P23-9): the reminder's name, "Turn this reminder off", "Open Reminders".
function Toast:OpenMenu()
  local spec = current
  if not (frame and spec and MenuUtil and MenuUtil.CreateContextMenu) then return end
  local L, Reminders = ns.L, ns.Services.Reminders
  local reminder = spec.reminder and Reminders:Get(spec.reminder)
  local Styled = UI.QuickMenu and UI.QuickMenu.Styled or function(x) return x end
  MenuUtil.CreateContextMenu(frame, function(_, root)
    Styled(root:CreateTitle(reminder and L[reminder.labelKey] or (spec.title or "")))
    if reminder then
      Styled(root:CreateButton(L.REMINDER_TURN_OFF, function()
        Reminders:Set(reminder.id, false)
        Toast:Hide()
      end))
    end
    Styled(root:CreateButton(L.REMINDER_OPEN_PAGE, function()
      Toast:Hide()
      UI.MainFrame:Open("Notifications")
      if reminder and UI.RemindersPage then UI.RemindersPage:Reveal(reminder.id) end
    end))
  end)
end

function Toast:Hide()
  stop()
  current = nil
  if frame then frame:Hide() end
end

-- The key of the toast on the screen, nil without one.
function Toast:Current()
  return current and current.key
end

function Toast:GetFrame()
  return frame
end

function Toast:IsShown()
  return frame ~= nil and frame:IsShown() == true
end
