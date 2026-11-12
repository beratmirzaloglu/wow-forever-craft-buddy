-- UI/Integrations/GameOptions (V19, docs/12-COMPATIBILITY.md §3): CraftBuddy in the game's Options →
-- AddOns list. Picking it closes Options and opens CraftBuddy's Settings page; Options reopening on
-- CraftBuddy's page leaves it there with its button; the integration switch and both languages.

local registered = {}
local env, ctl, ns = T.WoW.Boot({ globals = {
  UISpecialFrames = {},
  Settings = {
    RegisterCanvasLayoutCategory = function(frame, name)
      local category = { frame = frame, name = name }
      registered[#registered + 1] = category
      return category
    end,
    RegisterAddOnCategory = function(category) category.addon = true end,
  },
  HideUIPanel = function(frame) frame:Hide() end,
} })
local MF, GameOptions = ns.UI.MainFrame, ns.UI.GameOptions
local options = env.CreateFrame("Frame", "SettingsPanel", env.UIParent)
options:Hide()

local function craftbuddyShown()
  local window = MF:GetWindow()
  return window ~= nil and window:IsShown() == true and MF:GetPage() == "Settings"
end

-- The client closing the Options window: the window first, then the page inside it.
local function closeOptions(panel)
  options:Hide()
  panel:Hide()
end

describe("Game Options entry", function()
  it("is registered once at login as an AddOns category named CraftBuddy", function()
    local panel, category = GameOptions:GetPanel()
    expect({ ns.Integrations:GetState("options"), #registered, category.name, category.addon, category.frame == panel })
      .toEqual({ "active", 1, "CraftBuddy", true, true })
    expect({ panel:IsShown(), panel.button.label:GetText() }).toEqual({ false, "Open CraftBuddy settings" })
  end)

  it("opens CraftBuddy's settings when picked in the list, and closes Options", function()
    local panel = GameOptions:GetPanel()
    options:Show()
    panel:Show() -- the player picked CraftBuddy
    ctl.Advance(0)
    expect({ options:IsShown(), craftbuddyShown() }).toEqual({ false, true })
    panel:Hide() -- went with the Options window
    MF:GetWindow():Hide()
  end)

  it("stays on its page when Options reopens on it, and opens CraftBuddy when picked again", function()
    local panel = GameOptions:GetPanel()
    options:Show()
    panel:Show() -- the Options window opened on the page it showed last
    ctl.Advance(0)
    expect({ options:IsShown(), craftbuddyShown() }).toEqual({ true, false })
    panel:Hide() -- another category
    panel:Show() -- and CraftBuddy again
    ctl.Advance(0)
    expect({ options:IsShown(), craftbuddyShown() }).toEqual({ false, true })
    closeOptions(panel)
    MF:GetWindow():Hide()
  end)

  it("opens CraftBuddy from its button too", function()
    local panel = GameOptions:GetPanel()
    options:Show()
    panel:Show() -- reopened on CraftBuddy: stays
    ctl.Advance(0)
    panel.button:GetScript("OnClick")(panel.button, "LeftButton")
    ctl.Advance(0)
    expect({ options:IsShown(), craftbuddyShown() }).toEqual({ false, true })
    panel:Hide()
    MF:GetWindow():Hide()
  end)

  it("only names /craftbuddy while the integration is off, in both languages", function()
    local panel = GameOptions:GetPanel()
    ns.Integrations:SetEnabled("options", false)
    expect({ panel.button:IsShown(), panel.body:GetText() })
      .toEqual({ false, "This entry is turned off in CraftBuddy's settings. Type /craftbuddy to open CraftBuddy." })
    options:Show()
    panel:Show()
    ctl.Advance(0)
    panel:Hide()
    panel:Show()
    ctl.Advance(0)
    expect({ options:IsShown(), craftbuddyShown() }).toEqual({ true, false })
    closeOptions(panel)
    ns.Integrations:SetEnabled("options", true)
    ns.Locale:Set("trTR")
    expect({ panel.button:IsShown(), panel.button.label:GetText() }).toEqual({ true, "CraftBuddy ayarlarını aç" })
    ns.Locale:Set("enUS")
    expect({ #registered, ctl.errors }).toEqual({ 1, {} })
  end)
end)
