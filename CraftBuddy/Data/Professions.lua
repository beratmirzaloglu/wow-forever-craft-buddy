-- Professions (docs/03-DATA.md §4). A list, because menus and pages iterate it and sort by the
-- shown name at runtime (06). Lookups by key and by skill line are built below.
--   spell:     Apprentice spell, used for the icon (Compat.GetSpellIcon) and as a known-check.
--   skillLine: 7th return of GetProfessionInfo (V15); maps the player's professions to keys.
local ADDON_NAME, ns = ...

local G = ns.Data.Enums.PROFESSION_GROUP
local ICONS = "Interface\\Icons\\"

local Professions = {
  { key = "ALCHEMY", group = G.PRIMARY, spell = 2259, skillLine = 171, iconFallback = ICONS .. "Trade_Alchemy" },
  { key = "BLACKSMITHING", group = G.PRIMARY, spell = 2018, skillLine = 164, iconFallback = ICONS .. "Trade_BlackSmithing" },
  { key = "ENCHANTING", group = G.PRIMARY, spell = 7411, skillLine = 333, iconFallback = ICONS .. "Trade_Engraving" },
  { key = "ENGINEERING", group = G.PRIMARY, spell = 4036, skillLine = 202, iconFallback = ICONS .. "Trade_Engineering" },
  { key = "HERBALISM", group = G.GATHERING, spell = 2366, skillLine = 182, iconFallback = ICONS .. "Trade_Herbalism" },
  { key = "LEATHERWORKING", group = G.PRIMARY, spell = 2108, skillLine = 165, iconFallback = ICONS .. "Trade_LeatherWorking" },
  { key = "MINING", group = G.GATHERING, spell = 2575, skillLine = 186, iconFallback = ICONS .. "Trade_Mining" },
  { key = "SKINNING", group = G.GATHERING, spell = 8613, skillLine = 393, iconFallback = ICONS .. "INV_Misc_Pelt_Wolf_01" },
  { key = "TAILORING", group = G.PRIMARY, spell = 3908, skillLine = 197, iconFallback = ICONS .. "Trade_Tailoring" },
  { key = "COOKING", group = G.SECONDARY, spell = 2550, skillLine = 185, iconFallback = ICONS .. "INV_Misc_Food_15" },
  { key = "FIRST_AID", group = G.SECONDARY, spell = 3273, skillLine = 129, iconFallback = ICONS .. "Spell_Holy_SealOfSacrifice" },
  { key = "FISHING", group = G.SECONDARY, spell = 7620, skillLine = 356, iconFallback = ICONS .. "Trade_Fishing" },
  -- rogues only; its cap is five times the level (docs/26 §12.1)
  { key = "LOCKPICKING", group = G.SECONDARY, spell = 1804, skillLine = 633, iconFallback = ICONS .. "Spell_Nature_MoonKey" },
}

local byKey, bySkillLine = {}, {}
for _, prof in ipairs(Professions) do
  prof.nameKey = "PROF_" .. prof.key
  byKey[prof.key] = prof
  bySkillLine[prof.skillLine] = prof
end

-- Classic rank steps (P14-2): with the skill at `at` and the player at `level`, a profession capped
-- at `max` can be trained to `next` (its cap then rises by 75).
local Tiers = {
  { max = 75, at = 50, level = 10, next = "JOURNEYMAN" },
  { max = 150, at = 125, level = 20, next = "EXPERT" },
  { max = 225, at = 200, level = 35, next = "ARTISAN" },
}

ns.Data.Professions = Professions
ns.Data.ProfessionTiers = Tiers
ns.Data.ProfessionByKey = byKey
ns.Data.ProfessionBySkillLine = bySkillLine
