-- Interface page (docs/18-FEATURE-INTERFACE.md "Sayfa", mockup "Arayüz"): the module's settings as
-- setting cards (UI/Shell/CardPage.lua):
--
--   Interface
--   Tidy up the game's own bars
--   ┌ BARS ─────────────────────────────────────────────────┐
--   │ Bag bar · Micro menu · XP bar · Quest tracker  [Shown ▾] │
--   │ Edit Mode shows everything                             │
--   │ Another addon does this too · ForeverPlus …            │
--   └───────────────────────────────────────────────────────┘
--   ┌ MINIMAP ──────────────────────────────────────────────┐
--   │ Zoom buttons · Clock · Calendar                [Shown ▾] │
--   │ The tracking button stays                              │
--   └───────────────────────────────────────────────────────┘
--
-- Each piece picks Shown, On hover, Hidden in combat or Hidden from a dropdown. Every change goes
-- through DB:Set, so the bars and the page hear NESTIE_SETTINGS_CHANGED.
local ADDON_NAME, ns = ...

local UI = ns.UI

local Interface = ns.Modules.Interface
local M = Interface.Module

local Page = {}
Interface.Page = Page

local LISTEN_OWNER = "Interface.Page"

local frame -- the built page, nil until it is first shown

local MODE_OPTIONS = {
  { value = "shown", textKey = "INTERFACE_MODE_SHOWN" },
  { value = "mouseover", textKey = "INTERFACE_MODE_MOUSEOVER" },
  { value = "combat", textKey = "INTERFACE_MODE_COMBAT" },
  { value = "hidden", textKey = "INTERFACE_MODE_HIDDEN" },
}

local function pieceRow(piece)
  local key = piece:upper()
  return { type = "select", labelKey = "INTERFACE_PIECE_" .. key, descKey = "INTERFACE_PIECE_" .. key .. "_DESC",
    options = MODE_OPTIONS,
    get = function() return M:ModeOf(piece) end,
    set = function(value) ns.DB:Set(M.PATH .. piece, value) end }
end

-- Every card in page order.
function Page.Groups()
  return {
    { id = "bars", titleKey = "INTERFACE_BARS_TITLE", rows = {
        UI.SettingRows.OtherAddons(function() return M:OtherAddons() end, "INTERFACE_OTHER"),
        pieceRow("bags"),
        pieceRow("micro"),
        pieceRow("xpbar"),
        pieceRow("tracker"),
        { type = "info", labelKey = "INTERFACE_EDIT_MODE", descKey = "INTERFACE_EDIT_MODE_DESC" },
        { type = "info", labelKey = "CONV_SAFE_MODE", descKey = "INTERFACE_SAFE_MODE_DESC",
          visible = function() return ns.Integrations:IsSafeMode() end },
      } },
    { id = "minimap", titleKey = "INTERFACE_MINIMAP_TITLE", rows = {
        pieceRow("zoom"),
        pieceRow("clock"),
        pieceRow("calendar"),
        { type = "info", labelKey = "INTERFACE_TRACKING_STAYS", descKey = "INTERFACE_TRACKING_STAYS_DESC" },
      } },
  }
end

function Page:GetFrame()
  return frame
end

-- The cards the window's search looks through (P23-17).
function M:GetSearchGroups()
  return Page.Groups()
end

function M:CreatePage(parent)
  frame = UI.CardPage:Create(parent, { titleKey = "MODULE_INTERFACE_TITLE", subtitleKey = "INTERFACE_SUBTITLE",
    groups = Page.Groups() })
  return frame
end

-- While shown: settings, safe mode and addons that load later (the other-addon line).
function M:OnPageShow()
  if frame then frame:Listen(LISTEN_OWNER, { "ADDON_LOADED" }) end
end

function M:OnPageHide()
  if frame then frame:Unlisten(LISTEN_OWNER) end
end
