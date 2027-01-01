---
paths:
  - "/Core.lua"
  - "/Version.lua"
---

# Damage meter reset and refresh performance

- Damage meter: `C_DamageMeter.ResetAllCombatSessions()` (Blizzard's own "reset all sessions"
  menu entry) on `GROUP_JOINED` / `GROUP_FORMED`, once per `partyGUID`. Neither fires on a login or
  `/reload` inside a group (user request 2026-11-22: clear once per group join). Only after the group
  lasted `METER_GROUP_HOLD` 60 s (`C_Timer.After` + run counter, `GROUP_LEFT` cancels; user request
  2026-11-29: someone joining and leaving at once must not clear it), or at once on the first
  `PLAYER_REGEN_DISABLED` with 2+ members (`meterFight`). 60 s, not 6: layer hop groups (user request
  2026-12-05) leave after ~6 s (inviting side up to ~20 s) and never fight. The hold counts from the second member
  (`GetNumGroupMembers() >= 2` on `GROUP_ROSTER_UPDATE`; back to 1 cancels): `GROUP_FORMED` already comes with
  the invite (bug 2026-12-05: cleared the moment the invite was accepted, or with nobody joining).
- Performance (review 2026-11-28): refresh gathered 0.15 s, 0.5 s in a fight (`REFRESH_*` in Core);
  `UI.placeRow` sets height, points and font only on change, but texts every time (a value may be a
  secret and must never be compared); item levels cached per link (only complete answers);
  unit events only for the player (`RegisterUnitEvent`); `UNIT_AURA` checks buffs and warnings once
  at the next frame (`auraUpdate` in Core, the load test flushes via `ns.FlushAuras`); `Data.Collect`
  primes the glancing cache from the skills it already read (`primeSkills`). `/isistats perf` = `C_AddOnProfiler` with
  Blizzard's AddonList formula addon / (application - overall + addon).

## "Not enough mana / rage" off

User request 2026-12-30: the game's text and voice for a missing resource are off by default (`db.muteNoPower`,
`applyMuteNoPower` in `Core.lua`, at login, on the switch and after `/isistats reset`). Source: `UIErrorsFrame.lua` on branch
`forever`: `TryDisplayMessage` adds the text and plays the voice (`C_Sound.PlayVocalErrorSound`), both skipped for types
switched off with `UIErrorsFrame:SetMessageTypeEnabled`. Only resource types (`NO_POWER_TYPES`), not range or cooldown.
With the setting off Blizzard's list is not touched. `UI_ERROR_MESSAGE` still fires (bounced buffs in `Warnings.lua`).
Seen working in game by the user 2026-12-30; log line `[errors] mute`.

User report 2027-01-01 (rogue: energy, "not ready", "Das könnt Ihr noch nicht." with voice still came): `installTextFilter`
wraps `UIErrorsFrame.ShouldDisplayMessageType` and matches the text (`MUTED_TEXTS`), whatever type it comes with; a secret
text goes to the original. `db.muteNotReady` (on by default): cooldown texts (Forever's `UIErrorsFrameOverrides.lua` replaces
retail's list by one entry) and `SPELL_FAILED_CASTER_AURASTATE` / `TARGET_AURASTATE` (type 57). Why energy came through with its type
off is unknown; log line `[errors] shown <type> muted ...` per message tells. Confirmed in game by the user 2027-01-01.

## New version notice

User request 2026-12-31 (`Version.lua`, `db.versionCheck`, default on): only when CurseForge has a newer one. Addons cannot query
CurseForge, so the TOC version stands for it (release rule in `CLAUDE.md`). Message `V:<x.y.z>`, prefix `isiStatsF`, on GUILD, PARTY / RAID,
INSTANCE_CHAT: 10 s after login, 4 s after `GROUP_JOINED` (the group only). Who hears an older version answers after a random 2-8 s
unless someone else named theirs or a newer one first. One message per channel and 60 s; in a fight, `C_ChatInfo.InChatMessagingLockdown`
or a refused send (`Enum.SendAddonMessageResult`): again after 60 s. Notice (chat line + blue card) once a day per version
(`db.versionTold`). Versions before this one neither hear nor say anything. A major version more than one ahead is ignored as made up.
Not checked in game.

## Chat history (`ChatHistory.lua`)

Another addon keeps its own session list (5 messages) on the arrow keys and overwrote ours after the first sent message
(user report 2027-01-01). `ChatHistory.Reserve` marks our boxes (`ofaHist`) at ADDON_LOADED, the other addon then skips
them at PLAYER_LOGIN. Don't rewrite the text after it instead: it also sets chat type and whisper target, so our line
could go to the wrong person.
