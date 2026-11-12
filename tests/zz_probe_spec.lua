local profs = { { "Enchanting", 103, 150, 333 }, { "Tailoring", 104, 150, 197 }, { "Cooking", 125, 150, 185 }, { "First Aid", 45, 75, 129 }, { "Fishing", 136, 150, 356 } }
local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {},
  UnitName = function() return "Luna" end, GetRealmName = function() return "Forever" end,
  GetProfessions = function() return 1, 2, 3, 4, 5 end,
  GetProfessionInfo = function(i) local p = profs[i]; return p[1], nil, p[2], p[3], 0, 0, p[4] end,
  C_Container = { GetContainerNumSlots = function() return 4 end, GetContainerItemInfo = function(b, s) if s == 1 then return { itemID = 2575, quality = 2, stackCount = 1 } end end },
} })
describe("probe", function() it("opens every page and tab", function()
  local MF = ns.UI.MainFrame
  for _, id in ipairs(ns.UI.Sidebar.Pages and {} or {}) do end
  for _, key in ipairs({ "ENCHANTING", "TAILORING", "COOKING", "FIRST_AID", "FISHING", "MINING", "LOCKPICKING" }) do
    MF:Open("Prof:" .. key)
    local page = ns.Modules.Professions.ProfPage:GetPage(key)
    for _, t in ipairs(page.tabs.tabs) do t:GetScript("OnClick")(t, "LeftButton"); ctl.Advance(0.5) end
  end
  for _, id in ipairs({ "Characters", "InfoBar", "Conveniences", "Reminders", "Support", "Settings" }) do
    MF:Open(id); ctl.Advance(0.5)
    local page = id == "Settings" and ns.UI.SettingsPage:GetPage()
    if page then for _, t in ipairs(page.tabs.tabs) do t:GetScript("OnClick")(t, "LeftButton"); ctl.Advance(0.5) end end
  end
  for _, e in ipairs(ns.Util.GetErrors()) do print(e.source, e.message) end
  for _, e in ipairs(ctl.errors) do print("ERR", e) end
end) end)
