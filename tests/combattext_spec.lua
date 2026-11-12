-- Combat Text module (P19, docs/23-FEATURE-COMBATTEXT.md, ADR-039): the pure rules (fonts, size,
-- which CVars it wants), the module against a fake client (DAMAGE_TEXT_FONT at ADDON_LOADED,
-- CombatTextFont, the size and motion CVars under both of their names held by Services/CVarGuard,
-- combat, safe mode, the module, logout and /nestie reset), /nestie debug combattext, and the page
-- in both languages.

local Logic
do
  local env = T.WoW.NewEnv()
  Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.CombatText.Logic
end

local GAME_FILE = "Fonts\\FRIZQT__.TTF"
local FONT_DIR = "Interface\\AddOns\\Nestie\\Media\\Fonts\\"
local SCALE, DIRECTION = "WorldTextScale_v2", "floatingCombatTextCombatDamageDirectionalScale_v2"

describe("CombatText.Logic", function()
  it("keeps a known font and turns anything else into the game's", function()
    expect({ Logic.NormalizeFont("anton"), Logic.NormalizeFont("bangers"), Logic.NormalizeFont("comic"), Logic.NormalizeFont(nil) })
      .toEqual({ "anton", "bangers", "game", "game" })
    expect({ Logic.FontFile("russo"), Logic.FontFile("game"), Logic.FontName("archivo"), Logic.FontName("game") })
      .toEqual({ "RussoOne-Regular.ttf", nil, "Archivo Black", nil })
    expect({ Logic.FontKey("inter"), Logic.FontKey("game"), Logic.FontKey("nope") })
      .toEqual({ "COMBATTEXT_FONT_INTER", "COMBATTEXT_FONT_GAME", "COMBATTEXT_FONT_GAME" })
  end)

  it("snaps a size to the slider and writes it the way the client keeps it", function()
    expect({ Logic.NormalizeScale(124), Logic.NormalizeScale(10), Logic.NormalizeScale(900), Logic.NormalizeScale("x") })
      .toEqual({ 120, 50, 200, nil })
    expect({ Logic.ScaleValue(120), Logic.ScaleValue(100), Logic.ScaleValue(50), Logic.ScaleValue(200) })
      .toEqual({ "1.2", "1", "0.5", "2" })
    expect({ Logic.ScalePercent("1.25"), Logic.ScalePercent("1.000000"), Logic.ScalePercent(nil) }).toEqual({ 130, 100, nil })
  end)

  it("is active only with the module on, out of safe mode and the switch on", function()
    expect({ Logic.Active(true, false, true), Logic.Active(true, true, true), Logic.Active(false, false, true), Logic.Active(true, false, false) })
      .toEqual({ true, false, false, false })
    expect({ Logic.Effective(true, "bangers"), Logic.Effective(false, "bangers"), Logic.Effective(true, "x") })
      .toEqual({ "bangers", "game", "game" })
  end)

  it("knows when the numbers' font waits for the next login", function()
    expect({ Logic.Pending("game", "anton"), Logic.Pending("anton", "anton"), Logic.Pending("anton", "game"), Logic.Pending(nil, "game") })
      .toEqual({ true, false, true, false })
  end)

  it("wants the size and the straight rise only while active, under the names the client knows", function()
    expect(Logic.Wanted({ active = true, scale = 130, straightUp = true, scaleCVar = "S", directionCVar = "D" }))
      .toEqual({ S = "1.3", D = "0" })
    expect(Logic.Wanted({ active = true, straightUp = false, scaleCVar = "S", directionCVar = "D" })).toEqual({})
    expect(Logic.Wanted({ active = true, scale = 130, straightUp = true })).toEqual({})
    expect(Logic.Wanted({ active = false, scale = 130, straightUp = true, scaleCVar = "S", directionCVar = "D" })).toEqual({})
  end)

  it("tells whether what it holds is what it wants", function()
    expect({ Logic.SameValues({ S = "1.3", D = "0" }, { D = "0", S = "1.3" }), Logic.SameValues({}, {}),
      Logic.SameValues({ S = "1.3" }, { S = "1.2" }), Logic.SameValues({ S = "1.3" }, {}), Logic.SameValues({}, { D = "0" }) })
      .toEqual({ true, true, false, false, false })
  end)

  it("compares font paths the way the client hands them back", function()
    expect({ Logic.SameFile("Interface/AddOns/X.ttf", "interface\\addons\\x.TTF"), Logic.SameFile(nil, "a"), Logic.SameFile("a", "b") })
      .toEqual({ true, false, false })
  end)
end)

---------------------------------------------------------------------------
-- A fake client: DAMAGE_TEXT_FONT, CombatTextFont, C_CVar and combat.
--   opts.saved: the module's saved settings · opts.names: { scale, direction } the client knows
--   (false: none) · opts.selfFont = false: no CombatTextFont · opts.refuse: SetFont fails
---------------------------------------------------------------------------

local function start(opts)
  opts = opts or {}
  local s = { combat = false, writes = {}, cvars = { enableFloatingCombatText = opts.selfText or "1" } }
  local names = opts.names
  if names == nil then names = { scale = SCALE, direction = DIRECTION } end
  if names then
    if names.scale then s.cvars[names.scale] = "1" end
    if names.direction then s.cvars[names.direction] = "1" end
  end
  local selfFont
  if opts.selfFont ~= false then
    selfFont = { file = GAME_FILE, size = 25, flags = "" }
    function selfFont:SetFont(file, size, flags)
      if opts.refuse and file ~= GAME_FILE then return false end
      self.file, self.size, self.flags = file, size, flags
      return true
    end
    function selfFont:GetFont() return self.file, self.size, self.flags end
  end
  local globals = {
    UISpecialFrames = {},
    InCombatLockdown = function() return s.combat end,
    DAMAGE_TEXT_FONT = GAME_FILE,
    CombatTextFont = selfFont,
    C_CVar = {
      GetCVar = function(name) return s.cvars[name] end,
      SetCVar = function(name, value)
        s.writes[#s.writes + 1] = name .. "=" .. tostring(value)
        s.cvars[name] = tostring(value)
        return true
      end,
    },
  }
  local env, ctl, ns = T.WoW.Boot({ globals = globals, stopAfterLoad = opts.stopAfterLoad,
    savedVariables = { NestieDB = { modules = { CombatText = opts.saved } } } })
  local CombatText = ns.Modules.CombatText
  local t = { s = s, env = env, ctl = ctl, ns = ns, M = CombatText.Module, state = CombatText.state, selfFont = selfFont }
  function t.set(key, value) ns.DB:Set("modules.CombatText." .. key, value) end
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.NESTIE(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  -- CVar -> the value it gives back, for what the module holds in CVarGuard
  function t.held()
    local out = {}
    for name, entry in pairs(ns.Services.CVarGuard:Held()) do
      if entry.owner == "CombatText" then out[name] = entry.original end
    end
    return out
  end
  -- the writes so far, by name (CVarGuard writes a list in no set order)
  function t.writes()
    local out = {}
    for i, w in ipairs(s.writes) do out[i] = w end
    table.sort(out)
    return out
  end
  -- "damage file · self file size flags · scale direction"
  function t.look()
    local self = selfFont and (selfFont.file .. " " .. selfFont.size .. " " .. selfFont.flags) or "-"
    return env.DAMAGE_TEXT_FONT .. " · " .. self .. " · " .. tostring(s.cvars[SCALE]) .. " " .. tostring(s.cvars[DIRECTION])
  end
  return t
end

local ANTON = FONT_DIR .. "Anton-Regular.ttf"
local BANGERS = FONT_DIR .. "Bangers-Regular.ttf"
local UNTOUCHED = GAME_FILE .. " · " .. GAME_FILE .. " 25  · 1 1"

describe("Combat text on a fake client", function()
  it("touches nothing while the switch is off", function()
    local t = start()
    expect({ t.look(), t.s.writes, t.M:IsActive(), t.M:IsPending(), rawget(t.env, "DAMAGE_TEXT_FONT") })
      .toEqual({ UNTOUCHED, {}, false, false, nil })
    expect(t.ctl.errors).toEqual({})
  end)

  it("styles everything when turned on: the scrolling text and the motion at once, the numbers' font at the next login", function()
    local t = start()
    t.set("styled", true)
    expect(t.look()).toBe(ANTON .. " · " .. ANTON .. " 25 OUTLINE · 1 0")
    expect({ t.s.writes, t.held(), t.M:IsPending(), t.state.loadedFont }).toEqual({ { DIRECTION .. "=0" }, { [DIRECTION] = "1" }, true, "game" })
    t.set("scale", 130)
    expect({ t.s.cvars[SCALE], t.held(), t.M:ScalePercent() }).toEqual({ "1.3", { [DIRECTION] = "1", [SCALE] = "1" }, 130 })
    t.set("selfFont", "bangers")
    t.set("damageFont", "game")
    expect({ t.look(), t.M:IsPending() }).toEqual({ GAME_FILE .. " · " .. BANGERS .. " 25 OUTLINE · 1.3 0", false })
    expect(t.ctl.errors).toEqual({})
  end)

  it("gives every value back when turned off", function()
    local t = start({ saved = { styled = true, scale = 150 } })
    expect(t.look()).toBe(ANTON .. " · " .. ANTON .. " 25 OUTLINE · 1.5 0")
    t.set("styled", false)
    expect({ t.look(), t.held() }).toEqual({ UNTOUCHED, {} })
  end)

  it("sets the numbers' font as the addon loads, so the world loads with it", function()
    local t = start({ saved = { styled = true, damageFont = "bangers" }, stopAfterLoad = true })
    expect({ t.env.DAMAGE_TEXT_FONT, t.state.loadedFont, t.s.writes }).toEqual({ BANGERS, "bangers", {} })
    t.ctl.Fire("PLAYER_LOGIN")
    expect({ t.M:IsPending(), t.s.writes }).toEqual({ false, { DIRECTION .. "=0" } })
    t.set("damageFont", "russo")
    expect({ t.env.DAMAGE_TEXT_FONT, t.M:IsPending() }).toEqual({ FONT_DIR .. "RussoOne-Regular.ttf", true })
    t.set("damageFont", "bangers")
    expect(t.M:IsPending()).toBe(false)
  end)

  it("leaves the font alone at load in safe mode or with the module off", function()
    local safeEnv = T.WoW.Boot({ stopAfterLoad = true, globals = { DAMAGE_TEXT_FONT = GAME_FILE },
      savedVariables = { NestieDB = { safeMode = true, modules = { CombatText = { styled = true } } } } })
    expect(safeEnv.DAMAGE_TEXT_FONT).toBe(GAME_FILE)
    local offEnv = T.WoW.Boot({ stopAfterLoad = true, globals = { DAMAGE_TEXT_FONT = GAME_FILE },
      savedVariables = { NestieDB = { modules = { CombatText = { styled = true, enabled = false } } } } })
    expect(offEnv.DAMAGE_TEXT_FONT).toBe(GAME_FILE)
  end)

  it("gives everything back in safe mode and with the module off, and takes it again", function()
    local t = start({ saved = { styled = true, scale = 120 } })
    t.ns.Integrations:SetSafeMode(true)
    expect({ t.look(), t.held() }).toEqual({ UNTOUCHED, {} })
    t.ns.Integrations:SetSafeMode(false)
    expect(t.look()).toBe(ANTON .. " · " .. ANTON .. " 25 OUTLINE · 1.2 0")
    t.ns.ModuleManager:SetEnabled("CombatText", false)
    expect(t.look()).toBe(UNTOUCHED)
    t.ns.ModuleManager:SetEnabled("CombatText", true)
    expect(t.look()).toBe(ANTON .. " · " .. ANTON .. " 25 OUTLINE · 1.2 0")
    expect(t.ctl.errors).toEqual({})
  end)

  it("gives the CVars back after /nestie reset, though the saved values were wiped", function()
    local t = start({ saved = { styled = true, scale = 120 } })
    t.ns.DB:Reset()
    expect({ t.look(), t.held(), t.M.db.styled }).toEqual({ UNTOUCHED, {}, false })
  end)

  it("gives the CVars back at logout; the next login takes them again", function()
    local t = start({ saved = { styled = true, scale = 120 } })
    t.ctl.Fire("PLAYER_LOGOUT")
    expect({ t.s.cvars[SCALE], t.s.cvars[DIRECTION], t.held() }).toEqual({ "1", "1", {} })
    local later = start({ saved = { styled = true, scale = 120 } })
    expect(later.look()).toBe(ANTON .. " · " .. ANTON .. " 25 OUTLINE · 1.2 0")
  end)

  it("waits for the end of combat to write CVars", function()
    local t = start()
    t.s.combat = true
    t.set("styled", true)
    expect({ t.s.writes, t.selfFont.file }).toEqual({ {}, ANTON }) -- the font object changes in combat too
    expect(t.run("debug combattext")).toContain("Size and motion wait for the end of combat.")
    t.set("scale", 140)
    t.s.combat = false
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(t.writes()).toEqual({ SCALE .. "=1.4", DIRECTION .. "=0" })
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(#t.s.writes).toBe(2)
  end)

  it("uses the older CVar names on a client without the _v2 ones", function()
    local t = start({ names = { scale = "WorldTextScale", direction = "floatingCombatTextCombatDamageDirectionalScale" },
      saved = { styled = true, scale = 110 } })
    expect(t.writes()).toEqual({ "WorldTextScale=1.1", "floatingCombatTextCombatDamageDirectionalScale=0" })
  end)

  it("does without the CVars and the scrolling text's font object when the client has none", function()
    local t = start({ names = false, selfFont = false, saved = { styled = true, scale = 150 } })
    expect({ t.s.writes, t.M:ScaleCVar(), t.M:DirectionCVar(), t.M:ScalePercent(), t.env.DAMAGE_TEXT_FONT })
      .toEqual({ {}, nil, nil, 150, ANTON })
    expect(t.ctl.errors).toEqual({})
  end)

  it("puts its font back when the scrolling text loads and sets its own", function()
    local t = start({ saved = { styled = true, selfFont = "russo" } })
    t.selfFont:SetFont(GAME_FILE, 25, "") -- what Blizzard_CombatText might do as it loads
    t.ctl.Fire("ADDON_LOADED", "Blizzard_CombatText")
    expect(t.selfFont.file).toBe(FONT_DIR .. "RussoOne-Regular.ttf")
    t.set("styled", false)
    expect(t.look()).toBe(UNTOUCHED)
  end)

  it("keeps the game's font for the scrolling text when the client refuses the file", function()
    local t = start({ refuse = true, saved = { styled = true } })
    expect({ t.selfFont.file, t.state.selfFont, t.state.selfFailed }).toEqual({ GAME_FILE, "game", true })
    expect(t.run("debug combattext")).toContain("(file refused: yes)")
  end)

  it("is explained by /nestie debug combattext", function()
    local t = start({ saved = { styled = true, scale = 120 } })
    local out = t.run("debug combattext")
    expect(out).toContain("Styling: yes · damage numbers: Anton · tall (loaded at login: Anton · tall) · your combat text: Anton · tall (file refused: no)")
    expect(out).toContain("DAMAGE_TEXT_FONT: " .. ANTON .. " · CombatTextFont: " .. ANTON)
    expect(out).toContain(SCALE .. " = 1.2 · value to give back: 1")
    expect(out).toContain(DIRECTION .. " = 0 · value to give back: 1")
    local bare = start({ names = false })
    expect(bare.run("debug combattext")).toContain("This client has none of: WorldTextScale_v2, WorldTextScale")
  end)

  it("names the addons that can change these fonts too", function()
    local t = start()
    t.ctl.loadedAddons.ElvUI = true
    t.ctl.loadedAddons.NiceDamage = true
    expect(t.M:OtherAddons()).toEqual({ "ElvUI", "NiceDamage" })
  end)
end)

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

describe("Combat Text page", function()
  local t = start()
  local ns, ctl = t.ns, t.ctl
  local MF = ns.UI.MainFrame
  local CombatText = ns.Modules.CombatText
  local M = CombatText.Module

  local function fire(frame, script, ...)
    return frame:GetScript(script)(frame, ...)
  end
  local function settle() ctl.Advance(0) end
  local function row(card, labelKey)
    for _, r in ipairs(card.rows) do
      if r.def.labelKey == labelKey then return r end
    end
  end
  local function texts(card)
    local out = {}
    for _, r in ipairs(card.rows) do
      if r:IsShown() and r.label then out[#out + 1] = r.label:GetText() end
    end
    return out
  end

  local page, preview, numbers, self

  it("is a UTILITY page with a preview, the damage numbers and your combat text", function()
    MF:Open("CombatText")
    page = CombatText.Page:GetFrame()
    preview, numbers, self = page:GetCard("preview"), page:GetCard("numbers"), page:GetCard("self")
    expect({ page.title:GetText(), page.subtitle:GetText(), preview.overline:GetText(), numbers.headTitle:GetText(), self.overline:GetText() })
      .toEqual({ "Damage numbers", "Make the game's damage numbers easier to read", "PREVIEW", "How the numbers look", "YOUR COMBAT TEXT" })
    expect({ texts(numbers), numbers.folded }).toEqual({ {}, true }) -- off: the card is its header
    expect(texts(self)).toEqual({ "Font" })
    expect({ numbers.switch:GetChecked(), row(numbers, "COMBATTEXT_FONT").locked, row(self, "COMBATTEXT_FONT").locked })
      .toEqual({ false, true, true })
    expect(ns.UI.Sidebar:GetSelected()).toBe("Screen") -- a tab of the Screen hub
  end)

  it("previews the game's fonts while off, and Nestie's once the switch is on", function()
    local stage = preview.rows[1].custom
    expect({ stage.files.left, stage.files.right, stage.leftCaption:GetText(), stage.rightCaption:GetText() })
      .toEqual({ GAME_FILE, GAME_FILE, "Over targets · the game's font", "Mid-screen · the game's font" })
    fire(numbers.switch, "OnClick", "LeftButton")
    settle()
    expect({ M.db.styled, stage.files.left, stage.files.right, stage.leftCaption:GetText() })
      .toEqual({ true, ANTON, ANTON, "Over targets · Anton" })
    expect(texts(numbers)).toEqual({ "Font", "Shows at your next login", "Size", "Rise straight up" })
    expect({ row(numbers, "COMBATTEXT_FONT").locked, row(self, "COMBATTEXT_FONT").locked }).toEqual({ nil, nil })
  end)

  it("writes the font a dropdown picks and shows it at once", function()
    local dd = row(numbers, "COMBATTEXT_FONT").control
    expect(dd.label:GetText()).toBe("Anton · tall")
    fire(dd, "OnClick", "LeftButton")
    local items = dd.menu:GetItemRows()
    expect(#items).toBe(#Logic.FONTS + 1)
    fire(items[4], "OnClick", "LeftButton") -- the game's, Anton, Russo One, Bangers
    settle()
    expect({ M.db.damageFont, dd.label:GetText(), preview.rows[1].custom.files.left }).toEqual({ "bangers", "Bangers · comic", BANGERS })
    -- each sample keeps its own size as the font changes (the critical hit is the big one)
    local samples = preview.rows[1].custom.samples
    expect({ { samples[1].fs:GetFont() }, { samples[2].fs:GetFont() } })
      .toEqual({ { BANGERS, ns.UI.Theme.size.sctCrit, Logic.OUTLINE }, { BANGERS, ns.UI.Theme.size.sctNumber, Logic.OUTLINE } })
  end)

  it("shows the size the client has and writes the one the slider sets", function()
    local size = row(numbers, "COMBATTEXT_SIZE")
    expect({ size.desc:GetText(), M:ScalePercent() }).toEqual({ "Applies at once.", 100 })
    size.def.set(160)
    settle()
    expect({ t.s.cvars[SCALE], M:ScalePercent() }).toEqual({ "1.6", 160 })
  end)

  it("says when the game does not show your combat text", function()
    t.s.cvars.enableFloatingCombatText = "0"
    ctl.Fire("CVAR_UPDATE", "enableFloatingCombatText")
    settle()
    expect(texts(self)).toEqual({ "Font", "Off in the game" })
    expect(row(self, "COMBATTEXT_SELF_OFF").desc:GetText())
      .toBe("The game doesn't show this text now. To turn it on: Esc → Options → Combat.")
    t.s.cvars.enableFloatingCombatText = "1"
  end)

  it("names an addon that can change these fonts too, and safe mode", function()
    ctl.loadedAddons.ElvUI = true
    ctl.Fire("ADDON_LOADED", "ElvUI")
    settle()
    expect(row(numbers, "CONV_OTHER_ADDON").desc:GetText())
      .toBe("ElvUI can change these fonts as well. Whichever sets them last wins, so set them in one addon only.")
    ctl.loadedAddons.ElvUI = nil
    ns.Integrations:SetSafeMode(true)
    settle()
    expect(row(numbers, "CONV_SAFE_MODE"):IsShown()).toBe(true)
    expect(preview.rows[1].custom.files.left).toBe(GAME_FILE)
    ns.Integrations:SetSafeMode(false)
    settle()
  end)

  it("writes everything in Turkish at once", function()
    ns.Locale:Set("trTR")
    settle()
    expect({ page.title:GetText(), page.subtitle:GetText(), numbers.headTitle:GetText(), self.overline:GetText() })
      .toEqual({ "Hasar sayıları", "Oyunun hasar sayılarını daha kolay okunur yap", "Sayıların görünümü", "KENDİ SAVAŞ YAZIN" })
    expect(texts(numbers)).toEqual({ "Font", "Bir sonraki girişte görünür", "Boyut", "Düz yukarı çıksın" })
    expect({ preview.rows[1].custom.leftCaption:GetText(), row(numbers, "COMBATTEXT_FONT").control.label:GetText() })
      .toEqual({ "Hedeflerin üstünde · Bangers", "Bangers · çizgi roman" })
    expect(row(numbers, "COMBATTEXT_SIZE").control.valueText:GetText()).toBe("%160")
    ns.Locale:Set("enUS")
    settle()
    expect(ctl.errors).toEqual({})
  end)
end)
