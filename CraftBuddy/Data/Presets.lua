-- Settings → Features "Turn on recommended": the profession helpers that show something only when it matters,
-- and the two everyday ones. (The first-run "What do you do?" interests went with ADR-092: the features start as
-- their defaults set them, ready on the first install.)
local ADDON_NAME, ns = ...

ns.Data.Recommended = { "conveniences.repair", "conveniences.junk", "professions.guide", "professions.tooltips", "professions.skinning", "professions.tracking" }
