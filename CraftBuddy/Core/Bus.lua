-- Internal message bus for CRAFTBUDDY_* messages (docs/02-ARCHITECTURE.md "Olaylar ve mesajlar").
-- Dispatch is synchronous; each listener runs protected, owned like Events listeners.
--
--   ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", fn, owner)
--   ns.Bus:Send("CRAFTBUDDY_LANGUAGE_CHANGED", "trTR", "translated")
--   ns.Bus:Unlisten("CRAFTBUDDY_LANGUAGE_CHANGED", owner)
--   ns.Bus:UnlistenAll(owner)
local ADDON_NAME, ns = ...

local Bus = {}
ns.Bus = Bus

local registry = ns.Events.NewRegistry("message")

function Bus:Listen(message, fn, owner)
  registry:Add(message, fn, owner)
end

function Bus:Unlisten(message, owner)
  registry:Remove(message, owner)
end

function Bus:UnlistenAll(owner)
  registry:RemoveOwner(owner)
end

function Bus:Send(message, ...)
  registry:Dispatch(message, ...)
end

function Bus:Has(message)
  return registry:Has(message)
end
