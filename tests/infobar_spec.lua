-- Modules/InfoBar (P12-6, docs/16-FEATURE-INFOBAR.md): the pure rules (order, durability, levels,
-- visibility, clock), then the bar against a fake client: elements and their order, values and
-- colours, events and the ticker only while shown, clicks, the menu, drag and lock, combat, safe
-- mode, both languages and /craftbuddy debug infobar.

local function vector(x, y)
  return { GetXY = function() return x, y end }
end

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local Logic
do
  local env = T.WoW.NewEnv()
  Logic = T.WoW.Load(env, T.WoW.ReadToc()).Modules.InfoBar.Logic
end

describe("InfoBar.Logic.NormalizeOrder and Move", function()
  it("fills in the default order and drops unknown or repeated ids", function()
    expect(Logic.NormalizeOrder(nil)).toEqual({ "coords", "money", "durability", "bags", "latency", "fps", "clock", "xp", "supply", "hearth", "profession", "cooldown" })
    expect(Logic.NormalizeOrder({ "fps", "bogus", "fps", "coords" }))
      .toEqual({ "fps", "coords", "money", "durability", "bags", "latency", "clock", "xp", "supply", "hearth", "profession", "cooldown" })
  end)

  it("moves one element up or down, and not past either end", function()
    local order = { "coords", "money", "fps" }
    expect(Logic.Move(order, "money", -1)).toEqual({ "money", "coords", "fps" })
    expect(Logic.Move(order, "money", 1)).toEqual({ "coords", "fps", "money" })
    expect(Logic.Move(order, "coords", -1)).toEqual(order)
    expect(Logic.Move(order, "fps", 1)).toEqual(order)
    expect(order).toEqual({ "coords", "money", "fps" }) -- a new list every time
  end)
end)

describe("InfoBar.Logic.PlaceShown and Preview.Pure.DropIndex (P23-16)", function()
  local Preview = T.WoW.Load(T.WoW.NewEnv(), T.WoW.ReadToc()).Modules.InfoBar.Preview
  it("drops an element among the shown ones, the hidden ones keeping their places", function()
    local order = { "coords", "money", "bags", "fps", "clock" }
    local shown = { coords = true, money = true, fps = true, clock = true }
    expect(Logic.PlaceShown(order, shown, "clock", 1)).toEqual({ "clock", "coords", "money", "bags", "fps" })
    expect(Logic.PlaceShown(order, shown, "coords", 3)).toEqual({ "money", "bags", "fps", "coords", "clock" })
    expect(Logic.PlaceShown(order, shown, "coords", 9)).toEqual({ "money", "bags", "fps", "clock", "coords" })
    expect(Logic.PlaceShown({ "bags", "coords" }, { coords = true }, "coords", 1)).toEqual({ "coords", "bags" })
  end)

  it("finds the place under the cursor on the strip's lines", function()
    local DropIndex = Preview.Pure.DropIndex
    local centers = { { x = 50, y = 100 }, { x = 120, y = 100 }, { x = 50, y = 76 }, { x = 120, y = 76 } }
    expect({ DropIndex(centers, 10, 100, 24), DropIndex(centers, 80, 102, 24), DropIndex(centers, 200, 100, 24),
      DropIndex(centers, 90, 76, 24), DropIndex(centers, 300, 76, 24), DropIndex({}, 5, 5, 24) })
      .toEqual({ 1, 2, 3, 4, 5, 1 })
  end)
end)

describe("InfoBar.Logic.Durability", function()
  it("adds every item up and names the weak ones, worst first", function()
    expect(Logic.Durability({})).toBeNil()
    expect(Logic.Durability({ { slot = 1, cur = 30, max = 60 } })).toEqual({ percent = 50, lowest = 50, lowestSlot = 1, weak = {} })
    local d = Logic.Durability({ { slot = 5, cur = 40, max = 40 }, { slot = 7, cur = 0, max = 40 }, { slot = 1, cur = 10, max = 40 } })
    expect({ d.percent, d.lowest, d.lowestSlot }).toEqual({ 41, 0, 7 })
    expect(d.weak).toEqual({ { slot = 7, percent = 0 }, { slot = 1, percent = 25 } })
  end)
end)

describe("InfoBar.Logic.Level, Visible, FormatClock", function()
  it("colours durability, latency and FPS", function()
    expect({ Logic.Level("durability", 80), Logic.Level("durability", 49), Logic.Level("durability", 24) })
      .toEqual({ "normal", "warning", "danger" })
    expect({ Logic.Level("latency", 149), Logic.Level("latency", 150), Logic.Level("latency", 400) })
      .toEqual({ "normal", "warning", "danger" })
    expect({ Logic.Level("fps", 30), Logic.Level("fps", 29), Logic.Level("fps", 14) }).toEqual({ "normal", "warning", "danger" })
    expect({ Logic.Level("fps", nil), Logic.Level("bogus", 1) }).toEqual({ "normal", "normal" })
    expect({ Logic.Latency(45, 158), Logic.Latency(nil, 90), Logic.Latency(30, nil) }).toEqual({ 158, 90, 30 })
  end)

  it("shows the bar only when switched on, with elements, outside safe mode and allowed combat", function()
    local s = { module = true, enabled = true, count = 3 }
    expect(Logic.Visible(s)).toBe(true)
    expect(Logic.Visible({ module = true, enabled = false, count = 3 })).toBe(false)
    expect(Logic.Visible({ module = false, enabled = true, count = 3 })).toBe(false)
    expect(Logic.Visible({ module = true, enabled = true, count = 0 })).toBe(false)
    expect(Logic.Visible({ module = true, enabled = true, count = 3, safeMode = true })).toBe(false)
    expect(Logic.Visible({ module = true, enabled = true, count = 3, inCombat = true })).toBe(true)
    expect(Logic.Visible({ module = true, enabled = true, count = 3, inCombat = true, hideInCombat = true })).toBe(false)
  end)

  it("writes the clock in 24 or 12 hours", function()
    expect({ Logic.FormatClock(21, 4, true), Logic.FormatClock(7, 5, true) }).toEqual({ "21:04", "07:05" })
    expect({ Logic.FormatClock(21, 4, false, "AM", "PM"), Logic.FormatClock(0, 5, false, "AM", "PM"), Logic.FormatClock(12, 0, false, "AM", "PM") })
      .toEqual({ "9:04 PM", "12:05 AM", "12:00 PM" })
    expect(Logic.FormatClock(nil, 1, true)).toBeNil()
    expect({ Logic.ClampScale(2), Logic.ClampScale(0.1), Logic.ClampScale("x") }).toEqual({ 1.5, 0.7, 1 })
  end)
end)

---------------------------------------------------------------------------
-- The bar against a fake client: the player stands on Stormwind (1453) at state.x, state.y.
---------------------------------------------------------------------------

local function start(opts)
  opts = opts or {}
  local s = {
    x = 0.6, y = 0.69, money = 12345, combat = false, fps = 60.4, home = 45, world = 158,
    durability = { [1] = { 30, 40 }, [5] = { 60, 80 } }, names = { [1] = "Lion Helm", [5] = "Iron Chest" },
    free = 12, slots = 80, hour = 21, minute = 4, realmHour = 20, calls = {},
    class = opts.class or "WARRIOR", xp = 620, xpMax = 1000, rested = 400, items = {}, hearth = { 0, 0 }, bag = {},
  }
  local env, ctl = T.WoW.NewEnv({ globals = {
    UISpecialFrames = {},
    UnitFactionGroup = function() return "Alliance" end,
    UnitClass = function() return "Localized", s.class end,
    UnitXP = function() return s.xp end,
    UnitXPMax = function() return s.xpMax end,
    GetXPExhaustion = function() return s.rested end,
    GetItemCount = function(id) return s.items[id] or 0 end,
    GetBindLocation = function() return "Goldshire" end,
    C_Item = { GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, id < 3000 and 6 or 4, 0 end },
    C_Map = {
      GetBestMapForUnit = function() return 1453 end,
      GetPlayerMapPosition = function() return vector(s.x, s.y) end,
      GetWorldPosFromMapPos = function(_, p) return 0, vector(p.x * 1000, p.y * 1000) end,
      GetMapInfo = function() return { name = "Stormwind City", mapType = 3 } end,
    },
    GetZoneText = function() return "Stormwind City" end,
    GetSubZoneText = function() return "Trade District" end,
    GetMoney = function() return s.money end,
    GetCoinTextureString = function(c) return c .. "c" end,
    GetInventoryItemDurability = function(slot)
      local d = s.durability[slot]
      if d then return d[1], d[2] end
    end,
    GetInventoryItemLink = function(_, slot) return s.names[slot] and ("|cff|Hitem:1|h[" .. s.names[slot] .. "]|h|r") end,
    GetNetStats = function() return 0, 0, s.home, s.world end,
    GetFramerate = function() return s.fps end,
    NUM_BAG_SLOTS = 4,
    C_Container = {
      GetContainerNumFreeSlots = function(bag) if bag == 0 then return s.free, 0 end return 0, 0 end,
      GetContainerNumSlots = function(bag) if bag == 0 then return s.slots end return 0 end,
      GetContainerItemInfo = function(bag, slot) local b = bag == 0 and s.bag[slot] if b then return { itemID = b[1], stackCount = b[2] } end end,
      GetItemCooldown = function(id) if id == 6948 then return s.hearth[1], s.hearth[2], 1 end end,
    },
    GetGameTime = function() return s.realmHour, s.minute end,
    date = function() return { hour = s.hour, min = s.minute } end,
    InCombatLockdown = function() return s.combat end,
    ToggleAllBags = function() s.calls[#s.calls + 1] = "bags" end,
    ToggleCharacter = function(tab) s.calls[#s.calls + 1] = "character:" .. tab end,
    MenuUtil = { CreateContextMenu = function(owner, generator) s.menu = { owner = owner, generator = generator } end },
  } })
  env.CraftBuddyDB = { modules = { InfoBar = opts.saved } }
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
  ctl.Advance(0)
  local InfoBar = ns.Modules.InfoBar
  local t = { s = s, ns = ns, ctl = ctl, env = env, Bar = InfoBar.Bar, M = InfoBar.Module }
  function t.on() ns.DB:Set("modules.InfoBar.bar.enabled", true) end
  -- id -> value text of every shown element, in bar order.
  function t.values()
    local out = {}
    for _, id in ipairs(t.M:ShownElements()) do out[#out + 1] = id .. "=" .. tostring(t.Bar:GetElement(id).value:GetText()) end
    return out
  end
  function t.token(id) return t.Bar:GetElement(id).value.craftbuddyToken end
  function t.hover(id)
    local el = t.Bar:GetElement(id)
    local out = {}
    for i, line in ipairs(el.craftbuddyTooltip(el)) do out[i] = line.right and (line[1] .. " | " .. line.right) or line[1] end
    return out
  end
  function t.menu()
    local items, texts, root = {}, {}, {}
    local function add(kind)
      return function(_, text, fn)
        items[#items + 1] = { text = text, onClick = fn }
        texts[#texts + 1] = kind .. ":" .. tostring(text)
        return { AddInitializer = function() end }
      end
    end
    root.CreateTitle, root.CreateButton = add("title"), add("button")
    s.menu.generator(s.menu.owner, root)
    return texts, items
  end
  function t.run(msg)
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY(msg)
    return table.concat(ctl.chat, "\n", before + 1)
  end
  return t
end

describe("Info Bar", function()
  it("starts off: no bar, nothing listening", function()
    local t = start()
    expect(t.env.CraftBuddyDB.modules.InfoBar.bar.enabled).toBe(false)
    expect({ t.Bar:IsShown(), t.Bar:GetFrame() }).toEqual({ false, nil })
    expect({ t.Bar:IsLive() }).toEqual({ false, false })
    expect(t.ns.Services.Position:GetUsers()).toEqual({})
  end)

  it("shows five elements in order at the top centre once switched on", function()
    local t = start()
    t.on()
    expect(t.Bar:IsShown()).toBe(true)
    expect(t.values()).toEqual({ "coords=60.0, 69.0", "money=1.23" .. "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", "durability=75%", "latency=158 ms", "fps=60 fps", "xp=62% +40%" })
    expect({ t.Bar:GetFrame():GetPoint(1) }).toEqual({ "TOP", t.env.UIParent, "TOP", 0, -4 })
    expect({ t.Bar:IsLive() }).toEqual({ true, true })
    expect(t.ns.Services.Position:GetUsers()).toEqual({ "InfoBar.Bar" })
    expect(t.ctl.errors).toEqual({})
  end)

  it("draws a line between every two items only when asked", function()
    local t = start()
    t.on()
    local bar = t.Bar:GetFrame()
    expect(bar.dividers).toBeNil() -- off by default: none made
    t.ns.DB:Set("modules.InfoBar.bar.dividers", true)
    local shown = 0
    for _, d in ipairs(bar.dividers) do if d:IsShown() then shown = shown + 1 end end
    expect(shown).toBe(5) -- six items, five gaps
    t.ns.DB:Set("modules.InfoBar.bar.dividers", false)
    for _, d in ipairs(bar.dividers) do expect(d:IsShown()).toBe(false) end
  end)

  it("draws its lines as thick as asked, and outlines the text on a clear bar", function()
    local t = start()
    t.on()
    local bar = t.Bar:GetFrame()
    t.ns.DB:Set("modules.InfoBar.bar.dividers", true)
    t.ns.DB:Set("modules.InfoBar.bar.dividerWidth", 3)
    expect({ bar.dividers[1].__width, bar.dividers[1].craftbuddyToken }).toEqual({ 3, "text.muted" }) -- the width set (the stub measures anchors)
    local value = bar.elements.coords.value
    value.SetFontObject = function(self, font) self.font = font end -- the stub keeps no font object
    t.ns.DB:Set("modules.InfoBar.bar.background", 60)
    expect(value.font == t.ns.UI.Theme.font("numeric")).toBe(true) -- 60% background: no outline
    t.ns.DB:Set("modules.InfoBar.bar.background", 0)
    expect(value.font == t.ns.UI.Theme.outlinedFont("numeric")).toBe(true) -- automatic below 40%
    t.ns.DB:Set("modules.InfoBar.bar.textOutline", "off")
    expect(value.font == t.ns.UI.Theme.font("numeric")).toBe(true)
    local L = t.ns.Modules.InfoBar.Logic
    expect({ L.TextOutline("auto", 39), L.TextOutline("auto", 40), L.TextOutline("on", 100), L.DividerWidth(9), L.DividerWidth(0) })
      .toEqual({ true, false, true, 4, 1 })
  end)

  it("follows the elements switched on and their order", function()
    local t = start()
    t.on()
    t.M:SetShown("coords", false)
    t.M:SetShown("clock", true)
    t.M:MoveElement("fps", -1)
    expect(t.values()).toEqual({ "money=1.23" .. "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", "durability=75%", "fps=60 fps", "latency=158 ms", "clock=21:04", "xp=62% +40%" })
    expect(t.Bar:GetElement("coords"):IsShown()).toBe(false)
    expect(t.ns.Services.Position:GetUsers()).toEqual({}) -- no coordinates: no live position
    for _, id in ipairs({ "money", "durability", "fps", "latency", "clock", "xp" }) do t.M:SetShown(id, false) end
    expect(t.Bar:IsShown()).toBe(false) -- nothing to show
  end)

  it("updates on events, ticks once a second, and colours what is alarming", function()
    local t = start()
    t.on()
    t.s.money = 50000
    t.ctl.Fire("PLAYER_MONEY")
    t.s.durability[5] = { 8, 80 }
    t.ctl.Fire("UPDATE_INVENTORY_DURABILITY")
    expect(t.values()[2]).toBe("money=5.00" .. "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t")
    expect({ t.values()[3], t.token("durability") }).toEqual({ "durability=31%", "danger" })
    t.s.fps, t.s.world = 12.2, 420
    t.ctl.Advance(1)
    expect({ t.values()[4], t.token("latency"), t.values()[5], t.token("fps") })
      .toEqual({ "latency=420 ms", "danger", "fps=12 fps", "danger" })
    t.ns.DB:Set("modules.InfoBar.durabilityMode", "lowest")
    expect(t.values()[3]).toBe("durability=10%")
  end)

  it("ticks only while latency, FPS or the clock shows", function()
    local t = start({ saved = { elements = { shown = { coords = true, money = true, durability = false, latency = false, fps = false } } } })
    t.on()
    expect({ t.Bar:IsLive() }).toEqual({ true, false })
    t.M:SetShown("fps", true)
    expect({ t.Bar:IsLive() }).toEqual({ true, true })
  end)

  it("tells details on hover", function()
    local t = start()
    t.on()
    t.s.durability[5] = { 20, 80 }
    expect(t.hover("durability")).toEqual({
      "Durability", "All items 41% · weakest 25%", "Iron Chest | 25%", "Click: character panel", "Drag: move · Right-click: more",
      "CraftBuddy · Info Bar",
    })
    t.s.money = 10000
    expect(t.hover("money")[2]).toBe("This session: -0.23" .. "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t")
    expect(t.hover("coords")).toEqual({ "Coordinates", "Stormwind City · Trade District", "Drag: move · Right-click: more", "CraftBuddy · Info Bar" })
    expect(t.hover("latency")[2]).toBe("Home 45 ms · world 158 ms")
  end)

  it("opens the bags and the character panel, the panel never in combat", function()
    local t = start()
    t.on()
    fire(t.Bar:GetElement("money"), "OnClick", "LeftButton")
    fire(t.Bar:GetElement("durability"), "OnClick", "LeftButton")
    fire(t.Bar:GetElement("fps"), "OnClick", "LeftButton")
    t.s.combat = true
    fire(t.Bar:GetElement("durability"), "OnClick", "LeftButton")
    expect(t.s.calls).toEqual({ "bags", "character:PaperDollFrame" })
  end)

  it("is dragged by any element, keeps its place and locks from its menu", function()
    local t = start()
    t.on()
    local bar = t.Bar:GetFrame()
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", t.env.UIParent, "BOTTOMLEFT", 300.2, 900.7)
    local el = t.Bar:GetElement("fps")
    fire(el, "OnDragStart")
    fire(el, "OnDragStop")
    local place = t.env.CraftBuddyDB.modules.InfoBar.place
    expect({ place.point, place.relPoint, place.x, place.y }).toEqual({ "TOPLEFT", "BOTTOMLEFT", 300, 901 })
    fire(el, "OnClick", "RightButton")
    local texts, items = t.menu()
    expect(texts).toEqual({ "title:Info Bar", "button:Lock", "button:Info Bar settings", "button:Hide the bar" })
    items[2].onClick()
    expect(place.locked).toBe(true)
    fire(el, "OnDragStart")
    expect(bar.moving).toBeFalsy()
    expect(t.hover("fps")[2]).toBe("Locked · Right-click: more")
    texts, items = t.menu()
    items[4].onClick()
    expect({ t.Bar:IsShown(), t.M.db.bar.enabled }).toEqual({ false, false })
  end)

  it("hides in combat when asked, in safe mode, and with the module off", function()
    local t = start({ saved = { bar = { hideInCombat = true } } })
    t.on()
    t.s.combat = true
    t.ctl.Fire("PLAYER_REGEN_DISABLED")
    expect({ t.Bar:IsShown(), (t.Bar:IsLive()) }).toEqual({ false, false })
    t.s.combat = false
    t.ctl.Fire("PLAYER_REGEN_ENABLED")
    expect(t.Bar:IsShown()).toBe(true)
    t.ns.Integrations:SetSafeMode(true)
    expect(t.Bar:IsShown()).toBe(false)
    t.ns.Integrations:SetSafeMode(false)
    expect(t.Bar:IsShown()).toBe(true)
    t.ns.ModuleManager:SetEnabled("InfoBar", false)
    expect({ t.Bar:IsShown(), t.ns.Services.Position:GetUsers() }).toEqual({ false, {} })
  end)

  it("follows the language and the look settings", function()
    local t = start()
    t.on()
    t.ns.Locale:Set("trTR")
    expect(t.values()[3]).toBe("durability=%75")
    expect(t.hover("money")[1]).toBe("Para")
    t.ns.DB:Set("modules.InfoBar.bar.scale", 1.2)
    t.ns.DB:Set("modules.InfoBar.bar.background", 0)
    local bar = t.Bar:GetFrame()
    expect({ bar:GetScale(), bar.fill:IsShown(), bar.border:IsShown() }).toEqual({ 1.2, false, false })
  end)
end)

describe("/craftbuddy debug infobar", function()
  it("reports the raw values, the bar and the APIs", function()
    local t = start()
    local out = t.run("debug infobar")
    expect(out).toContain("Durability 75% (lowest item 75%) · latency home 45 ms, world 158 ms · 60.4 fps · bags 12/80 free")
    expect(out).toContain("Bar shown: no · elements: coords, money, durability, latency, fps")
    expect(out).toContain("GetInventoryItemDurability")
  end)
end)

describe("InfoBar.Logic experience and supplies (P14-4)", function()
  it("works out the pace, the time to level and the gain over a level-up", function()
    expect({ Logic.XpPercent(620, 1000), Logic.XpPercent(1, 0) }).toEqual({ 62, nil })
    expect({ Logic.XpRate(1000, 30), Logic.XpRate(1000, 1800), Logic.XpRate(0, 1800) }).toEqual({ nil, 2000, nil })
    expect(Logic.TimeToLevel(500, 1500, 2000)).toBe(1800)
    expect({ Logic.XpGain({ cur = 900, max = 1000 }, 50, true), Logic.XpGain({ cur = 100, max = 1000 }, 160, false) })
      .toEqual({ 150, 60 })
    expect({ Logic.SplitDuration(3725) }).toEqual({ 1, 2, 5 })
  end)

  it("shows the reagent the player carries, and colours a low count", function()
    local mage = Logic.SUPPLIES.MAGE
    expect({ Logic.SupplyItem(mage, { [17020] = 4 }), Logic.SupplyItem(mage, {}) }).toEqual({ 17020, 17031 })
    expect({ Logic.SupplyLevel(mage, 0), Logic.SupplyLevel(mage, 2), Logic.SupplyLevel(mage, 10) })
      .toEqual({ "danger", "warning", "normal" })
    expect(Logic.SupplyLevel(Logic.SUPPLIES.HUNTER, 120)).toBe("warning")
  end)
end)

describe("Info Bar experience, supplies and hearthstone (P14-4)", function()
  it("shows experience with rested XP, its pace and the time to level", function()
    local t = start()
    t.on()
    t.ctl.Advance(600)
    t.s.xp = 820
    t.ctl.Fire("PLAYER_XP_UPDATE", "player")
    expect(t.values()[6]).toBe("xp=82% +40%")
    local hover = table.concat(t.hover("xp"), "\n")
    expect(hover).toContain("820 / 1,000 XP (82%)")
    expect(hover).toContain("Rested: 400 XP")
    expect(hover).toContain("This session: 1,200 XP an hour")
    expect(hover).toContain("Next level in 9 m")
    t.ns.DB:Set("modules.InfoBar.xpMode", "level")
    expect(t.values()[6]).toBe("xp=9 m")
    t.s.xp = nil
    t.ctl.Fire("PLAYER_XP_UPDATE", "player")
    expect(t.values()[6]).toBe("xp=Max")
  end)

  it("counts a hunter's arrows and a mage's runes, and turns red when they run out", function()
    local t = start({ class = "HUNTER" })
    t.s.bag = { { 2512, 200 }, { 4306, 20 }, { 2515, 40 } }
    t.on()
    t.M:SetShown("supply", true)
    expect({ t.values()[7], t.token("supply") }).toEqual({ "supply=240", "text.primary" })
    t.s.bag = { { 2512, 30 } }
    t.ctl.Fire("BAG_UPDATE_DELAYED")
    expect({ t.values()[7], t.token("supply") }).toEqual({ "supply=30", "danger" })
    local m = start({ class = "MAGE" })
    m.s.items[17031] = 2
    m.on()
    m.M:SetShown("supply", true)
    expect({ m.values()[7], m.token("supply") }).toEqual({ "supply=2", "warning" })
    local w = start()
    w.on()
    w.M:SetShown("supply", true)
    expect(w.values()[7]).toBe("supply=—")
  end)

  it("counts the hearthstone down and says where it goes", function()
    local t = start()
    t.on()
    t.M:SetShown("hearth", true)
    expect({ t.values()[7], t.token("hearth") }).toEqual({ "hearth=Ready", "success" })
    t.ctl.Advance(5) -- the client's clock never reads 0
    t.s.hearth = { t.ctl.now, 1800 }
    t.ctl.Advance(1)
    expect(t.values()[7]).toBe("hearth=29 m")
    expect(t.hover("hearth")[2]).toBe("Bound to Goldshire")
    t.ctl.Advance(1800)
    expect(t.values()[7]).toBe("hearth=Ready")
    t.env.SlashCmdList.CRAFTBUDDY("lang tr")
    expect(t.values()[7]).toBe("hearth=Hazır")
  end)
end)

describe("InfoBar.Logic gold and clock", function()
  it("shows gold with two decimals, and the clock the player picked", function()
    expect({ Logic.GoldText(30200, ","), Logic.GoldText(38700, ","), Logic.GoldText(8799, "."), Logic.GoldText(1234567, ",") })
      .toEqual({ "3,02", "3,87", "0.87", "123,45" })
    expect({ Logic.ClockPick("local", "21:04", "20:04"), Logic.ClockPick("realm", "21:04", "20:04"),
      Logic.ClockPick("both", "21:04", "20:04", " · "), Logic.ClockPick("realm", "21:04", nil) })
      .toEqual({ "21:04", "20:04", "21:04 · 20:04", "21:04" })
  end)
end)
