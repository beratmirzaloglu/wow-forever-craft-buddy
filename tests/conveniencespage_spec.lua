-- Modules/Conveniences/Page (P11-6, P12-3, P23-2, docs/13-FEATURE-CONVENIENCES.md "Sayfa", 04 §4.6b, 25 §4):
-- feature cards in sections with header switches that fold a card while off, the guild choices
-- locked outside a guild, the never / always item lists filled by dragging, fast loot and the game's
-- Auto Loot option, the other-addon band and its button, safe mode and both languages.

local guild -- nil: not in a guild; { canRepair, withdraw, money }
local cursor
local cvars = {}
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  IsInGuild = function() return guild ~= nil end,
  CanGuildBankRepair = function() return guild ~= nil and guild.canRepair end,
  GetGuildBankWithdrawMoney = function() return guild and guild.withdraw end,
  GetGuildBankMoney = function() return guild and guild.money end,
  GetCursorInfo = function() if cursor then return "item", cursor end end,
  GetCVar = function(name) return cvars[name] end,
  ClearCursor = function() cursor = nil end,
  C_Item = {
    GetItemInfo = function(id)
      local names = { [3300] = { "Rabbit's Foot", 0 }, [2589] = { "Linen Cloth", 1 } }
      local n = names[id]
      if n then return n[1], "link", n[2], 1, 0, "", "", 20, "", 134400, 1 end
    end,
  },
} })
local MF = ns.UI.MainFrame
local Conveniences = ns.Modules.Conveniences
local M = Conveniences.Module

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function settle() ctl.Advance(0) end

local function row(card, labelKey)
  for _, r in ipairs(card.rows) do
    if r.def.labelKey == labelKey then return r end
  end
end

local function disabled(r)
  local out = {}
  for _, seg in ipairs(r.control.segments) do out[#out + 1] = seg.option.disabled == true end
  return out
end

local function texts(card)
  local out = {}
  for _, r in ipairs(card.rows) do
    if r:IsShown() and r.label then out[#out + 1] = r.label:GetText() end
  end
  return out
end

describe("Conveniences page", function()
  local page, repair, junk, general

  it("is a page of feature cards in sections, every feature off and folded to its header", function()
    MF:Open("Conveniences")
    page = Conveniences.Page:GetFrame()
    repair, junk, general = page:GetCard("repair"), page:GetCard("junk"), page:GetCard("general")
    expect({ page.title:GetText(), page.subtitle:GetText() }).toEqual({ "QoL", "CraftBuddy handles it at vendors, when you loot and when someone asks" })
    expect({ repair.headTitle:GetText(), repair.headDesc:GetText(), junk.headTitle:GetText(), repair.headIcon.icon })
      .toEqual({ "Auto-repair", "Repairs your gear when you open a vendor.", "Auto-sell junk", "hammer" })
    expect(general.headTitle).toBeNil() -- General: its own tab, no feature header
    expect({ repair.switch:GetChecked(), junk.switch:GetChecked(), general.switch }).toEqual({ false, false, nil })
    expect({ repair.folded, texts(repair), repair.divider:IsShown() }).toEqual({ true, {}, false })
    local source = row(repair, "CONV_REPAIR_SOURCE")
    expect({ disabled(source), source.label.craftbuddyToken }).toEqual({ { true, true, true }, "text.muted" })
    expect(page:GetItemList("never"):IsEnabled()).toBe(false)
  end)

  it("shows one tab of cards at a time, General its own tab (user request 2026-11-22, alpha.1 feedback)", function()
    local function shown()
      local ids = {}
      for _, card in ipairs(page.cards) do if card:IsShown() then ids[#ids + 1] = card.group.id end end
      return ids
    end
    expect({ page:GetTab(), page.tabsRow:IsShown(), page.chips }).toEqual({ "CONV_SECTION_VENDOR", true, nil })
    expect(shown()).toEqual({ "repair", "junk", "food" })
    expect(page:SelectTab("CONV_SECTION_LOOT")).toBe(true) -- 4.0: looting has its own tab
    expect(shown()).toEqual({ "loot", "bop", "glows" }) -- the glows came from Mining / Herbalism (2026-11-24)
    expect(page:SelectTab("CONV_SECTION_QUESTS")).toBe(true)
    expect(shown()).toEqual({ "questAccept", "questTurnIn", "rewards" })
    expect(page:ScrollToSection("CONV_SECTION_SOCIAL")).toBe(true)
    expect(shown()).toEqual({ "duel", "invite", "resurrect" })
    expect(page:ScrollToSection("NOPE")).toBe(false)
    expect(page:Reveal("cursor")).toBe(true) -- the search goes to the card's tab
    expect({ page:GetTab(), shown() }).toEqual({ "CONV_SECTION_GAME", { "audio", "cursor", "bars" } })
    expect(page:SelectTab("SETTINGS_GENERAL")).toBe(true)
    expect(shown()).toEqual({ "general" })
    page:SelectTab("CONV_SECTION_VENDOR")
  end)

  it("switches auto-repair on and locks the guild choices outside a guild", function()
    repair.switch:SetChecked(true)
    settle()
    expect(M.db.repair.enabled).toBe(true)
    local source = row(repair, "CONV_REPAIR_SOURCE")
    expect(disabled(source)).toEqual({ true, true, false })
    expect(source.control.segments[1].option.tooltip).toBe("CONV_NO_GUILD")
    expect(source.desc:GetText()).toBe("You are not in a guild. Your own gold is used.")
    fire(source.control.segments[3], "OnClick")
    settle()
    expect({ M.db.repair.source, source.desc:GetText() }).toEqual({ "own", "Guild first uses your gold when the guild bank cannot pay." })
  end)

  it("sets the gold to keep with a slider, off at 0", function()
    local keep = row(repair, "CONV_REPAIR_KEEP")
    expect({ keep.control.valueText:GetText(), keep.desc:GetText() })
      .toEqual({ "Off", "Your gold never pays a repair that would leave less; the guild bank still can." })
    fire(keep.control.slider, "OnValueChanged", 25)
    settle()
    expect({ M.db.repair.keep, keep.control.valueText:GetText() }).toEqual({ 25, "25 gold" })
    fire(keep.control.slider, "OnValueChanged", 0)
    settle()
    expect(M.db.repair.keep).toBe(0)
  end)

  it("opens the guild choices to a member with the repair right, and says why otherwise", function()
    local source = row(repair, "CONV_REPAIR_SOURCE")
    guild = { canRepair = true, withdraw = -1, money = 100000 }
    ctl.Fire("PLAYER_GUILD_UPDATE")
    settle()
    expect(disabled(source)).toEqual({ false, false, false })
    fire(source.control.segments[2], "OnClick")
    settle()
    expect(M.db.repair.source).toBe("guildOnly")
    guild.canRepair = false
    ctl.Fire("GUILD_ROSTER_UPDATE")
    settle()
    expect({ disabled(source), source.control.segments[2].option.tooltip, source.desc:GetText() })
      .toEqual({ { true, true, false }, "CONV_NO_RIGHT", "Your guild rank may not pay repairs from the guild bank. Nothing is repaired." })
    guild = nil
  end)

  it("fills the never and always lists by dragging, one list per item, and empties them with ✕", function()
    junk.switch:SetChecked(true)
    settle()
    local never, always = page:GetItemList("never"), page:GetItemList("always")
    expect({ never:IsEnabled(), never.empty:GetText(), always.empty:GetText() })
      .toEqual({ true, "Grey items you want to keep. Drag one onto the box above.", "Items that are not grey but should go at every vendor." })
    cursor = 3300
    fire(never.box, "OnReceiveDrag")
    settle()
    expect({ M.db.junk.never[3300], never:GetItems(), never:GetRow(3300).name:GetText() }).toEqual({ true, { 3300 }, "Rabbit's Foot" })
    cursor = 3300
    fire(always.box, "OnReceiveDrag")
    settle()
    expect({ M.db.junk.never[3300], M.db.junk.always[3300], never:GetItems(), always:GetItems() })
      .toEqual({ nil, true, {}, { 3300 } })
    cursor = 2589
    fire(always.box, "OnClick", "LeftButton")
    settle()
    expect(always:GetItems()).toEqual({ 2589, 3300 })
    fire(always:GetRow(3300).remove, "OnClick", "LeftButton")
    settle()
    expect({ M.db.junk.always[3300], always:GetItems() }).toEqual({ nil, { 2589 } })
  end)

  it("counts each list in its header", function()
    local headers = {}
    for _, r in ipairs(junk.rows) do
      if r.custom then headers[#headers + 1] = r.custom.header.label:GetText() end
    end
    expect(headers).toEqual({ "NEVER SELL · 0", "ALWAYS SELL · 1" })
  end)

  it("locks the lists again when selling is switched off", function()
    junk.switch:SetChecked(false)
    settle()
    local always = page:GetItemList("always")
    cursor = 3300
    fire(always.box, "OnReceiveDrag")
    settle()
    expect({ always:IsEnabled(), M.db.junk.always[3300], cursor ~= nil }).toEqual({ false, nil, true })
    cursor = nil
    junk.switch:SetChecked(true)
    settle()
  end)

  it("writes the buyback limit and the summary setting", function()
    fire(row(junk, "CONV_JUNK_BUYBACK").control, "OnClick")
    fire(row(general, "CONV_SUMMARY").control, "OnClick")
    settle()
    expect({ M.db.junk.buybackSafe, M.db.summary }).toEqual({ false, false })
    expect(row(junk, "CONV_JUNK_BUYBACK").desc:GetText())
      .toBe("At most 12 items per visit, the most valuable first, so you can buy them back.")
  end)

  it("names another addon that does the same in a band, whose button turns CraftBuddy's side off", function()
    expect(texts(junk)).never.toContain("Another addon does this too")
    ctl.loadedAddons.Scrap = true
    ctl.Fire("ADDON_LOADED", "Scrap")
    settle()
    expect(texts(junk)[1]).toBe("Another addon does this too") -- the band leads the card
    local band = row(junk, "CONV_OTHER_ADDON")
    expect({ band.desc:GetText(), band.control.label:GetText(), band.band ~= nil })
      .toEqual({ "Scrap can sell junk as well. Both together cause no errors, but you may see two messages: turn it off in one.", "Turn off in CraftBuddy", true })
    expect(texts(repair)).toContain("Another addon does this too")
    fire(band.control, "OnClick", "LeftButton")
    settle()
    expect({ M.db.junk.enabled, junk.folded, texts(junk) }).toEqual({ false, true, {} })
    junk.switch:SetChecked(true)
    settle()
    ctl.loadedAddons.Scrap = nil
  end)

  it("switches fast loot on and says when the game's Auto Loot is off", function()
    page:SelectTab("CONV_SECTION_LOOT") -- 4.0: its own tab
    local loot = page:GetCard("loot")
    expect({ loot.headTitle:GetText(), loot.switch:GetChecked(), texts(loot) }).toEqual({ "Fast loot", false, {} })
    loot.switch:SetChecked(true)
    settle()
    expect(M.db.loot.enabled).toBe(true)
    expect(texts(loot)).toEqual({ "Auto Loot is off in the game" })
    cvars.autoLootDefault = "1"
    ctl.Fire("CVAR_UPDATE", "autoLootDefault", "1")
    settle()
    expect({ texts(loot), loot.divider:IsShown() }).toEqual({ {}, false })
    ctl.loadedAddons.SpeedyAutoLoot = true
    ctl.Fire("ADDON_LOADED", "SpeedyAutoLoot")
    settle()
    expect(row(loot, "CONV_OTHER_ADDON").desc:GetText())
      .toBe("SpeedyAutoLoot can loot fast as well. Both together cause no errors: turn it off in one.")
    page:SelectTab("CONV_SECTION_VENDOR")
    settle()
    expect(texts(junk)).never.toContain("Another addon does this too")
    ctl.loadedAddons.SpeedyAutoLoot = nil
    settle()
  end)

  it("tells when safe mode keeps CraftBuddy out of vendors", function()
    page:SelectTab("SETTINGS_GENERAL")
    settle()
    local before = { "Switches in the minimap button menu", "Print a summary in chat",
      "Hold Shift to skip" }
    expect(texts(general)).toEqual(before)
    ns.Integrations:SetSafeMode(true)
    settle()
    before[#before + 1] = "Safe mode is on"
    expect(texts(general)).toEqual(before)
    ns.Integrations:SetSafeMode(false)
    page:SelectTab("CONV_SECTION_VENDOR")
    settle()
  end)

  it("writes everything in Turkish at once", function()
    ns.Locale:Set("trTR")
    settle()
    expect({ page.title:GetText(), repair.headTitle:GetText(), junk.headTitle:GetText(), row(repair, "CONV_REPAIR_SOURCE").label:GetText() })
      .toEqual({ "Kolaylıklar", "Otomatik tamir", "Çöpleri otomatik sat", "Para kaynağı" })
    expect({ repair.headDesc:GetText(), ns.L.CONV_SECTION_VENDOR })
      .toEqual({ "Satıcıyı açınca eşyaların tamir edilir.", "Satıcıda" })
    expect(page:GetItemList("never").box.label:GetText()).toBe("Eşyayı buraya sürükle")
    expect(page:GetCard("loot").headTitle:GetText()).toBe("Hızlı yağma")
    ns.Locale:Set("enUS")
    settle()
    expect(ctl.errors).toEqual({})
  end)
end)
