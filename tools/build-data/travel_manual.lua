-- Hand-kept facts for the route planner's data (docs/22-FEATURE-ROUTES.md §Veri, ADR-033): what the taxi tables do
-- not say. build-travel.lua reads it; tests/traveldata_spec.lua checks its shape.
--
-- transports: TaxiPath.ID of a boat's, zeppelin's or airship's path -> {
--   kind   "boat" | "zeppelin" | "airship"
--   f      "A" | "H" | nil (everyone)
--   maps   stop index -> uiMapID, for a dock whose point falls in the box of a neighboring zone (zone boxes
--          overlap: Ratchet's dock lies in Durotar's box, Theramore's in Thousand Needles')
--   names  stop index -> place name, for a dock with no flight point nearby (else the zone's name is shown)
-- }
-- fixed: rides the taxi tables do not have, by hand: id -> { kind, f, cycle (seconds around), legs, stops = { { continent,
--   world X, world Y, name } } }. The Deeprun Tram (user report 2026-11-14: Stormwind to Loch Modan walked over the
--   mountains): its entrances are where its instance lets the player out (CMaNGOS areatrigger_teleport 2171, 2166);
--   a leg is the walk down, the ride and the walk up, about 80 s; two trams run, so a wait is short. The portal between
--   Rut'theran Village and Darnassus (areatrigger_teleport 542, 527: where each side lets the player out): a step, no
--   wait; the tree cannot be walked up.
-- skipFlights: TaxiNodes IDs that are no place to fly from or to (battlegrounds, raids, test nodes).
-- walk: where one zone can be walked into from another (user report 2026-11-15: from Stormwind to Shadowfang Keep the
--   route walked from Menethil Harbor straight over the sea to Silverpine Forest; the way on foot goes over Thandol
--   Span, Arathi and Hillsbrad, and the boat to Southshore is much faster). A walk between two zones goes through
--   these gates; within a zone it is straight.
--   merge   uiMapID -> uiMapID: a city is walked as a part of its zone
--   islands uiMapIDs no gate leads to: no walking on or off them (Teldrassil: the boat or the portal)
--   gates   { zone, zone, where (a zone's map, its x, y; or "world", X, Y), place name or nil }: a road, a pass, a
--           bridge or a tunnel between two zones, by the classic maps' coordinates (a few hundred yards are fine: the
--           times count, and the arrow shows a gate only on a long way round). A zone with no gate and no island
--           (Riverglades, Mount Hyjal) is not known yet: walking there stays straight.

return {
  transports = {
    [241] = { kind = "boat", maps = { [1] = 1413 } },                       -- Ratchet (The Barrens) <-> Booty Bay
    [285] = { kind = "zeppelin", f = "H", maps = { [2] = 1411 } },          -- Grom'gol <-> Orgrimmar (Durotar tower)
    [292] = { kind = "boat", f = "A", maps = { [2] = 1445 } },              -- Menethil Harbor <-> Theramore (Dustwallow Marsh)
    [293] = { kind = "boat", f = "A", maps = { [2] = 1439 } },              -- Rut'theran Village <-> Auberdine (Darkshore)
    [295] = { kind = "boat", f = "A", maps = { [2] = 1439 } },              -- Menethil Harbor <-> Auberdine
    [301] = { kind = "zeppelin", f = "H", maps = { [2] = 1420 } },          -- Grom'gol <-> Undercity (Tirisfal tower)
    [302] = { kind = "zeppelin", f = "H", maps = { [2] = 1420 } },          -- Orgrimmar <-> Undercity
    [303] = { kind = "boat", f = "A", names = { [2] = "The Forgotten Coast" } }, -- Feathermoon ferry (Feralas)
    [11167] = { kind = "boat", f = "A", maps = { [3] = 1439 } },            -- Forever: Menethil <-> Southshore <-> Auberdine
    -- (Powderfuse Port's flight point lost its flights in 1.60.1.70753, so its name is kept here)
    [11391] = { kind = "boat", names = { [1] = "Steamwheedle Port", [2] = "Powderfuse Port" } }, -- Forever: Tanaris <-> Powderfuse Port (Riverglades)
    [11398] = { kind = "airship" },                                         -- Forever: Alterac Mountains <-> Zephras Isle
    [11457] = { kind = "airship", f = "H", maps = { [1] = 1412 } },         -- Forever: Thunder Bluff (Mulgore) <-> Zephras Isle
    [11616] = { kind = "boat", f = "A", maps = { [1] = 1439 } },            -- Forever: Auberdine <-> Stormwind Harbor
  },
  fixed = {
    [900001] = { kind = "tram", f = "A", cycle = 160, legs = { 80, 80 },
      stops = { { 0, -8354.2, 524.1, "Stormwind City" }, { 0, -4839.5, -1317.7, "Ironforge" } } },
    [900002] = { kind = "portal", f = "A", cycle = 0, legs = { 5, 5 },
      stops = { { 1, 8785.8, 967, "Rut'theran Village" }, { 1, 9946.3, 2613, "Darnassus" } } },
  },
  skipFlights = {
    [1] = "Northshire Abbey: unused", [3] = "Programmer Isle: test", [59] = "Dun Baldar: Alterac Valley",
    [60] = "Frostwolf Keep: Alterac Valley", [78] = "Naxxramas",
  },
  walk = {
    merge = {
      ["Stormwind City"] = "Elwynn Forest", ["Ironforge"] = "Dun Morogh", ["Undercity"] = "Tirisfal Glades",
      ["Orgrimmar"] = "Durotar", ["Thunder Bluff"] = "Mulgore", ["Darnassus"] = "Teldrassil",
    },
    islands = { "Teldrassil" },
    gates = {
      -- Eastern Kingdoms
      { "Elwynn Forest", "Westfall", "Elwynn Forest", 20.8, 79.5 },
      { "Elwynn Forest", "Redridge Mountains", "Elwynn Forest", 94.0, 72.0 },
      { "Elwynn Forest", "Duskwood", "Duskwood", 85.0, 20.0 },
      { "Westfall", "Duskwood", "Duskwood", 6.5, 60.0 },
      { "Duskwood", "Stranglethorn Vale", "Stranglethorn Vale", 38.0, 2.0 },
      { "Duskwood", "Deadwind Pass", "Duskwood", 87.5, 41.0 },
      { "Deadwind Pass", "Swamp of Sorrows", "Swamp of Sorrows", 3.0, 60.0 },
      { "Swamp of Sorrows", "Blasted Lands", "Blasted Lands", 49.0, 7.0 },
      { "Redridge Mountains", "Burning Steppes", "Redridge Mountains", 33.0, 7.0 },
      { "Burning Steppes", "Searing Gorge", "world", -7557, -987, "Blackrock Mountain" },
      { "Dun Morogh", "Loch Modan", "Loch Modan", 21.0, 68.0 },
      { "Loch Modan", "Badlands", "Loch Modan", 47.0, 88.0 },
      { "Loch Modan", "Wetlands", "Loch Modan", 22.0, 8.0, "Dun Algaz" },
      { "Wetlands", "Arathi Highlands", "Wetlands", 50.5, 6.0, "Thandol Span" },
      { "Arathi Highlands", "Hillsbrad Foothills", "Arathi Highlands", 19.5, 29.5, "Thoradin's Wall" },
      { "Hillsbrad Foothills", "Silverpine Forest", "Hillsbrad Foothills", 13.0, 46.0 },
      { "Hillsbrad Foothills", "Alterac Mountains", "Hillsbrad Foothills", 57.0, 20.0 },
      -- the road from Hillsbrad Fields north to Dalaran (user report 2026-11-27: the way to Dalaran went first to the
      -- Tarren Mill road above; QuestieDB's Dalaran Citizens and Wizards walk it, Hillsbrad 30.8 26.9 and 32.1 21.9)
      { "Hillsbrad Foothills", "Alterac Mountains", "Hillsbrad Foothills", 31.0, 24.5 },
      { "Hillsbrad Foothills", "The Hinterlands", "The Hinterlands", 9.0, 61.0 },
      { "Silverpine Forest", "Tirisfal Glades", "Tirisfal Glades", 55.0, 75.0 },
      { "Tirisfal Glades", "Western Plaguelands", "Tirisfal Glades", 84.5, 69.0, "The Bulwark" },
      { "Alterac Mountains", "Western Plaguelands", "Western Plaguelands", 44.0, 90.0 },
      { "Western Plaguelands", "Eastern Plaguelands", "Eastern Plaguelands", 9.0, 66.0, "Thondroril River" },
      -- Kalimdor
      { "Durotar", "The Barrens", "Durotar", 34.0, 42.5 },
      { "Mulgore", "The Barrens", "Mulgore", 65.0, 61.0 },
      { "The Barrens", "Ashenvale", "The Barrens", 48.5, 6.0, "Mor'shan Rampart" },
      { "The Barrens", "Stonetalon Mountains", "The Barrens", 35.0, 27.0 },
      { "The Barrens", "Dustwallow Marsh", "Dustwallow Marsh", 28.0, 47.0 },
      { "The Barrens", "Thousand Needles", "The Barrens", 44.5, 92.0, "The Great Lift" },
      { "Darkshore", "Ashenvale", "Darkshore", 43.5, 93.5 },
      { "Stonetalon Mountains", "Ashenvale", "Stonetalon Mountains", 78.5, 42.5, "Talondeep Path" },
      { "Ashenvale", "Felwood", "Felwood", 54.0, 89.0 },
      { "Ashenvale", "Azshara", "Ashenvale", 94.0, 47.5 },
      { "Felwood", "Winterspring", "Felwood", 64.5, 8.5, "Timbermaw Hold" },
      { "Winterspring", "Moonglade", "Moonglade", 35.0, 72.0, "Timbermaw Hold" },
      { "Stonetalon Mountains", "Desolace", "Desolace", 55.0, 4.0 },
      { "Desolace", "Feralas", "Desolace", 47.0, 95.5 },
      { "Feralas", "Thousand Needles", "Feralas", 89.0, 46.5 },
      { "Thousand Needles", "Tanaris", "Thousand Needles", 77.0, 92.0 },
      { "Tanaris", "Un'Goro Crater", "Un'Goro Crater", 77.0, 22.0 },
      { "Un'Goro Crater", "Silithus", "Un'Goro Crater", 29.0, 22.0 },
    },
  },
}
