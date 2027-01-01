# Project Instructions

isiStatsForever is a character stats addon for **WoW Forever** only. The repo lives in
`C:\Git\isiStatsForever` (public: `byi77/isiStatsForever`, CurseForge project `1812815`); the game folder
`C:\World of Warcraft\_forever_\Interface\AddOns\isiStatsForever` only gets the addon files through
`tools/deploy_local.ps1`. On the Mac: `/Users/byi/Git/isiStatsForever`, `/Applications/World of Warcraft/_forever_/...`
and `tools/deploy_local.sh` (`--dry-run` lists the changes). Rules adapted from isiLive; see also `AGENTS.md` and `docs/RULES.md`.

## Language

- Chat responses and thinking: always in German (Deutsch) - every reply, also short status lines
  and replies after English tool output, code or commit text.
- Code and code comments: always in English.
- `README.md` and `CHANGELOG.md` stay English; all other maintained docs are German.

## Files

`Locale.lua` texts - `ErrorLog.lua` own error log - `Log.lua` test and debug log - `Util.lua` guarded calls, secret values,
formatting, formulas - `LevelTime.lua` played time on the level and estimate to the next - `History.lua` counts per level (statistics) - `ChatHistory.lua` Up / Down through sent chat lines - `Skills.lua` skill lines and weapon slots - `Tracking.lua` gathering tracking warning - `LootLog.lua` loot time in item tooltips -
`Warnings.lua` class and gear warnings - `Buffs.lua` buff reminder - `Flights.lua` measured flight times - `FlightSeeds.lua` shipped flight times (generated) - `Session.lua` session values and XP per kill - `ItemLevel.lua` item levels (tooltip, slots, bags) - `Ammo.lua` ammo room on the quiver / pouch in the bag bar - `Catalog.lua` value rows and
class defaults - `Data.lua` collects the sections - `CombatCache.lua` last values in combat -
`Widgets.lua` palette, fonts, boxes, alert card - `Skins.lua` window skins (glass, moving light) - `UI.lua` window - `Alerts.lua` screen warnings, combat banner, low health / mana - `FlightBar.lua` flight bar - `Options.lua` settings window - `StatsPage.lua` statistics page in it - `Core.lua` saved variables, events, slash commands -
`Version.lua` new version notice through guild and group - `Vip.lua` hidden VIP helpers - `TargetInfo.lua` target info ("i" in the title bar).

## Topic rules

Details per topic (API sources, user decisions, past bugs) are in `.claude/rules/`. Claude Code loads a file when a
listed Lua file is read or edited with its file tools. After a search, a graph query or before a change by shell
command: read the matching file yourself first. So do agents other than Claude Code.

| Rule file | Topic | Lua files |
|---|---|---|
| `alerts.md` | Screen alerts, combat banner, low health and mana | `Alerts.lua`, `Warnings.lua`, `Widgets.lua` |
| `warnings.md` | Class, gear and proc warnings | `Warnings.lua`, `Tracking.lua` |
| `buffs.md` | Buff reminder | `Buffs.lua` |
| `target-info.md` | Target info ("i" in the title bar) | `TargetInfo.lua` |
| `flights.md` | Flight times and flight bar | `Flights.lua`, `FlightSeeds.lua`, `FlightBar.lua`, `tools/import_flights.lua` |
| `items.md` | Loot log, destroyed items, item and quest level, bag buttons | `LootLog.lua`, `ItemLevel.lua`, `Ammo.lua` |
| `vip.md` | Hidden VIP helper | `Vip.lua` |
| `values.md` | Values, formulas and combat cache | `Data.lua`, `Catalog.lua`, `CombatCache.lua`, `Session.lua`, `Skills.lua`, `LevelTime.lua`, `History.lua`, `Util.lua` |
| `core.md` | Damage meter reset, refresh performance, new version notice | `Core.lua`, `Version.lua` |
| `test-log.md` | Test log | `Log.lua`, `tools/analyze_log.lua` |
| `settings.md` | Settings, statistics page, reset, help texts | `Options.lua`, `StatsPage.lua`, `Catalog.lua`, `Core.lua`, `Locale.lua` |
| `ui-style.md` | UI style | `UI.lua`, `Widgets.lua`, `Skins.lua`, `Alerts.lua`, `FlightBar.lua`, `Options.lua`, `TargetInfo.lua`, `Locale.lua` |

New findings and decisions go into the matching rule file, not here. This file keeps only what holds for every change.

## Never again, never rename

- No swing counter for hit results: they are calculated (`values.md`).
- The VIP helper (`/isistats vip`) stays out of the settings, the slash help, README, CHANGELOG and store text.
- Never name other flight addons in repo files, nor other addons for the target info.
- Never commit a SavedVariables file, a test log or its output (chat history, character and zone names); only
  generated flight times.
- `IsiStatsDB`, `IsiStatsCharDB`, `/isistats` and `/istats` keep their names.
- Quest item check (hint + tooltip line for items of completed quests, 0.15.6) removed again 2026-12-05
  (user request); `IsiStatsCharDB.questItemQuests` / `questItemTold` are cleared on load. Don't rebuild it.
- Layer display: tried and dropped 2026-12-06. No layer API, and since game build 71037 every creature carries
  its own number in the zoneUID field of its GUID, so creature GUIDs no longer tell the layer. Don't re-propose.

## Target client

- Only WoW Forever: client `1.60.x`, `## Interface: 16001`. No support code for retail, Classic Era
  or other flavors.
- Forever is a modern client (retail engine) with classic rules. Classic-era APIs may be missing:
  - No `GetNumSkillLines` / `GetSkillLineInfo` / `GetSpellInfo`. Skills come from
    `C_SkillInfo.GetSkillLineInfoByID(skillLineID)` (skill line IDs are locale independent,
    see `SKILL` in `Skills.lua`). The classic skill list stays only as a guarded fallback.
  - Settings page: `Settings.RegisterCanvasLayoutCategory` + `Settings.RegisterAddOnCategory`;
    `InterfaceOptions_AddCategory` only as fallback.
  - Textures for the client (icons) must be `.tga` (or `.blp`), never `.png`. `media/corner_*.tga`
  are isiLive's own generated corner textures (rounded window, ring, shadow).
- Every WoW API call goes through `call()` in `Util.lua` (type check + `pcall`). Never call a
  `C_*` member bare; a removed member reads as `nil` and must fail closed.
- Auras: `C_UnitAuras.GetPlayerAuraBySpellID` returns **nil for a hidden aura** in combat. Treat nil
  as missing only when `C_Secrets.ShouldSpellAuraBeSecret(id)` is false.
- When a feature stops producing data without an error, check the API member first
  (`/isistats debug` prints what exists).
- Judge Forever only by its own data and the game, never by Season of Discovery, Classic Era or retail knowledge
  (user 2026-12-09).
- Numbers: the in-game display is authoritative, never other addons or third-party databases (sources in `values.md`).
- Blizzard's UI source for this client: github.com/Gethe/wow-ui-source, branch `forever`; global strings:
  wago.tools/db2/GlobalStrings.

## Secret values (combat)

Forever has the Midnight-style addon restrictions: in combat some API returns are **secret values**.

- Any arithmetic, comparison, `tostring`, `..` or `gsub` on a secret raises an error and taints the
  addon. Check `issecretvalue` (via `isSecret()` / `num()` / `str()` in `Util.lua`) **before** any
  other operation.
- Displaying is allowed: `string.format(fmt, secret)` returns a secret string that a FontString can
  show (`show()` in `Util.lua`; same technique as isiLive's stats box). Plain single API values are
  shown live this way.
- Computed values (sums, DPS, armor reduction, vs.-target modifiers) cannot be computed from secrets:
  they keep their last out-of-combat value, greyed out with a tooltip note
  (`Data.ApplyCombatCache` in `CombatCache.lua`, rows matched by `key`).
- `/isistats debug` lists the API functions that returned secrets.

Combat cache and values shown live: `values.md`.

## Error log and test log

`ErrorLog.lua` joins WoW's error handler chain (the previous handler is always called), keeps
isiStatsForever's own errors (message or stack contains `isiStatsForever`) de-duplicated in `IsiStatsDB.errors`
(max 30) and survives `/isistats reset`. First stop for any "geht nicht" report: `/isistats errors`.

A new feature that is not checked in game gets its measuring point (a `Log.State` / `Log.Add` line) and a `report` line
in `tools/analyze_log.lua` (`test-log.md`).

## Tests and checks

Run before every commit (the pre-commit hook does it, `git config core.hooksPath .githooks`):

```sh
stylua --check *.lua tools/*.lua
luacheck *.lua
lua tools/check_locale.lua
lua tools/load_test.lua . deDE
lua tools/load_test.lua . enUS
lua tools/class_matrix.lua . deDE   # all 9 classes: defaults, gear, every usable weapon type
```

`tools/wow_stub.lua` is the shared stub environment (loads the TOC files through the real
event handler); new tests build on it instead of their own stubs.

- `.luacheckrc` lists every WoW global the addon reads (strict). A new API must be added there;
  a use-before-define or a typo is then an error (this caught a real in-game breakage).
- `tools/load_test.lua` loads all addon files against stubbed WoW APIs and drives them through the
  real event handler and slash command. Extend it with **asserts** (exit non-zero), not prints.
  Do not re-implement addon logic in the test.

## Releases and commits

- Never release (tag, CurseForge upload) unless the user explicitly asks.
- After every commit and every push (release commits included) run `tools/deploy_local.ps1` (Mac:
  `tools/deploy_local.sh`) right away, without asking (user rule 2026-11-22), and compare the installed files with the repo. If
  the TOC's file list changed and WoW is running, don't copy: ask to close WoW first (`/reload`
  does not load new files). The script copies the working tree: say so when it holds uncommitted
  changes. Deploys without a commit or push still need the user's word.
- Release: bump `## Version` in the TOC, move `## Unreleased` in `CHANGELOG.md` to
  `## X.Y.Z - YYYY-MM-DD`, commit `release(vX.Y.Z)`, tag `vX.Y.Z`, push main then the tag. The
  release workflow checks tag = TOC version, builds the zip, publishes the GitHub release and uploads
  to CurseForge (`CF_API_KEY` secret, `X-Curse-Project-ID` in the TOC).
- The TOC version is what the addon tells other players as "available on CurseForge" (`Version.lua`): raise it only in the
  release commit, and deploy a release locally only after the CurseForge upload succeeded.
- Commits: author `byi77 <52194710+byi77@users.noreply.github.com>` (GitHub rejects the private
  email). **No `Co-Authored-By: Claude` trailer** - only the user is listed as contributor.
