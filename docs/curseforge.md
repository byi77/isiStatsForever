# CurseForge project page

**Name:** isiStatsForever
**Summary (max 250 chars):** Compact character stats for WoW Forever: weapon skills, defense, melee, ranged and spell values. Every value can be switched on or off; class defaults show what matters.
**Category:** Character Advancement (or: Combat)
**License:** All Rights Reserved
**Source:** https://github.com/byi77/isiStatsForever
**Logo / avatar:** docs/logo.png (400x400)

## Description

**isiStatsForever** shows the numbers the character sheet hides, in one compact window, free or docked to your character frame.

- **Buff reminder**: Well-Rested (with stacks, below level 60, only while the sleeping bag is in your bags) and Might of Stormwind (once you have been in Stormwind City) with time left at the top of the window, red when missing. A screen warning before they run out (15 / 5 minutes), and a brief reminder while Well-Rested is missing.
- **Target info**: hover the "i" in the title bar with another player in your target (nearby, out of combat) to see their talents per tree, item level, professions with their highest skill, most gold ever owned and gold acquired, guild and statistics like kills, quests, deaths, duels and achievement points. For NPCs: level, elite / rare / boss, creature type, reaction, defense, levels above you, quest target and whether someone else already tagged it. Target yourself to see the same for your own character.
- **Fishing pole warning**: red row while a fishing pole is equipped; when combat starts with it, a screen warning, once per fight.
- **Warnings that don't nag**: every screen warning shows for 5 seconds, then goes away, and comes back briefly every 3 minutes while the cause lasts (missing primary buffs of your class as a row of spell icons, out of combat a click casts the buff or applies the poison - switchable, on by default -, gathering tracking off, Resurrection Sickness and procs like Shadow Trance stay on screen silently). At most four at once, danger (red) first; a warning that gets serious shows again at once. Silent by default, a warning sound can be switched on in the settings. Their place can be moved: "Move screen warnings" in the settings or `/isistats alerts`, drag the sample card; the icon row moves on its own with Shift + left mouse button held on an icon.
- **Gathering tracking warning**: a text that stays on screen, without sound, while you have herbalism or mining and Find Herbs / Find Minerals is off (e.g. after a death).
- **New version notice**: players with the addon in your guild or group tell each other their version (nothing else); if yours is older, you get a chat line and a short notice, once a day. Can be switched off.
- **Class and gear warnings**: screen reminders for low soul shards, procs ready (Shadow Trance, Clearcasting, Missile Barrage, Holy Purpose), low ammo, Cheetah / Pack aspect in combat (out of combat a calm hint when it goes on), Aspect of the Hawk not on (fine with the Monkey or the Wild), missing Trueshot Aura, an unhappy or missing pet or demon, Soul Link off, missing Battle Shout, Defensive Stance without a shield, missing poisons, imbues and self buffs (also Demon Skin / Demon Armor), own buffs running out in under 5 minutes (10 minute buffs: 1 minute), low reagents, too little conjured water, food, mana gems or healthstones, broken gear, and a short hint when you carry a debuff you can remove yourself.
- **Flight times**: every whole flight you take is measured and saved on your own install; measured times of many routes ship with the addon, and your own measurement always wins. The flight map tooltip shows the time of each flight point (or a ~ estimate from saved stretches), and during the flight a bar shows start -> destination with the time left (counting up when the time is not known yet), with a mark for every stop on the way. Frequent Flier times are kept apart, and a /reload during a flight keeps the measurement.
- **Loot time**: quest items and gear you loot show in their tooltip when and where you looted them (one grey line, not for consumables).
- **Destroyed items**: a chat line with the item you just destroyed and how many, and "Last destroyed" in its tooltip.
- **More warnings**: almost full bags, unspent talent points, and briefly at the start of a fight a quiet yellow hint when an equipped weapon skill is more than 10 below its maximum.
- **XP per hour, kills to the next level, session values** (time, XP, gold, kills since the login): optional rows.
- **Professions** at their rank's maximum, time to the maximum weapon skill, gold per hour, hearthstone cooldown, repair costs (automatic repair optional), time per level.
- **Statistics per level**: a chart over your levels for time, XP per hour, kills, quests, deaths and gold, with the details of each level, your average, the fastest and the longest one.
- **Item levels** in item tooltips, on the character window and in the bags (each switchable), the average as a row.
- **Ammo room**: your quiver or ammo pouch in the bag bar shows how many arrows or bullets you need to buy to fill it, e.g. -1124.
- **Free bag slots**: every bag and the backpack in the bag bar show how many slots are still free, red when it is full.
- **Gear durability**, level-up gains in the chat, a short hint for a weapon to train in the bags (each weapon only once per character), deaths and repair costs per session, flight statistics.
- **Low health and mana**: at 30% health or mana or less (each on its own, or both) a line rises in the middle of the screen and stays there, bobbing gently, until you recover; at 10% it blinks as well.
- **Combat banner**: a big text in the middle of the screen when combat starts and ends.
- **Damage meter reset**: Blizzard's damage meter starts empty in every group you join, at the first fight or after 60 seconds, so short layer-hop groups keep your numbers.
- **No "Not enough mana / rage"**: the red text and your character's voice when an ability lacks its resource are switched off; other error messages stay. The same for "not ready yet" messages of abilities on cooldown. One click each in the settings brings them back.
- **Chat history**: Up / Down in the chat input step through your sent lines, also after a restart.
- **Leveling**: XP to the next level in thousands, time on this level, the estimated time to the next level and "XP in store", the XP of quests you have finished but not turned in yet (green when turning them in gets you the next level); at level 60 the gold they give instead.
- **Weapon skills** of every learned weapon type as *current / max*. Skills below the cap are yellow, equipped weapons have a dot.
- **Vs. your target**: behind every weapon skill how many of your auto attacks don't hit fully (no damage or only glancing), calculated from the game's own values with your weapon skill, hit and expertise. Hover a skill for the split. Ranged weapons show the miss chance.
- **Defense**: the defense skill as *current / max*, the chance to be missed and crit reduction vs. an attacker of your level, armor reduction vs. your level and level +3, and your resistances in one colored row.
- **Melee**: attack power, damage, speed, DPS, crit, hit, miss chance vs. a boss (level +3).
- **Fight DPS**: your real damage per second in the current or last fight, live from Blizzard's damage meter.
- **More character sheet values** (off by default): haste, expertise, armor piercing, spell piercing, run speed.
- **Ranged** (with a ranged weapon) and **spell** values (for mana users): spell damage per school, healing, spell crit, spell hit (with school talents such as Shadow Focus in the tooltip), mana per 5 as it runs right now (the lower rate for 5 seconds after a spell that cost mana, yellow).
- **In combat** the values stay visible: live where the game allows it (attack power, damage and speed too), otherwise the last value greyed out.

### Your stats, your choice

`/isistats config` or Options → AddOns → isiStatsForever opens the settings window: pages with switches, a search, the skins as pictures and your stats window as a live preview. Switch every single value on or off, saved per character. Out of the box each class sees its main stat, its attack value and damage (melee AP + weapon damage, ranged AP + ranged damage, or spell damage), crit and hit, defense and the skills of the equipped weapons with their value against your target. At level 60 the XP rows step aside and gear, resistances and the miss chance vs. a raid boss and expertise (melee) come in.

### Window

Modern, compact window that floats freely (open from the start) or docks to the character frame - your choice in the settings. Buffs and warnings as colored pills at the top, the level bar, your key values as tiles (main stat, power, DPS or spell crit), then everything that belongs together in one section: attributes, offense, weapon skills, defense, gear and session. Collapsible headers keep a short summary while collapsed, related values share a row (Crit · Hit, Dodge · Parry), and a font with even digits keeps the numbers lined up. Class color in the title bar, window height to drag (longer lists scroll), Shift + drag to scale, adjustable background opacity, taller rows on request; values fade in when they change. Six skins: see-through Glass (default), Frost, Fel, Ember and Arcane with slowly moving light, or plain Graphite. Every part is switchable. English and German.

### Commands

- `/isistats` - show/hide
- `/isistats config` - settings
- `/isistats scale 0.5-2`, `/isistats alpha 0-100`
- `/isistats dock` / `free` / `reset`, `/isistats lock` / `unlock`
- `/isistats alerts` - move the screen warnings (`alerts reset` puts them back)
- `/isistats flights` - saved flight times and routes never flown (`flights clear` deletes them)
- `/isistats session reset` - start the session values again
- `/isistats stats` - statistics per level with a chart
- `/isistats levels` - time per level
- `/isistats errors` - error log for bug reports
- `/isistats log on` / `off` - test log for bug reports: just play, the next /reload or logout saves it to the SavedVariables file and switches it off
- `/isistats perf` - CPU share and memory of the addon

Bug reports and ideas: https://github.com/byi77/isiStatsForever/issues
