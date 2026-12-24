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
formatting, formulas - `LevelTime.lua` played time on the level and estimate to the next - `ChatHistory.lua` Up / Down through sent chat lines - `Skills.lua` skill lines and weapon slots - `Tracking.lua` gathering tracking warning - `LootLog.lua` loot time in item tooltips -
`Warnings.lua` class and gear warnings - `Buffs.lua` buff reminder - `Flights.lua` measured flight times - `FlightSeeds.lua` shipped flight times (generated) - `Session.lua` session values and XP per kill - `ItemLevel.lua` item levels (tooltip, slots, bags) - `Ammo.lua` ammo room on the quiver / pouch in the bag bar - `Catalog.lua` value rows and
class defaults - `Data.lua` collects the sections - `CombatCache.lua` last values in combat -
`Widgets.lua` palette, fonts, boxes, alert card - `UI.lua` window - `Alerts.lua` screen warnings, combat banner, low health / mana - `FlightBar.lua` flight bar - `Options.lua` settings page - `Core.lua` saved variables, events, slash commands -
`Vip.lua` hidden VIP helpers - `TargetInfo.lua` target info ("i" in the title bar).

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
- Screen alerts: `UI.SetAlert(key, text or nil)`; the caller keeps the text while the cause lasts.
  They must not nag (user decision 2026-11-28): UI shows each alert for `ALERT_SHOW` 5 s with the
  warning sound, hides it, and brings it back for 5 s with the sound every `ALERT_REPEAT` 180 s while
  it is kept. The sound only plays with `db.alertSound` (default off, settings checkbox; forced off
  once for every install via `db.alertSoundOff`, user decision 2026-11-28) (`UI.GetAlert` still returns the text while hidden). Exception `sticky` (5th
  `UI.SetAlert` argument, `sticky` field in `Warnings.LIST`): stays on screen without any sound while kept,
  no 5 s / 180 s cycle - Resurrection Sickness, aura 15007, and the gathering tracking warning (not while dead
  or a ghost; user requests 2026-11-29). Fishing pole: one warning per fight
  (no sound series any more). Brief ones via the `notice` / `renotice` fields in `Warnings.LIST`
  (skillup 5 s, since 2026-11-28 once per weapon skill and login - it came at every pull -,
  `IsiStatsCharDB.skillupTold` keyed by `session.start`; bags 5 s). The bag weapon hint must never nag: each
  weapon once per character, ever (`IsiStatsCharDB.bagHinted[skill line]`). `RaidNotice_AddMessage` is a deprecation shim that is nil
  unless cvar `loadDeprecationFallbacks` is set. Before using a classic global, check that
  Blizzard's source defines it outside `Blizzard_Deprecated*`.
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
- Quest item check (hint + tooltip line for items of completed quests, 0.15.6) removed again 2026-12-05
  (user request); `IsiStatsCharDB.questItemQuests` / `questItemTold` are cleared on load. Don't rebuild it.
- Loot log (`LootLog.lua`, user request 2026-11-30): one grey tooltip line "Gelootet: heute 14:32 · Zone"
  for quest items (class 12 or `isQuestItem` / `questID` of the loot slot) and gear (class 2 weapon, 4 armor),
  never consumables, trade goods or junk. Source = the loot window as Blizzard's Mainline LootFrame.lua reads it:
  `GetLootSlotLink` / `GetLootSlotInfo` on `LOOT_READY` / `LOOT_OPENED`, kept on `LOOT_SLOT_CLEARED` (taken),
  so bought, mailed or traded items never count. `IsiStatsCharDB.lootLog[itemID] = { t, zone }` (last loot,
  `GetRealZoneText`), newest 500. Switch `db.lootTooltip` (default on, general settings). `num()` takes no
  strings: link IDs via `tonumber`.
- Destroyed items (`LootLog.lua`, user request 2026-12-05): Forever asks before every destroy (Camelot
  `GameEvent.HandleDeleteItemConfirm`: `DELETE_ITEM_CONFIRM` (name, quality, bonding, questWarn, itemGUID) ->
  StaticPopup). There the item is read from the cursor (`GetCursorInfo`, `C_Cursor.GetCursorItem`,
  `C_Item.GetStackCount`). On accept the dialog calls `C_Item.DeleteItem(itemGUID)`, else `DeleteCursorItem()`
  (Mainline GameDialogDefs.lua): both post-hooked; reported only once `C_Item.IsItemGUIDInInventory` (else
  `DoesItemExist` of the slot) says gone, checked at once, on `BAG_UPDATE_DELAYED` and after 0.5 / 2 s (then
  dropped). Chat line: switch `db.destroyChat` (default on); tooltip line "Zuletzt zerstört" under
  `db.lootTooltip`; `IsiStatsCharDB.destroyLog[itemID] = { t, count }`, newest 500. Not checked in game.
- Hidden VIP helper (`Vip.lua`, user request 2026-11-29, like isiBlightfallTracker's DK crosses): red cross
  over Heroic Strike (all 9 warrior ranks, SkillLineAbility skill line 26) on the action bars (Blizzard, BT4,
  ElvUI, Dominos; also through a macro) while a Protection warrior has 70 rage or less. Off by default, only
  `/isistats vip` toggles it (`IsiStatsCharDB.vipHeroicCross`); keep it out of the settings, the slash help,
  README, CHANGELOG and store text. Protection = the tree with skill line 257 holds more points than each other
  tree (`C_Traits.GetGroupDisplayInfoByTreeID` + `GetGroupCurrencyInfo`, as the Camelot talent frame headers).
  Rage is secret in combat: `UnitPowerPercent("player", 1, false, gateCurve)` (0..1 share; `U.gateCurve`: 1 up to 0.70, 0 from
  0.705) goes straight into the cross's `SetAlpha` (takes secrets); never compare it. Not checked in game.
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
- Minimap tracking: `C_Minimap.GetTrackingInfo(i)` (`spellID`, `active`), events
  `MINIMAP_UPDATE_TRACKING` and `CVAR_UPDATE` for `minimapTrackedInfov4` (as Blizzard's tracking button in the
  Mainline Minimap.lua that Forever loads; bug 2026-11-29: no warning after switching off), plus the 30 s ticker
  in Core as a safety net; herbs 2383 / 8387, minerals 2580 / 8388.
- Buff reminder: Well-Rested has `item = 211527` (Cozy Sleeping Bag): row and warnings only with the bag in the
  bags (not the bank) or the buff on; `BAG_UPDATE_DELAYED` re-checks (user request 2026-12-05).
- Buff rows (user request 2026-12-08): a pill with a plain value (the buffs) takes a whole line in `layoutPills`, label
  left, value right; warning pills (value "!") still wrap. Buff times always "%dh %02dmin" (`duration` in Buffs.lua).
- Buff reminder: a new buff is one entry in `Buffs.LIST` (`Buffs.lua`, fields documented there); no
  catalog, locale or option edits. Take every spell ID of the name from the game data.
- Buff warnings (user decision 2026-11-22): `warnMissing` = text kept like the tracking warning (brief, repeats);
  `warnMinutes` = one message before the end (10 s, once per buff run, also across a reload).
- Calm warnings in a fight (test log 2026-12-15: "Fehlt: Eisrüstung" came anew after every pull): `Warnings.Update`
  pauses them instead of clearing (`UI.PauseAlert` keeps text + clock in `UI.alertPaused`; the same text after the fight
  takes the old `alertSince`, no new card or sound; notice state stays). `buffs_expiring` is `calm` (auras hidden in combat).
- Might of Stormwind (user request 2026-12-05): `seenMap = 1453` (Stormwind City, only uiMapID of the city in
  UiMap 1.60.1.71309): row and warnings only once the character was there (`C_Map.GetBestMapForUnit` on login,
  `PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA`, `ZONE_CHANGED`; kept in `IsiStatsCharDB.buffMapsSeen`) or
  while the buff is on. Characters only count from the first visit after this change.
- Auras: `C_UnitAuras.GetPlayerAuraBySpellID` returns **nil for a hidden aura** in combat. Treat nil
  as missing only when `C_Secrets.ShouldSpellAuraBeSecret(id)` is false.
- Class and gear warnings (user request 2026-11-22): one entry in `Warnings.LIST` (`Warnings.lua`,
  fields documented there) plus `WARN_<KEY>_OPT` and its texts in enUS and deDE. Sources: soul shard
  item 6265 is a reagent as in classic (SpellReagents 1.60.1.71037); ammo = slot 0; durability =
  `GetInventoryAlertStatus` (DurabilityFrame); pet = `C_PetInfo.GetPetHappiness` (PetHappiness.lua);
  stance = `GetShapeshiftFormID()` (Defensive Stance = form 18, SpellShapeshiftForm), else aura 71; never the stance bar (bug 2026-12-01, talent build 2: Battle Stance read as Defensive both through the `GetShapeshiftForm` index and through the bar slot marked active; `/isistats debug` prints the stance data); poisons / imbues =
  `C_Item.GetWeaponEnchantInfo` (BuffFrame). Hunter self buff (feedback 2026-12-09): Trueshot Aura, all five
  ranks 1299346 / 1299348 / 19506 / 20905 / 20906 (levels 25-60, 1299346 = talent) as know and aura. Hunter aspects
  (user request 2026-12-09; game data: only Cheetah 5118 and Pack 13159 daze): `aspect` = red in combat (as before),
  `aspect_info` = out of combat a calm `accent` notice 5 s, silent, when one of them goes on; `aspect_hawk` = yellow
  reminder while none of `FINE_ASPECTS` is on (Hawk ranks 13165 / 14318-14322 / 25296, Monkey 13163), only once a
  hawk rank is known; also while Cheetah / Pack is on (user 2026-12-09: "soll immer kommen, aber nicht wenn affe aktiv
  ist"). Aspect of the Falcon 469145 ("Gerfalke") left out: only item
  231891 teaches it and that item has no ItemSparse entry in Forever 1.60.1.71309 (no name / text), so not obtainable
  as far as the data tells. Judge Forever only by its own data and the game, never by Season of Discovery, Classic
  Era or retail knowledge (user 2026-12-09). Self buffs and reagents are tables generated from
  SpellReagents, SpellLevels and SkillLineAbility (class mask). Druid Thorns (feedback 2026-12-19) is its own
  group with its own warning `druid_thorns` (group field `warn`, `selfBuffsCheck(class, warnKey)`; user 2026-12-19:
  own switch for druids who keep Thorns on the tank; ranks 467-9910, auras = every Thorns EffectAura 15). Every warning is on by default for
  every class (user decision 2026-11-22). Auras: same nil-in-combat rule as above.
- Procs (user requests 2026-12-10, `PROCS` + `procWarning` in `Warnings.lua`): proc auras that make the next spell
  free (aura 108 misc 14, -100 %) or instant (misc 10), only what the Forever data (1.60.1.71309) lets a character get:
  `shadow_trance` 17941 (Nightfall 18094; next Shadow Bolt instant, no mana effect - the user remembered "no mana
  cost"), `clearcast_mage` 12536 (Arcane Concentration), `missile_barrage` 400589 (talent 400588 in tree 1112),
  `clearcast_shaman` 16246 (Elemental Focus, tree 1082), `clearcast_druid` 16870 (Omen of Clarity 16864, trainer
  spell), `holy_purpose` 1284536 (Searing Light 14909: next Holy Nova free). Left out: raid set bonuses (no set item
  in ItemSparse), flat cast time cuts (Infusion of Light -1 s), self-cast ones (Presence of Mind, Nature's Swiftness,
  Inner Focus), The Quick and the Dead (out of combat only). Talent trees with TraitSystemID 0 are used too (shaman
  1082 is the only shaman tree). Green, sticky, silent, `delay = 0`. Researched (no pre-test): none of these auras is
  in DB2 `SpellAuraVisibility` (the list of auras kept readable in combat: raid buffs, HoTs, a few specials), so all
  are hidden in combat; then the highest known rank of the reference spells (class mask of the aura, SkillLineAbility
  ranks) tells: `C_Spell.GetSpellInfo(...).castTime == 0` or every `C_Spell.GetSpellPowerCost(...)` cost 0 (neither
  carries a secret annotation in the Forever API docs, Gethe/wow-ui-source `forever`). Missile Barrage only while the
  mage bolts are not free too (`unless`, else it is Clearcasting). Unknown counts as off so a card never sticks. Not
  checked in game: that cast time / cost read 0 under the procs.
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
- Reagents (user request 2026-12-08: came too often): `notice` 5 s + `renotice`, text without counts (only
  "(keine mehr)" at 0), so a use changes nothing; again when one runs out / another gets low, or after a restock.
  `REAGENT_REPLACED_BY` (user request 2026-12-14): Rune of Teleportation 17031 no longer counts once Rune of Portals
  17032 is needed (a portal known, level 40); the only self / group pair with different reagents among the class
  reagent spells of 1.60.1.71346. Teleport: Dalaran (level 50) has no portal and is dropped with the rest (user rule).
  Legacy talent Reagent Economy (user request 2026-12-14, `REAGENT_ECONOMY`, `hasReagentEconomy`): trait spell 1225503
  plus one passive per class (aura 256 NO_REAGENT_USE, 1262636-1262662); their class masks cover every REAGENTS spell
  except Blind (`REAGENT_NOT_FREE`: Blinding Powder is made, not sold); soul shards not covered. Detected like
  Frequent Flier (`IsPlayerSpell` / `IsSpellKnown` / aura). Not checked in game. Names (test log 2026-12-15: Rune of
  Portals at 0 read "#17032" and the name in turn, the notice came every 5 s): `itemNames` keeps a name once read, the
  check returns nil (unknown) while one is loading, never "#id".
- Audit warlock / hunter / paladin (user request 2026-12-13, 1.60.1.71346): Forever has one talent tree per class
  (hunter 1091, paladin 1100, warlock 1116, TraitSystemID 10) holding all three classic trees. Added: warlock
  SELF_BUFFS Demon Skin / Demon Armor (`warlock_buffs`, also in `buffs_expiring`); `pet_missing` silent with Lone
  Wolf 415370 (`IsPlayerSpell`, else `IsSpellKnown`). Not obtainable (left out): AcquireMethod 3 = never learned
  (Fel Armor, Metamorphosis, Sacred Shield, Inspiration Exemplar, Righteous Fury 407627); taught only by items
  missing from ItemSparse (Aspect of the Viper 216770, Heart of the Lion 226401, Conjure Water 468766 / item
  231780, Aspect of the Falcon). No further proc for these classes: Decimation is -40 %, Lock and Load, Fire
  Trance, Soul Fire!, Shielded in Righteousness, Improved Hammer of Wrath have no obtainable source.
  User decisions 2026-12-13: Soul Link reminder (`soul_link`, calm: talent 19028 via `hasSpell`, demon alive, aura
  25228 missing); `demon_missing` in combat (summon spells `SUMMON_DEMON`; not while Demonic Sacrifice 18789-18792 is on:
  hidden in combat (not in SpellAuraVisibility), so `Warnings.Update` keeps the last state read out of combat in
  `sacrificed`); Aspect of the Wild 20043 / 20190 in `FINE_ASPECTS`. Rejected: Demonic Sacrifice in the expiring
  notice, Oath of Light reminder. Not checked in game: that 25228 sits on the warlock.
- Buffs running out (user request 2026-12-13, `buffs_expiring` in `Warnings.LIST`, `expiringCheck`): per SELF_BUFFS
  group whose spell is known, the first of its `auras` on with `expirationTime - GetTime()` under `EXPIRE_SOON` 300 s,
  only when its `duration` is longer than that (5 minute blessings, endless auras / aspects never). Name = the aura's
  `name`. Yellow, silent, `notice` 10 s + `renotice`; the 30 s ticker in Core sees the time pass (up to 30 s late).
  Hidden / secret aura fields = unknown. Not checked in game.
- Conjured items (user request 2026-12-13, `conjured` in `Warnings.LIST`, table `CONJURED`): mage water / food
  (fewer than 5 = low, 0 = none), mana gem, warlock healthstone (only none). A family counts once any of its create
  spells is known (`knowsAny`); every rank's item counts (`C_Item.GetItemCount` summed). Data from class skill lines in
  SkillLineAbility + SpellEffect 24 CREATE_ITEM + ItemSparse 1.60.1.71346; Create Healthstone is effect 77 (script)
  that makes one of three variants per rank (Improved Healthstone), so all 15 "Healthstone" items count. Soulstone,
  Spellstone, Firestone left out. Text names the kind, never a count or rank ("kein Wasser, wenig Essen"); `notice` 5 s
  + `renotice` like the reagents. Not checked in game.
- Dispel hint (user request 2026-12-08, `dispel` in `Warnings.LIST`, `dispelText`): only for types the character
  can remove with a learned spell (`DISPEL_SPELLS` per dispel type via `C_SpellBook.IsSpellKnown`; from SpellEffect
  38 Dispel on friend / self + SkillLineAbility 1.60.1.71309: class spells plus Dwarf Stoneform 20594 and Orc Shatter
  Curse 1299026; Felhunter Devour Magic left out, a pet's). Debuffs from `GetUnitAuraInstanceIDs("player", "HARMFUL")`
  + `GetAuraDataByAuraInstanceID(...).dispelName`; a hidden type falls back to the game's `"HARMFUL|RAID"` list
  (harmful auras the player can dispel, `AuraUtil.AuraFilters`) for the bare text. `notice` 4 s + `renotice`,
  `delay = 0`, also in combat, yellow. Not checked in game: whether types / lists stay readable in combat.
- Self buff blockers (bug 2026-12-05: Arcane Intellect "missing" under a buff that bounces it with
  `SPELL_FAILED_AURA_BOUNCED`): stacking is decided by the server, not in the game data, and the same
  EffectAura is no rule (Scroll of Protection shares one with armors and auras and stacks). Fixed `blockers`
  per group = only the scrolls of the same stat (Intellect -> Arcane Intellect, Stamina -> Fortitude;
  consumable subclass 4, magic; elixirs are potion class and stack; 1.60.1.71309). Everything else is learned
  in `Warnings.lua` "bounced casts": `UNIT_SPELLCAST_SENT` (target name = self: "Name",
  "Name-Realm" or, seen in the test log 2026-12-15, "Name Realm") / `UNIT_SPELLCAST_FAILED` +
  `UI_ERROR_MESSAGE` with that text within 1 s, only while the group is missing; candidates = the player's
  helpful auras that are no SELF_BUFFS aura. Covered while all of them last (instance IDs, session); exactly
  one candidate is kept by spell ID in `IsiStatsDB.buffBlockers[first know spell]` (`/isistats debug`
  shows it, `/isistats reset` clears it). Not checked in game: event order and the target name for self casts.
- Camp bonuses (bug 2026-12-05, user saw it in "Lagervorteile" 1229741): camp elements say "Excludes '<class
  buff>'" in their description. Group field `camp`: Incense Candle -> Arcane Intellect (hidden aura 1229513),
  First Aid Kit -> Fortitude (1230124, deDE tooltip label "Sanitätskasten"), Enchanted Lute -> Mark of the Wild
  (1230653). The bonus auras are Do Not Display: first `GetPlayerAuraBySpellID`, else the line "<element>:" in
  the Camp Benefits tooltip (`C_TooltipInfo.GetUnitBuffByAuraInstanceID`); no camp benefits = no bonus. Fish
  Bowl / Lodestone (Kings / Might) left out: the paladin can cast another blessing. Camp Benefits is never a
  learned blocker. Checked in game 2026-12-05: `GetPlayerAuraBySpellID(1229513)` returns nil with the candle on
  (Do Not Display auras are not handed to addons), so the tooltip line is the way that counts; with it the
  Arcane Intellect warning is gone under the candle (checked in game 2026-12-05).
- Layer display: tried and dropped 2026-12-06. No layer API, and since game build 71037 every creature carries
  its own number in the zoneUID field of its GUID, so creature GUIDs no longer tell the layer. Don't re-propose.
- Damage meter: `C_DamageMeter.ResetAllCombatSessions()` (Blizzard's own "reset all sessions"
  menu entry) on `GROUP_JOINED` / `GROUP_FORMED`, once per `partyGUID`. Neither fires on a login or
  `/reload` inside a group (user request 2026-11-22: clear once per group join). Only after the group
  lasted `METER_GROUP_HOLD` 60 s (`C_Timer.After` + run counter, `GROUP_LEFT` cancels; user request
  2026-11-29: someone joining and leaving at once must not clear it), or at once on the first
  `PLAYER_REGEN_DISABLED` with 2+ members (`meterFight`). 60 s, not 6: layer hop groups (user request
  2026-12-05) leave after ~6 s (inviting side up to ~20 s) and never fight. The hold counts from the second member
  (`GetNumGroupMembers() >= 2` on `GROUP_ROSTER_UPDATE`; back to 1 cancels): `GROUP_FORMED` already comes with
  the invite (bug 2026-12-05: cleared the moment the invite was accepted, or with nobody joining).
- Flight times (`Flights.lua`, user request 2026-11-27): only measurements, never guessed. Shipped times in
  `FlightSeeds.lua` (user decision 2026-11-28), generated by `lua tools/import_flights.lua . <SavedVariables
  isiStatsForever.lua> [table path]` from times measured in game (written in stylua format, column width 120: commit it as written); `Flights.Get` takes the own time first.
  Never put anything but the flight times from a SavedVariables file into the repo (chat history etc.).
  Click = post-hook on `TakeTaxiNode(slot)`, node IDs from `C_TaxiMap.GetAllTaxiNodes(GetTaxiMapID())` (cached on
  `TAXIMAP_OPENED`, `slotIndex` -> `nodeID`, state `Enum.FlightPathState.Current` = start), plus
  `HookScript("OnClick")` on the buttons and pins (another addon may replace the `TakeTaxiNode` global).
  `UnitOnTaxi` turns true only a moment after `PLAYER_CONTROL_LOST`: take-off and landing are polled
  every 0.2 s (`Flights.Poll`), the events only check once more (bug 2026-11-27: no bar, no times). Dropped: `TaxiRequestEarlyLanding`,
  `C_SummonInfo.ConfirmSummon`, `AcceptBattlefieldPort(_, true)`, `LFG_PROPOSAL_SUCCEEDED`,
  `PLAYER_LEAVING_WORLD`. Estimate (user decision 2026-11-27, exception to no-guess): sum of saved
  times along the game's hops (`GetNumRoutes`, `TaxiGetNodeSlot(slot, hop, true)`), always shown with
  `~`, never saved. Tooltip: `HookScript("OnEnter")` on `TaxiButton<slot>` and the
  `FlightMap_FlightPointPinTemplate` pins. Never name other flight addons in repo files. Landing notice:
  `C_Timer.After(total - 5)`, cancelled by a run counter.
- Flights additions (user request 2026-12-08): Frequent Flier 1225490 (SpellEffect aura 388 MOD_TAXI_FLIGHT_SPEED
  +20 %, 1.60.1.71309; `Flights.HasPerk` = `IsPlayerSpell` / `C_SpellBook.IsSpellKnown` / its aura) -> measurements
  with it in `IsiStatsDB.flightsPerk`, `Flights.Get(from, to[, perk])` returns seconds + converted flag (other state
  x / / 1.2, shown "~"); shipped times count as without the perk (assumption). Order (user request 2026-12-13: own
  measurements first): own time of the asked state, own time of the other state converted, then shipped. Stops: `routeChain` / `routeStops`
  (legs summed while known) -> waypoints on the bar (round node on the bottom edge: dark ring, light hollow dot ahead,
  filled blue once passed; a full-height line and short notches were rejected as no design) + tooltip lines. `/reload`: `PLAYER_LEAVING_WORLD` keeps the flight
  in `IsiStatsDB.activeFlight` (`Flights.Keep`), `PLAYER_ENTERING_WORLD` takes it up while `UnitOnTaxi` (one retry
  after 1 s, max 1 h; `GetTime()` runs on across a reload). Not checked in game: perk detection, resume after reload.
- Professions: skill line IDs through `Data.GetSkill`; a rank cap of 75 / 150 / 225 warns from level
  10 / 20 / 35 (classic trainer rules, not checked in game data). All professions in one text, a `notice`
  of 10 s with `session` (once per session; a fight must not reset it) and again on `TRADE_SKILL_SHOW` for the
  opened profession only, and with all capped professions on entering a capital (`Warnings.OnMapChanged`, user request
  2026-12-07: uiMapIDs 1453 Stormwind, 1455 Ironforge, 1457 Darnassus, UiMap 1.60.1.71309, so no localized names;
  once per entry, not on ZONE_CHANGED inside) (`Warnings.OnTradeSkillShow`: child info, else base info, parent ID first, as
  ProfessionsFrame does; user decision 2026-12-06). Repair: `CanMerchantRepair`,
  `GetRepairAllCost`, `RepairAllItems` on `MERCHANT_SHOW` (as MerchantFrame does). Hearthstone item 6948:
  `C_Container.GetItemCooldown`, `GetBindLocation`. Level times in `IsiStatsCharDB.levelTimes` (only
  when the played time was in at the level-up).
- Item levels (`ItemLevel.lua`): Forever has them but hides them (Camelot `PAPERDOLL_STATCATEGORIES`
  leaves out the `ITEMLEVEL` stat). Tooltip via `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item)`
  (runs before the tooltip's `Show`), own line only when no line starts like `ITEM_LEVEL`, since the
  C++ tooltip text is not in the Lua source. Slots: `hooksecurefunc("PaperDollItemSlotButton_Update")`;
  bags: `hooksecurefunc(frame, "UpdateItems")` on `ContainerFrame1..13` + `ContainerFrameCombinedBags`
  (Forever loads the Mainline ContainerFrame.lua). Row: `GetAverageItemLevel()` 2nd return (equipped),
  as Blizzard's own Camelot `PaperDollFrame_SetItemLevel`; not in the generated API docs.
- Quest level (user request 2026-12-08, `ItemLevel.OnQuestDisplay`): post-hook on `QuestInfo_Display` (Forever loads the
  Mainline QuestInfo.lua; its templates keep the original `QuestInfo_ShowTitle`, so hooking that would do nothing),
  not for `template.questLog`; `C_QuestLog.GetQuestDifficultyLevel(GetQuestID())` -> `QuestInfoTitleHeader` "[25] Title",
  switch `db.questLevel`. A follow-up quest offered right after a turn-in is not loaded yet (level 0, bug 2026-12-08):
  `RequestLoadQuestByID`, set on `QUEST_DATA_LOAD_RESULT` or the retries after 0.3 / 1 s, only for the same quest and
  an unchanged title (`ItemLevel.RetryQuestLevel`).
- Ammo room (user request 2026-12-12, `Ammo.lua`): "-N" (palette `warn`, top of the button) on `CharacterBag0Slot`..`3Slot`
  when the bag is item class 11 (quiver / ammo pouch, as Blizzard's `GamepadBagSlotMixin:IsAmmunitionBag`); N = per slot
  `C_Item.GetItemMaxStackSizeByID` - `stackCount`, an empty slot a whole stack (stack of the bag's ammo, else equipped ammo
  slot 0, else 200: every arrow / bullet stacks to 200 in ItemSparse 1.60.1.71309). Hidden at 0 or with `db.ammoRoom` off
  (default on); an unreadable slot keeps the last number. Updates through a post-hook on `PaperDollItemSlotButton_Update`
  (the bag buttons call it on `BAG_UPDATE_DELAYED`). Ammo in normal bags is not subtracted. Not checked in game.
  Free slots (user request 2026-12-14, `updateFree`, `db.bagFree` default on, own checkbox): every other bag button and
  `MainMenuBarBackpackButton` (bag 0, `isiBagID`; its `GetID` would read the ammo slot) show
  `C_Container.GetContainerNumFreeSlots` at the same top spot (`value`, `bad` at 0). Blizzard's own backpack count
  (cvar `displayFreeBagSlots`) is the total and sits lower. The backpack is no item slot: Core calls `Ammo.Update` on
  `BAG_UPDATE_DELAYED`. Not checked in game.
- Finished quests (user request 2026-12-14, row `xp_quests` right under `xp_eta`, `Data.QuestRewards`): sum of
  `GetQuestLogRewardXP(questID)` (as Blizzard's Mainline QuestUtils; not in the generated API docs) over the log entries
  with `C_QuestLog.IsComplete` (no headers, no hidden ones); green (`good`) when it covers the XP still needed, "-" dim
  with none. `QUEST_LOG_UPDATE` is a refresh event. Default on. Not checked in game. Level 60 (user request 2026-12-14):
  the XP section holds only `xp_quests_gold` (`Data.QuestRewards` money = `GetQuestLogRewardMoney(questID)`, as QuestUtils;
  whether it holds the max level XP-to-gold bonus is not known), `Session.FormatMoney`, default on.
- Mana regen right now (user request 2026-12-15, `Data.ManaRegenNow`, row `s_mp5`): `GetManaRegen` base / casting
  (Camelot `PaperDollFrame_SetManaRegen` calls the 2nd "combat"); casting rate for `MANA_RULE` 5 s after an own
  `UNIT_SPELLCAST_SUCCEEDED` whose spell costs mana (`C_Spell.GetSpellPowerCost`, type 0, cost > 0), yellow when lower,
  tooltip counts down, `C_Timer.After(5.05, ns.RequestRefresh)`. GetManaRegen is SecretWhenUnitStatsRestricted:
  `regenMemo` keeps the last plain rates (tooltip says so). A secret spell ID (SecretWhenUnitSpellCastRestricted) is
  no spend (hunter Auto Shot). Not checked in game: whether own cast IDs stay plain in combat, and the server's rule.
  Tile (user decision 2026-12-15): 4th tile `s_mp5` for SHAMAN / DRUID / PRIEST / MAGE / WARLOCK only (paladin / hunter
  labels "Angriffskraft" / "Beweglichkeit" would not fit 4 tiles, measured with Roboto + 8 %: room 47 px). Row field
  `tileLabel` = short label the tile takes when the label does not fit even at 9 px (`MP5_TILE` "Mana/5s",
  `SPELL_DAMAGE_TILE` "Schaden" / "Spell Dmg"; "Zauberschaden" is 67 px). Values with 4+ tiles: font role `tileValueSmall`
  (Roboto Medium 13; bug 2026-12-15 "13.21%" cut at 16), chosen by tile count since a value may be secret.
- Character sheet values (user request 2026-12-22, `meleeExtras` / `rangedHasteRow` / `moveRow` in `Data.lua`): rows
  `m_haste` `GetMeleeHaste`, `r_haste` `GetRangedHaste` (base + quiver), `s_haste` `UnitSpellHaste`, `m_exp` `GetExpertise`
  (percent, both hands), `m_arp` `GetArmorPenetration`, `s_pen` `GetSpellPenetration` (points), `move` `GetUnitSpeed` 2nd
  return / 7 (Camelot PaperDollFrame). Default off, `m_exp` on at level 60
  with `m_miss` (warrior, paladin, rogue; user decision 2026-12-22). Zero is shown (Blizzard hides it): a haste buff of the fight must show and
  a secret can't be told from 0. All are SecretWhenUnitStatsRestricted: single values live, `move` (a calculation) and
  `r_haste` with quiver haste stay stale. Log category `stats`. Not checked in game.
- Level-up gains: straight from the `PLAYER_LEVEL_UP` payload (level, health, power, talents, PvP
  talents, strength .. spirit), no stat diff. Durability: `GetInventoryItemDurability(slot)` 1-19 (used
  by EquipmentManager). Repairs in the session: `GetRepairAllCost` drop between `MERCHANT_SHOW` and
  `UPDATE_INVENTORY_DURABILITY` while the vendor is open (Core hands MERCHANT_SHOW to Session first).
- Hit talents (user request 2026-12-05, game data 1.60.1.71309): general ones (aura 54 / 55: Precision rogue /
  paladin / mage, Surefooted, Nature's Reach, Tidal Focus, Suppression) are in `GetHitModifier` /
  `GetSpellHitModifier`; Furious Precision (warrior) has the off-hand attribute -> `GetOffhandHitModifier`.
  School-only ones (spell mod 107, misc 16) are not: `SCHOOL_HIT_TALENTS` in `Data.lua` lists them for the
  `s_hit` tooltip (node ID + value per rank from TraitDefinitionEffectPoints -> CurvePoint; rank =
  `C_Traits.GetNodeInfo(GetActiveConfigID(), node).activeRank`). Arcane Focus only sits in mage tree 1058
  (TraitSystemID 0, unused); Survival Tactics (traps, Feign Death) is no spell hit. Not checked in game.
- Talents: Forever ("Camelot" in Blizzard's source) uses the trait trees; unspent points come from
  `C_ClassTalents.HasUnspentTalentPoints()` (bool, class points, spec points).
- Kills (`Session.lua`): a `CHAT_MSG_COMBAT_XP_GAIN` event counts, its text is never read (may be
  secret); its XP is the `PLAYER_XP_UPDATE` gain within 1 s, in either order. Session = since
  `PLAYER_ENTERING_WORLD(isInitialLogin = true)`, kept in `IsiStatsCharDB.session`, with the recent kills' XP
  (`killGains`) and the weapon skill-up pace (`skillSeen`, `GetTime()` runs on across a reload) since 2026-11-29,
  so a `/reload` keeps everything; an unreadable start gold is taken at the next `PLAYER_MONEY`.
- When a feature stops producing data without an error, check the API member first
  (`/isistats debug` prints what exists).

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
- Battle Shout (bug 2026-11-28: warriors shout at the pull, the stale attack power lacked it):
  `addShout` in `CombatCache.lua` adds the shout's change since the snapshot to the stale `m_ap`.
  Value from the aura's `points[1]` (Forever scales the shout with the caster's level: SpellEffect
  base + per level, so no rank table), else the last value read for that rank at this level
  (`IsiStatsCharDB.shoutAP`); a hidden aura changes nothing. Damage and DPS too (user request
  2026-11-28): `m_dmg` / `m_dps` carry the plain `UnitDamage` / `UnitAttackSpeed` numbers as `calc`;
  classic rule AP/14 per second of attack speed (out-of-combat `UnitAttackSpeed`, not the bare weapon
  speed) times `UnitDamage`'s percent, off hand half. Not checked in game.
- Live in combat (user request 2026-11-28): `m_dmg`, `m_speed`, `r_dmg`, `r_speed` are single API values,
  formatted secret (`format` in `Data.lua`, both hands in one `string.format`); dual wield / ranged
  damage in combat from `positive()` memory. Attack power: `PlayerEffectiveAttackPower()` (main, off,
  ranged) shown live only when it matched `base + pos + neg` out of combat (`apMatch`, per melee /
  ranged); else stale + Battle Shout. DPS stays stale; its tooltip says so (`dpsNote` in CombatCache.lua: `STALE_DPS_TIP` + the row's description instead of
  `STALE_TIP`, only while damage and speed of the same section are live; user request 2026-12-15, not checked in game).
- Rows that only show when a value is > 0 (mana, parry, block value) decide in combat from the last
  plain value (`positive()`), never by comparing a secret.
- `/isistats debug` lists the API functions that returned secrets.
- Performance (review 2026-11-28): refresh gathered 0.15 s, 0.5 s in a fight (`REFRESH_*` in Core);
  `UI.placeRow` sets height, points and font only on change, but texts every time (a value may be a
  secret and must never be compared); item levels cached per link (only complete answers);
  unit events only for the player (`RegisterUnitEvent`); `UNIT_AURA` checks buffs and warnings once
  at the next frame (`auraUpdate` in Core, the load test flushes via `ns.FlushAuras`); `Data.Collect`
  primes the glancing cache from the skills it already read (`primeSkills`). `/isistats perf` = `C_AddOnProfiler` with
  Blizzard's AddonList formula addon / (application - overall + addon).

## Test log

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

## Error log

`ErrorLog.lua` joins WoW's error handler chain (the previous handler is always called), keeps
isiStatsForever's own errors (message or stack contains `isiStatsForever`) de-duplicated in `IsiStatsDB.errors`
(max 30) and survives `/isistats reset`. First stop for any "geht nicht" report: `/isistats errors`.

## Numbers: source of truth

The in-game display is authoritative for numeric values - never adopt numbers from other addons or
third-party databases. Current references (WoW Forever skill panel, verified 2026-11-17):

- Hit and crit modifier: `(weapon skill - target defense) * 0.04%` at any gap.
- Target defense = target level x 5; "Schlachtzugsboss" = defense 315 (level 63).
- Glancing blows: `GetGlancingBlowChance` / `GetGlancingBlowPenalty` (0-1), never a rebuilt formula.
  They also happen against targets below the player's level (combat log 2026-11-22).
- Miss: 5% vs. your level, 8% vs. a raid boss, +19% dual wielding (`CR_*_HIT_CAP_TOOLTIP`).
- Dodge / parry: 5% / 5% vs. your level, 6.5% / 16.5% vs. a raid boss (`CR_EXPERTISE_TOOLTIP`);
  `GetExpertise()` is in percent and lowers both. The Lua tables `BASE_ENEMY_*` in Blizzard's
  `PaperDollFrame.lua` are leftovers - not a source.
- Blizzard's global strings: wago.tools/db2/GlobalStrings (build + locale). Read the tooltip texts
  there before calling a value unknown.
- Hit: `GetCombatRatingBonus(6)` + `GetHitModifier` / `GetOffhandHitModifier`; ranged
  `GetCombatRatingBonus(7)` + `GetRangedHitModifier`. Fist weapons use skill 162 (unarmed).
- Blizzard's UI source for this client: github.com/Gethe/wow-ui-source, branch `forever`.

## Hit results: calculated, not counted

User decision 2026-11-22: one percentage behind each skill = not a full hit (no damage + glancing),
calculated from the values above, not the bare skill modifier; the split only in the tooltip, no
extra rows. Checked against 514 white swings from `/combatlog` files (one-handed,
mobs 42-45): no damage 15.4% calculated / 14.4% logged, glancing 17.5% / 16.7%. Don't build a
swing counter again: 20 swings are +/-16 points, worse than the calculation. Judge a formula only
on hundreds of swings.

A target of level `??` that is not a world boss has an unknown defense: show `??`, compute nothing.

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

## Settings pattern

The saved variables keep their names from before the rename (`IsiStatsDB`, `IsiStatsCharDB`), and so
do the slash commands `/isistats` and `/istats` - do not rename them.

- `IsiStatsDB` (account-wide): window settings, defaults in `DEFAULTS` in `Core.lua`
  (missing keys are filled on load; a new key needs a default there).
- `IsiStatsCharDB.rows` (per character): `rows[id] = true/false` only where the user chose; `nil`
  means the class default from `Data.GetDefaults()` (`Catalog.lua`). Changing a default therefore changes it for
  everyone who never touched that row - intended, mention it in the changelog.
- A new value row needs: catalog entry in `Data.GetCatalog()` (`Catalog.lua`), an `addRow(rows, id, ...)` call in `Data.lua`,
  locale keys in enUS **and** deDE.
- The settings page has six parts (`group` in `Options.lua`). `ns.SetAllRows(value, scope)` / `ns.ResetRows(scope)`: scope
  `"warnings"` (catalog sections buffs + warn) or `"values"` for the buttons, nil = every row.
- `/isistats reset` builds a new `IsiStatsDB` table: every module that keeps it (`Init(db)`) must be handed the new
  one there too, and data that survives the reset (errors, test log, chat lines, all flight tables incl.
  `flightsPerk`) is carried over (audit 2026-12-17: ItemLevel / Ammo / LootLog kept the old table).

## Settings help and tooltips

User request 2026-11-29: every setting has a mouse-over help (`addHelp` in `Options.lua`: title = the label,
text = `row.tip`, else `Data.RowTip(id)`, else `TIP_ROW_FMT`); general switches use `TIP_<NAME>`. Every window
row, pill and tile has a tooltip: its own `tip`, else `Data.RowTip(key)` (`DESC_<ID>`, `DESC_STAT` / `DESC_RES`
for the numbered rows, `TIP_WARN_*`, `TIP_BUFF_*`). A new row or setting needs a `DESC_` / `TIP_` text in enUS
and deDE (load test checks). Setting labels: at most 38 characters (250 px column, Friz 12; load test checks);
longer ones still wrap (`nextLine` takes the tallest label of a line) instead of being cut off.

## UI style

isiLive "modern" look: graphite surfaces, hairline borders, cool blue accent (`C` palette in
`Widgets.lua`), dimmed labels (tiles: `label`; `dim` means stale). No gold glow, no scale bouncing. Colors only via the palette tokens
(class color only from `RAID_CLASS_COLORS` in the title bar).

- Key and mouse hints in tooltips (user request 2026-12-06): one hint per line `Keys: action` in the
  locale string (`\n` between hints), shown with `addHints` in `Widgets.lua`: keys in `C.accent`, the
  action in `C.label`; a tooltip title in `C.heading`. No hard-coded tooltip colors.
- Color codes in strings only via `Util.paint(key, text)` (palette key), the name via `Util.brandTitle()`
  / `Util.chatPrefix()` (tokens `brand`, `brandMuted`); textures via `ns.Colors` (settings page too, `track`
  for the slider). Lines added to Blizzard tooltips (loot, destroyed, flight time) use `label` / `value`.
  Deliberate exceptions: item level line in Blizzard gold (item tooltip), coin colors (Session.lua),
  the VIP cross (red overlay).

Layout 1 (user decision 2026-11-28, mockup in the chat):

- Order (`Data.Collect`): buffs + warnings (pills, no header) - XP (no header) - tiles - attributes -
  melee / ranged / spell - weapon skills - defense (defense skill first, resistances last) - gear -
  session (XP per hour, kills to the next level, hearthstone at the end). The settings catalog
  (`Catalog.lua`) follows the same order.
- Tiles: `C.tile` is graphite with 12 % accent and keeps at least `TILE_MIN_ALPHA` 0.6 opacity at any background
  opacity (user decision 2026-12-06: at 30 % they were no longer cards). `CLASS_TILES` / `Data.GetTileIds()`; their rows are collected even when off as rows
  (`tileOnly`) and shown only once. Combined rows (`PAIRS`, resistances) are built in `UI.lua` at
  render time, after the combat cache, so the cache and the tests keep the single row keys. Values
  are joined only with `string.format` (may be secret), never `..`.
- Collapsed header = the first values of the section (`summary`). `db.layout` = layout version:
  `applyLayoutDefaults` in Core turns headers on and collapses gear and session once per install.
- Font: Roboto (SIL OFL 1.1, `media/fonts/OFL.txt`), digits all the same width; `CreateFont`
  objects per role with the game fonts as fallback (`modernFont` off or file not loadable).
- Rounded pieces (pills, tiles, badge, alert cards) via `newBox` from the corner textures.
- Window height (user request 2026-11-28): the grip drags the height (`db.height`, 0 = fit the
  content), Shift + drag scales. Rows, pills and tiles live in `content` inside the clip frame
  `listClip` (under the title bar to the bottom margin); `setScroll` moves `content`, the mouse
  wheel is only taken while part of the list is hidden (`maxScroll > 0`).
- No text cut off with "..." (user request 2026-11-28). Room per row: width 254, label in a
  column row 106 px (96 behind the equipped dot), else 242 - value - label inset. In game Roboto
  is up to 8% wider than its metrics (calibrated on "Gegner auf gleicher St..."). Fixes: short
  labels (`SKILL_SHORT_<skill line ID>` for weapon names when the client language is enUS/enGB/deDE,
  full name as `tipTitle` in the tooltip; `pairLabel` for the second half of a combined row), tile
  labels fall back to the 9 px font (`tileLabelSmall`). Check new texts against these widths.
- Level 60 (user request 2026-11-28, `Data.AtMaxLevel`): no XP rows, no session XP / XP kills;
  defaults add `MAX_LEVEL_DEFAULTS` (durability, item level, resistances) and `m_miss` / `m_exp` for classes
  with melee AP; the defense tooltip adds the raid boss (attack skill 315). `rowDefaults` is built
  again on `PLAYER_LEVEL_UP` and 1 s later (UnitLevel lags behind the event).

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
- Commits: author `byi77 <52194710+byi77@users.noreply.github.com>` (GitHub rejects the private
  email). **No `Co-Authored-By: Claude` trailer** - only the user is listed as contributor.
