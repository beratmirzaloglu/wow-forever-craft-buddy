-- UI/Theme.lua tokens and font objects, UI/Text.lua language-following texts
-- (docs/04-UI-UX.md §2, docs/11-LOCALIZATION.md §6).

-- Font object stub; failInter makes Inter files fail to load (V28), lowerPaths reports paths the
-- way some clients do (case and slashes changed).
local function fontFactory(created, opts)
  opts = opts or {}
  return function(name)
    local f = { name = name }
    function f:CopyFontObject(src) self.copied = src end
    function f:SetFont(file, size, flags)
      if opts.failInter and file:find("Inter") then return false end
      self.file, self.size, self.flags = file, size, flags
    end
    function f:GetFont()
      if opts.lowerPaths and self.file then return self.file:lower():gsub("\\", "/"), self.size end
      return self.file, self.size, self.flags
    end
    function f:SetShadowOffset(x, y) self.shadow = { x, y } end
    function f:SetShadowColor(r, g, b, a) self.shadowColor = { r, g, b, a } end
    function f:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
    created[name] = f
    return f
  end
end

-- A returning user (language chosen): no welcome dialog, so only the fonts a test asks for exist.
local function boot(opts)
  local created = {}
  local env, ctl, ns = T.WoW.Boot({ globals = { CreateFont = fontFactory(created, opts) },
    savedVariables = { CraftBuddyDB = { settings = { language = "enUS" } } } })
  return ns, created, ctl
end

describe("Theme tokens", function()
  local ns = boot()
  local Theme = ns.UI.Theme

  it("match 04 §2.3", function()
    expect(Theme.space).toEqual({ [1] = 4, [2] = 8, [3] = 12, [4] = 16, [6] = 24 })
    expect(Theme.radius).toEqual({ window = 14, card = 12, control = 8, badge = 6 })
    expect(Theme.icon).toEqual({ inline = 16, category = 20, row = 28, card = 36 })
    expect({ Theme.size.windowWidth, Theme.size.windowHeight, Theme.size.header, Theme.size.footer,
      Theme.size.sidebar, Theme.size.sidebarItem, Theme.size.rowHeight, Theme.size.rowCompact, Theme.size.contentPadding })
      .toEqual({ 840, 580, 52, 24, 214, 34, 44, 32, 16 })
    expect({ Theme.size.windowMinWidth, Theme.size.windowMinHeight, Theme.size.windowMaxWidth, Theme.size.windowMaxHeight })
      .toEqual({ 640, 420, 1120, 820 })
  end)

  it("match the typography table of 04 §2.2", function()
    local sizes = {}
    for token, spec in pairs(Theme.FONTS) do sizes[token] = spec.weight .. " " .. spec.size end
    expect(sizes).toEqual({
      display = "semibold 26", title = "semibold 19", heading = "semibold 14", body = "regular 12", caption = "regular 11",
      overline = "semibold 10", numeric = "medium 12", wordmark = "semibold 14", button = "semibold 12", label = "medium 12", strong = "semibold 12",
    })
  end)

  it("turn motion off while reduced motion is on", function()
    expect(Theme.motion.enabled).toBe(true)
    expect(Theme.motion.windowOpen).toBe(0.12)
    ns.DB:Set("settings.reduceMotion", true)
    expect(Theme.motion.enabled).toBe(false)
    ns.DB:Set("settings.reduceMotion", false)
    expect(Theme.motion.enabled).toBe(true)
  end)
end)

describe("Theme fonts", function()
  it("makes one Inter font object per token, with the shadow and text color of 04 §2.2", function()
    local ns, created = boot()
    local Theme = ns.UI.Theme
    local heading = Theme.font("heading")
    expect(created.CraftBuddyFontHeading).toBe(heading)
    expect({ heading.file, heading.size }).toEqual({ Theme.FONT_FILES.semibold, 14 })
    expect(heading.shadow).toEqual({ 0, -1 })
    expect(heading.shadowColor).toEqual({ 0, 0, 0, 0.5 })
    expect(heading.color).toEqual({ Theme.color("text.primary") })
    expect(Theme.font("font.heading")).toBe(heading)
    expect(Theme.font("numeric").file).toBe(Theme.FONT_FILES.medium)
    expect(Theme.font("nonsense").size).toBe(12) -- unknown tokens get the body font
    expect(Theme.UsesFallbackFont()).toBe(false)
  end)

  it("accepts the font path back in another case or slash style", function()
    local ns = boot({ lowerPaths = true })
    expect(ns.UI.Theme.font("body").file).toBe(ns.UI.Theme.FONT_FILES.regular)
    expect(ns.UI.Theme.UsesFallbackFont()).toBe(false)
  end)

  it("falls back to ARIALN one size up when Inter does not load", function()
    local ns = boot({ failInter = true })
    local Theme = ns.UI.Theme
    local title = Theme.font("title")
    expect({ title.file, title.size }).toEqual({ "Fonts\\ARIALN.TTF", 20 })
    expect(Theme.UsesFallbackFont("semibold")).toBe(true)
    expect(Theme.UsesFallbackFont("regular")).toBe(false)
  end)
end)

describe("UI.Text", function()
  local function fontString()
    local fs = {}
    function fs:SetText(t) self.text = t end
    function fs:GetText() return self.text end
    return fs
  end

  it("fills a font string and follows language changes", function()
    local ns = boot()
    local Text = ns.UI.Text
    local plain, withArgs = fontString(), fontString()
    Text.Set(plain, "ACTION_CLOSE")
    Text.Set(withArgs, "LOCK_LEVEL", { level = 20 })
    expect({ plain.text, withArgs.text }).toEqual({ "Close", "Level 20" })
    ns.Locale:Set("trTR")
    expect({ plain.text, withArgs.text }).toEqual({ "Kapat", "Seviye 20" })
  end)

  it("upper-cases per language and follows the game term mode", function()
    local ns = boot()
    local Text = ns.UI.Text
    local heading, term = fontString(), fontString()
    Text.SetUpper(heading, "SECTION_YOUR_PROFESSIONS")
    Text.SetTerm(term, "PROF_TAILORING")
    expect({ heading.text, term.text }).toEqual({ "YOUR PROFESSIONS", "Tailoring" })
    ns.Locale:Set("trTR")
    expect({ heading.text, term.text }).toEqual({ "SENİN MESLEKLERİN", "Terzilik" })
    ns.Locale:SetGameTerms("original")
    expect(term.text).toBe("Tailoring")
  end)

  it("leaves font strings alone once other code changed their text, or after Clear", function()
    local ns = boot()
    local Text = ns.UI.Text
    local changed, cleared = fontString(), fontString()
    Text.Set(changed, "ACTION_CLOSE")
    Text.Set(cleared, "NAV_SETTINGS")
    changed:SetText("Woo Ping")
    Text.Clear(cleared)
    ns.Locale:Set("trTR")
    expect({ changed.text, cleared.text }).toEqual({ "Woo Ping", "Settings" })
    expect(Text.Count()).toBe(0)
  end)

  it("does not keep discarded font strings alive", function()
    local ns = boot()
    local Text = ns.UI.Text
    do
      Text.Set(fontString(), "ACTION_CLOSE")
    end
    collectgarbage("collect")
    collectgarbage("collect")
    expect(Text.Count()).toBe(0)
  end)
end)
