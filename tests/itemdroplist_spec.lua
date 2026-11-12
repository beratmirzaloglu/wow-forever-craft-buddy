-- UI/Widgets/ItemDropList (P11-5, docs/04-UI-UX.md §3, docs/13-FEATURE-CONVENIENCES.md §Sayfa): a
-- drop box that takes the item on the cursor, rows with icon, quality-colored name and ✕, the
-- empty line, items that load into the client's cache later, and the language switch.

local cache = {
  [6948] = { "Hearthstone", 1, 134414 },
  [3300] = { "Rabbit's Foot", 0, 133854 },
}
local cursor -- { itemID, link } while the cursor holds an item
local requested, cleared = {}, 0
local QUALITY = { [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 } }

local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  C_Item = {
    GetItemInfo = function(id)
      local c = cache[id]
      if c then return c[1], "|Hitem:" .. id .. "|h[" .. c[1] .. "]|h", c[2], 1, 0, "", "", 1, "", c[3], 1 end
    end,
    GetItemInfoInstant = function(id) return id, "", "", "", 133000 + id % 1000, 15, 0 end,
    GetItemQualityColor = function(q) local c = QUALITY[q]; if c then return c[1], c[2], c[3], "ffffffff" end end,
    RequestLoadItemDataByID = function(id) requested[#requested + 1] = id end,
  },
  GetCursorInfo = function() if cursor then return "item", cursor[1], cursor[2] end end,
  ClearCursor = function() cursor = nil; cleared = cleared + 1 end,
} })
local ItemDropList, Theme = ns.UI.ItemDropList, ns.UI.Theme

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function heightFor(rows)
  return Theme.size.control + Theme.space[2] + math.max(rows, 1) * Theme.size.rowCompact
end

local function create(log)
  return ItemDropList:Create(env.CreateFrame("Frame", nil, env.UIParent), {
    onDrop = function(itemID, link) log[#log + 1] = { "drop", itemID, link } end,
    onRemove = function(itemID) log[#log + 1] = { "remove", itemID } end,
  })
end

describe("ItemDropList", function()
  it("starts empty: the drop box and one line telling what to do", function()
    local list = create({})
    expect({ list.box.label:GetText(), list.empty:IsShown(), list.empty:GetText(), list:GetHeight() })
      .toEqual({ "Drop an item here", true, "No items yet. Drag one from your bags onto the box above.", heightFor(0) })
    expect(list.box.border.craftbuddyToken).toBe("border.strong")
  end)

  it("lists items with their icon and name in their quality color", function()
    local list = create({})
    list:SetItems({ 6948, 3300 })
    local hearth, foot = list:GetRow(6948), list:GetRow(3300)
    expect({ hearth.name:GetText(), hearth.quality, hearth.tile.icon, hearth.name.craftbuddyToken })
      .toEqual({ "Hearthstone", 1, 134414, nil })
    expect({ foot.name:GetText(), foot.quality, list.empty:IsShown(), list:GetHeight() })
      .toEqual({ "Rabbit's Foot", 0, false, heightFor(2) })
    expect({ select(5, foot:GetPoint(1)) }).toEqual({ -(Theme.size.control + Theme.space[2] + Theme.size.rowCompact) })
    expect({ Theme.qualityColor(0) }).toEqual({ 0.62, 0.62, 0.62 })
  end)

  it("shows an item it does not know yet by its ID and fills it in once it loads", function()
    local list = create({})
    list:SetItems({ 4242 })
    local row = list:GetRow(4242)
    expect({ row.name:GetText(), row.name.craftbuddyToken, row.tile.icon, requested }).toEqual({ "item 4242", "text.muted", 133242, { 4242 } })
    list:Refresh() -- still waiting: asked once only
    expect(requested).toEqual({ 4242 })
    expect(ns.Events:Has("ITEM_DATA_LOAD_RESULT")).toBe(true)

    cache[4242] = { "Linen Cloth", 1, 132889 }
    ctl.Fire("ITEM_DATA_LOAD_RESULT", 4242, true)
    expect({ row.name:GetText(), row.name.craftbuddyToken, row.tile.icon }).toEqual({ "Linen Cloth", nil, 132889 })
    expect(ns.Events:Has("ITEM_DATA_LOAD_RESULT")).toBe(false) -- nothing waits any more
  end)

  it("takes the item on the cursor when it is dropped or clicked on the box", function()
    local log = {}
    local list = create(log)
    fire(list.box, "OnReceiveDrag")
    expect(log).toEqual({}) -- nothing on the cursor
    cursor = { 3300, "|Hitem:3300|h[Rabbit's Foot]|h" }
    fire(list.box, "OnEnter")
    expect({ list.box.border.craftbuddyToken, list.box.fill.craftbuddyToken, list.box.label.craftbuddyToken })
      .toEqual({ "accent.rim", "accent.soft", "text.primary" })
    fire(list.box, "OnReceiveDrag")
    expect({ log, cursor, cleared }).toEqual({ { { "drop", 3300, "|Hitem:3300|h[Rabbit's Foot]|h" } }, nil, 1 })
    expect(list.box.border.craftbuddyToken).toBe("border.strong") -- the cursor is empty again
    cursor = { 6948 }
    fire(list.box, "OnClick", "LeftButton")
    fire(list.box, "OnLeave")
    expect({ #log, log[2][2], list.box.label.craftbuddyToken }).toEqual({ 2, 6948, "text.muted" })
  end)

  it("removes with the ✕ and reuses its rows", function()
    local log = {}
    local list = create(log)
    list:SetItems({ 6948, 3300 })
    local row = list:GetRow(3300)
    fire(row.remove, "OnClick", "LeftButton")
    expect(log).toEqual({ { "remove", 3300 } })
    list:SetItems({ 6948 })
    expect({ list:GetRow(3300), row:IsShown(), #list.rows, list:GetHeight() }).toEqual({ nil, false, 2, heightFor(1) })
    list:SetItems({})
    expect({ list.empty:IsShown(), list:GetHeight() }).toEqual({ true, heightFor(0) })
  end)

  it("follows the language", function()
    local list = create({})
    list:SetItems({ 7777 })
    ns.Locale:Set("trTR")
    expect({ list.box.label:GetText(), list:GetRow(7777).name:GetText() }).toEqual({ "Eşyayı buraya sürükle", "eşya 7777" })
    list:SetItems({})
    expect(list.empty:GetText()).toBe("Henüz eşya yok. Çantandan bir eşyayı yukarıdaki kutuya sürükle.")
    ns.Locale:Set("enUS")
    expect(ctl.errors).toEqual({})
  end)
end)

describe("Compat item display", function()
  it("gives the icon without the cache, name and quality with it", function()
    expect({ ns.Compat.GetItemDisplay(6948) }).toEqual({ "Hearthstone", 1, 134414 })
    expect({ ns.Compat.GetItemDisplay(5555) }).toEqual({ nil, nil, 133555 })
    expect(ns.Compat.GetQualityColor(9)).toBeNil()
    local r, g, b = Theme.color("text.primary")
    expect({ Theme.qualityColor(9) }).toEqual({ r, g, b })
  end)
end)
