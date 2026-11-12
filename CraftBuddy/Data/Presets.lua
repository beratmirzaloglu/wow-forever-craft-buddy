-- First-run interests (docs/26 §3.8, §4.3 #8, ui-mockup-v4.html §8, C1-6): the second step of the welcome window,
-- "What do you do?". Each interest switches a few features on (ids the modules register, Services/Features.lua);
-- nothing else changes (ADR-044) and an id whose module is off is skipped. A pick starts chosen when the
-- character has a profession of that kind (kinds: ns.Data.Professions group, or a key).
--
--   id, titleKey, descKey, icon (Theme glyph), hue (Theme color token), kinds, features
local ADDON_NAME, ns = ...

ns.Data.Presets = {
  { id = "gathering", titleKey = "PRESET_GATHERING", descKey = "PRESET_GATHERING_DESC", icon = "spark", hue = "prof.MINING",
    kinds = { "gathering" },
    features = { "professions.skinning", "professions.tracking", "professions.sessions", "professions.glows" } },
  { id = "crafting", titleKey = "PRESET_CRAFTING", descKey = "PRESET_CRAFTING_DESC", icon = "hammer", hue = "prof.TAILORING",
    kinds = { "primary", "COOKING", "FIRST_AID" },
    features = { "professions.guide", "professions.panel", "professions.tooltips", "professions.cooldowns",
      "professions.rankCap" } },
  { id = "fishing", titleKey = "PRESET_FISHING", descKey = "PRESET_FISHING_DESC", icon = "fish", hue = "prof.FISHING",
    kinds = { "FISHING" },
    features = { "professions.sound", "professions.lure", "professions.fishAlerts" } },
  { id = "everyday", titleKey = "PRESET_EVERYDAY", descKey = "PRESET_EVERYDAY_DESC", icon = "bolt", hue = "accent",
    kinds = {},
    features = { "conveniences.repair", "conveniences.junk", "infobar.bar" } },
}

-- Settings → Features "Turn on recommended": the profession helpers that show something only when it matters,
-- and the two everyday ones.
ns.Data.Recommended = { "conveniences.repair", "conveniences.junk", "professions.guide", "professions.panel",
  "professions.tooltips", "professions.skinning", "professions.tracking", "professions.rankCap", "professions.cooldowns" }
