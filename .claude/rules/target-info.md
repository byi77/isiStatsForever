---
paths:
  - "/TargetInfo.lua"
---

# Target info ("i" in the title bar)

- Target info (user request 2026-12-10, `TargetInfo.lua`, "i" button left of the close button in `UI.Create`): only
  another player in the target, in inspect range (`CanInspect` + `CheckInteractDistance(unit, 1)`), out of combat (in a
  fight only "Im Kampf gesperrt", no request, no old values; user 2026-12-10). Hover = tooltip "Warte bitte, ich lade
  Target-Informationen ..." plus name / level / race / class / guild + rank at once, then two server requests: Inspect
  (`NotifyInspect` -> `INSPECT_READY`, as the Camelot InspectFrame; talent points per tree from the inspect trait config
  -1 via `GetConfigInfo(-1).treeIDs[1]` + `GetGroupDisplayInfoByTreeID` / `GetGroupCurrencyInfo`, as the Camelot talent
  frame's tree headers; `C_PaperDollInfo.GetInspectItemLevel`; `ClearInspectPlayer` unless the InspectFrame is open) and
  the achievement comparison (`SetAchievementComparisonUnit` -> `INSPECT_ACHIEVEMENT_READY` -> `GetComparisonStatistic`,
  then `ClearAchievementComparisonUnit`). Statistic IDs (Achievement 1.60.1.71309): highest profession skills 1527 1532
  1535 1544 1538 1536 1537 1541 1542, First Aid 281, Cooking 1524, Fishing 1519; gold most owned 334, acquired 328;
  counters 107 98 60 932 1487 588 319 320 342 339 349 193; `GetComparisonAchievementPoints`. Values shown as the game
  formats them (money with coin icons), "--" = none. Current gold and the profession list of another player are never
  sent by the game. The comparison slot is shared: not while the achievement window compares; hooks on Set / Clear
  mark use by others (5 s hold), and Blizzard's hidden `AchievementFrameComparison` only listens for the event while
  visible (guard installed before every request). One request per 5 s, readings fresh 60 s, timeout 15 s; events come
  through Core (`TargetInfo.EVENTS`). Never name other addons for this feature (user 2026-12-10). Not checked in game.
  Tooltip order (user request 2026-12-10: sorted, clear at a glance): head (name | level; race class | <guild>; rank ·
  PvP · group, dim), wait / error line, "Auf einen Blick" (Skillung = top tree + "31 / 20 / 0", item level,
  achievement points, gold peak, gold acquired), Berufe sorted by value (highest first), Statistik (kills, quests,
  deaths, dungeons, honor kills / killing blows, duels won : lost, epics / mounts, largest hit), one dim note line.
  NPCs (user request 2026-12-10, `npcInfo`): any non-player unit in the target, only out of combat ("nix infight - keine
  fehler riskieren"), no server request: name | level ("??" for -1 / world boss), `UnitCreatureType` · `UnitCreatureFamily`
  (SecretWhenUnitIdentityRestricted, through `str()`) | `UnitClassification` (worldboss Boss red, rareelite / elite
  yellow, rare blue); "Auf einen Blick": `UnitReaction` (<= 3 hostile, 4 neutral, >= 5 friendly), defense = level x 5
  (world boss 315, ?? unknown), levels above you (+3 red, +1/+2 yellow); notes: `UnitPlayerControlled` (a player's
  companion), `C_QuestLog.UnitIsRelatedToActiveQuest`, `UnitIsTapDenied`. Health left out (may be secret).
  Self (user request 2026-12-14, `targetSelf` / `selfEntry`): the same tooltip from own data, no request, no range,
  still locked in combat: `C_ClassTalents.GetActiveConfigID` -> `readTrees(configID)`, `GetAverageItemLevel` 2nd
  return, `GetTotalAchievementPoints`, `GetStatistic(id)` (both used by the Mainline achievement window Forever loads).
  Not checked in game.
