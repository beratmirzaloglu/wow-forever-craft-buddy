-- UI/Shell/LayoutMode (P23-15, 25 §8): every declared place at once. A frame that is up is edited where
-- it is, one that is not shows as a named placeholder; a drop snaps to the grid when it is on; right-click
-- and Reset all put places back; Done, ESC and combat end it and it does not start in combat. Opened from
-- /craftbuddy move and the minimap button's menu.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local LayoutMode, Movable, MF = ns.UI.LayoutMode, ns.UI.Movable, ns.UI.MainFrame

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function keys()
  local out = {}
  for i, decl in ipairs(Movable:Declared()) do out[i] = decl.key end
  return out
end

local function run(msg)
  local before = #ctl.chat
  env.SlashCmdList.CRAFTBUDDY(msg)
  return table.concat(ctl.chat, "\n", before + 1)
end

describe("LayoutMode.Pure.Snap", function()
  it("rounds an offset to the nearest grid line, both ways from the centre", function()
    local Snap = LayoutMode.Pure.Snap
    expect({ Snap(0), Snap(15), Snap(17), Snap(-15), Snap(-20), Snap(50, 10) }).toEqual({ 0, 0, 32, 0, -32, 50 })
  end)
end)

describe("LayoutMode", function()
  it("knows every place CraftBuddy puts something on the screen", function()
    local list = keys()
    for _, key in ipairs({ "settings.toastPlace", "modules.Professions.trackingPlace", "modules.InfoBar.place",
      "modules.Professions.hudPlace", "navPill" }) do
      expect(list).toContain(key)
    end
  end)

  it("edits a frame that is up and shows a placeholder for one that is not", function()
    ns.DB:Set("modules.InfoBar.bar.enabled", true)
    ctl.Advance(0)
    local bar = Movable:Frame("modules.InfoBar.place")
    expect(bar ~= nil and bar:IsShown()).toBe(true)
    expect(LayoutMode:Start()).toBe(true)
    expect({ LayoutMode:IsActive(), bar:IsEditing(), LayoutMode:GetPlaceholder("modules.InfoBar.place") })
      .toEqual({ true, true, nil })
    local ph = LayoutMode:GetPlaceholder("modules.Professions.trackingPlace")
    expect({ ph:IsShown(), ph.label:GetText(), ph.glyph.craftbuddyToken }).toEqual({ true, "Tracking reminder", "accent" })
    expect({ ph:GetPoint(1) }).toEqual({ "CENTER", env.UIParent, "CENTER", 0, 120 })
    expect(LayoutMode:GetPlaceholder("settings.toastPlace").label:GetText()).toBe("Reminder notes")
    local tip = ph.craftbuddyTooltip(ph)
    expect({ tip[1][1], tip[2][1] }).toEqual({ "Tracking reminder", ns.L.LAYOUT_PLACEHOLDER_TIP })
    local strip = LayoutMode:GetBar()
    expect({ strip:IsShown(), strip.title:GetText(), strip.hint:GetText(), strip.done.label:GetText() })
      .toEqual({ true, "Layout mode", "Drag: move · Right-click: reset", "Done" })
    expect(env.UISpecialFrames).toContain(LayoutMode.BAR_NAME)
  end)

  it("keeps where a placeholder is dropped and moves the frame there too", function()
    local ph = LayoutMode:GetPlaceholder("modules.Professions.trackingPlace")
    ph:ClearAllPoints()
    ph:SetPoint("TOPLEFT", env.UIParent, "BOTTOMLEFT", 100.4, 300.6)
    fire(ph, "OnDragStart")
    fire(ph, "OnDragStop")
    local db = env.CraftBuddyDB.modules.Professions.trackingPlace
    expect({ db.point, db.relPoint, db.x, db.y }).toEqual({ "TOPLEFT", "BOTTOMLEFT", 100, 301 })
  end)

  it("snaps a drop to the grid from the screen's centre when the grid is on", function()
    local strip = LayoutMode:GetBar()
    fire(strip.grid, "OnClick", "LeftButton")
    expect(ns.DB:Get("settings.layoutGrid")).toBe(true)
    local ph = LayoutMode:GetPlaceholder("modules.Professions.trackingPlace")
    env.UIParent.GetCenter = function() return 500, 400 end
    ph.GetCenter = function() return 517, 380 end
    fire(ph, "OnDragStop")
    expect({ ph:GetPoint(1) }).toEqual({ "CENTER", env.UIParent, "CENTER", 32, -32 })
    local db = env.CraftBuddyDB.modules.Professions.trackingPlace
    expect({ db.point, db.relPoint, db.x, db.y }).toEqual({ "CENTER", "CENTER", 32, -32 })
    -- a frame that is up snaps too
    local bar = Movable:Frame("modules.InfoBar.place")
    bar.GetCenter = function() return 470, 90 end
    fire(bar, "OnDragStart")
    fire(bar, "OnDragStop")
    db = env.CraftBuddyDB.modules.InfoBar.place
    expect({ db.point, db.x, db.y }).toEqual({ "CENTER", -32, -320 })
    fire(strip.grid, "OnClick", "LeftButton")
    expect(ns.DB:Get("settings.layoutGrid")).toBe(false)
  end)

  it("puts a place back on right-click, and all of them with Reset all", function()
    local ph = LayoutMode:GetPlaceholder("modules.Professions.trackingPlace")
    fire(ph, "OnClick", "RightButton")
    local db = env.CraftBuddyDB.modules.Professions.trackingPlace
    expect({ db.point, db.x, db.y }).toEqual({ "CENTER", 0, 120 })
    expect({ ph:GetPoint(1) }).toEqual({ "CENTER", env.UIParent, "CENTER", 0, 120 })
    ns.DB:Set("navPill", { point = "TOP", relPoint = "TOP", x = 5, y = -5, locked = true })
    fire(LayoutMode:GetBar().reset, "OnClick", "LeftButton")
    local pill = env.CraftBuddyDB.navPill
    local d = ns.UI.NavPill.DEFAULT_PLACE
    expect({ pill.point, pill.x, pill.y, pill.locked }).toEqual({ d.point, d.x, d.y, true })
    local bar = env.CraftBuddyDB.modules.InfoBar.place
    expect({ bar.x, bar.y }).toEqual({ ns.Modules.InfoBar.Bar.DEFAULT_PLACE.x, ns.Modules.InfoBar.Bar.DEFAULT_PLACE.y })
  end)

  it("ends with Done: editing off, placeholders and the bar gone", function()
    fire(LayoutMode:GetBar().done, "OnClick", "LeftButton")
    expect({ LayoutMode:IsActive(), Movable:Frame("modules.InfoBar.place"):IsEditing(),
      LayoutMode:GetPlaceholder("modules.Professions.trackingPlace"):IsShown(), LayoutMode:GetBar():IsShown() })
      .toEqual({ false, false, false, false })
  end)

  it("ends with ESC and when combat starts, and does not start in combat", function()
    LayoutMode:Start()
    LayoutMode:GetBar():Hide() -- ESC closes UISpecialFrames
    expect(LayoutMode:IsActive()).toBe(false)
    LayoutMode:Start()
    ctl.inCombat = true
    ctl.Fire("PLAYER_REGEN_DISABLED")
    expect({ LayoutMode:IsActive(), LayoutMode:GetBar():IsShown() }).toEqual({ false, false })
    local before = #ctl.chat
    expect(LayoutMode:Start()).toBe(false)
    expect(table.concat(ctl.chat, "\n", before + 1)).toContain("Layout mode cannot start in combat.")
    ctl.inCombat = false
  end)

  it("opens from /craftbuddy move", function()
    expect(run("help")).toContain("Layout mode: move everything CraftBuddy puts on the screen")
    run("move")
    expect(LayoutMode:IsActive()).toBe(true)
    run("move")
    expect(LayoutMode:IsActive()).toBe(false)
  end)

  it("writes the bar and the placeholders in the new language", function()
    LayoutMode:Start()
    ns.Locale:Set("trTR")
    local strip = LayoutMode:GetBar()
    expect({ strip.title:GetText(), strip.hint:GetText(), strip.reset.label:GetText(), strip.grid.label:GetText(),
      LayoutMode:GetPlaceholder("modules.Professions.trackingPlace").label:GetText() })
      .toEqual({ "Yerleşim modu", "Sürükle: taşı · Sağ tık: sıfırla", "Hepsini sıfırla", "Izgara", "Takip hatırlatıcısı" })
    ns.Locale:Set("enUS")
    LayoutMode:Stop()
    expect(#ctl.errors).toBe(0)
  end)
end)
