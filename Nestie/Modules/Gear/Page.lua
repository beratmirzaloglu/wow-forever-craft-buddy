-- Gear page (docs/20-FEATURE-GEAR.md "Sayfa", mockup "Ekipman"): the gear advisor's settings as setting
-- cards (UI/Shell/CardPage.lua):
--
--   Gear
--   Which item is better for you, scale by scale
--   ┌ SCALE ────────────────────────────────────────────────┐
--   │ Arrows follow [Automatic ▾] · Now: Fury (5/31/15)       │
--   └───────────────────────────────────────────────────────┘
--   ┌ TOOLTIP ───────────────────────────────────────── [●] ┐
--   │ Every scale of my class                           [●] │
--   └───────────────────────────────────────────────────────┘
--   ┌ UPGRADE ARROWS ───────────────────────────────────────┐
--   │ Bags · Merchant · Quest rewards · Least upgrade (%)     │
--   └───────────────────────────────────────────────────────┘
--   ┌ PAWN STRINGS ─────────────────────────────────────────┐
--   │ Show [Fury ▾]                                          │
--   │ ( Pawn: v1: "Fury": Class=Warrior, Strength=1, … )     │
--   │                                  [Import] [Remove]     │
--   └───────────────────────────────────────────────────────┘
--
-- The text field shows the chosen scale as a Pawn string; paste another one and Import keeps it as
-- a scale of its own (a string naming a class and spec is read on top of Nestie's scale for them).
-- What the field holds is only refilled when another scale is chosen or after an import.
local ADDON_NAME, ns = ...

local Theme, Util = ns.UI.Theme, ns.Util
local L = ns.L
local UI = ns.UI
local ipairs, tonumber, table_concat = ipairs, tonumber, table.concat

local Gear = ns.Modules.Gear
local M = Gear.Module

local Page = {}
Gear.Page = Page

local LISTEN_OWNER = "Gear.Page"
local OPTIONS_OWNER = "Gear.Page.options"

local frame -- the built page, nil until it is first shown
local shownId -- the scale the Pawn field shows (nil: the active one)
local status -- { key, args } of the last import or removal

local scaleOptions, showOptions = {}, {} -- refilled in place (Page.FillOptions)

local function write(key)
  return function(value) ns.DB:Set(M.PATH .. key, value) end
end

local function toggle(labelKey, descKey, group, field)
  return { type = "toggle", labelKey = labelKey, descKey = descKey,
    get = function() return M.db[group][field] ~= false end, set = write(group .. "." .. field) }
end

local function currentShown()
  if shownId and M:Scale(shownId) then return shownId end
  return M:ActiveScaleId()
end

-- The choices of both dropdowns: Automatic and every scale of the class (names in this language).
function Page.FillOptions()
  for i = #scaleOptions, 1, -1 do scaleOptions[i] = nil end
  for i = #showOptions, 1, -1 do showOptions[i] = nil end
  scaleOptions[1] = { value = "auto", textKey = "GEAR_SCALE_AUTO" }
  for _, scale in ipairs(M:Scales()) do
    scaleOptions[#scaleOptions + 1] = { value = scale.id, text = M:ScaleName(scale) }
    showOptions[#showOptions + 1] = { value = scale.id, text = M:ScaleName(scale) }
  end
end

local function nowText()
  local id = M:ActiveScaleId()
  local scale = id and M:Scale(id)
  local points = ns.Compat.GetTalentTreePoints()
  return L:F("GEAR_SCALE_NOW_DESC", { scale = scale and M:ScaleName(scale) or L.DEBUG_VALUE_NONE,
    points = table_concat(points, "/") })
end

local function statusText()
  return status and L:F(status.key, status.args) or ""
end

-- The text field and its two buttons.
local function pawnRow()
  return { type = "custom",
    create = function(row)
      local box = CreateFrame("Frame", nil, row)
      box.area = UI.TextArea:Create(box, {})
      box.area:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
      box.area:SetPoint("RIGHT", box, "RIGHT", 0, 0)
      box.area:SetHeight(Theme.size.control * 3)
      box.import = UI.Button:Create(box, { variant = "primary", textKey = "GEAR_IMPORT",
        onClick = function() Page.Import(box.area:GetText()) end })
      box.import:SetPoint("TOPRIGHT", box.area, "BOTTOMRIGHT", 0, -Theme.space[2])
      box.remove = UI.Button:Create(box, { variant = "danger", textKey = "GEAR_REMOVE",
        onClick = function() Page.Remove(currentShown()) end })
      box.remove:SetPoint("RIGHT", box.import, "LEFT", -Theme.space[2], 0)
      return box
    end,
    layout = function(box)
      local id = currentShown()
      if box.filledFor ~= id then
        box.filledFor = id
        box.area:SetText(id and M:Export(id) or "")
      end
      local scale = id and M:Scale(id)
      box.remove:SetShown(scale ~= nil and scale.custom == true)
      local height = Theme.size.control * 3 + Theme.space[2] + Theme.size.control
      box:SetHeight(height)
      return height + Theme.space[2]
    end }
end

-- Every card in page order.
function Page.Groups()
  Page.FillOptions()
  return {
    { id = "scale", titleKey = "GEAR_SCALE_TITLE", rows = {
        { type = "select", labelKey = "GEAR_SCALE", descKey = "GEAR_SCALE_DESC", options = scaleOptions,
          get = function() return M.charDb.scale or "auto" end, set = function(value) M:SetScale(value) end },
        { type = "info", labelKey = "GEAR_SCALE_NOW", desc = nowText },
      } },
    { id = "tooltip", titleKey = "GEAR_TOOLTIP_TITLE", descKey = "GEAR_TOOLTIP_DESC", icon = "upgrade",
      switch = { get = function() return M.db.tooltip.enabled ~= false end, set = write("tooltip.enabled") },
      rows = {
        toggle("GEAR_TOOLTIP_ALL", "GEAR_TOOLTIP_ALL_DESC", "tooltip", "allScales"),
      } },
    { id = "arrows", titleKey = "GEAR_ARROWS_TITLE", rows = {
        toggle("GEAR_ARROWS_BAGS", "GEAR_ARROWS_BAGS_DESC", "arrows", "bags"),
        toggle("GEAR_ARROWS_MERCHANT", nil, "arrows", "merchant"),
        toggle("GEAR_ARROWS_REWARDS", nil, "arrows", "rewards"),
        { type = "range", labelKey = "GEAR_ARROWS_MIN", descKey = "GEAR_ARROWS_MIN_DESC", min = 0, max = 20, step = 1,
          format = UI.Slider.Percent, get = function() return tonumber(M.db.arrows.min) or 1 end, set = write("arrows.min") },
      } },
    { id = "pawn", titleKey = "GEAR_PAWN_TITLE", rows = {
        { type = "select", labelKey = "GEAR_PAWN_SHOW", descKey = "GEAR_PAWN_SHOW_DESC", options = showOptions,
          get = currentShown, set = function(value)
            shownId = value
            if frame then frame:Relayout() end
          end },
        pawnRow(),
        { type = "info", labelKey = "GEAR_PAWN_STATUS", desc = statusText, visible = function() return status ~= nil end },
      } },
  }
end

-- Import: a Pawn string becomes a scale of its own and the field shows it.
function Page.Import(text)
  local scale, problem = M:Import(text)
  if not scale then
    status = { key = problem == "class" and "GEAR_IMPORT_CLASS" or "GEAR_IMPORT_FORMAT" }
  else
    shownId = "custom:" .. scale.name
    if #problem > 0 then
      status = { key = "GEAR_IMPORTED_UNKNOWN", args = { name = scale.name, list = table_concat(problem, L.LIST_COMMA) } }
    else
      status = { key = "GEAR_IMPORTED", args = { name = scale.name } }
    end
  end
  Page.Changed()
end

function Page.Remove(id)
  local name = id and id:match("^custom:(.+)$")
  if not name then return end
  M:Remove(name)
  shownId = nil
  status = { key = "GEAR_REMOVED", args = { name = name } }
  Page.Changed()
end

-- New scales or a new language: the dropdowns get new choices and the field refills.
function Page.Changed()
  Page.FillOptions()
  if not frame then return end
  for _, id in ipairs({ "scale", "pawn" }) do
    local card = frame:GetCard(id)
    for _, row in ipairs(card and card.rows or {}) do
      if row.def.type == "select" and row.control then row.control:SetOptions(row.def.options) end
      if row.custom then row.custom.filledFor = false end
    end
  end
  frame:Relayout()
end

function Page:GetFrame()
  return frame
end

-- The cards the window's search looks through (P23-17).
function M:GetSearchGroups()
  return Page.Groups()
end

function M:CreatePage(parent)
  frame = UI.CardPage:Create(parent, { titleKey = "MODULE_GEAR_TITLE", subtitleKey = "GEAR_SUBTITLE", groups = Page.Groups() })
  return frame
end

function M:OnPageShow()
  if not frame then return end
  frame:Listen(LISTEN_OWNER, { "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED" })
  ns.Bus:Listen("NESTIE_LANGUAGE_CHANGED", function() Util.SafeCallAs("gear:page", Page.Changed) end, OPTIONS_OWNER)
end

function M:OnPageHide()
  if frame then frame:Unlisten(LISTEN_OWNER) end
  ns.Bus:UnlistenAll(OPTIONS_OWNER)
  status = nil
end
