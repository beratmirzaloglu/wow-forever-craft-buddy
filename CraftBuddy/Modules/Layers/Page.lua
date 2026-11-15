-- Layers page (docs/27-FEATURE-LAYERS.md §Sayfa): every layer setting under one sidebar item (Social > Layers).
--
--   Layers
--   Your layer, your friends' and a change through them
--   ┌ YOUR LAYER ───────────────────────────────────────────┐
--   │ Your layer                          Layer 2 · Durotar  │
--   │ Tell me when my layer changes                     [●]  │
--   │ On the info bar                           [ Info Bar ] │
--   └───────────────────────────────────────────────────────┘
--   ┌ ◈ Share with friends and guild ───────────────── [●] ┐
--   │ Guild · Friends · Show on their tooltip                │
--   │ Xyz      Durotar · Layer 3                  [ Switch ] │
--   │ Abc      Orgrimmar · Layer 1                           │
--   └───────────────────────────────────────────────────────┘
--   ┌ ◈ Change layer ───────────────────────────────── [●] ┐
--   │ Invite friends who ask for my layer               [●]  │
--   └───────────────────────────────────────────────────────┘
local ADDON_NAME, ns = ...

local L = ns.L
local UI = ns.UI
local ipairs = ipairs

local Layers = ns.Modules.Layers
local M = Layers.Module
local Service = ns.Services.Layers

local Page = {}
Layers.Page = Page

local LISTEN_OWNER = "Layers.Page"
local PATH = M.PATH
Page.MAX_LINES = 30

local frame

local function write(key)
  return function(value) ns.DB:Set(PATH .. key, value) end
end

local function on(key)
  return function() return M.db[key].enabled == true end
end

local function flag(card, key)
  return function() return M.db[card][key] ~= false end
end

-- "Layer 2 · Durotar", or what to do while it is not known.
function Page.HereText()
  local here = Service:Get()
  if not here then return Service:IsLive() and L.LAYERS_HERE_UNKNOWN or L.LAYERS_HERE_OFF end
  return L:F("LAYERS_HERE_VALUE", { layer = M:LayerText(here.map, here.id), zone = ns.Compat.GetMapName(here.map) or "?" })
end

-- What a friend's line says on the right, and whether a change to their layer can be asked for.
function Page.PeerState(p, here)
  if not (p.id and p.id > 0) then return "unknown" end
  if not here or here.map ~= p.map then return "elsewhere" end
  if here.id == p.id then return "same" end
  return "other"
end

local function peerLine(box, i)
  local Theme, Widgets = UI.Theme, UI.Widgets
  local line = CreateFrame("Frame", nil, box)
  line:SetHeight(Theme.size.rowCompact)
  line.name = line:CreateFontString(nil, "OVERLAY")
  line.name:SetFontObject(Theme.font("strong"))
  line.name:SetJustifyH("LEFT")
  line.name:SetWordWrap(false)
  line.name:SetPoint("LEFT", line, "LEFT", 0, 0)
  Widgets.TextColor(line.name, "text.primary")
  line.button = UI.Button:Create(line, { variant = "secondary", textKey = "LAYERS_SWITCH", onClick = function()
    if line.peer then M:RequestHop(line.peer) end
  end })
  line.button:SetPoint("RIGHT", line, "RIGHT", 0, 0)
  line.state = line:CreateFontString(nil, "OVERLAY")
  line.state:SetFontObject(Theme.font("caption"))
  line.state:SetJustifyH("RIGHT")
  line.state:SetPoint("RIGHT", line, "RIGHT", 0, 0)
  Widgets.TextColor(line.state, "text.muted")
  line.text = line:CreateFontString(nil, "OVERLAY")
  line.text:SetFontObject(Theme.font("body"))
  line.text:SetJustifyH("LEFT")
  line.text:SetWordWrap(false)
  line.text:SetPoint("LEFT", line, "LEFT", Theme.size.rowCompact * 4, 0)
  line.text:SetPoint("RIGHT", line, "RIGHT", -Theme.size.rowCompact * 3, 0)
  Widgets.TextColor(line.text, "text.secondary")
  box.lines[i] = line
  return line
end

local STATE_KEYS = { same = "LAYERS_PEER_SAME", elsewhere = "LAYERS_PEER_ELSEWHERE", unknown = "LAYERS_PEER_UNKNOWN" }

local function peersRow()
  return { type = "custom",
    create = function(row)
      local box = CreateFrame("Frame", nil, row)
      box.lines = {}
      box.empty = box:CreateFontString(nil, "OVERLAY")
      box.empty:SetFontObject(UI.Theme.font("body"))
      box.empty:SetJustifyH("LEFT")
      box.empty:SetWordWrap(true)
      box.empty:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
      box.empty:SetPoint("RIGHT", box, "RIGHT", 0, 0)
      UI.Widgets.TextColor(box.empty, "text.muted")
      return box
    end,
    layout = function(box, locked)
      local Theme = UI.Theme
      local peers, here = Service:GetPeers(), Service:Get()
      local shown = math.min(#peers, Page.MAX_LINES)
      local height = Theme.size.rowCompact
      for i = 1, shown do
        local p = peers[i]
        local line = box.lines[i] or peerLine(box, i)
        local state = Page.PeerState(p, here)
        line.peer = p
        line.name:SetText(M.NameOf(p))
        line.text:SetText(L:F("LAYERS_PEER_LINE", { zone = p.zone or "?", layer = M:LayerText(p.map, p.id) }))
        local canSwitch = state == "other" and M:Hopping() and not locked
        line.button:SetShown(canSwitch)
        line.state:SetShown(not canSwitch and STATE_KEYS[state] ~= nil)
        if STATE_KEYS[state] then line.state:SetText(L[STATE_KEYS[state]]) end
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -(i - 1) * height)
        line:SetPoint("RIGHT", box, "RIGHT", 0, 0)
        line:Show()
      end
      for i = shown + 1, #box.lines do box.lines[i]:Hide() end
      box.empty:SetShown(shown == 0)
      if shown == 0 then
        box.empty:SetText(L.LAYERS_PEERS_EMPTY)
        return height
      end
      return shown * height
    end }
end

function Page.Groups()
  return {
    { id = "here", titleKey = "LAYERS_HERE_TITLE", rows = {
        { type = "value", labelKey = "LAYERS_HERE", descKey = "LAYERS_HERE_DESC", value = Page.HereText },
        { type = "toggle", labelKey = "LAYERS_NOTIFY", descKey = "LAYERS_NOTIFY_DESC",
          get = on("notify"), set = write("notify.enabled") },
        { type = "button", labelKey = "LAYERS_INFOBAR", descKey = "LAYERS_INFOBAR_DESC", buttonKey = "LAYERS_INFOBAR_OPEN",
          onClick = function() UI.MainFrame:Open("InfoBar") end,
          visible = function() return ns.ModuleManager:Get("InfoBar") ~= nil end },
      } },
    { id = "share", titleKey = "LAYERS_SHARE_TITLE", descKey = "LAYERS_SHARE_DESC", icon = "layers",
      switch = { get = on("share"), set = write("share.enabled") },
      rows = {
        { type = "toggle", labelKey = "LAYERS_SHARE_GUILD", get = flag("share", "guild"), set = write("share.guild") },
        { type = "toggle", labelKey = "LAYERS_SHARE_FRIENDS", descKey = "LAYERS_SHARE_FRIENDS_DESC",
          get = flag("share", "friends"), set = write("share.friends") },
        { type = "toggle", labelKey = "LAYERS_TOOLTIP", descKey = "LAYERS_TOOLTIP_DESC",
          get = on("tooltip"), set = write("tooltip.enabled") },
        peersRow(),
      } },
    { id = "hop", titleKey = "LAYERS_HOP_TITLE", descKey = "LAYERS_HOP_DESC", icon = "next",
      switch = { get = on("hop"), set = write("hop.enabled") },
      locked = function() return M.db.share.enabled ~= true end,
      rows = {
        { type = "info", labelKey = "LAYERS_HOP_HOW", descKey = "LAYERS_HOP_HOW_DESC" },
        { type = "toggle", labelKey = "LAYERS_HOST", descKey = "LAYERS_HOST_DESC", get = flag("hop", "host"),
          set = write("hop.host") },
      } },
  }
end

function M:GetSearchGroups()
  return Page.Groups()
end

function Page:GetFrame()
  return frame
end

function M:CreatePage(parent)
  frame = UI.CardPage:Create(parent, { titleKey = "MODULE_LAYERS_TITLE", subtitleKey = "LAYERS_SUBTITLE", groups = Page.Groups() })
  return frame
end

-- While shown: your layer and your friends' lay the page out again.
function M:OnPageShow()
  if not frame then return end
  local function again() frame:Schedule() end
  ns.Bus:Listen(Service.MESSAGE, again, LISTEN_OWNER)
  ns.Bus:Listen(Service.PEERS, again, LISTEN_OWNER)
  frame:Schedule()
end

function M:OnPageHide()
  ns.Bus:UnlistenAll(LISTEN_OWNER)
end
