-- tools/textures: shapes, the TGA writer, the committed Media/Textures files, Theme.texture paths
-- and /craftbuddy debug textures, now the gallery's media section (docs/04-UI-UX.md §4.2, roadmap P4-3, P6-6).

local Textures = dofile(T.root .. "tools/textures/textures.lua")

local function readFile(path)
  local fh = io.open(path, "rb")
  if not fh then return nil end
  local data = fh:read("*a")
  fh:close()
  return data
end

local function alphaAt(name, x, y)
  local size = 64
  local alpha = Textures.Render(Textures.shapes[name], size, size)
  return alpha[y * size + x + 1]
end

describe("TGA writer", function()
  it("writes an uncompressed 32-bit header with 8 alpha bits, bottom-left origin", function()
    local tga = Textures.EncodeTGA({ 10, 20, 30, 40, 50, 60 }, 3, 2)
    expect({ tga:byte(1, 18) }).toEqual({ 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 2, 0, 32, 8 })
    expect(#tga).toBe(18 + 3 * 2 * 4)
  end)

  it("stores white BGRA pixels, bottom row first", function()
    local tga = Textures.EncodeTGA({ 10, 20, 30, 40, 50, 60 }, 3, 2)
    local alphas = {}
    for i = 0, 5 do
      local b, g, r, a = tga:byte(19 + i * 4, 22 + i * 4)
      expect({ b, g, r }).toEqual({ 255, 255, 255 })
      alphas[#alphas + 1] = a
    end
    expect(alphas).toEqual({ 40, 50, 60, 10, 20, 30 })
  end)
end)

describe("Texture shapes", function()
  it("fills the pin disc and leaves the corners clear", function()
    expect(alphaAt("pin", 32, 32)).toBe(255)
    expect(alphaAt("pin", 0, 0)).toBe(0)
    expect(alphaAt("pin", 63, 32)).toBe(0) -- one free texel at the border
    expect(alphaAt("pin", 61, 32)).toBe(255)
  end)

  it("draws the ring at the disc's edge with an empty middle", function()
    expect(alphaAt("pin-ring", 32, 32)).toBe(0)
    expect(alphaAt("pin-ring", 32, 2)).toBe(255)
    expect(alphaAt("pin-ring", 32, 10)).toBe(0)
  end)

  it("draws the edge arrow as a chevron pointing up, centered", function()
    expect(alphaAt("edge-arrow", 32, 20)).toBe(255) -- apex
    expect(alphaAt("edge-arrow", 32, 44)).toBe(0) -- inside the V
    expect(alphaAt("edge-arrow", 12, 45)).toBe(255) -- left arm
    expect(alphaAt("edge-arrow", 52, 45)).toBe(255) -- right arm
    expect(alphaAt("edge-arrow", 32, 8)).toBe(0)
    -- as much empty space above as below, so SetRotation turns it in place
    local alpha = Textures.Render(Textures.shapes["edge-arrow"], 64, 64)
    local first, last
    for y = 0, 63 do
      for x = 0, 63 do
        if alpha[y * 64 + x + 1] > 0 then
          first = first or y
          last = y
        end
      end
    end
    expect(math.abs(first - (63 - last)) <= 1).toBe(true)
  end)

  it("fills the 9-slice panel to its edges with rounded corners", function()
    local size = 32
    local alpha = Textures.Render(Textures.shapes["rounded-8"], size, size)
    local function at(x, y) return alpha[y * size + x + 1] end
    expect(at(16, 16)).toBe(255)
    expect(at(16, 0)).toBe(255) -- edges reach the border: no seam when stretched
    expect(at(0, 16)).toBe(255)
    expect(at(0, 0)).toBe(0) -- corner cut
    expect(at(1, 1) < 255).toBe(true)
  end)

  it("draws the icons of the mockup (24-unit grid, 64 px)", function()
    -- one icon unit is 64 / 24 px; points below are icon units converted to pixels
    local function px(n) return math.floor(n * 64 / 24) end
    expect(alphaAt("close", px(12), px(12))).toBe(255) -- the crossing
    expect(alphaAt("close", px(12), px(4))).toBe(0)
    expect(alphaAt("check", px(10), px(17.5))).toBe(255) -- the bottom of the tick
    expect(alphaAt("check", px(14), px(8))).toBe(0)
    expect(alphaAt("lock", px(12), px(16))).toBe(255) -- body
    expect(alphaAt("lock", px(12), px(4))).toBe(255) -- top of the shackle
    expect(alphaAt("lock", px(12), px(8))).toBe(0) -- inside the shackle
    expect(alphaAt("gear", px(12), px(12))).toBe(0) -- hollow hub
    expect(alphaAt("gear", px(12), px(9))).toBe(255) -- hub rim
    expect(alphaAt("gear", px(12), px(4))).toBe(255) -- top spoke
    expect(alphaAt("logo", px(10), px(8.5))).toBe(255) -- the anvil's face
    expect(alphaAt("logo", px(20), px(9.2))).toBe(255) -- the horn
    expect(alphaAt("logo", px(11.5), px(13))).toBe(255) -- the waist
    expect(alphaAt("logo", px(11.5), px(17))).toBe(255) -- the foot
    expect(alphaAt("logo", px(5), px(13))).toBe(0) -- beside the waist
    expect(alphaAt("logo", px(12), px(4))).toBe(0) -- above it
  end)

  it("draws the list icons: direction arrow, waypoint, compass and the icon mask (P6-4)", function()
    local function px(n) return math.floor(n * 64 / 24) end
    expect(alphaAt("arrow", px(12), px(10))).toBe(255) -- body of the arrowhead
    expect(alphaAt("arrow", px(12), px(18.5))).toBe(0) -- the notch at its base
    expect(alphaAt("arrow", px(4), px(4))).toBe(0)
    expect(alphaAt("waypoint", px(12), px(10))).toBe(255) -- the dot
    expect(alphaAt("waypoint", px(12), px(4))).toBe(255) -- top of the outline
    expect(alphaAt("waypoint", px(12), px(6.4))).toBe(0) -- between outline and dot
    expect(alphaAt("waypoint", px(12), px(20.6))).toBe(255) -- the tip
    expect(alphaAt("compass", px(12), px(12))).toBe(255) -- needle
    expect(alphaAt("compass", px(12), px(3.5))).toBe(255) -- ring
    expect(alphaAt("compass", px(12), px(6))).toBe(0)
    expect(alphaAt("icon-mask", 0, 0)).toBe(0) -- rounded corner
    expect(alphaAt("icon-mask", 32, 0)).toBe(255) -- straight edge, filled to the border
    expect(alphaAt("icon-mask", 32, 32)).toBe(255)
  end)

  it("draws the anvil in the accent color for untinted places", function()
    local tga = Textures.Build("logo-icon")
    local first = 19 + ((63 - 23) * 64 + 26) * 4 -- pixel (26, 23), the anvil's face: rows are stored bottom-up
    expect({ tga:byte(first, first + 3) }).toEqual({ 92, 180, 242, 255 })
  end)

  it("uses power-of-two sizes", function()
    for _, t in ipairs(Textures.list) do
      local log2 = math.log(t.size) / math.log(2)
      expect(log2 == math.floor(log2)).toBe(true)
    end
  end)
end)

describe("Committed textures", function()
  it("match the generator byte for byte (rerun tools/textures/gen.lua after a change)", function()
    for _, t in ipairs(Textures.list) do
      local committed = readFile(T.root .. "CraftBuddy/Media/Textures/" .. t.name .. ".tga")
      expect(committed ~= nil).toBe(true)
      expect(committed == Textures.Build(t.name)).toBe(true)
    end
  end)
end)

describe("Theme textures", function()
  local env, ctl = T.WoW.NewEnv()
  local ns = T.WoW.Load(env, T.WoW.ReadToc())

  it("builds addon texture paths and lists only files that exist", function()
    expect(ns.UI.Theme.texture("pin")).toBe("Interface\\AddOns\\CraftBuddy\\Media\\Textures\\pin")
    for _, name in ipairs(ns.UI.Theme.TEXTURES) do
      expect(readFile(T.root .. "CraftBuddy/Media/Textures/" .. name .. ".tga") ~= nil).toBe(true)
    end
  end)

  it("opens the gallery's media section with /craftbuddy debug textures, and closes it again", function()
    ctl.Fire("ADDON_LOADED", "CraftBuddy")
    ctl.Fire("PLAYER_LOGIN")
    local before = #ctl.chat
    env.SlashCmdList.CRAFTBUDDY("debug textures")
    expect(table.concat(ctl.chat, "\n", before + 1)).toContain("no green squares")
    local media = ns.UI.Gallery:GetPage("media")
    expect({ ns.UI.Gallery:IsShown(), media:IsShown(), #media.textures }).toEqual({ true, true, #ns.UI.Theme.TEXTURES })
    env.SlashCmdList.CRAFTBUDDY("debug textures")
    expect(ns.UI.Gallery:IsShown()).toBe(false)
    expect(#ctl.errors).toBe(0)
  end)
end)
