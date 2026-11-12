-- UI/Widgets/SortableList (P12-7, docs/16-FEATURE-INFOBAR.md §Sayfa): rows with a switch, a glyph or
-- game icon, the name and up/down buttons; the ends cannot move further; disabled lists do nothing;
-- rows are reused; names follow the language.

local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
local SortableList, Theme = ns.UI.SortableList, ns.UI.Theme

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local log = {}
local list = SortableList:Create(env.UIParent, {
  onToggle = function(id, on) log[#log + 1] = "toggle:" .. id .. ":" .. tostring(on) end,
  onMove = function(id, delta) log[#log + 1] = "move:" .. id .. ":" .. delta end,
})

local function entries()
  return {
    { id = "coords", icon = "compass", textKey = "INFOBAR_ELEMENT_COORDS", on = true },
    { id = "money", icon = "coin", textKey = "INFOBAR_ELEMENT_MONEY", on = false },
    { id = "cloak", icon = 133768, text = "Cloak", on = true },
  }
end

describe("SortableList", function()
  it("shows one row per entry with its switch, icon and name; the ends cannot move further", function()
    list:SetEntries(entries())
    expect(list:GetHeight()).toBe(3 * Theme.size.rowCompact)
    local coords, money, cloak = list:GetRow("coords"), list:GetRow("money"), list:GetRow("cloak")
    expect({ coords.label:GetText(), money.label:GetText(), cloak.label:GetText() }).toEqual({ "Coordinates", "Gold", "Cloak" })
    expect({ coords.toggle:GetChecked(), money.toggle:GetChecked() }).toEqual({ true, false })
    expect({ coords.icon.craftbuddyToken, money.icon.craftbuddyToken, money.label.craftbuddyToken }).toEqual({ "text.secondary", "text.muted", "text.secondary" })
    expect({ coords.up:IsEnabled(), coords.down:IsEnabled(), money.up:IsEnabled(), cloak.down:IsEnabled() })
      .toEqual({ false, true, true, false })
    expect({ coords.line:IsShown(), cloak.line:IsShown() }).toEqual({ true, false })
  end)

  it("reports switches and moves to the caller", function()
    fire(list:GetRow("money").toggle, "OnClick")
    fire(list:GetRow("money").up, "OnClick", "LeftButton")
    fire(list:GetRow("coords").down, "OnClick", "LeftButton")
    expect(log).toEqual({ "toggle:money:true", "move:money:-1", "move:coords:1" })
  end)

  it("does nothing while disabled", function()
    log = {}
    list:SetEnabled(false)
    fire(list:GetRow("money").toggle, "OnClick")
    fire(list:GetRow("money").down, "OnClick", "LeftButton")
    expect({ log, list:GetRow("money").up:IsEnabled(), list:IsEnabled() }).toEqual({ {}, false, false })
    list:SetEnabled(true)
  end)

  it("reuses its rows for fewer entries and follows the language", function()
    list:SetEntries({ entries()[2] })
    expect({ list:GetRow("coords"), list:GetHeight(), list:GetRow("money").up:IsEnabled() }).toEqual({ nil, Theme.size.rowCompact, false })
    ns.Locale:Set("trTR")
    expect(list:GetRow("money").label:GetText()).toBe("Para")
    ns.Locale:Set("enUS")
    expect(ctl.errors).toEqual({})
  end)
end)
