-- Support page (docs/04-UI-UX.md §4.10, ADR-035): the main window's "Support" page, the sidebar
-- item above Settings. Cards of setting rows (UI/Shell/CardPage.lua) built from Data/Support.lua:
--
--   SUPPORT PLATFORMS   Buy Me a Coffee                                   [ Copy link ]
--   CRYPTO              Tether (USDT) · Network: Tron (TRC-20) · TXDtCu…jGdY   [ Copy address ]
--                       Check the network (a coin sent on another network is lost)
--   FREE WAYS TO HELP   tell a friend, report bugs and ideas
--   THANK YOU           the supporters who said yes to being listed, alphabetically, no amounts (ADR-040)
--
-- The game cannot open a browser or write the clipboard, so "Copy" opens the copy window
-- (UI/Shell/ExportDialog.lua, compact) with the link or address selected: Ctrl+C copies it.
-- CraftBuddy never asks on its own: no popup, chat line or reminder points here, the player opens the
-- page, and Settings -> About can take it off the sidebar (settings.showSupport). The thanks card is a thank-you,
-- not a ranking: no amounts, no order but the alphabet, and it hides while the list is empty.
--
--   ns.UI.SupportPage:Copy(text, name, "link" | "address", network)
--   /craftbuddy support                   -- opens the page, also while it is off the sidebar
local ADDON_NAME, ns = ...

local L = ns.L
local UI = ns.UI
local Theme, Util, Widgets = ns.UI.Theme, ns.Util, ns.UI.Widgets
local ipairs, type, table_sort, table_concat = ipairs, type, table.sort, table.concat

local SupportPage = {}
UI.SupportPage = SupportPage

local Pure = {}
SupportPage.Pure = Pure

SupportPage.ID = "Support"
local SHORT_HEAD, SHORT_TAIL = 6, 4 -- characters kept on each side of a shortened address

local page -- the built page, nil until it is first shown

---------------------------------------------------------------------------
-- Pure: entries and addresses
---------------------------------------------------------------------------

local function filled(value)
  return type(value) == "string" and value ~= ""
end

-- Entries of `list` whose `field` is set, in data order.
local function withField(list, field)
  local out = {}
  for _, entry in ipairs(type(list) == "table" and list or {}) do
    if filled(entry[field]) then out[#out + 1] = entry end
  end
  return out
end

function Pure.Links(data)
  return withField((data or ns.Data.Support or {}).links, "url")
end

function Pure.Wallets(data)
  return withField((data or ns.Data.Support or {}).wallets, "address")
end

-- The supporters to thank, sorted in the current language's alphabet; a "|" shows as itself (no escape codes).
function Pure.Thanks(data)
  local out = {}
  for _, name in ipairs((data or ns.Data.Support or {}).thanks or {}) do
    if filled(name) then out[#out + 1] = (name:gsub("|", "||")) end
  end
  table_sort(out, function(a, b) return Util.Compare(a, b) end)
  return out
end

-- "bc1qxy2kgdygjrsqtzq2n0yrf2493p83kkfjhx0wlh" -> "bc1qxy…0wlh"; a short one stays as it is.
function Pure.ShortAddress(address)
  if not filled(address) then return "" end
  if #address <= SHORT_HEAD + SHORT_TAIL + 2 then return address end
  return address:sub(1, SHORT_HEAD) .. "…" .. address:sub(-SHORT_TAIL)
end

---------------------------------------------------------------------------
-- Copying
---------------------------------------------------------------------------

-- Opens the copy window with `text` selected. kind: "link" (paste it in a browser) or "address"
-- (paste it in a wallet; the description names the network).
function SupportPage:Copy(text, name, kind, network)
  local address = kind == "address"
  UI.ExportDialog:Open(text, {
    titleKey = address and "ACTION_COPY_ADDRESS" or "ACTION_COPY_LINK",
    desc = function()
      if address then return L:F("COPY_ADDRESS_DESC", { name = name, network = network or "" }) end
      return L:F("COPY_LINK_DESC", { name = name })
    end,
    compact = true,
  })
end

---------------------------------------------------------------------------
-- Groups
---------------------------------------------------------------------------

local function links()
  local rows = {}
  for i, link in ipairs(Pure.Links()) do
    rows[#rows + 1] = { type = "button", label = function() return link.name end, descKey = link.descKey,
      buttonKey = "ACTION_COPY_LINK", variant = i == 1 and "primary" or "secondary",
      onClick = function() SupportPage:Copy(link.url, link.name, "link") end }
  end
  return { id = "links", titleKey = "SUPPORT_CARD_LINKS", rows = rows }
end

local function crypto()
  local wallets = Pure.Wallets()
  local rows = {}
  for _, wallet in ipairs(wallets) do
    rows[#rows + 1] = { type = "button", label = function() return wallet.name end,
      desc = function()
        return L:F("SUPPORT_WALLET_DESC", { network = wallet.network, address = Pure.ShortAddress(wallet.address) })
      end,
      buttonKey = "ACTION_COPY_ADDRESS",
      onClick = function() SupportPage:Copy(wallet.address, wallet.name, "address", wallet.network) end }
  end
  rows[#rows + 1] = { type = "info", labelKey = "SUPPORT_CRYPTO_NOTE", descKey = "SUPPORT_CRYPTO_NOTE_DESC" }
  return { id = "crypto", titleKey = "SUPPORT_CARD_CRYPTO", rows = rows, visible = function() return #wallets > 0 end }
end

local function free()
  return { id = "free", titleKey = "SUPPORT_CARD_FREE", rows = {
    { type = "info", labelKey = "SUPPORT_SHARE", descKey = "SUPPORT_SHARE_DESC" },
    { type = "info", labelKey = "SUPPORT_FEEDBACK", descKey = "SUPPORT_FEEDBACK_DESC" },
  } }
end

-- One line of thanks, then the names, wrapped to the card's width.
local function thanksRow()
  return { type = "custom",
    create = function(row)
      local f = CreateFrame("Frame", nil, row)
      f.desc = f:CreateFontString(nil, "OVERLAY")
      f.desc:SetFontObject(Theme.font("caption"))
      Widgets.TextColor(f.desc, "text.muted")
      f.desc:SetJustifyH("LEFT")
      f.desc:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
      f.desc:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
      f.names = f:CreateFontString(nil, "OVERLAY")
      f.names:SetFontObject(Theme.font("body"))
      Widgets.TextColor(f.names, "text.primary")
      f.names:SetJustifyH("LEFT")
      f.names:SetPoint("TOPLEFT", f.desc, "BOTTOMLEFT", 0, -Theme.space[1])
      f.names:SetPoint("TOPRIGHT", f.desc, "BOTTOMRIGHT", 0, -Theme.space[1])
      -- wrapped text is as tall as the width lets it be: lay the page out again when the width changes
      f:SetScript("OnSizeChanged", function() if page then page:Schedule() end end)
      return f
    end,
    layout = function(f)
      f.desc:SetText(L.SUPPORT_THANKS_DESC)
      f.names:SetText(table_concat(Pure.Thanks(), " · "))
      local height = Widgets.TextHeight(f.desc) + Theme.space[1] + Widgets.TextHeight(f.names)
      f:SetHeight(height)
      return height
    end }
end

local function thanks()
  return { id = "thanks", titleKey = "SUPPORT_CARD_THANKS", rows = { thanksRow() },
    visible = function() return #Pure.Thanks() > 0 end }
end

-- Every card in page order.
function SupportPage.Groups()
  return { links(), crypto(), free(), thanks() }
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

local function create(parent)
  page = UI.CardPage:Create(parent, { titleKey = "SUPPORT_TITLE", subtitleKey = "SUPPORT_SUBTITLE", groups = SupportPage.Groups() })
  return page
end

local function onShow()
  if page then page:Relayout() end
end

function SupportPage:GetPage()
  return page
end

UI.MainFrame:RegisterPage(SupportPage.ID, { create = create, onShow = onShow })

ns.Slash:Register("support", function() UI.MainFrame:Open(SupportPage.ID) end, "HELP_SUPPORT")
