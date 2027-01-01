local _, ns = ...
local L = ns.L
local U = ns.Util
local call, num, isSecret = U.call, U.num, U.isSecret

-- Class and gear warnings: texts in the middle of the screen kept while
-- their cause lasts, like the missing Well-Rested warning (red; UI shows them
-- briefly and again every few minutes, UI.SetAlert).
local Warnings = {}
ns.Warnings = Warnings

-- ---------------------------------------------------------------- game data

-- Item, spell and aura IDs: game data 1.60.1.71037 (ItemSparse, SpellReagents,
-- SpellName); APIs as Blizzard's own UI uses them (DurabilityFrame,
-- PetHappiness, StanceBar).
local SOUL_SHARD = 6265
local SHARDS_LOW = 5
local AMMO_LOW = 200
-- Warlock spells with the soul shard as reagent: until one is known the shards
-- are of no use.
local SHARD_SPELLS = {
  691, -- Summon Felhunter
  693, -- Create Soulstone
  697, -- Summon Voidwalker
  698, -- Ritual of Summoning
  712, -- Summon Succubus
  713, -- Summon Incubus
  1098, -- Subjugate Demon
  2362, -- Create Spellstone
  5699, -- Create Healthstone
  6201, -- Create Healthstone
  6202, -- Create Healthstone
  6353, -- Soul Fire
  6366, -- Create Firestone
  8722, -- Summon Succubus
  8994, -- Banish
  11725, -- Subjugate Demon
  11726, -- Subjugate Demon
  11729, -- Create Healthstone
  11730, -- Create Healthstone
  12746, -- Summon Voidwalker
  12890, -- Deep Slumber
  17727, -- Create Spellstone
  17728, -- Create Spellstone
  17877, -- Shadowburn
  17924, -- Soul Fire
  17951, -- Create Firestone
  17952, -- Create Firestone
  17953, -- Create Firestone
  18867, -- Shadowburn
  18868, -- Shadowburn
  18869, -- Shadowburn
  18870, -- Shadowburn
  18871, -- Shadowburn
  20752, -- Create Soulstone
  20755, -- Create Soulstone
  20756, -- Create Soulstone
  20757, -- Create Soulstone
  27565, -- Banish
  28023, -- Create Healthstone
  427733, -- Summon Felguard
  437169, -- Portal of Summoning
  437311, -- Portal of Summoning
  1322007, -- Summon Voidwalker
}
local BATTLE_SHOUT = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 }
Warnings.BATTLE_SHOUT = BATTLE_SHOUT -- (CombatCache: the shout's attack power in combat)
local DAZE_ASPECTS = { 5118, 13159 } -- Aspect of the Cheetah, Aspect of the Pack
-- User request 2026-12-09: a hunter should have Aspect of the Hawk on, Monkey is
-- fine too. Game data 1.60.1.71309 (SkillLineAbility 50, SpellLevels): Hawk ranks
-- at 10, 18, 28, 38, 48, 58, 60; Monkey 13163. Left out: Aspect of the Falcon
-- 469145 ("Gerfalke"): in the Forever data only item 231891 teaches it, and that
-- item has no ItemSparse entry (no name, no text), so it is not obtainable as far
-- as the data tells. Re-check in game if a hunter ever has it.
local HAWK_ASPECTS = { 13165, 14318, 14319, 14320, 14321, 14322, 25296 }
-- Hawk ranks, Monkey, and Aspect of the Wild 20043 / 20190 (user decision
-- 2026-12-13: nature resistance for raids counts as fine too).
local FINE_ASPECTS = { 13165, 14318, 14319, 14320, 14321, 14322, 25296, 13163, 20043, 20190 }
local CALL_PET = { 883 }
-- Lone Wolf (talent, TraitDefinition in tree 1091, 1.60.1.71346): more damage
-- while no pet is out, so these hunters play without one on purpose.
local LONE_WOLF = 415370
-- Warlock demons (user decision 2026-12-13): the summon spells (SkillLineAbility
-- 354, SpellEffect 56 summon pet, 1.60.1.71346): Imp, Voidwalker, Succubus,
-- Incubus, Felhunter. Demonic Sacrifice's effects (aura 112 misc 2228: Burning
-- Shadow, Fel Stamina, Touch of Fire, Fel Energy, 2 hours) mean no demon on
-- purpose; none of them is in SpellAuraVisibility, so they are hidden in combat
-- and the last state read out of combat counts (Warnings.Update).
local SUMMON_DEMON = { 688, 697, 712, 713, 691 }
local SACRIFICE = { 18789, 18790, 18791, 18792 }
local sacrificed = false
-- Soul Link (talent 19028, tree 1116; user decision 2026-12-13): its aura on
-- the warlock is 25228 (area aura on caster and demon, SpellEffect 119).
local SOUL_LINK, SOUL_LINK_AURA = 19028, { 25228 }

local DEFENSIVE_STANCE = { 71 } -- the stance's own aura
local DEFENSIVE_FORM = 18 -- SpellShapeshiftForm "Defensive Stance" (SpellEffect aura 36 of spell 71)
local AMMO_WEAPONS = { [2] = true, [3] = true, [18] = true } -- bow, gun, crossbow
local SLOT_AMMO = 0
local ALERT_SLOTS = 11 -- INVENTORY_ALERT_STATUS_SLOTS in DurabilityFrame.lua
local PET_HAPPY = 3 -- 1 mad, 2 content, 3 happy (PetHappiness.lua)
local POISONS = { 2842 } -- the rogue's Poisons skill spell
local ROCKBITER = { 8017, 8018, 8019, 10399, 16314, 16315, 16316 } -- the shaman's first imbue
local RIGHTEOUS_FURY = { 25780, 407627 }
local REAGENT_LOW = 5
local REAGENT_SECONDS = 5 -- the reagent notice
local RES_SICKNESS = { 15007 } -- Resurrection Sickness (10 min after the spirit healer)
-- User request 2026-12-10: Nightfall (talent 18094) and the T2 4-piece bonus
-- 467983 put the warlock in Shadow Trance 17941. Game data 1.60.1.71309: the
-- aura only makes the next Shadow Bolt instant (SpellEffect aura 108, misc 10
-- cast time, -100 %), no mana effect; 10 s (SpellDuration 1).
-- User request 2026-12-10 ("the same for shaman, mage, maybe other classes"):
-- every proc aura the Forever data lets a character get that makes the next
-- spell free (aura 108 misc 14 cost -100 %) or instant (misc 10 cast time
-- -100 %): talents in the class trees, trainer spells; raid set bonuses left
-- out (no set item has an ItemSparse entry in 1.60.1.71309). None of the auras
-- is in SpellAuraVisibility, so all are hidden in combat: `spells` = reference
-- spell ranks (SkillLineAbility, highest first) the aura's class mask covers;
-- the highest known rank's cast time (`read = "cast"`) or power cost ("cost")
-- reading 0 tells instead (C_Spell.GetSpellInfo / GetSpellPowerCost carry no
-- secret annotation). `unless`: ranks whose cost 0 means another proc.
local FIREBALL = { 25306, 10151, 10150, 10149, 10148, 8402, 8401, 8400, 3140, 145, 143, 133 }
local FROSTBOLT = { 25304, 10181, 10180, 10179, 8408, 8407, 8406, 7322, 837, 205, 116 }
local MAGE_BOLTS = {}
for _, list in ipairs({ FIREBALL, FROSTBOLT }) do
  for _, spellID in ipairs(list) do
    MAGE_BOLTS[#MAGE_BOLTS + 1] = spellID
  end
end
local PROCS = {
  -- Nightfall 18094 / T2 4-piece 467983 -> Shadow Trance: next Shadow Bolt
  -- instant (10 s), no mana effect.
  shadow_trance = {
    auras = { 17941 },
    spells = { 25307, 11661, 11660, 11659, 7641, 1106, 1088, 705, 695, 686 },
    read = "cast",
  },
  -- Arcane Concentration 11213 -> Clearcasting: next damage spell costs no mana.
  clearcast_mage = { auras = { 12536 }, spells = MAGE_BOLTS, read = "cost" },
  -- Missile Barrage 400588 (talent, tree 1112) -> next Arcane Missiles half the
  -- channel and no mana; Clearcasting frees the missiles too, so not while the
  -- bolts are free as well.
  missile_barrage = {
    auras = { 400589 },
    spells = { 25345, 10212, 10211, 8417, 8416, 5145, 5144, 5143 },
    read = "cost",
    unless = MAGE_BOLTS,
  },
  -- Elemental Focus 16164 (tree 1082) -> Clearcasting: next elemental damage
  -- spell costs no mana. Lightning Bolt: the trainer ranks only.
  clearcast_shaman = {
    auras = { 16246 },
    spells = { 15208, 15207, 10392, 10391, 6041, 943, 915, 548, 529, 403 },
    read = "cost",
  },
  -- Omen of Clarity 16864 (trainer spell) -> Clearcasting: next damage or
  -- healing spell or offensive ability costs no mana, rage or energy (Wrath
  -- does not use it, so Healing Touch tells).
  clearcast_druid = {
    auras = { 16870 },
    spells = { 25297, 9889, 9888, 9758, 8903, 6778, 5189, 5188, 5187, 5186, 5185 },
    read = "cost",
  },
  -- Searing Light 14909 (tree 1114) -> Holy Purpose: next Holy Nova costs no mana.
  holy_purpose = { auras = { 1284536 }, spells = { 27801, 27800, 27799, 15431, 15430, 15237 }, read = "cost" },
}
local BAGS_LOW = 2 -- free slots in the normal bags
local BAG_HINT_SECONDS = 5 -- the weapon to train in the bags, once per weapon and character
local bagHint -- { text, ends } of that hint while it is shown
local SKILLUP_SECONDS = 5 -- equipped weapon skill can rise: once per weapon and login
local skillupHint -- { text, ends } of that text while it is shown
-- true while /isistats debug or the test log's dump reads the checks
-- (Warnings.Peek): the once-only hints then say their text without counting
-- it as shown (audit 2026-12-17: the dump used them up unseen).
local peeking = false

-- Skill lines already named by the skillup text in this login session (kept
-- across /reload; a new login starts a new session in Session.lua).
local function skillupTold()
  local db = type(IsiStatsCharDB) == "table" and IsiStatsCharDB
  local start = db and type(db.session) == "table" and db.session.start
  if not start then
    return nil
  end
  if type(db.skillupTold) ~= "table" or db.skillupTold.session ~= start then
    db.skillupTold = { session = start, skills = {} }
  end
  return db.skillupTold.skills
end
local SKILL_GAP = 10 --weapon skill text only when more than this below the maximum (user decision 2026-11-27)
local BAG_FIRST, BAG_LAST = 0, 4 -- backpack and the four bag slots
-- Professions and secondary skills (skill line IDs): alchemy, blacksmithing,
-- enchanting, engineering, herbalism, leatherworking, mining, skinning,
-- tailoring, cooking, first aid, fishing.
local PROFESSIONS = { 171, 164, 333, 202, 182, 165, 186, 393, 197, 185, 129, 356 }
-- Rank caps below the last rank -> the level the next rank needs at the
-- trainer (classic rules: Journeyman 10, Expert 20, Artisan 35).
local PROFESSION_TRAIN_LEVEL = { [75] = 10, [150] = 20, [225] = 35 }
local PROFESSION_SECONDS = 10
local professionHint -- { text, ends } while the opened profession's text is shown

-- "Kochkunst 75/75, ..." for the professions at their rank's cap (only the one
-- skill line when given); false for none, nil when the game does not say.
local function professionText(only)
  local level = num(call(UnitLevel, "player"))
  if not level then
    return nil
  end
  local full = {}
  for _, id in ipairs(PROFESSIONS) do
    if not only or id == only then
      local s = ns.Data.GetSkill(id)
      local need = s and s.max and PROFESSION_TRAIN_LEVEL[s.max]
      if need and s.rank >= s.max and level >= need then
        full[#full + 1] = string.format("%s %d/%d", s.name, s.rank, s.max)
      end
    end
  end
  return #full > 0 and string.format(L.WARN_PROFESSION_FMT, table.concat(full, ", "))
end

-- Reagents: per spell family { spell, reagent item } by rank, lowest level
-- first; only the highest known rank's reagent counts. Situational spells
-- (Slow Fall, Levitate, Water Walking / Breathing, Divine Intervention) are
-- left out: their reagents are rarely carried. Generated from SpellReagents,
-- SpellLevels and SkillLineAbility 1.60.1.71037.
local REAGENTS = {
  ROGUE = {
    { { 1856, 5140 }, { 1857, 5140 } }, -- Vanish
    { { 2094, 5530 } }, -- Blind
  },
  MAGE = {
    { { 1297659, 17031 } }, -- Teleport: Dalaran
    { { 3565, 17031 } }, -- Teleport: Darnassus
    { { 3562, 17031 } }, -- Teleport: Ironforge
    { { 3567, 17031 } }, -- Teleport: Orgrimmar
    { { 3561, 17031 } }, -- Teleport: Stormwind
    { { 3566, 17031 } }, -- Teleport: Thunder Bluff
    { { 3563, 17031 } }, -- Teleport: Undercity
    { { 11419, 17032 } }, -- Portal: Darnassus
    { { 11416, 17032 } }, -- Portal: Ironforge
    { { 11417, 17032 } }, -- Portal: Orgrimmar
    { { 10059, 17032 } }, -- Portal: Stormwind
    { { 11420, 17032 } }, -- Portal: Thunder Bluff
    { { 11418, 17032 } }, -- Portal: Undercity
    { { 23028, 17020 } }, -- Arcane Brilliance
  },
  PRIEST = {
    { { 21562, 17028 }, { 21564, 17029 } }, -- Prayer of Fortitude
    { { 27683, 17029 } }, -- Prayer of Shadow Protection
    { { 27681, 17029 } }, -- Prayer of Spirit
  },
  DRUID = {
    { { 20484, 17034 }, { 20739, 17035 }, { 20742, 17036 }, { 20747, 17037 }, { 20748, 17038 } }, -- Rebirth
    { { 21849, 17021 }, { 21850, 17026 } }, -- Gift of the Wild
  },
  PALADIN = {
    { { 25898, 21177 } }, -- Greater Blessing of Kings
    { { 25782, 21177 }, { 25916, 21177 } }, -- Greater Blessing of Might
    { { 25894, 21177 }, { 25918, 21177 } }, -- Greater Blessing of Wisdom
  },
  SHAMAN = {
    { { 20608, 17030 }, { 21169, 17030 } }, -- Reincarnation
  },
}

-- Reagents that stop counting once another one is needed (user request
-- 2026-12-14): a mage with a portal (level 40, SpellLevels 1.60.1.71346)
-- opens portals instead of teleporting alone, so the Rune of Teleportation
-- no longer matters, only the Rune of Portals. The only such pair among the
-- class reagent spells of 1.60.1.71346 (the other classes' single target
-- buffs take no reagent at all, only their group versions).
local REAGENT_REPLACED_BY = {
  [17031] = 17032, -- Rune of Teleportation -> Rune of Portals
}

-- Legacy talent Reagent Economy (user request 2026-12-14): "Your class
-- abilities no longer require reagents purchaseable from vendors." Trait spell
-- 1225503 (TraitDefinition 135517 / 141634); per class a passive with aura 256
-- NO_REAGENT_USE whose spell class mask covers every spell in REAGENTS except
-- Blind (Blinding Powder is made by the rogue, not sold). Soul shards are not
-- covered either. Spell, SpellEffect, SpellClassOptions 1.60.1.71346.
local REAGENT_ECONOMY = {
  1225503, -- the legacy talent
  1262636, -- druid
  1262638, -- mage
  1262643, -- shaman
  1262647, -- paladin
  1262650, -- priest
  1262654, -- warlock
  1262662, -- rogue
}
local REAGENT_NOT_FREE = {
  [5530] = true, -- Blinding Powder
}

-- Conjured items (user request 2026-12-13): per family the spells that make
-- them (every rank) and every item they make (each rank has its own name;
-- healthstones also a variant per Improved Healthstone rank). low: fewer than
-- this many in the bags is "low", none is always "none" (stones: only none).
-- Class skill lines in SkillLineAbility, SpellEffect 24 CREATE_ITEM and
-- ItemSparse (all conjured), 1.60.1.71346. Create Healthstone is a script
-- (effect 77) that casts the rank's create spell for the talent rank, so its
-- items are all "Healthstone" items. Left out: Soulstone (placed on someone),
-- Spellstone / Firestone (worn in the off hand).
local CONJURED = {
  MAGE = {
    {
      key = "WATER",
      low = 5,
      -- 468766 left out (audit 2026-12-13): only item 231780 teaches it, and that
      -- item has no ItemSparse entry in 1.60.1.71346 (as Aspect of the Falcon).
      know = { 5504, 5505, 5506, 6127, 10138, 10139, 10140 },
      items = { 5350, 2288, 2136, 3772, 8077, 8078, 8079 },
    },
    {
      key = "FOOD",
      low = 5,
      know = { 587, 597, 990, 6129, 10144, 10145, 28612 },
      items = { 5349, 1113, 1114, 1487, 8075, 8076, 22895 },
    },
    { key = "MANA_GEM", know = { 759, 3552, 10053, 10054 }, items = { 5514, 5513, 8007, 8008 } },
  },
  WARLOCK = {
    {
      key = "HEALTHSTONE",
      know = { 6201, 6202, 5699, 11729, 11730 },
      items = { 5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013 },
    },
  },
}

-- Self buffs checked out of combat: a group is missing when one of its "know"
-- spells is known and none of its "auras" is on. label: a locale key for the
-- group, else the name of the highest known spell. Same sources as REAGENTS
-- plus SpellName (auras: every spell of these names).
-- blockers: buffs of other names that keep the group's buff out ("A more
-- powerful spell is already active", bug 2026-12-05): the scrolls of the same
-- stat - consumable subclass 4 with the class buff's EffectAura 29 and stat,
-- magic like it (game data 1.60.1.71309: Item, ItemXItemEffect, SpellEffect,
-- SpellCategories). Elixirs are potion class and stack. Every other blocker
-- is learned from the game's own error text (bounced casts, below).
-- camp: the camp element whose bonus excludes the buff (its description says
-- "Excludes 'Arcane Intellect'"; bug 2026-12-05): aura = the hidden bonus aura
-- (Do Not Display), element = the element's spell, whose name the "Camp
-- Benefits" tooltip shows in front of the bonus; label = that name where the
-- tooltip uses another one (game data 1.60.1.71309: Spell, SpellName deDE/enUS).
-- Blessings are left out: the paladin can still cast another one.
local SELF_BUFFS = {
  MAGE = {
    { -- Frost Armor / Ice Armor / Mage Armor
      know = { 168, 7300, 7301, 7302, 6117, 7320, 22782, 10219, 22783, 10220 },
      auras = {
        168,
        506,
        1200,
        6117,
        7300,
        7301,
        7302,
        7320,
        10219,
        10220,
        12544,
        12556,
        15784,
        18100,
        22782,
        22783,
        1283419,
      },
    },
    { -- Arcane Intellect / Arcane Brilliance
      know = { 1459, 1460, 1461, 10156, 10157, 23028 },
      auras = { 1459, 1460, 1461, 10156, 10157, 13326, 16876, 23028, 364161 },
      blockers = { 8096, 8097, 8098, 12176 }, -- Scroll of Intellect I-IV
      camp = { aura = 1229513, element = 1307251 }, -- Incense Candle
    },
  },
  PRIEST = {
    { -- Inner Fire
      know = { 588, 7128, 602, 1006, 10951, 10952 },
      auras = { 588, 602, 624, 1006, 1254, 7128, 10951, 10952 },
    },
    { -- Power Word: Fortitude / Prayer of Fortitude
      know = { 1243, 1244, 1245, 2791, 10937, 21562, 10938, 21564 },
      auras = { 1243, 1244, 1245, 2791, 10937, 10938, 10939, 10940, 13864, 21562, 21564, 23947, 23948, 450086 },
      blockers = { 8099, 8100, 8101, 12178 }, -- Scroll of Stamina I-IV
      camp = { aura = 1230124, element = 1307244, label = { deDE = "Sanitätskasten" } }, -- First Aid Kit
    },
  },
  DRUID = {
    { -- Mark of the Wild / Gift of the Wild
      know = { 1126, 5232, 6756, 5234, 8907, 9884, 21849, 9885, 21850 },
      camp = { aura = 1230653, element = 1307234 }, -- Enchanted Lute
      auras = {
        1126,
        5232,
        5234,
        5286,
        5287,
        6756,
        8907,
        8908,
        9884,
        9885,
        16878,
        21849,
        21850,
        24752,
        364163,
        1291335,
        1310503,
      },
    },
    { -- Thorns (feedback 2026-12-19; ranks 467-9910, skill 574, game data 1.60.1.71542;
      -- auras: every Thorns damage shield, EffectAura 15). Own switch (user
      -- 2026-12-19): a druid who keeps Thorns on the tank turns only this off.
      warn = "druid_thorns",
      know = { 467, 782, 1075, 8914, 9756, 9910 },
      auras = {
        467,
        782,
        1075,
        8914,
        9756,
        9910,
        15438,
        16877,
        21335,
        21337,
        22128,
        22351,
        22696,
        25640,
        25777,
        438294,
        1213813,
        1213816,
        1213834,
        1236308,
        1291338,
        1312955,
      },
    },
  },
  PALADIN = {
    { -- the auras (Devotion, Retribution, Concentration, resistances, Sanctity)
      label = "WARN_LABEL_AURA",
      know = {
        465,
        10290,
        7294,
        643,
        19746,
        10298,
        19876,
        10291,
        19888,
        10299,
        19891,
        1032,
        19895,
        19897,
        10300,
        19899,
        10292,
        19896,
        10301,
        19898,
        10293,
        19900,
      },
      auras = {
        465,
        643,
        1032,
        1876,
        7294,
        8258,
        8990,
        10290,
        10291,
        10292,
        10293,
        10298,
        10299,
        10300,
        10301,
        13008,
        17232,
        19746,
        19876,
        19888,
        19891,
        19895,
        19896,
        19897,
        19898,
        19899,
        19900,
        20218,
        420998,
        449669,
        463620,
        463621,
        1232703,
        1233344,
      },
    },
    { -- the blessings, also the greater ones
      label = "WARN_LABEL_BLESSING",
      know = {
        19740,
        19834,
        19742,
        20217,
        19835,
        19850,
        19836,
        19852,
        19837,
        19853,
        19838,
        25782,
        19854,
        25894,
        25290,
        25291,
        25898,
        25916,
        25918,
      },
      auras = {
        19740,
        19742,
        19834,
        19835,
        19836,
        19837,
        19838,
        19850,
        19852,
        19853,
        19854,
        20217,
        25290,
        25291,
        25782,
        25894,
        25898,
        25916,
        25918,
        26650,
        1213408,
      },
    },
    { -- Righteous Fury, 30 min (user request 2027-01-01): here only for "runs out";
      -- missing is the warning righteous_fury. Both only with a shield on.
      warn = "righteous_fury",
      shield = true,
      know = RIGHTEOUS_FURY,
      auras = RIGHTEOUS_FURY,
    },
  },
  SHAMAN = {
    { -- Lightning Shield
      know = { 324, 325, 905, 945, 8134, 10431, 10432 },
      auras = {
        324,
        325,
        905,
        945,
        8134,
        8788,
        10431,
        10432,
        12550,
        13585,
        15507,
        19514,
        20545,
        23551,
        23552,
        25020,
        26363,
        26364,
        26365,
        26366,
        26367,
        26369,
        26370,
        26545,
        27635,
        28820,
        28821,
        432143,
        432144,
        432145,
        432146,
        432147,
        432148,
        432149,
        466739,
        470743,
        470744,
        470745,
        470746,
        470748,
        470749,
        470753,
        1213479,
        1270462,
      },
    },
  },
  HUNTER = {
    { -- Trueshot Aura (feedback 2026-12-09: missing). Game data 1.60.1.71309: SpellName,
      -- SkillLineAbility 163 (Marksmanship), SpellLevels (25, 32, 40, 50, 60; 1299346 is the
      -- talent, TraitDefinition 134469), SpellEffect 65 / aura 124 on the caster.
      know = { 1299346, 1299348, 19506, 20905, 20906 },
      auras = { 1299346, 1299348, 19506, 20905, 20906 },
    },
  },
  WARLOCK = {
    { -- Demon Skin / Demon Armor (audit 2026-12-13, 1.60.1.71346: SkillLineAbility 354
      -- Demonology, levels 1 / 10 / 20 / 30 / 40 / 50 / 60, 30 minutes, aura on the
      -- caster). Fel Armor 403619 left out: AcquireMethod 3 (never learned).
      know = { 687, 696, 706, 1086, 11733, 11734, 11735 },
      auras = { 687, 696, 706, 1086, 11733, 11734, 11735 },
    },
  },
}

-- ---------------------------------------------------------------- readers

-- Each returns its value, or nil when the game does not say.

local function knowsAny(spells)
  local book = type(C_SpellBook) == "table" and C_SpellBook or {}
  if type(book.IsSpellKnown) ~= "function" then
    return nil
  end
  for _, spellID in ipairs(spells) do
    local known = call(book.IsSpellKnown, spellID)
    if isSecret(known) then
      return nil
    elseif known then
      return true
    end
  end
  return false
end

-- True when the player has the spell (talents too), false, nil when unknown.
local function hasSpell(spellID)
  local own = call(IsPlayerSpell, spellID)
  if isSecret(own) then
    return nil
  elseif own then
    return true
  end
  return knowsAny({ spellID })
end

-- True with the legacy talent Reagent Economy (as Flights.HasPerk: the spell
-- known, else one of its passives on); unknown counts as without.
local function hasReagentEconomy()
  local auras = type(C_UnitAuras) == "table" and C_UnitAuras or {}
  for _, spellID in ipairs(REAGENT_ECONOMY) do
    if hasSpell(spellID) then
      ns.Log.State("reagents", "economy", "spell", spellID, "via", "known")
      return true
    end
    local aura = call(auras.GetPlayerAuraBySpellID, spellID)
    if aura ~= nil and not isSecret(aura) then
      ns.Log.State("reagents", "economy", "spell", spellID, "via", "aura")
      return true
    end
  end
  ns.Log.State("reagents", "economy", "none")
  return false
end

-- The pet's state: "none", "dead", "alive", nil when unknown.
local function petState()
  local exists, dead = call(UnitExists, "pet"), call(UnitIsDead, "pet")
  if isSecret(exists) or isSecret(dead) then
    return nil
  elseif not exists then
    return "none"
  end
  return dead and "dead" or "alive"
end

-- A hidden aura reads as nil in combat: nil is "missing" only when readable.
local function auraHidden(spellID)
  local ask = type(C_Secrets) == "table" and C_Secrets.ShouldSpellAuraBeSecret or nil
  local hidden = call(ask, spellID)
  if isSecret(hidden) then
    return true
  elseif hidden ~= nil then
    return hidden == true
  end
  return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end
Warnings.auraHidden = auraHidden

local function hasAura(spells)
  local getAura = type(C_UnitAuras) == "table" and C_UnitAuras.GetPlayerAuraBySpellID or nil
  if type(getAura) ~= "function" then
    return nil
  end
  local unknown = false
  for _, spellID in ipairs(spells) do
    local aura = call(getAura, spellID)
    if isSecret(aura) then
      unknown = true
    elseif type(aura) == "table" then
      return true
    elseif auraHidden(spellID) then
      unknown = true
    end
  end
  if unknown then
    return nil
  end
  return false
end

local function itemCount(itemID)
  local item = type(C_Item) == "table" and C_Item or {}
  return num(call(item.GetItemCount, itemID))
end

-- Defensive Stance on: true / false, nil = unknown. Bug 2026-12-01: the stance
-- bar is no source - in talent build 2 Battle Stance read as Defensive Stance
-- through the form index and also through the bar's active slot. So the form
-- the game reports (GetShapeshiftFormID, form 18), else the stance's aura 71.
local function inDefensiveStance()
  local formID = call(GetShapeshiftFormID)
  if isSecret(formID) then
    return nil
  elseif type(GetShapeshiftFormID) == "function" then
    return num(formID) == DEFENSIVE_FORM
  end
  return hasAura(DEFENSIVE_STANCE)
end

local function readable(value)
  if isSecret(value) then
    return "<secret>"
  end
  return value
end

-- For /isistats debug: everything the game says about the stance.
function Warnings.StanceDebug()
  local parts = {
    "formID=" .. tostring(readable(call(GetShapeshiftFormID))),
    "form=" .. tostring(readable(call(GetShapeshiftForm))),
    "aura71=" .. tostring(hasAura(DEFENSIVE_STANCE)),
  }
  local count = num(call(GetNumShapeshiftForms)) or 0
  for i = 1, count do
    local _, active, _, spellID = call(GetShapeshiftFormInfo, i)
    parts[#parts + 1] = string.format("[%d] %s %s", i, tostring(readable(spellID)), tostring(readable(active)))
  end
  return table.concat(parts, " ")
end

-- The highest known spell of a list, nil for none or unknown.
local function bestKnown(spells)
  local book = type(C_SpellBook) == "table" and C_SpellBook or {}
  local best
  for _, spellID in ipairs(spells) do
    local known = call(book.IsSpellKnown, spellID)
    if isSecret(known) then
      return nil
    elseif known then
      best = spellID
    end
  end
  return best
end

local function spellName(spellID)
  local getName = type(C_Spell) == "table" and C_Spell.GetSpellName or nil
  return U.str(call(getName, spellID)) or ("#" .. spellID)
end

-- Item names the game is still loading: ITEM_DATA_LOAD_RESULT for one of
-- them updates the text (the event fires for every item the client loads).
local requested = {}
-- Names once read: the client drops an item it no longer holds (log 2026-12-15:
-- Rune of Portals at 0 read "#17032" and the name in turn, the changing text
-- brought the reagent notice back every 5 s).
local itemNames = {}

local function itemName(itemID)
  local item = type(C_Item) == "table" and C_Item or {}
  local name = itemNames[itemID] or U.str(call(item.GetItemNameByID, itemID))
  itemNames[itemID] = name
  if not name then
    requested[itemID] = true
    call(item.RequestLoadItemDataByID, itemID)
  end
  return name -- nil while loading: the warning waits (unknown) instead of "#17032"
end

-- A weapon (not a shield, off-hand item or fishing pole) in the slot, and
-- whether it has a temporary enchant (poison, imbue). nil when the game does
-- not say.
local FISHING_POLE = 20
local function weaponWithoutEnchant(slot, weaponSlot)
  local classID, subclassID = ns.Skills.itemTypeInSlot(slot)
  if classID ~= 2 or subclassID == FISHING_POLE then
    return false
  end
  local item = type(C_Item) == "table" and C_Item or {}
  local enchants = call(item.GetWeaponEnchantInfo, weaponSlot)
  if type(enchants) ~= "table" or isSecret(enchants) then
    return nil
  end
  for _, enchant in pairs(enchants) do
    if type(enchant) == "table" then
      local has = enchant.hasEnchant
      if isSecret(has) then
        return nil
      elseif has == true then
        return false
      end
    end
  end
  return true
end

-- ---------------------------------------------------------------- bounced casts

-- A self buff the game refuses with SPELL_FAILED_AURA_BOUNCED ("A more powerful
-- spell is already active") is kept out by a buff the player has: the group
-- counts as on then (bug 2026-12-05: Arcane Intellect "missing" under a scroll).
-- Which buff blocks is decided by the server, not in the game data. So at the
-- error the player's own buffs that are no class buff are the candidates: the
-- group counts as on while all of them last (aura instance IDs, this session),
-- and a single candidate is kept as the group's blocker by spell ID
-- (IsiStatsDB.buffBlockers[first know spell], cleared by /isistats reset).
local CAST_WINDOW = 1 -- seconds between the cast, its failure and the error text
local MAX_AURAS = 255
local GROUP_OF_SPELL = {} -- know spell -> its group
local CAMP_BENEFITS = 1229741 -- "Camp Benefits": shown with or without a blocking bonus
local CLASS_AURAS = { [CAMP_BENEFITS] = true } -- class buffs and camp benefits: never a learned blocker
for _, groups in pairs(SELF_BUFFS) do
  for _, group in ipairs(groups) do
    for _, spellID in ipairs(group.know) do
      GROUP_OF_SPELL[spellID] = group
    end
    for _, spellID in ipairs(group.auras) do
      CLASS_AURAS[spellID] = true
    end
  end
end
local covered = {} -- group -> aura instance IDs that kept its buff out
local lastCast -- { group, self = true / false / nil, at }
local bouncedAt
local handled -- { group, at } of the last cast weighed: its trailing FAILED is no new cast

local function clock()
  return type(GetTime) == "function" and GetTime() or 0
end

local function groupId(group)
  return tostring(group.know[1])
end

-- The spell IDs learned for a group (a list), nil for none.
local function learned(group)
  local db = type(IsiStatsDB) == "table" and IsiStatsDB or nil
  local byGroup = db and type(db.buffBlockers) == "table" and db.buffBlockers[groupId(group)]
  if type(byGroup) ~= "table" then
    return nil
  end
  local list = {}
  for spellID in pairs(byGroup) do
    list[#list + 1] = spellID
  end
  return #list > 0 and list or nil
end

local function remember(group, spellID)
  local db = type(IsiStatsDB) == "table" and IsiStatsDB or nil
  if not db then
    return
  end
  if type(db.buffBlockers) ~= "table" then
    db.buffBlockers = {}
  end
  local id = groupId(group)
  db.buffBlockers[id] = type(db.buffBlockers[id]) == "table" and db.buffBlockers[id] or {}
  db.buffBlockers[id][spellID] = true
end

-- true while every buff seen at the bounce is still on, nil when unreadable.
local function coveredByBounce(group)
  local ids = covered[group]
  if not ids then
    return false
  end
  local get = type(C_UnitAuras) == "table" and C_UnitAuras.GetAuraDataByAuraInstanceID or nil
  for _, id in ipairs(ids) do
    local aura = call(get, "player", id)
    if isSecret(aura) then
      return nil
    elseif type(aura) ~= "table" then
      covered[group] = nil
      return false
    end
  end
  return true
end

-- The group's camp bonus: true / false / nil. First the hidden bonus aura;
-- should the game not hand it to addons, the "Camp Benefits" tooltip, which
-- shows a line "<element>: ..." only while that bonus is on.
local function campOn(group)
  local camp = group.camp
  if not camp then
    return false
  end
  local direct = hasAura({ camp.aura })
  if direct then
    return true
  end
  local getAura = type(C_UnitAuras) == "table" and C_UnitAuras.GetPlayerAuraBySpellID or nil
  local benefits = call(getAura, CAMP_BENEFITS)
  if isSecret(benefits) then
    return nil
  elseif type(benefits) ~= "table" then
    -- The bonus only comes with the camp benefits: none there means none.
    if auraHidden(CAMP_BENEFITS) then
      return nil
    end
    return false
  end
  local instance = benefits.auraInstanceID
  local tooltips = type(C_TooltipInfo) == "table" and C_TooltipInfo or {}
  local tip = not isSecret(instance)
    and instance ~= nil
    and call(tooltips.GetUnitBuffByAuraInstanceID, "player", instance)
  if isSecret(tip) or type(tip) ~= "table" or type(tip.lines) ~= "table" then
    return nil
  end
  local locale = U.str(call(GetLocale))
  local label = camp.label and locale and camp.label[locale] or spellName(camp.element)
  for _, line in ipairs(tip.lines) do
    local text = type(line) == "table" and line.leftText or nil
    if isSecret(text) then
      return nil
    elseif type(text) == "string" and text:find(label .. ":", 1, true) then
      return true
    end
  end
  return false
end

-- The group's buff, a known blocker or a learned one: true / false / nil.
-- withBounce: also the buffs seen at a bounce in this session.
local function groupOn(group, withBounce)
  local unknown = false
  local lists = { group.auras, group.blockers or false, learned(group) or false }
  for _, list in ipairs(lists) do
    if list then
      local on = hasAura(list)
      if on then
        return true
      elseif on == nil then
        unknown = true
      end
    end
  end
  local camp = campOn(group)
  if camp then
    return true
  elseif camp == nil then
    unknown = true
  end
  if withBounce then
    local on = coveredByBounce(group)
    if on then
      return true
    elseif on == nil then
      unknown = true
    end
  end
  if unknown then
    return nil
  end
  return false
end

local function plain(value)
  if isSecret(value) then
    return nil
  end
  return value
end

-- Whether a cast went to the player: true / false / nil (unknown). target is
-- the name UNIT_SPELLCAST_SENT gives; without one the spell goes to the
-- player unless a friendly other unit is targeted.
local function castOnSelf(target)
  if isSecret(target) then
    return nil
  end
  if type(target) == "string" and target ~= "" then
    local me = U.str(call(UnitName, "player"))
    if not me then
      return nil
    end
    -- "Name", "Name-Realm", or "Name Realm" (log 2026-12-15, Arcane Intellect on self)
    return target == me or target:match("^([^%- ]+)[%- ]") == me
  end
  local exists = call(UnitExists, "target")
  if isSecret(exists) then
    return nil
  elseif not exists then
    return true
  end
  local isMe, friend = plain(call(UnitIsUnit, "target", "player")), plain(call(UnitIsFriend, "player", "target"))
  if isMe == nil or friend == nil then
    return nil
  end
  return isMe or not friend
end

local function learn(group)
  if groupOn(group, false) ~= false then
    return -- its buff is on (a bounce by a higher rank) or unreadable
  end
  local getByIndex = type(C_UnitAuras) == "table" and C_UnitAuras.GetAuraDataByIndex or nil
  local ids, spells = {}, {}
  for i = 1, MAX_AURAS do
    local aura = call(getByIndex, "player", i, "HELPFUL")
    if isSecret(aura) then
      return
    elseif type(aura) ~= "table" then
      break
    end
    local spellID, instance = aura.spellId, aura.auraInstanceID
    if isSecret(spellID) or isSecret(instance) then
      return -- unreadable: learn nothing
    end
    if type(spellID) == "number" and instance ~= nil and not CLASS_AURAS[spellID] then
      ids[#ids + 1] = instance
      spells[#spells + 1] = spellID
    end
  end
  if #ids == 0 then
    return
  end
  covered[group] = ids
  ns.Log.Add("bounce", "learned", "candidates", spells)
  if #spells == 1 then
    remember(group, spells[1])
  end
end

local function tryLearn()
  if not (lastCast and bouncedAt) then
    return
  end
  local now = clock()
  if now - lastCast.at > CAST_WINDOW or now - bouncedAt > CAST_WINDOW then
    return
  end
  local cast = lastCast
  lastCast, bouncedAt = nil, nil
  handled = { group = cast.group, at = now }
  ns.Log.Add("bounce", "weighed", "self", cast.self)
  if cast.self == true then
    learn(cast.group)
    Warnings.Update()
  end
end

local function groupOfSpell(spellID)
  if isSecret(spellID) then
    return nil
  end
  return GROUP_OF_SPELL[spellID]
end

-- Registered by Core: UNIT_SPELLCAST_* for the player, UI_ERROR_MESSAGE.
Warnings.CAST_EVENTS = {
  UNIT_SPELLCAST_SENT = "player",
  UNIT_SPELLCAST_FAILED = "player",
}
Warnings.ERROR_EVENT = "UI_ERROR_MESSAGE"

function Warnings.OnCastEvent(event, _, arg2, arg3, arg4)
  if event == "UNIT_SPELLCAST_SENT" then -- unit, target name, castGUID, spellID
    Warnings.OnCastSent(arg4)
    local group = groupOfSpell(arg4)
    lastCast = group and { group = group, self = castOnSelf(arg2), at = clock() } or nil
    if group and ns.Log.On() then
      ns.Log.Add(
        "bounce",
        "sent",
        "spell",
        arg4,
        "target",
        arg2,
        "self",
        lastCast.self,
        "missing",
        groupOn(group, false)
      )
    end
  elseif event == "UNIT_SPELLCAST_FAILED" then -- unit, castGUID, spellID
    local group = groupOfSpell(arg3)
    if not group then
      return
    end
    ns.Log.Add("bounce", "failed", "spell", arg3, "sentBefore", lastCast ~= nil)
    if handled and handled.group == group and clock() - handled.at <= CAST_WINDOW and not lastCast then
      return -- the failure of the cast just weighed (error text came first)
    end
    if not (lastCast and lastCast.group == group and clock() - lastCast.at <= CAST_WINDOW) then
      lastCast = { group = group, self = castOnSelf(nil), at = clock() } -- refused before it was sent
    end
    tryLearn()
  elseif event == Warnings.ERROR_EVENT then -- errorType, message
    local bounced = type(SPELL_FAILED_AURA_BOUNCED) == "string" and SPELL_FAILED_AURA_BOUNCED or nil
    if bounced and not isSecret(arg2) and arg2 == bounced then
      ns.Log.Add("bounce", "error text", "castBefore", lastCast ~= nil)
      bouncedAt = clock()
      tryLearn()
    end
  end
end

-- For /isistats debug: the learned blockers.
function Warnings.BlockerDebug()
  local db = type(IsiStatsDB) == "table" and IsiStatsDB or nil
  local parts = {}
  if db and type(db.buffBlockers) == "table" then
    for id, spells in pairs(db.buffBlockers) do
      if type(spells) == "table" then
        for spellID in pairs(spells) do
          parts[#parts + 1] = id .. ">" .. tostring(spellID)
        end
      end
    end
  end
  table.sort(parts)
  return #parts > 0 and table.concat(parts, " ") or "-"
end

-- What a click on a missing buff's icon casts (user request 2026-12-31): the
-- kind the player cast last on this character (Mage Armor or Ice Armor, which
-- blessing, imbue, poison per hand: IsiStatsCharDB.buffChoice), its highest
-- known rank; before any cast the highest known spell of the list.
local Click = {}
-- Group versions cost a reagent: never cast by a click (SpellName: Arcane
-- Brilliance, Prayer of Fortitude, Gift of the Wild, Greater Blessings).
Click.GROUP = {
  [23028] = true,
  [21562] = true,
  [21564] = true,
  [21849] = true,
  [21850] = true,
  [25782] = true,
  [25894] = true,
  [25898] = true,
  [25916] = true,
  [25918] = true,
}
-- Shaman imbues, each kind by rank (SkillLineAbility 373, 1.60.1.71542).
Click.IMBUES = {
  8024,
  8027,
  8030,
  16339,
  16341,
  16342, -- Flametongue
  8033,
  8038,
  10456,
  16355,
  16356, -- Frostbrand
  8232,
  8235,
  10486,
  16362, -- Windfury
  8017,
  8018,
  8019,
  10399,
  16314,
  16315,
  16316, -- Rockbiter (default: learned first)
}
-- Poison items per kind, best first, with the level each needs, and the spells
-- using them (ItemSparse, ItemEffect 1.60.1.71542).
Click.POISONS = {
  {
    label = "POISON_INSTANT",
    items = { 8928, 8927, 8926, 6950, 6949, 6947 },
    levels = { 60, 52, 44, 36, 28, 20 },
    spells = { 11340, 11339, 11338, 8688, 8686, 8679 },
  },
  {
    label = "POISON_DEADLY",
    items = { 20844, 8985, 8984, 2893, 2892 },
    levels = { 60, 54, 46, 38, 30 },
    spells = { 25351, 11356, 11355, 2824, 2823 },
  },
  {
    label = "POISON_WOUND",
    items = { 10922, 10921, 10920, 10918 },
    levels = { 56, 48, 40, 32 },
    spells = { 13227, 13226, 13225, 13219 },
  },
  {
    label = "POISON_CRIPPLING",
    items = { 3776, 3775 },
    levels = { 50, 20 },
    spells = { 11202, 3408 },
  },
  {
    label = "POISON_NUMBING",
    items = { 9186, 6951, 5237 },
    levels = { 52, 38, 24 },
    spells = { 11399, 8693, 5761 },
  },
}

function Click.entry(list, key)
  local cast = Click.spell(list, key)
  return { spell = cast or list[1], cast = cast }
end

-- The icons for bare weapons (main, off: bare or not; user request 2027-01-01:
-- every poison to choose from instead of one picked by the addon): one per kind
-- in the bags, its best rank the player can use, the kind last put on that hand
-- first. With both hands bare the left button takes the main hand, the right one
-- the off hand. The caption over the icons says which hand is bare and what a click
-- does (user feedback 2027-01-01: nobody saw that from the icons alone). No poison:
-- one icon per hand without a click.
function Click.poisonIcons(main, off)
  local MAIN, OFF = ns.Skills.SLOT_MAIN, ns.Skills.SLOT_OFF
  local slot = main and MAIN or OFF
  local both = main and off
  local icons = { caption = (both and L.POISON_BARE_BOTH) or (main and L.POISON_BARE_MAIN) or L.POISON_BARE_OFF }
  local last = num(Click.choices()["poison" .. slot])
  for index, kind in ipairs(Click.POISONS) do
    local item = Click.poisonItem(kind)
    if item then
      table.insert(icons, index == last and 1 or #icons + 1, {
        spell = POISONS[1],
        item = item,
        slot = slot,
        slot2 = both and OFF or nil,
        label = L[kind.label],
        hint = both and L.ICON_CLICK_POISON_BOTH or nil,
      })
    end
  end
  icons.clickText = both and L.POISON_CLICK_BOTH or L.POISON_CLICK_ONE
  if #icons == 0 then
    icons.clickText = L.ICON_NO_POISON
    if main then
      icons[1] = { spell = POISONS[1], slot = MAIN, label = L.MAIN_HAND_SHORT }
    end
    if off then
      icons[#icons + 1] = { spell = POISONS[1], slot = OFF, label = L.OFF_HAND_SHORT }
    end
  end
  return icons
end

function Click.choices()
  local db = type(IsiStatsCharDB) == "table" and IsiStatsCharDB or {}
  db.buffChoice = type(db.buffChoice) == "table" and db.buffChoice or {}
  return db.buffChoice
end

-- The spell to cast for a list of ranks and kinds; key: its place in the choices.
-- name: take this kind instead (the buff that is on and runs out).
function Click.spell(list, key, name)
  local chosen = not name and num(Click.choices()[key or ""]) or nil
  local chosenName = name or (chosen and spellName(chosen))
  local best, same
  for _, spellID in ipairs(list) do
    if not Click.GROUP[spellID] and knowsAny({ spellID }) then
      best = spellID
      if chosenName and (spellID == chosen or spellName(spellID) == chosenName) then
        same = spellID
      end
    end
  end
  return same or best
end

-- The best rank of a poison kind in the bags that the player's level allows.
function Click.poisonItem(kind)
  local level = num(call(UnitLevel, "player"))
  for i, itemID in ipairs(kind.items) do
    if (not level or level >= kind.levels[i]) and (itemCount(itemID) or 0) > 0 then
      return itemID
    end
  end
  return nil
end

local function contains(list, value)
  for _, entry in ipairs(list) do
    if entry == value then
      return true
    end
  end
  return false
end

-- Before a poison goes on (UNIT_SPELLCAST_SENT): which hand is bare.
function Click.sent(spellID)
  Click.bare = nil
  if isSecret(spellID) then
    return
  end
  for index, kind in ipairs(Click.POISONS) do
    if contains(kind.spells, spellID) then
      Click.bare = {
        kind = index,
        [ns.Skills.SLOT_MAIN] = weaponWithoutEnchant(ns.Skills.SLOT_MAIN, 0),
        [ns.Skills.SLOT_OFF] = weaponWithoutEnchant(ns.Skills.SLOT_OFF, 1),
      }
    end
  end
end

Warnings.OnCastSent = Click.sent

-- UNIT_SPELLCAST_SUCCEEDED (Core): remembers what the player cast on themselves.
function Warnings.OnCastDone(spellID)
  local _, classToken = call(UnitClass, "player")
  if isSecret(spellID) or isSecret(classToken) or type(C_Timer) ~= "table" or not C_Timer.After then
    return
  end
  local bare = Click.bare
  Click.bare = nil
  if contains(Click.IMBUES, spellID) then
    Click.choices().imbue = spellID
  elseif bare and contains(Click.POISONS[bare.kind].spells, spellID) then
    C_Timer.After(0.5, function()
      for slot, hand in pairs({ [ns.Skills.SLOT_MAIN] = 0, [ns.Skills.SLOT_OFF] = 1 }) do
        if bare[slot] == true and weaponWithoutEnchant(slot, hand) == false then
          Click.choices()["poison" .. slot] = bare.kind
        end
      end
    end)
  else
    for _, group in ipairs(SELF_BUFFS[classToken] or {}) do
      if not Click.GROUP[spellID] and contains(group.know, spellID) then
        C_Timer.After(0.5, function()
          if hasAura({ spellID }) then -- on the player, not on someone else
            Click.choices()["group" .. group.know[1]] = spellID
          end
        end)
      end
    end
  end
end

-- warnKey: only the groups with this "warn" field; nil = the groups without one.
local function selfBuffsCheck(classToken, warnKey)
  return function()
    local missing, spells = {}, {}
    for _, group in ipairs(SELF_BUFFS[classToken]) do
      local best = group.warn == warnKey and bestKnown(group.know)
      if best then
        local on = groupOn(group, true)
        if on == nil then
          return nil
        elseif not on then
          missing[#missing + 1] = group.label and L[group.label] or spellName(best)
          local cast = Click.spell(group.know, "group" .. group.know[1])
          spells[#spells + 1] = { spell = cast or best, cast = cast }
        end
      end
    end
    return #missing > 0 and string.format(L.WARN_BUFFS_MISSING_FMT, table.concat(missing, ", ")), nil, spells
  end
end

-- Self buffs about to run out (user request 2026-12-13: "Arcane Intellect
-- runs out in 5 min"): per group of SELF_BUFFS whose spell is known, its aura
-- with under soonLimit(duration) seconds left. Only auras that last longer than
-- EXPIRE_SOON (a 5 minute buff would warn at every cast; auras and aspects without
-- an end never do). The 30 s ticker in Core notices the time passing.
local EXPIRE_SOON = 300

-- User request 2027-01-01: a 10 minute buff (Thorns, Inner Fire, Lightning Shield)
-- warns in its last minute, the 30 and 60 minute ones in their last 5.
local function soonLimit(length)
  return length <= 600 and 60 or EXPIRE_SOON
end

local ICON_NOTICE = 20 -- seconds such a notice shows while "buffsStay" is off (time to click)

-- The ticker is too coarse for a limit of a minute: one look right at the
-- limit, planned when it comes before the next tick.
local TICK = 30
local plannedFor -- the expiration time the look is planned for

local function planLook(ends, seconds)
  if seconds > TICK + 5 or plannedFor == ends or type(C_Timer) ~= "table" or not C_Timer.After then
    return
  end
  plannedFor = ends
  C_Timer.After(seconds + 0.1, function()
    ns.Warnings.Update()
  end)
end

local function expiringCheck()
  local _, classToken = call(UnitClass, "player")
  local groups = not isSecret(classToken) and SELF_BUFFS[classToken]
  local getAura = type(C_UnitAuras) == "table" and C_UnitAuras.GetPlayerAuraBySpellID or nil
  if not groups or type(getAura) ~= "function" then
    return false
  end
  local now = clock()
  local names, icons = {}, {}
  for _, group in ipairs(groups) do
    if bestKnown(group.know) and (not group.shield or ns.Skills.hasShield()) then
      for _, spellID in ipairs(group.auras) do
        local aura = call(getAura, spellID)
        if isSecret(aura) then
          return nil
        elseif type(aura) == "table" then
          if isSecret(aura.expirationTime) or isSecret(aura.duration) then
            return nil
          end
          local ends, length = num(aura.expirationTime), num(aura.duration)
          local left = ends and ends > 0 and ends - now
          local soon = length and length > EXPIRE_SOON and soonLimit(length)
          if soon and soon < EXPIRE_SOON and left and left >= soon then
            planLook(ends, left - soon)
          end
          if soon and left and left > 0 and left < soon then
            local name = U.str(aura.name) or spellName(spellID)
            names[#names + 1] = name
            local cast = Click.spell(group.know, nil, name)
            icons[#icons + 1] = {
              spell = cast or spellID,
              cast = cast,
              label = string.format(L.ICON_EXPIRES_FMT, name, math.ceil(left / 60)),
            }
          end
          break -- one aura per group
        end
      end
    end
  end
  return #names > 0 and string.format(L.WARN_BUFFS_EXPIRING_FMT, table.concat(names, ", ")), nil, icons
end

-- ---------------------------------------------------------------- the list

-- One entry per warning; settings row, default (on for every class, user
-- decision 2026-11-22) and event handling follow.
--   key      alert key; the setting is "warn_" .. key - never rename it
--   class    optional class token, others neither get the row nor the text
--   classes  optional set of class tokens, instead of class
--   combat   true: only while in a fight
--   calm     true: only out of combat (buffs are prepared before the pull)
--   alive    true: not while dead or a ghost
--   delay    seconds the cause must last before the text appears (default 3;
--            the bags and auras are empty for a moment after loading screens;
--            `primary` ones 1, see delayOf)
--   silent   true: no warning sound when it appears
--   color    palette key of the card: "bad" (red) only for danger right now,
--            "warn" (default) for what should be fixed, "accent" for notes,
--            "good" for procs. It also sets the order on screen (Alerts.lua)
--   sticky   true: stays on screen without a sound while the cause lasts
--            (UI.SetAlert sticky; user request 2026-11-29)
--   primary  true: a buff nobody should set out without (user request
--            2026-12-31): sticky while the setting "buffsStay" is on (default),
--            else brief and repeated like the others (or its `notice`)
--   prepare  true: a `combat` one that also comes before the fight while
--            "buffsStay" is on
--   notice   seconds: shown once for this long while the cause lasts, then
--            hidden until the cause is gone and comes again (user decision
--            2026-11-27 for the weapon skill text: once per fight, briefly)
--   renotice true: a notice comes again when its text changes (bags: 2 free,
--            1 free, full; user decision 2026-11-27: 5 s)
--   session  true: a notice comes once per session, also when the cause goes
--            and comes back (a fight hides a calm one: it came back after every
--            fight). Profession: Warnings.OnTradeSkillShow shows it again for
--            the profession whose window opens (user decision 2026-12-06)
--   check()  text to show, false for none, nil when the game does not say;
--            second value true: it got serious (broken, none left), the card
--            turns red and shows at once; third value: spell IDs whose icons
--            stand for the text (user request 2026-12-31: icons, not text):
--            an ID or { spell, cast = spell ID a click casts, item + slot = a
--            click uses the item on that weapon, label = instead of the name }
-- Debuffs the player can remove ("dispel" warning, user request 2026-12-08:
-- only with a spell the character has learned). Spells per dispel type from
-- the game data (SpellEffect 38 Dispel on a friendly target or self, class
-- skill lines and self-only racials in SkillLineAbility, 1.60.1.71309):
-- Mage Remove Lesser Curse; Priest Dispel Magic, Cure / Abolish Disease;
-- Druid Remove Curse, Cure / Abolish Poison; Paladin Purify, Cleanse; Shaman
-- Cure Poison, Cure Disease; Dwarf Stoneform; Orc Shatter Curse.
local DISPEL_SECONDS = 4
local DISPEL_TYPES = { "Magic", "Curse", "Disease", "Poison" }
local DISPEL_SPELLS = {
  Magic = { 527, 988, 4987 },
  Curse = { 475, 2782, 1299026 },
  Disease = { 528, 552, 1152, 4987, 2870, 20594 },
  Poison = { 8946, 2893, 1152, 4987, 526, 20594 },
}

-- "Gift, Fluch" for the debuffs of a type the player can remove; the bare
-- text when the types are hidden (combat) and the game's own "HARMFUL|RAID"
-- list (harmful auras the player can dispel, AuraUtil.AuraFilters) has one
-- while the player knows such a spell; false for none, nil when unknown.
local function dispelText()
  local can, any, unknown = {}, false, false
  for kind, spells in pairs(DISPEL_SPELLS) do
    local known = knowsAny(spells)
    if known == nil then
      unknown = true
    end
    can[kind] = known
    any = any or known == true
  end
  if not any then
    return not unknown and false or nil
  end
  local auras = type(C_UnitAuras) == "table" and C_UnitAuras or {}
  local ids = call(auras.GetUnitAuraInstanceIDs, "player", "HARMFUL")
  if isSecret(ids) or type(ids) ~= "table" then
    return nil
  end
  local found, hidden = {}, false
  for _, id in ipairs(ids) do
    local aura = not isSecret(id) and call(auras.GetAuraDataByAuraInstanceID, "player", id) or nil
    local kind = type(aura) == "table" and not isSecret(aura) and aura.dispelName or nil
    if isSecret(aura) or isSecret(kind) then
      hidden = true
    elseif type(kind) == "string" and can[kind] then
      found[kind] = true
    end
  end
  local names = {}
  for _, kind in ipairs(DISPEL_TYPES) do
    if found[kind] then
      names[#names + 1] = L["DISPEL_" .. kind:upper()]
    end
  end
  ns.Log.State("dispel", "read", "debuffs", #ids, "found", found, "hidden", hidden)
  if #names > 0 then
    return string.format(L.WARN_DISPEL_FMT, table.concat(names, ", "))
  end
  if not hidden then
    return false
  end
  local raid = call(auras.GetUnitAuraInstanceIDs, "player", "HARMFUL|RAID")
  ns.Log.State("dispel", "raidList", "list", type(raid) == "table" and not isSecret(raid) and #raid or raid)
  if isSecret(raid) or type(raid) ~= "table" then
    return nil
  end
  return #raid > 0 and L.WARN_DISPEL or false
end

-- The highest known rank of `spells` casts at once ("cast") or for free
-- ("cost"): true / false, nil = unknown; false when no rank is known.
local function nextCastFree(spells, read)
  local spell = type(C_Spell) == "table" and C_Spell or {}
  for _, spellID in ipairs(spells) do
    local known = knowsAny({ spellID })
    if known == nil then
      return nil
    elseif known then
      if read == "cast" then
        local info = call(spell.GetSpellInfo, spellID)
        local cast = type(info) == "table" and not isSecret(info) and num(info.castTime) or nil
        if cast == nil then
          return nil
        end
        return cast == 0
      end
      local costs = call(spell.GetSpellPowerCost, spellID)
      -- no cost list, or an empty one (not loaded): unknown, never "free"
      if type(costs) ~= "table" or isSecret(costs) or #costs == 0 then
        return nil
      end
      for _, cost in ipairs(costs) do
        local amount = type(cost) == "table" and not isSecret(cost) and num(cost.cost) or nil
        if amount == nil then
          return nil
        elseif amount > 0 then
          return false
        end
      end
      return true
    end
  end
  return false
end

-- A PROCS entry on: true / false, nil = unknown. A hidden aura (combat) falls
-- back to the reference spell's cast time or cost (see PROCS).
local function procOn(proc)
  local on = hasAura(proc.auras)
  if on ~= nil then
    ns.Log.State("proc", proc.auras[1], "aura", on)
    return on
  end
  on = nextCastFree(proc.spells, proc.read)
  local other
  if on and proc.unless then
    other = nextCastFree(proc.unless, "cost")
  end
  ns.Log.State("proc", proc.auras[1], "aura", "hidden", "read", proc.read, "free", on, "unlessFree", other)
  if on and proc.unless then
    if other == nil then
      return nil
    end
    return not other
  end
  return on
end

-- User request 2026-12-10: a proc on screen while it is on, green, without a
-- sound. Unknown counts as off: a card must never stay up after the proc was
-- used while the aura is hidden.
-- The proc's icon with a call to act under it (user request 2026-12-31:
-- "FREIZAUBER - JETZT").
local function procIcon(key)
  local aura = PROCS[key].auras[1]
  local label = key:find("^clearcast_") and L.PROC_FREE_NOW or string.format(L.PROC_NOW_FMT, spellName(aura))
  return { spell = aura, label = label, color = "good" }
end

local function procWarning(key, class)
  return {
    key = key,
    class = class,
    alive = true,
    delay = 0,
    sticky = true,
    silent = true,
    color = "good",
    check = function()
      return procOn(PROCS[key]) and L["WARN_" .. key:upper()] or false, nil, { procIcon(key) }
    end,
  }
end

Warnings.LIST = {
  {
    key = "shards",
    class = "WARLOCK",
    check = function()
      local knows = knowsAny(SHARD_SPELLS)
      if not knows then
        return knows
      end
      local count = itemCount(SOUL_SHARD)
      return count and count <= SHARDS_LOW and string.format(L.WARN_SHARDS_FMT, count), count == 0
    end,
  },
  {
    key = "ammo",
    class = "HUNTER",
    check = function()
      local classID, subclassID = ns.Skills.itemTypeInSlot(ns.Skills.SLOT_RANGED)
      if classID ~= 2 or not AMMO_WEAPONS[subclassID] then
        return false
      end
      local count = num(call(GetInventoryItemCount, "player", SLOT_AMMO))
      return count and count <= AMMO_LOW and string.format(L.WARN_AMMO_FMT, count), count == 0
    end,
  },
  { -- User request 2026-12-09: Cheetah / Pack on -> a calm hint, not a warning
    -- (in combat the red "aspect" warning takes over). Once for 5 s when it goes on.
    key = "aspect_info",
    class = "HUNTER",
    calm = true,
    alive = true,
    delay = 0,
    silent = true,
    color = "accent",
    notice = 5,
    renotice = true,
    check = function()
      local unknown = false
      for _, spellID in ipairs(DAZE_ASPECTS) do
        local on = hasAura({ spellID })
        if on then
          return string.format(L.WARN_ASPECT_INFO_FMT, spellName(spellID))
        elseif on == nil then
          unknown = true
        end
      end
      if unknown then
        return nil
      end
      return false
    end,
  },
  { -- User request 2026-12-09: the hawk reminder always comes while the hawk is
    -- off (also with Cheetah / Pack on), only not while the monkey is on; once the
    -- hawk is learned.
    key = "aspect_hawk",
    primary = true,
    class = "HUNTER",
    alive = true,
    color = "warn",
    check = function()
      local knows = knowsAny(HAWK_ASPECTS)
      if not knows then
        return knows
      end
      local fine = hasAura(FINE_ASPECTS)
      if fine == nil then
        return nil
      end
      return not fine and L.WARN_ASPECT_HAWK_TEXT, nil, { Click.entry(HAWK_ASPECTS, "hawk") }
    end,
  },
  {
    key = "aspect",
    color = "bad",
    class = "HUNTER",
    combat = true,
    delay = 0,
    check = function()
      local on = hasAura(DAZE_ASPECTS)
      return on and L.WARN_ASPECT_TEXT or on
    end,
  },
  {
    key = "pet_happy",
    class = "HUNTER",
    check = function()
      -- HasPetUI and GetPetHappiness can still report a dismissed pet; the
      -- game only shows the mood on the pet frame, i.e. while the pet is out.
      local _, isHunterPet = call(HasPetUI)
      local out, dead = call(UnitExists, "pet"), call(UnitIsDead, "pet")
      if isSecret(isHunterPet) or isSecret(out) or isSecret(dead) then
        return nil
      elseif not isHunterPet or not out or dead then
        return false
      end
      local api = type(C_PetInfo) == "table" and C_PetInfo or {}
      local happiness = num(call(api.GetPetHappiness))
      if not happiness then
        return nil
      end
      if happiness >= PET_HAPPY then
        return false
      end
      return happiness <= 1 and L.WARN_PET_MAD or L.WARN_PET_CONTENT, happiness <= 1
    end,
  },
  {
    key = "pet_missing",
    color = "bad",
    class = "HUNTER",
    combat = true,
    delay = 0,
    check = function()
      local knows = knowsAny(CALL_PET)
      if not knows then
        return knows
      end
      local lone = hasSpell(LONE_WOLF)
      if lone == nil then
        return nil
      elseif lone then
        return false -- plays without a pet on purpose (audit 2026-12-13)
      end
      local exists, dead = call(UnitExists, "pet"), call(UnitIsDead, "pet")
      if isSecret(exists) or isSecret(dead) then
        return nil
      elseif not exists then
        return L.WARN_PET_MISSING
      end
      return dead and L.WARN_PET_DEAD or false
    end,
  },
  {
    key = "battle_shout",
    primary = true,
    class = "WARRIOR",
    combat = true,
    check = function()
      local knows = knowsAny(BATTLE_SHOUT)
      if not knows then
        return knows
      end
      local on = hasAura(BATTLE_SHOUT)
      if on == nil then
        return nil
      end
      return not on and L.WARN_BATTLE_SHOUT, nil, { BATTLE_SHOUT[1] }
    end,
  },
  {
    key = "def_shield",
    color = "bad",
    class = "WARRIOR",
    check = function()
      local on = inDefensiveStance()
      if on == nil then
        return nil
      end
      return on and not ns.Skills.hasShield() and L.WARN_DEF_SHIELD
    end,
  },
  {
    key = "poison",
    primary = true,
    class = "ROGUE",
    alive = true,
    check = function()
      local knows = knowsAny(POISONS)
      if not knows then
        return knows
      end
      local main = weaponWithoutEnchant(ns.Skills.SLOT_MAIN, 0)
      local off = weaponWithoutEnchant(ns.Skills.SLOT_OFF, 1)
      if main == nil or off == nil then
        return nil
      end
      if not main and not off then
        return false
      end
      return L.WARN_POISON, nil, Click.poisonIcons(main, off)
    end,
  },
  {
    key = "imbue",
    primary = true,
    prepare = true,
    class = "SHAMAN",
    combat = true,
    alive = true,
    check = function()
      local knows = knowsAny(ROCKBITER)
      if not knows then
        return knows
      end
      local main = weaponWithoutEnchant(ns.Skills.SLOT_MAIN, 0)
      if main == nil then
        return nil
      end
      return main and L.WARN_IMBUE, nil, { Click.entry(Click.IMBUES, "imbue") }
    end,
  },
  {
    key = "mage_buffs",
    primary = true,
    class = "MAGE",
    calm = true,
    alive = true,
    check = selfBuffsCheck("MAGE"),
  },
  {
    key = "priest_buffs",
    primary = true,
    class = "PRIEST",
    calm = true,
    alive = true,
    check = selfBuffsCheck("PRIEST"),
  },
  {
    key = "druid_buffs",
    primary = true,
    class = "DRUID",
    calm = true,
    alive = true,
    check = selfBuffsCheck("DRUID"),
  },
  {
    key = "druid_thorns",
    primary = true,
    class = "DRUID",
    calm = true,
    alive = true,
    check = selfBuffsCheck("DRUID", "druid_thorns"),
  },
  {
    key = "paladin_buffs",
    primary = true,
    class = "PALADIN",
    calm = true,
    alive = true,
    check = selfBuffsCheck("PALADIN"),
  },
  {
    key = "shaman_buffs",
    primary = true,
    class = "SHAMAN",
    calm = true,
    alive = true,
    check = selfBuffsCheck("SHAMAN"),
  },
  {
    key = "hunter_buffs",
    primary = true,
    class = "HUNTER",
    calm = true,
    alive = true,
    check = selfBuffsCheck("HUNTER"),
  },
  {
    key = "warlock_buffs",
    primary = true,
    class = "WARLOCK",
    calm = true,
    alive = true,
    check = selfBuffsCheck("WARLOCK"),
  },
  {
    -- Soul Link talent while a demon is out (user decision 2026-12-13).
    key = "soul_link",
    primary = true,
    class = "WARLOCK",
    calm = true,
    alive = true,
    check = function()
      local knows = hasSpell(SOUL_LINK)
      if not knows then
        return knows
      end
      local state = petState()
      if state ~= "alive" then
        return state and false
      end
      local on = hasAura(SOUL_LINK_AURA)
      if on == nil then
        return nil
      end
      return not on and string.format(L.WARN_BUFFS_MISSING_FMT, spellName(SOUL_LINK)),
        nil,
        { { spell = SOUL_LINK, cast = SOUL_LINK } }
    end,
  },
  {
    -- No demon in combat (user decision 2026-12-13), like the hunter's pet;
    -- not after Demonic Sacrifice.
    key = "demon_missing",
    color = "bad",
    class = "WARLOCK",
    combat = true,
    delay = 0,
    check = function()
      local knows = knowsAny(SUMMON_DEMON)
      if not knows then
        return knows
      end
      local state = petState()
      if state == nil then
        return nil
      elseif state == "alive" then
        return false
      end
      local on = hasAura(SACRIFICE)
      if on ~= nil then
        sacrificed = on
      end
      if sacrificed then
        return false
      end
      return state == "dead" and L.WARN_DEMON_DEAD or L.WARN_DEMON_MISSING
    end,
  },
  {
    -- Yellow, silent, 10 s once per buff run; again when another one joins.
    key = "buffs_expiring",
    primary = true,
    classes = {
      MAGE = true,
      PRIEST = true,
      DRUID = true,
      PALADIN = true,
      SHAMAN = true,
      HUNTER = true,
      WARLOCK = true,
    },
    notice = ICON_NOTICE,
    renotice = true,
    -- the auras are hidden in combat (read as "none running out"): a fight
    -- pauses it, else the notice came again after every pull (log 2026-12-15)
    calm = true,
    alive = true,
    silent = true,
    color = "warn",
    check = expiringCheck,
  },
  {
    key = "righteous_fury",
    primary = true,
    class = "PALADIN",
    alive = true,
    check = function()
      if not bestKnown(RIGHTEOUS_FURY) or not ns.Skills.hasShield() then
        return false
      end
      local on = hasAura(RIGHTEOUS_FURY)
      if on == nil then
        return nil
      end
      return not on and string.format(L.WARN_BUFFS_MISSING_FMT, spellName(RIGHTEOUS_FURY[1])),
        nil,
        { Click.entry({ RIGHTEOUS_FURY[1] }, "fury") }
    end,
  },
  {
    -- Defensive (user request 2026-12-08, it came too often): one brief
    -- notice when a reagent gets low, again only when one runs out or another
    -- one gets low (the text holds no counts, so using one changes nothing),
    -- and again after restocking only once it is low again.
    key = "reagents",
    classes = { ROGUE = true, MAGE = true, PRIEST = true, DRUID = true, PALADIN = true, SHAMAN = true },
    notice = REAGENT_SECONDS,
    renotice = true,
    check = function()
      local _, classToken = call(UnitClass, "player")
      local families = not isSecret(classToken) and REAGENTS[classToken]
      if not families then
        return false
      end
      local book = type(C_SpellBook) == "table" and C_SpellBook or {}
      local needed, order = {}, {}
      for _, family in ipairs(families) do
        local item
        for _, rank in ipairs(family) do
          local known = call(book.IsSpellKnown, rank[1])
          if isSecret(known) then
            return nil
          elseif known then
            item = rank[2]
          end
        end
        if item and not needed[item] then
          needed[item] = true
          order[#order + 1] = item
        end
      end
      local low = {}
      local economy = hasReagentEconomy()
      for _, item in ipairs(order) do
        -- skipped: a reagent replaced by a needed one (portals over teleports)
        -- and with Reagent Economy every reagent it makes free
        local skip = needed[REAGENT_REPLACED_BY[item]] or (economy and not REAGENT_NOT_FREE[item])
        local count = skip and REAGENT_LOW + 1 or itemCount(item)
        local name = count and count <= REAGENT_LOW and itemName(item)
        if not count or (count <= REAGENT_LOW and not name) then
          return nil
        elseif count == 0 then
          low[#low + 1] = string.format(L.WARN_REAGENT_EMPTY_FMT, name)
        elseif count <= REAGENT_LOW then
          low[#low + 1] = name
        end
      end
      return #low > 0 and string.format(L.WARN_REAGENTS_FMT, table.concat(low, ", "))
    end,
  },
  {
    -- Conjured items (user request 2026-12-13): "Conjure: no water, low food".
    -- Like the reagents a brief notice, again only when the text changes (one
    -- runs out, another gets low); eating or drinking changes nothing.
    key = "conjured",
    primary = true,
    calm = true, -- nothing to conjure in a fight
    classes = { MAGE = true, WARLOCK = true },
    notice = ICON_NOTICE,
    renotice = true,
    alive = true,
    check = function()
      local _, classToken = call(UnitClass, "player")
      local families = not isSecret(classToken) and CONJURED[classToken]
      if not families then
        return false
      end
      local parts, icons = {}, {}
      for _, family in ipairs(families) do
        local known = knowsAny(family.know)
        if known == nil then
          return nil
        elseif known then
          local count = 0
          for _, item in ipairs(family.items) do
            local n = itemCount(item)
            if not n then
              return nil
            end
            count = count + n
          end
          if count == 0 then
            parts[#parts + 1] = L["CONJ_" .. family.key .. "_NONE"]
          elseif family.low and count < family.low then
            parts[#parts + 1] = L["CONJ_" .. family.key .. "_LOW"]
          end
          if #parts > #icons then
            local cast = Click.spell(family.know)
            icons[#icons + 1] =
              { spell = cast or family.know[1], cast = cast, label = parts[#parts], hint = L.ICON_CLICK_CONJURE }
          end
        end
      end
      return #parts > 0 and string.format(L.WARN_CONJURED_FMT, table.concat(parts, ", ")), nil, icons
    end,
  },
  {
    key = "bags",
    notice = 5,
    renotice = true,
    check = function()
      local api = type(C_Container) == "table" and C_Container or {}
      local free, known = 0, false
      for bag = BAG_FIRST, BAG_LAST do
        local slots = num(call(api.GetContainerNumSlots, bag))
        if slots and slots > 0 then
          local count, family = call(api.GetContainerNumFreeSlots, bag)
          count, family = num(count), num(family)
          if not count then
            return nil
          end
          if (family or 0) == 0 then -- profession bags take only their own goods
            free, known = free + count, true
          end
        end
      end
      if not known then
        return nil
      end
      return free <= BAGS_LOW
        and (free == 0 and L.WARN_BAGS_FULL or free == 1 and L.WARN_BAGS_ONE or string.format(L.WARN_BAGS_FMT, free))
    end,
  },
  {
    key = "talents",
    color = "accent",
    calm = true,
    check = function()
      local api = type(C_ClassTalents) == "table" and C_ClassTalents.HasUnspentTalentPoints
      local has, classPoints, specPoints = call(api)
      if type(has) ~= "boolean" or isSecret(has) then
        return nil
      end
      if not has then
        return false
      end
      local count = (num(classPoints) or 0) + (num(specPoints) or 0)
      if count == 1 then
        return L.WARN_TALENTS_ONE
      end
      return count > 0 and string.format(L.WARN_TALENTS_FMT, count) or L.WARN_TALENTS_TEXT
    end,
  },
  {
    key = "skillup",
    combat = true,
    delay = 0,
    silent = true,
    color = "warn",
    notice = SKILLUP_SECONDS,
    -- User request 2026-11-28 (it came at every pull): each weapon skill is
    -- named once per login, in its first fight; another weapon once more.
    check = function()
      local t = type(GetTime) == "function" and GetTime() or 0
      if skillupHint and t < skillupHint.ends then
        return skillupHint.text -- the one being shown right now
      end
      skillupHint = nil
      local told = skillupTold()
      if not told then
        return nil
      end
      local Skills = ns.Skills
      local seen, parts, ids = {}, {}, {}
      for _, slot in ipairs({ Skills.SLOT_MAIN, Skills.SLOT_OFF, Skills.SLOT_RANGED }) do
        local id = Skills.skillForSlot(slot)
        if id and not seen[id] then
          seen[id] = true
          local s = ns.Data.GetSkill(id)
          if not s or not s.max then
            return nil
          end
          if s.max - s.rank > SKILL_GAP and not told[id] then
            parts[#parts + 1] = string.format("%s %d/%d", s.name, s.rank, s.max)
            ids[#ids + 1] = id
          end
        end
      end
      if #parts == 0 then
        return false
      end
      local text = string.format(L.WARN_SKILLUP_FMT, table.concat(parts, ", "))
      if peeking then
        return text
      end
      for _, id in ipairs(ids) do
        told[id] = true
      end
      skillupHint = { text = text, ends = t + SKILLUP_SECONDS }
      return text
    end,
  },
  {
    key = "profession",
    color = "accent",
    calm = true,
    notice = PROFESSION_SECONDS,
    session = true,
    check = function()
      local t = clock()
      if professionHint and t < professionHint.ends then
        return professionHint.text -- the window's profession, shown right now
      end
      professionHint = nil
      return professionText()
    end,
  },
  {
    key = "skill_bag",
    calm = true,
    silent = true,
    color = "warn",
    delay = 0,
    notice = BAG_HINT_SECONDS,
    -- User decision 2026-11-27: must never nag. Each weapon is named once per
    -- character, ever (IsiStatsCharDB.bagHinted[skill line] = true).
    check = function()
      local t = type(GetTime) == "function" and GetTime() or 0
      if bagHint and t < bagHint.ends then
        return bagHint.text -- the one being shown right now
      end
      bagHint = nil
      local told = type(IsiStatsCharDB) == "table" and IsiStatsCharDB
      if not told then
        return nil
      end
      told.bagHinted = type(told.bagHinted) == "table" and told.bagHinted or {}
      local Skills = ns.Skills
      local equipped = false
      for _, slot in ipairs({ Skills.SLOT_MAIN, Skills.SLOT_OFF, Skills.SLOT_RANGED }) do
        local id = Skills.skillForSlot(slot)
        if id then
          local s = ns.Data.GetSkill(id)
          if not s or not s.max then
            return nil
          end
          if s.max - s.rank > SKILL_GAP then
            return false -- an equipped weapon still rises
          end
          equipped = true
        end
      end
      if not equipped then
        return false
      end
      local api = type(C_Container) == "table" and C_Container or {}
      local item = type(C_Item) == "table" and C_Item or {}
      local seen, parts, ids = {}, {}, {}
      for bag = BAG_FIRST, BAG_LAST do
        for slot = 1, num(call(api.GetContainerNumSlots, bag)) or 0 do
          local info = call(api.GetContainerItemInfo, bag, slot)
          local itemID = type(info) == "table" and num(info.itemID)
          if itemID then
            local _, _, _, _, _, classID, subclassID = call(item.GetItemInfoInstant or GetItemInfoInstant, itemID)
            local id = num(classID) == 2 and Skills.SUBCLASS_SKILL[num(subclassID)]
            if id and not seen[id] and not told.bagHinted[id] then
              seen[id] = true
              local s = ns.Data.GetSkill(id)
              if s and s.max and s.max - s.rank > SKILL_GAP then
                parts[#parts + 1] = string.format("%s %d/%d", s.name, s.rank, s.max)
                ids[#ids + 1] = id
              end
            end
          end
        end
      end
      if #parts == 0 then
        return false
      end
      local text = string.format(L.WARN_SKILL_BAG_FMT, table.concat(parts, ", "))
      if peeking then
        return text
      end
      for _, id in ipairs(ids) do
        told.bagHinted[id] = true
      end
      bagHint = { text = text, ends = t + BAG_HINT_SECONDS }
      return text
    end,
  },
  {
    -- User request 2026-11-29: on screen, without a sound, until it is gone.
    key = "res_sickness",
    delay = 0,
    sticky = true,
    silent = true,
    color = "warn",
    check = function()
      local on = hasAura(RES_SICKNESS)
      return on and L.WARN_RES_SICKNESS or on
    end,
  },
  procWarning("shadow_trance", "WARLOCK"),
  procWarning("clearcast_mage", "MAGE"),
  procWarning("missile_barrage", "MAGE"),
  procWarning("clearcast_shaman", "SHAMAN"),
  procWarning("clearcast_druid", "DRUID"),
  procWarning("holy_purpose", "PRIEST"),
  {
    key = "durability",
    check = function()
      local worst = 0
      for index = 1, ALERT_SLOTS do
        local status = num(call(GetInventoryAlertStatus, index))
        if status and status > worst then
          worst = status
        end
      end
      if type(GetInventoryAlertStatus) ~= "function" then
        return nil
      end
      return worst >= 2 and L.WARN_GEAR_BROKEN or worst == 1 and L.WARN_GEAR_LOW, worst >= 2
    end,
  },
  {
    -- User request 2026-12-08: a debuff on the player that the player can
    -- remove with a learned spell (dispelText). Briefly, again for a new type
    -- or the next one once all are gone. Not checked in game.
    key = "dispel",
    alive = true,
    delay = 0,
    notice = DISPEL_SECONDS,
    renotice = true,
    color = "warn",
    check = function()
      return dispelText()
    end,
  },
}

-- Events after which a warning can change (UNIT_AURA comes from Core's
-- player-only registration). UNIT_EVENTS: event -> unit.
Warnings.EVENTS = {
  BAG_UPDATE_DELAYED = true,
  SPELLS_CHANGED = true,
  LOADING_SCREEN_DISABLED = true,
  PLAYER_ENTERING_WORLD = true,
  PLAYER_EQUIPMENT_CHANGED = true,
  PLAYER_REGEN_DISABLED = true,
  PLAYER_REGEN_ENABLED = true,
  UPDATE_SHAPESHIFT_FORM = true,
  UPDATE_SHAPESHIFT_FORMS = true,
  UPDATE_INVENTORY_ALERTS = true,
  PET_UI_UPDATE = true,
  UNIT_AURA = true,
  WEAPON_ENCHANT_CHANGED = true,
  TRAIT_CONFIG_UPDATED = true,
  PLAYER_LEVEL_UP = true,
  CHARACTER_POINTS_CHANGED = true,
  SKILL_LINES_CHANGED = true,
}
Warnings.UNIT_EVENTS = {
  UNIT_PET = "player",
  UNIT_HAPPINESS = "pet",
  UNIT_INVENTORY_CHANGED = "player",
}

local DEFAULT_DELAY = 3
-- Missing class buffs show faster (user request 2026-12-31), except right after
-- a loading screen, when the auras are empty for a moment.
local BUFF_DELAY = 1
local LOADING_CALM = 5 -- seconds after a loading screen with the default delay
local loadedAt

-- Login, start and end of a loading screen (Core).
function Warnings.OnLoading()
  loadedAt = clock()
end

local function delayOf(warning)
  if warning.primary and not (loadedAt and clock() - loadedAt < LOADING_CALM) then
    return BUFF_DELAY
  end
  return warning.delay or DEFAULT_DELAY
end

function Warnings.OptionId(warning)
  return "warn_" .. warning.key
end

local function forClass(warning, classToken)
  if warning.classes then
    return warning.classes[classToken] == true
  end
  return not warning.class or warning.class == classToken
end

-- For the settings list: an unknown class lists everything.
function Warnings.AppliesTo(warning, classToken)
  return classToken == nil or forClass(warning, classToken)
end

local function playerClass()
  local _, classToken = call(UnitClass, "player")
  if isSecret(classToken) then
    return nil
  end
  return classToken
end

-- A primary buff's text stays on screen (setting "buffsStay").
local function stays(warning)
  return warning.primary == true and ns.GetBuffsStay()
end

-- What the warning says right now: text, false or nil (unknown); and whether
-- it is serious (see check above).
function Warnings.Check(warning, classToken)
  if not forClass(warning, classToken) then
    return false
  end
  local inFight = ns.IsInFight()
  if warning.combat and not inFight and not (warning.prepare and stays(warning)) then
    return false
  elseif warning.calm and inFight then
    return false
  end
  if warning.alive then
    local dead = call(UnitIsDeadOrGhost, "player")
    if isSecret(dead) then
      return nil
    elseif dead then
      return false
    end
  end
  return warning.check()
end

-- The check's answer for /isistats debug and the test log's dump: no gates,
-- and nothing counts as shown (once-only hints stay for the player).
function Warnings.Peek(warning)
  peeking = true
  local ok, result = pcall(warning.check)
  peeking = false
  if not ok then
    return "error"
  end
  return result
end

local pending = {} -- key -> run of the timer that may show it
local noticeEnd = {} -- key -> GetTime() when a `notice` warning is hidden again
local noticeText = {} -- key -> the text that notice was shown with
local runs = 0

-- The icons of these spells, nil when the game does not name every one (then
-- the text shows).
local function iconsOf(spells)
  if type(spells) ~= "table" or #spells == 0 then
    return nil
  end
  local getTexture = type(C_Spell) == "table" and C_Spell.GetSpellTexture or nil
  local getItemIcon = type(C_Item) == "table" and C_Item.GetItemIconByID or nil
  local icons, parts = {}, {}
  for i, entry in ipairs(spells) do
    entry = type(entry) == "table" and entry or { spell = entry }
    local texture = entry.item and num(call(getItemIcon, entry.item)) or num(call(getTexture, entry.spell))
    if not texture then
      return nil
    end
    local icon = {
      texture = texture,
      name = entry.label or spellName(entry.spell),
      spell = entry.spell,
      cast = entry.cast,
      item = entry.item,
      slot = entry.slot,
      slot2 = entry.slot2,
      color = entry.color,
      hint = entry.hint,
    }
    icons[i] = icon
    parts[i] = table.concat({
      texture,
      icon.name,
      tostring(icon.cast),
      tostring(icon.item),
      tostring(icon.slot),
      tostring(icon.slot2),
    }, "/")
  end
  icons.caption, icons.clickText = spells.caption, spells.clickText
  parts[#parts + 1] = spells.caption
  icons.sig = table.concat(parts, ",") -- the same text can stand for other icons (one hand poisoned)
  return icons
end

-- Shows a warning's text; a `notice` warning only for its seconds (again for a
-- new text with `renotice`), then hidden while the cause lasts.
local function show(warning, text, serious, spells)
  local key = warning.key
  if warning.notice and not stays(warning) then
    local t = clock()
    if not noticeEnd[key] or (warning.renotice and noticeText[key] ~= text) then
      noticeEnd[key], noticeText[key] = t + warning.notice, text
      if type(C_Timer) == "table" and C_Timer.After then
        C_Timer.After(warning.notice, function()
          Warnings.Update()
        end)
      end
    elseif t >= noticeEnd[key] and ns.UI.AlertWaiting(key) then
      -- no free place so far, nobody has seen it: its seconds again
      noticeEnd[key] = t + warning.notice
      if type(C_Timer) == "table" and C_Timer.After then
        C_Timer.After(warning.notice, function()
          Warnings.Update()
        end)
      end
    elseif t >= noticeEnd[key] then
      ns.UI.SetAlert(key, nil)
      return
    end
  end
  local color = serious == true and "bad" or warning.color or "warn"
  local icons = iconsOf(spells)
  -- a brief notice with icons is up for all its seconds, not only the 5 of a card
  local sticky = warning.sticky or stays(warning) or (warning.notice and icons ~= nil)
  ns.UI.SetAlert(key, text, warning.silent, color, sticky, icons)
end

-- TRADE_SKILL_SHOW (registered by Core): the profession window opened. Its
-- profession at its rank's cap: the text once more, for this one only (as the
-- game's ProfessionsFrame reads it: child info, else base info; parent first).
Warnings.TRADE_EVENT = "TRADE_SKILL_SHOW"
function Warnings.OnTradeSkillShow()
  local ui = type(C_TradeSkillUI) == "table" and C_TradeSkillUI or nil
  if not ui or not ns.IsRowEnabled("warn_profession") then
    return
  end
  local info = call(ui.GetChildProfessionInfo)
  if type(info) ~= "table" or not num(info.professionID) or num(info.professionID) == 0 then
    info = call(ui.GetBaseProfessionInfo)
  end
  if type(info) ~= "table" then
    return
  end
  local line = num(info.parentProfessionID) or num(info.professionID)
  local text = line and professionText(line)
  if not text then
    return
  end
  professionHint = { text = text, ends = clock() + PROFESSION_SECONDS }
  noticeEnd.profession, noticeText.profession = nil, nil
  Warnings.Update(true)
end

-- Entering a capital (user request 2026-12-07: Ironforge, Darnassus,
-- Stormwind): the profession text again for PROFESSION_SECONDS, every time.
-- uiMapIDs, so the client language does not matter (UiMap 1.60.1.71309).
local CITY_MAPS = {
  [1453] = true, -- Stormwind City
  [1455] = true, -- Ironforge
  [1457] = true, -- Darnassus
}
local inCity -- uiMapID of the capital the player is in

-- PLAYER_ENTERING_WORLD / ZONE_CHANGED* (Core, with Buffs.CheckMap).
function Warnings.OnMapChanged()
  local getMap = type(C_Map) == "table" and C_Map.GetBestMapForUnit or nil
  local mapID = num(call(getMap, "player"))
  if not mapID then
    return -- unknown (loading): keep the state
  end
  local city = CITY_MAPS[mapID] and mapID or nil
  if city == inCity then
    return
  end
  inCity = city
  if not city or not ns.IsRowEnabled("warn_profession") then
    return
  end
  local text = professionText()
  if not text then
    return
  end
  professionHint = { text = text, ends = clock() + PROFESSION_SECONDS }
  noticeEnd.profession, noticeText.profession = nil, nil
  Warnings.Update(true)
end

-- ITEM_DATA_LOAD_RESULT (registered by Core): only for a name asked for.
function Warnings.OnItemLoaded(itemID)
  if not isSecret(itemID) and requested[itemID] then
    requested[itemID] = nil
    Warnings.Update()
  end
end

-- now: show without the delay (settings switched).
function Warnings.Update(now)
  local classToken = playerClass()
  if classToken == "WARLOCK" and not ns.IsInFight() then
    local on = hasAura(SACRIFICE) -- hidden in combat: keep what was seen before
    if on ~= nil then
      sacrificed = on
    end
  end
  for _, warning in ipairs(Warnings.LIST) do
    local key = warning.key
    local result, serious, spells = false, nil, nil
    if ns.IsRowEnabled(Warnings.OptionId(warning)) then
      result, serious, spells = Warnings.Check(warning, classToken)
    end
    ns.Log.State("warn", key, "result", result)
    local hidden = result == nil and stays(warning) -- a lasting text must not go stale
    if ((warning.calm and result == false) or hidden) and ns.IsInFight() then
      -- paused, not gone: the notice and the alert's clock go on after the fight
      pending[key] = nil
      if ns.UI.PauseAlert then
        ns.UI.PauseAlert(key)
      end
    elseif result == nil then -- unknown: leave it as it is (a brief one still goes)
      pending[key] = nil
      if warning.notice and noticeEnd[key] and clock() >= noticeEnd[key] then
        ns.UI.SetAlert(key, nil)
      end
    elseif not result then
      pending[key] = nil
      if not warning.session then
        noticeEnd[key], noticeText[key] = nil, nil
      end
      ns.UI.SetAlert(key, nil)
    elseif ns.UI.GetAlert(key) or noticeEnd[key] or now or delayOf(warning) == 0 then
      pending[key] = nil
      show(warning, result, serious, spells)
    elseif not pending[key] and type(C_Timer) == "table" and C_Timer.After then
      runs = runs + 1
      local run = runs
      pending[key] = run
      C_Timer.After(delayOf(warning), function()
        if pending[key] ~= run then
          return
        end
        pending[key] = nil
        if not ns.IsRowEnabled(Warnings.OptionId(warning)) then
          return
        end
        local text, isSerious, ids = Warnings.Check(warning, playerClass())
        if text then
          show(warning, text, isSerious, ids)
        end
      end)
    end
  end
end

-- ---------------------------------------------------------------- low health and mana

-- User requests 2026-12-07 / 08 / 09: low health and / or mana (30 % or less)
-- -> a line in the middle that looks like the combat banner and rises like it,
-- then stays at the top of its climb bobbing gently while it lasts (user
-- request 2026-12-09, instead of a new line every 10 s), and fades out once
-- it is over (UI.ShowLow / UI.ReleaseLow). One kind each (user request
-- 2026-12-08): "Wenig Leben!" (health low, mana not), "Wenig Mana!" (mana low,
-- health not), "Wenig Leben und Mana!" (both). Critical (the kind's values at
-- 10 % or less, for "both" both of them): it blinks as well. Characters without
-- mana only get the health kind.
-- UnitHealth is declared SecretReturns and is secret even out of combat in
-- Forever (debug 2026-12-08); mana may be secret too: a secret is never
-- compared. So every kind sits behind gates from UnitHealthPercent /
-- UnitPowerPercent with gate curves (low: 1 up to the limit, high: 1 above it,
-- crit: 1 up to 10 %, calm: 1 above 10 %), set on every health / mana change:
-- the riser (bobbing) behind low and calm, the holder (bobbing and blinking)
-- behind crit, so only one of them is seen (bug 2026-12-09: both were seen at
-- 10 % or less, the line came twice), and the kinds exclude each other. A lane
-- stays up while its kind is possible (plain values: while it is low; secret:
-- the gates decide, so with secrets a line shows at once at the top when the
-- value drops, without the climb). Plain values decide exactly.
local LOW_LIMIT, CRIT_LIMIT = 0.3, 0.1 -- at or below
local LOW_EDGE = 0.0005 -- the curve edge starts at the limit, so the limit itself counts
local LOW_TEST_SECONDS = 6
local MANA = 0
local LOW_KINDS = { "health", "mana", "both" }
local LOW_TEXT = { health = "LOW_HEALTH", mana = "LOW_MANA", both = "LOW_HEALTH_MANA" }
local hasMana -- last plain answer: the character has a mana bar
local curves = {} -- low, high, crit, calm (gate curves; the same for health and mana)
local lowStep = "never" -- where the last check ended (/isistats debug)
local lowTestUntil = 0 -- /isistats lowtest: real checks wait until then

Warnings.LOW_EVENTS = {
  UNIT_HEALTH = true,
  UNIT_MAXHEALTH = true,
  UNIT_POWER_UPDATE = true,
  UNIT_MAXPOWER = true,
  UNIT_DISPLAYPOWER = true,
}

-- true / false (share at or below the limit) from plain numbers, nil when a
-- value is secret or missing.
local function below(value, max, limit)
  value, max = num(value), num(max)
  if not value or not max or max <= 0 then
    return nil
  end
  return value / max <= limit
end

-- The gate alpha: 1 when plainly open, 0 when plainly shut, else the curve's
-- (secret) answer. The second return says whether there is an answer, so a
-- secret alpha is never compared.
local function gate(open, percent, curve)
  if open ~= nil then
    return open and 1 or 0, true
  end
  local alpha = curve and percent(curve)
  if not isSecret(alpha) and type(alpha) ~= "number" then
    return 0, false
  end
  return alpha, true
end

-- One value (health or mana): plain answers (nil = secret) and gate alphas;
-- percent(curve) = the API's share through a curve.
local function lowValue(now, max, percent)
  local v = { low = below(now, max, LOW_LIMIT), crit = below(now, max, CRIT_LIMIT) }
  local high, calm
  if v.low ~= nil then
    high = not v.low
  end
  if v.crit ~= nil then
    calm = not v.crit
  end
  local ok1, ok2, ok3, ok4
  v.lowA, ok1 = gate(v.low, percent, curves.low)
  v.highA, ok2 = gate(high, percent, curves.high)
  v.critA, ok3 = gate(v.crit, percent, curves.crit)
  v.calmA, ok4 = gate(calm, percent, curves.calm)
  v.known = ok1 and ok2 and ok3 and ok4
  return v
end

local function healthPercent(curve)
  return call(UnitHealthPercent, "player", true, curve)
end

local function manaPercent(curve)
  return call(UnitPowerPercent, "player", MANA, false, curve)
end

-- What one kind needs from the two values: its riser gates (one list per
-- riser face), holder gates and the plain answer (nil = unknown) for "can it
-- be". Riser = low and not critical, holder = critical.
local function kindState(kind, h, m)
  if kind == "health" then
    return {
      risers = { { h.lowA, m.highA, h.calmA } },
      hold = { h.critA, m.highA },
      possible = h.low ~= false and m.low ~= true,
    }
  elseif kind == "mana" then
    return {
      risers = { { m.lowA, h.highA, m.calmA } },
      hold = { m.critA, h.highA },
      possible = m.low ~= false and h.low ~= true,
    }
  end
  return {
    -- not critical = health above 10 % or mana above 10 %: two risers
    risers = { { h.lowA, m.lowA, h.calmA }, { h.lowA, m.lowA, h.critA, m.calmA } },
    hold = { h.critA, m.critA },
    possible = h.low ~= false and m.low ~= false,
  }
end

local function checkKind(kind, h, m)
  local k = kindState(kind, h, m)
  if not k.possible then
    ns.UI.ReleaseLow(kind)
    return kind .. " no"
  end
  ns.UI.SetLowGates(kind, k.risers, k.hold)
  ns.UI.ShowLow(kind, L[LOW_TEXT[kind]])
  return kind .. " up"
end

function Warnings.CheckLow()
  if clock() < lowTestUntil then
    lowStep = "lowtest running"
    return
  end
  if not ns.GetLowWarning() then
    lowStep = "off"
    ns.UI.HideLow()
    return
  end
  local dead = call(UnitIsDeadOrGhost, "player")
  if not isSecret(dead) and dead then
    lowStep = "dead"
    ns.UI.HideLow()
    return
  end
  local maxMana = call(UnitPowerMax, "player", MANA)
  if num(maxMana) then
    hasMana = maxMana > 0
  end
  local h = lowValue(call(UnitHealth, "player"), call(UnitHealthMax, "player"), healthPercent)
  local m
  if hasMana then
    m = lowValue(call(UnitPower, "player", MANA), maxMana, manaPercent)
  else
    m = { low = false, crit = false, lowA = 0, highA = 1, critA = 0, calmA = 1, known = true }
  end
  if not h.known or not m.known then
    ns.Log.State("low", "step", "secret, no curve")
    lowStep = "secret, no curve"
    ns.UI.HideLow()
    return
  end
  local steps = {}
  for _, kind in ipairs(LOW_KINDS) do
    steps[#steps + 1] = checkKind(kind, h, m)
  end
  lowStep = table.concat(steps, ", ")
  ns.Log.State("low", "step", lowStep, "hasMana", hasMana)
end

-- /isistats debug: what the last check saw and decided, and the frames.
function Warnings.LowDebug(print)
  local function shown(v)
    return isSecret(v) and "<secret>" or tostring(v)
  end
  print("low warning:", shown(ns.GetLowWarning()), "step:", lowStep, "hasMana:", tostring(hasMana))
  print(
    "low values: health",
    shown(call(UnitHealth, "player")),
    "/",
    shown(call(UnitHealthMax, "player")),
    "mana",
    shown(call(UnitPower, "player", MANA)),
    "/",
    shown(call(UnitPowerMax, "player", MANA))
  )
  -- The curves with plain input (a curve is not secret): what a gate gets at
  -- 20 % and 50 %.
  local function at(curve, x)
    local v = curve and type(curve.Evaluate) == "function" and call(curve.Evaluate, curve, x)
    return shown(v)
  end
  print(
    "low curves 20%/50% (crit, calm 5%/20%): low",
    at(curves.low, 0.2) .. "/" .. at(curves.low, 0.5),
    "high",
    at(curves.high, 0.2) .. "/" .. at(curves.high, 0.5),
    "crit",
    at(curves.crit, 0.05) .. "/" .. at(curves.crit, 0.2),
    "calm",
    at(curves.calm, 0.05) .. "/" .. at(curves.calm, 0.2)
  )
  for kind, lane in pairs(ns.UI.LowFrames() or {}) do
    local faces = { holder = lane.holder }
    for i, riser in ipairs(lane.risers) do
      faces["riser" .. i] = riser
    end
    for name, fr in pairs(faces) do
      local _, _, _, _, y = fr.text:GetPoint()
      print(
        string.format(
          "low %s %s: shown=%s visible=%s age=%s y=%s",
          kind,
          name,
          tostring(fr:IsShown()),
          tostring(fr:IsVisible()),
          tostring(fr.age),
          tostring(y)
        )
      )
    end
  end
end

-- /isistats lowtest: the "both" lane through the same API path as a real
-- warning (UnitHealthPercent / UnitPowerPercent into the gates' SetAlpha), with
-- a curve that is 1 at any share, so it shows at full health: tells whether
-- the faces and the secret gates work, apart from the limits. Like a real
-- warning only one face is seen: the riser (stays bobbing), or with "hold" the
-- holder (bobbing and blinking). "plain": plain 1s in the riser's gates. Real checks wait
-- LOW_TEST_SECONDS, then set the gates back.
function Warnings.LowTest(variant)
  local plainGates, hold = variant == "plain", variant == "hold"
  local open = not plainGates and U.gateCurve(1, LOW_EDGE)
  local h = open and call(UnitHealthPercent, "player", true, open)
  local m = open and call(UnitPowerPercent, "player", MANA, false, open)
  if not isSecret(h) and type(h) ~= "number" then
    h = 1
  end
  if not isSecret(m) and type(m) ~= "number" then
    m = 1
  end
  lowTestUntil = clock() + LOW_TEST_SECONDS
  ns.UI.HideLow()
  if hold then
    ns.UI.SetLowGates("both", {}, { h, m })
  else
    ns.UI.SetLowGates("both", { { h, m } }, nil)
  end
  ns.UI.ShowLow("both", L.LOW_HEALTH_MANA)
  -- then the real check sets the gates back (health and mana may not change)
  if type(C_Timer) == "table" and C_Timer.After then
    C_Timer.After(LOW_TEST_SECONDS + 0.05, Warnings.CheckLow)
  end
end

-- PLAYER_LOGIN (Core): curves and the player's health / power events.
function Warnings.SetupLow()
  curves.low = U.gateCurve(LOW_LIMIT, LOW_EDGE)
  curves.high = U.gateCurve(LOW_LIMIT, LOW_EDGE, true)
  curves.crit = U.gateCurve(CRIT_LIMIT, LOW_EDGE)
  curves.calm = U.gateCurve(CRIT_LIMIT, LOW_EDGE, true)
  local events = CreateFrame("Frame")
  for event in pairs(Warnings.LOW_EVENTS) do
    pcall(events.RegisterUnitEvent, events, event, "player")
  end
  pcall(events.RegisterEvent, events, "PLAYER_ENTERING_WORLD")
  events:SetScript("OnEvent", Warnings.CheckLow)
end
