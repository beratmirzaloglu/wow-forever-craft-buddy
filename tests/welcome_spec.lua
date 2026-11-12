-- UI/Shell/WelcomeDialog (P7-5, P23-14, docs/04-UI-UX.md §4.8, 11 §2, 07 §6, 25 §7): the bilingual
-- first-login question, the choice applied at once, the second step (how to use CraftBuddy: the presets),
-- closing without a choice (English, asked once more), the tracking menu hint once per account, and a
-- language chosen elsewhere.

local function login(saved)
  local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} }, savedVariables = { CraftBuddyDB = saved } })
  return env, ctl, ns
end

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function chatSince(ctl, before)
  return table.concat(ctl.chat, "\n", before + 1)
end

local HINT_EN = "Open CraftBuddy with /craftbuddy or the minimap button; right-click the button for the quick menu."
local HINT_TR = "CraftBuddy'yi /craftbuddy ile veya minimap butonundan açabilirsin; hızlı menü için butona sağ tıkla."

describe("WelcomeDialog", function()
  it("asks on a first login, in both languages at once", function()
    local env, ctl, ns = login(nil)
    local W = ns.UI.WelcomeDialog
    local d = W:GetFrame()
    expect({ W:IsShown(), ns.DB:Get("hints.languagePrompt"), ns.DB:Get("settings.language") }).toEqual({ true, 1, nil })
    expect({ d.title:GetText(), d.subtitle:GetText(), d.buttons[2].label:GetText(), d.buttons[1].label:GetText() })
      .toEqual({ "Welcome to CraftBuddy", "CraftBuddy'ye hoş geldin", "Türkçe", "English" })
    expect({ d.footers[1]:GetText(), d.footers[2]:GetText() })
      .toEqual({ "You can change this anytime in Settings.", "Ayarlar'dan istediğin zaman değiştirebilirsin." })
    expect({ d.buttons[1].variant, d.buttons[2].variant }).toEqual({ "primary", "secondary" }) -- English is the default
    expect({ d:GetWidth(), d.buttons[2]:GetHeight(), d.buttons[2]:GetWidth() }).toEqual({ 360, 40, 150 })
    expect(table.concat(ctl.chat, "\n")).never.toContain(HINT_EN)
    local special = false
    for _, name in ipairs(env.UISpecialFrames) do if name == "CraftBuddyWelcomeDialog" then special = true end end
    expect(special).toBe(false) -- ESC does not dismiss the question
  end)

  it("draws an accent rim on the hovered choice", function()
    local _, _, ns = login(nil)
    local b = ns.UI.WelcomeDialog:GetFrame().buttons[2]
    fire(b, "OnEnter")
    expect(b.border.craftbuddyToken).toBe("accent")
    fire(b, "OnLeave")
    expect(b.border.craftbuddyToken).toBe("border.strong")
  end)

  it("applies the choice at once and asks, in that language, how to use CraftBuddy", function()
    local _, ctl, ns = login(nil)
    local W = ns.UI.WelcomeDialog
    local before = #ctl.chat
    local d = W:GetFrame()
    fire(d.buttons[2], "OnClick", "LeftButton")
    expect({ W:IsShown(), W:GetStep(), ns.Locale:Get(), ns.DB:Get("settings.language"), ns.DB:Get("hints.welcome") })
      .toEqual({ true, 2, "trTR", "trTR", false }) -- the hint waits for Start
    expect({ d.presetTitle:GetText(), d.options[2].title:GetText(), d.options[2].badge.label:GetText(), d.preset, d:GetWidth() })
      .toEqual({ "CraftBuddy'yi nasıl kullanmak istersin?", "Önerilen", "ÖNERİLEN", "recommended", 420 })
    expect({ d.buttons[2]:IsShown(), d.title:IsShown(), d.start.label:GetText(), d.back.label:GetText(), d.note:IsShown() })
      .toEqual({ false, false, "Başla", "Geri", true })
    fire(d.start, "OnClick", "LeftButton")
    expect({ W:IsShown(), ns.DB:Get("hints.welcome"), ns.DB:Get("hints.preset") }).toEqual({ false, true, "recommended" })
    expect(chatSince(ctl, before)).toContain(HINT_TR)
    -- Recommended: five features on, nothing else
    expect({ ns.DB:Get("modules.Conveniences.repair.enabled"), ns.DB:Get("modules.Conveniences.junk.enabled"),
      ns.DB:Get("modules.Professions.guide.enabled"), ns.DB:Get("modules.Professions.skinning.enabled"),
      ns.DB:Get("modules.Professions.tracking.enabled"), ns.DB:Get("modules.InfoBar.bar.enabled") })
      .toEqual({ true, true, true, true, true, false })
  end)

  it("changes nothing with Simple, and opens Settings with I'll choose", function()
    local _, _, ns = login(nil)
    local d = ns.UI.WelcomeDialog:GetFrame()
    fire(d.buttons[1], "OnClick", "LeftButton")
    fire(d.options[1], "OnClick", "LeftButton")
    expect({ d.preset, d.note:IsShown(), d.options[1].dot:IsShown(), d.options[2].dot:IsShown() }).toEqual({ "simple", false, true, false })
    fire(d.start, "OnClick", "LeftButton")
    expect({ (ns.Services.Features:Count()), ns.UI.MainFrame:IsShown() }).toEqual({ 0, false })

    local _, _, ns2 = login(nil)
    local d2 = ns2.UI.WelcomeDialog:GetFrame()
    fire(d2.buttons[1], "OnClick", "LeftButton")
    fire(d2.options[3], "OnClick", "LeftButton")
    fire(d2.start, "OnClick", "LeftButton")
    expect({ ns2.UI.MainFrame:IsShown(), ns2.UI.MainFrame:GetPage(), (ns2.Services.Features:Count()) }).toEqual({ true, "Settings", 0 })
  end)

  it("goes back to the language, and ✕ on the second step keeps the language without a preset", function()
    local _, ctl, ns = login(nil)
    local W = ns.UI.WelcomeDialog
    local d = W:GetFrame()
    fire(d.buttons[1], "OnClick", "LeftButton")
    fire(d.back, "OnClick", "LeftButton")
    expect({ W:GetStep(), d.buttons[2]:IsShown(), d.start:IsShown(), d:GetWidth() }).toEqual({ 1, true, false, 360 })
    fire(d.buttons[1], "OnClick", "LeftButton")
    fire(d.close, "OnClick", "LeftButton")
    expect({ W:IsShown(), ns.DB:Get("settings.language"), (ns.Services.Features:Count()), ns.DB:Get("hints.welcome") })
      .toEqual({ false, "enUS", 0, true })
    expect(#ctl.errors).toBe(0)
  end)

  it("keeps English after ✕ and asks once more on the next login, then never", function()
    local env, ctl, ns = login(nil)
    local before = #ctl.chat
    fire(ns.UI.WelcomeDialog:GetFrame().close, "OnClick", "LeftButton")
    expect({ ns.UI.WelcomeDialog:IsShown(), ns.Locale:Get(), ns.DB:Get("settings.language") }).toEqual({ false, "enUS", nil })
    expect(chatSince(ctl, before)).toContain(HINT_EN)
    local saved = env.CraftBuddyDB

    local env2, ctl2, ns2 = login(saved)
    expect({ ns2.UI.WelcomeDialog:IsShown(), ns2.DB:Get("hints.languagePrompt") }).toEqual({ true, 2 })
    expect(table.concat(ctl2.chat, "\n")).never.toContain(HINT_EN) -- given once already
    fire(ns2.UI.WelcomeDialog:GetFrame().close, "OnClick", "LeftButton")

    local _, _, ns3 = login(env2.CraftBuddyDB)
    expect({ ns3.UI.WelcomeDialog:IsShown(), ns3.UI.WelcomeDialog:GetFrame(), ns3.Locale:Get() }).toEqual({ false, nil, "enUS" })
  end)

  it("does not ask a user who has a language, who gets the hint once after the loaded line", function()
    local env, ctl, ns = login({ settings = { language = "trTR" } })
    expect({ ns.UI.WelcomeDialog:GetFrame(), ns.Locale:Get() }).toEqual({ nil, "trTR" })
    local all = table.concat(ctl.chat, "\n")
    expect(all).toContain(HINT_TR)
    expect(all:find("v" .. ns.version, 1, true) < all:find(HINT_TR, 1, true)).toBe(true)
    local _, ctl2 = login(env.CraftBuddyDB)
    expect(table.concat(ctl2.chat, "\n")).never.toContain(HINT_TR)
  end)

  it("takes a language chosen elsewhere as the answer", function()
    local env, ctl, ns = login(nil)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY("lang tr")
    expect({ ns.UI.WelcomeDialog:IsShown(), ns.UI.WelcomeDialog:GetStep(), ns.DB:Get("settings.language") }).toEqual({ true, 2, "trTR" })
    fire(ns.UI.WelcomeDialog:GetFrame().start, "OnClick", "LeftButton")
    expect(chatSince(ctl, before)).toContain(HINT_TR)
  end)

  it("follows the long text test while open, without closing or new frames", function()
    local env, _, ns = login(nil)
    local d = ns.UI.WelcomeDialog:GetFrame()
    local title, footer, height = d.title, d.footers[2], d:GetHeight()
    env.SlashCmdList.CRAFTBUDDY("debug locale long")
    expect({ ns.UI.WelcomeDialog:IsShown(), d.title:GetText(), d.subtitle:GetText() })
      .toEqual({ true, "[!! Welcome to CraftBuddy ~~~~~~~~ !!]", "[!! CraftBuddy'ye hoş geldin ~~~~~~~~~ !!]" })
    expect({ d.buttons[2].label:GetText(), d.buttons[1].label:GetText(), d.footers[1]:GetText() })
      .toEqual({ "[!! Türkçe ~~~ !!]", "[!! English ~~~ !!]", ns.Locale.PseudoText("You can change this anytime in Settings.") })
    expect({ d.title == title, d.footers[2] == footer, #d.buttons, #d.footers }).toEqual({ true, true, 2, 2 })
    expect({ d.footers[2]:GetNumPoints(), d.buttons[1]:GetNumPoints(), d:GetHeight() }).toEqual({ 1, 1, height })
    env.SlashCmdList.CRAFTBUDDY("debug locale long")
    expect({ ns.UI.WelcomeDialog:IsShown(), d.title:GetText(), d.buttons[2].label:GetText() })
      .toEqual({ true, "Welcome to CraftBuddy", "Türkçe" })
  end)

  it("stays open through the long text test when a language is already saved", function()
    local env, ctl, ns = login({ settings = { language = "enUS" }, hints = { trackingMenu = true } })
    local W = ns.UI.WelcomeDialog
    env.SlashCmdList.CRAFTBUDDY("debug welcome")
    env.SlashCmdList.CRAFTBUDDY("debug locale long")
    expect({ W:IsShown(), W:GetFrame().title:GetText() }).toEqual({ true, "[!! Welcome to CraftBuddy ~~~~~~~~ !!]" })
    env.SlashCmdList.CRAFTBUDDY("lang tr") -- a real choice still answers it
    expect({ W:IsShown(), W:GetStep(), ns.DB:Get("settings.language") }).toEqual({ true, 2, "trTR" })
    expect(#ctl.errors).toBe(0)
  end)

  it("redraws on the next showing after the long text test changed while hidden", function()
    local env, _, ns = login(nil)
    local W = ns.UI.WelcomeDialog
    fire(W:GetFrame().close, "OnClick", "LeftButton")
    env.SlashCmdList.CRAFTBUDDY("debug locale long")
    env.SlashCmdList.CRAFTBUDDY("debug welcome")
    expect({ W:IsShown(), W:GetFrame().buttons[1].label:GetText() }).toEqual({ true, "[!! English ~~~ !!]" })

    local env2, _, ns2 = login({ settings = { language = "trTR" } })
    env2.SlashCmdList.CRAFTBUDDY("debug locale long") -- before the window is ever built
    env2.SlashCmdList.CRAFTBUDDY("debug welcome")
    expect(ns2.UI.WelcomeDialog:GetFrame().subtitle:GetText()).toBe("[!! CraftBuddy'ye hoş geldin ~~~~~~~~~ !!]")
  end)

  it("shows again with /craftbuddy debug welcome without counting it", function()
    local env, ctl, ns = login({ settings = { language = "enUS" }, hints = { trackingMenu = true } })
    env.SlashCmdList.CRAFTBUDDY("debug welcome")
    expect({ ns.UI.WelcomeDialog:IsShown(), ns.DB:Get("hints.languagePrompt") }).toEqual({ true, 0 })
    fire(ns.UI.WelcomeDialog:GetFrame().buttons[1], "OnClick", "LeftButton")
    expect({ ns.UI.WelcomeDialog:GetStep(), ns.Locale:Get() }).toEqual({ 2, "enUS" })
    fire(ns.UI.WelcomeDialog:GetFrame().close, "OnClick", "LeftButton")
    expect(ns.UI.WelcomeDialog:IsShown()).toBe(false)
    expect(#ctl.errors).toBe(0)
  end)
end)
