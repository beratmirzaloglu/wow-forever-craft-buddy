-- UI/Shell/WelcomeDialog (P7-5, P23-14, docs/04-UI-UX.md §4.8, 11 §2, 07 §6, 25 §7): the bilingual
-- first-login question, the choice applied at once, the second step (the look: modern or classic, ADR-081), the
-- third step ("What do you do?": the interests),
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

-- The layer features start on (user decision 2026-11-15, ADR-082); no preset turns anything else on.
local ON_BY_DEFAULT = 3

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
    expect({ d.themeTitle:GetText(), d.stepText:GetText(), d.themeCards[1].title:GetText(), d.themeCards[2].title:GetText(),
      d.next.label:GetText() }).toEqual({ "Bir görünüm seç", "Adım 2 / 3", "Modern", "Klasik", "İleri" })
    fire(d.next, "OnClick", "LeftButton")
    expect({ W:GetStep(), d.stepText:GetText(), ns.UI.Theme.Current() }).toEqual({ 3, "Adım 3 / 3", "modern" })
    expect({ d.presetTitle:GetText(), d.options[1].title:GetText(), d.options[3].title:GetText(), d:GetWidth() })
      .toEqual({ "Neyle uğraşıyorsun?", "Toplama", "Balıkçılık", 420 })
    expect({ d.buttons[2]:IsShown(), d.title:IsShown(), d.start.label:GetText(), d.back.label:GetText(), d.none.label:GetText() })
      .toEqual({ false, false, "Başla", "Geri", "Hiçbirini açma" })
    expect(d.start:IsEnabled()).toBe(false) -- nothing ticked: no profession on this character
    fire(d.options[2], "OnClick", "LeftButton") -- Crafting
    fire(d.options[4], "OnClick", "LeftButton") -- Everyday help
    expect({ d.chosen.crafting, d.chosen.everyday, d.options[2].tick:IsShown(), d.options[1].tick:IsShown(), d.start:IsEnabled() })
      .toEqual({ true, true, true, false, true })
    fire(d.start, "OnClick", "LeftButton")
    expect({ W:IsShown(), ns.DB:Get("hints.welcome"), ns.DB:Get("hints.preset") }).toEqual({ false, true, "crafting,everyday" })
    expect(chatSince(ctl, before)).toContain(HINT_TR)
    expect({ ns.DB:Get("modules.Conveniences.repair.enabled"), ns.DB:Get("modules.Conveniences.junk.enabled"),
      ns.DB:Get("modules.Professions.guide.enabled"), ns.DB:Get("modules.InfoBar.bar.enabled"),
      ns.DB:Get("modules.Professions.skinning.enabled"), ns.DB:Get("modules.Professions.sound.enabled") })
      .toEqual({ true, true, true, true, false, false })
  end)

  it("ticks the character's kinds of profession, and turns nothing on when asked", function()
    local W
    local presets = { { id = "g", kinds = { "gathering" } }, { id = "c", kinds = { "primary", "COOKING" } }, { id = "f", kinds = { "FISHING" } } }
    local _, _, ns = login(nil)
    W = ns.UI.WelcomeDialog
    expect(W.Preselect(presets, { { key = "MINING" }, { key = "FISHING" } })).toEqual({ g = true, f = true })
    expect(W.Preselect(presets, { { key = "COOKING" } })).toEqual({ c = true })
    expect(W.FeaturesFor({ { id = "a", features = { "x", "y" } }, { id = "b", features = { "y", "z" } } }, { a = true, b = true }))
      .toEqual({ "x", "y", "z" })
    local d = W:GetFrame()
    fire(d.buttons[1], "OnClick", "LeftButton")
    fire(d.next, "OnClick", "LeftButton")
    fire(d.options[1], "OnClick", "LeftButton")
    fire(d.none, "OnClick", "LeftButton")
    expect({ (ns.Services.Features:Count()), W:IsShown(), ns.DB:Get("hints.preset"), ns.UI.MainFrame:IsShown() }).toEqual({ ON_BY_DEFAULT, false, "", false })
  end)

  it("goes back step by step, and ✕ on a later step keeps the language without a preset", function()
    local _, ctl, ns = login(nil)
    local W = ns.UI.WelcomeDialog
    local d = W:GetFrame()
    fire(d.buttons[1], "OnClick", "LeftButton")
    fire(d.next, "OnClick", "LeftButton")
    fire(d.back, "OnClick", "LeftButton")
    expect({ W:GetStep(), d.themeCards[1]:IsShown(), d.start:IsShown() }).toEqual({ 2, true, false })
    fire(d.themeBack, "OnClick", "LeftButton")
    expect({ W:GetStep(), d.buttons[2]:IsShown(), d.start:IsShown(), d.next:IsShown(), d.bars[1]:IsShown(), d:GetWidth() })
      .toEqual({ 1, true, false, false, false, 360 })
    fire(d.buttons[1], "OnClick", "LeftButton")
    fire(d.close, "OnClick", "LeftButton")
    expect({ W:IsShown(), ns.DB:Get("settings.language"), (ns.Services.Features:Count()), ns.DB:Get("hints.welcome") })
      .toEqual({ false, "enUS", ON_BY_DEFAULT, true })
    expect(#ctl.errors).toBe(0)
  end)

  it("applies the look at once on its step, keeps it after ✕, and paints the step bars", function()
    local _, ctl, ns = login(nil)
    local W, Theme = ns.UI.WelcomeDialog, ns.UI.Theme
    local d = W:GetFrame()
    fire(d.buttons[1], "OnClick", "LeftButton")
    local modern, classic = d.themeCards[1], d.themeCards[2]
    expect({ modern.theme, classic.theme, modern.tick:IsShown(), classic.tick:IsShown() }).toEqual({ "modern", "classic", true, false })
    expect({ d.bars[1].craftbuddyToken, d.bars[2].craftbuddyToken, d.bars[3].craftbuddyToken })
      .toEqual({ "accent", "accent", "border.strong" })
    fire(classic, "OnClick", "LeftButton")
    expect({ Theme.Current(), ns.DB:Get("settings.theme"), classic.tick:IsShown(), modern.tick:IsShown(), W:GetStep(), W:IsShown() })
      .toEqual({ "classic", "classic", true, false, 2, true })
    expect(classic.border.craftbuddyToken).toBe("accent")
    -- the texts follow: titles in the game's font (gold, Theme.textToken)
    expect({ Theme.font("title"):GetFont() }).toEqual({ Theme.FRIZ_FILE, 16, "" })
    fire(d.close, "OnClick", "LeftButton")
    expect({ W:IsShown(), Theme.Current(), ns.DB:Get("settings.language"), (ns.Services.Features:Count()) })
      .toEqual({ false, "classic", "enUS", ON_BY_DEFAULT })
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
    fire(ns.UI.WelcomeDialog:GetFrame().none, "OnClick", "LeftButton")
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
