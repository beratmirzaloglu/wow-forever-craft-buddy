-- Reminders (25 §6.2, A3, S1-B, S2-B): a hub with its own Notifications tab and the Buffs tab (the Skills
-- module). Notifications gathers every reminder the modules registered (Services/Reminders.lua):
--
--   ┌ NOTES ────────────────────────────────────────────────┐   every toast: how long, a sample, its place
--   │ Shown for                               ──●──── 12 s  │
--   │ Sample                                       [ Show ] │
--   │ Place                                       [ Reset ] │
--   └───────────────────────────────────────────────────────┘
--   ITEMS AND VENDORS ───────────────────────────────────────   one card per section
--   ┌ [▢] Best food at vendors               TOAST     [ ]  ┐
--   └───────────────────────────────────────────────────────┘
--   PROFESSIONS ─────────────────────────────────────────────
--   ┌ [▢] Lure reminder                      SCREEN    [ ]  ┐
--   └───────────────────────────────────────────────────────┘
--
-- A reminder's own options sit under it while it is on. Module pages keep a link
-- row to their reminders (RemindersPage.Link): "Reminder · on   In Reminders →", which opens this tab and
-- lights the row up. The list follows modules switched on and off (NESTIE_REMINDERS_CHANGED).
local ADDON_NAME, ns = ...

local L = ns.L
local UI = ns.UI
local ipairs, pairs = ipairs, pairs

local RemindersPage = {}
UI.RemindersPage = RemindersPage

RemindersPage.HUB = "Reminders"
RemindersPage.TAB = "Notifications"
local OWNER = "UI.RemindersPage"

local page -- the built tab, nil until it is first shown

local function Registry() return ns.Services.Reminders end

local function seconds(n)
  return L:F("REMINDERS_SECONDS", { n = n })
end

-- The card of every toast.
local function toastCard()
  local r = Registry().DURATION
  return { id = "toast", titleKey = "REMINDERS_TOAST_CARD", rows = {
    { type = "range", labelKey = "REMINDERS_DURATION", descKey = "REMINDERS_DURATION_DESC", min = r.min, max = r.max, step = r.step,
      format = seconds, get = function() return Registry():Duration() end,
      set = function(value) ns.DB:Set("settings.toast.duration", value) end },
    { type = "button", labelKey = "REMINDERS_SAMPLE", descKey = "REMINDERS_SAMPLE_DESC", buttonKey = "REMINDERS_SAMPLE_BUTTON",
      onClick = function() RemindersPage:ShowSample() end },
    { type = "button", labelKey = "REMINDERS_PLACE", descKey = "REMINDERS_PLACE_DESC", buttonKey = "ACTION_RESET",
      onClick = function()
        local frame = UI.Toast:GetFrame()
        if frame and frame.ResetPlace then
          frame:ResetPlace()
        else
          local d = UI.Toast.DEFAULT_PLACE
          ns.DB:Set("settings.toastPlace", { point = d.point, relPoint = d.relPoint, x = d.x, y = d.y, locked = false })
        end
      end },
  } }
end

-- A reminder as a row: its icon, name, description, where it shows (badge) and its switch; its own
-- rows under it while it is on.
local function reminderRows(def, rows)
  rows[#rows + 1] = { type = "toggle", reminder = def.id, labelKey = def.labelKey, descKey = def.descKey, desc = def.desc,
    icon = function() return def.icon end,
    badge = function() return "neutral", "REMINDER_CHANNEL_" .. (def.channel or "toast"):upper() end,
    get = function() return Registry():IsOn(def.id) end,
    set = function(on) Registry():Set(def.id, on) end }
  for _, row in ipairs(def.rows or {}) do
    local copy = {}
    for k, v in pairs(row) do copy[k] = v end
    local visible = row.visible
    copy.visible = function()
      if not Registry():IsOn(def.id) then return false end
      return visible == nil or visible() ~= false
    end
    rows[#rows + 1] = copy
  end
end

-- Every card in page order: the toast card, then one per section that has a reminder.
function RemindersPage.Groups()
  local groups = { toastCard() }
  local bySection = {}
  for _, def in ipairs(Registry():List()) do
    local rows = bySection[def.section or "other"]
    if not rows then
      rows = {}
      bySection[def.section or "other"] = rows
    end
    reminderRows(def, rows)
  end
  for _, s in ipairs(Registry().SECTIONS) do
    local rows = bySection[s.id]
    if rows then groups[#groups + 1] = { id = s.id, titleKey = s.titleKey, section = s.titleKey, rows = rows } end
  end
  return groups
end

-- The section card a reminder is in.
local function sectionOf(id)
  local def = Registry():Get(id)
  return def and def.section
end

-- Lights a reminder's row up (a link from a module page, the toast's menu).
function RemindersPage:Reveal(id)
  if not page then return false end
  local def = Registry():Get(id)
  if not def then return false end
  return page:Reveal(sectionOf(id), def.labelKey)
end

function RemindersPage:ShowSample()
  UI.Toast:Show({ key = "reminders.sample", icon = "bell", title = L.REMINDERS_SAMPLE_TITLE, text = L.REMINDERS_SAMPLE_TEXT })
end

function RemindersPage:GetFrame()
  return page
end

-- A module page's row for one of its reminders (S1-B): its state, and a link to this page.
function RemindersPage.Link(id)
  return { type = "link", icon = "bell", linkKey = "REMINDER_LINK_GO",
    label = function()
      local on = Registry():IsOn(id)
      return L:F("REMINDER_LINK", { state = on and L.TRACK_STATE_ON or L.TRACK_STATE_OFF })
    end,
    onClick = function()
      UI.MainFrame:Open(RemindersPage.TAB)
      RemindersPage:Reveal(id)
    end }
end

local function create(parent)
  page = UI.CardPage:Create(parent, { titleKey = "HUB_REMINDERS_TITLE", subtitleKey = "REMINDERS_SUBTITLE",
    groups = RemindersPage.Groups() })
  return page
end

local function onShow()
  if not page then return end
  page:Listen(OWNER)
  ns.Bus:Listen("NESTIE_REMINDERS_CHANGED", function() page:SetGroups(RemindersPage.Groups()) end, OWNER)
  page:SetGroups(RemindersPage.Groups())
end

local function onHide()
  if page then page:Unlisten(OWNER) end
end

UI.Hubs:Register(RemindersPage.HUB, { navKey = "NAV_REMINDERS", navIcon = "bell", group = "utility", order = 41,
  titleKey = "HUB_REMINDERS_TITLE", subtitleKey = "HUB_REMINDERS_SUBTITLE" })
UI.Hubs:AddTab(RemindersPage.HUB, { id = RemindersPage.TAB, labelKey = "REMINDERS_TAB", order = 0,
  create = create, onShow = onShow, onHide = onHide })
