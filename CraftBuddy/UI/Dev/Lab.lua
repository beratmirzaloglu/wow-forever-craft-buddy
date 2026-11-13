-- The experimental test window (docs/26 §11.4, V139–V142): a few buttons to try in the game what the next
-- versions build on, each with one press. Opened from Settings → General → Experimental or /craftbuddy lab;
-- it goes away once the tests are done.
--
--   ┌ EXPERIMENTAL TESTS ─────────────────────── ✕ ┐
--   │ BULK CRAFT                                    │  C_TradeSkillUI.CraftRecipe(selected, 5)
--   │ Selected: Simple Chest           [Craft 5]    │
--   │ ENCHANT WITHOUT THE PROMPT                    │  a secure macro button: the Create button, then
--   │ Select the enchant, …   [Enchant + confirm]   │  the "replace the enchant?" prompt's Yes
--   │ DISENCHANT                                    │  a secure macro button: /cast Disenchant, /use bag slot
--   │ Next: Gnarled Staff       [Disenchant next]   │
--   │ VENDOR PRICES                                 │  prints the open vendor's items, price and stock
--   │ Open a vendor …           [Read this vendor]  │
--   └───────────────────────────────────────────────┘
--
-- Results go to the chat, so they can be copied. Nothing listens while the window is closed.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local UI = ns.UI
local L = ns.L
local ipairs = ipairs

local Lab = {}
UI.Lab = Lab

Lab.NAME = "CraftBuddyLab"
Lab.CRAFT_COUNT = 5
Lab.DISENCHANT = 13262 -- the Disenchant spell
Lab.VENDOR_LINES = 10
Lab.ENCHANT_MACRO = "/run ProfessionsFrame.CraftingPage.CreateButton:Click()\n/click StaticPopup1Button1" -- /click: a press may answer the protected question, /run may not
local OWNER = "UI.Lab"

local frame
local nextItem -- the bag slot the disenchant button uses: { bag, slot, name }

local function say(key, args)
  Util.Print(L:F(key, args))
end

-- The first green, blue or purple weapon or armor in the bags (pure enough to test with stubs).
function Lab.NextDisenchant(items, equipInfo)
  for _, item in ipairs(items or {}) do
    local q = item.quality
    if q and q >= 2 and q <= 4 and not item.locked then
      local info = equipInfo(item.link or item.itemID)
      if info and (info.classID == 2 or info.classID == 4) then return item end
    end
  end
  return nil
end

local function fontString(parent, font, color)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(font))
  fs:SetJustifyH("LEFT")
  Widgets.TextColor(fs, color)
  return fs
end

-- A secure macro button drawn like a primary button (the client's own template, no snippet).
local function macroButton(name, textKey)
  local b = Compat.CreateMacroButton(name, frame)
  if not b then return nil end
  b:SetSize(Theme.size.labButton, Theme.size.control)
  Widgets.Surface(b, "control")
  Widgets.SetSurface(b, "accent")
  b.label = fontString(b, "button", "text.onAccent")
  b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
  UI.Text.Set(b.label, textKey)
  return b
end

---------------------------------------------------------------------------
-- What each section shows
---------------------------------------------------------------------------

function Lab:RefreshCraft()
  if not frame then return end
  local id, name = Compat.GetSelectedRecipe()
  if id then
    frame.craftNote:SetText(L:F("LAB_CRAFT_RECIPE", { name = name or tostring(id) }))
  else
    frame.craftNote:SetText(L.LAB_CRAFT_PICK)
  end
  frame.craft:SetEnabled(id ~= nil)
end

function Lab:RefreshDisenchant()
  if not frame then return end
  local items = Compat.GetBagItems()
  local item = Lab.NextDisenchant(items, Compat.GetItemEquipInfo)
  nextItem = item
  if item then
    local name = Compat.GetItemDisplay(item.itemID) or tostring(item.itemID)
    nextItem.name = name
    frame.deNote:SetText(L:F("LAB_DISENCHANT_NEXT", { item = name }))
  else
    frame.deNote:SetText(L.LAB_DISENCHANT_NONE)
  end
  if frame.disenchant and not Compat.InCombat() then
    local spell = Compat.GetSpellName(Lab.DISENCHANT) or "Disenchant"
    Compat.SetMacroText(frame.disenchant, item and ("/cast " .. spell .. "\n/use " .. item.bag .. " " .. item.slot) or "")
  end
end

function Lab:Refresh()
  self:RefreshCraft()
  self:RefreshDisenchant()
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------

function Lab:Craft()
  local id, name = Compat.GetSelectedRecipe()
  if not id then return say("LAB_RESULT", { name = L.LAB_CRAFT, result = L.LAB_CRAFT_PICK }) end
  local ok, err = Compat.CraftRecipe(id, Lab.CRAFT_COUNT)
  local result
  if ok then
    result = L:F("LAB_CRAFT_CALLED", { n = Lab.CRAFT_COUNT, name = name or tostring(id) })
  elseif err == "missing" then
    result = L.LAB_MISSING
  else
    result = L:F("LAB_ERROR", { error = err })
  end
  say("LAB_RESULT", { name = L.LAB_CRAFT, result = result })
end

-- Prints the open vendor's items: name, price and stock ("unlimited" for -1).
function Lab:ReadVendor()
  if not Compat.IsMerchantOpen() then return say("LAB_RESULT", { name = L.LAB_VENDOR, result = L.LAB_VENDOR_NONE }) end
  local items = Compat.GetMerchantItems()
  say("LAB_RESULT", { name = L.LAB_VENDOR, result = L:F("LAB_VENDOR_COUNT", { n = #items }) })
  for i, item in ipairs(items) do
    if i > Lab.VENDOR_LINES then break end
    local stock = item.available == -1 and L.LAB_VENDOR_UNLIMITED
      or item.available and L:F("LAB_VENDOR_LIMITED", { n = item.available }) or "?"
    say("LAB_VENDOR_LINE", { item = item.name, price = Compat.CoinText(item.price), stock = stock })
  end
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function section(y, headerKey, noteKey, button)
  local pad = Theme.space[4]
  local header = fontString(frame, "overline", "text.muted")
  header:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -y)
  UI.Text.SetUpper(header, headerKey)
  local note = fontString(frame, "caption", "text.secondary")
  note:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -Theme.space[1])
  note:SetWidth(Theme.size.labWidth - 2 * pad)
  note:SetWordWrap(true)
  if noteKey then UI.Text.Set(note, noteKey) end
  if button then
    button:ClearAllPoints()
    button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -pad, -(y + Theme.size.labSection / 2))
  end
  return note
end

local function build()
  frame = UI.Panel:Create(UIParent, { variant = "window", name = Lab.NAME })
  frame:SetSize(Theme.size.labWidth, Theme.size.labHeight)
  frame:SetPoint("CENTER", UIParent, "CENTER", Theme.size.labWidth, 0)
  frame:SetFrameStrata("HIGH")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:SetClampedToScreen(true)
  table.insert(UISpecialFrames, Lab.NAME)

  local pad = Theme.space[4]
  frame.title = fontString(frame, "heading", "text.primary")
  frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -pad)
  UI.Text.Set(frame.title, "LAB_TITLE")
  frame.close = UI.IconButton:Create(frame, { icon = "close", tooltipKey = "ACTION_CLOSE", onClick = function() Lab:Hide() end })
  frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -Theme.space[3], -Theme.space[3])

  frame.craft = UI.Button:Create(frame, { variant = "primary", textKey = "LAB_CRAFT_BUTTON", onClick = function() Lab:Craft() end })
  frame.enchant = macroButton("CraftBuddyLabEnchant", "LAB_ENCHANT_BUTTON")
  if frame.enchant then Compat.SetMacroText(frame.enchant, Lab.ENCHANT_MACRO) end
  frame.disenchant = macroButton("CraftBuddyLabDisenchant", "LAB_DISENCHANT_BUTTON")
  frame.vendor = UI.Button:Create(frame, { variant = "secondary", textKey = "LAB_VENDOR_BUTTON", onClick = function() Lab:ReadVendor() end })

  local step = Theme.size.labSection
  local y = pad + Theme.space[6] + Theme.space[2]
  frame.craftNote = section(y, "LAB_CRAFT", nil, frame.craft)
  y = y + step
  section(y, "LAB_ENCHANT", "LAB_ENCHANT_HOW", frame.enchant)
  y = y + step
  frame.deNote = section(y, "LAB_DISENCHANT", nil, frame.disenchant)
  y = y + step
  section(y, "LAB_VENDOR", "LAB_VENDOR_HOW", frame.vendor)

  frame:SetScript("OnShow", function()
    for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED" }) do
      ns.Events:On(event, function() Lab:Refresh() end, OWNER)
    end
    Lab:Refresh()
  end)
  frame:SetScript("OnHide", function() ns.Events:OffAll(OWNER) end)
  frame:Hide()
end

function Lab:Show()
  if Compat.InCombat() then return say("LAB_RESULT", { name = L.LAB_TITLE, result = L.LAB_COMBAT }) end
  if not frame then build() end
  frame:Show()
end

function Lab:Hide()
  if frame then frame:Hide() end
end

function Lab:Toggle()
  if frame and frame:IsShown() then self:Hide() else self:Show() end
end

function Lab:GetFrame() return frame end
function Lab:GetNextItem() return nextItem end

ns.Slash:Register("lab", function() Lab:Toggle() end, "HELP_LAB")
