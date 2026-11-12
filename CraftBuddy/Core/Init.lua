-- Namespace, version and the public `CraftBuddy` global (the only global table the addon owns).
local ADDON_NAME, ns = ...

ns.name = ADDON_NAME
ns.Core = ns.Core or {}
ns.Data = ns.Data or {}
ns.Services = ns.Services or {}
ns.UI = ns.UI or {}
ns.Modules = ns.Modules or {}

-- Used while the TOC still holds the packager token (development checkout via junction).
local DEV_VERSION = "0.0.1"

local function readVersion()
  local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local version = getMetadata and getMetadata(ADDON_NAME, "Version")
  if type(version) ~= "string" or version == "" or version:find("@", 1, true) then
    return DEV_VERSION
  end
  return version
end

ns.version = readVersion()

-- Chat prefix in the brand accent. Core cannot depend on UI/Theme, so the accent hex
-- (Theme token `accent`, #E8A84A) is repeated here for chat output only.
ns.CHAT_PREFIX = "|cffe8a84aCraftBuddy|r: "

---------------------------------------------------------------------------
-- Public API (macros and other addons). Feature layers plug in their handlers with
-- ns.Core.SetApiHandler(name, fn); until then every call is a harmless no-op.
---------------------------------------------------------------------------

local handlers = {}

function ns.Core.SetApiHandler(name, fn)
  handlers[name] = fn
end

local function call(name, ...)
  local fn = handlers[name]
  if not fn then return nil end
  if ns.Util then
    return select(2, ns.Util.SafeCallAs("api." .. name, fn, ...))
  end
  return fn(...)
end

local Public = { version = ns.version }

function Public:Toggle() return call("Toggle") end
function Public:Open(pageId) return call("Open", pageId) end
function Public:FishingKey() return call("FishingKey") end -- one-key fishing without its override (P20)
function Public:ToggleSession() return call("ToggleSession") end -- start or stop a gathering session (P20)

CraftBuddy = Public
