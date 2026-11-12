-- UI/Shell/Movable.lua (P12-2): place from CraftBuddyDB, drag and keep, lock, editing (drags while
-- locked, outline, mouse only while editing), reset, combat ends editing.

local function fire(frame, script, ...)
  return frame:GetScript(script)(frame, ...)
end

local DEFAULT = { point = "CENTER", relPoint = "CENTER", x = 0, y = 120 }

-- A frame made movable with CraftBuddyDB.testPlace (saved: its starting value).
local function start(saved, mouse)
  local env, ctl = T.WoW.NewEnv()
  env.CraftBuddyDB = saved and { testPlace = saved } or nil
  local ns = T.WoW.Load(env, T.WoW.ReadToc())
  ctl.Fire("ADDON_LOADED", "CraftBuddy")
  ctl.Fire("PLAYER_LOGIN")
  if not ns.DB:Get("testPlace") then ns.DB:Set("testPlace", { locked = false }) end
  local edits = {}
  local frame = env.CreateFrame("Frame", nil, env.UIParent)
  ns.UI.Movable:Attach(frame, { key = "testPlace", default = DEFAULT, mouse = mouse,
    onEditing = function(_, editing) edits[#edits + 1] = editing end })
  return frame, ns, env, ctl, edits
end

describe("Movable", function()
  it("starts at its default place, then at the saved one", function()
    local frame, _, env = start()
    expect({ frame:GetPoint(1) }).toEqual({ "CENTER", env.UIParent, "CENTER", 0, 120 })
    local again, _, env2 = start({ point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 10, y = 20 })
    expect({ again:GetPoint(1) }).toEqual({ "TOPLEFT", env2.UIParent, "BOTTOMLEFT", 10, 20 })
  end)

  it("keeps the place it is dragged to, in whole pixels", function()
    local frame, _, env = start()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", env.UIParent, "BOTTOMLEFT", 100.4, 700.6)
    fire(frame, "OnDragStart")
    expect(frame.moving).toBe(true)
    fire(frame, "OnDragStop")
    local db = env.CraftBuddyDB.testPlace
    expect({ db.point, db.relPoint, db.x, db.y }).toEqual({ "TOPLEFT", "BOTTOMLEFT", 100, 701 })
  end)

  it("does not move while locked, unless it is being edited", function()
    local frame, ns, env, _, edits = start()
    local heard = {}
    ns.Bus:Listen("CRAFTBUDDY_SETTINGS_CHANGED", function(path, value) heard[#heard + 1] = { path, value } end, "test")
    frame:SetLocked(true)
    expect({ frame:IsLocked(), env.CraftBuddyDB.testPlace.locked }).toEqual({ true, true })
    expect(heard).toEqual({ { "testPlace.locked", true } })
    fire(frame, "OnDragStart")
    expect(frame.moving).toBeNil()
    frame:SetEditing(true)
    expect({ frame:IsEditing(), frame.movable.outline:IsShown(), edits }).toEqual({ true, true, { true } })
    fire(frame, "OnDragStart")
    expect(frame.moving).toBe(true)
    fire(frame, "OnDragStop")
    frame:SetEditing(false)
    expect({ frame:IsEditing(), frame.movable.outline:IsShown(), edits }).toEqual({ false, false, { true, false } })
  end)

  it("takes the mouse always, or only while editing", function()
    local always = start()
    expect(always:IsMouseEnabled()).toBe(true)
    local through = start(nil, "editing")
    expect(through:IsMouseEnabled()).toBe(false)
    through:SetEditing(true)
    expect(through:IsMouseEnabled()).toBe(true)
    through:SetEditing(false)
    expect(through:IsMouseEnabled()).toBe(false)
  end)

  it("goes back to its default place and keeps the lock", function()
    local frame, _, env = start({ point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = 10, y = 20, locked = true })
    frame:ResetPlace()
    local db = env.CraftBuddyDB.testPlace
    expect({ db.point, db.relPoint, db.x, db.y, db.locked }).toEqual({ "CENTER", "CENTER", 0, 120, true })
    expect({ frame:GetPoint(1) }).toEqual({ "CENTER", env.UIParent, "CENTER", 0, 120 })
  end)

  it("stops editing when combat starts", function()
    local frame, _, _, ctl, edits = start(nil, "editing")
    frame:SetEditing(true)
    ctl.Fire("PLAYER_REGEN_DISABLED")
    expect({ frame:IsEditing(), frame:IsMouseEnabled(), edits }).toEqual({ false, false, { true, false } })
  end)
end)
