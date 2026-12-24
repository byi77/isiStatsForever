---
paths:
  - "/Buffs.lua"
---

# Buff reminder

- Buff reminder: a new buff is one entry in `Buffs.LIST` (`Buffs.lua`, fields documented there); no
  catalog, locale or option edits. Take every spell ID of the name from the game data.
- Buff reminder: Well-Rested has `item = 211527` (Cozy Sleeping Bag): row and warnings only with the bag in the
  bags (not the bank) or the buff on; `BAG_UPDATE_DELAYED` re-checks (user request 2026-12-05).
- Buff rows (user request 2026-12-08): a pill with a plain value (the buffs) takes a whole line in `layoutPills`, label
  left, value right; warning pills (value "!") still wrap. Buff times always "%dh %02dmin" (`duration` in Buffs.lua).
- Buff warnings (user decision 2026-11-22): `warnMissing` = text kept like the tracking warning (brief, repeats);
  `warnMinutes` = one message before the end (10 s, once per buff run, also across a reload).
- Might of Stormwind (user request 2026-12-05): `seenMap = 1453` (Stormwind City, only uiMapID of the city in
  UiMap 1.60.1.71309): row and warnings only once the character was there (`C_Map.GetBestMapForUnit` on login,
  `PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA`, `ZONE_CHANGED`; kept in `IsiStatsCharDB.buffMapsSeen`) or
  while the buff is on. Characters only count from the first visit after this change.
