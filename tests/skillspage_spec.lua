-- Modules/Skills/Page (P12-11, docs/17-FEATURE-SKILLS.md "Sayfa"): the reminder's card and the buff
-- cards of a Mage (named and drawn by the client, only what he knows), choices per character, the
-- hand-added list taking spells and items, Move, the time-left slider and both languages.

local cursor -- { "spell", spellID } or { "item", itemID }
local NAMES = { [1459] = "Arcane Intellect", [168] = "Frost Armor", [1008] = "Amplify Magic", [12051] = "Evocation" }
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  UnitClass = function() return "Mage", "MAGE" end,
  IsPlayerSpell = function(id) return id == 1459 or id == 168 end,
  C_Spell = {
    GetSpellName = function(id) return NAMES[id] end,
    GetSpellTexture = function(id) return 100000 + id end,
  },
  GetCursorInfo = function()
    if not cursor then return nil end
    if cursor[1] == "spell" then return "spell", 12, "spell", cursor[2] end
    return "item", cursor[2], "link"
  end,
  ClearCursor = function() cursor = nil end,
  C_Item = {
    GetItemInfo = function(id) if id == 13452 then return "Elixir of the Mongoose", "link", 1, 1, 0, "", "", 20, "", 134800, 1 end end,
    GetItemInfoInstant = function(id) return id, "", "", "", 134800, 0, 0 end,
  },
} })
local MF = ns.UI.MainFrame
local Skills = ns.Modules.Skills
local M = Skills.Module

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function settle() ctl.Advance(0) end

local function shownRows(card)
  local out = {}
  for _, r in ipairs(card.rows) do
    if r:IsShown() and r.label then out[#out + 1] = r.label:GetText() end
  end
  return out
end

local function rowNamed(card, text)
  for _, r in ipairs(card.rows) do
    if r:IsShown() and r.label and r.label:GetText() == text then return r end
  end
end

local function customList(page)
  return page:GetCard("custom").rows[1].custom
end

describe("Skills page", function()
  local page, buffs, own, group

  it("is a UTILITY page with the reminder off and the Mage's cards locked", function()
    MF:Open("Skills")
    page = Skills.Page:GetFrame()
    buffs, own, group = page:GetCard("buffs"), page:GetCard("self"), page:GetCard("group")
    expect({ page.title:GetText(), page.subtitle:GetText() }).toEqual({ "Buffs", "A reminder while one of your buffs or tracking abilities is missing" })
    expect({ buffs.headTitle:GetText(), own.overline:GetText(), group.overline:GetText(), page:GetCard("custom").overline:GetText() })
      .toEqual({ "Missing buffs", "MY BUFFS", "GROUP BUFFS", "ADDED BY HAND" })
    expect(page:GetCard("weapon"):IsShown()).toBe(false) -- a Mage has no weapon enchants
    local track = page:GetCard("track") -- P30-6: every class may have one (a profession's, a race's)
    expect({ track:IsShown(), track.headTitle:GetText(), shownRows(track) })
      .toEqual({ true, "Tracking abilities", { "No tracking ability yet" } })
    expect(buffs.switch:GetChecked()).toBe(false)
    expect(shownRows(own)).toEqual({ "Arcane Intellect", "Frost Armor" }) -- Amplify Magic is not known
    expect(rowNamed(own, "Arcane Intellect").label.nestieToken).toBe("text.muted")
    expect(rowNamed(own, "Frost Armor").icon.icon).toBe(100168)
    expect(rowNamed(group, "Arcane Intellect").desc:GetText()).toBe("Only members who use mana")
    expect(ns.UI.Sidebar:GetSelected()).toBe("Reminders") -- the Buffs tab of Reminders
  end)

  it("switches the reminder on and keeps buff choices per character", function()
    buffs.switch:SetChecked(true)
    settle()
    expect({ M.db.buffs.enabled, rowNamed(own, "Frost Armor").label.nestieToken }).toEqual({ true, "text.primary" })
    fire(rowNamed(own, "Frost Armor").control, "OnClick")
    settle()
    expect(env.NestieCharDB.modules.Skills.buffs.choices["self:MAGE_ARMOR"]).toBe(false)
    expect(rowNamed(own, "Frost Armor").control:GetChecked()).toBe(false)
  end)

  it("takes spells and items on the hand-added list, and removes them", function()
    local list = customList(page)
    expect(list:IsEnabled()).toBe(true)
    cursor = { "spell", 12051 }
    fire(list.box, "OnReceiveDrag")
    cursor = { "item", 13452 }
    fire(list.box, "OnReceiveDrag")
    settle()
    expect(M:GetCustom()).toEqual({ { kind = "spell", id = 12051 }, { kind = "item", id = 13452 } })
    expect({ list:GetRow(12051, "spell").name:GetText(), list:GetRow(13452, "item").name:GetText() })
      .toEqual({ "Evocation", "Elixir of the Mongoose" })
    fire(list:GetRow(12051, "spell").remove, "OnClick", "LeftButton")
    settle()
    expect(M:GetCustom()).toEqual({ { kind = "item", id = 13452 } })
  end)

  it("sets size, time left, combat, mount and rest, and starts Move", function()
    local function row(key)
      for _, r in ipairs(buffs.rows) do if r.def.labelKey == key then return r end end
    end
    expect(row("BUFFS_EXPIRING").control.valueText:GetText()).toBe("2 min")
    fire(row("BUFFS_EXPIRING").control.slider, "OnValueChanged", 0)
    fire(row("BUFFS_SIZE").control.slider, "OnValueChanged", 48)
    fire(row("BUFFS_IN_COMBAT").control, "OnClick")
    fire(row("BUFFS_MOUNTED").control, "OnClick")
    fire(row("BUFFS_RESTING").control, "OnClick")
    settle()
    expect({ M.db.buffs.expiring, M.db.buffs.size, M.db.buffs.inCombat, M.db.buffs.mounted, M.db.buffs.resting })
      .toEqual({ 0, 48, true, true, false })
    expect(row("BUFFS_EXPIRING").control.valueText:GetText()).toBe("Off")
    fire(row("BUFFS_POSITION").control, "OnClick", "LeftButton")
    settle()
    expect({ Skills.Display:IsEditing(), row("BUFFS_POSITION").desc:GetText() })
      .toEqual({ true, "Drag the sample icons, then press Move again." })
    MF:Open("Quests") -- leaving the page ends Move
    expect(Skills.Display:IsEditing()).toBe(false)
    MF:Open("Skills")
  end)

  it("names another buff reminder, once it is loaded", function()
    local other
    for _, r in ipairs(buffs.rows) do if r.def.labelKey == "CONV_OTHER_ADDON" then other = r end end
    expect(other:IsShown()).toBe(false)
    ctl.loadedAddons.EllesmereUIAuraBuffReminders = true
    ctl.Fire("ADDON_LOADED", "EllesmereUIAuraBuffReminders")
    settle()
    expect({ other:IsShown(), other.desc:GetText() }).toEqual({ true,
      "EllesmereUI Buff Reminders reminds of missing buffs too. Both work side by side: turn one off if you see the same buff twice." })
    ctl.loadedAddons.EllesmereUIAuraBuffReminders = nil
    ctl.Fire("ADDON_LOADED", "Other")
    settle()
  end)

  it("writes everything in Turkish at once, spell names as the client gives them", function()
    ns.Locale:Set("trTR")
    settle()
    expect({ page.title:GetText(), buffs.headTitle:GetText(), own.overline:GetText(), shownRows(own)[1] })
      .toEqual({ "Bufflar", "Eksik bufflar", "KENDİ BUFFLARIM", "Arcane Intellect" })
    ns.Locale:Set("enUS")
    settle()
    expect(ctl.errors).toEqual({})
  end)
end)
