-- Services/Reminders and UI/Shell/RemindersPage (P23-9, 25 §5.2, §6.2): the registry the modules fill,
-- the Notifications tab of the Reminders hub (the toast card, a card per section, a reminder's own rows
-- under it while it is on), the link rows on module pages, the toast's right-click menu, the duration
-- moved to settings.toast.duration and the list following modules switched off and on.

local menus = {}
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  MenuUtil = { CreateContextMenu = function(owner, build)
    local root = { items = {} }
    function root:CreateTitle(text) self.items[#self.items + 1] = { title = text } return {} end
    function root:CreateButton(text, fn) self.items[#self.items + 1] = { text = text, fn = fn } return {} end
    build(owner, root)
    menus[#menus + 1] = root.items
  end },
}, savedVariables = { CraftBuddyDB = { modules = { Services = { reminders = { duration = 20 } } } } } })
local MF, R, Page = ns.UI.MainFrame, ns.Services.Reminders, ns.UI.RemindersPage

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function labels(card)
  local out = {}
  for _, r in ipairs(card.rows) do
    if r:IsShown() and r.label then out[#out + 1] = r.label:GetText() end
  end
  return out
end

local function row(card, key)
  for _, r in ipairs(card.rows) do
    if r.def.labelKey == key then return r end
  end
end

describe("Reminders registry", function()
  it("holds every module's reminders by section and order", function()
    local ids = {}
    for i, def in ipairs(R:List()) do ids[i] = def.id end
    expect(ids).toEqual({ "conveniences.food", "professions.lure" })
    expect({ R:IsOn("conveniences.food"), R:IsOn("professions.lure") }).toEqual({ false, false })
    R:Set("conveniences.food", true)
    expect({ ns.DB:Get("modules.Conveniences.food.enabled"), R:IsOn("conveniences.food") }).toEqual({ true, true })
    R:Set("conveniences.food", false)
  end)

  it("keeps the 1.x toast duration as every toast's (DB schema 2, ADR-049)", function()
    expect({ ns.DB:Get("settings.toast.duration"), R:Duration(), ns.UI.Toast.Duration(), ns.DB:Get("modules.Services") })
      .toEqual({ 20, 20, 20, nil })
  end)

  it("drops a module's reminders when it is switched off", function()
    local sent = 0
    ns.Bus:Listen("CRAFTBUDDY_REMINDERS_CHANGED", function() sent = sent + 1 end, "test")
    ns.ModuleManager:SetEnabled("Professions", false)
    expect({ R:Get("professions.lure"), sent }).toEqual({ nil, 1 })
    ns.ModuleManager:SetEnabled("Professions", true)
    expect(R:Get("professions.lure") ~= nil).toBe(true)
    ns.Bus:UnlistenAll("test")
  end)
end)

describe("Reminders page", function()
  local page

  it("is the Reminders hub's first tab: the notes card and a card per section", function()
    MF:Open("Reminders")
    local hub = ns.UI.Hubs:GetPage("Reminders")
    page = Page:GetFrame()
    expect({ MF:GetPage(), hub:GetTab(), hub.title:GetText(), page.title:IsShown(), page.subtitle:GetText() })
      .toEqual({ "Reminders", "Notifications", "Reminders", false, "Each switch turns one kind of note on or off" })
    local ids = {}
    for _, card in ipairs(page.cards) do if card:IsShown() then ids[#ids + 1] = card.group.id end end
    expect(ids).toEqual({ "toast", "items", "professions" })
    expect(labels(page:GetCard("toast"))).toEqual({ "Shown for", "Sample", "Place" })
    local food = row(page:GetCard("items"), "CONV_FOOD_TITLE")
    expect({ food.control:GetChecked(), food.badge.label:GetText(), food.icon.icon }).toEqual({ false, "NOTE", "food" })
  end)

  it("shows a reminder's own rows under it while it is on", function()
    local state = { on = true, inner = false }
    R:Register({ id = "test.rows", owner = "Test", section = "items", order = 99, labelKey = "ACTION_CLOSE", icon = "bell",
      get = function() return state.on end,
      set = function(on) state.on = on; ns.Bus:Send("CRAFTBUDDY_SETTINGS_CHANGED", "test.rows", on) end,
      rows = { { type = "toggle", labelKey = "NAV_SETTINGS", get = function() return state.inner end,
        set = function(on) state.inner = on end } } })
    ctl.Advance(0)
    local items = page:GetCard("items")
    expect(labels(items)).toEqual({ "Best food at vendors", "Close", "Settings" })
    fire(row(items, "ACTION_CLOSE").control, "OnClick")
    ctl.Advance(0)
    expect({ state.on, labels(items) }).toEqual({ false, { "Best food at vendors", "Close" } })
    R:UnregisterOwner("Test")
    ctl.Advance(0)
    expect(labels(page:GetCard("items"))).toEqual({ "Best food at vendors" })
  end)

  it("sets every toast's duration and shows a sample", function()
    local toast = page:GetCard("toast")
    fire(row(toast, "REMINDERS_DURATION").control.slider, "OnValueChanged", 15)
    ctl.Advance(0)
    expect({ ns.DB:Get("settings.toast.duration"), row(toast, "REMINDERS_DURATION").control.valueText:GetText() }).toEqual({ 15, "15 s" })
    fire(row(toast, "REMINDERS_SAMPLE").control, "OnClick")
    expect({ ns.UI.Toast:Current(), ns.UI.Toast:GetFrame().title:GetText() }).toEqual({ "reminders.sample", "Sample note" })
    ns.UI.Toast:Hide()
  end)

  it("goes from a module page's link to its reminder, lit up", function()
    MF:Open("Professions")
    local link = ns.Modules.Professions.Page:GetFrame():GetCard("lure").rows[1]
    fire(link, "OnClick", "LeftButton")
    expect({ MF:GetPage(), ns.UI.Hubs:GetPage("Reminders"):GetTab() }).toEqual({ "Reminders", "Notifications" })
    local lure = row(page:GetCard("professions"), "LURE_CARD")
    expect(lure.craftbuddyFlash:IsShown()).toBe(true)
    fire(lure.control, "OnClick")
    ctl.Advance(0)
    expect(ns.DB:Get("modules.Professions.lure.enabled")).toBe(true)
    MF:Open("Professions")
    expect(link.label:GetText()).toBe("Reminder · on")
  end)

  it("turns a reminder off from its toast's right-click menu", function()
    ns.UI.Toast:Show({ key = "professions.lure", reminder = "professions.lure", icon = "fish", title = "Lure" })
    fire(ns.UI.Toast:GetFrame(), "OnMouseUp", "RightButton")
    local items = menus[#menus]
    expect({ items[1].title, items[2].text, items[3].text }).toEqual({ "Lure reminder", "Turn this reminder off", "Open Reminders" })
    items[2].fn()
    expect({ ns.DB:Get("modules.Professions.lure.enabled"), ns.UI.Toast:IsShown() }).toEqual({ false, false })
  end)

  it("follows a module switched off while it is up, and writes Turkish at once", function()
    MF:Open("Notifications")
    ns.ModuleManager:SetEnabled("Conveniences", false)
    ctl.Advance(0)
    local ids = {}
    for _, card in ipairs(page.cards) do if card:IsShown() then ids[#ids + 1] = card.group.id end end
    expect(ids).toEqual({ "toast", "professions" })
    ns.ModuleManager:SetEnabled("Conveniences", true)
    ns.Locale:Set("trTR")
    ctl.Advance(0)
    expect({ ns.UI.Hubs:GetPage("Reminders").title:GetText(), page.sectionHeaders.REMINDERS_SECTION_ITEMS.label:GetText(),
      row(page:GetCard("items"), "CONV_FOOD_TITLE").badge.label:GetText() })
      .toEqual({ "Hatırlatıcılar", "EŞYA VE SATICI", "BİLDİRİM" })
    ns.Locale:Set("enUS")
    expect(ctl.errors).toEqual({})
  end)
end)
