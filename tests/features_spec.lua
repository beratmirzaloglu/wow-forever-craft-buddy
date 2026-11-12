-- Services/Features (P23-13, docs/26 §5): the feature switches the modules register and presets applied by id.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local Features = ns.Services.Features

local ALL = { "professions.sound", "professions.lure", "professions.guide", "professions.skinning", "professions.tracking",
  "infobar.bar", "conveniences.repair", "conveniences.junk", "conveniences.food", "conveniences.loot", "conveniences.bop",
  "conveniences.duel", "conveniences.invite", "conveniences.resurrect" }

describe("Features registry", function()
  it("lists every module's switches in sidebar order, all off", function()
    local ids = {}
    for i, f in ipairs(Features:List()) do ids[i] = f.id end
    expect(ids).toEqual(ALL)
    expect({ Features:Count() }).toEqual({ 0, 14 })
    expect({ Features:Get("infobar.bar").page, Features:Get("professions.tracking").icon }).toEqual({ "InfoBar", "spark" })
  end)

  it("switches a feature through its module's own setting, and applies a preset by id", function()
    Features:Set("conveniences.repair", true)
    expect(ns.DB:Get("modules.Conveniences.repair.enabled")).toBe(true)
    expect(Features:Apply({ "professions.skinning", "nope", "professions.tracking" })).toBe(2)
    expect({ ns.DB:Get("modules.Professions.skinning.enabled"), ns.DB:Get("modules.Professions.tracking.enabled"), (Features:Count()) })
      .toEqual({ true, true, 3 })
    for _, id in ipairs({ "conveniences.repair", "professions.skinning", "professions.tracking" }) do Features:Set(id, false) end
  end)

  it("drops a module's features while it is off", function()
    ns.ModuleManager:SetEnabled("Professions", false)
    expect({ Features:Get("professions.sound"), select(2, Features:Count()) }).toEqual({ nil, 9 })
    ns.ModuleManager:SetEnabled("Professions", true)
    expect(select(2, Features:Count())).toBe(14)
  end)
end)
