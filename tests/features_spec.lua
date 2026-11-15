-- Services/Features (P23-13, docs/26 §5): the feature switches the modules register and presets applied by id.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local Features = ns.Services.Features

-- The switches on at a fresh install: the layer features (user decision 2026-11-15, ADR-082).
local ON_BY_DEFAULT = { "layers.share", "layers.notify", "layers.hop" }

-- A few of the switches the modules register (the list grows with every feature).
local SOME = { "professions.sound", "professions.guide", "professions.skinning", "professions.tracking", "infobar.bar",
  "conveniences.repair", "conveniences.junk", "conveniences.resurrect" }

describe("Features registry", function()
  it("lists every module's switches in sidebar order, all off but the layer ones (ADR-082)", function()
    local ids, index = {}, {}
    for i, f in ipairs(Features:List()) do ids[i] = f.id; index[f.id] = i end
    for _, id in ipairs(SOME) do expect(index[id] ~= nil).toBe(true) end
    expect(index["professions.sound"] < index["infobar.bar"] and index["infobar.bar"] < index["conveniences.repair"]).toBe(true)
    expect({ Features:Count() }).toEqual({ #ON_BY_DEFAULT, #ids })
    for _, id in ipairs(ON_BY_DEFAULT) do expect(Features:IsOn(id)).toBe(true) end
    expect({ Features:Get("infobar.bar").page, Features:Get("professions.tracking").icon }).toEqual({ "InfoBar", "spark" })
  end)

  it("switches a feature through its module's own setting, and applies a preset by id", function()
    Features:Set("conveniences.repair", true)
    expect(ns.DB:Get("modules.Conveniences.repair.enabled")).toBe(true)
    expect(Features:Apply({ "professions.skinning", "nope", "professions.tracking" })).toBe(2)
    expect({ ns.DB:Get("modules.Professions.skinning.enabled"), ns.DB:Get("modules.Professions.tracking.enabled"), (Features:Count()) })
      .toEqual({ true, true, 3 + #ON_BY_DEFAULT })
    for _, id in ipairs({ "conveniences.repair", "professions.skinning", "professions.tracking" }) do Features:Set(id, false) end
  end)

  it("drops a module's features while it is off", function()
    local total, own = select(2, Features:Count()), 0
    for _, f in ipairs(Features:List()) do if f.owner == "Professions" then own = own + 1 end end
    ns.ModuleManager:SetEnabled("Professions", false)
    expect({ Features:Get("professions.sound"), select(2, Features:Count()) }).toEqual({ nil, total - own })
    ns.ModuleManager:SetEnabled("Professions", true)
    expect(select(2, Features:Count())).toBe(total)
  end)
end)
