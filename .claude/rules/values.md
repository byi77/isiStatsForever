---
paths:
  - "/Data.lua"
  - "/Catalog.lua"
  - "/CombatCache.lua"
  - "/Session.lua"
  - "/Skills.lua"
  - "/LevelTime.lua"
  - "/History.lua"
  - "/Util.lua"
---

# Values, formulas and combat cache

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
- Statistics per level (user request 2027-01-02, `History.lua`, `IsiStatsCharDB.history`): time from `levelTimes`
  (`/played` of the level, `LevelTime.lua`), the rest counted by events: XP kills (`Session.lua`), `QUEST_TURNED_IN`
  (questID, xpReward, moneyReward; UI source `QuestLogDocumentation`), `PLAYER_DEAD`, `PLAYER_MONEY` differences (any
  gold in or out: also mail, trade, auctions). `PLAYER_LEVEL_UP` and the XP update across it may come in either order
  (`upsAhead` / `rollsAhead`). `partial` = not counted from the level's start (first login with the counting, or XP won
  without the addon, `history.seen`): such a level is left out of the averages, not of the totals. XP per hour = XP the
  level needs (`max`) / its time. Nothing is filled in afterwards: no guesses for old levels. Not checked in game.
- Talents: Forever ("Camelot" in Blizzard's source) uses the trait trees; unspent points come from
  `C_ClassTalents.HasUnspentTalentPoints()` (bool, class points, spec points).
- Kills (`Session.lua`): a `CHAT_MSG_COMBAT_XP_GAIN` event counts, its text is never read (may be
  secret); its XP is the `PLAYER_XP_UPDATE` gain within 1 s, in either order. Session = since
  `PLAYER_ENTERING_WORLD(isInitialLogin = true)`, kept in `IsiStatsCharDB.session`, with the recent kills' XP
  (`killGains`) and the weapon skill-up pace (`skillSeen`, `GetTime()` runs on across a reload) since 2026-11-29,
  so a `/reload` keeps everything; an unreadable start gold is taken at the next `PLAYER_MONEY`.

## Combat cache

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
- Weapon DPS can't be live (checked 2026-12-24, UI source 1.60.1.71619): it needs (min + max) / 2 / speed of secrets.
  `LuaCurveObject:Evaluate`, duration objects and number formatters take secrets only from untainted code
  (`SecretArguments = "AllowedWhenUntainted"`), and no API returns the finished weapon DPS. Don't search again without a new build.
- Fight DPS (user request 2026-12-24, row `fight_dps`, `fightDps` in `Data.lua`, default on): `amountPerSecond` of the
  `isLocalPlayer` entry (documented `NeverSecret`) in `C_DamageMeter.GetCombatSessionFromType(Current, DamageDone)`; one
  value, shown live. isiLive's key logs (retail) show the list stays readable while the amounts are secret. "-" without
  data. `METER_EVENTS` in Core refresh it. Log category `meter`. Not checked in game.
- Rows that only show when a value is > 0 (mana, parry, block value) decide in combat from the last
  plain value (`positive()`), never by comparing a secret.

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
