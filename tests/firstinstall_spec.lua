-- The first install (ADR-092, user decision 2026-11-20): CraftBuddy comes ready, with the helpers most players want
-- switched on; the switches that only make sense with a profession follow the character's ("auto"); the welcome
-- window starts on the Classic look and asks no "What do you do?". The other specs start every feature off
-- (tests/stubs/wow.lua, WoW.QUIET); this one boots with the shipped defaults (opts.firstInstall).

local function boot(skills, saved)
  local globals = { UISpecialFrames = {} }
  if skills then
    globals.GetProfessions = function() return skills[1] and 1 or nil, skills[2] and 2 or nil end
    globals.GetProfessionInfo = function(i) local s = skills[i]; return s.name, nil, s.rank, s.max, 0, 0, s.skillLine end
  end
  return T.WoW.Boot({ firstInstall = true, globals = globals, savedVariables = saved and { CraftBuddyDB = saved } or nil })
end

-- The features a first install starts with on (Services/Features ids).
local ON = { "professions.sound", "professions.lure", "professions.guide", "professions.skinning", "professions.tracking",
  "professions.tooltips", "conveniences.glows", "conveniences.repair", "conveniences.junk", "conveniences.food",
  "conveniences.rewards", "conveniences.bars", "conveniences.buttonBin", "infobar.bar" }
-- And those it leaves off.
local OFF = { "professions.autoOpen", "professions.nodes", "professions.minimapRoute", "professions.fishAlerts",
  "professions.disenchantTip", "professions.altDisenchant", "conveniences.loot", "conveniences.duel",
  "conveniences.invite", "conveniences.resurrect", "conveniences.bop", "conveniences.audio", "conveniences.cursor" }

describe("The first install", function()
  local env, ctl, ns = boot(nil, { settings = { language = "enUS" } })
  local Features = ns.Services.Features

  it("starts with the ready set of features on and the rest off", function()
    local on, off = {}, {}
    for _, id in ipairs(ON) do on[#on + 1] = Features:IsOn(id) and id or ("off: " .. id) end
    for _, id in ipairs(OFF) do off[#off + 1] = Features:IsOn(id) and ("on: " .. id) or id end
    expect(on).toEqual(ON)
    expect(off).toEqual(OFF)
    expect((Features:Count())).toBe(#ON)
    expect(ctl.errors).toEqual({})
  end)

  it("sets the other first-install choices", function()
    local P, C = "modules.Professions.", "modules.Conveniences."
    expect({ ns.DB:Get(P .. "oneKey.enabled"), ns.DB:Get(P .. "oneKey.key"), ns.DB:Get(P .. "hud.enabled"),
      ns.DB:Get(P .. "sessions.autoStart"), ns.DB:Get(C .. "glows.quest"), ns.DB:Get(C .. "glows.chest") })
      .toEqual({ true, nil, true, true, true, true })
    expect({ ns.DB:Get(C .. "repair.source"), ns.DB:Get(C .. "quickMenu"), ns.DB:Get(C .. "bars.action1"),
      ns.DB:Get(C .. "bars.xpbar") }).toEqual({ "guildFirst", true, "shown", "shown" })
    expect({ ns.DB:Get("settings.hideInCombat"), ns.DB:Get("settings.navEta"), ns.DB:Get("settings.routes.flightTimes"),
      ns.DB:Get("settings.routes.chat"), ns.DB:Get("settings.navPill"),
      ns.DB:Get("settings.showSupport"), ns.DB:Get("settings.sounds"), ns.DB:Get("settings.minimapButton.hide") })
      .toEqual({ true, true, true, false, "auto", true, true, false })
  end)

  it("puts the Info Bar's clock, FPS, latency, durability, gold, bag space and XP in that order", function()
    expect(ns.Modules.InfoBar.Module:ShownElements())
      .toEqual({ "clock", "fps", "latency", "durability", "money", "bags", "xp" })
  end)

  it("has no Layers module any more", function()
    expect({ ns.ModuleManager:Get("Layers"), ns.Services.Layers, Features:Get("layers.share") }).toEqual({ nil, nil, nil })
  end)
end)

describe("Switches that follow the character's profession", function()
  it("are off for a character without the profession, and on for one with it, until the player sets them", function()
    local _, ctl, ns = boot({ { name = "Mining", rank = 50, max = 75, skillLine = 186 },
      { name = "Enchanting", rank = 30, max = 75, skillLine = 333 } }, { settings = { language = "enUS" } })
    local M, Features, G = ns.Modules.Professions.Module, ns.Services.Features, ns.Modules.Conveniences.Glows
    expect({ G.Switch("ore", true), G.Switch("herb", true), M:Switch("disenchantTip.enabled"),
      M:Switch("altDisenchant.enabled"), Features:IsOn("professions.disenchantTip") }).toEqual({ true, false, true, true, true })
    ns.DB:Set("modules.Conveniences.glows.ore", false) -- the player's own choice wins
    ns.DB:Set("modules.Conveniences.glows.herb", true)
    expect({ G.Switch("ore", true), G.Switch("herb", true) }).toEqual({ false, true })
    expect(ctl.errors).toEqual({})

    local _, _, ns2 = boot(nil, { settings = { language = "enUS" } })
    local M2, G2 = ns2.Modules.Professions.Module, ns2.Modules.Conveniences.Glows
    expect({ G2.Switch("ore", true), G2.Switch("herb", true), M2:Switch("disenchantTip.enabled"),
      ns2.Services.Features:IsOn("professions.altDisenchant") }).toEqual({ false, false, false, false })
  end)
end)

describe("The first login's welcome window", function()
  it("starts on the Classic look, ticked on its step, and asks nothing about features", function()
    local _, ctl, ns = boot(nil, nil)
    local W, Theme = ns.UI.WelcomeDialog, ns.UI.Theme
    local d = W:GetFrame()
    expect({ W:IsShown(), Theme.Current(), ns.DB:Get("settings.theme") }).toEqual({ true, "classic", "classic" })
    d.buttons[1]:GetScript("OnClick")(d.buttons[1], "LeftButton")
    expect({ W:GetStep(), d.themeCards[2].theme, d.themeCards[2].tick:IsShown(), d.next.label:GetText() })
      .toEqual({ 2, "classic", true, "Next" })
    d.next:GetScript("OnClick")(d.next, "LeftButton")
    expect({ W:GetStep(), #W:GetFeatureRows() }).toEqual({ 3, #ON }) -- it shows what is on (4.0)
    d.start:GetScript("OnClick")(d.start, "LeftButton")
    expect({ W:IsShown(), Theme.Current(), (ns.Services.Features:Count()) }).toEqual({ false, "classic", #ON })
    expect(ctl.errors).toEqual({})
  end)

  it("leaves an existing install's look alone", function()
    local _, _, ns = boot(nil, { settings = { theme = "modern" }, hints = { languagePrompt = 1 } })
    expect({ ns.UI.WelcomeDialog:IsShown(), ns.UI.Theme.Current() }).toEqual({ true, "modern" })
  end)
end)
