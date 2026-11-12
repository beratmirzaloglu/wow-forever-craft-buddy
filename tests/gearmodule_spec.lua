-- Gear advisor module (P15, docs/20-FEATURE-GEAR.md, ADR-028) against a fake client: tooltip lines
-- per scale, items the class cannot use yet, the active scale, upgrade arrows in Blizzard's bags
-- and at the merchant, Pawn strings imported and removed, /nestie debug gear, and the page.

-- id -> { equipLoc, classID, subclassID, minLevel, stats, dps, armor line, classes line }
local ITEMS = {
  [100] = { "INVTYPE_HEAD", 4, 3, 20, { ITEM_MOD_STRENGTH_SHORT = 5 } }, -- the worn mail helm
  [101] = { "INVTYPE_HEAD", 4, 3, 25, { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 2 } },
  [102] = { "INVTYPE_HEAD", 4, 3, 25, { ITEM_MOD_STRENGTH_SHORT = 4 } }, -- worse
  [103] = { "INVTYPE_HEAD", 4, 4, 40, { ITEM_MOD_STRENGTH_SHORT = 20 } }, -- plate
  [104] = { "INVTYPE_RANGEDRIGHT", 2, 19, 10, { ITEM_MOD_INTELLECT_SHORT = 5 }, 9 }, -- a wand
  [105] = { "INVTYPE_WEAPON", 2, 7, 20, { ITEM_MOD_STRENGTH_SHORT = 2 }, 12 }, -- the worn sword
  [106] = { "INVTYPE_FINGER", 4, 0, 1, { ITEM_MOD_STRENGTH_SHORT = 3 } }, -- a ring for an empty slot
  [107] = { "INVTYPE_SHIRT", 4, 0, 1, {} },
  [108] = { "INVTYPE_HEAD", 4, 3, 25, { ITEM_MOD_STRENGTH_SHORT = 30 }, nil, nil, "Mage, Priest" }, -- Classes: Mage, Priest
  [109] = { "INVTYPE_CLOAK", 4, 1, 1, {}, nil, 12 }, -- nothing but armor, and only on the tooltip
  [110] = { "INVTYPE_WEAPON", 2, 7, 20, { ITEM_MOD_STRENGTH_SHORT = 2 }, 14 }, -- the worn sword's stats, more DPS
}

local function link(id) return "|cff1eff00|Hitem:" .. id .. "::::|h[Item " .. id .. "]|h|r" end
local function idOf(l) return tonumber(tostring(l):match("item:(%d+)")) end

-- A level 30 warrior with a helm and a sword on, three items in the bag, two at the merchant.
local function start(opts)
  opts = opts or {}
  local s = { level = opts.level or 30, worn = { [1] = 100, [16] = 105 }, spells = { [201] = true }, points = { 0, 0, 0 },
    bag = { [1] = 101, [2] = 102, [3] = 103 }, merchant = { 106, 102 } }
  local tooltipCalls = {}
  local env, ctl = T.WoW.NewEnv({ globals = {
    UISpecialFrames = {},
    UnitClass = function() return "Krieger", "WARRIOR" end,
    UnitLevel = function() return s.level end,
    IsPlayerSpell = function(id) return s.spells[id] == true end,
    GetMaxPlayerLevel = function() return 60 end,
    GetTalentTabInfo = function(tab) return "Tree", "icon", s.points[tab], "file" end,
    GetInventoryItemLink = function(_, slot) return s.worn[slot] and link(s.worn[slot]) end,
    C_Item = {
      GetItemInfoInstant = function(l)
        local it = ITEMS[idOf(l)]
        if it then return idOf(l), "Armor", "Mail", it[1], 1, it[2], it[3] end
      end,
      GetItemInfo = function(l)
        local it = ITEMS[idOf(l)]
        if it then return "Item", l, 2, 30, it[4] end
      end,
      GetItemStats = function(l)
        local it = ITEMS[idOf(l)]
        return it and it[5]
      end,
    },
    C_TooltipInfo = { GetHyperlink = function(l)
      local it = ITEMS[idOf(l)]
      local lines = { { leftText = "Item" } }
      if it and it[6] then lines[#lines + 1] = { leftText = "(" .. it[6] .. ".0 damage per second)" } end
      if it and it[7] then lines[#lines + 1] = { leftText = it[7] .. " Armor" } end
      if it and it[8] then lines[#lines + 1] = { leftText = "Classes: " .. it[8] } end
      return { lines = lines }
    end },
    DPS_TEMPLATE = "(%s damage per second)",
    ARMOR_TEMPLATE = "%s Armor",
    ITEM_CLASSES_ALLOWED = "Classes: %s",
    LOCALIZED_CLASS_NAMES_MALE = { WARRIOR = "Warrior", MAGE = "Mage", PRIEST = "Priest" },
    Enum = { TooltipDataType = { Item = 0 } },
    TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) tooltipCalls[#tooltipCalls + 1] = fn end },
    C_Container = { GetContainerItemLink = function(bag, slot) if bag == 0 and s.bag[slot] then return link(s.bag[slot]) end end },
    GetMerchantItemLink = function(i) return s.merchant[i] and link(s.merchant[i]) end,
    MerchantFrame_UpdateMerchantInfo = function() end,
    QuestInfo_Display = function() end,
    GetQuestItemLink = function(kind, i) return kind == "choice" and ({ 102, 101 })[i] and link(({ 102, 101 })[i]) end,
  } })
  -- The quest window's two reward choices.
  local rewards = env.CreateFrame("Frame", nil, env.UIParent)
  rewards.RewardButtons = {}
  for i = 1, 2 do
    local b = env.CreateFrame("Button", nil, rewards)
    b.type, b.objectType = "choice", "item"
    function b:GetID() return i end
    rewards.RewardButtons[i] = b
  end
  env.QuestInfoFrame = { rewardsFrame = rewards }
  -- Blizzard's combined bag with three item buttons, the merchant's buttons, the game tooltip.
  local bag = env.CreateFrame("Frame", "ContainerFrameCombinedBags", env.UIParent)
  bag.buttons = {}
  for i = 1, 3 do
    local b = env.CreateFrame("Button", nil, bag)
    function b:GetBagID() return 0 end
    function b:GetID() return i end
    bag.buttons[i] = b
  end
  function bag:EnumerateValidItems() return ipairs(self.buttons) end
  function bag:UpdateItems() end
  env.ContainerFrameMixin = { UpdateItems = function() end }
  env.MerchantFrame = env.CreateFrame("Frame", "MerchantFrame", env.UIParent)
  env.MerchantFrame.page = 1
  for i = 1, 10 do env.CreateFrame("Button", "MerchantItem" .. i .. "ItemButton", env.MerchantFrame) end
  env.GameTooltip = env.CreateFrame("GameTooltip", "GameTooltip", env.UIParent)
  env.NestieDB = { modules = { Gear = opts.saved } }
  -- A fake Baganator (opts.baganator): its upgrade sources and how often it was asked to look again.
  local bagan = { sources = {}, chosen = opts.baganator == "other" and "pawn" or nil, refreshes = 0 }
  if opts.baganator then
    ctl.loadedAddons.Baganator = true
    env.Baganator = { API = {
      RegisterUpgradePlugin = function(label, id, fn)
        bagan.sources[id] = { label = label, fn = fn }
        if bagan.chosen == nil then bagan.chosen = id end -- Baganator takes a source while none is chosen
      end,
      IsUpgradePluginActive = function(id) return bagan.chosen == id end,
      RequestItemButtonsRefresh = function() bagan.refreshes = bagan.refreshes + 1 end,
    } }
  end
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "Nestie")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Advance(0)
  local Gear = ns.Modules.Gear
  local t = { s = s, ns = ns, ctl = ctl, env = env, M = Gear.Module, Arrows = Gear.Arrows, bag = bag, bagan = bagan }
  -- What Baganator would be told for each item ID.
  function t.ask(...)
    local out = {}
    for i, id in ipairs({ ... }) do out[i] = bagan.sources.nestie.fn(link(id)) end
    return out
  end
  -- The lines Nestie adds when the game shows an item's tooltip ("left | right").
  function t.hover(id)
    local tt = env.GameTooltip
    tt:ClearLines()
    function tt:GetItem() return "Item", link(id) end
    for _, fn in ipairs(tooltipCalls) do fn(tt, {}) end
    return tt.__lines or {}
  end
  -- Whether each bag button shows an arrow after the game updated the bag.
  function t.arrows()
    bag:UpdateItems()
    local out = {}
    for i, b in ipairs(bag.buttons) do
      local a = t.Arrows:ArrowOf(b)
      out[i] = a ~= nil and a:IsShown() == true
    end
    return out
  end
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.NESTIE(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  return t
end

describe("Gear tooltip", function()
  it("shows the change on every scale, the one the arrows follow marked", function()
    local t = start()
    expect(t.hover(101)).toEqual({
      "Nestie · Leveling ● | +120%", "Nestie · Arms | +112%", "Nestie · Fury | +110%", "Nestie · Protection | +200%",
    })
    t.ns.DB:Set("modules.Gear.tooltip.allScales", false)
    expect(t.hover(102)).toEqual({ "Nestie · Leveling | −20%" })
  end)

  it("says when the class can use an item, and adds nothing for what is worn or not compared", function()
    local t = start()
    local plate = t.hover(103)
    expect({ #plate, plate[5] }).toEqual({ 5, "Nestie: you can wear this from level 40" }) -- the change still shows
    expect(t.hover(104)).toEqual({ "Nestie: your class cannot use this" }) -- a wand
    expect({ #t.hover(100), #t.hover(107) }).toEqual({ 0, 0 })
    expect(t.hover(106)[1]).toBe("Nestie · Leveling ● | empty slot")
  end)

  it("reads the tooltip: a weapon's DPS, an armor line, an item for other classes (game test, 2026-10-23)", function()
    local t = start()
    expect(t.hover(110)[1]).toBe("Nestie · Leveling ● | +16.4%") -- 14 DPS against the worn sword's 12
    expect(t.hover(109)[1]).toBe("Nestie · Leveling ● | empty slot") -- a cloak with nothing but armor
    expect(t.hover(108)).toEqual({ "Nestie: an item for another class" }) -- Classes: Mage, Priest
    t.s.bag[3] = 108
    expect(t.arrows()).toEqual({ true, false, false })
  end)

  it("follows the deepest talent tree at the level cap, and the scale the player chose", function()
    local t = start({ level = 60 })
    t.s.points = { 5, 31, 15 }
    t.ctl.Fire("CHARACTER_POINTS_CHANGED")
    expect(t.hover(101)[3]).toBe("Nestie · Fury ● | +110%")
    t.M:SetScale("PROTECTION")
    expect(t.hover(101)[4]).toBe("Nestie · Protection ● | +200%")
  end)

  it("stays off with its switch and in safe mode", function()
    local t = start()
    t.ns.DB:Set("modules.Gear.tooltip.enabled", false)
    expect(#t.hover(101)).toBe(0)
    t.ns.DB:Set("modules.Gear.tooltip.enabled", true)
    t.ns.Integrations:SetSafeMode(true)
    expect(#t.hover(101)).toBe(0)
  end)
end)

describe("Gear arrows", function()
  it("mark upgrades on the active scale in Blizzard's bags and follow what is worn", function()
    local t = start()
    expect(t.arrows()).toEqual({ true, false, false }) -- the plate helm waits for level 40
    t.s.worn[1] = 101
    t.ctl.Fire("PLAYER_EQUIPMENT_CHANGED", 1)
    expect(t.arrows()).toEqual({ false, false, false })
  end)

  it("mark the quest reward that is an upgrade", function()
    local t = start()
    t.env.QuestInfo_Display()
    local buttons = t.env.QuestInfoFrame.rewardsFrame.RewardButtons
    local first, second = t.Arrows:ArrowOf(buttons[1]), t.Arrows:ArrowOf(buttons[2])
    expect({ first, second ~= nil and second:IsShown() }).toEqual({ nil, true })
  end)

  it("mark the merchant's items, follow the least upgrade, and go with their switch and safe mode", function()
    local t = start()
    t.env.MerchantFrame_UpdateMerchantInfo()
    local ring = t.Arrows:ArrowOf(t.env.MerchantItem1ItemButton)
    expect({ ring ~= nil and ring:IsShown(), t.Arrows:ArrowOf(t.env.MerchantItem2ItemButton) }).toEqual({ true, nil })
    t.ns.DB:Set("modules.Gear.arrows.min", 150)
    expect(t.arrows()[1]).toBe(false) -- +120% is less than asked
    t.ns.DB:Set("modules.Gear.arrows.min", 1)
    t.ns.DB:Set("modules.Gear.arrows.bags", false)
    expect(t.arrows()[1]).toBe(false)
    t.ns.DB:Set("modules.Gear.arrows.bags", true)
    expect(t.arrows()[1]).toBe(true)
    t.ns.Integrations:SetSafeMode(true)
    expect(t.arrows()[1]).toBe(false)
    expect(t.ctl.errors).toEqual({})
  end)
end)

describe("Gear scales from Pawn strings", function()
  it("imports a string on top of the scale it names, exports it, and removes it", function()
    local t = start()
    local scale, unknown = t.M:Import('( Pawn: v1: "Tanky": Class=Warrior, Spec=Protection, Strength=2 )')
    expect({ scale.name, #unknown }).toEqual({ "Tanky", 0 })
    local ids = {}
    for _, s in ipairs(t.M:Scales()) do ids[#ids + 1] = s.id end
    expect(ids).toEqual({ "LEVELING", "ARMS", "FURY", "PROTECTION", "custom:Tanky" })
    expect(t.M:Scale("custom:Tanky").weights.STA).toBe(1) -- from Protection
    expect(t.hover(101)[5]).toBe("Nestie · Tanky | +120%") -- (2×10 + 2) / (2×5)
    expect(t.M:Export("custom:Tanky")).toContain('"Tanky": Class=Warrior, Strength=2, Agility=0.6, Stamina=1')
    expect({ t.M:Import("nonsense") }).toEqual({ nil, "format" })
    t.M:Remove("Tanky")
    expect(#t.M:Scales()).toBe(4)
  end)

  it("are described by /nestie debug gear", function()
    local t = start()
    local out = t.run("debug gear " .. link(101))
    expect(out).toContain("Gear: scale Leveling (setting auto) · talent points 0/0/0 · items worn 2")
    expect(out).toContain("Usable: yes · Leveling +120%, Arms +112%, Fury +110%, Protection +200%")
  end)
end)

describe("Gear page", function()
  local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {}, UnitClass = function() return "Mage", "MAGE" end } })
  local MF = ns.UI.MainFrame
  local Gear = ns.Modules.Gear
  local function settle() ctl.Advance(0) end
  local function row(card, labelKey)
    for _, r in ipairs(card.rows) do
      if (r.def.labelKey == labelKey) or (labelKey == "custom" and r.custom) then return r end
    end
  end
  local page

  it("is a UTILITY page: scale, tooltip, arrows and Pawn strings", function()
    MF:Open("Gear")
    page = Gear.Page:GetFrame()
    expect({ page.title:GetText(), page:GetCard("scale").overline:GetText(), page:GetCard("pawn").overline:GetText() })
      .toEqual({ "Gear", "SCALE", "PAWN STRINGS" })
    expect(row(page:GetCard("scale"), "GEAR_SCALE").control.label:GetText()).toBe("Automatic")
    local box = row(page:GetCard("pawn"), "custom").custom
    expect(box.area:GetText()).toContain('( Pawn: v1: "Leveling": Class=Mage, Stamina=0.55, Intellect=0.6')
    expect(ns.UI.Sidebar:GetSelected()).toBe("Gear")
  end)

  it("imports what is pasted and shows it, removes it, or says what is wrong", function()
    local box = row(page:GetCard("pawn"), "custom").custom
    box.area:SetText('( Pawn: v1: "Burst": Class=Mage, Spec=Fire, SpellCritRating=15, Sockets=2 )')
    box.import:GetScript("OnClick")(box.import, "LeftButton")
    settle()
    local status = row(page:GetCard("pawn"), "GEAR_PAWN_STATUS")
    expect(status.desc:GetText()).toBe("Imported: Burst. Not used: Sockets.")
    expect(box.area:GetText()).toContain('"Burst": Class=Mage')
    expect(box.remove:IsShown()).toBe(true)
    box.remove:GetScript("OnClick")(box.remove, "LeftButton")
    settle()
    expect(status.desc:GetText()).toBe("Removed: Burst.")
    box.area:SetText("hello")
    box.import:GetScript("OnClick")(box.import, "LeftButton")
    settle()
    expect(status.desc:GetText()).toBe("This is not a Pawn scale string.")
  end)

  it("writes Turkish at once", function()
    ns.Locale:Set("trTR")
    settle()
    expect({ page.title:GetText(), page:GetCard("arrows").overline:GetText() }).toEqual({ "Ekipman", "YÜKSELTME OKLARI" })
    ns.Locale:Set("enUS")
    settle()
    expect(ctl.errors).toEqual({})
  end)
end)

describe("Gear as an upgrade source (ADR-068)", function()
  it("answers the skill-up guide while the module is on, and says when it cannot tell yet", function()
    local t = start()
    local Upgrades = t.ns.Services.Upgrades
    local received = 0
    t.ns.Bus:Listen(Upgrades.MESSAGE, function() received = received + 1 end, "test")
    expect({ Upgrades:IsAvailable("nestie"), Upgrades:Resolve("auto"), Upgrades:Name("nestie") })
      .toEqual({ true, "nestie", "Nestie (Gear)" })
    expect({ Upgrades:Ask("nestie", link(101)), Upgrades:Ask("nestie", link(102)), Upgrades:Ask("nestie", link(103)),
      Upgrades:Ask("nestie", link(107)) }).toEqual({ true, false, false, false })
    t.s.worn[1] = 101
    t.ctl.Fire("PLAYER_EQUIPMENT_CHANGED", 1)
    expect({ Upgrades:Ask("nestie", link(101)), received > 0 }).toEqual({ false, true })
    local stats = t.env.C_Item.GetItemStats
    t.env.C_Item.GetItemStats = function() return nil end -- a helm the client has not cached yet
    expect(Upgrades:Ask("nestie", link(102) .. "x")).toBeNil()
    t.env.C_Item.GetItemStats = stats
    t.ns.ModuleManager:SetEnabled("Gear", false)
    expect({ Upgrades:IsAvailable("nestie"), Upgrades:Resolve("auto") }).toEqual({ false, nil })
  end)
end)

describe("Gear arrows in Baganator (ADR-063)", function()
  it("tells Baganator which bag items are upgrades, as its upgrade source", function()
    local t = start({ baganator = true })
    expect(t.bagan.sources.nestie.label).toBe("Nestie")
    expect(t.bagan.chosen).toBe("nestie")
    expect(t.ask(101, 102, 103, 107)).toEqual({ true, false, false, false }) -- the plate helm waits for level 40
    local before = t.bagan.refreshes
    t.s.worn[1] = 101 -- the better helm goes on
    t.ctl.Fire("PLAYER_EQUIPMENT_CHANGED", 1)
    expect(t.ask(101)).toEqual({ false })
    expect(t.bagan.refreshes > before).toBe(true) -- asked to look again once the answers changed
    expect(t.run("debug addons")).toContain("Baganator shows Nestie's upgrades")
  end)

  it("answers no while the bags' arrows, the integration, the module or safe mode say so", function()
    local t = start({ baganator = true })
    local before = t.bagan.refreshes
    t.ns.DB:Set("modules.Gear.arrows.bags", false)
    expect(t.ask(101)).toEqual({ false })
    expect(t.bagan.refreshes > before).toBe(true)
    t.ns.DB:Set("modules.Gear.arrows.bags", true)
    t.ns.Integrations:SetEnabled("baganator", false)
    expect(t.ask(101)).toEqual({ false })
    t.ns.Integrations:SetEnabled("baganator", true)
    expect(t.ask(101)).toEqual({ true })
    t.run("safe")
    expect(t.ask(101)).toEqual({ false })
    t.run("safe off")
    t.ns.ModuleManager:SetEnabled("Gear", false)
    expect(t.ask(101)).toEqual({ false })
    expect(t.ctl.errors).toEqual({})
  end)

  it("leaves another chosen source alone and says so", function()
    local t = start({ baganator = "other" })
    expect(t.bagan.chosen).toBe("pawn")
    expect(t.bagan.sources.nestie ~= nil).toBe(true)
    expect(t.run("debug addons")).toContain("pick Nestie in Baganator's settings")
  end)

  it("registers nothing without Baganator", function()
    local t = start()
    expect(t.ns.Integrations:GetState("baganator")).toBe("not_detected")
    expect(t.ctl.errors).toEqual({})
  end)
end)
