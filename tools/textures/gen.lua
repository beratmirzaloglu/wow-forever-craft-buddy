-- Writes CraftBuddy's generated textures (tools/textures/textures.lua) as TGA files.
--
--   lua tools/textures/gen.lua [outDir]        default: CraftBuddy/Media/Textures
--
-- The output is deterministic; tests/textures_spec.lua checks that the committed files match it,
-- so rerun this after changing a shape and commit the result.

local here = (arg and arg[0] or "tools/textures/gen.lua"):match("^(.*[/\\])") or "./"
local Textures = assert(loadfile(here .. "textures.lua"))()

local outDir = (arg and arg[1]) or (here .. "../../CraftBuddy/Media/Textures")

for _, t in ipairs(Textures.list) do
  local path = outDir .. "/" .. t.name .. ".tga"
  local fh = assert(io.open(path, "wb"))
  fh:write(Textures.Build(t.name))
  fh:close()
  print(("%s  %dx%d"):format(path, t.size, t.size))
end
