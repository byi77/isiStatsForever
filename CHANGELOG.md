# Changelog

## Unreleased

- Added: statistics page (`/isistats stats`, or "Statistics" in the settings window). A bar chart over your levels for time, XP per hour, kills, quests, deaths, gold in and gold out, with the average as a line; under it the details of the level you point at or click, next to your average and the total; on top the time played in all, the average per level and the fastest and the longest level. The time per level comes from the level-ups the addon has already kept; the other values are counted from this version on, per character.
- Changed: new settings window. Pages on the left (look, window, warnings, flights, items, values, other) with the number of active switches, cards with switches and a short help in the middle, a search over all settings, the skins as small pictures, and your stats window itself as a live preview on the right. It wears the skin of the stats window, can be dragged by its title bar and closes with Escape. Open it with `/isistats config` or the button under Options -> AddOns. All settings keep their values.
- Added: Paladin: with a shield on, a notice 5 minutes before Righteous Fury runs out; a click renews it.
- Changed: Priest and Shaman: the notice that Inner Fire or Lightning Shield runs out comes in the last minute (before: 5 minutes), as for Thorns. This now follows from the buff's duration: 10 minute buffs warn 1 minute before the end, 30 and 60 minute buffs 5 minutes before.

## 0.15.50 - 2027-01-01

- Changed: Rogue: a line above the poison icons now says which weapon has no poison and what a click does ("Left click: main hand - Right click: off hand"). Before, this was only in the tooltip. The icons carry just the poison's name.

## 0.15.49 - 2027-01-01

- Added: skins for the window - Glass, Frost, Fel, Ember and Arcane: tinted, see-through glass with slowly moving light, snow or sparks behind the values. Glass is the new default for everyone; Graphite is the look from before. Choose in the settings (part "window") or with `/isistats skin <name>`; "Animated skins" stops the movement.
- Added: "Mute 'not ready yet' messages" - the game's red text and your character's voice for an ability on cooldown, or one that cannot be used yet (such as Riposte before a parry), are switched off. On by default, in the settings (part "other"); other error messages stay.
- Changed: Rogue: a weapon without poison now shows an icon for every poison in your bags (the best rank you can use) instead of one picked by the addon. Click the one you want; with both weapons bare the left button takes the main hand, the right one the off hand. The kind you used last on that hand comes first.
- Changed: Druid: the notice that Thorns runs out comes in the last minute (before: 5 minutes). The other buffs keep their 5 minutes.
- Fixed: "Mute missing mana / rage messages" now also recognizes the messages by their text, so missing combo points or energy no longer slip through as a general spell error.

## 0.15.48 - 2027-01-01

- Fixed: with another addon that puts its own message list on the arrow keys, Up / Down showed only the last messages of this session after you sent one. The saved chat history now always comes first while its setting is on.

## 0.15.47 - 2026-12-31

- Changed: the icons for missing conjured water, food, mana gem and healthstone, for own buffs running out and for a missing Thorns stay on screen until it is done, like the missing class buffs (before: 20 or 5 seconds). With "Missing class buffs stay on screen" off they are brief as before.
- Changed: the icons for conjured items pause in a fight.
- Changed: the icons are larger (48 instead of 36 pixels).
- Added: the icon row has its own place: hold Shift and the left mouse button on an icon and drag it. `/isistats alerts reset` puts it back under the screen warnings.
- Changed: 2 more flight routes with shipped times (104 in total).

## 0.15.46 - 2026-12-31

- Changed: missing class buffs are shown as spell icons in one row instead of text (poisons, armor, Lightning Shield, blessings, ...), under the other screen warnings. They no longer take one of the four warning places. The name stands under each icon, the mouse shows the tooltip, and out of combat a left click casts the buff (highest rank, the kind you cast last, never the group version) or puts a poison from your bags on the bare weapon. They appear 1 second after the buff is gone (3 before; still 3 right after a loading screen).
- Changed: own buffs running out (with the minutes left) and missing conjured water, food, mana gem or healthstone are icons too: 20 seconds on screen, a click renews the buff or conjures the item.
- Changed: ready procs (Clearcasting, Shadow Trance, Missile Barrage, Holy Purpose) are shown as spell icons in the same row, with a green edge and a green call under them ("FREE CAST - NOW"); missing buffs have a yellow edge.
- Added: notice for a new version. Players with isiStatsForever in your guild or group tell each other their version (nothing else) through hidden addon messages; if someone has a newer one, you get a chat line and a short blue notice, once a day. Works between players who have this version or a later one. On by default, "Tell me about new versions" in the settings (part "other").

## 0.15.45 - 2026-12-31

- Added: "Missing class buffs stay on screen" - the reminder for a missing primary buff of your class no longer goes away after 5 seconds, it stays silently until the buff is on: mage armor / Arcane Intellect, Inner Fire / Fortitude, Mark of the Wild, paladin aura / blessing / Righteous Fury, Lightning Shield, weapon imbue, poisons, Aspect of the Hawk, Trueshot Aura, Demon Skin / Armor, Soul Link, and Battle Shout in combat. On by default for everyone; switch it off in the settings (part "warnings") for the old 5 seconds every 3 minutes. Each buff keeps its own switch.
- Changed: the shaman's missing weapon imbue is now also shown before the fight (only in combat when the new setting is off).

## 0.15.44 - 2026-12-30

- Added: the game's "Not enough mana / rage / energy ..." text and your character's voice with it are switched off (also focus, combo points, health and soul shards). On by default for everyone; untick "Mute missing mana / rage messages" in the settings (part "other") to bring them back. Other error messages stay.
- Added: "Fight DPS" - your real damage per second in the current fight (after it: the last one), spells and abilities included, live from Blizzard's damage meter, which must be switched on in the game options. On by default, a row at the end of the attributes. The DPS of the melee and ranged sections stays the calculated weapon DPS and keeps its value from before the fight.
- Changed: 15 more flight routes with shipped times (102 in total), one time corrected.
- Fixed: "Hide in combat" and "Show only in combat" did nothing when a fight started.
- Fixed: flight times flown with Frequent Flier could be stored as normal times when the client does not load its old spell functions.

## 0.15.43 - 2026-12-22

- Changed: screen warnings are red only for danger right now (fishing pole or Cheetah / Pack aspect in combat, no pet or demon in combat, Defensive Stance without a shield, broken gear, unhappy pet, no ammo or soul shards left). What should be fixed is yellow, notes (talent points, profession cap) are blue. Danger comes first.
- Changed: at most four screen warnings at once. The others wait and get their full time when a place is free.
- Fixed: a warning that gets serious (gear almost broken -> broken, pet content -> unhappy, ammo or soul shards used up) shows at once instead of up to 3 minutes later.
- Fixed: "All off" in the settings also switched off the buff and warning rows. Values and warnings now each have their own "Class defaults", "All on" and "All off".
- Changed: the settings page is sorted into six parts (window, warnings, flights, items, other, values) with buttons that jump to them.
- Fixed: screen warnings used the game font until the window had been opened once.
- Changed: tile labels are lighter and easier to read; the dim gray now only means an outdated value.
- Added: more values of the character sheet as rows: haste (melee, ranged with the quiver, spell), expertise (both hands), armor piercing, spell piercing and run speed (swim speed in the tooltip). Off by default; switch them on in the settings (Attributes, Melee, Ranged, Spell). Only expertise is on by default at level 60 for warriors, paladins and rogues, also for existing characters that never changed that row. In combat they are live; run speed, and ranged haste with a quiver, keep the last value from before the fight.

## 0.15.42 - 2026-12-19

- Changed: the druid Thorns reminder has its own switch in the settings (Warnings: "Druid: Thorns missing"), so a druid who keeps Thorns on the tank can turn off only that one. Mark of the Wild stays on its own switch as before.

## 0.15.41 - 2026-12-19

- Fixed: druids got no reminder while Thorns was missing (only Mark of the Wild), and no "runs out in under 5 min" notice for it.

## 0.15.40 - 2026-12-17

- Fixed: `/isistats debug` and the test log (at start, stop and logout) used up the one-time hints unseen: the "train this weapon from your bags" hint never came for those weapons, and the weapon skill text not in that login's fights.
- Fixed: after `/isistats reset` the item level, ammo and loot / destroyed-item settings still used the old settings until a `/reload` (changes there were lost at logout), and flight times measured with Frequent Flier were deleted.
- Fixed: with a section collapsed, its summary could raise an error in combat when a value in it was hidden by the game.
- Fixed: a missing self buff that came back soon after it had been paused by a fight (and cast meanwhile) did not show a new card.
- Fixed: a proc card (e.g. Clearcasting) could show while the game had not loaded the spell's costs yet.

## 0.15.39 - 2026-12-15

- Fixed: a missing self buff ("Missing: Ice Armor") and the "running out" notice came back with a fresh card (and the sound, if on) after every fight. A fight now only pauses them: afterwards they keep their old timing and come back every 3 minutes as before.
- Fixed: a reagent whose name the game had not loaded yet (e.g. Rune of Portals at 0) showed as "#17032" and its name in turn, and the changing text brought the reagent notice back every 5 seconds. Names once read are kept, and the notice waits for the name.
- Fixed: casting a self buff on yourself by name (the game names you "Name Realm") was not seen as a self cast, so a buff that blocks it could not be learned.

## 0.15.38 - 2026-12-15

- Changed: more measured flight times shipped with the addon (new routes and a few corrected seconds).
- Fixed: while the test log was on (`/isistats log on`), every fight start, fight end and zone change caused a short stutter (about 30 ms): the log looked up the names of all game functions that had returned hidden values. It now writes only their number there; the names stay in the full dump at start, stop and logout.

- Changed: in combat the greyed-out DPS row (melee and ranged) now says in its tooltip that it is the value from before the fight while damage and speed above it are live and already hold the buffs of the fight. Its description stays in the tooltip.

- Added: a test log for bug reports. `/isistats log on`, then just play: the addon writes what its features read and decide (warnings, procs, mana regeneration, target info, destroyed items, flights, bag numbers, events, own errors) into its SavedVariables file at the next /reload or logout. That save also switches it off, so a forgotten log never keeps running; the next login says so once. `/isistats log mark <text>` sets a note at the current spot, `/isistats log off` ends it earlier, `/isistats log clear` empties it. Off by default. Keeps the newest 20,000 lines.

- Added: the screen warnings (bag space, talent points, buffs, low health / mana ...) can be moved: "Move screen warnings" in the settings or `/isistats alerts` shows a blue sample card, drag it to a new place, right click when done. "Reset warning position" or `/isistats alerts reset` puts them back on top of the raid warnings. (Request from the CurseForge comments.)

## 0.15.36 - 2026-12-15

- Added: casters (shaman, druid, priest, mage, warlock) get a fourth tile at the top with the mana regeneration right now ("Mana/5s", yellow for 5 seconds after a spell that cost mana). With four tiles the values use a smaller font so nothing is cut off (e.g. "13.21%"), and "Spell Damage" is shortened to "Spell Dmg" on its tile. Applies to everyone who never changed the tiles.

- Changed: "Mana per 5s" now shows the regeneration as it runs right now: for 5 seconds after one of your spells that cost mana the lower rate while casting (yellow, the tooltip counts the seconds down), then the full rate again. It also stays in combat now, with the rates from before the fight (the game hides them in combat).

## 0.15.35 - 2026-12-14

- Changed: the "Finished quests" row is now called "XP in store" ("Gold in store" at level 60), and its tooltip explains that these are quests you have finished but not turned in yet.

## 0.15.34 - 2026-12-14

- Added: every bag and the backpack in the bag bar show their own free slots at the top (like the ammo room on the quiver), red when the bag is full. On by default, own switch in the settings ("Free slots on the bags").
- Added: at level 60 the same spot shows the gold all finished quests in your quest log give when you turn them in ("Finished quests (2) +1g 75s 50c"). On by default, own switch in the settings.
- Added: a new row right under "To level xx (estimated)": "Finished quests (3) +4.2k" = the XP all finished quests in your quest log give when you turn them in, as the quest log shows it. Green when it is enough for the next level; the tooltip names the share of the level. On by default, switchable in the settings.

## 0.15.33 - 2026-12-14

- Added: the "i" target info now also works with yourself in the target: talents per tree, item level, achievement points, professions, gold and statistics from your own data, at once and without a request to the server.

## 0.15.32 - 2026-12-14

- Changed: with the legacy talent Reagent Economy the reagent warning stays silent: it makes every reagent bought from vendors free. Only Blinding Powder (rogue, Blind) still counts, it is made, not bought.
- Changed: mages who know a portal (level 40) no longer get the reagent warning for Runes of Teleportation, only for Runes of Portals: from then on you open portals instead of teleporting alone.

## 0.15.31 - 2026-12-13

- Added: warlocks get a warning in combat when their demon is missing or dead, like the hunter pet warning. Not after Demonic Sacrifice: the game hides that buff in combat, so the state from before the fight counts.
- Added: warlocks with the Soul Link talent get a reminder out of combat while their demon is out and Soul Link is not on.
- Added: warlocks get a reminder out of combat while Demon Skin or Demon Armor is missing, and the "runs out in under 5 min" notice for it.
- Added: a short yellow notice without a sound when one of your own buffs has less than 5 minutes left ("Runs out in under 5 min: Arcane Intellect"), so you can renew it in time. All classes with self buffs (armors, Arcane Intellect, Fortitude, Inner Fire, Mark of the Wild, Thorns, Lightning Shield, ...). Once per buff, again when another one joins; never for buffs that last 5 minutes or less or have no end. On by default, switchable with the other warnings.
- Added: mages and warlocks get a short notice when they are short of something they can conjure: mages under 5 water or food, or no mana gem; warlocks no healthstone ("Conjure: no water, low on food"). Every rank counts, also the healthstones of Improved Healthstone. Only for what the character has learned to conjure. Again only when another one runs out or gets low. On by default, switchable with the other warnings.
- Added: 23 more shipped flight times (78 routes now), one updated.
- Changed: Aspect of the Wild now counts as fine for the hunter's Aspect of the Hawk reminder, like Aspect of the Monkey.
- Fixed: hunters with the Lone Wolf talent no longer get the "no pet" warning in combat; they play without a pet on purpose.
- Changed: your own measured flight time now always comes first. Before, a time you flew with Frequent Flier lost against a shipped time when you asked without the perk.

## 0.15.30 - 2026-12-12

- Added: hunters see on their quiver or ammo pouch in the bag bar how much ammo still fits in, e.g. "-1124": buy that many arrows or bullets to fill it. Partly filled stacks count, the number is hidden while the bag is full. On by default, switchable in the settings ("Ammo room on the quiver").

## 0.15.29 - 2026-12-11

- Added: target info. An "i" button in the title bar, left of the close button: with another player in your target, standing close and out of combat, hovering it shows "Please wait, loading target information" and then their level, race, class, guild and rank, talent points per tree, item level, professions with their highest skill, the most gold they ever owned and the gold they acquired, and statistics such as creatures killed, quests, deaths, dungeons, honorable kills, duels, epic items, mounts and achievement points. The game never sends another player's current gold or profession list, so these are the highest values ever reached. For an NPC in your target it shows level, elite / rare / boss, creature type and family, reaction, its defense, how many levels it is above you, whether it belongs to one of your quests and whether someone else already attacked it. Locked in combat.

## 0.15.28 - 2026-12-10

- Added: warlocks see a green text at the top of the screen, without a sound, while Shadow Trance from Nightfall is on ("Shadow Trance - next Shadow Bolt is instant"). It goes away once the proc is used or runs out. When the game hides the aura in combat, Shadow Bolt's cast time of 0 tells instead. On by default, switchable with the other warnings.
- Added: the same green text for the other procs that make your next spell free or faster: Clearcasting for mages (Arcane Concentration), shamans (Elemental Focus) and druids (Omen of Clarity), Missile Barrage for mages and Holy Purpose for priests (Searing Light: next Holy Nova costs no mana). In combat, where the game hides these buffs, the spell's mana cost of 0 tells instead.

## 0.15.27 - 2026-12-09

- Added: hunters get a calm blue hint for 5 seconds, without a sound, when Aspect of the Cheetah or the Pack goes on out of combat ("Aspect of the Cheetah is on - hits daze you"). In combat the red warning stays as before.
- Added: hunters get a reminder while Aspect of the Hawk is not on, once they have learned it; not while Aspect of the Monkey is on.
- Added: hunters get a reminder out of combat while Trueshot Aura is missing, once they have learned it (all ranks, also the Forever talent rank). On by default, switchable with the other warnings.

## 0.15.26 - 2026-12-09

- Changed: the low health and mana warning no longer rises again every 10 seconds. It rises once, then stays at the top bobbing gently while the value is at 30% or less, and fades out once you recover. At 10% or less it blinks as well. When the game hides the values in combat, it now follows them right away instead of up to 10 seconds late.

## 0.15.25 - 2026-12-09

- Fixed: at 10% mana or less (or health) the low warning could show twice: a line rose, faded at the top and came back blinking there, and every 10 seconds another one climbed into it. Now the rising line and the one that stays blinking never show at the same time.

## 0.15.24 - 2026-12-08

- Added: `/isistats debug` also shows the state of the low health and mana warning (values, last decision, frames).

- Changed: the low health and mana warning now looks and moves like the combat start / end text (rises and fades), and comes for each on its own: "Low health!", "Low mana!" or, with both at 30% or less, "Low health and mana!". Characters without mana get the health one. At 10% or less (for both: both at 10%) the line stops at the top of its climb and stays there blinking until you recover. It sits up near the other on-screen warnings, just below them.

- Changed: the stops on the flight bar are now round waypoints on the bar's lower edge, like on a route map, instead of a line through the text: a light hollow dot while the stop is ahead, filled in the bar's blue once it is reached.

## 0.15.23 - 2026-12-08

- Added: the quest window shows the quest's level in front of its title, e.g. "[25] The Lost Letter", already before you accept it (also on the turn-in page and for a quest offered right after turning one in; the quest log stays as it is). On by default, switchable in the settings.

- Added: flight times know the Frequent Flier perk (flights 20% faster). Times flown with it are saved apart from the others, and each character gets the times of its own state first. A time flown only in the other state is converted by the 20% and shown with "~". Shipped times count as flown without the perk.
- Added: the flight bar shows a thin mark for every stop on the way; its tooltip lists the stops with the time after take-off at which each is reached.
- Changed: a /reload during a flight no longer loses it: the bar comes back and the flight is still measured as a whole.

- Changed: the buff reminders at the top of the window (Well-Rested, Might of Stormwind) each take a full line with the name on the left and the time on the right, so the times line up. Their times always show hours and minutes ("1h 05min", "0h 16min"), also in their tooltips.

- Changed: the low reagents warning no longer comes back every few minutes. It shows for 5 seconds when a reagent gets low, again only when one runs out ("none left") or another one gets low, and after restocking only once it is low again. Using one reagent no longer counts as a change.

- Added: a short yellow hint "Remove it yourself now: Curse" (4 seconds, also in combat) when you carry a debuff you can remove with a spell you have learned (Mage, Priest, Druid, Paladin and Shaman spells, Dwarf Stoneform, Orc Shatter Curse), with its type; types you cannot remove yet are left out. Once until all such debuffs are gone, again when the type changes. On by default, switchable with the other warnings.

- Changed: the low health and mana warning now comes at 30% health and 30% mana or less (was below 20% health and 10% mana).

## 0.15.22 - 2026-12-07

- Changed: the profession hint (a profession at its rank's maximum) shows again for 10 seconds every time you enter Stormwind, Ironforge or Darnassus, in any client language.

## 0.15.21 - 2026-12-07

- Changed: screen warnings look calmer and cleaner: a dark rounded card with a soft shadow, a faint tint and a thin outline in the warning's color, a small colored dot instead of the stripe, the text in white in the window font, and a thin line at the bottom that runs down while the warning is shown. Warnings fade in sliding up a little, fade out, and glide into place when another one goes.
- Changed: the combat start / end banner uses the window font with a soft shadow instead of a thick outline, a lighter color, and two thin lines that open out to the sides.
- Added: below 20% health and 10% mana at the same time, "Low health and mana!" pulses twice softly as a card in the middle of the screen, at most once every 10 seconds (again while it lasts). Only for characters with mana; on by default, switchable in the settings. In combat the game may hide health and mana from addons; then the text can come up to 10 seconds late.

## 0.15.20 - 2026-12-06

- Changed: the key value cards (e.g. main stat, spell damage, spell crit) have a light blue tint and stay visible as cards when the window background opacity is turned down.

## 0.15.19 - 2026-12-06

- Changed: colors follow the window palette everywhere: the main hand / off hand "/" in damage and speed, the loot, destroyed and flight time lines in tooltips, and the settings page.

- Changed: key and mouse hints in tooltips (title bar, resize grip, flight bar) use one line per hint, with the keys in the accent color.

## 0.15.18 - 2026-12-06

- Changed: the "learn the next rank" hint for professions no longer stays on screen. It shows for 10 seconds once per session (not again after fights), and again when you open the window of a profession that is at its rank's maximum.

## 0.15.17 - 2026-12-06

- Fixed: the damage meter was cleared the moment someone accepted your invite (or even when nobody came): the 6 seconds started with the invite. They now start once a second member is in the group, and going back to one member cancels.
- Changed: Well-Rested (row and warnings) only shows while the sleeping bag is in your bags or the buff is on: without the bag you cannot get it.
- Changed: short groups only to change the layer no longer clear the damage meter. It is now cleared at the first fight in a new group, or once the group has lasted 60 seconds (was 6).
- Added: a chat line when you destroy an item ("Destroyed: [item] x5", only for you) and a "Last destroyed" line in that item's tooltip. Chat line on its own switch (on by default); the tooltip line follows the loot time switch.

## 0.15.16 - 2026-12-05

- Fixed: Arcane Intellect, Power Word: Fortitude and Mark of the Wild were reported missing while a camp bonus that excludes them was on (Incense Candle, First Aid Kit, Enchanted Lute in "Camp Benefits").
- Added: the Spell Hit tooltip lists talents that only add hit for one school (Shadow Focus and Holy Precision for priests, Divine Precision for paladins) with the hit chance for that school. The game's spell hit value leaves them out; general hit talents (Precision, Surefooted, Suppression and the like) were already in it.
- Changed: the Might of Stormwind row (and its warning) only shows once the character has been in Stormwind City, or while the buff is on. Before that it said "missing" for a buff the character could not get yet.
- Fixed: the self buff warnings (e.g. Arcane Intellect, Power Word: Fortitude) said a buff was missing while another buff kept it out and the game answered "A more powerful spell is already active". Scrolls of Intellect and Stamina now count as the buff, and any other blocker is learned from that error message when you cast the buff on yourself (for every class). `/isistats debug` lists the learned blockers; `/isistats reset` clears them.

## 0.15.15 - 2026-12-05

- Changed: more shipped flight times (55 Alliance routes, 9 new), measured in game.

## 0.15.14 - 2026-12-05

- Removed: the quest item check (hint and tooltip line for quest items of completed quests). Its saved data is cleared on login.

## 0.15.13 - 2026-12-02

- Changed: more shipped flight times (46 Alliance routes, 12 new), measured in game.

## 0.15.12 - 2026-12-01

- Fixed: the "Defensive Stance without a shield" warning still came in Battle Stance with some talent builds. The stance is now read from the game's form ID (or the stance's own aura) instead of the stance bar. `/isistats debug` lists what the game reports about the stance.

## 0.15.11 - 2026-12-01

- Fixed: warriors got "Defensive Stance without a shield" in Battle Stance when the stance bar was ordered differently (e.g. after switching the talent build). The active stance is now read from the bar slot the game marks as active.

## 0.15.10 - 2026-11-30

- Changed: more shipped flight times (34 Alliance routes, 10 new, 1 updated), measured in game.

## 0.15.9 - 2026-11-30

- Added: loot time in the tooltip. Quest items and gear (weapons, armor) you loot get one grey line: when and where you looted them ("Looted: today 14:32 · Westfall"). Not for consumables or trade goods; only items looted from now on. Switchable in the settings.
- Fixed: a short freeze (up to about 0.4 s) from the quest item check, which read all bags and the whole quest log on every quest log or bag update; it now checks again only after a change, at most every 2 seconds and never in combat.

## 0.15.8 - 2026-11-30

- Changed: more shipped flight times (24 Alliance routes, 3 new, 1 updated), measured in game.

## 0.15.7 - 2026-11-29

- Changed: the gathering tracking warning now stays on screen, without sound, until Find Herbs / Find Minerals is on again (e.g. after a death, which takes the tracking away); not while dead or a ghost.
- Fixed: the gathering tracking warning could stay away after switching Find Herbs / Find Minerals off; it now also reacts to the game's tracking setting and checks again every 30 seconds.
- Changed: the session row "Gold" is now called "Gold this session" (total won or spent since the login), and both gold rows say in their tooltip how they differ: the per-hour value is an average and drops while you earn little.
- Fixed: after a /reload, "kills to the next level" and the time to a weapon skill's maximum started from scratch; they are now saved with the session like gold, XP and kills.

## 0.15.6 - 2026-11-29

- Added: quest item check, built to never point at an item you still need. An item in your bags is only reported once the game confirms its quest is completed: the quest it starts, or every quest it was seen with in your log. Items of abandoned or repeatable quests, and items never seen with a quest, are left alone. A short silent yellow hint names each item once; its tooltip says which quest was completed. Switchable. No guarantee: we take no responsibility for items you delete, destroy or sell - it is only a hint.
- Added: every setting has a mouse-over help that says what it does, and every row, pill and tile in the window has a tooltip.
- Fixed: long setting names were cut off; they are shorter now and wrap to a second line instead of being cut.
- Changed: the combat start / end text now visibly floats upwards while it fades (starts a bit lower, rises 150 px, fast at first, then slower).
- Changed: more shipped flight times (21 Alliance routes, 10 new, 1 updated), measured in game.

## 0.15.5 - 2026-11-29

- Added: a Resurrection Sickness warning. While the debuff is on (10 minutes after the spirit healer), a yellow text stays at the top of the screen without a sound until it runs out; switchable in the settings.
- Changed: the damage meter is only cleared once the group has lasted 6 seconds, so someone joining and leaving right away no longer wipes it.

## 0.15.4 - 2026-11-28

- Changed: in combat, melee and ranged damage and attack speed are shown live instead of greyed out, so haste, damage and attack power buffs of the fight (Slice and Dice, Flurry, Rapid Fire, Death Wish, Blessing of Might, druid forms, trinkets...) count in.
- Changed: in combat, attack power is shown live too, once it was checked out of combat that the game's single value matches the character sheet's sum; otherwise greyed out as before. DPS stays the value from before the fight (plus Battle Shout).

## 0.15.3 - 2026-11-28

- Fixed: in combat the melee attack power, damage and DPS (greyed out, from before the fight) now count in a Battle Shout cast or run out during the fight; the tooltip says how much attack power was added.

## 0.15.2 - 2026-11-28

- Changed: the warning sound of the screen warnings is off by default and was switched off once for everyone; "Warning sound with screen warnings" in the settings turns it back on.

## 0.15.1 - 2026-11-28

- Changed: screen warnings no longer stay up. Each one shows for 5 seconds with the warning sound, then goes away, and comes back for 5 seconds every 3 minutes while its cause lasts (e.g. Well-Rested missing, gathering tracking off, class and gear warnings). The fishing pole warning comes once per fight with one sound instead of a sound every 2 seconds.

## 0.15.0 - 2026-11-28

- Changed: "Weapon skill can rise" comes once per weapon skill and login (also across a /reload), in the first fight, instead of at every pull; another weapon is named once more.
- Added: the grip in the bottom-right corner now sets the window's height; a list longer than the window scrolls with the mouse wheel (thin bar on the right), and dragging down to the end of the list fits the window to its content again. Shift + drag scales the whole window as before.
- Fixed: texts that were cut off with "..." fit their row again: two-handed weapon skills show as "2H Swords / 2H Maces / 2H Axes" (German "2H-Schwerter / 2H-Streitkolben / 2H-Äxte"; the full name stays in the tooltip), the combined armor row reads "Armor · Reduction", the German target row without a target reads "Gegner gleicher Stufe", and a tile label too wide for its tile (German "Zauberschaden") uses a slightly smaller font.
- Changed: at level 60 durability, item level and resistances are on by default, and melee classes see the miss chance vs. a raid boss (rows you never touched follow the level). The session drops XP and "kills with XP", which stay at 0 there; the defense tooltip adds the values vs. a raid boss (attack skill 315).
- Changed: new window look. Buffs and warnings are small colored pills at the top, then the level bar, then key values as tiles (main stat, attack power or spell damage, DPS or spell crit by class). Section headers have a chevron, a small icon and a hairline instead of a filled band; a collapsed section shows its first values in the header. Progress bars are thicker and colored by state (yellow below the maximum, green at it). The equipped weapon has a dot before its name, the value vs. your target sits in a small pill. The class name and level badge in the title bar are in the class color.
- Changed: values sorted by what belongs together: attributes, melee / ranged / spell, weapon skills, defense (now with the defense skill and the resistances), gear, session (now with XP per hour, kills to the next level and the hearthstone).
- Added: related values share a row (Damage · Speed, Crit · Hit, Armor · Reduction, Dodge · Parry, Block · Block value), resistances in one colored row; switchable.
- Added: settings for tiles, combined rows, class color, taller rows and the font.
- Added: the window uses Roboto (SIL Open Font License, `media/fonts`), all digits the same width so numbers line up; switchable back to the game font.
- Changed: crit and hit are on by default for every class (melee, ranged or spell). This changes the rows for everyone who never touched them.
- Changed: section headers are on, gear and session start collapsed - once for every install, also where the headers were switched off.
- Changed: screen warnings sit on a dark rounded card with a colored stripe.

## 0.14.0 - 2026-11-28

- Added: `/isistats perf` shows the addon's CPU share of the game (as Blizzard's addon list computes it), its share of all addons and its memory.
- Changed: several aura changes in one frame make one buff and warning check (raids); weapon skills are read once per refresh instead of twice.
- Changed: less work per refresh: in a fight the window refreshes at most twice a second, rows are only laid out again when their place changes, item levels are kept per item, the flight bar builds its time text once a second, and level changes of other units no longer refresh the window.
- Added: flight times measured in game ship with the addon (11 Alliance routes so far); a route you never flew yourself uses them, your own measurement always wins.
- Added: item levels, each with its own option in the settings: a line in item tooltips (only when the game does not show one), a number on the character window's slots and on the bag slots (on by default), and an "Item level" row in the gear section with the lowest item in its tooltip (off by default).

## 0.13.1 - 2026-11-28

- Changed: the hint for a weapon to train in the bags names each weapon only once per character, also not again after a reload or a new login.

## 0.13.0 - 2026-11-28

- Added: gear section with the durability of all equipped items, the weakest one in the tooltip (off by default).
- Added: chat line on a level-up with what the level gave (attributes, health, mana), as the game reports it.
- Added: out of combat a short yellow hint when the equipped weapons are (nearly) at their maximum and a weapon in the bags can still rise (5 s, each weapon only once per session, not again after a fight).
- Added: session row "Deaths" with the repair costs since the login in its tooltip; the session XP tooltip splits kills from quests and the rest.
- Added: `/isistats flights` shows how many flights were measured and the time flown.

## 0.12.2 - 2026-11-27

- Changed: the flight bar shows only the destination without its zone (smaller font if it still does not fit); the whole route is in its tooltip.
- Changed: the weapon skill text in combat only comes when the skill is more than 10 points below its maximum.
- Fixed: singular texts for 1 free bag slot, 1 unspent talent point and 1 saved flight time; German level texts say "Stufe" like the game.
- Changed: the bag warning shows for 5 seconds only, and again when the count changes (2 free, 1 free, full).

## 0.12.1 - 2026-11-27

- Changed: the weapon skill text in combat (skill below its maximum) shows only for 5 seconds, once per fight.
- Fixed: the flight bar and flight times never started: the game reports the character on the taxi only a moment after take-off. Take-off and landing are now checked a few times per second; a click on a flight point also counts when another addon replaces the game's taxi function.
- Added: warning when a profession is at its rank's maximum (75, 150, 225) and you are high enough for the next rank at the trainer.
- Added: weapon skill tooltip with the time to the maximum at the pace of your recent skill-ups.
- Added: session row "Gold per hour" (from 10 minutes on, off by default).
- Added: travel section with the hearthstone's cooldown and where it is bound (off by default).
- Added: repair costs as a chat line at a vendor (on by default) and automatic repair (off by default).
- Added: the time of every finished level is kept (chat line on the level-up); `/isistats levels` lists them.

## 0.12.0 - 2026-11-27

- Added: warning when your bags are almost full (2 free slots or less, profession bags not counted) and when they are full.
- Added: warning while talent points are unspent (out of combat).
- Added: in combat, a yellow text without sound while an equipped weapon's skill is below its maximum (the skill can still rise).
- Added: XP section rows "XP per hour" (from your recent active play) and "Kills to level X" (from the XP of your recent kills; quest XP is left out). Off by default.
- Added: session section (off by default): time, XP, gold won or spent and kills with XP since the login, kept across /reload; `/isistats session reset` starts again.
- Added: "Landing" in the middle of the screen 5 seconds before a known or estimated arrival (own switch, on by default).
- Added: `/isistats flights` also lists the routes from the last flight master you visited that you have never flown.
- Added: flight times. Every whole flight you take is measured and saved account-wide per faction. An early landing, a summon, a battleground or dungeon finder port, a loading screen or a /reload on the way drops the measurement. When you take a flight whose time is known, the chat says how long it takes; `/isistats flights` lists the saved times, `/isistats flights clear` deletes them. On by default, switchable in the settings.
- Added: flight times on the flight map. The tooltip of every flight point shows the saved time, an estimate with "~" when the route is made of stretches whose times are all saved (the sum of them, never saved as a measured time), or "unknown".
- Added: flight bar. While you are on a flight, a bar shows start -> destination: it fills as the flight goes on with the time still to go ("~" for an estimate), or, for an unknown time, counts up from take-off. Shift + drag moves it, Ctrl + click closes it for this flight. On by default; the bar for unknown times has its own switch in the settings.
- Added: combat start and combat end show as a big text in the middle of the screen that rises while it fades in and out (red "Combat started", green "Combat over"). On by default, switchable in the settings.
- Fixed: API audit against the Forever client source (1.60.1.70938). The chat window count now comes from the client constant `Constants.ChatFrameConstants.MaxChatWindows`; `NUM_CHAT_WINDOWS` only exists as a deprecation shim, and the hard-coded 10 is gone. The window subtitle and the class defaults no longer use a class or level value that could be secret without checking it first.

## 0.11.2 - 2026-11-24

- Fixed: the hunter pet mood warning showed while the pet was dismissed (or dead). It now only checks a pet that is out.

## 0.11.1 - 2026-11-23

- Changed: the percentage behind a weapon skill (attacks that do not hit fully) is colored by the skill effect against the target, like the hit line in its tooltip: red when your skill is below the target's defense, green when above, white when equal. Before, it only turned yellow from 30% and red from 50%.

## 0.11.0 - 2026-11-23

- New: class and gear warnings. A red text stays in the middle of the screen while the cause lasts, with a sound once when it appears, like the missing Well-Rested warning. All are on by default for every class; each has its own switch in the settings (Warnings), where only your class's warnings are listed.
  - Warlock: 5 soul shards or fewer in the bags (once you know a spell that uses them).
  - Hunter: 200 ammo or less (with a bow, gun or crossbow); Aspect of the Cheetah or the Pack on in combat; pet only content or unhappy; no pet or a dead pet in combat.
  - Warrior: Battle Shout missing in combat; Defensive Stance without a shield.
  - Rogue: no poison on a weapon. Shaman: no weapon imbue in combat.
  - Out of combat, missing self buffs: Mage armor and Arcane Intellect; Priest Inner Fire and Fortitude; Druid Mark of the Wild; Paladin aura and blessing; Shaman Lightning Shield. Paladin with a shield: Righteous Fury missing.
  - Reagents at 5 or fewer, for the highest rank you know: Flash and Blinding Powder, teleport and portal runes, Arcane Powder, candles, Rebirth seeds and Gift of the Wild herbs, Symbol of Kings, Ankh.
  - Everyone: gear almost broken or broken (the same state as the game's armor figure).
- New: Blizzard's damage meter is cleared once each time you join a group (one line in the chat says so). A /reload or login inside a group keeps the numbers. On by default, switch: Options -> AddOns -> isiStatsForever -> "Clear the damage meter when joining a group".
- The window shows the addon version at the bottom left.

## 0.10.0 - 2026-11-22

- New: buff warnings in the middle of the screen. Well-Rested (below level 60): a message with sound 15 minutes before it runs out, and a text that stays while it is missing, like the tracking warning. Might of Stormwind: a message with sound 5 minutes before it runs out. The messages before the end come once and stay 10 seconds. The warnings are on by default; each has its own switch in the settings (Options -> AddOns -> isiStatsForever -> Buffs).
- The Well-Rested row turns yellow in the last 15 minutes (was 5).

## 0.9.0 - 2026-11-22

- New: buff reminder at the very top of the window for Well-Rested (sleeping bag: stacks out of 3 and time left; hidden from level 60, it only gives XP) and Might of Stormwind (world buff, Alliance: time left). Red when missing, yellow with fewer stacks or in the last 5 minutes. Each can be switched off in the settings. In combat a buff the game hides keeps its last readable state, greyed out, with the time counting on.
- New: gathering tracking warning. With herbalism or mining learned, a text stays in the middle of the screen while neither Find Herbs nor Find Minerals is on (one is enough with both professions) and goes away as soon as one is switched on. A warning sound plays once when it appears. Switchable in the settings.
- Fishing pole warning: the text now stays in the middle of the screen from combat start until the pole is taken off (before, it was only small red error text that faded out, as the raid warning function it used is missing on this client). The sound now comes every 2 seconds for as long as you are in combat with the pole (before: 5 times), also when the pole is equipped during a fight.

## 0.8.0 - 2026-11-22

The percentage behind your weapon skills has a new meaning: where it showed e.g. -0.72% it can now show 63%. Your character did not get worse - the old number was only the penalty from missing skill, the new one is how many attacks really don't hit fully.

- **Real hit value**: the percentage behind each weapon skill now is the share of auto attacks that don't hit fully against your target - no damage (missed, dodged, parried) plus only glancing; ranged: missed. Calculated from the game's own values with weapon skill, hit, expertise and dual wielding, also in combat. The small +/- from skill alone moved into the tooltip, next to the split.
- Fixed: miss vs. boss was too low (now 8% / 27% dual wielding at maximum skill, as in the game's tooltip).
- Fixed: hit includes the hit rating bonus, and the off hand uses its own value.
- Fixed: ranged hit showed the melee value.
- Fixed: fist weapons use the unarmed skill, like the game.
- Fixed: glancing blows come from the game's own functions and are also shown against targets of your level and below.

## 0.7.3 - 2026-11-21

- Estimated time to the next level: now calculated from your XP rate in the last 30 minutes of active play instead of the average over the whole level. Breaks without XP count as 5 minutes at most, so after a few idle hours the estimate matches your pace a few kills into farming. While you gain no XP, the last rate stays. The rate is kept per character across level-ups and relogs; until there is enough data (3 XP gains, 5 minutes of active play) the level average is used as before. The tooltip says which one is shown.

## 0.7.2 - 2026-11-20

- Internal audit.

## 0.7.1 - 2026-11-19

- Error log: errors of other addons (e.g. taint from another addon in Blizzard's status bars) are no longer logged as isiStatsForever errors; the log's own error handler in the stack made every error look like ours.
- Fishing pole warning: the raid warning at combat start now comes 5 times, 1 second apart, so it stays on screen longer; it stops as soon as the pole is taken off.

## 0.7.0 - 2026-11-18

### Chat history, fishing pole warning, first start

- Fresh install: the window is now its own free window and open from the start (before, it was docked to the character frame and only showed with that open, so new players saw nothing). Docking to the character frame is a choice in the settings. Existing settings stay as they are.
- Chat history: Up / Down in the chat input step through the lines you sent, slash commands like `/console` included (no Alt needed) to send them again or edit them first; the last 100 lines are kept across /reload and restarts. Switchable in the settings, `/isistats chat clear` empties it.
- Fishing pole warning: while a fishing pole is equipped, a red "Fishing pole equipped" row sits at the very top of the window; when combat starts with it in hand there is a raid warning with sound (also with the window closed). Both on by default and switchable in the settings.

## 0.6.0 - 2026-11-17

### Leveling

- New at the very top: XP still needed for the next level in thousands ("XP to level 42   12.4k") with a progress bar; tooltip with exact XP and rested XP. Hidden at the maximum level, on by default.
- Below it: played time on this level and the estimated time to the next level (from your XP rate on this level; "-" until there is enough data). Both on by default and switchable in the settings.
- The game's played-time query at login no longer prints a chat line.

## 0.5.0 - 2026-11-17

### Renamed

- The addon is now **isiStatsForever** (addon folder, title, settings page, release zip, GitHub repo). The slash commands `/isistats` and `/istats` stay; updating from isiStats needs the new folder (the old `isiStats` folder can be deleted).

### Weapon skills and defense

- Skill rows in fixed columns: +/- vs. target, bonus, current / max at the right edge - the numbers line up exactly.
- A thin progress bar under each skill shows current / max like the game's skill panel.
- Tooltips show the distance to the maximum and, for equipped weapons below the cap, that the skill rises by fighting with them.
- Defense moved below the weapon skills and is shown like them as current / max; the defense section keeps the values derived from it.
- New setting "Show the target row without a target" (on by default).

### Defaults and window

- Weapon damage is on by default: melee damage for warrior, paladin and rogue, ranged damage for hunter (casters already had spell damage). Characters keep values they switched themselves.
- Without section headers there are no gaps between the sections; the rows form one continuous list.
- New settings: "Hide in combat" / "Show only in combat" and "Lock position and size" (also `/isistats lock` / `unlock`).

### Maintenance

- Saved settings of removed rows are cleaned up on login.
- `/isistats debug` lists the raw game values of every weapon skill and defense and keeps the output in the saved variables (`lastDebug`) for bug reports.
- Development: Data.lua split into Util, Skills, Catalog, Data and CombatCache; StyLua check in the GitHub CI.

## 0.4.1 - 2026-11-17

- No change in the addon itself; isiStats needs no other addon (all values come straight from the game).
- Development: the class matrix now equips every weapon type each class can use in WoW Forever (Classic Era weapon rules; 64 combinations) and checks the shown skill, its vs.-target value and glancing only for melee.

## 0.4.0 - 2026-11-17

### Weapon skills vs. your target

- Every weapon skill row shows its hit/crit modifier against the current target (defense = level x 5, 0.04% per point, as in the game's skill panel); the row above the list names the target. Tooltip: hit, crit and glancing blows (melee only). Without a hostile target it compares against an enemy of your level.
- A target of level ?? (not a world boss) shows "defense unknown" - nothing is guessed.
- Miss chance vs. boss now uses the game panel's 0.04% per skill point.
- Melee and ranged: the separate weapon skill rows (main hand, off hand, ranged) are gone; the skills are listed under weapon skills.

### Combat

- Values the game hides from addons in combat are still shown live where they come straight from the game (attributes, health, crit, hit, dodge, parry, block, armor, resistances, spell values). Values that need calculating (attack power total, DPS, armor reduction, vs.-target modifiers) keep their last value from before the fight, greyed out with a tooltip note. `/isistats debug` lists which game functions were hidden.

### Window

- Rounded window with a soft drop shadow and hairline ring; the opacity slider also fades shadow and ring.
- Section headers are hidden by default; setting "Show section headers" brings them back (and with them collapsing).
- Values fade in briefly when they change (buff, proc, gear); setting "Fade in values when they change", on by default.
- Slightly wider (270) so skill rows fit the extra value.
- Language follows the WoW Forever client: German on a German client, English on every other client.

### Error log

- isiStats' own Lua errors are kept (also with script errors switched off); `/isistats errors` shows them, `/isistats errors clear` empties the log.

### Fixes

- Without any known weapon skill the target row was overwritten.

### Development

- Project rules (CLAUDE.md, AGENTS.md, docs/RULES.md), pre-commit hook, locale check, load test with asserts for German and English clients, class matrix test for all 9 classes (incl. wand, thrown weapon, hunter bow + melee weapon).

## 0.3.1 - 2026-11-17

- New addon icon in the in-game addon list.
- First release on CurseForge.

## 0.3.0 - 2026-11-17

- Background opacity: slider in the settings and `/isistats alpha <0-100>`; text stays fully readable.
- Resize grip in the bottom-right corner scales the window (0.5x - 2x), the top-left corner stays in place.
- Fix: the window did not load after the resize grip was added.

## 0.2.0 - 2026-11-17

- Settings page (Options -> AddOns -> isiStats): every value can be switched on or off, saved per character.
- Class defaults: main stat, the class's attack value (melee AP, ranged AP or spell damage), defense and the skills of the equipped weapons.
- Buttons for class defaults, all on, all off.

## 0.1.0 - 2026-11-17

- First version: attributes, melee, ranged, spell, defense, weapon skills and resistances.
- Weapon skills and defense via `C_SkillInfo.GetSkillLineInfoByID` (WoW Forever has no classic skill list).
- Window docks to the character frame or floats freely; collapsible sections.
