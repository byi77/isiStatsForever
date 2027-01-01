---
paths:
  - "/Alerts.lua"
  - "/Warnings.lua"
  - "/Widgets.lua"
---

# Screen alerts, combat banner, low health and mana

- Screen alerts: `UI.SetAlert(key, text or nil)`; the caller keeps the text while the cause lasts.
  They must not nag (user decision 2026-11-28): UI shows each alert for `ALERT_SHOW` 5 s with the
  warning sound, hides it, and brings it back for 5 s with the sound every `ALERT_REPEAT` 180 s while
  it is kept. The sound only plays with `db.alertSound` (default off, settings checkbox; forced off
  once for every install via `db.alertSoundOff`, user decision 2026-11-28) (`UI.GetAlert` still returns the text while hidden). Exception `sticky` (5th
  `UI.SetAlert` argument, `sticky` field in `Warnings.LIST`): stays on screen without any sound while kept,
  no 5 s / 180 s cycle - Resurrection Sickness, aura 15007, missing primary buffs (`db.buffsStay`, `warnings.md`) and the gathering tracking warning (not while dead
  or a ghost; user requests 2026-11-29). Fishing pole: one warning per fight
  (no sound series any more). Brief ones via the `notice` / `renotice` fields in `Warnings.LIST`
  (skillup 5 s, since 2026-11-28 once per weapon skill and login - it came at every pull -,
  `IsiStatsCharDB.skillupTold` keyed by `session.start`; bags 5 s). The bag weapon hint must never nag: each
  weapon once per character, ever (`IsiStatsCharDB.bagHinted[skill line]`). `RaidNotice_AddMessage` is a deprecation shim that is nil
  unless cvar `loadDeprecationFallbacks` is set. Before using a classic global, check that
  Blizzard's source defines it outside `Blizzard_Deprecated*`.
- Icon row (user request 2026-12-31: icons instead of text): `icons` (6th `UI.SetAlert` argument, from the third value of a
  warning's `check()`, spell IDs -> `C_Spell.GetSpellTexture`) puts the alert into one row of 48 px (user 2026-12-31: larger than 36) spell icons with a 2 px edge in the
  alert color, lowest slot, cards above it, outside `ALERT_MAX`. All primary buffs, `druid_thorns` and all procs (icon of `auras[1]`, green, sorted first) use it; no texture = text card.
  Name under the icon (font role `icon`), tooltip, click (user request 2026-12-31, `IconRow`): `SecureActionButtonTemplate` buttons over the
  icons, tied to `UIParent` only (a frame a secure button hangs on is protected too), placed once the row stands still, hidden on
  `PLAYER_REGEN_DISABLED`, so no click in a fight. What a click casts: `Click` in `Warnings.lua` = kind cast last on oneself
  (`IsiStatsCharDB.buffChoice`, `Warnings.OnCastDone`), its highest known rank, never a group version (reagent); poisons `item` + `target-slot`:
  `Click.poisonIcons`, one icon per kind in the bags to choose from (user request 2027-01-01), last used kind first; both hands bare = `type2` / `target-slot2` for the off hand. Caption over the row (`icons.caption` / `clickText`, `IconRow.paintCaption`, user feedback 2027-01-01: the clicks were only in the tooltip): bare hand, then what a click does (no click line in a fight); cards move up by `ICON_CAPTION_H`. Left / right click confirmed in game 2027-01-01, caption confirmed in game by the user 2027-01-01. `buffs_expiring` (label = name + minutes, click = the same kind again) and `conjured` (highest known create spell) are icons too and stay like the
  primary buffs (user 2026-12-31: they went away too soon); with `buffsStay` off `ICON_NOTICE` 20 s. Procs have no click, their label is `PROC_FREE_NOW` / `PROC_NOW_FMT` in green. Icons seen in game 2026-12-31; name, tooltip, click not checked in game.
  Moving (user request 2026-12-31): Shift + left button held on an icon, like the flight bar; `db.iconPos` `{ x, y }` from the bottom
  center of the screen, false = lowest alert slot; the row follows the cursor by hand (`IconRow.grab` / `follow` / `drop`), clamped in
  `IconRow.place`. The buttons use `type1`, not `*type1`, so a shift click casts nothing; the icons take clicks only while shift is
  down (`IconRow.listen`). `/isistats alerts reset` resets both places. Not checked in game.
- Alert weight (review 2026-12-22): red (`bad`) only for danger right now, `warn` = default of `Warnings.LIST`, `accent` notes,
  `good` procs. Order on screen by color, then `ALERT_FIRST`, then key; `ALERT_MAX` 4 cards, the others wait
  (`UI.AlertWaiting`) and get their full 5 s when a place is free. A kept alert that turns red shows at once (`check()` returns
  true as second value: broken gear, unhappy pet, 0 ammo / shards); any other new text stays hidden. Not checked in game.
- Alert place (CurseForge request 2026-12-15): the alert cards and the low lanes hang on `UI.AlertAnchor()` (kept in
  `UI.alertAnchor`); default on top of `RaidWarningFrame`, else `db.alertPos` (default false).
  `UI.MoveAlerts([on])` shows a sample card (accent) that drags the anchor and saves at once, right click ends;
  `/isistats alerts [reset]`, two buttons in the settings. Not checked in game.
- Alert look (user request 2026-12-07: nicer, never aggressive): `newCard` / `paintCard` in `Widgets.lua` = graphite
  card, 10 % tint + hairline ring in the alert color, soft shadow, colored dot with halo, text in `C.value`
  (font roles `alert` / `alertBig`), bottom hairline running down over `ALERT_SHOW`. Each alert key keeps its card:
  fade in + 10 px slide up, fade out, glide to a new slot (`animateAlerts`); tests read `UI.AlertsShown()`.
  Combat banner: font role `banner` with a soft shadow (no thick outline), text tinted 55 % towards its color,
  hairlines that open to both sides. No scale bouncing, no glow.
- Low health and mana (user requests 2026-12-07 / 08, `Warnings.CheckLow`, `UI.ShowLow(kind, text)`): one kind
  each (user request 2026-12-08): `health` "Wenig Leben!" (health <= 30 %, mana not), `mana` "Wenig Mana!" (mana
  <= 30 %, health not), `both` "Wenig Leben und Mana!"; characters without mana only `health`. Looks and moves exactly
  like the combat banner (shared `newBannerFace` / `startBannerFace` / `bannerMotion` in Alerts.lua, red; lanes anchored like the
  alert cards, center `LOW.below` 150 px under the cards' bottom edge, so the rise ends just under the lowest card,
  user request 2026-12-08). User request 2026-12-09: rises once, stops at the top of its climb (`BANNER_IN +
  BANNER_HOLD`) and stays there bobbing (`LOW.bob` 5 px, `LOW.bobPeriod` 1.8 s, `lowHoldUpdate`) while the kind is
  possible, then fades out in 0.4 s (`UI.ReleaseLow`); no 10 s repeat, no timers. Critical = the kind's values <= 10 %
  (`both`: both): the holder face bobs and blinks (alpha 0.3..1, period 1.1 s). `UI.ShowLow(kind, text)` starts all
  faces of a lane at once (risers and holder share age and place, the gates only switch which is seen) and does
  nothing while the lane is up (`UI.LowUp`). Not dead; switch
  `db.lowWarning` (default on). Player health is secret even out of combat in Forever (debug 2026-12-08): every
  value goes through `UnitHealthPercent` / `UnitPowerPercent` with gate curves (`U.gateCurve(limit, edge[, inverse])`
  in Util.lua: linear with a steep edge from limit to limit + 0.0005; low, not-low (inverse), crit, calm = not-crit
  (inverse)) into the alphas of gate frames (as the VIP cross). Each lane (`lowLane`) holds riser chains (`LOW.risers`
  faces, `LOW.riserGates` gates each) and a holder chain; `UI.SetLowGates(kind, {riser lists}, holder list)`:
  health = low H x not-low M x calm H (holder crit H x not-low M), mana = low M x not-low H x calm M (holder crit M x
  not-low H), both = two risers low H x low M x calm H and low H x low M x crit H x calm M ("not both critical" is an
  or) (holder crit H x crit M), so at most one kind and per kind riser or holder is seen (bug 2026-12-09: without the
  calm gate riser and holder both showed at 10 % or less with secrets, the line came twice). Lua 5.1 allows 200
  main-chunk locals per file (UI.lua was split for that on 2026-12-22; Warnings.lua has about 165). A lane stays up while its kind is possible (plain: while low; with secrets the
  gates, set on every health / mana event, decide; then a line shows at once at the top without the climb). Gate alphas are never compared or tested (`gate` returns a known flag). `Enum.LuaCurveType.Step` evaluated
  right in game (1 / 0), linear is kept as it is unambiguous. `/isistats debug` prints `Warnings.LowDebug` (steps per
  kind, values, curves at 20 % / 50 %, faces). Hidden `/isistats lowtest` (`Warnings.LowTest`, not in the help): the
  `both` lane's riser through the real API path with curves that are 1 at any share (`lowtest hold`: the holder only,
  `lowtest plain`: plain 1s); one face only, like a real warning; real checks wait 6 s. Checked in game 2026-12-08: both lowtests visible; 2026-12-09 a real low mana state showed twice (fixed by the calm gate, fix not yet checked in game).
