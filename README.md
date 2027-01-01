<p align="center"><img src="docs/logo.png" width="160" alt="isiStatsForever logo"></p>

# isiStatsForever

Character stats for **WoW Forever** (client 1.60.x, interface 16001): attributes, melee, ranged and spell values, defense, weapon skills and resistances in one compact window.

## Features

- **Buff reminder** at the very top: Well-Rested from the sleeping bag (stacks out of 3 and time left; only while the sleeping bag is in your bags or the buff is on; hidden from level 60, it only gives XP) and the world buff Might of Stormwind (Alliance, time left; only once the character has been in Stormwind City, or while it is on). Red when missing, yellow with fewer stacks or shortly before the end, each switchable. Screen warnings with their own switches: one message 15 minutes (Well-Rested) or 5 minutes (Might of Stormwind) before the end, and a brief reminder while Well-Rested is missing. More buffs: one entry in `Buffs.lua`.
- **Target info**: the "i" button in the title bar shows, for another player in your target (nearby, out of combat; locked in combat), level, race, class, guild, talent points per tree, item level, professions with their highest skill, the most gold ever owned and gold acquired, and statistics (kills, quests, deaths, dungeons, honorable kills, duels, epics, mounts, achievement points). The game never sends another player's current gold or profession list: these are the highest values ever reached. For NPCs: level, elite / rare / boss, creature type and family, reaction, defense, levels above you, quest target, already attacked by someone else. With yourself in the target: the same view from your own data, at once and without range.
- **Fishing pole warning**: a red row near the top while a fishing pole is equipped, and when combat starts with it in hand a text in the middle of the screen, once per fight (also with the window closed, and when the pole is equipped during a fight).
- **Screen warnings don't nag**: each one shows for 5 seconds, then goes away, and comes back for 5 seconds every 3 minutes while its cause lasts (exceptions that stay silently: missing primary buffs of your class, shown as a row of spell icons with name and tooltip, out of combat a click casts the buff or applies the poison, Shift + left button held moves the row, such as armor, poisons or Lightning Shield - switchable, on by default -, gathering tracking off, Resurrection Sickness, procs like Shadow Trance or Clearcasting). At most four at once, danger first; the others wait for a free place. Red means danger right now, yellow something to fix, blue a note, green a proc. A warning that gets serious (gear almost broken, then broken) shows again at once. Silent by default; a warning sound with them can be switched on in the settings.
- **Gathering tracking warning**: with herbalism or mining learned, a text that stays in the middle of the screen, without sound, while neither Find Herbs nor Find Minerals is on (with both professions one is enough), e.g. after a death. It goes as soon as one is on; not while dead.
- **New version notice**: players with isiStatsForever in your guild or group tell each other their version (nothing else) through hidden addon messages; who has an older one gets a chat line and a short notice, once a day. Switchable, on by default.
- **Class and gear warnings**: reminders in the middle of the screen while the cause lasts, each switchable. Warlock: 5 soul shards or fewer, Demon Skin / Demon Armor missing out of combat, no demon in combat (not after Demonic Sacrifice), Soul Link off while the demon is out (with the talent). Procs (spell icon with a green edge, silent, on screen while they last): Shadow Trance (warlock), Clearcasting (mage, shaman, druid), Missile Barrage (mage), Holy Purpose (priest). Hunter: 200 ammo or less, Cheetah / Pack aspect in combat (out of combat a calm blue 5 second hint when it goes on), Aspect of the Hawk not on (fine while the Monkey or the Wild is on), pet not happy, no pet in combat (not with the Lone Wolf talent), Trueshot Aura missing out of combat. Warrior: Battle Shout missing in combat, Defensive Stance without a shield. Rogue: no poison, with an icon for every poison in your bags to choose from (left click main hand, right click off hand when both are bare). Shaman: no weapon imbue. Mage, Priest, Druid, Paladin, Shaman, Hunter: an icon with the time left when one of your own buffs has under 5 minutes left (10 minute buffs: 1 minute; click renews it). Mage, Priest, Druid, Paladin, Shaman: missing self buffs out of combat (not while another buff keeps them out, e.g. a scroll); Paladin tank: Righteous Fury (missing or running out). Reagents at 5 or fewer (a 5 second hint once, again only when one runs out or after restocking). Conjured items (icons that stay until you have enough, click conjures): mage under 5 water or food, no mana gem; warlock no healthstone (every rank counts). A yellow 4 second hint "Remove it yourself now: Poison" when you carry a debuff you can remove with a spell you have learned (class spells, Dwarf Stoneform, Orc Shatter Curse; also in combat). Everyone: gear almost broken, and Resurrection Sickness (yellow, silent, stays on screen until the debuff runs out). All on by default. More warnings: one entry in `Warnings.lua`.
- **Flight times**: measures every whole flight and saves it on your own install (measured times of many routes ship with the addon, your own win); the time (or a "~" estimate from saved stretches) in the flight map tooltip and in chat when you take a flight; `/isistats flights [clear]`; on by default, switchable. Times flown with the Frequent Flier perk (20% faster) are kept apart; a time of the other state is converted and marked "~". A `/reload` during a flight keeps the measurement.
- **Flight bar**: during a flight, start -> destination with a bar that fills up and the time left, or counting up for an unknown time; a thin mark for every stop on the way (stops and their times in the tooltip); Shift + drag moves it, Ctrl + click closes it; on by default, switchable.
- **Warnings** also for almost full bags, unspent talent points and (briefly at the start of a fight, yellow, silent) an equipped weapon skill more than 10 below its maximum.
- **XP per hour, kills to the next level and session values** (time, XP, gold, kills since the login): optional rows, off by default; `/isistats session reset`.
- **Landing notice** 5 seconds before a known arrival; `/isistats flights` also lists routes from the last flight master you never flew.
- **Professions** at their rank's maximum: a 10 second hint to learn the next rank, once per session, again each time you enter Stormwind, Ironforge or Darnassus, and when you open that profession's window. Weapon skill tooltips show the time to the maximum.
- **Gold per hour, hearthstone cooldown**, repair costs at a vendor (automatic repair optional) and the time per level (`/isistats levels`).
- **Item levels** in item tooltips, on the character window and in the bags (each switchable), the average as a row.
- **Ammo room**: the quiver or ammo pouch in the bag bar shows how much ammo still fits in (e.g. `-1124` = buy that many to fill it), hidden while full. Switchable.
- **Free bag slots**: every other bag and the backpack in the bag bar show their own free slots at the top, red when full. Own switch.
- **Quest level** in the quest window's title ("[25] Title") before you accept a quest; on by default, switchable.
- **Loot time**: quest items and gear you loot show in their tooltip when and where you looted them (one grey line; not for consumables or trade goods); switchable.
- **Destroyed items**: a chat line (only for you) with the item you just destroyed and how many, and a "Last destroyed" line in that item's tooltip; both switchable.
- **Gear durability** as a row, level-up gains in the chat, a short hint for a weapon to train in the bags (each weapon only once per character), deaths and repair costs in the session, flight statistics.
- **Low health and mana**: at 30% health or mana or less, a line rises in the middle of the screen like the combat start / end text - "Low health!", "Low mana!" or "Low health and mana!" - and stays at the top, bobbing gently, until you recover; at 10% or less it blinks as well. On by default, switchable.
- **Combat banner**: a big text in the middle of the screen that fades in and out while floating upwards when combat starts and ends; on by default, switchable.
- **Damage meter reset**: Blizzard's damage meter is cleared once each time you join a group, at the first fight in the group or once it has lasted 60 seconds (not for short layer hop groups, not when someone just pops in and out, not on /reload); switchable.
- **No "Not enough mana / rage"**: the game's red text when an ability lacks its resource (mana, rage, energy, focus, combo points, health, soul shards) and your character's voice with it are switched off; other error messages stay. On by default, switchable.
- **No "not ready yet"**: the same for abilities on cooldown or not usable yet (e.g. Riposte before a parry). On by default, switchable.
- **Chat history**: Up / Down in the chat input step through the lines you sent, kept across /reload and restarts (last 100; `/isistats chat clear`).
- **Leveling** near the top: XP still needed for the next level in thousands (e.g. `12.4k`) with a progress bar, played time on this level and the estimated time to the next level (from your XP rate on this level), then "XP in store": the XP of all quests you have finished but not turned in yet (green when it is enough for the next level). At the maximum level only "Gold in store", the gold of those quests.
- **Weapon skills** of every learned weapon type as `current / max` in fixed columns with a progress bar; skills below the cap are yellow, equipped weapons have a dot, the tooltip shows the distance to the maximum. Defense is listed the same way at the top of the defense section.
- **Vs. your target**: behind every weapon skill one percentage - how many auto attacks don't hit fully (no damage or only glancing; ranged: missed), calculated from the game's own values with your weapon skill, hit, expertise and dual wielding. Yellow from 30%, red from 50%. The tooltip has the split and what the skill alone changes. Without a hostile target it compares against an enemy of your level.
- **Defense** with miss chance and crit reduction vs. an attacker of your level (at level 60 also vs. a raid boss in the tooltip), armor reduction vs. your level and level +3.
- **Melee**: attack power, damage, speed, DPS, crit, hit and the miss chance vs. a boss (level +3).
- **Fight DPS**: your real damage per second in the current or last fight, live from Blizzard's damage meter (it must be on); on by default, switchable.
- **More character sheet values** (off by default; expertise on at level 60 for warriors, paladins and rogues): haste (melee, ranged, spell), expertise, armor piercing, spell piercing and run speed.
- **Ranged** (only with a ranged weapon; wands show damage only) and **spell** values (only for mana users; the spell hit tooltip adds talents for one school, e.g. Shadow Focus).
- **Settings page** (Options -> AddOns -> isiStatsForever): six parts (window, warnings, flights, items, other, values) with buttons that jump to them; every value and warning on/off, saved per character, with separate "All on" / "All off" for values and for warnings. Class defaults: main stat, the class's attack value and damage (melee AP + weapon damage, ranged AP + ranged damage, or spell damage), crit and hit, defense, the equipped weapon skills and their value vs. your target. At level 60 also durability, item level, resistances and (melee) the miss chance vs. a raid boss and expertise; XP rows and XP kills disappear.
- English and German, following the client language.
- **Mana regeneration right now**: the mana per 5 row follows the 5 second rule: for 5 seconds after an own spell that cost mana it shows the rate while casting (yellow, seconds left in the tooltip), then the full rate. In combat the game hides the rates; the ones from before the fight count.
- **Modern layout**: buffs and warnings as colored pills at the top, the level bar, key values as tiles (main stat, power, DPS or spell crit; casters also the mana regeneration right now), then the sections in the order they belong together: attributes, melee / ranged / spell, weapon skills, defense (with the defense skill and resistances), gear and session. Collapsible headers with a summary while collapsed, related values in one row (e.g. Crit · Hit), class color in the title bar, a font with even digits (Roboto, SIL OFL); each switchable.
- **Statistics per level** (`/isistats stats`): a bar chart over your levels for time, XP per hour, kills, quests, deaths and gold, the details of each level next to your average and the total, fastest and longest level. The time per level is known from the level-ups the addon saw, the other values from the version that added the page.
- **Settings window**: pages with switches, a search over all settings, the skins as pictures and the stats window itself as a live preview; it wears the chosen skin.
- **Skins**: Glass (default), Frost, Fel, Ember and Arcane, see-through with slowly moving light behind the values, or plain Graphite; the movement can be switched off.
- Rounded window with a soft shadow (isiLive look), floats freely (open from the start) or docks to the character frame (your choice in the settings), drag the grip in the bottom-right corner for the window's height (longer lists scroll with the mouse wheel, Shift + drag scales the window), adjustable background opacity, taller rows on request.
- Values that change (buff, proc, new gear) briefly fade in; switchable.
- Optional: hide the window in combat, or show it only in combat; lock position and size.
- In combat, values the game hides from addons stay visible: live where possible (attack power, damage and speed included, so buffs and forms of the fight count), otherwise the last value greyed out.
- Built-in error log: own Lua errors are kept even with script errors switched off (`/isistats errors`).
- Test log for bug reports: `/isistats log on`, then just play; the addon writes what its features read and decide (warnings, procs, mana regeneration, target info, flights, bags, events, errors) into its SavedVariables file at the next /reload or logout, and that save switches it off again, so a forgotten log never keeps running (switch it on again for the next round; new lines are added to the old ones). `/isistats log mark <text>` sets a note, `log off` ends it earlier, `log clear` empties it. Off by default.

## Commands

| Command | Effect |
|---|---|
| `/isistats` or `/istats` | Show/hide the window |
| `/isistats config` | Open the settings window (also: button under Options → AddOns) |
| `/isistats stats` | Statistics per level |
| `/isistats dock` / `free` | Dock to the character frame / free window |
| `/isistats scale <0.5-2>` | Window size |
| `/isistats alpha <0-100>` | Background opacity in percent |
| `/isistats skin <name>` | Skin: graphite, glass, frost, fel, ember, arcane |
| `/isistats lock` / `unlock` | Lock / unlock position and size |
| `/isistats alerts` / `alerts reset` | Move the screen warnings (drag the sample card, right click when done) / put them back on top of the raid warnings, and the icon row back under them (move that one with Shift + left button held on an icon) |
| `/isistats reset` | Reset position and settings |
| `/isistats chat clear` | Clear the saved chat history |
| `/isistats errors` / `errors clear` | Show / clear the error log |
| `/isistats perf` | CPU share and memory of the addon |
| `/isistats log on` / `off` / `clear` / `mark <text>` | Test log for bug reports (saved to the SavedVariables file at /reload or logout, which also switches it off) |
| `/isistats debug` | Print raw API info (for bug reports) |

## Development

```sh
git config core.hooksPath .githooks   # once: runs all checks below before every commit
stylua --check *.lua tools/*.lua
luacheck *.lua                        # strict globals: every WoW API is listed in .luacheckrc
lua tools/check_locale.lua            # enUS and deDE: same keys, same placeholders
lua tools/load_test.lua . deDE        # loads the addon against stubbed WoW APIs, with asserts
lua tools/load_test.lua . enUS        # same with an English client
lua tools/class_matrix.lua . deDE     # every class: defaults, typical gear and every usable weapon type
```

Project rules for contributors and agents: `CLAUDE.md`, `.claude/rules/`, `AGENTS.md`, `docs/RULES.md`.

Releases: bump `## Version` in the TOC, add a `CHANGELOG.md` entry, tag `vX.Y.Z` and push the tag. The release workflow checks that the tag matches the TOC version, builds `isiStatsForever-vX.Y.Z.zip` and publishes a GitHub release with the changelog entry as notes.

## License

All rights reserved, see [LICENSE](LICENSE).
