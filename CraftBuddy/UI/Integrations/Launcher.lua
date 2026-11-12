-- What every CraftBuddy launcher does (docs/04-UI-UX.md §4.4): the minimap button, the LibDBIcon and
-- LibDataBroker launchers and the Addon Compartment entry. Left click opens or closes the main
-- window; right click opens the quick menu (UI/Integrations/QuickMenu.lua).
-- The tooltip is CraftBuddyTooltip, never the shared GameTooltip (12 §2).
local ADDON_NAME, ns = ...

local L = ns.L

local Launcher = {}
ns.UI.Launcher = Launcher

Launcher.BRAND = "CraftBuddy" -- the launcher's name everywhere; a proper noun
Launcher.ICON = ns.UI.Theme.texture("app-icon") -- the full-colour app icon (tools/icon), never tinted

-- owner: the clicked frame (the quick menu opens there; nil opens it at the cursor).
function Launcher.Click(owner, mouseButton)
  if mouseButton == "RightButton" then
    ns.UI.QuickMenu:Open(owner)
  else
    ns.UI.MainFrame:Toggle()
  end
end

-- extra: more lines (the own button adds "Drag: …").
function Launcher.TooltipLines(extra)
  local lines = {
    { Launcher.BRAND, "text.primary" },
    { L.LAUNCHER_LEFT, "text.secondary" },
    { L.LAUNCHER_RIGHT, "text.secondary" },
  }
  for _, line in ipairs(extra or {}) do lines[#lines + 1] = line end
  return lines
end

function Launcher.ShowTooltip(owner, anchor, extra)
  ns.UI.Tooltip:Show(owner, anchor or "ANCHOR_LEFT", Launcher.TooltipLines(extra))
end

function Launcher.HideTooltip(owner)
  ns.UI.Tooltip:HideFor(owner)
end
