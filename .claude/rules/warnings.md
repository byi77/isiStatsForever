---
paths:
  - "/Warnings.lua"
  - "/Tracking.lua"
---

# Class, gear and proc warnings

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
- Primary buffs stay (user request 2026-12-31: "dauerhaft gemeldet", switchable, default on): `primary` entries in
  `Warnings.LIST` are sticky while `db.buffsStay` is on (`stays()`), else 5 s / 180 s as before. Primary: all `*_buffs`,
  `poison`, `imbue`, `soul_link`, `righteous_fury`, `aspect_hawk`, `battle_shout`,
  `druid_thorns` (own switch for druids with Thorns on the tank), `buffs_expiring`, `conjured` (`calm`; user 2026-12-31). Reagents stay a brief text (user 2026-12-08: came too often). `imbue` has
  `prepare`: with the setting on also before the fight. Unknown (nil) in a fight pauses a lasting text, so it cannot go stale.
  They appear after 1 s instead of 3 (user request 2026-12-31, `delayOf`), within 5 s of a loading screen after 3 s.
  Battle Shout stays combat only (2 min, needs rage). Shields: Water / Earth Shield have AcquireMethod 3 (never learned,
  SkillLineAbility 1.60.1.71542), so Lightning Shield is the only one. Not checked in game.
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
  Hidden / secret aura fields = unknown. Not checked in game. Limit by duration (`soonLimit`, user request
  2027-01-01): 10 min buffs (Thorns, Inner Fire, Lightning Shield) 60 s, `planLook` looks right at the limit instead of
  up to 30 s late; 30 min (mage armors, Demon Skin / Armor, Trueshot Aura) and 60 min (Arcane Intellect, Fortitude,
  Mark of the Wild, blessings) 300 s. Righteous Fury (30 min, user request 2027-01-01) is a paladin group with `warn` and
  `shield`: only "runs out", only with a shield on; missing stays the warning `righteous_fury`. No other lengths among the learnable ones (SpellMisc / SpellDuration 1.60.1.71542).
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
- Calm warnings in a fight (test log 2026-12-15: "Fehlt: Eisrüstung" came anew after every pull): `Warnings.Update`
  pauses them instead of clearing (`UI.PauseAlert` keeps text + clock in `UI.alertPaused`; the same text after the fight
  takes the old `alertSince`, no new card or sound; notice state stays). `buffs_expiring` is `calm` (auras hidden in combat).
- Minimap tracking: `C_Minimap.GetTrackingInfo(i)` (`spellID`, `active`), events
  `MINIMAP_UPDATE_TRACKING` and `CVAR_UPDATE` for `minimapTrackedInfov4` (as Blizzard's tracking button in the
  Mainline Minimap.lua that Forever loads; bug 2026-11-29: no warning after switching off), plus the 30 s ticker
  in Core as a safety net; herbs 2383 / 8387, minerals 2580 / 8388.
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
