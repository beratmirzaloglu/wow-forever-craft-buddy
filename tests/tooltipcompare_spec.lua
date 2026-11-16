-- Shift on CraftBuddy's item tooltip (Missing recipes, Items): the worn items of that slot beside it.

local shift, worn = false, { [11] = "ring A", [12] = "ring B", [5] = "chest" }
local env, ctl, ns = T.WoW.Boot({ globals = {
  IsShiftKeyDown = function() return shift end,
  GetInventoryItemLink = function(unit, slot) return unit == "player" and worn[slot] or nil end,
  C_Item = { GetItemInfoInstant = function(id)
    local loc = ({ [100] = "INVTYPE_FINGER", [101] = "INVTYPE_CHEST", [102] = "INVTYPE_FEET", [103] = "INVTYPE_BAG" })[id]
    return id, "Armor", "Misc", loc or "", 0, 4, 0
  end, GetItemStats = function(link)
    return ({ ["item:101"] = { ITEM_MOD_AGILITY_SHORT = 5, ITEM_MOD_STAMINA_SHORT = 3, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 4.8 },
      chest = { ITEM_MOD_STAMINA_SHORT = 8, ITEM_MOD_INTELLECT_SHORT = 1, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 12 } })[link]
  end },
} })
local Tooltip = ns.UI.Tooltip

-- The stub GameTooltip draws no items: these record what was asked.
local create = env.CreateFrame
env.CreateFrame = function(kind, name, ...)
  local f = create(kind, name, ...)
  if kind == "GameTooltip" then
    f.SetItemByID = function(self, id) self:ClearLines(); self:AddLine("item " .. id) end
    f.SetInventoryItem = function(self, _, slot) self:ClearLines(); self:AddLine("worn " .. worn[slot]) end
  end
  return f
end

local function show(itemID)
  Tooltip:Show(env.UIParent, "ANCHOR_RIGHT", { { "Recipe", "text.primary" } })
  return Tooltip:ShowItemUnder(itemID)
end

local function update(tip) tip:GetScript("OnUpdate")(tip, 0.1) end

describe("Item tooltip comparison", function()
  it("shows what is worn in the item's slots while Shift is held", function()
    local tip = show(100)
    expect(tip ~= nil).toBe(true)
    expect(env.CraftBuddyCompareTooltip1 == nil or not env.CraftBuddyCompareTooltip1:IsShown()).toBe(true)
    shift = true
    update(tip)
    local one, two = env.CraftBuddyCompareTooltip1, env.CraftBuddyCompareTooltip2
    expect({ one:IsShown(), one.__lines[1], two:IsShown(), two.__lines[1] }).toEqual({ true, "worn ring A", true, "worn ring B" })
    expect(one.header:GetText()).toBe("Equipped")
    shift = false
    update(tip)
    expect({ one:IsShown(), two:IsShown() }).toEqual({ false, false })
  end)

  it("compares what a recipe makes, while the recipe item is shown", function()
    shift = false
    Tooltip:Show(env.UIParent, "ANCHOR_RIGHT", { { "Plans", "text.primary" } })
    local tip = Tooltip:ShowItemUnder(103, 101) -- the plans are not gear; the chest they make is
    expect(tip.__lines[1]).toBe("item 103")
    shift = true
    update(tip)
    expect({ env.CraftBuddyCompareTooltip1:IsShown(), env.CraftBuddyCompareTooltip1.__lines[1] }).toEqual({ true, "worn chest" })
    shift = false
    update(tip)
  end)

  it("lists what changes, gains and losses, under the worn item", function()
    shift = true
    local tip = show(101)
    update(tip)
    local lines = env.CraftBuddyCompareTooltip1.__lines
    expect(lines[1]).toBe("worn chest")
    expect(lines[3]).toBe("If you replace this item, the following stat changes will occur:")
    expect({ lines[4], lines[5], lines[6], lines[7] }).toEqual({ "-7.2 damage per second", "+5 Agility", "-5 Stamina", "-1 Intellect" })
    expect(#ns.UI.Tooltip.StatDelta({ ITEM_MOD_STAMINA_SHORT = 3 }, { ITEM_MOD_STAMINA_SHORT = 3 })).toBe(0) -- nothing differs
    ns.Locale:Set("trTR")
    tip = show(101)
    update(tip)
    expect({ env.CraftBuddyCompareTooltip1.__lines[4], env.CraftBuddyCompareTooltip1.__lines[6] }).toEqual({ "-7,2 saniye başı hasar", "-5 Dayanım" })
    ns.Locale:Set("enUS")
    shift = false
    update(tip)
  end)

  it("shows one for one slot, none for an empty slot or what is not gear, and goes with the item tooltip", function()
    shift = true
    local tip = show(101)
    update(tip)
    expect({ env.CraftBuddyCompareTooltip1:IsShown(), env.CraftBuddyCompareTooltip2:IsShown() }).toEqual({ true, false })
    expect(env.CraftBuddyCompareTooltip1.__lines[1]).toBe("worn chest")
    tip:Hide()
    expect(env.CraftBuddyCompareTooltip1:IsShown()).toBe(false)
    expect(Tooltip.CompareSlots(102)).toEqual({}) -- nothing worn on the feet
    expect(Tooltip.CompareSlots(103)).toEqual({}) -- a bag
    ns.Locale:Set("trTR")
    tip = show(101)
    update(tip)
    expect(env.CraftBuddyCompareTooltip1.header:GetText()).toBe("Giyili")
    ns.Locale:Set("enUS")
    shift = false
    expect(ctl.errors).toEqual({})
  end)
end)
