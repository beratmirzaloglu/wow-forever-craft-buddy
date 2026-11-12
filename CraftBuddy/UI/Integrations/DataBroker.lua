-- LibDataBroker-1.1 launcher (docs/12-COMPATIBILITY.md §3): when another addon has loaded LDB,
-- data panels (Titan Panel, ChocolateBar, ElvUI datatexts) show a CraftBuddy launcher, and LibDBIcon
-- builds its minimap button from the same object. LDB is never embedded (ADR-002).
--
-- One data object serves both users: the "databroker" integration and the "libdbicon" one
-- (MinimapButton.lua). LDB objects cannot be removed, so while neither uses it the launcher does
-- nothing on click or hover.
local ADDON_NAME, ns = ...

local Launcher = ns.UI.Launcher
local next, type = next, type

local DataBroker = {}
ns.UI.DataBroker = DataBroker

local object
local users = {} -- integration id -> true while it uses the object

-- The library, when another addon loaded it.
function DataBroker.Library()
  if type(LibStub) ~= "table" then return nil end
  local ok, lib = pcall(LibStub, "LibDataBroker-1.1", true)
  if ok then return lib end
end

function DataBroker:IsLive()
  return next(users) ~= nil
end

function DataBroker:Use(id, on)
  users[id] = on and true or nil
end

-- The launcher object, made once (nil without LDB).
function DataBroker:GetObject()
  if object then return object end
  local lib = self.Library()
  if not lib then return nil end
  object = lib:NewDataObject(Launcher.BRAND, {
    type = "launcher",
    label = Launcher.BRAND,
    icon = Launcher.ICON,
    OnClick = function(frame, mouseButton)
      if DataBroker:IsLive() then Launcher.Click(frame, mouseButton) end
    end,
    OnEnter = function(frame)
      if DataBroker:IsLive() then Launcher.ShowTooltip(frame, "ANCHOR_BOTTOM") end
    end,
    OnLeave = function(frame) Launcher.HideTooltip(frame) end,
  })
  return object
end

ns.Integrations:Register({
  id = "databroker",
  labelKey = "COMPAT_DATABROKER",
  detect = function() return DataBroker.Library() ~= nil end,
  enable = function()
    DataBroker:GetObject()
    DataBroker:Use("databroker", true)
  end,
  disable = function() DataBroker:Use("databroker", false) end,
})
