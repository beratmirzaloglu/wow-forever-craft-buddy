-- Quest reward mark (docs/15-FEATURE-QUESTS.md §Ödül işareti, P14-6, ADR-027): among a quest's
-- reward choices, a gold coin on the one that sells for most. The player still picks (ADR-022).
--
-- One hooksecurefunc on QuestInfo_Display, put in the first time the setting is on: after the game
-- has laid out the quest window's (or the quest log's) rewards, their choice buttons are read and
-- Nestie's own small frame goes on the best one. Blizzard's buttons are only read and parented to.
-- An item the client has not cached yet waits for one GET_ITEM_INFO_RECEIVED; nothing else listens.
-- Immersion, DialogueUI and other quest window replacements draw their own rewards: no mark there.
local ADDON_NAME, ns = ...

local Compat, Util, Theme = ns.Compat, ns.Util, ns.UI.Theme
local ipairs, pairs, type, setmetatable = ipairs, pairs, type, setmetatable

local Quests = ns.Modules.Quests
local Logic, M = Quests.Logic, Quests.Module

local Rewards = {}
Quests.Rewards = Rewards

local OWNER = "Quests.Rewards"
Rewards.COIN = "Interface\\MoneyFrame\\UI-GoldIcon"

local hooked = false
local waiting = false
local marks = setmetatable({}, { __mode = "k" }) -- reward button -> Nestie's mark

local function wanted()
  return M:IsEnabled() and M.db.rewards.value ~= false and not ns.Integrations:IsSafeMode()
end

local function hideAll()
  for _, mark in pairs(marks) do mark:Hide() end
end

local function markOf(button)
  local mark = marks[button]
  if mark then return mark end
  mark = CreateFrame("Frame", nil, button)
  mark:EnableMouse(false)
  mark:SetFrameLevel((button:GetFrameLevel() or 1) + 2)
  local size = Theme.icon.inline
  mark:SetSize(size, size)
  local anchor = button.Icon or button
  mark:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", Theme.space[1], Theme.space[1])
  mark.coin = mark:CreateTexture(nil, "OVERLAY")
  mark.coin:SetAllPoints()
  mark.coin:SetTexture(Rewards.COIN)
  marks[button] = mark
  return mark
end

-- The shown item choices of the rewards the game laid out last: { { button, price, count } }.
local function choices()
  local info = Compat.Resolve("QuestInfoFrame")
  local rewards = type(info) == "table" and info.rewardsFrame
  local buttons = type(rewards) == "table" and rewards.RewardButtons
  local out = {}
  if type(buttons) ~= "table" then return out end
  for _, button in ipairs(buttons) do
    if button:IsShown() and button.type == "choice" and button.objectType == "item" then
      local item, count = Compat.GetQuestChoice(button:GetID(), info.questLog == true)
      if item then out[#out + 1] = { button = button, price = Compat.GetItemSellPrice(item), count = count } end
    end
  end
  return out
end

local function waitForItems()
  if waiting then return end
  waiting = true
  ns.Events:On("GET_ITEM_INFO_RECEIVED", function()
    ns.Events:OffAll(OWNER)
    waiting = false
    Util.SafeCallAs("quests:rewards", Rewards.Update, Rewards)
  end, OWNER)
end

-- Marks the most valuable choice of the rewards on the screen now.
function Rewards:Update()
  hideAll()
  if not wanted() then return end
  local list = choices()
  local best, pending = Logic.MostValuable(list)
  if pending then waitForItems() end
  if best then markOf(list[best].button):Show() end
end

-- Puts the hook in the first time the setting is on; off, the marks go.
function Rewards:Refresh()
  if not wanted() then
    hideAll()
    return
  end
  if not hooked and type(QuestInfo_Display) == "function" then
    hooked = true
    hooksecurefunc("QuestInfo_Display", function() Util.SafeCallAs("quests:rewards", Rewards.Update, Rewards) end)
  end
end

-- The mark of a reward button, nil without one (tests).
function Rewards:MarkOf(button)
  return marks[button]
end
