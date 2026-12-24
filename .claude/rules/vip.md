---
paths:
  - "/Vip.lua"
---

# Hidden VIP helper

- Hidden VIP helper (`Vip.lua`, user request 2026-11-29, like isiBlightfallTracker's DK crosses): red cross
  over Heroic Strike (all 9 warrior ranks, SkillLineAbility skill line 26) on the action bars (Blizzard, BT4,
  ElvUI, Dominos; also through a macro) while a Protection warrior has 70 rage or less. Off by default, only
  `/isistats vip` toggles it (`IsiStatsCharDB.vipHeroicCross`); keep it out of the settings, the slash help,
  README, CHANGELOG and store text. Protection = the tree with skill line 257 holds more points than each other
  tree (`C_Traits.GetGroupDisplayInfoByTreeID` + `GetGroupCurrencyInfo`, as the Camelot talent frame headers).
  Rage is secret in combat: `UnitPowerPercent("player", 1, false, gateCurve)` (0..1 share; `U.gateCurve`: 1 up to 0.70, 0 from
  0.705) goes straight into the cross's `SetAlpha` (takes secrets); never compare it. Not checked in game.
