---
paths:
  - "/Log.lua"
  - "/tools/analyze_log.lua"
---

# Test log

`Log.lua` (user request 2026-12-15): the player switches it on (`/isistats log on`) and just plays; what the
features read and decide lands in `IsiStatsDB.testLog.lines` (one string per line: `HH:MM:SS GetTime C|- [cat] text`,
C = in a fight, newest 20000, flood limit 200 lines per category in 10 s, the dump exempt), written to disk at
`/reload` or logout. Off by default; every save switches it off (user request 2026-12-15: `PLAYER_LOGOUT` -> `Log.Stop("logout")`, also
`Log.Init` turns a log left on by a crash off), the next login says so once (`savedOff`); a new run appends.
`/isistats log [on|off|clear|mark <text>]`; survives `/isistats reset`. Read it with `lua tools/analyze_log.lua <SavedVariables/isiStatsForever.lua> [out.txt]` (summary of the
open in-game checks, lines per category, errors); never commit a log or its output (character and zone names).
- `ns.Log.Add(cat, msg, key, value, ...)` writes a line; `ns.Log.State(cat, key, ...)` only when the text changed
  (checks that run on every aura change). Both return at once while the log is off. Values go through
  `Log.Text`: a secret writes `<secret>`, color codes are stripped, tables one level deep.
- Own frame for its events (`Log.EVENTS`, args written), so Core's handler sees nothing new; context lines
  (`[ctx]`: level, zone, map, group, form, target kind, number of secret APIs) on login, zone, fight start / end, level up
  (bug 2026-12-15: naming them walks all of `_G` and every `C_*` table, ~30 ms stutters at every fight start / end;
  the names come only in the `[dump]`);
  the `/isistats debug` output as `[dump]` on start, stop and logout; own errors (`ErrorLog`) as `[error]`.
  The dump reads the warnings through `Warnings.Peek` (audit 2026-12-17: calling `check()` directly used up the
  once-only hints `skill_bag` / `skillup` unseen); a check with a "shown" side effect must skip it while peeking.
- Measuring points: every `Warnings.LIST` result (`warn`), `UI.SetAlert` / alert place / move (`alert`), procs
  (aura or hidden + cast time / cost reading), dispel types, bounced casts, low steps and lanes, reagent economy,
  mana casts and regen (raw secret or not), attack power match, Battle Shout delta, target info requests and
  answers (no names or GUIDs of others), destroy confirm / hook / gone, flights (take off, landed, keep, resume,
  abort), bag free / ammo room, quest level, damage meter reset. A new feature that is not checked in game gets
  its measuring point (a `Log.State` / `Log.Add` line) and a `report` line in `tools/analyze_log.lua`.
