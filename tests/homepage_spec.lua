-- Services/Features and UI/Shell/HomePage (P23-13, 25 §5.1, §6.1): the feature switches the modules
-- register, presets applied by id, Overview's feature grid, the first open of a session landing on
-- Overview (S3-C), and both languages.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local MF, Features = ns.UI.MainFrame, ns.Services.Features

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local ALL = { "professions.sound", "professions.lure", "professions.guide", "professions.skinning", "professions.tracking",
  "infobar.bar", "conveniences.repair", "conveniences.junk", "conveniences.food", "conveniences.loot", "conveniences.bop",
  "conveniences.duel", "conveniences.invite", "conveniences.resurrect" }

describe("Features registry", function()
  it("lists every module's switches in sidebar order, all off", function()
    local ids = {}
    for i, f in ipairs(Features:List()) do ids[i] = f.id end
    expect(ids).toEqual(ALL)
    expect({ Features:Count() }).toEqual({ 0, 14 })
    expect({ Features:Get("infobar.bar").page, Features:Get("professions.tracking").icon }).toEqual({ "InfoBar", "spark" })
  end)

  it("switches a feature through its module's own setting, and applies a preset by id", function()
    Features:Set("conveniences.repair", true)
    expect(ns.DB:Get("modules.Conveniences.repair.enabled")).toBe(true)
    expect(Features:Apply({ "professions.skinning", "nope", "professions.tracking" })).toBe(2)
    expect({ ns.DB:Get("modules.Professions.skinning.enabled"), ns.DB:Get("modules.Professions.tracking.enabled"), (Features:Count()) })
      .toEqual({ true, true, 3 })
    for _, id in ipairs({ "conveniences.repair", "professions.skinning", "professions.tracking" }) do Features:Set(id, false) end
  end)

  it("drops a module's features while it is off", function()
    ns.ModuleManager:SetEnabled("Professions", false)
    expect({ Features:Get("professions.sound"), select(2, Features:Count()) }).toEqual({ nil, 9 })
    ns.ModuleManager:SetEnabled("Professions", true)
    expect(select(2, Features:Count())).toBe(14)
  end)
end)

describe("Overview", function()
  local page

  it("is where the first open of a session lands", function()
    MF:Open()
    page = ns.UI.HomePage:GetPage()
    expect({ MF:GetPage(), page:IsShown(), page.title:GetText() }).toEqual({ "Home", true, "Overview" })
    MF:Open("Conveniences")
    MF:Close()
    MF:Open() -- later in the session: the last page
    expect(MF:GetPage()).toBe("Conveniences")
    MF:Open("Home")
  end)

  it("lists every feature with its switch and its page, counted in the heading", function()
    local tiles = page:Tiles("feature")
    expect({ #tiles, tiles[7].name:GetText(), tiles[7].where:GetText(), tiles[7].switch:GetChecked(), tiles[1].name:GetText() })
      .toEqual({ 14, "Auto-repair", "Conveniences", false, "Sound enhancer" })
    expect(page.headers.OVERVIEW_FEATURES.label:GetText()).toBe("FEATURES · 0/14 ON")
    fire(tiles[7].switch, "OnClick")
    ctl.Advance(0)
    expect({ ns.DB:Get("modules.Conveniences.repair.enabled"), page.headers.OVERVIEW_FEATURES.label:GetText() })
      .toEqual({ true, "FEATURES · 1/14 ON" })
    local bar
    for _, t in ipairs(tiles) do if t.feature.id == "infobar.bar" then bar = t end end
    fire(bar, "OnClick", "LeftButton")
    expect(MF:GetPage()).toBe("InfoBar")
    MF:Open("Home")
  end)

  it("writes everything in Turkish at once", function()
    ns.Locale:Set("trTR")
    ctl.Advance(0)
    expect({ page.title:GetText(), page.headers.OVERVIEW_FEATURES.label:GetText(), page:Tiles("feature")[7].name:GetText() })
      .toEqual({ "Genel bakış", "ÖZELLİKLER · 1/14 AÇIK", "Otomatik tamir" })
    ns.Locale:Set("enUS")
    expect(ctl.errors).toEqual({})
  end)
end)

describe("HomePage.Pure", function()
  it("splits a width into columns with gaps, whole pixels", function()
    expect({ ns.UI.HomePage.Pure.Column(520, 4, 8), ns.UI.HomePage.Pure.Column(520, 3, 8) }).toEqual({ 124, 168 })
  end)
end)
