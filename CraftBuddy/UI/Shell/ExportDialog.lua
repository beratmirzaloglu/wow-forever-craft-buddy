-- ExportDialog (docs/04-UI-UX.md §4.9): a window with text to copy.
--
--   Copy link                                             ✕
--   Paste it in your browser …                            (wraps)
--   ┌──────────────────────────────────────────────────┐
--   │ https://…                                        │  TextArea, read-only, all selected
--   └──────────────────────────────────────────────────┘
--                                          [ Select all ]
--
-- The text is selected and has the keyboard when the window opens, so Ctrl+C copies at once.
-- ESC (in the field or not) and ✕ close it; it can be dragged. The Support page opens it compact
-- (one link or address, UI/Shell/SupportPage.lua).
local ADDON_NAME, ns = ...

local Theme, Widgets = ns.UI.Theme, ns.UI.Widgets
local UI = ns.UI

local ExportDialog = {}
UI.ExportDialog = ExportDialog

ExportDialog.NAME = "CraftBuddyExportDialog"

local dialog

local function close()
  if not dialog then return end
  dialog.area.edit:ClearFocus()
  dialog:Hide()
end

-- Places the description (its height follows the language and the count) and the text field.
local function relayout(self)
  local pad = Theme.space[4]
  local width = Theme.size.exportWidth - 2 * pad
  self.desc:SetText(self.descFn and self.descFn() or "")
  self.desc:SetWidth(width)
  local top = pad + Widgets.TextHeight(self.title) + Theme.space[1] + Widgets.TextHeight(self.desc) + Theme.space[3]
  self.area:ClearAllPoints()
  self.area:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -top)
  self.area:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -pad, pad + Theme.size.control + Theme.space[3])
end

local function build()
  local pad = Theme.space[4]
  dialog = UI.Panel:Create(UIParent, { variant = "window", name = ExportDialog.NAME })
  dialog:Hide()
  dialog:SetFrameStrata("DIALOG")
  dialog:SetToplevel(true)
  dialog:EnableMouse(true)
  dialog:SetClampedToScreen(true)
  dialog:SetSize(Theme.size.exportWidth, Theme.size.exportHeight)
  dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  dialog:SetMovable(true)
  dialog:RegisterForDrag("LeftButton")
  dialog:SetScript("OnDragStart", dialog.StartMoving)
  dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)
  dialog.Relayout = relayout

  dialog.title = dialog:CreateFontString(nil, "OVERLAY")
  dialog.title:SetFontObject(Theme.font("title"))
  Widgets.TextColor(dialog.title, "text.primary")
  dialog.title:SetPoint("TOPLEFT", dialog, "TOPLEFT", pad, -pad)

  dialog.close = UI.IconButton:Create(dialog, { icon = "close", tooltipKey = "ACTION_CLOSE", onClick = close })
  dialog.close:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", -Theme.space[2], -Theme.space[2])

  dialog.desc = dialog:CreateFontString(nil, "OVERLAY")
  dialog.desc:SetFontObject(Theme.font("body"))
  Widgets.TextColor(dialog.desc, "text.secondary")
  dialog.desc:SetJustifyH("LEFT")
  dialog.desc:SetPoint("TOPLEFT", dialog.title, "BOTTOMLEFT", 0, -Theme.space[1])

  dialog.area = UI.TextArea:Create(dialog, { readOnly = true, onEscape = close })

  dialog.selectAll = UI.Button:Create(dialog, { variant = "primary", textKey = "ACTION_SELECT_ALL",
    onClick = function() dialog.area:SelectAll() end })
  dialog.selectAll:SetPoint("BOTTOMRIGHT", dialog, "BOTTOMRIGHT", -pad, pad)

  if type(UISpecialFrames) == "table" then UISpecialFrames[#UISpecialFrames + 1] = ExportDialog.NAME end -- ESC
  Widgets.FollowLanguage(dialog)
end

-- Shows `text` to copy. opts: titleKey, desc = function() -> text (read again on a language change),
-- compact (a lower window for one line).
function ExportDialog:Open(text, opts)
  opts = opts or {}
  if not dialog then build() end
  dialog:SetHeight(opts.compact and Theme.size.copyHeight or Theme.size.exportHeight)
  UI.Text.Set(dialog.title, opts.titleKey or "ACTION_COPY_LINK")
  dialog.descFn = opts.desc
  dialog:Relayout()
  dialog.area:SetText(text)
  dialog:SetAlpha(1)
  dialog:Show()
  dialog:Raise()
  Widgets.FadeIn(dialog, Theme.motion.windowOpen)
  dialog.area:SelectAll()
end

function ExportDialog:Close()
  close()
end

function ExportDialog:IsShown()
  return dialog ~= nil and dialog:IsShown() == true
end

function ExportDialog:GetFrame()
  return dialog
end
