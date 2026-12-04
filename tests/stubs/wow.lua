-- Minimal WoW client stubs for offline tests.
--
-- Every test builds its own isolated global environment with WoW.NewEnv(). Addon files are
-- loaded into that environment with setfenv, exactly like the client passes (ADDON_NAME, ns)
-- as varargs. Globals written by the addon land in the env table (never in the real _G),
-- which lets tests assert on global pollution.
--
--   local env, ctl = T.WoW.NewEnv()
--   local ns = T.WoW.Load(env, { "Core/Init.lua", "Core/Util.lua" })
--   ctl.Fire("ADDON_LOADED", "CraftBuddy")
--   ctl.Advance(1.0)            -- runs due C_Timer callbacks
--   ctl.chat                    -- every line printed to chat

local ROOT = ...
ROOT = ROOT or "./"

local WoW = {}

local function noop() end

---------------------------------------------------------------------------
-- Pure-Lua `bit` (WoW ships the BitOp library; plain Lua 5.1 does not)
---------------------------------------------------------------------------

local function bitop(a, b, fn)
  local r, p = 0, 1
  a, b = a % 2 ^ 32, b % 2 ^ 32
  for _ = 1, 32 do
    local x, y = a % 2, b % 2
    if fn(x, y) then r = r + p end
    a, b, p = (a - x) / 2, (b - y) / 2, p * 2
  end
  return r
end

local bitlib = {
  band = function(a, b) return bitop(a, b, function(x, y) return x == 1 and y == 1 end) end,
  bor = function(a, b) return bitop(a, b, function(x, y) return x == 1 or y == 1 end) end,
  bxor = function(a, b) return bitop(a, b, function(x, y) return x ~= y end) end,
  lshift = function(a, n) return (a * 2 ^ n) % 2 ^ 32 end,
  rshift = function(a, n) return math.floor((a % 2 ^ 32) / 2 ^ n) end,
}

---------------------------------------------------------------------------
-- WoW string/table helpers
---------------------------------------------------------------------------

local function strsplit(delim, str, pieces)
  local out, start = {}, 1
  while true do
    if pieces and #out == pieces - 1 then
      out[#out + 1] = str:sub(start)
      break
    end
    local i, j = str:find(delim, start, true)
    if not i then
      out[#out + 1] = str:sub(start)
      break
    end
    out[#out + 1] = str:sub(start, i - 1)
    start = j + 1
  end
  return unpack(out)
end

local function strtrim(s, chars)
  if chars then
    local set = "[" .. chars:gsub("[%]%%%^%-]", "%%%0") .. "]"
    return (s:gsub("^" .. set .. "+", ""):gsub(set .. "+$", ""))
  end
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function wipe(t)
  for k in pairs(t) do t[k] = nil end
  return t
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------

local function newFrameFactory(ctl, env)
  local frameMethods = {}

  function frameMethods:RegisterEvent(event)
    if ctl.unknownEvents[event] then
      error("Attempt to register unknown event \"" .. event .. "\"", 2)
    end
    self.__events[event] = true
    ctl.eventFrames[self] = true
  end

  function frameMethods:RegisterUnitEvent(event, ...)
    self:RegisterEvent(event)
    self.__unitEvents[event] = { ... }
  end

  -- Forever errors on unregistering an event it does not know, as on registering one (3.4.2 user report).
  function frameMethods:UnregisterEvent(event)
    if ctl.unknownEvents[event] then
      error("Frame:UnregisterEvent(): Attempt to unregister unknown event \"" .. event .. "\"", 2)
    end
    self.__events[event] = nil
    self.__unitEvents[event] = nil
  end

  function frameMethods:UnregisterAllEvents()
    wipe(self.__events)
    wipe(self.__unitEvents)
  end

  function frameMethods:IsEventRegistered(event)
    return self.__events[event] == true
  end

  function frameMethods:SetScript(name, fn) self.__scripts[name] = fn end
  function frameMethods:GetScript(name) return self.__scripts[name] end
  function frameMethods:HookScript(name, fn)
    local prev = self.__scripts[name]
    self.__scripts[name] = function(...)
      if prev then prev(...) end
      return fn(...)
    end
  end
  -- OnShow / OnHide run when the frame's own visibility changes (parents are not followed).
  function frameMethods:Show()
    if self.__shown then return end
    self.__shown = true
    local fn = self.__scripts.OnShow
    if fn then fn(self) end
  end
  function frameMethods:Hide()
    if not self.__shown then return end
    self.__shown = false
    local fn = self.__scripts.OnHide
    if fn then fn(self) end
  end
  function frameMethods:IsShown() return self.__shown end
  function frameMethods:IsVisible() return self.__shown end
  function frameMethods:GetName() return self.__name end
  function frameMethods:GetParent() return self.__parent end
  function frameMethods:GetObjectType() return self.__type end
  function frameMethods:CreateTexture() return ctl.CreateFrame("Texture", nil, self) end
  function frameMethods:CreateFontString() return ctl.CreateFrame("FontString", nil, self) end
  -- SetFont checks its arguments as the client does (a file and a number height), so a missing
  -- size fails here as it does in game; GetFont reads back what was set.
  function frameMethods:SetFont(file, size, flags)
    if type(file) ~= "string" then error("bad argument #1 to 'SetFont'", 2) end
    if type(size) ~= "number" then error("bad argument #2 to 'SetFont'", 2) end
    self.__font = { file, size, flags }
    return true
  end
  function frameMethods:GetFont()
    local font = self.__font
    if font then return font[1], font[2], font[3] end
  end
  function frameMethods:CreateLine() return ctl.CreateFrame("Line", nil, self) end
  function frameMethods:SetStartPoint(point, rel, x, y) self.__start = { point, rel, x, y } end
  function frameMethods:SetEndPoint(point, rel, x, y) self.__end = { point, rel, x, y } end
  function frameMethods:SetThickness(t) self.__thickness = t end
  function frameMethods:GetFrameLevel() return self.__level or 1 end
  function frameMethods:SetFrameLevel(n) self.__level = n end
  -- Size, alpha and text are remembered so widget code can be checked; a string is 6 px per byte.
  function frameMethods:SetWidth(w) self.__width = w end
  function frameMethods:GetWidth() return self.__width or 0 end
  function frameMethods:SetHeight(h) self.__height = h end
  function frameMethods:GetHeight() return self.__height or 0 end
  function frameMethods:SetSize(w, h) self.__width, self.__height = w, h end
  function frameMethods:SetAlpha(a) self.__alpha = a end
  function frameMethods:GetAlpha() return self.__alpha or 1 end
  function frameMethods:SetText(text) self.__text = text end
  function frameMethods:GetText() return self.__text end
  function frameMethods:GetStringWidth() return self.__text and #self.__text * 6 or 0 end
  -- A word-wrapped string with a width set wraps at 6 px a character, 12 px a line; the client's own string height
  -- (user report 2026-11-28: a string sized by its two anchors measured one line right after they were set).
  function frameMethods:SetWordWrap(wrap) self.__wrap = wrap end
  function frameMethods:GetStringHeight()
    if not self.__text or self.__text == "" then return 0 end
    if self.__wrap and (self.__width or 0) > 0 then return math.ceil(#self.__text * 6 / self.__width) * 12 end
    return 12
  end
  function frameMethods:SetShown(shown) if shown then self:Show() else self:Hide() end end
  -- Anchors are recorded like the client keeps them: one per point, replaced when set again.
  -- Forms: (point), (point, x, y), (point, relativeTo[, relativePoint][, x, y]).
  function frameMethods:SetPoint(point, a, b, c, d)
    local rel, relPoint, x, y
    if type(a) == "number" then
      x, y = a, b
    elseif type(b) == "string" then
      rel, relPoint, x, y = a, b, c, d
    else
      rel, x, y = a, b, c
    end
    -- The client refuses an anchor to a region that is itself anchored (directly or through others) to this one.
    if type(rel) == "table" then
      local seen = {}
      local function dependsOnSelf(region)
        if region == self then return true end
        if type(region) ~= "table" or seen[region] then return false end
        seen[region] = true
        for _, p in ipairs(region.__points or {}) do
          if dependsOnSelf(p[2]) then return true end
        end
        return false
      end
      if dependsOnSelf(rel) then
        error("Action[SetPoint] failed because[Cannot anchor to a region dependent on it]", 2)
      end
    end
    self.__points = self.__points or {}
    local entry = { point, rel, relPoint or point, x or 0, y or 0 }
    for i, p in ipairs(self.__points) do
      if p[1] == point then
        self.__points[i] = entry
        return
      end
    end
    self.__points[#self.__points + 1] = entry
  end
  function frameMethods:ClearAllPoints() self.__points = {} end
  function frameMethods:GetNumPoints() return self.__points and #self.__points or 0 end
  function frameMethods:GetPoint(i)
    local p = self.__points and self.__points[i or 1]
    if p then return p[1], p[2], p[3], p[4], p[5] end
  end
  function frameMethods:SetID(id) self.__id = id end
  function frameMethods:GetID() return self.__id or 0 end
  function frameMethods:SetScale(scale) self.__scale = scale end
  function frameMethods:GetScale() return self.__scale or 1 end
  -- GameTooltip: owner and lines are recorded (double lines as "left | right").
  function frameMethods:SetOwner(owner, anchor) self.__owner, self.__anchor = owner, anchor end
  function frameMethods:GetOwner() return self.__owner end
  function frameMethods:ClearLines() self.__lines = {} end
  function frameMethods:AddLine(text)
    self.__lines = self.__lines or {}
    self.__lines[#self.__lines + 1] = text
  end
  function frameMethods:AddDoubleLine(left, right) self:AddLine(left .. " | " .. right) end
  function frameMethods:NumLines() return self.__lines and #self.__lines or 0 end
  -- Child frames (not textures or font strings), in creation order, like the client's GetChildren; textures and
  -- font strings are the parent's regions (GetRegions).
  local function adopt(parent, child)
    if type(parent) ~= "table" then return end
    if child.__type == "Texture" or child.__type == "FontString" then
      parent.__regions = parent.__regions or {}
      parent.__regions[#parent.__regions + 1] = child
      return
    end
    parent.__children = parent.__children or {}
    parent.__children[#parent.__children + 1] = child
  end
  local function disown(parent, child)
    local list = type(parent) == "table" and parent.__children
    if not list then return end
    for i = #list, 1, -1 do
      if list[i] == child then table.remove(list, i) end
    end
  end
  function frameMethods:SetParent(parent)
    disown(self.__parent, self)
    self.__parent = parent
    adopt(parent, self)
  end
  function frameMethods:GetChildren() return unpack(self.__children or {}) end
  function frameMethods:GetRegions() return unpack(self.__regions or {}) end
  function frameMethods:EnableMouse(enabled) self.__mouse = enabled and true or false end
  -- Attributes (secure action buttons) are remembered so specs can read what a click would do.
  function frameMethods:SetAttribute(key, value)
    self.__attributes = self.__attributes or {}
    self.__attributes[key] = value
  end
  function frameMethods:GetAttribute(key) return self.__attributes and self.__attributes[key] end
  function frameMethods:IsMouseEnabled() return self.__mouse == true end
  function frameMethods:SetDesaturated(desaturated) self.__desaturated = desaturated and true or false end
  function frameMethods:IsDesaturated() return self.__desaturated == true end

  -- Unknown methods (PascalCase, like the client's) are permissive no-ops: UI code is verified in
  -- game, not here. Any other missing field is nil, as on a real frame, so addon fields such as
  -- frame.pin read back as nil once cleared.
  local frameMeta = {
    __index = function(_, key)
      local method = frameMethods[key]
      if method then return method end
      if type(key) == "string" and key:match("^%u") then return noop end
      return nil
    end,
  }

  return function(frameType, name, parent)
    local frame = setmetatable({
      __type = frameType or "Frame",
      __name = name,
      __parent = parent,
      __events = {},
      __unitEvents = {},
      __scripts = {},
      __shown = true,
    }, frameMeta)
    if name then env[name] = frame end
    ctl.frames[#ctl.frames + 1] = frame
    adopt(parent, frame)
    return frame
  end
end

---------------------------------------------------------------------------
-- Environment
---------------------------------------------------------------------------

-- Creates an isolated global environment. Returns env (the addon's _G) and ctl (test controls).
function WoW.NewEnv(opts)
  opts = opts or {}
  local ctl = {
    now = 0,
    chat = {},
    errors = {},
    frames = {},
    eventFrames = {},
    timers = {},
    unknownEvents = {},
    loadedAddons = { CraftBuddy = true },
    metadata = { CraftBuddy = { Version = "@project-version@", Title = "CraftBuddy" } },
    reloaded = false,
  }

  local stubs = {}
  local env = setmetatable({}, { __index = stubs })
  setmetatable(stubs, { __index = _G })
  stubs._G = env
  ctl.env = env

  -- Lua aliases the client exposes as globals.
  stubs.bit = bitlib
  stubs.strsplit = strsplit
  stubs.strtrim = strtrim
  stubs.strjoin = function(sep, ...) return table.concat({ ... }, sep) end
  stubs.strlower, stubs.strupper, stubs.strlen = string.lower, string.upper, string.len
  stubs.strsub, stubs.strfind, stubs.strmatch = string.sub, string.find, string.match
  stubs.gsub, stubs.format, stubs.strrep = string.gsub, string.format, string.rep
  stubs.tinsert, stubs.tremove, stubs.sort = table.insert, table.remove, table.sort
  stubs.wipe = wipe
  stubs.floor, stubs.ceil, stubs.abs = math.floor, math.ceil, math.abs
  stubs.min, stubs.max, stubs.sqrt = math.min, math.max, math.sqrt
  stubs.tContains = function(t, v)
    for _, x in pairs(t) do if x == v then return true end end
    return false
  end

  -- Chat and errors.
  local function capture(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    ctl.chat[#ctl.chat + 1] = table.concat(parts, " ")
  end
  stubs.print = capture
  stubs.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) ctl.chat[#ctl.chat + 1] = msg end }
  local errorHandler = function(err) ctl.errors[#ctl.errors + 1] = tostring(err) end
  stubs.geterrorhandler = function() return errorHandler end
  stubs.seterrorhandler = function(fn) errorHandler = fn end

  -- Client info and time.
  stubs.GetBuildInfo = function() return "1.60.1", "70338", "Oct 1 2026", 16001 end
  stubs.GetLocale = function() return "enUS" end
  stubs.GetTime = function() return ctl.now end
  stubs.debugprofilestop = function() return ctl.now * 1000 end
  stubs.date = os.date
  stubs.time = os.time
  stubs.InCombatLockdown = function() return ctl.inCombat == true end
  stubs.ReloadUI = function() ctl.reloaded = true end

  -- Slash commands.
  stubs.SlashCmdList = {}
  stubs.hash_SlashCmdList = {}

  -- Addon metadata.
  stubs.C_AddOns = {
    IsAddOnLoaded = function(name) return ctl.loadedAddons[name] == true, ctl.loadedAddons[name] == true end,
    GetAddOnMetadata = function(name, field)
      local m = ctl.metadata[name]
      return m and m[field]
    end,
  }

  -- Timers. Advance(seconds) runs every callback that became due, in order.
  local function schedule(delay, fn, iterations, timer)
    timer = timer or { cancelled = false }
    timer.fn, timer.delay, timer.at, timer.left = fn, delay, ctl.now + delay, iterations
    function timer:Cancel() self.cancelled = true end
    function timer:IsCancelled() return self.cancelled end
    ctl.timers[#ctl.timers + 1] = timer
    return timer
  end
  stubs.C_Timer = {
    After = function(delay, fn) schedule(delay, fn) end,
    NewTimer = function(delay, fn) return schedule(delay, fn) end,
    NewTicker = function(delay, fn, iterations) return schedule(delay, fn, iterations or math.huge) end,
  }
  function ctl.Advance(seconds)
    local target = ctl.now + seconds
    while true do
      local nextTimer, nextIndex
      for i, t in ipairs(ctl.timers) do
        if not t.cancelled and t.at <= target and (not nextTimer or t.at < nextTimer.at) then
          nextTimer, nextIndex = t, i
        end
      end
      if not nextTimer then break end
      ctl.now = nextTimer.at
      table.remove(ctl.timers, nextIndex)
      if nextTimer.left then
        nextTimer.left = nextTimer.left - 1
        if nextTimer.left > 0 then schedule(nextTimer.delay, nextTimer.fn, nextTimer.left, nextTimer) end
      end
      nextTimer.fn(nextTimer)
    end
    ctl.now = target
  end

  -- Frames and events.
  ctl.CreateFrame = newFrameFactory(ctl, env)
  stubs.CreateFrame = ctl.CreateFrame
  -- Every frame made so far (not textures or font strings), in creation order, like the client's EnumerateFrames.
  stubs.EnumerateFrames = function(after)
    local i = 0
    if after then
      for k, f in ipairs(ctl.frames) do if f == after then i = k break end end
    end
    for k = i + 1, #ctl.frames do
      local f = ctl.frames[k]
      if f.__type ~= "Texture" and f.__type ~= "FontString" then return f end
    end
    return nil
  end
  stubs.UIParent = ctl.CreateFrame("Frame", nil)
  -- Font objects record their file and size; specs that check fonts pass their own CreateFont.
  stubs.CreateFont = function(name)
    local font = {}
    function font:SetFont(file, size, flags) self.file, self.size, self.flags = file, size, flags end
    function font:GetFont() return self.file, self.size, self.flags end
    function font:SetShadowOffset() end
    function font:SetShadowColor() end
    function font:SetTextColor() end
    function font:CopyFontObject() end
    if name then env[name] = font end
    return font
  end
  stubs.hooksecurefunc = function(a, b, c)
    local tbl, name, hook = a, b, c
    if type(a) == "string" then tbl, name, hook = env, a, b end
    local orig = tbl[name]
    tbl[name] = function(...)
      local r = { orig(...) }
      hook(...)
      return unpack(r)
    end
  end

  -- Fires a game event on every frame registered for it (respecting unit filters).
  function ctl.Fire(event, ...)
    local arg1 = ...
    for frame in pairs(ctl.eventFrames) do
      if frame.__events[event] then
        local units = frame.__unitEvents[event]
        local match = true
        if units then
          match = false
          for _, u in ipairs(units) do if u == arg1 then match = true end end
        end
        local handler = frame.__scripts.OnEvent
        if match and handler then handler(frame, event, ...) end
      end
    end
  end

  -- Concatenated chat output, handy for toContain assertions.
  function ctl.ChatText()
    return table.concat(ctl.chat, "\n")
  end

  for k, v in pairs(opts.globals or {}) do stubs[k] = v end

  if opts.firstInstall then env.__firstInstall = true end
  return env, ctl
end

-- Modules that ship with CraftBuddy (each has a page in the sidebar or a hub tab).
WoW.SHIPPED_MODULES = { "Characters", "Navigation", "Conveniences", "Quests", "InfoBar", "Skills", "Threat", "Gear", "Interface", "Professions", "CombatText" }

-- CraftBuddyDB contents (saved, or a new table) with every shipped module switched off, for tests
-- that need empty registries.
function WoW.WithoutModules(saved)
  saved = saved or {}
  saved.modules = saved.modules or {}
  for _, name in ipairs(WoW.SHIPPED_MODULES) do saved.modules[name] = { enabled = false } end
  return saved
end

-- The defaults most specs start from: every feature off, as before ADR-092, so a spec about one feature does not
-- meet the others the first install switches on. WoW.FIRST_INSTALL lists them; a spec that wants the shipped
-- first-install defaults passes opts.firstInstall (NewEnv sets env.__firstInstall) or WoW.Load(env, files, ns, true).
WoW.QUIET = {
  db = {
    ["settings.hideInCombat"] = false, ["settings.navEta"] = false, ["settings.routes.flightTimes"] = false,
    ["settings.buttonBin.enabled"] = false,
  },
  modules = {
    Professions = {
      ["sound.enabled"] = false, ["lure.enabled"] = false, ["guide.enabled"] = false, ["skinning.enabled"] = false,
      ["tracking.enabled"] = false, ["sessions.autoStart"] = false, ["tooltips.enabled"] = false,
      ["disenchantTip.enabled"] = false, ["altDisenchant.enabled"] = false, ["deWindow.enabled"] = false,
      ["guide.auctionatorQueue"] = false,
    },
    Conveniences = {
      ["repair.enabled"] = false, ["junk.enabled"] = false, ["food.enabled"] = false, ["rewards.enabled"] = false,
      ["bars.enabled"] = false, ["quickMenu"] = false,
      ["glows.enabled"] = false, ["glows.ore"] = true, ["glows.herb"] = true, ["glows.chest"] = false,
    },
    InfoBar = {
      ["bar.enabled"] = false,
      ["elements"] = { shown = { coords = true, money = true, durability = true, latency = true, fps = true, xp = true } },
    },
  },
}

local function setPath(t, path, value)
  local parts = {}
  for part in path:gmatch("[^%.]+") do parts[#parts + 1] = part end
  for i = 1, #parts - 1 do
    if type(t[parts[i]]) ~= "table" then t[parts[i]] = {} end
    t = t[parts[i]]
  end
  t[parts[#parts]] = type(value) == "table" and WoW.DeepCopy(value) or value
end

function WoW.DeepCopy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = WoW.DeepCopy(x) end
  return out
end

-- Puts the quiet defaults into the loaded addon's default tables (before ADDON_LOADED reads them).
function WoW.Quiet(ns)
  if type(ns.DB) == "table" and type(ns.DB.defaults) == "table" then
    for path, value in pairs(WoW.QUIET.db) do setPath(ns.DB.defaults, path, value) end
  end
  -- a first login's welcome window starts the first-install look (Classic); specs keep the Modern one
  if type(ns.UI) == "table" and type(ns.UI.WelcomeDialog) == "table" then ns.UI.WelcomeDialog.FIRST_THEME = nil end
  local mm = ns.ModuleManager
  for name, paths in pairs(WoW.QUIET.modules) do
    local m = mm and mm.Get and mm:Get(name)
    if m and type(m.defaults) == "table" then
      for path, value in pairs(paths) do setPath(m.defaults, path, value) end
    end
  end
end

-- Loads addon files (paths relative to CraftBuddy/) into env, sharing one namespace table. XML files
-- in the list (frame templates) are skipped: only the client can load them. The quiet defaults are put in
-- unless firstInstall (or env.__firstInstall).
function WoW.Load(env, files, ns, firstInstall)
  ns = ns or {}
  for _, rel in ipairs(files) do
    if rel:match("%.lua$") then
      local path = ROOT .. "CraftBuddy/" .. rel:gsub("\\", "/")
      local chunk, err = loadfile(path)
      if not chunk then error("could not load " .. path .. ": " .. tostring(err), 2) end
      setfenv(chunk, env)
      chunk("CraftBuddy", ns)
    end
  end
  if not (firstInstall or env.__firstInstall) then WoW.Quiet(ns) end
  return ns
end

-- Returns the file list of CraftBuddy/CraftBuddy.toc in load order.
function WoW.ReadToc()
  local files = {}
  local fh = assert(io.open(ROOT .. "CraftBuddy/CraftBuddy.toc", "r"))
  for line in fh:lines() do
    line = line:gsub("\r$", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if line ~= "" and not line:match("^#") then files[#files + 1] = line end
  end
  fh:close()
  return files
end

-- Loads the whole addon in TOC order and runs the login sequence.
-- opts.savedVariables = { CraftBuddyDB = {...}, CraftBuddyCharDB = {...} } simulates an existing install.
function WoW.Boot(opts)
  opts = opts or {}
  local env, ctl = WoW.NewEnv(opts)
  for k, v in pairs(opts.savedVariables or {}) do env[k] = v end
  local ns = WoW.Load(env, WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  if opts.stopAfterLoad then return env, ctl, ns end
  ctl.Fire("PLAYER_LOGIN")
  ctl.Fire("PLAYER_ENTERING_WORLD", true, false)
  return env, ctl, ns
end

return WoW
