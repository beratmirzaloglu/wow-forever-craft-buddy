-- UI/Dev/Lab (docs/26 §11.4): the experimental test window. It opens from /craftbuddy lab and Settings, crafts
-- five of the selected recipe through the client's call, puts the enchant macro and the next disenchant on its
-- two secure macro buttons, reads the open vendor, and says each result in the chat in the chosen language.

local crafted = {}
local open = true
local globals = {
  UISpecialFrames = {},
  ProfessionsFrame = { CraftingPage = { SchematicForm = {
    GetRecipeInfo = function() return { recipeID = 2393, name = "Simple Chest" } end } } },
  C_TradeSkillUI = { CraftRecipe = function(id, n) crafted[#crafted + 1] = id .. "x" .. n end },
  Enum = { PlayerInteractionType = { Merchant = 5 } },
  C_PlayerInteractionManager = { IsInteractingWithNpcOfType = function() return open end },
  GetMerchantNumItems = function() return 2 end,
  GetMerchantItemID = function(i) return ({ 3371, 2320 })[i] end,
  GetMerchantItemInfo = function(i)
    if i == 1 then return "Empty Vial", nil, 4, 1, -1, true, true, false end
    return "Coarse Thread", nil, 10, 1, 5, true, true, false
  end,
}

local env, ctl, ns = T.WoW.Boot({ globals = globals })
local Lab = ns.UI.Lab

local function chatSince(before)
  return table.concat(ctl.chat, "\n", before + 1)
end

describe("Lab.NextDisenchant", function()
  it("takes the first green to purple weapon or armor that is not locked", function()
    local info = { [1] = { classID = 15 }, [2] = { classID = 4 }, [3] = { classID = 2 }, [4] = { classID = 2 } }
    local items = {
      { itemID = 1, quality = 2 }, -- not gear
      { itemID = 2, quality = 1 }, -- grey/white
      { itemID = 3, quality = 3, locked = true },
      { itemID = 4, quality = 2, bag = 0, slot = 4 },
    }
    expect(Lab.NextDisenchant(items, function(id) return info[id] end).itemID).toBe(4)
    expect(Lab.NextDisenchant({}, function() return nil end)).toBeNil()
  end)
end)

describe("Lab", function()
  it("opens from /craftbuddy lab with its four tests and the selected recipe", function()
    env.SlashCmdList.CRAFTBUDDY("lab")
    local f = Lab:GetFrame()
    expect({ f:IsShown(), f.title:GetText(), f.craftNote:GetText(), f.craft:IsEnabled() })
      .toEqual({ true, "Experimental tests", "Selected: Simple Chest", true })
    expect(f.enchant:GetAttribute("macrotext")).toBe(Lab.ENCHANT_MACRO)
    expect({ f.enchant:GetAttribute("type"), f.disenchant:GetAttribute("type") }).toEqual({ "macro", "macro" })
  end)

  it("asks the client to craft five and says so", function()
    local before = #ctl.chat
    Lab:Craft()
    expect(crafted).toEqual({ "2393x5" })
    expect(chatSince(before)).toContain("Test · Bulk craft: asked the game to craft 5 × Simple Chest.")
  end)

  it("reads the vendor: price and stock, unlimited for -1", function()
    local before = #ctl.chat
    Lab:ReadVendor()
    local out = chatSince(before)
    expect(out).toContain("Test · Vendor prices: 2 items for gold.")
    expect(out).toContain("Empty Vial")
    expect(out).toContain("unlimited")
    expect(out).toContain("5 in stock")
    open = false
    before = #ctl.chat
    Lab:ReadVendor()
    expect(chatSince(before)).toContain("no vendor is open.")
  end)

  it("speaks Turkish, and closes from its button and the command", function()
    ns.Locale:Set("trTR")
    local f = Lab:GetFrame()
    expect(f.title:GetText()).toBe("Deneysel testler")
    ns.Locale:Set("enUS")
    f.close:GetScript("OnClick")(f.close, "LeftButton")
    expect(f:IsShown()).toBe(false)
    env.SlashCmdList.CRAFTBUDDY("lab")
    env.SlashCmdList.CRAFTBUDDY("lab")
    expect(f:IsShown()).toBe(false)
    expect(ctl.errors).toEqual({})
  end)
end)
