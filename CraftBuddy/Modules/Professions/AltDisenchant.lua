-- Alt + click to disenchant in the bags (docs/26 §10.5 #1, Molinari's way without its snippets), switch
-- professions.altDisenchant, off by default, for a character who knows Enchanting. While Alt is held over a green,
-- blue or purple weapon or armor in a bag (outside combat), a secure button with a gold rim sits over that bag slot
-- (placed over it, not anchored to it: Button:CreateSecureOver): a click casts Disenchant on it (Disenchant.Arm). The tooltip adds "Alt + click: disenchant · ≈ value". Letting Alt go or
-- leaving the slot puts the button away. The tooltip hook (TooltipDataProcessor) is installed the first time the
-- switch is on and returns at once while off; MODIFIER_STATE_CHANGED is heard only while the button is out.
local ADDON_NAME, ns = ...

local Theme, Compat, Util, Widgets = ns.UI.Theme, ns.Compat, ns.Util, ns.UI.Widgets
local L = ns.L

local Professions = ns.Modules.Professions
local AltDisenchant = {}
Professions.AltDisenchant = AltDisenchant

AltDisenchant.NAME = "CraftBuddyAltDisenchant"
local OWNER = "Professions.AltDisenchant"
local hooked = false
local button

local function switchedOn()
  local m = Professions.Module
  return m.enabled and m:Switch("altDisenchant.enabled") and not ns.Integrations:IsSafeMode()
end

local function on()
  return switchedOn() and ns.Services.Player:GetProfession("ENCHANTING") ~= nil
end

local function hide()
  if button and not Compat.InCombat() then
    button.target = nil
    button:Hide()
  end
  ns.Events:OffAll(OWNER)
end

local function build()
  button = ns.UI.Button:CreateSecureOver(AltDisenchant.NAME)
  if not button then return nil end
  button.strata = "TOOLTIP" -- over the bag slot whatever bag frame (or addon) draws it (user report 2026-11-26)
  button.rim = Widgets.RoundedTexture(button, "OVERLAY", "control", 0)
  Widgets.Paint(button.rim, "accent", 0.35)
  button:SetScript("OnLeave", hide)
  button:Hide()
  return button
end

-- Whether an item in a bag slot is one to disenchant (Disenchant.List's rule).
local function eligible(bag, slot)
  local item = Compat.GetBagSlot(bag, slot)
  if not item then return nil end
  local list = Professions.Disenchant.List({ item }, function(id) return (Compat.GetItemClass(id)) end, nil)
  return list[1]
end

-- Whether this tooltip gets the "Alt + click: disenchant · ≈ value" line (then the tooltips feature leaves out its own
-- disenchant line: one line, user report 2026-11-13).
function AltDisenchant:AddsLine(tooltip)
  if not on() or Compat.InCombat() or type(tooltip) ~= "table" or not tooltip.GetOwner then return false end
  local bag, slot = Compat.BagSlotOf(tooltip:GetOwner())
  return bag ~= nil and eligible(bag, slot) ~= nil
end

local function onTooltip(tooltip, itemID)
  if not on() or Compat.InCombat() or type(tooltip) ~= "table" or not tooltip.GetOwner then return end
  local owner = tooltip:GetOwner()
  local bag, slot = Compat.BagSlotOf(owner)
  if not bag then return end
  local item = eligible(bag, slot)
  if not item then return end
  -- the value only while "Disenchant value on tooltips" is on (user report 2026-11-14: it stayed with that off)
  local m = Professions.Module
  local value = m:Switch("disenchantTip.enabled")
    and Professions.Disenchant.Value(item.itemID, item.quality) or nil
  local r, g, b = Theme.color("accent")
  ns.UI.Tooltip.AddForeignLine(tooltip, L:F(value and "ALTDE_TIP_VALUE" or "ALTDE_TIP", { value = value and Compat.CoinText(value) or "" }), r, g, b)
  if not Compat.IsAltKeyDown() then return end
  if not button and not build() then return end
  Professions.Disenchant.Arm(button, item)
  button:SetTarget(owner) -- placed over the bag slot, not anchored to it (a bag that turned protected could not close in combat)
  button:Show()
  ns.Events:On("MODIFIER_STATE_CHANGED", function() if not Compat.IsAltKeyDown() then hide() end end, OWNER)
  ns.Events:On("PLAYER_REGEN_DISABLED", hide, OWNER)
end

function AltDisenchant:Refresh()
  if switchedOn() and not hooked then
    hooked = Compat.AddItemTooltipCall(function(tooltip, id) Util.SafeCallAs("professions:altdisenchant", onTooltip, tooltip, id) end)
  end
  if not switchedOn() then hide() end
end

function AltDisenchant:GetButton() return button end
AltDisenchant.OnTooltip = onTooltip -- test access
