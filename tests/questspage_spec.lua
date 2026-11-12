-- Modules/Quests/Page (P12-5, P12-14, docs/15-FEATURE-QUESTS.md "Sayfa"): setting cards with header
-- switches, rows locked while a feature is off, the other-addon line, safe mode and both languages.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local MF = ns.UI.MainFrame
local Quests = ns.Modules.Quests
local M = Quests.Module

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

describe("Quests page", function()
  local page, accept, turnIn, general

  it("is a page of feature cards in sections, both automations off and folded", function()
    MF:Open("Quests")
    page = Quests.Page:GetFrame()
    accept, turnIn, general = page:GetCard("accept"), page:GetCard("turnIn"), page:GetCard("general")
    expect({ page.title:GetText(), page.subtitle:GetText() })
      .toEqual({ "Quests", "Nestie helps at quest givers and out in the world" })
    expect({ accept.headTitle:GetText(), turnIn.headTitle:GetText(), general.overline:IsShown() })
      .toEqual({ "Auto-accept", "Auto turn-in", false })
    local keys = {}
    for _, s in ipairs(page.sectionTops) do keys[#keys + 1] = s.key end
    expect(keys).toEqual({ "QUESTS_SECTION_GIVERS", "QUESTS_SECTION_WORLD", "SETTINGS_GENERAL" })
    expect({ accept.switch:GetChecked(), turnIn.switch:GetChecked(), general.switch }).toEqual({ false, false, nil })
    expect({ texts(accept), texts(turnIn) }).toEqual({ {}, {} })
    expect(row(accept, "QUESTS_SKIP_TRIVIAL").label.nestieToken).toBe("text.muted")
    expect(ns.UI.Sidebar:GetSelected()).toBe("Quests")
  end)

  it("switches the features on and writes every row", function()
    accept.switch:SetChecked(true)
    turnIn.switch:SetChecked(true)
    settle()
    expect({ M.db.accept.enabled, M.db.turnIn.enabled }).toEqual({ true, true })
    expect(row(accept, "QUESTS_SKIP_TRIVIAL").label.nestieToken).toBe("text.primary")
    fire(row(accept, "QUESTS_SKIP_TRIVIAL").control, "OnClick")
    fire(row(accept, "QUESTS_SHARED").control, "OnClick")
    fire(row(accept, "QUESTS_ESCORT").control, "OnClick")
    fire(row(turnIn, "QUESTS_PAY_GOLD").control, "OnClick")
    settle()
    expect({ M.db.accept.skipTrivial, M.db.accept.shared, M.db.accept.escort, M.db.turnIn.payGold })
      .toEqual({ false, true, true, true })
    expect(row(turnIn, "QUESTS_REWARD_CHOICE").desc:GetText())
      .toBe("With several rewards to choose from, the window stays open and you pick.")
  end)

  it("names another addon that automates quests, once it is loaded", function()
    expect(texts(general)).toEqual({ "Hold Shift to skip" })
    ctl.loadedAddons.Questie = true
    ctl.Fire("ADDON_LOADED", "Questie")
    settle()
    expect(texts(general)).toEqual({ "Another addon does this too", "Hold Shift to skip" })
    expect(row(general, "CONV_OTHER_ADDON").desc:GetText())
      .toBe("Questie can accept or hand in quests as well. Both together cause no errors: turn it off in one.")
    ctl.loadedAddons.Questie = nil
    ctl.Fire("ADDON_LOADED", "Other")
    settle()
  end)

  it("switches quest marks on nameplates on and writes their rows", function()
    local marks = page:GetCard("nameplates")
    expect({ marks.headTitle:GetText(), marks.switch:GetChecked(), texts(marks) }).toEqual({ "Quest marks on nameplates", false, {} })
    marks.switch:SetChecked(true)
    settle()
    expect(texts(marks)).toEqual({ "Kill targets", "Loot targets", "Number left", "Place", "Size", "Distance", "Orange health bar" })
    expect({ M.db.nameplates.enabled, Quests.Marks:IsRunning() }).toEqual({ true, true })
    fire(row(marks, "QUESTS_MARK_LOOT").control, "OnClick")
    fire(row(marks, "QUESTS_MARK_COUNT").control, "OnClick")
    fire(row(marks, "QUESTS_MARK_POSITION").control.segments[3], "OnClick")
    fire(row(marks, "QUESTS_MARK_SIZE").control.slider, "OnValueChanged", 20)
    settle()
    expect({ M.db.nameplates.loot, M.db.nameplates.count, M.db.nameplates.position, M.db.nameplates.size })
      .toEqual({ false, false, "top", 20 })
    ctl.loadedAddons.Questie = true
    ctl.Fire("ADDON_LOADED", "Questie")
    settle()
    expect(row(marks, "CONV_OTHER_ADDON").desc:GetText())
      .toBe("Questie can put quest icons on nameplates as well (its own option). With both on you see two icons: turn it off in one.")
    ctl.loadedAddons.Questie = nil
    fire(row(marks, "QUESTS_MARK_OFFSET").control.slider, "OnValueChanged", 12)
    fire(row(marks, "QUESTS_MARK_TINT").control, "OnClick")
    settle()
    expect({ M.db.nameplates.offset, M.db.nameplates.tint, row(marks, "QUESTS_MARK_OFFSET").control:Format(12) })
      .toEqual({ 12, true, "12 px" })
    ctl.loadedAddons.EllesmereUINameplates = true
    ctl.Fire("ADDON_LOADED", "EllesmereUINameplates")
    settle()
    expect(row(marks, "QUESTS_TINT_OTHER_TITLE").desc:GetText())
      .toBe("EllesmereUI Nameplates draws your nameplates, so Nestie cannot colour them. Use its own quest colour option if it has one; the marks still show.")
    ctl.loadedAddons.EllesmereUINameplates = nil
    ctl.Fire("ADDON_LOADED", "Other")
    settle()
    expect(row(marks, "QUESTS_TINT_OTHER_TITLE"):IsShown()).toBe(false)
    marks.switch:SetChecked(false)
    settle()
    expect(Quests.Marks:IsRunning()).toBe(false)
  end)

  it("tells when safe mode keeps Nestie away from quest givers", function()
    ns.Integrations:SetSafeMode(true)
    settle()
    expect(texts(general)).toEqual({ "Hold Shift to skip", "Safe mode is on" })
    ns.Integrations:SetSafeMode(false)
    settle()
  end)

  it("writes everything in Turkish at once", function()
    ns.Locale:Set("trTR")
    settle()
    expect({ page.title:GetText(), accept.headTitle:GetText(), turnIn.headTitle:GetText(), row(accept, "QUESTS_SKIP_TRIVIAL").label:GetText() })
      .toEqual({ "Görevler", "Otomatik kabul", "Otomatik teslim", "Gri görevleri atla" })
    expect(page:GetCard("nameplates").headTitle:GetText()).toBe("Nameplate görev işareti")
    ns.Locale:Set("enUS")
    settle()
    expect(ctl.errors).toEqual({})
  end)
end)
