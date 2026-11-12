-- First-run presets (25 §7, ADR-048, C2): the second step of the welcome window. Feature ids are the ones
-- the modules register (Services/Features.lua); a preset only switches features on, it never changes a
-- default (ADR-044), and an id whose module is off is skipped.
--
--   id, titleKey, descKey, recommended (the badge, chosen at first), features (ids to switch on),
--   page (the window opens on it after Start)
local ADDON_NAME, ns = ...

ns.Data.Presets = {
  { id = "simple", titleKey = "PRESET_SIMPLE", descKey = "PRESET_SIMPLE_DESC", features = {} },
  -- S4 (2026-10-29): what the user picked for "Recommended"
  { id = "recommended", titleKey = "PRESET_RECOMMENDED", descKey = "PRESET_RECOMMENDED_DESC", recommended = true,
    features = { "conveniences.repair", "conveniences.junk", "quests.nameplates", "infobar.bar", "skills.buffs", "combattext.styled" } },
  { id = "custom", titleKey = "PRESET_CUSTOM", descKey = "PRESET_CUSTOM_DESC", features = {}, page = "Home" },
}
