-- UI/Shell/Search (P23-17, 25 §10): matching that ignores case and Turkish letters, the index (settings of
-- every page, reminders, pages and tabs), the header box and its list (↑ ↓, Enter, ESC), going to a setting
-- (its page or tab, the row lit), /craftbuddy search and /craftbuddy ara, and both languages.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local MF, Search = ns.UI.MainFrame, ns.UI.Search
local Pure = Search.Pure

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function texts(list)
  local out = {}
  for i, e in ipairs(list) do out[i] = e.text .. (e.where and (" | " .. e.where) or "") end
  return out
end

local function items()
  local out = {}
  for _, row in ipairs(Search:GetFlyout():GetItemRows()) do
    if row:IsShown() then out[#out + 1] = row.label:GetText() end
  end
  return out
end

local function run(msg)
  local before = #ctl.chat
  env.SlashCmdList.CRAFTBUDDY(msg)
  return table.concat(ctl.chat, "\n", before + 1)
end

describe("Search.Pure", function()
  it("folds case and Turkish letters, squeezing spaces", function()
    expect({ Pure.Fold("TAMİR"), Pure.Fold("  Çanta   Yeri "), Pure.Fold("Işık"), Pure.Fold("Güneş Öğütücü") })
      .toEqual({ "tamir", "canta yeri", "isik", "gunes ogutucu" })
  end)

  it("scores the whole query in the name above words found anywhere", function()
    expect({ Pure.Score("repair", "Repair"), Pure.Score("rep", "Repair kit"), Pure.Score("kit", "Repair kit"),
      Pure.Score("pai", "Repair"), Pure.Score("kit repair", "Repair kit"), Pure.Score("gold", "Repair", "Pays with gold"),
      Pure.Score("zzz", "Repair", "Pays with gold") })
      .toEqual({ 100, 80, 60, 40, 20, 2, nil })
  end)

  it("ranks the better matches first, at most max, in index order on a tie", function()
    local list = { { text = "Sell junk" }, { text = "Repair" }, { text = "Auto-repair" }, { text = "Repair costs", desc = "x" },
      { text = "Other", desc = "repair from the guild bank" } }
    expect(texts(Pure.Rank(list, "REPAIR", 3))).toEqual({ "Repair", "Repair costs", "Auto-repair" })
    expect(#Pure.Rank(list, "repair", 9)).toBe(4)
  end)
end)

describe("Search", function()
  it("sits in the sidebar under the brand", function()
    MF:Open()
    local window = MF:GetWindow()
    local box = Search:GetBox()
    expect({ window.search == box, box.hint:GetText(), select(2, box:GetPoint(1)) == ns.UI.Sidebar:GetBrand() })
      .toEqual({ true, "Search or go", true })
  end)

  it("finds settings on card pages, Settings and Reminders, with their page", function()
    local found = Search:Find("repair")
    expect(texts(found.settings)).toContain("Auto-repair | Conveniences")
    expect(texts(Search:Find("shown for").settings)).toContain("Shown for | Reminders")
    expect(texts(Search:Find("waypoint").settings)).toContain("Waypoint | Settings · Map and route")
    expect(found.nearest).toBeNil()
    expect(#Search:Find("r").settings).toBe(0) -- one letter looks nothing up
  end)

  it("offers to go to a town with a flight master, and goes there", function()
    local found = Search:Find("stormwind")
    expect(found.places[1].text).toBe("Stormwind, Elwynn")
    local set
    ns.Services.Waypoints.Set = function(_, spawn, title) set = { spawn.m, title } end
    found.places[1].go()
    expect(set).toEqual({ 1453, "Stormwind, Elwynn" })
  end)

  it("finds pages and hub tabs", function()
    expect(texts(Search:Find("notif").pages)).toContain("Notifications | Reminders")
    expect(texts(Search:Find("info bar").pages)).toContain("Info Bar")
    expect(texts(Search:Find("map").pages)).toContain("Map and route | Settings")
  end)

  it("lists results under the box as you type, ↑ ↓ choosing and Enter going there", function()
    MF:Open("Settings")
    local box = Search:GetBox()
    box.edit:SetText("auto-repair")
    fire(box.edit, "OnTextChanged", true)
    ctl.Advance(0.2)
    local fly = Search:GetFlyout()
    expect({ fly:IsOpen(), items()[1] }).toEqual({ true, "Auto-repair" })
    local results, selected = Search:GetResults()
    expect({ results[1].text, selected }).toEqual({ "Auto-repair", 1 })
    fire(box.edit, "OnArrowPressed", "DOWN")
    expect(select(2, Search:GetResults())).toBe(2)
    fire(box.edit, "OnArrowPressed", "UP")
    expect(select(2, Search:GetResults())).toBe(1)
    fire(box.edit, "OnEnterPressed")
    expect({ MF:GetPage(), fly:IsOpen(), box:GetText() }).toEqual({ "Conveniences", false, "" })
    local page = ns.Modules.Conveniences.Page:GetFrame()
    expect(page:GetCard("repair") ~= nil).toBe(true)
  end)

  it("closes the list on ESC first, then clears the box", function()
    local box = Search:GetBox()
    box:SetText("threat")
    local fly = Search:GetFlyout()
    expect(fly:IsOpen()).toBe(true)
    fire(box.edit, "OnEscapePressed")
    expect({ fly:IsOpen(), box:GetText() }).toEqual({ false, "threat" })
    fire(box.edit, "OnEscapePressed")
    expect(box:GetText()).toBe("")
  end)

  it("opens a setting on a Settings tab", function()
    local entry
    for _, e in ipairs(Search:Find("waypoint").settings) do if e.text == "Waypoint" then entry = e end end
    Search:Go(entry)
    expect({ MF:GetPage(), ns.UI.SettingsPage:GetPage():GetTab() }).toEqual({ "Settings", "map" })
  end)

  it("says when nothing is found", function()
    Search:GetBox():SetText("qqqq")
    expect(items()).toEqual({ "Nothing found for “qqqq”" })
    Search:GetBox():SetText("")
    expect(Search:GetFlyout():IsOpen()).toBe(false)
  end)

  it("opens from /craftbuddy search and /craftbuddy ara", function()
    expect(run("help")).toContain("Search settings and pages (/craftbuddy search repair)")
    MF:Close()
    run("search threat")
    expect({ MF:IsShown(), Search:GetBox():GetText(), Search:GetFlyout():IsOpen() }).toEqual({ true, "threat", true })
    run("ara tamir")
    expect(Search:GetBox():GetText()).toBe("tamir")
    Search:GetBox():SetText("")
  end)

  it("looks things up in Turkish, letters folded", function()
    ns.Locale:Set("trTR")
    expect(texts(Search:Find("tamır").settings)).toContain("Otomatik tamir | Kolaylıklar")
    expect(texts(Search:Find("EKRANDA KALMA").settings)).toContain("Ekranda kalma süresi | Hatırlatıcılar")
    expect(Search:GetBox().hint:GetText()).toBe("Ara veya git")
    Search:GetBox():SetText("bilgi çub")
    expect(texts(Search:Find("bilgi çub").pages)[1]).toBe("Bilgi çubuğu")
    expect(items()).toContain("Bilgi çubuğu")
    Search:GetBox():SetText("")
    ns.Locale:Set("enUS")
    expect(ctl.errors).toEqual({})
  end)
end)

describe("Search: towns of both sides", function()
  it("finds Orgrimmar too, the player's side first", function()
    local found = ns.UI.Search:Find("orgrimmar")
    expect(#found.places > 0).toBe(true)
    expect(found.places[1].text:find("Orgrimmar", 1, true) ~= nil).toBe(true)
  end)
end)
