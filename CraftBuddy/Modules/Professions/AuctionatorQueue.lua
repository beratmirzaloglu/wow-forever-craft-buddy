-- The queue's shopping list in Auctionator (user request 2026-12-04: "what goes into the queue goes to Auctionator by
-- itself, as CraftBuddy Leatherworking queue"). While guide.auctionatorQueue is on and Auctionator is there (Settings →
-- Compatibility), each profession with crafts in the queue has a list "CraftBuddy · <profession> queue" of what the
-- queue still misses at the auction house (CraftViews.QueueShopping, CraftViews.AuctionNeeds), the same as the List
-- tab's Send to Auctionator. It is written again when the queue changes and when the auction house opens (the bags may
-- hold more by then); a profession whose queue is empty or needs nothing more loses its list (when Auctionator can
-- delete one). The List tab's Send button makes a list of its own beside it (QUEUE_SENT_NAME).
-- Only Auctionator's public API (docs/12 §3); off, nothing is listened to.
local ADDON_NAME, ns = ...

local Util = ns.Util
local L = ns.L
local pairs, ipairs = pairs, ipairs

local Professions = ns.Modules.Professions
local AuctionatorQueue = {}
Professions.AuctionatorQueue = AuctionatorQueue

AuctionatorQueue.DELAY = 1 -- seconds after the last queue change (a drag, a typed count)
local OWNER = "Professions.AuctionatorQueue"
local pending = false
local listening = false
local written = {} -- line -> the list name written this session

local function M() return Professions.Module end

local function keyOf(line)
  for key, prof in pairs(ns.Data.ProfessionByKey or {}) do
    if prof.skillLine == line then return key end
  end
  return nil
end

-- The list's name for a skill line ("CraftBuddy · Leatherworking queue").
function AuctionatorQueue.NameFor(line)
  local key = keyOf(line)
  return key and L:F("QUEUE_LIST_NAME", { profession = L:Term("PROF_" .. key) }) or nil
end

-- Listening: the switch on and Auctionator loaded (its integration may start later; Sync asks it each time).
local function wanted()
  local m = M()
  return m ~= nil and m:IsEnabled() and m.db.guide.auctionatorQueue ~= false and not ns.Integrations:IsSafeMode()
    and ns.Compat.IsAddOnLoaded("Auctionator") == true
end

-- Writes every profession's list now: the queued ones, and drops the ones whose queue went.
function AuctionatorQueue:Sync()
  pending = false
  if not wanted() or ns.Integrations:GetState("auctionator") ~= "active" then return end
  local CraftViews, Queue = Professions.CraftViews, Professions.Queue
  local lines = {}
  for _, it in ipairs(Queue:List()) do
    if it.entry.line then lines[it.entry.line] = true end
  end
  for line in pairs(written) do lines[line] = true end
  for line in pairs(lines) do
    local name = AuctionatorQueue.NameFor(line)
    if name then
      local list = CraftViews.QueueShopping(line)
      if list and CraftViews.SendToAuctionator(name, list) then
        written[line] = name
      else
        CraftViews.DeleteAuctionatorList(name)
        written[line] = nil
      end
    end
  end
end

local function schedule()
  if pending then return end
  pending = true
  C_Timer.After(AuctionatorQueue.DELAY, function() Util.SafeCallKeep("professions:auctionatorQueue", AuctionatorQueue.Sync, AuctionatorQueue) end)
end
AuctionatorQueue.Schedule = schedule

function AuctionatorQueue:Refresh()
  if wanted() then
    if not listening then
      listening = true
      ns.Bus:Listen(Professions.Queue.MESSAGE, schedule, OWNER)
      ns.Events:On("AUCTION_HOUSE_SHOW", schedule, OWNER)
      schedule()
    end
  elseif listening then
    listening = false
    ns.Bus:Unlisten(Professions.Queue.MESSAGE, OWNER)
    ns.Events:OffAll(OWNER)
  end
end
