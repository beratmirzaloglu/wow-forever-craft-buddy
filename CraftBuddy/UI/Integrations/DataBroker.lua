-- LibDataBroker-1.1 launcher (docs/12-COMPATIBILITY.md §3): when another addon has loaded LDB,
-- data panels (Titan Panel, ChocolateBar, ElvUI datatexts) show a CraftBuddy launcher, and LibDBIcon
-- builds its minimap button from the same object. LDB is never embedded (ADR-002).
--
-- One data object serves both users: the "databroker" integration and the "libdbicon" one
-- (MinimapButton.lua). LDB objects cannot be removed, so while neither uses it the launcher does
-- nothing on click or hover.
local ADDON_NAME, ns = ...

local Launcher = ns.UI.Launcher
local next, type, ipairs, tostring = next, type, ipairs, tostring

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

-- A data feed for data panels (C5-4): the professions and their skill, "Tailoring 142 · Mining 150". Made with the
-- launcher; its text follows the professions (an addon message, no game event of its own).
local feed
function DataBroker.FeedText()
  local parts = {}
  for _, p in ipairs(ns.Services.Player:GetProfessions()) do
    parts[#parts + 1] = ns.L:Term("PROF_" .. p.key) .. " " .. tostring(p.rank or 0)
  end
  return #parts > 0 and table.concat(parts, " · ") or ns.L.INFOBAR_NONE
end

function DataBroker:GetFeed()
  if feed then return feed end
  local lib = self.Library()
  if not lib then return nil end
  feed = lib:NewDataObject(Launcher.BRAND .. " Professions", {
    type = "data source", label = ns.L.LDB_PROFESSIONS, icon = Launcher.ICON, text = DataBroker.FeedText(),
    OnClick = function() if DataBroker:IsLive() then ns.UI.MainFrame:Toggle() end end,
  })
  ns.Bus:Listen("CRAFTBUDDY_PLAYER_CHANGED", function(field)
    if field == "professions" and feed and DataBroker:IsLive() then feed.text = DataBroker.FeedText() end
  end, "UI.DataBroker.feed")
  return feed
end

ns.Integrations:Register({
  id = "databroker",
  labelKey = "COMPAT_DATABROKER",
  detect = function() return DataBroker.Library() ~= nil end,
  enable = function()
    DataBroker:GetObject()
    DataBroker:Use("databroker", true)
    local f = DataBroker:GetFeed()
    if f then f.text = DataBroker.FeedText() end
  end,
  disable = function() DataBroker:Use("databroker", false) end,
})
