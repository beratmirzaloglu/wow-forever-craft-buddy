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
}
