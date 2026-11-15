-- UI/Shell/FeaturesView (C1-5, docs/26 §3, ui-mockup-v4.html §8): Settings → Features lists every switch by
-- section with its count, a band that says when nothing runs, "Turn on recommended", "Turn all on" per
-- section, "Turn everything off", the search going to a switch, and both languages.

-- The layer features start on (user decision 2026-11-15, ADR-082); off here, so the page starts with nothing on.
local LAYERS_OFF = { modules = { Layers = { share = { enabled = false }, notify = { enabled = false }, hop = { enabled = false } } } }
local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} }, savedVariables = { CraftBuddyDB = LAYERS_OFF } })
local MF, Features, View = ns.UI.MainFrame, ns.Services.Features, ns.UI.FeaturesView

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function cellIds(section)
  local out = {}
  for _, cell in ipairs(section.cells) do if cell:IsShown() then out[#out + 1] = cell.id end end
  return out
end

describe("FeaturesView.Pure", function()
  it("sorts features into sections, tools when a feature says none", function()
    local by = View.Pure.BySection({ { id = "a", section = "crafting" }, { id = "b" }, { id = "c", section = "gathering" }, { id = "d", section = "x" } })
    expect({ #by.crafting, #by.gathering, by.tools[1].id, by.tools[2].id }).toEqual({ 1, 1, "b", "d" })
  end)

  it("turns a section's off features on, or says they are all on", function()
    local on = { a = true }
    local ids, allOn = View.Pure.Batch({ { id = "a" }, { id = "b" } }, function(id) return on[id] == true end)
    expect({ ids, allOn }).toEqual({ { "b" }, false })
    expect(select(2, View.Pure.Batch({ { id = "a" } }, function() return true end))).toBe(true)
  end)
end)

describe("Settings → Features", function()
  local view

  it("says nothing runs while every feature is off, in three sections with their counts", function()
    MF:Open("Settings")
    local page = ns.UI.SettingsPage:GetPage()
    page:SelectTab("features")
    view = page:TabPage("features")
    local band = view:GetBand()
    expect({ view:IsShown(), band.title:GetText(), band.button.label:GetText(), band.fill.craftbuddyToken })
      .toEqual({ true, "No feature is on", "Turn on recommended", "success.soft" })
    local crafting, gathering, tools = view:GetSection("crafting"), view:GetSection("gathering"), view:GetSection("tools")
    expect(cellIds(crafting)).toContain("professions.guide")
    expect(cellIds(gathering)).toContain("professions.sound")
    expect(cellIds(gathering)).toContain("professions.tracking")
    expect({ #cellIds(tools), tools.header.label:GetText(), crafting.button.label:GetText() }).toEqual({ 16, "TOOLS · 0/16 ON", "Turn all on" })
    expect(view:GetCell("conveniences.repair").label:GetText()).toBe("Auto-repair")
  end)

  it("wraps a description to two lines and shows all of it on hover", function()
    local cell = view:GetCell("conveniences.repair")
    expect(cell.def.id).toBe("conveniences.repair")
    expect(ns.UI.FeaturesView.TipLines(cell.def)).toEqual({ { "Auto-repair", "text.primary" },
      { ns.L.CONV_REPAIR_DESC, "text.secondary", wrap = true } })
    expect(type(cell.craftbuddyTooltip)).toBe("function")
  end)

  it("keeps a cell two lines of description tall however narrow, with no space around them", function()
    local fs = { GetStringHeight = function() return 84 end, GetFont = function() return "f", 10 end,
      GetSpacing = function() return 2 end }
    expect(View.CappedHeight(fs, 2)).toBe(24) -- seven lines measured, two shown (user report 2026-11-14)
    fs.GetStringHeight = function() return 11 end
    expect(View.CappedHeight(fs, 2)).toBe(11)
  end)

  it("opens a feature's own settings from its gear: the trade window panel's, with Pawn or ForeverGear", function()
    local cell = view:GetCell("professions.guide")
    expect({ cell.more:IsShown(), cell.page }).toEqual({ true, "Professions" })
    cell.more:GetScript("OnClick")(cell.more, "LeftButton")
    expect(MF:GetPage()).toBe("Professions")
    expect(ns.Modules.Professions.Page:GetFrame():GetCard("guide") ~= nil).toBe(true)
    expect(view:GetCell("professions.tooltips").more:IsShown()).toBe(false) -- nothing more than the switch
    MF:Open("Settings")
  end)

  it("switches one from its switch or its words", function()
    local cell = view:GetCell("conveniences.repair")
    fire(cell, "OnClick", "LeftButton")
    ctl.Advance(0)
    expect({ ns.DB:Get("modules.Conveniences.repair.enabled"), cell.toggle:GetChecked(), view:GetBand().title:GetText(),
      view:GetSection("tools").header.label:GetText(), view:GetBand().button.label:GetText() })
      .toEqual({ true, true, "1 of " .. select(2, Features:Count()) .. " features on", "TOOLS · 1/16 ON", "Turn everything off" })
  end)

  it("turns a whole section on, then off", function()
    local s = view:GetSection("gathering")
    fire(s.button, "OnClick", "LeftButton")
    ctl.Advance(0)
    local n = #s.features
    expect({ (Features:Count()), s.header.label:GetText(), s.button.label:GetText() })
      .toEqual({ n + 1, "GATHERING AND FISHING · " .. n .. "/" .. n .. " ON", "Turn all off" })
    fire(s.button, "OnClick", "LeftButton")
    ctl.Advance(0)
    expect((Features:Count())).toBe(1)
  end)

  it("turns everything off, and the recommended ones on", function()
    local band = view:GetBand()
    fire(band.button, "OnClick", "LeftButton")
    ctl.Advance(0)
    expect({ (Features:Count()), band.title:GetText() }).toEqual({ 0, "No feature is on" })
    fire(band.button, "OnClick", "LeftButton")
    ctl.Advance(0)
    local known = 0
    for _, id in ipairs(ns.Data.Recommended) do if Features:Get(id) then known = known + 1 end end
    expect({ (Features:Count()), known > 0 }).toEqual({ known, true })
    for _, f in ipairs(Features:List()) do Features:Set(f.id, false) end
  end)

  it("is where the search takes a feature", function()
    MF:Open("InfoBar")
    local found
    for _, e in ipairs(ns.UI.Search:Find("skinnable").settings) do if e.feature == "professions.skinning" then found = e end end
    expect(found.where).toBe("Settings · Features")
    found.go()
    expect({ MF:GetPage(), ns.UI.SettingsPage:GetPage():GetTab() }).toEqual({ "Settings", "features" })
  end)

  it("writes everything in Turkish at once", function()
    ns.Locale:Set("trTR")
    ctl.Advance(0)
    expect({ view:GetBand().title:GetText(), view:GetSection("crafting").header.label:GetText(), view:GetCell("conveniences.repair").label:GetText() })
      .toEqual({ "Hiçbir özellik açık değil", "ZANAAT · 0/" .. #view:GetSection("crafting").features .. " AÇIK", "Otomatik tamir" })
    ns.Locale:Set("enUS")
    expect(ctl.errors).toEqual({})
  end)
end)
