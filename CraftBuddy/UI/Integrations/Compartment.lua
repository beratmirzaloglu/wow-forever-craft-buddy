-- Addon Compartment entry (V20, docs/12-COMPATIBILITY.md §3): the TOC's AddonCompartmentFunc*
-- fields name the three globals below (allowed by 12 §1). The client lists the entry from the TOC
-- either way, so it acts only while the "compartment" integration is on; in safe mode a click
-- says so in chat.
local ADDON_NAME, ns = ...

local Launcher = ns.UI.Launcher
local L = ns.L

local Compartment = {}
ns.UI.Compartment = Compartment

local active = false

function Compartment.OnClick(_, mouseButton)
  if not active then
    if ns.Integrations:IsSafeMode() then ns.Util.Print(L.SAFE_MODE_ACTIVE) end
    return
  end
  -- The compartment menu closes on click, so the quick menu opens at the cursor.
  Launcher.Click(nil, mouseButton)
end

function Compartment.OnEnter(_, menuButton)
  if active and menuButton then Launcher.ShowTooltip(menuButton, "ANCHOR_LEFT") end
end

function Compartment.OnLeave(_, menuButton)
  if menuButton then Launcher.HideTooltip(menuButton) end
end

function Compartment:IsActive()
  return active
end

_G.CraftBuddy_OnAddonCompartmentClick = Compartment.OnClick
_G.CraftBuddy_OnAddonCompartmentEnter = Compartment.OnEnter
_G.CraftBuddy_OnAddonCompartmentLeave = Compartment.OnLeave

ns.Integrations:Register({
  id = "compartment",
  labelKey = "COMPAT_COMPARTMENT",
  detect = function() return ns.Compat.has.AddonCompartment == true end,
  enable = function() active = true end,
  disable = function() active = false end,
})
