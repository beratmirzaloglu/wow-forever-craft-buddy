-- Support page (docs/04-UI-UX.md §4.10, ADR-035): the data (links and wallets, the same on the
-- CurseForge page and in FUNDING.yml), shortened addresses, the cards, the compact copy window and
-- both languages.

local function read(path)
  local fh = assert(io.open(T.root .. path, "r"))
  local text = fh:read("*a")
  fh:close()
  return text
end

local function plain(text) -- a literal for string.find
  return (text:gsub("%p", "%%%0"))
end

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local function labelOf(row)
  return row.label:GetText()
end

describe("Support data", function()
  local _, _, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
  local data, L = ns.Data.Support, ns.L

  it("lists links with a name, an https url and a description, ids unique", function()
    local ids = {}
    for _, link in ipairs(data.links) do
      expect(ids[link.id]).toBeNil()
      ids[link.id] = true
      expect(type(link.name)).toBe("string")
      expect(L[link.descKey] ~= link.descKey).toBe(true)
      if link.url ~= nil then expect(link.url:find("^https://[%w%.%-/]+$") ~= nil).toBe(true) end
    end
    expect(ids.coffee and ids.sponsors).toBe(true)
  end)

  it("gives every wallet a coin, a network and an address without spaces", function()
    local ids = {}
    for _, wallet in ipairs(data.wallets) do
      expect(ids[wallet.id]).toBeNil()
      ids[wallet.id] = true
      expect({ type(wallet.name), type(wallet.network) }).toEqual({ "string", "string" })
      expect(wallet.address:find("^%w+$") ~= nil).toBe(true)
    end
  end)

  it("has the same links and addresses as the CurseForge page and FUNDING.yml", function()
    local project, funding = read("docs/curseforge/PROJECT.md"), read(".github/FUNDING.yml")
    local accounts = { sponsors = { "^https://github%.com/sponsors/(%w[%w%-]*)$", "github" },
      coffee = { "^https://buymeacoffee%.com/(%w[%w%-_]*)$", "buy_me_a_coffee" } }
    for _, link in ipairs(ns.UI.SupportPage.Pure.Links()) do
      expect(project:find(plain(link.url)) ~= nil).toBe(true)
      local account = accounts[link.id]
      local user = link.url:match(account[1])
      expect(user ~= nil).toBe(true)
      expect(funding:find("\n" .. account[2] .. ": " .. plain(user) .. "\n") ~= nil).toBe(true)
    end
    for _, wallet in ipairs(data.wallets) do
      expect(project:find(plain(wallet.address)) ~= nil).toBe(true)
    end
  end)
end)

describe("Support page", function()
  local env, ctl, ns = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
  local MF, Page, Dialog, Theme = ns.UI.MainFrame, ns.UI.SupportPage, ns.UI.ExportDialog, ns.UI.Theme
  local Pure = Page.Pure
  -- Test data: an empty link and wallet are left out.
  ns.Data.Support = {
    links = {
      { id = "coffee", name = "Buy Me a Coffee", url = "https://buymeacoffee.com/nestie", descKey = "SUPPORT_COFFEE_DESC" },
      { id = "sponsors", name = "GitHub Sponsors", url = "https://github.com/sponsors/craftbuddy", descKey = "SUPPORT_SPONSORS_DESC" },
      { id = "later", name = "Later", url = "", descKey = "SUPPORT_SPONSORS_DESC" },
    },
    wallets = {
      { id = "btc", name = "Bitcoin (BTC)", network = "Bitcoin", address = "bc1qxy2kgdygjrsqtzq2n0yrf2493p83kkfjhx0wlh" },
      { id = "none", name = "Nothing", network = "Nowhere", address = nil },
    },
  }
  local page

  it("keeps entries that have a link or an address, in data order", function()
    local names = {}
    for i, link in ipairs(Pure.Links()) do names[i] = link.id end
    expect(names).toEqual({ "coffee", "sponsors" })
    expect(#Pure.Wallets()).toBe(1)
    expect(Pure.Wallets({ wallets = {} })).toEqual({})
    expect(Pure.Links({})).toEqual({})
  end)

  it("shortens long addresses and keeps short ones", function()
    expect(Pure.ShortAddress("bc1qxy2kgdygjrsqtzq2n0yrf2493p83kkfjhx0wlh")).toBe("bc1qxy…0wlh")
    expect(Pure.ShortAddress("0x12345678")).toBe("0x12345678")
    expect(Pure.ShortAddress(nil)).toBe("")
  end)

  it("opens from the sidebar item and /craftbuddy support: platforms, crypto and free ways", function()
    env.SlashCmdList.CRAFTBUDDY("support")
    page = Page:GetPage()
    expect({ MF:GetPage(), page:IsShown(), page.title:GetText(), page.subtitle:GetText() })
      .toEqual({ "Support", true, "Support CraftBuddy", "CraftBuddy is free and every feature is for everyone" })
    local links, crypto, free = page:GetCard("links"), page:GetCard("crypto"), page:GetCard("free")
    expect({ links.overline:GetText(), crypto.overline:GetText(), free.overline:GetText() })
      .toEqual({ "SUPPORT PLATFORMS", "CRYPTO", "FREE WAYS TO HELP" })
    expect({ #links.rows, labelOf(links.rows[1]), labelOf(links.rows[2]) }).toEqual({ 2, "Buy Me a Coffee", "GitHub Sponsors" })
    expect({ links.rows[1].control.variant, links.rows[2].control.variant }).toEqual({ "primary", "secondary" })
    expect({ links.rows[1].control.label:GetText(), links.rows[1].desc:GetText() })
      .toEqual({ "Copy link", "A coffee, once or whenever you like." })
    expect({ crypto:IsShown(), labelOf(crypto.rows[1]), crypto.rows[1].desc:GetText(), crypto.rows[1].control.label:GetText() })
      .toEqual({ true, "Bitcoin (BTC)", "Network: Bitcoin · bc1qxy…0wlh", "Copy address" })
    expect(labelOf(crypto.rows[2])).toBe("Check the network")
    expect(#ctl.errors).toBe(0)
  end)

  it("copies a link in the compact copy window, selected", function()
    fire(page:GetCard("links").rows[2].control, "OnClick", "LeftButton")
    local dialog = Dialog:GetFrame()
    expect({ Dialog:IsShown(), dialog.title:GetText(), dialog.area:GetText(), dialog:GetHeight() })
      .toEqual({ true, "Copy link", "https://github.com/sponsors/craftbuddy", Theme.size.copyHeight })
    expect(dialog.desc:GetText()).toBe("GitHub Sponsors: press Ctrl+C to copy the link, then paste it into your browser.")
    Dialog:Close()
  end)

  it("copies an address with its network named", function()
    fire(page:GetCard("crypto").rows[1].control, "OnClick", "LeftButton")
    local dialog = Dialog:GetFrame()
    expect({ dialog.title:GetText(), dialog.area:GetText() }).toEqual({ "Copy address", "bc1qxy2kgdygjrsqtzq2n0yrf2493p83kkfjhx0wlh" })
    expect(dialog.desc:GetText()).toContain("Send only on this network: Bitcoin.")
    Dialog:Open("rows", { titleKey = "EXPORT_TITLE" }) -- the export is full height again
    expect(dialog:GetHeight()).toBe(Theme.size.exportHeight)
    Dialog:Close()
  end)

  it("hides the crypto card without wallets", function()
    local _, _, ns2 = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
    ns2.Data.Support.wallets = {}
    ns2.UI.MainFrame:Open("Support")
    local p = ns2.UI.SupportPage:GetPage()
    expect({ p:GetCard("links"):IsShown(), p:GetCard("crypto"):IsShown(), p:GetCard("free"):IsShown() }).toEqual({ true, false, true })
  end)

  it("thanks the listed supporters alphabetically, without amounts, and hides the card with nobody", function()
    expect(page:GetCard("thanks"):IsShown()).toBe(false) -- the test data has no names
    local data = { thanks = { "Zeynep", "ahmet", "Çağrı", "", "Bob|cffff0000" } }
    expect(Pure.Thanks(data)).toEqual({ "ahmet", "Bob||cffff0000", "Zeynep", "Çağrı" }) -- English alphabet; "|" shows as is
    ns.Locale:Set("trTR")
    expect(Pure.Thanks(data)).toEqual({ "ahmet", "Bob||cffff0000", "Çağrı", "Zeynep" }) -- Turkish: Ç after C
    ns.Locale:Set("enUS")

    local _, _, ns2 = T.WoW.Boot({ globals = { UISpecialFrames = {} } })
    ns2.Data.Support.thanks = { "Zeynep", "ahmet" }
    ns2.UI.MainFrame:Open("Support")
    local card = ns2.UI.SupportPage:GetPage():GetCard("thanks")
    local f = card.rows[1].custom
    expect({ card:IsShown(), card.overline:GetText(), f.names:GetText() }).toEqual({ true, "THANK YOU", "ahmet · Zeynep" })
    expect(f.desc:GetText()).toBe("To everyone who supports CraftBuddy, in alphabetical order.")
  end)

  it("is written in Turkish after a language change", function()
    ns.Locale:Set("trTR")
    expect({ page.title:GetText(), page:GetCard("links").overline:GetText(), page:GetCard("crypto").rows[1].desc:GetText() })
      .toEqual({ "CraftBuddy'ye destek ol", "DESTEK PLATFORMLARI", "Ağ: Bitcoin · bc1qxy…0wlh" })
    expect(page:GetCard("links").rows[1].control.label:GetText()).toBe("Linki kopyala")
    ns.Locale:Set("enUS")
  end)

  it("can be taken off the window's footer from Settings -> Data and about", function()
    MF:Open("Settings")
    local row = ns.UI.SettingsPage:GetPage():GetRow("SETTING_SUPPORT_NAV")
    expect({ row ~= nil, row.control:GetChecked() }).toEqual({ true, true })
    row.def.set(false)
    expect(ns.DB:Get("settings.showSupport")).toBe(false)
    row.def.set(true)
  end)
end)
