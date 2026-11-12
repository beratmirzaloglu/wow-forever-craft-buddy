-- Quest targets for the nameplate quest marks (docs/15-FEATURE-QUESTS.md §Veri, ADR-021):
-- QuestieDB -> Nestie/Data/Quests/Generated.lua.
--
--   lua tools/build-data/build-quests.lua --questiedb "<WoW>/_classic_beta_/Interface/AddOns/QuestieDB"
--       [--flavor Forever] [--out Nestie/Data/Quests/Generated.lua] [--report tools/out] [--force]
--
-- Writes tools/out/quests-report.md every run. Generated.lua is written only when the acceptance
-- checks pass (or with --force): enough quests, the file under its size budget.

local here = (arg and arg[0] or "tools/build-data/build-quests.lua"):match("^(.*[/\\])") or "./"
local root = here .. "../../"

local Loader = assert(loadfile(here .. "questie_loader.lua"))(here)
local QuestTargets = assert(loadfile(here .. "questtargets.lua"))()

local MIN_QUESTS = 1000 -- fewer means the store was not read right
local MAX_BYTES = 300 * 1024 -- docs/15 §Veri

local opts = { flavor = "Forever", out = root .. "Nestie/Data/Quests/Generated.lua", report = root .. "tools/out" }
do
  local i = 1
  while i <= #arg do
    local a = arg[i]
    if a == "--force" then
      opts.force = true
    elseif a:match("^%-%-") then
      opts[a:sub(3)] = assert(arg[i + 1], "missing value for " .. a)
      i = i + 1
    end
    i = i + 1
  end
end
if not opts.questiedb then
  io.stderr:write("usage: lua tools/build-data/build-quests.lua --questiedb <QuestieDB addon folder> [--flavor Forever] [--out file] [--report dir] [--force]\n")
  os.exit(2)
end

local db = Loader.Load({ dir = opts.questiedb, flavor = opts.flavor })
local targets, stats = QuestTargets.Build(db.QuestIds(), db.QuestObjectives, db.ItemNpcDrops)
local text = QuestTargets.Emit(targets, { source = db.source, built = os.date("%Y-%m-%d"), quests = stats.quests })

local npcs, busiest = 0, {}
for npcID, list in pairs(targets) do
  npcs = npcs + 1
  busiest[#busiest + 1] = { npcID, #list }
end
table.sort(busiest, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)

local errors = {}
if stats.quests < MIN_QUESTS then errors[#errors + 1] = ("only %d quests with targets (expected %d+)"):format(stats.quests, MIN_QUESTS) end
if #text > MAX_BYTES then errors[#errors + 1] = ("Generated.lua is %d bytes (budget %d)"):format(#text, MAX_BYTES) end

-- Report
local lines = {
  "# Quest targets build report", "",
  ("- Source: %s"):format(db.source),
  ("- Built: %s"):format(os.date("%Y-%m-%d %H:%M")),
  ("- Quests with targets: %d · NPCs: %d · kill pairs: %d · loot pairs: %d"):format(stats.quests, npcs, stats.kills, stats.loots),
  ("- Size: %d bytes (budget %d)"):format(#text, MAX_BYTES),
  ("- Item objectives skipped (dropped by more than %d NPCs): %d"):format(QuestTargets.DROP_LIMIT, #stats.skipped),
  "", "## Checks", "",
}
if #errors == 0 then lines[#lines + 1] = "All passed." end
for _, e in ipairs(errors) do lines[#lines + 1] = "- FAIL: " .. e end
lines[#lines + 1] = ""
lines[#lines + 1] = "## NPCs with the most targets"
lines[#lines + 1] = ""
lines[#lines + 1] = "| NPC | npcID | Targets |"
lines[#lines + 1] = "|---|---|---|"
for i = 1, math.min(20, #busiest) do
  local npc = db.Npc(busiest[i][1])
  lines[#lines + 1] = ("| %s | %d | %d |"):format(npc and npc.name or "?", busiest[i][1], busiest[i][2])
end
lines[#lines + 1] = ""
lines[#lines + 1] = "## Skipped item objectives"
lines[#lines + 1] = ""
lines[#lines + 1] = "| Item | itemID | Quest | Dropped by |"
lines[#lines + 1] = "|---|---|---|---|"
table.sort(stats.skipped, function(a, b) return a[3] > b[3] or (a[3] == b[3] and a[2] < b[2]) end)
for _, s in ipairs(stats.skipped) do
  lines[#lines + 1] = ("| %s | %d | %s (%d) | %d |"):format(db.ItemName(s[1]) or "?", s[1], db.QuestName(s[2]) or "?", s[2], s[3])
end
local report = assert(io.open(opts.report .. "/quests-report.md", "w"))
report:write(table.concat(lines, "\n") .. "\n")
report:close()

print(("quests %d · npcs %d · %d bytes · %d skipped items"):format(stats.quests, npcs, #text, #stats.skipped))
if #errors > 0 and not opts.force then
  for _, e in ipairs(errors) do io.stderr:write("FAIL: " .. e .. "\n") end
  os.exit(1)
end
local out = assert(io.open(opts.out, "wb"))
out:write(text)
out:close()
print("wrote " .. opts.out)
