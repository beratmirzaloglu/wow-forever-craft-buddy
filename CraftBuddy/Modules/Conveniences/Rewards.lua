-- Quest reward marks (user request, 0.2.0-alpha.1; Nestie's reward coin, ADR-027, brought back with upgrades), switch
-- conveniences.rewards, off by default. Among a quest's reward choices:
--   the biggest upgrade glows (who says what is an upgrade: rewards.source, "auto", Pawn, ForeverGear, Forever
--   Leveling BiS or OneForAll through Services/Upgrades; all but ForeverGear tell sizes, ForeverGear only yes or no,
--   so several of its upgrades all glow);
--   with no upgrade, a gold coin sits on the one that sells for most.
-- One hooksecurefunc on QuestInfo_Display, put in the first time the switch is on: after the game has laid out the
-- quest window's (or the quest log's) rewards, their buttons are read and CraftBuddy's own small frames go on them.
-- Blizzard's buttons are only read and parented to. Unknown answers or prices are asked again a few times.
-- Immersion, DialogueUI and other quest window replacements draw their own rewards: no mark there.
local ADDON_NAME, ns = ...

local Theme, Compat, Util, Widgets = ns.UI.Theme, ns.Compat, ns.Util, ns.UI.Widgets
local ipairs, pairs, type, setmetatable = ipairs, pairs, type, setmetatable

local Conveniences = ns.Modules.Conveniences
local Logic = Conveniences.Logic

local Rewards = {}
Conveniences.Rewards = Rewards

Rewards.COIN = "Interface\\MoneyFrame\\UI-GoldIcon"
Rewards.RETRY, Rewards.RETRIES = 0.2, 10 -- and at once when the game hands over an item's data
local ITEM_OWNER = "Conveniences.Rewards.items"
local OWNER = "Conveniences.Rewards"

local hooked, tries = false, 0
local marks = setmetatable({}, { __mode = "k" }) -- reward button -> CraftBuddy's mark

local function M() return Conveniences.Module end
local function settings() return M():Settings().rewards end

local function wanted()
  return M():IsEnabled() and settings().enabled == true and not ns.Integrations:IsSafeMode()
end

local function hideAll()
  for _, mark in pairs(marks) do mark:Hide() end
end

local function markOf(button)
  local mark = marks[button]
  if mark then return mark end
  local anchor = button.Icon or button
  mark = CreateFrame("Frame", nil, button)
  mark:EnableMouse(false)
  mark:SetFrameLevel((button:GetFrameLevel() or 1) + 2)
  mark:SetAllPoints(anchor)
  -- the glow: a soft rim around the icon that breathes (still while motion is reduced)
  mark.glow = mark:CreateTexture(nil, "OVERLAY")
  mark.glow:SetTexture(Theme.texture("glow"))
  mark.glow:SetPoint("TOPLEFT", anchor, "TOPLEFT", -10, 10)
  mark.glow:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", 10, -10)
  Widgets.Paint(mark.glow, "success")
  mark.pulse = mark.glow.CreateAnimationGroup and mark.glow:CreateAnimationGroup() or nil
  if mark.pulse then
    mark.pulse:SetLooping("BOUNCE")
    local a = mark.pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.35)
    a:SetDuration(0.8)
  end
  -- the coin, in the icon's corner
  mark.coin = mark:CreateTexture(nil, "OVERLAY", nil, 1)
  local size = Theme.icon.inline
  mark.coin:SetSize(size, size)
  mark.coin:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", Theme.space[1], Theme.space[1])
  mark.coin:SetTexture(Rewards.COIN)
  marks[button] = mark
  return mark
end

local function show(button, kind)
  local mark = markOf(button)
  mark.glow:SetShown(kind == "upgrade")
  mark.coin:SetShown(kind == "value")
  if mark.pulse then
    if kind == "upgrade" and not ns.DB:Get("settings.reduceMotion") then mark.pulse:Play() else mark.pulse:Stop() end
  end
  mark:Show()
end

-- The shown item choices of the rewards the game laid out last, with what the source says about each.
function Rewards:Choices()
  local buttons, fromLog = Compat.GetQuestRewardButtons()
  local Upgrades = ns.Services.Upgrades
  local source = Upgrades:Resolve(settings().source)
  local out = {}
  for _, button in ipairs(buttons) do
    if button:IsShown() and button.type == "choice" and button.objectType == "item" then
      local item, count = Compat.GetQuestChoice(button:GetID(), fromLog)
      if item then
        local link = type(item) == "string" and item or Compat.GetItemLink(item)
        local c = { button = button, count = count, price = Compat.GetItemSellPrice(item), upgrade = false }
        if source and Compat.IsEquippable(link or item) == false then
          c.upgrade = false -- a potion, a bag of food: never an upgrade, nothing to wait for
        elseif source then
          c.upgrade = link and Upgrades:Ask(source, link) or nil
          if c.upgrade then c.amount = Upgrades:Amount(source, link) end
        end
        out[#out + 1] = c
      end
    end
  end
  return out
end

-- Marks the rewards on the screen now.
function Rewards:Update()
  hideAll()
  if not wanted() then return end
  local list = self:Choices()
  local kind, which, pending = Logic.BestReward(list, tries >= Rewards.RETRIES)
  for _, i in ipairs(which) do show(list[i].button, kind) end
  if pending and tries < Rewards.RETRIES then
    tries = tries + 1
    C_Timer.After(Rewards.RETRY, function() Util.SafeCallKeep("conveniences:rewards", Rewards.Update, Rewards) end)
    -- an item's data arriving answers sooner than the next try
    ns.Events:On("GET_ITEM_INFO_RECEIVED", function()
      ns.Events:OffAll(ITEM_OWNER)
      Util.SafeCallKeep("conveniences:rewards", Rewards.Update, Rewards)
    end, ITEM_OWNER)
  else
    ns.Events:OffAll(ITEM_OWNER)
  end
end

-- Puts the hook in the first time the switch is on; off, the marks go.
function Rewards:Refresh()
  if not wanted() then
    hideAll()
    ns.Events:OffAll(ITEM_OWNER)
    return
  end
  if not hooked and type(QuestInfo_Display) == "function" then
    hooked = true
    hooksecurefunc("QuestInfo_Display", function()
      tries = 0
      Util.SafeCallKeep("conveniences:rewards", Rewards.Update, Rewards)
    end)
  end
end

function Rewards:MarkOf(button) return marks[button] end
