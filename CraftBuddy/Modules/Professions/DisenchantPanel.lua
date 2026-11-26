-- Disenchant beside the profession window (user request 2026-11-26: "when Enchanting is open in the game's
-- Professions window, list on the right what I can disenchant; a click disenchants it"). Switch
-- modules.Professions.deWindow.enabled, "auto": on for a character who knows Enchanting; its card is on the
-- Enchanting page's Settings.
--
--   ┌ CraftBuddy · Disenchant ─── 3 [×] ┐   beside the profession window (under the skill-up guide when that shows)
--   │ [▣] Barbaric Linen Vest   ≈ 2s 61c │   each row is a secure macro button (Disenchant.Macro): a click casts
--   │ [▣] Linen Boots           ≈ 2s 61c │   Disenchant on that bag slot; the hover shows the bag item's tooltip
--   │ +2 more on the Enchanting page     │   (Pawn's lines with it)
--   └───────────────────────────────────┘
--
-- The list is Disenchant.List (green to purple weapons and armor, the tab's kept-out items left out). Nothing listens
-- while the switch is off; while it is on only the profession window's opening and closing are heard, and the bags
-- only while it shows on Enchanting. Each row is CraftBuddy's own frame in the panel with an invisible secure button
-- over it (Button:CreateSecureOver: on UIParent, placed over the row, never anchored to it: a frame a protected one
-- hangs on cannot close in combat, user report 2026-11-26); they are set outside combat only and go away when combat
-- starts.
local ADDON_NAME, ns = ...

local Theme, Util, Widgets, Compat = ns.UI.Theme, ns.Util, ns.UI.Widgets, ns.Compat
local L = ns.L
local UI = ns.UI
local ipairs, type, tostring = ipairs, type, tostring

local Professions = ns.Modules.Professions
local DePanel = {}
Professions.DePanel = DePanel

DePanel.LINE = 333 -- Enchanting
DePanel.MAX = 10 -- rows shown; the rest on the Enchanting page
DePanel.ROW = 30
DePanel.DELAY = 0.2
DePanel.NAME = "CraftBuddyDisenchantPanel"
DePanel.ROW_NAME = "CraftBuddyDisenchantRow"
local OWNER, OPEN_OWNER = "Professions.DePanel", "Professions.DePanel.open"

local frame
local rows = {}
local watching, open, pending, dismissed = false, false, false, false
local hooked = {}
local list = {}
local retries = 0
local schedule -- below
local place -- below

local function M() return Professions.Module end

local function on()
  local m = M()
  return m:IsEnabled() and m:Switch("deWindow.enabled") and not ns.Integrations:IsSafeMode()
    and ns.Services.Player:GetProfession("ENCHANTING") ~= nil
end

local function windowNow()
  return Compat.GetUIFrame(Professions.Guide.WINDOWS)
end

local function shows(f)
  return type(f) == "table" and type(f.IsShown) == "function" and f:IsShown() == true
end

local function fontString(parent, token, color, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(Theme.font(token))
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  Widgets.TextColor(fs, color)
  return fs
end

---------------------------------------------------------------------------
-- Frame and rows
---------------------------------------------------------------------------

local function hideRows()
  for _, row in ipairs(rows) do row:Hide() end -- the secure buttons over them follow (outside combat)
end

local function hide()
  if frame then
    if UI.Tooltip:IsOwnedBy(frame) then UI.Tooltip:Hide() end
    frame:Hide()
  end
  hideRows()
end

local function build()
  local space = Theme.space
  frame = UI.Panel:Create(UIParent, { variant = "window", name = DePanel.NAME, classic = "tooltip" })
  frame:Hide()
  frame:SetFrameStrata("HIGH")
  frame:SetClampedToScreen(true)
  frame:SetWidth(Theme.size.guideWidth)
  frame.close = UI.IconButton:Create(frame, { icon = "close", tooltipKey = "ACTION_CLOSE",
    onClick = function() dismissed = true; hide() end })
  frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -space[1], -space[1])
  frame.title = fontString(frame, "strong", "text.primary")
  frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -space[3])
  UI.Text.Set(frame.title, "DEPANEL_TITLE")
  frame.count = fontString(frame, "numeric", "text.secondary", "RIGHT")
  frame.count:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -(space[1] + Theme.size.iconButton + space[1]), -space[3])
  frame.title:SetPoint("RIGHT", frame.count, "LEFT", -space[2], 0)
  frame.note = fontString(frame, "caption", "text.muted")
  frame.note:SetWordWrap(true)
  frame:HookScript("OnHide", hideRows)
  -- the skill-up guide shows a moment after the panel the first time (user report 2026-11-26: they lay on each other):
  -- when it comes or goes, the panel moves under it or back beside the window
  frame:SetScript("OnUpdate", function()
    if frame.underGuide ~= shows(Professions.Guide:GetFrame()) then place() end
  end)
end

local function rowTip(row)
  local n, quality = Compat.GetItemDisplay(row.itemID)
  local lines = {
    { n or ("#" .. tostring(row.itemID)), quality and ("quality." .. quality) or "text.primary" },
    { row.value:GetText() or "", "text.secondary" },
  }
  local warn = row.item and Professions.Disenchant.UpgradeTip(row.item)
  if warn then lines[#lines + 1] = warn end
  lines[#lines + 1] = { warn and L.DEPANEL_TIP_SHIFT or L.DEPANEL_TIP, "text.muted" }
  return lines
end

-- A row: CraftBuddy's frame in the panel (icon, name, value, hover) and an invisible secure button over it that
-- disenchants its bag slot; nil in combat (the secure button cannot be made then).
local function newRow(i)
  local secure = UI.Button:CreateSecureOver(DePanel.ROW_NAME .. i)
  if not secure then return nil end
  pcall(secure.RegisterForClicks, secure, "LeftButtonUp", "LeftButtonDown") -- a right-click casts nothing
  local row = CreateFrame("Frame", nil, frame)
  row:SetHeight(DePanel.ROW)
  row.bg = Widgets.RoundedTexture(row, "BACKGROUND", "control", 0)
  Widgets.PaintOrHide(row.bg, nil)
  row.icon = Widgets.IconTile(row, DePanel.ROW - 8)
  row.icon:SetPoint("LEFT", row, "LEFT", Theme.space[1], 0)
  row.value = fontString(row, "numeric", "text.secondary", "RIGHT")
  row.value:SetPoint("RIGHT", row, "RIGHT", -Theme.space[2], 0)
  row.name = fontString(row, "body", "text.primary")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", Theme.space[2], 0)
  row.name:SetPoint("RIGHT", row.value, "LEFT", -Theme.space[2], 0)
  row.secure, secure.row = secure, row
  secure:HookScript("OnEnter", function(self)
    Widgets.PaintOrHide(row.bg, "bg.hover")
    if row.itemID then
      UI.Tooltip:Show(self, "ANCHOR_RIGHT", rowTip(row))
      UI.Tooltip:ShowItemUnder(row.itemID, nil, row.at)
    end
  end)
  secure:HookScript("OnLeave", function(self)
    Widgets.PaintOrHide(row.bg, nil)
    if UI.Tooltip:IsOwnedBy(self) then UI.Tooltip:Hide() end
  end)
  row:Hide()
  rows[i] = row
  return row
end

-- The value words of a row: what disenchanting brings, else what a vendor pays.
local function worth(item)
  local sell = Compat.GetItemSellPrice(item.itemID)
  local de = Professions.Disenchant.Value(item.itemID, item.quality)
  if de and (not sell or de > sell) then return L:F("DEPANEL_WORTH", { value = Compat.CoinText(de) or tostring(de) }), "success" end
  if sell and sell > 0 then return Compat.CoinText(sell) or tostring(sell), "text.secondary" end
  return "", "text.secondary"
end

-- Where it goes: under the skill-up guide when that shows, else past the profession window's right edge and tabs.
function place()
  frame:ClearAllPoints()
  local guide = Professions.Guide:GetFrame()
  local window = windowNow()
  frame.underGuide = shows(guide)
  if frame.underGuide then
    frame:SetPoint("TOPLEFT", guide, "BOTTOMLEFT", 0, -Theme.space[2])
  elseif shows(window) then
    frame:SetPoint("TOPLEFT", window, "TOPRIGHT", Professions.Guide.TabsOut(window, frame) + Theme.space[2], 0)
  else
    local p = Professions.Guide.DEFAULT_PLACE
    frame:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
  end
end

---------------------------------------------------------------------------
-- Update
---------------------------------------------------------------------------

-- Reads the bags and lays the list out; outside combat only (the rows are secure).
function DePanel:Update()
  if not (open and on()) or dismissed or Compat.InCombat() then
    if not open or not on() then hide() end
    return
  end
  if Compat.GetTradeSkillLine() ~= DePanel.LINE then
    hide()
    return
  end
  if not frame then build() end
  local D = Professions.Disenchant
  list = D.List(Compat.GetBagItems(), function(id) return (Compat.GetItemClass(id)) end, D.Ignored())
  local _, pending = D.MarkUpgrades(list, D.UpgradeOf) -- upgrades last, Shift + click only
  if pending > 0 and retries < D.RETRIES then
    retries = retries + 1
    C_Timer.After(D.RETRY, function() if open then schedule() end end)
  elseif pending == 0 then
    retries = 0
  end
  local space = Theme.space
  frame.count:SetText(#list > 0 and tostring(#list) or "")
  local y = space[3] + Widgets.TextHeight(frame.title) + space[2]
  local width = Theme.size.guideWidth - 2 * space[2]
  local shown = math.min(#list, DePanel.MAX)
  frame:Show()
  place()
  for i = 1, shown do
    local item = list[i]
    local row = rows[i] or newRow(i)
    if not row then break end
    local n, quality, icon = Compat.GetItemDisplay(item.itemID)
    if not n then Compat.RequestItem(item.itemID) end
    row.itemID, row.at = item.itemID, { bag = item.bag, slot = item.slot }
    D.Arm(row.secure, item, true)
    row.icon:SetIcon(icon)
    row.item = item
    local up = D.UpgradeText(item)
    row.name:SetText((n or ("#" .. item.itemID)) .. (up ~= "" and ("  " .. up) or ""))
    Widgets.TextColor(row.name, quality and ("quality." .. quality) or "text.primary")
    local text, token = worth(item)
    row.value:SetText(text)
    Widgets.TextColor(row.value, token)
    row:SetWidth(width)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", space[2], -y)
    row:Show()
    row.secure:SetTarget(row)
    y = y + DePanel.ROW + 2
  end
  for i = shown + 1, #rows do rows[i]:Hide() end
  local note
  if #list == 0 then
    note = L.DEPANEL_EMPTY
  elseif #list > shown then
    note = L:F("DEPANEL_MORE", { n = #list - shown })
  end
  frame.note:SetShown(note ~= nil)
  if note then
    frame.note:SetText(note)
    frame.note:SetWidth(width)
    frame.note:ClearAllPoints()
    frame.note:SetPoint("TOPLEFT", frame, "TOPLEFT", space[3], -(y + space[1]))
    y = y + space[1] + Widgets.TextHeight(frame.note)
  end
  frame:SetHeight(y + space[3])
end

function schedule()
  if pending then return end
  pending = true
  C_Timer.After(DePanel.DELAY, function()
    pending = false
    Util.SafeCallAs("professions:depanel", DePanel.Update, DePanel)
  end)
end
DePanel.Schedule = schedule

local function close()
  open, dismissed = false, false
  ns.Events:OffAll(OPEN_OWNER)
  hide()
end

local function opened()
  if open then
    schedule()
    return
  end
  open = true
  for _, event in ipairs({ "TRADE_SKILL_LIST_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED", "ITEM_DATA_LOAD_RESULT" }) do
    ns.Events:On(event, schedule, OPEN_OWNER)
  end
  -- combat: the secure rows go away while they still can
  ns.Events:On("PLAYER_REGEN_DISABLED", hideRows, OPEN_OWNER)
  schedule()
end

-- The panel follows the profession window (it does not always send TRADE_SKILL_SHOW / CLOSE, V135).
local function follow()
  local window = windowNow()
  if window and not hooked[window] then
    hooked[window] = true
    if type(window.HookScript) == "function" then
      window:HookScript("OnShow", function() if watching then dismissed = false; Util.SafeCallAs("professions:depanel", opened) end end)
      window:HookScript("OnHide", function() if open then Util.SafeCallAs("professions:depanel", close) end end)
    end
  end
end

-- Follows the switch: hears the profession window open and close while it is on.
function DePanel:Refresh()
  if on() and not watching then
    watching = true
    ns.Events:On("TRADE_SKILL_SHOW", function() dismissed = false; follow(); opened() end, OWNER)
    ns.Events:On("TRADE_SKILL_CLOSE", close, OWNER)
    ns.Events:On("ADDON_LOADED", follow, OWNER) -- the profession window loads on demand
    follow()
    if shows(windowNow()) then opened() end
  elseif not on() and watching then
    watching = false
    ns.Events:OffAll(OWNER)
    close()
  elseif open then
    schedule()
  end
end

---------------------------------------------------------------------------
-- Test access
---------------------------------------------------------------------------

function DePanel:GetFrame() return frame end
function DePanel:GetRows() return rows end
function DePanel:GetList() return list end
function DePanel:IsWatching() return watching end
