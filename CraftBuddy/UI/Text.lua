-- Static texts that follow the language (docs/11-LOCALIZATION.md §6). Widgets set their labels
-- through Text.Set instead of SetText; on CRAFTBUDDY_LANGUAGE_CHANGED (language or game term mode)
-- every registered font string is filled again, without a /reload.
--
--   ns.UI.Text.Set(fs, "MODULE_WEAPONS_TITLE")
--   ns.UI.Text.Set(fs, "LOCK_LEVEL", { level = 20 })
--   ns.UI.Text.SetUpper(fs, "SECTION_LOCKED")        -- overline headings, Util.Upper per language
--   ns.UI.Text.SetTerm(fs, "PROF_TAILORING")        -- game term (L:Term)
--   ns.UI.Text.Clear(fs)                             -- the font string shows dynamic text now
--
-- The registry holds font strings weakly, so pooled or discarded frames are not kept alive. A font
-- string whose text was changed by other code since (SetText) is left alone on the next change.
local ADDON_NAME, ns = ...

local Util = ns.Util
local L = ns.L
local pairs = pairs

local Text = {}
ns.UI.Text = Text

local entries = setmetatable({}, { __mode = "k" }) -- fontString -> { key, args, kind, shown }

local function render(entry)
  local text
  if entry.kind == "term" then
    text = L:Term(entry.key, entry.args)
  else
    text = L:F(entry.key, entry.args)
  end
  if entry.kind == "upper" then text = Util.Upper(text) end
  return text
end

local function apply(fs, entry)
  entry.shown = render(entry)
  fs:SetText(entry.shown)
end

local function set(fs, key, args, kind)
  local entry = { key = key, args = args, kind = kind }
  entries[fs] = entry
  apply(fs, entry)
  return entry.shown
end

function Text.Set(fs, key, args) return set(fs, key, args, "text") end
function Text.SetUpper(fs, key, args) return set(fs, key, args, "upper") end
function Text.SetTerm(fs, key, args) return set(fs, key, args, "term") end

-- Stops following the language (the font string shows dynamic text from now on).
function Text.Clear(fs)
  entries[fs] = nil
end

-- Fills every registered font string again; ones whose text was changed elsewhere drop out.
function Text.Refresh()
  for fs, entry in pairs(entries) do
    if fs:GetText() == entry.shown then
      apply(fs, entry)
    else
      entries[fs] = nil
    end
  end
end

-- Registered font strings (tests, /craftbuddy debug locale).
function Text.Count()
  local n = 0
  for _ in pairs(entries) do n = n + 1 end
  return n
end

ns.Bus:Listen("CRAFTBUDDY_LANGUAGE_CHANGED", function() Text.Refresh() end, "UI.Text")
