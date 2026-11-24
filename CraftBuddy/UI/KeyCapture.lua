-- The key capture: waits for one key or mouse button press and hands it, with the modifiers held, to a setter. Shared
-- by every "Set key" row (one-key fishing, the skinning key, the enchant key, the glows' gather key): it lived in
-- Professions/Fishing.lua until the glows moved to Conveniences (user request 2026-11-24), and modules do not call
-- each other.
--
--   ns.UI.KeyCapture:Start(onDone, set)   -- set(key) -> true when taken; onDone(key or nil) after. false in combat.
--   ns.UI.KeyCapture:IsCapturing()
--
-- The capture covers the screen so a mouse button is heard wherever the pointer is; the wheel passes through (the
-- page still scrolls). Esc, a left or a right click cancels; a fight gives the keyboard back.
local ADDON_NAME, ns = ...

local Compat, Util = ns.Compat, ns.Util
local type, tonumber = type, tonumber

local KeyCapture = {}
ns.UI.KeyCapture = KeyCapture

local OWNER = "UI.KeyCapture"

-- Keys that only modify another one; the capture waits for the real key.
KeyCapture.MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, UNKNOWN = true }
KeyCapture.MOUSE_BUTTONS = 31 -- the client names mouse buttons BUTTON1 … BUTTON31

-- The binding string of a key with its modifiers, in the client's order ("ALT-CTRL-SHIFT-F"), or nil for a key that
-- only modifies (the capture keeps waiting). Pure.
function KeyCapture.KeyString(key, alt, ctrl, shift)
  if type(key) ~= "string" or key == "" or KeyCapture.MODIFIER_KEYS[key] then return nil end
  return (alt and "ALT-" or "") .. (ctrl and "CTRL-" or "") .. (shift and "SHIFT-" or "") .. key
end

-- The binding name of a mouse button the capture heard ("MiddleButton" → "BUTTON3", "Button4" → "BUTTON4"), or nil
-- for the left and right buttons: they keep turning the camera and picking targets, so a click with them cancels.
-- Pure.
function KeyCapture.MouseKey(button)
  if button == "MiddleButton" then return "BUTTON3" end
  local n = type(button) == "string" and tonumber(button:match("^Button(%d+)$"))
  if n and n >= 3 and n <= KeyCapture.MOUSE_BUTTONS then return "BUTTON" .. n end
  return nil
end

local capture -- the frame that takes one key press

-- Ends the capture; onDone(key or nil) runs once.
local function finish(key)
  ns.Events:OffAll(OWNER)
  capture:Hide()
  local onDone = capture.onDone
  capture.onDone, capture.set = nil, nil
  if onDone then Util.SafeCallAs("ui:keycapture", onDone, key) end
end

-- Takes the key heard, with the modifiers held (nil: a modifier alone, keep waiting).
local function take(key)
  local full = KeyCapture.KeyString(key, IsAltKeyDown(), IsControlKeyDown(), IsShiftKeyDown())
  if not full then return end
  local set = capture.set
  local ok, taken = true, true
  if set then ok, taken = Util.SafeCallAs("ui:keycapture", set, full) end
  finish(ok and taken and full or nil)
end

local function cancel()
  Util.Print(ns.L.FISHING_KEY_CANCELLED)
  finish(nil)
end

function KeyCapture:Start(onDone, set)
  if Compat.InCombat() then
    Util.Print(ns.L.FISHING_KEY_COMBAT)
    return false
  end
  if not capture then
    capture = CreateFrame("Frame", nil, UIParent)
    capture:SetFrameStrata("FULLSCREEN_DIALOG")
    capture:SetAllPoints(UIParent)
    capture:EnableKeyboard(true)
    capture:SetPropagateKeyboardInput(false)
    capture:EnableMouse(true)
    capture:SetScript("OnKeyDown", function(_, key)
      if key == "ESCAPE" then
        cancel()
        return
      end
      take(key)
    end)
    capture:SetScript("OnMouseDown", function(_, button)
      local key = KeyCapture.MouseKey(button)
      if not key then
        cancel()
        return
      end
      take(key)
    end)
  end
  capture.onDone = onDone
  capture.set = set
  capture:Show()
  -- The keyboard is taken while capturing: a fight gives it back.
  ns.Events:On("PLAYER_REGEN_DISABLED", function() finish(nil) end, OWNER)
  Util.Print(ns.L.FISHING_KEY_PROMPT)
  return true
end

function KeyCapture:IsCapturing()
  return capture ~= nil and capture:IsShown() == true
end
