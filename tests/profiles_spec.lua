-- Profiles (Core/DB.lua, ADR-093, as AceDB-3.0 addons do it): every character uses a profile, Default unless chosen;
-- the profile in use sits where the settings always were, the others wait in CraftBuddyDB.profiles; choosing,
-- copying and resetting take effect after a reload; the language and the data stay the account's. Settings →
-- Profiles shows it.

-- Logs a character in on saved variables (nil: a first install) and returns env, ctl, ns.
local function login(name, saved, char)
  return T.WoW.Boot({ globals = { UISpecialFrames = {}, UnitName = function() return name end,
    GetRealmName = function() return "Forever" end },
    savedVariables = { CraftBuddyDB = saved, CraftBuddyCharDB = char } })
end

describe("Profiles in the saved variables", function()
  it("puts every character on Default until another is chosen", function()
    local env, _, ns = login("Thrall", { settings = { language = "enUS" } })
    expect({ ns.DB:GetProfile(), ns.DB:GetProfiles(), env.CraftBuddyDB.profileKeys["Thrall - Forever"] })
      .toEqual({ "Default", { "Default" }, "Default" })
    expect(ns.DB.CharKey()).toBe("Thrall - Forever")
  end)

  it("moves a character to its own profile after a reload, keeping the others' settings and the language", function()
    local env, ctl, ns = login("Thrall", { settings = { language = "trTR" } })
    ns.DB:Set("settings.sounds", false) -- Default's
    expect(ns.DB:SetProfile("  Raid  ")).toBe("Raid")
    expect({ ns.DB:GetProfile(), ns.DB:HasProfile("Raid"), ns.DB:GetProfiles() }).toEqual({ "Default", true, { "Default", "Raid" } })
    local saved = env.CraftBuddyDB

    -- the reload: Thrall is on Raid, from the defaults, in Turkish still
    local env2, _, ns2 = login("Thrall", saved)
    expect({ ns2.DB:GetProfile(), ns2.DB:Get("settings.sounds"), ns2.Locale:Get(), ns2.DB:ProfileUsers("Raid") })
      .toEqual({ "Raid", true, "trTR", 1 })
    ns2.DB:Set("settings.hideInCombat", true)

    -- another character: Default, as Thrall left it
    local env3, _, ns3 = login("Jaina", env2.CraftBuddyDB)
    expect({ ns3.DB:GetProfile(), ns3.DB:Get("settings.sounds"), ns3.DB:Get("settings.hideInCombat") })
      .toEqual({ "Default", false, false })
    expect(env3.CraftBuddyDB.profiles.Raid.settings.hideInCombat).toBe(true)

    -- and Thrall again: Raid as he left it
    local _, _, ns4 = login("Thrall", env3.CraftBuddyDB)
    expect({ ns4.DB:GetProfile(), ns4.DB:Get("settings.hideInCombat"), ns4.DB:Get("settings.sounds") }).toEqual({ "Raid", true, true })
    expect(ctl.errors).toEqual({})
  end)

  it("copies another profile into the one in use, resets it, and deletes one no one is on", function()
    local env, _, ns = login("Thrall", { settings = { language = "enUS" } })
    ns.DB:Set("settings.sounds", false)
    ns.DB:SetProfile("Alt")
    local env2, _, ns2 = login("Thrall", env.CraftBuddyDB) -- on Alt now
    expect(ns2.DB:CopyProfile("Alt")).toBe(false) -- itself
    expect(ns2.DB:CopyProfile("Default")).toBe(true)
    local _, _, ns3 = login("Thrall", env2.CraftBuddyDB)
    expect({ ns3.DB:GetProfile(), ns3.DB:Get("settings.sounds"), ns3.DB:Get("settings.language") }).toEqual({ "Alt", false, "enUS" })
    ns3.DB:ResetProfile()
    local env4, _, ns4 = login("Thrall", ns3.DB.global)
    expect({ ns4.DB:Get("settings.sounds"), ns4.DB:Get("settings.language") }).toEqual({ true, "enUS" })
    expect({ ns4.DB:DeleteProfile("Alt"), ns4.DB:DeleteProfile("Default") }).toEqual({ false, false }) -- in use; Default
    ns4.DB:SetProfile("Default")
    local _, _, ns5 = login("Thrall", env4.CraftBuddyDB)
    expect({ ns5.DB:DeleteProfile("Alt"), ns5.DB:GetProfiles(), ns5.DB.global.profileKeys["Thrall - Forever"] })
      .toEqual({ true, { "Default" }, "Default" })
  end)

  it("takes a name only when there is one left after trimming", function()
    local _, _, ns = login("Thrall", { settings = { language = "enUS" } })
    expect({ ns.DB.CleanProfileName("   "), ns.DB.CleanProfileName(nil), ns.DB.CleanProfileName(" a|b ") })
      .toEqual({ nil, nil, "ab" })
    expect(#ns.DB.CleanProfileName(string.rep("x", 80))).toBe(ns.DB.PROFILE_NAME_MAX)
    expect(ns.DB:SetProfile("  ")).toBeNil()
  end)
end)

describe("Settings → Profiles", function()
  local env, ctl, ns = login("Thrall", { settings = { language = "enUS" }, profiles = { Raid = {} },
    profileKeys = { ["Jaina - Forever"] = "Raid" } })
  local MF, SettingsPage = ns.UI.MainFrame, ns.UI.SettingsPage
  local function fire(frame, script, ...) return frame:GetScript(script)(frame, ...) end
  local function texts(options)
    local out = {}
    for i, o in ipairs(options) do out[i] = o.text or ns.L[o.textKey] end
    return out
  end
  local page

  it("lists the profiles, the one in use and how many characters are on it", function()
    MF:Open("Settings")
    page = SettingsPage:GetPage()
    page:SelectTab("profiles")
    ctl.Advance(0)
    expect(page:GetCard("profiles").overline:GetText()).toBe("PROFILES")
    expect({ texts(page:GetRow("SETTING_PROFILE").control.options), page:GetRow("SETTING_PROFILE").control.label:GetText(),
      page:GetRow("SETTING_PROFILE_USERS").control:GetText() }).toEqual({ { "Default", "Raid" }, "Default", "1" })
    expect(texts(page:GetRow("SETTING_PROFILE_COPY").control.options)).toEqual({ "Choose a profile…", "Raid" })
    expect(texts(page:GetRow("SETTING_PROFILE_DELETE").control.options)).toEqual({ "Choose a profile…", "Raid" })
  end)

  it("makes a new profile from its name and reloads; an empty name only says so", function()
    local input = page:GetRow("SETTING_PROFILE_NEW").control
    input.box:SetText("   ")
    fire(input.button, "OnClick", "LeftButton")
    expect({ ctl.reloaded, ctl.ChatText() }).toEqual({ false, ctl.ChatText() })
    expect(ctl.ChatText()).toContain("Type a name for the profile first.")
    input.box:SetText("Gathering")
    fire(input.button, "OnClick", "LeftButton")
    -- Forever blocks ReloadUI from an addon (user report 2026-11-22): a secure /reload button asks for it
    expect({ ctl.reloaded, ns.DB.global.profileKeys["Thrall - Forever"], ns.DB:HasProfile("Gathering"),
      ns.UI.SettingsPage.ReloadWanted() }).toEqual({ false, "Gathering", true, true })
    expect(ctl.ChatText()).toContain("New profile: Gathering. Reload the interface to use it.")
    local button = env.CraftBuddyReloadButton
    expect({ button ~= nil, button and button:GetAttribute("type"), button and button:GetAttribute("macrotext") })
      .toEqual({ true, "macro", "/reload" })
    -- it follows its row's strata and level while it shows (user report 2026-11-22: it did not show, under the window)
    local own
    for _, r in ipairs(page:GetCard("profiles").rows) do if r.custom and r.custom.button then own = r.custom.button end end
    own:Hide() -- laid out while its row was hidden
    fire(own.owner, "OnUpdate", 0)
    expect(own:IsShown()).toBe(true)
    own.owner:SetFrameLevel(40) -- the window was raised
    fire(own, "OnUpdate", 0)
    local window = own.owner
    while window:GetParent() and window:GetParent() ~= env.UIParent do window = window:GetParent() end
    expect({ own:IsShown(), own:GetFrameLevel() >= 50, own:GetFrameLevel() >= window:GetFrameLevel() + 100,
      own:GetFrameStrata() == window:GetFrameStrata() }).toEqual({ true, true, true, true })
  end)

  it("deletes a profile from its list, and its characters go back to Default", function()
    ns.DB.global.profileKeys["Thrall - Forever"] = "Default"
    local delete = page:GetRow("SETTING_PROFILE_DELETE")
    delete.def.set("Raid")
    ctl.Advance(0)
    expect({ ns.DB:HasProfile("Raid"), ns.DB.global.profileKeys["Jaina - Forever"] }).toEqual({ false, nil })
    expect(ctl.ChatText()).toContain("Profile Raid deleted.")
  end)

  it("writes the profile words in Turkish, Default as Varsayılan", function()
    ns.Locale:Set("trTR")
    ctl.Advance(0)
    expect({ page:GetRow("SETTING_PROFILE").label:GetText(), page:GetRow("SETTING_PROFILE").control.label:GetText() })
      .toEqual({ "Kullanılan profil", "Varsayılan" })
    ns.Locale:Set("enUS")
    expect(ctl.errors).toEqual({})
  end)
end)
