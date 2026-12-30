local _, ns = ...
local L = ns.L
local Data = ns.Data
local U = ns.Util

-- Main hand / off hand separator, in the palette's dim color.
local function handSep()
  return U.paint("dim", "/")
end
local call = U.call
local isSecret = U.isSecret
local show = U.show
local num = U.num
local positive = U.positive
local str = U.str
local pct = U.pct
local signed = U.signed
local buffColor = U.buffColor
local SKILL_STEP = U.SKILL_STEP
local missChance = U.missChance
local avoidChance = U.avoidChance
local glancing = U.glancing
local signedPct = U.signedPct
local armorReduction = U.armorReduction
local K = ns.Skills
local SKILL = K.SKILL
local WEAPON_SKILL_ORDER = K.WEAPON_SKILL_ORDER
local SLOT_MAIN = K.SLOT_MAIN
local SLOT_OFF = K.SLOT_OFF
local SLOT_RANGED = K.SLOT_RANGED
local itemTypeInSlot = K.itemTypeInSlot
local skillForSlot = K.skillForSlot
local hasShield = K.hasShield
local mainHandSkill = K.mainHandSkill
local isDualWielding = K.isDualWielding
local scanClassicWeaponSkills = K.scanClassicWeaponSkills

-- Collects the shown values as sections of rows (see Catalog.lua for the ids).

-- At the maximum level (60): no XP rows; gear, resistances and the values
-- vs. a raid boss matter instead (defaults in Catalog.lua).
function Data.AtMaxLevel(level)
  if call(IsPlayerAtEffectiveMaxLevel) == true then
    return true
  end
  level = level or num(call(UnitLevel, "player"))
  local maxLevel = num(call(GetMaxPlayerLevel))
  return level ~= nil and maxLevel ~= nil and level >= maxLevel
end
-- ---------------------------------------------------------------- sections

-- Rows shown as key value tiles (Catalog.lua: Data.GetTileIds) are collected
-- even when switched off as rows; they then carry `tileOnly` and the window
-- shows them only as a tile.
local tileForced = {}

local function rowEnabled(id)
  return ns.IsRowEnabled == nil or ns.IsRowEnabled(id)
end

local function enabled(id)
  return tileForced[id] or rowEnabled(id)
end

-- What a row shows, for rows without a tooltip of their own (user request
-- 2026-11-29: every row in the window and in the settings has one).
-- stat1..5 / res1..6 share one text; warnings and buffs use their settings text.
function Data.RowTip(id)
  if type(id) ~= "string" then
    return nil
  end
  local base = id:match("^stat%d$") and "stat" or id:match("^res%d$") and "res" or id
  local desc = L["DESC_" .. base:upper()] or L["TIP_" .. id:upper()]
  if desc then
    return desc
  elseif id:match("^buff_.+_alert$") then
    return L.TIP_BUFF_ALERT
  elseif id:match("^buff_") then
    return L.TIP_BUFF_ROW
  end
  return nil
end

local function addRow(rows, id, label, value, color, tip, labelColor)
  if value == nil or not enabled(id) then
    return
  end
  rows[#rows + 1] = {
    key = id,
    label = label,
    value = value,
    color = color,
    tip = tip,
    labelColor = labelColor,
    tileOnly = not rowEnabled(id) or nil,
  }
  return rows[#rows]
end

-- Warnings at the very top; only shown while something is wrong.
local function warningSection()
  local rows = {}
  if enabled("warn_fishing") and ns.Skills.hasFishingPole() then
    rows[1] = {
      key = "warn_fishing",
      label = L.WARN_FISHING,
      value = "!",
      labelColor = "bad",
      color = "bad",
      tip = L.WARN_FISHING_TIP,
    }
  end
  return { key = "warn", title = L.WARN_SECTION, rows = rows }
end

-- Quests in the log that can be turned in (user request 2026-12-14): how many
-- and the XP and money they give together, as the quest log shows it
-- (GetQuestLogRewardXP / GetQuestLogRewardMoney(questID), as Blizzard's
-- QuestUtils; XP already scaled to your level). Complete =
-- C_QuestLog.IsComplete; headers and hidden entries left out, unreadable
-- rewards count as 0.
function Data.QuestRewards()
  local log = type(C_QuestLog) == "table" and C_QuestLog or {}
  local count, xp, money = 0, 0, 0
  for index = 1, num(call(log.GetNumQuestLogEntries)) or 0 do
    local info = call(log.GetInfo, index)
    local questID = type(info) == "table" and not info.isHeader and not info.isHidden and num(info.questID)
    local complete = questID and call(log.IsComplete, questID)
    if complete == true then
      count = count + 1
      xp = xp + (num(call(GetQuestLogRewardXP, questID)) or 0)
      money = money + (num(call(GetQuestLogRewardMoney, questID)) or 0)
    end
  end
  return count, xp, money
end

-- Level 60 (user request 2026-12-14): no XP any more, so the money the
-- finished quests give instead.
local function questGoldRow()
  local count, _, money = Data.QuestRewards()
  return {
    key = "xp_quests_gold",
    label = string.format(L.XP_QUESTS_GOLD_FMT, count),
    value = count > 0 and ns.Session.FormatMoney(money) or "-",
    color = count == 0 and "dim" or nil,
    tip = count == 0 and L.XP_QUESTS_NONE
      or string.format(L.XP_QUESTS_GOLD_TIP_FMT, count, ns.Session.FormatMoney(money, true)),
  }
end

-- XP still needed for the next level, in thousands ("12.4k"), with a
-- progress bar for the current level. Hidden at the maximum level. XP per hour
-- and kills to the next level go to `sessionRows` (shown with the session).
local function xpSection(level, sessionRows)
  if Data.AtMaxLevel(level) then
    if enabled("xp_quests_gold") then
      return { key = "xp", title = L.XP_SECTION, rows = { questGoldRow() } }
    end
    return nil
  end
  local current, needed = num(call(UnitXP, "player")), num(call(UnitXPMax, "player"))
  if not current or not needed or needed <= 0 then
    return nil
  end
  local remaining = math.max(0, needed - current)
  local tip = string.format(L.XP_TIP_FMT, current, needed, current / needed * 100)
  local rested = num(call(GetXPExhaustion))
  if rested and rested > 0 then
    tip = tip .. "\n" .. string.format(L.XP_RESTED_FMT, rested)
  end
  local rows = {}
  if enabled("xp_next") then
    rows[1] = {
      key = "xp_next",
      label = level and string.format(L.XP_NEXT_FMT, level + 1) or L.XP_OPT,
      value = string.format("%.1fk", remaining / 1000),
      color = "accent",
      progress = current / needed,
      tip = tip,
    }
  end

  -- Played time on this level and the estimate from the recent XP rate.
  local LevelTime = ns.LevelTime
  local seconds = LevelTime and LevelTime.Seconds()
  if seconds and enabled("xp_time") then
    rows[#rows + 1] = { key = "xp_time", label = L.XP_TIME, value = LevelTime.Format(seconds) }
  end
  if seconds and enabled("xp_eta") then
    local eta, source = LevelTime.Estimate(current, remaining)
    rows[#rows + 1] = {
      key = "xp_eta",
      label = level and string.format(L.XP_ETA_FMT, level + 1) or L.XP_ETA_OPT,
      value = eta and ("~" .. LevelTime.Format(eta)) or "-",
      color = eta and nil or "dim",
      tip = source == "window" and L.XP_ETA_TIP_ACTIVE or eta and L.XP_ETA_TIP or L.XP_ETA_NONE,
    }
  end
  if enabled("xp_quests") then
    local count, xp = Data.QuestRewards()
    local enough = count > 0 and xp >= remaining
    rows[#rows + 1] = {
      key = "xp_quests",
      label = string.format(L.XP_QUESTS_FMT, count),
      value = count > 0 and string.format("+%.1fk", xp / 1000) or "-",
      color = enough and "good" or count == 0 and "dim" or nil,
      tip = count == 0 and L.XP_QUESTS_NONE
        or string.format(L.XP_QUESTS_TIP_FMT, count, xp, xp / needed * 100)
          .. (enough and level and ("\n" .. string.format(L.XP_QUESTS_LEVEL_FMT, level + 1)) or ""),
    }
  end
  if enabled("xp_rate") then
    local perSecond = LevelTime and LevelTime.Rate()
    sessionRows[#sessionRows + 1] = {
      key = "xp_rate",
      label = L.XP_RATE,
      value = perSecond and string.format("%.1fk", perSecond * 3600 / 1000) or "-",
      color = perSecond and nil or "dim",
      tip = perSecond and L.XP_RATE_TIP or L.XP_ETA_NONE,
    }
  end
  if enabled("xp_kills") then
    local kills, average = ns.Session.KillsToLevel(remaining)
    sessionRows[#sessionRows + 1] = {
      key = "xp_kills",
      label = level and string.format(L.XP_KILLS_FMT, level + 1) or L.XP_KILLS_OPT,
      value = kills and ("~" .. kills) or "-",
      color = kills and nil or "dim",
      tip = kills and string.format(L.XP_KILLS_TIP_FMT, math.floor(average + 0.5)) or L.XP_KILLS_NONE,
    }
  end
  return { key = "xp", title = L.XP_SECTION, rows = rows }
end

-- Since the login: time, XP, gold won or spent, kills that gave XP; then
-- the rows in `extra` (XP per hour, kills to the next level, hearthstone).
local function sessionSection(extra, atMax)
  local v = ns.Session.Values()
  local rows = {}
  if not v then
    for _, row in ipairs(extra) do
      rows[#rows + 1] = row
    end
    return { key = "session", title = L.SESSION_SECTION, rows = rows }
  end
  if enabled("session_time") then
    rows[#rows + 1] =
      { key = "session_time", label = L.SESSION_TIME, value = ns.LevelTime.Format(v.seconds), tip = L.SESSION_TIP }
  end
  -- At the maximum level there is no XP, and only kills with XP are counted.
  if enabled("session_xp") and not atMax then
    rows[#rows + 1] = {
      key = "session_xp",
      label = L.SESSION_XP,
      value = string.format("%.1fk", v.xp / 1000),
      tip = string.format(
        L.SESSION_XP_TIP_FMT,
        string.format("%.1fk", v.killXP / 1000),
        string.format("%.1fk", math.max(0, v.xp - v.killXP) / 1000)
      ) .. "\n" .. L.SESSION_TIP,
    }
  end
  if enabled("session_gold") then
    rows[#rows + 1] = {
      key = "session_gold",
      label = L.SESSION_GOLD,
      value = v.gold and ns.Session.FormatMoney(v.gold) or "-",
      color = v.gold and (v.gold < 0 and "bad" or "good") or "dim",
      tip = L.DESC_SESSION_GOLD .. "\n" .. L.SESSION_TIP,
    }
  end
  if enabled("session_gold_rate") then
    local perHour = ns.Session.GoldPerHour(v)
    rows[#rows + 1] = {
      key = "session_gold_rate",
      label = L.SESSION_GOLD_RATE,
      value = perHour and ns.Session.FormatMoney(perHour) or "-",
      color = perHour and (perHour < 0 and "bad" or "good") or "dim",
      tip = L.DESC_SESSION_GOLD_RATE .. "\n" .. L.SESSION_GOLD_RATE_TIP,
    }
  end
  if enabled("session_deaths") then
    rows[#rows + 1] = {
      key = "session_deaths",
      label = L.SESSION_DEATHS,
      value = tostring(v.deaths),
      color = v.deaths > 0 and "bad" or nil,
      tip = string.format(L.SESSION_DEATHS_TIP_FMT, ns.Session.FormatMoney(v.repairs, true)) .. "\n" .. L.SESSION_TIP,
    }
  end
  if enabled("session_kills") and not atMax then
    rows[#rows + 1] = { key = "session_kills", label = L.SESSION_KILLS, value = tostring(v.kills), tip = L.SESSION_TIP }
  end
  for _, row in ipairs(extra) do
    rows[#rows + 1] = row
  end
  return { key = "session", title = L.SESSION_SECTION, rows = rows }
end

-- Durability of the equipped gear: the whole share, the weakest item in the tooltip.
local DURABILITY_SLOTS = 19

local function durabilityRow()
  if not enabled("gear_durability") then
    return nil
  end
  local cur, max, worst, worstSlot = 0, 0, nil, nil
  for slot = 1, DURABILITY_SLOTS do
    local c, m = call(GetInventoryItemDurability, slot)
    c, m = num(c), num(m)
    if c and m and m > 0 then
      cur, max = cur + c, max + m
      if not worst or c / m < worst then
        worst, worstSlot = c / m, slot
      end
    end
  end
  if max == 0 then
    return nil
  end
  local item = type(C_Item) == "table" and C_Item or {}
  local itemID = num(call(GetInventoryItemID, "player", worstSlot))
  local name = itemID and str(call(item.GetItemNameByID, itemID))
  return {
    key = "gear_durability",
    label = L.GEAR_DURABILITY,
    value = string.format("%d%%", math.floor(cur / max * 100 + 0.5)),
    color = worst < 0.25 and "bad" or worst < 0.5 and "warn" or nil,
    progress = cur / max,
    tip = string.format(L.GEAR_DURABILITY_TIP_FMT, name or "?", math.floor(worst * 100 + 0.5)),
  }
end

-- Average item level as the game reports it, the lowest item in the tooltip.
local function itemLevelRow()
  if not enabled("gear_ilvl") then
    return nil
  end
  local average, lowest, name = ns.ItemLevel.Equipped()
  if not average then
    return nil
  end
  return {
    key = "gear_ilvl",
    label = L.GEAR_ILVL,
    value = tostring(average),
    tip = lowest and string.format(L.GEAR_ILVL_TIP_FMT, name or "?", lowest) or nil,
  }
end

local function gearSection()
  local rows = {}
  rows[#rows + 1] = durabilityRow()
  rows[#rows + 1] = itemLevelRow()
  if #rows == 0 then
    return nil
  end
  return { key = "gear", title = L.GEAR_SECTION, rows = rows }
end

-- Hearthstone: cooldown left and where it is bound. Hidden without one in the bags.
local HEARTHSTONE = 6948

local function hearthRow()
  if not enabled("hearth") then
    return nil
  end
  local item = type(C_Item) == "table" and C_Item or {}
  local count = num(call(item.GetItemCount, HEARTHSTONE))
  if count == 0 then
    return nil
  end
  local container = type(C_Container) == "table" and C_Container or {}
  local start, duration = call(container.GetItemCooldown, HEARTHSTONE)
  start, duration = num(start), num(duration)
  local value, color = "-", "dim"
  if count and start and duration then
    local left = (start > 0 and duration > 0) and (start + duration - GetTime()) or 0
    if left > 0 then
      value, color = ns.LevelTime.Format(left), "warn"
    else
      value, color = L.HEARTH_READY, "good"
    end
  end
  local place = str(call(GetBindLocation))
  return {
    key = "hearth",
    label = L.HEARTH,
    value = value,
    color = color,
    tip = place and string.format(L.HEARTH_TIP_FMT, place) or nil,
  }
end

-- Run speed in percent of the normal pace (Camelot PaperDollFrame.lua:
-- GetUnitSpeed / BASE_MOVEMENT_SPEED). Always the run speed: nothing tells the
-- addon when you start to swim, so the swim speed is in the tooltip only.
local BASE_MOVEMENT_SPEED = 7

local function moveRow(rows)
  if not enabled("move") then
    return
  end
  local _, rawRun, _, rawSwim = call(GetUnitSpeed, "player")
  ns.Log.State("stats", "move", "run", rawRun, "swim", rawSwim)
  local run, swim = num(rawRun), num(rawSwim)
  if not run then
    return -- hidden in combat: the last value stays, greyed out
  end
  local percent = run / BASE_MOVEMENT_SPEED * 100
  local swimPercent = swim and math.floor(swim / BASE_MOVEMENT_SPEED * 100 + 0.5)
  local tip = swimPercent and (L.DESC_MOVE .. "\n\n" .. string.format(L.MOVE_SWIM_FMT, swimPercent))
  addRow(
    rows,
    "move",
    L.MOVE_SPEED,
    string.format("%d%%", math.floor(percent + 0.5)),
    percent < 99.5 and "warn" or nil,
    tip
  )
end

-- DPS of the current (else the last) fight from Blizzard's damage meter: one
-- finished value per unit, so it may be shown live although it is secret in
-- combat. The weapon DPS (m_dps / r_dps) can't: it needs a sum and a division.
-- In combat the list and isLocalPlayer stay readable, the amounts don't.
local function fightDps()
  local meter = type(C_DamageMeter) == "table" and C_DamageMeter or {}
  local session = Enum and Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current
  local kind = Enum and Enum.DamageMeterType and Enum.DamageMeterType.DamageDone
  if type(meter.GetCombatSessionFromType) ~= "function" or not session or not kind then
    return nil, false
  end
  local data = call(meter.GetCombatSessionFromType, session, kind)
  local ok, raw = pcall(function()
    for _, source in ipairs(data.combatSources) do
      if not isSecret(source.isLocalPlayer) and source.isLocalPlayer then
        return source.amountPerSecond
      end
    end
  end)
  if not ok then
    raw = nil -- the error text
  end
  return raw, true -- never tested here: it may be secret
end

local function fightDpsRow(rows)
  if not enabled("fight_dps") then
    return
  end
  local raw, available = fightDps()
  if not available then
    return
  end
  ns.Log.State("meter", "fight dps", "value", raw)
  local text = show(raw, "%.1f")
  addRow(rows, "fight_dps", L.FIGHT_DPS, text or "-", not text and "dim" or nil)
end

local function baseSection()
  local rows = {}
  for i = 1, 5 do
    local base, rawStat, pos, neg = call(UnitStat, "player", i)
    local stat
    stat, base, pos, neg = num(rawStat), num(base), num(pos) or 0, num(neg) or 0
    local name = str(_G["SPELL_STAT" .. i .. "_NAME"]) or ("Stat " .. i)
    if stat then
      local tip = base and string.format(L.STAT_TIP, base, pos + neg) or nil
      addRow(rows, "stat" .. i, name, tostring(stat), buffColor(pos, neg), tip)
    elseif isSecret(rawStat) then
      addRow(rows, "stat" .. i, name, show(rawStat, "%d"))
    end
  end
  addRow(rows, "health", L.HEALTH, show(call(UnitHealthMax, "player"), "%d"))
  local rawMana = call(UnitPowerMax, "player", 0)
  if positive("mana", rawMana) then
    addRow(rows, "mana", L.MANA, show(rawMana, "%d"))
  end
  moveRow(rows)
  fightDpsRow(rows)
  return { key = "base", title = L.BASE, rows = rows }
end

-- Hit as on the character sheet (PaperDollFrameStats.lua): rating + modifier.
-- `now` is nil while the game hides it; `known` keeps the last plain values,
-- for the hit results only.
local CR_HIT_MELEE, CR_HIT_RANGED = 6, 7
local knownHit = {}

local function readHit()
  local function total(rating, getModifier)
    local bonus, modifier = num(call(GetCombatRatingBonus, rating)), num(call(getModifier))
    return bonus and modifier and bonus + modifier or nil
  end
  local now = {
    main = total(CR_HIT_MELEE, GetHitModifier),
    off = total(CR_HIT_MELEE, GetOffhandHitModifier),
    ranged = total(CR_HIT_RANGED, GetRangedHitModifier),
  }
  for hand, value in pairs(now) do
    knownHit[hand] = value
  end
  return now, knownHit
end

-- Expertise in percent, as the character sheet shows it (GetExpertise).
local knownExpertise = {}

local function readExpertise()
  local main, off = call(GetExpertise)
  main, off = num(main), num(off)
  knownExpertise.main = main or knownExpertise.main
  knownExpertise.off = off or knownExpertise.off
  return knownExpertise
end

-- string.format that may take secret values (in combat): the result is a
-- secret string a FontString can show. nil when it fails.
local function format(fmt, ...)
  local ok, text = pcall(string.format, fmt, ...)
  return ok and text or nil
end

-- Attack power as one value. UnitAttackPower gives base, plus and minus, and
-- a sum of secrets can't be made in combat. PlayerEffectiveAttackPower gives
-- single values (main hand, off hand, ranged); they are used in combat only
-- when they matched the sum out of combat (apMatch, per kind).
local apMatch = {}

local function attackPower(kind, sumFn, effIndex)
  local base, pos, neg = call(sumFn, "player")
  local eff = (select(effIndex, call(PlayerEffectiveAttackPower)))
  base, pos, neg = num(base), num(pos) or 0, num(neg) or 0
  if base then
    local plainEff = num(eff)
    if plainEff then
      apMatch[kind] = math.abs(plainEff - (base + pos + neg)) < 0.5
      ns.Log.State("ap", kind, "match", apMatch[kind], "effective", plainEff, "sum", base + pos + neg)
    end
    return tostring(base + pos + neg), buffColor(pos, neg)
  end
  ns.Log.State("ap", kind .. " combat", "match", apMatch[kind], "effective", eff, "base", base)
  if apMatch[kind] and isSecret(eff) then
    return show(eff, "%d")
  end
  return nil
end

-- Haste, expertise and armor / spell penetration as the character sheet reads
-- them (Camelot PaperDollFrameStats.lua). Zero is shown too: a haste buff of the
-- fight must be seen, and in combat a hidden value can't be told from zero.
local function meleeExtras(rows, dualWield)
  if enabled("m_haste") then
    local raw = call(GetMeleeHaste)
    ns.Log.State("stats", "melee haste", "value", raw)
    addRow(rows, "m_haste", L.HASTE, show(raw, "%.1f%%"))
  end
  if enabled("m_exp") then
    local main, off = call(GetExpertise)
    ns.Log.State("stats", "expertise", "main", main, "off", off)
    local text
    if dualWield and main ~= nil and off ~= nil then
      text = format("%.1f%% " .. handSep() .. " %.1f%%", main, off)
    else
      text = show(main, "%.1f%%")
    end
    addRow(rows, "m_exp", L.EXPERTISE, text)
  end
  if enabled("m_arp") then
    local raw = call(GetArmorPenetration)
    ns.Log.State("stats", "armor penetration", "value", raw)
    addRow(rows, "m_arp", L.ARMOR_PEN, show(raw, "%d"))
  end
end

-- Ranged haste is the character's plus the quiver's. Two hidden values can't be
-- added: live in combat only without quiver haste, else the last value stays.
local quiverHaste

local function rangedHasteRow(rows)
  if not enabled("r_haste") then
    return
  end
  local rawBase, rawQuiver = call(GetRangedHaste)
  ns.Log.State("stats", "ranged haste", "base", rawBase, "quiver", rawQuiver)
  local base, quiver = num(rawBase), num(rawQuiver)
  quiverHaste = quiver or quiverHaste
  if base and quiver then
    local tip = quiver > 0 and (L.DESC_R_HASTE .. "\n\n" .. string.format(L.QUIVER_HASTE_FMT, quiver)) or nil
    addRow(rows, "r_haste", L.HASTE, string.format("%.1f%%", base + quiver), nil, tip)
  elseif quiverHaste == 0 and isSecret(rawBase) then
    addRow(rows, "r_haste", L.HASTE, show(rawBase, "%.1f%%"))
  end
end

local function meleeSection(level, skills, hit)
  local rows = {}
  local apText, apColor = attackPower("melee", UnitAttackPower, 1)
  addRow(rows, "m_ap", L.ATTACK_POWER, apText, apColor)

  local rawMin, rawMax, rawMinOff, rawMaxOff, _, _, percent = call(UnitDamage, "player")
  local minD, maxD, minOff, maxOff = num(rawMin), num(rawMax), num(rawMinOff), num(rawMaxOff)
  local rawSpeed, rawSpeedOff = call(UnitAttackSpeed, "player")
  local speedMain, speedOff = num(rawSpeed), num(rawSpeedOff)
  -- (remembered out of combat: in combat the off hand's values are secret)
  local offSpeed, offDamage = positive("m_offspeed", rawSpeedOff), positive("m_offdamage", rawMaxOff)
  local dualWield = speedOff and speedOff > 0 and minOff and maxOff and maxOff > 0
  -- The plain numbers behind damage and DPS: CombatCache adds a Battle Shout
  -- from the fight to their stale values.
  local calc = minD
      and maxD
      and speedMain
      and speedMain > 0
      and {
        minD = minD,
        maxD = maxD,
        minOff = dualWield and minOff or nil,
        maxOff = dualWield and maxOff or nil,
        speedMain = speedMain,
        speedOff = dualWield and speedOff or nil,
        percent = num(percent) or 1,
      }
    or nil

  if minD and maxD then
    local text = string.format("%d - %d", minD, maxD)
    if dualWield then
      text = text .. string.format(" %s %d - %d", handSep(), minOff, maxOff)
    end
    local dmgRow = addRow(rows, "m_dmg", L.DAMAGE, text)
    if dmgRow then
      dmgRow.calc = calc
    end
  elseif isSecret(rawMin) and isSecret(rawMax) then
    -- In combat: the game's own values, live (so every buff of the fight is in).
    local text
    if offSpeed and offDamage and isSecret(rawMinOff) and isSecret(rawMaxOff) then
      text = format("%d - %d " .. handSep() .. " %d - %d", rawMin, rawMax, rawMinOff, rawMaxOff)
    else
      text = format("%d - %d", rawMin, rawMax)
    end
    addRow(rows, "m_dmg", L.DAMAGE, text)
  end
  if speedMain and speedMain > 0 then
    local text = string.format("%.2f", speedMain)
    if dualWield then
      text = text .. string.format(" %s %.2f", handSep(), speedOff)
    end
    addRow(rows, "m_speed", L.SPEED, text)
    if minD and maxD then
      local dps = (minD + maxD) / 2 / speedMain
      if dualWield then
        dps = dps + (minOff + maxOff) / 2 / speedOff
      end
      local dpsRow = addRow(rows, "m_dps", L.DPS, string.format("%.1f", dps))
      if dpsRow then
        dpsRow.calc = calc
      end
    end
  elseif isSecret(rawSpeed) then
    local text
    if offSpeed and offDamage and isSecret(rawSpeedOff) then
      text = format("%.2f " .. handSep() .. " %.2f", rawSpeed, rawSpeedOff)
    else
      text = format("%.2f", rawSpeed)
    end
    addRow(rows, "m_speed", L.SPEED, text)
  end

  addRow(rows, "m_crit", L.CRIT, show(call(GetCritChance), "%.2f%%"))
  if hit.main then
    local tip = dualWield and hit.off and string.format(L.HIT_OFF, hit.off) or nil
    addRow(rows, "m_hit", L.HIT, pct(hit.main), nil, tip)
  end

  -- Main-hand weapon skill for the miss chance (the skills themselves are
  -- listed under weapon skills).
  local mainSkillID = mainHandSkill()
  local mainSkill = mainSkillID and skills[mainSkillID]

  -- Classic API fallback: UnitAttackBothHands gives base and modifier.
  local mhBase, mhMod = call(UnitAttackBothHands, "player")
  mhBase, mhMod = num(mhBase), num(mhMod) or 0
  if not mainSkill and mhBase and mhBase > 0 then
    mainSkill = { name = "", rank = mhBase, mod = mhMod }
  end

  if mainSkill and level and hit.main then
    local targetLevel = level + 3
    local targetDefense = targetLevel * 5
    local total = mainSkill.rank + mainSkill.mod
    local miss = missChance(total, targetDefense, hit.main, true)
    local tip = string.format(L.MISS_TIP, targetLevel, targetDefense)
    if dualWield then
      tip = tip .. "\n" .. string.format(L.MISS_DW, missChance(total, targetDefense, hit.main, true, true))
      local offSkill = skills[skillForSlot(SLOT_OFF) or 0]
      if offSkill and hit.off then
        local offMiss = missChance(offSkill.rank + offSkill.mod, targetDefense, hit.off, true, true)
        tip = tip .. "\n" .. string.format(L.MISS_DW_OFF, offMiss)
      end
    end
    addRow(rows, "m_miss", L.MISS_VS_BOSS, string.format("%.1f%%", miss), miss > 9 and "warn" or nil, tip)
  end
  -- (in combat the remembered off hand decides, as for damage and speed)
  meleeExtras(rows, dualWield or (offSpeed and offDamage and isSecret(rawSpeedOff)))

  return { key = "melee", title = L.MELEE, rows = rows }
end

local function rangedSection(hit)
  if not itemTypeInSlot(SLOT_RANGED) then
    return nil
  end
  local rows = {}
  local skillID = skillForSlot(SLOT_RANGED)
  local isWand = skillID == SKILL.WANDS

  if not isWand then
    local apText, apColor = attackPower("ranged", UnitRangedAttackPower, 3)
    addRow(rows, "r_ap", L.ATTACK_POWER, apText, apColor)
  end

  local rawSpeed, rawMin, rawMax = call(UnitRangedDamage, "player")
  local speed, minD, maxD = num(rawSpeed), num(rawMin), num(rawMax)
  local hasDamage = positive("r_damage", rawMax)
  if minD and maxD and maxD > 0 then
    addRow(rows, "r_dmg", L.DAMAGE, string.format("%d - %d", minD, maxD))
  elseif hasDamage and isSecret(rawMin) and isSecret(rawMax) then
    addRow(rows, "r_dmg", L.DAMAGE, format("%d - %d", rawMin, rawMax))
  end
  local hasSpeed = positive("r_speed", rawSpeed)
  if not speed and hasSpeed then
    addRow(rows, "r_speed", L.SPEED, format("%.2f", rawSpeed))
  end
  if speed and speed > 0 then
    addRow(rows, "r_speed", L.SPEED, string.format("%.2f", speed))
    if minD and maxD and maxD > 0 then
      addRow(rows, "r_dps", L.DPS, string.format("%.1f", (minD + maxD) / 2 / speed))
    end
  end

  if not isWand then
    addRow(rows, "r_crit", L.CRIT, show(call(GetRangedCritChance), "%.2f%%"))
    if hit.ranged then
      addRow(rows, "r_hit", L.HIT, pct(hit.ranged))
    end
    rangedHasteRow(rows)
  end

  return { key = "ranged", title = L.RANGED, rows = rows }
end

local SCHOOLS = { 2, 3, 4, 5, 6, 7 } -- holy, fire, nature, frost, shadow, arcane

-- Talents that add hit for one school only (spell mod "resist miss chance"),
-- so GetSpellHitModifier leaves them out (user request 2026-12-05). Node IDs and
-- the value per rank: game data 1.60.1.71309 (TraitNode of the trees with a
-- trait system, TraitDefinitionEffectPoints -> CurvePoint). Arcane Focus is
-- only in an unused mage tree (TraitSystemID 0); Survival Tactics (traps,
-- Feign Death) is no spell hit.
local SCHOOL_HIT_TALENTS = {
  { node = 110851, spell = 15260, school = 6, ranks = { 1, 2, 3, 4, 5 } }, -- Shadow Focus (priest)
  { node = 110852, spell = 1309957, school = 2, ranks = { 6, 12, 18 } }, -- Holy Precision (priest)
  { node = 105324, spell = 1310904, school = 2, ranks = { 4, 8 } }, -- Divine Precision (paladin)
}

-- Tooltip lines for the school talents the active build has; nil for none.
-- general: the plain spell hit (nil while hidden) for the school's total.
local function schoolHitLines(general)
  local talents = type(C_ClassTalents) == "table" and C_ClassTalents or {}
  local traits = type(C_Traits) == "table" and C_Traits or {}
  local configID = num(call(talents.GetActiveConfigID))
  if not configID then
    return nil
  end
  local lines = {}
  for _, talent in ipairs(SCHOOL_HIT_TALENTS) do
    local info = call(traits.GetNodeInfo, configID, talent.node)
    local rank = type(info) == "table" and num(info.activeRank)
    local bonus = rank and talent.ranks[math.min(rank, #talent.ranks)]
    if rank and rank > 0 and bonus then
      local school = str(_G["DAMAGE_SCHOOL" .. talent.school]) or ("School " .. talent.school)
      local getName = type(C_Spell) == "table" and C_Spell.GetSpellName or nil
      local name = str(call(getName, talent.spell)) or ("#" .. talent.spell)
      if general then
        lines[#lines + 1] = string.format(L.SPELL_HIT_SCHOOL_FMT, school, pct(general + bonus), name, bonus)
      else
        lines[#lines + 1] = string.format(L.SPELL_HIT_SCHOOL_BONUS_FMT, school, name, bonus)
      end
    end
  end
  return #lines > 0 and table.concat(lines, "\n") or nil
end

local function spellSection()
  if not positive("mana", call(UnitPowerMax, "player", 0)) then
    return nil
  end
  local rows = {}

  local best, tipLines = nil, {}
  for _, school in ipairs(SCHOOLS) do
    local v = num(call(GetSpellBonusDamage, school))
    if v then
      best = math.max(best or 0, v)
      local name = str(_G["DAMAGE_SCHOOL" .. school]) or ("School " .. school)
      tipLines[#tipLines + 1] = string.format(L.SCHOOL_TIP, name, v)
    end
  end
  local schoolTip = #tipLines > 0 and table.concat(tipLines, "\n") or nil
  local dmgRow = addRow(rows, "s_dmg", L.SPELL_DAMAGE, best and tostring(best), nil, schoolTip)
  if dmgRow then
    dmgRow.tileLabel = L.SPELL_DAMAGE_TILE -- four tiles: "Zauberschaden" does not fit
  end

  addRow(rows, "s_heal", L.HEALING, show(call(GetSpellBonusHealing), "%d"))

  -- Highest school crit; while hidden (no comparing) the first school's value.
  local crit, secretCrit
  for _, school in ipairs(SCHOOLS) do
    local raw = call(GetSpellCritChance, school)
    local v = num(raw)
    if v then
      crit = math.max(crit or 0, v)
    elseif secretCrit == nil and isSecret(raw) then
      secretCrit = raw
    end
  end
  addRow(rows, "s_crit", L.SPELL_CRIT, crit and pct(crit) or show(secretCrit, "%.2f%%"))

  local rawHit = call(GetSpellHitModifier)
  local hitTip = schoolHitLines(num(rawHit))
  addRow(rows, "s_hit", L.SPELL_HIT, show(rawHit, "%.2f%%"), nil, hitTip and (L.DESC_S_HIT .. "\n\n" .. hitTip))

  if enabled("s_haste") then
    local raw = call(UnitSpellHaste, "player")
    ns.Log.State("stats", "spell haste", "value", raw)
    addRow(rows, "s_haste", L.SPELL_HASTE, show(raw, "%.1f%%"))
  end
  if enabled("s_pen") then
    local raw = call(GetSpellPenetration)
    ns.Log.State("stats", "spell penetration", "value", raw)
    addRow(rows, "s_pen", L.SPELL_PEN, show(raw, "%d"))
  end

  local regen = Data.ManaRegenNow()
  if regen then
    local tip = string.format(L.MP5_TIP, regen.base * 5, regen.casting * 5)
      .. "\n\n"
      .. (regen.rule and string.format(L.MP5_RULE_FMT, regen.rule) or L.MP5_FULL)
      .. (regen.stale and ("\n" .. L.MP5_STALE) or "")
    local mp5Row = addRow(
      rows,
      "s_mp5",
      L.MP5,
      string.format("%d", regen.now * 5),
      regen.rule and regen.casting < regen.base and "warn" or nil,
      tip
    )
    if mp5Row then
      mp5Row.tileLabel = L.MP5_TILE
    end
  end

  return { key = "spell", title = L.SPELL, rows = rows }
end

-- ---------------------------------------------------------------- mana regen

-- Mana regeneration as it is right now (user request 2026-12-15).
-- GetManaRegen gives two rates per second: base (no mana spent for 5 s) and
-- the one while casting (Blizzard's Camelot PaperDollFrame_SetManaRegen shows
-- the second as "combat" regen). Which one runs is the 5 second rule: from a
-- successful own cast that cost mana (C_Spell.GetSpellPowerCost, mana type 0)
-- the casting rate counts for 5 s. GetManaRegen is SecretWhenUnitStatsRestricted
-- (secret in combat): then the last plain rates count (memo). A spell ID that
-- is secret (SecretWhenUnitSpellCastRestricted) is not counted: unknown is
-- never a spend, so a hunter's Auto Shot cannot hold the rule.
local MANA_RULE = 5
local regenMemo -- { base, casting } last read plainly
local lastSpend -- GetTime() of the last own cast that cost mana

Data.MANA_EVENTS = { UNIT_SPELLCAST_SUCCEEDED = "player" }

local function costsMana(spellID)
  local api = type(C_Spell) == "table" and C_Spell or {}
  local costs = call(api.GetSpellPowerCost, spellID)
  if type(costs) ~= "table" or isSecret(costs) then
    return false
  end
  for _, cost in ipairs(costs) do
    if type(cost) == "table" and num(cost.type) == 0 and (num(cost.cost) or 0) > 0 then
      return true
    end
  end
  return false
end

-- UNIT_SPELLCAST_SUCCEEDED (unit, castGUID, spellID) for the player.
function Data.OnManaCast(_, _, _, spellID)
  local id = num(spellID)
  local spends = id and costsMana(id) or false
  ns.Log.Add("mana", "cast", "spell", spellID, "costsMana", spends)
  if not spends then
    return
  end
  lastSpend = num(call(GetTime))
  if lastSpend and type(C_Timer) == "table" and C_Timer.After and ns.RequestRefresh then
    C_Timer.After(MANA_RULE + 0.05, ns.RequestRefresh) -- back to the base rate
  end
end

-- { base, casting, now (per second), rule = seconds left or nil, stale } or nil.
function Data.ManaRegenNow()
  local rawBase, rawCasting = call(GetManaRegen)
  local base, casting = num(rawBase), num(rawCasting)
  local stale = false
  if base and casting then
    regenMemo = { base = base, casting = casting }
  elseif regenMemo then
    base, casting, stale = regenMemo.base, regenMemo.casting, true
  else
    return nil
  end
  local t = num(call(GetTime))
  local left = lastSpend and t and MANA_RULE - (t - lastSpend)
  local rule = left and left > 0 and math.ceil(left) or nil
  ns.Log.State(
    "mana",
    "regen",
    "raw",
    rawBase,
    "rawCasting",
    rawCasting,
    "base",
    base,
    "casting",
    casting,
    "stale",
    stale,
    "rule",
    rule ~= nil
  )
  return { base = base, casting = casting, now = rule and casting or base, rule = rule, stale = stale }
end

-- ---------------------------------------------------------------- vs. target

local RAID_BOSS_LEVEL = 63

-- The current attackable target as { name, levelText, level, defense };
-- without one, an enemy of your own level (like the game's skill panel).
local function currentTarget(playerLevel)
  local exists = call(UnitExists, "target")
  if isSecret(exists) then
    return { unknown = true }
  end
  local hostile = exists and call(UnitCanAttack, "player", "target")
  if isSecret(hostile) then
    return { unknown = true }
  end
  if exists == true and hostile == true then
    local name = str(call(UnitName, "target")) or L.TARGET
    local rawLevel = call(UnitLevel, "target")
    if isSecret(rawLevel) then
      return { unknown = true }
    end
    local level = num(rawLevel)
    local classification = str(call(UnitClassification, "target"))
    if classification == "worldboss" then
      return { name = name, levelText = "??", level = RAID_BOSS_LEVEL, defense = RAID_BOSS_LEVEL * 5, boss = true }
    end
    if level == -1 then
      -- Level ?? (not a world boss): its defense is unknown; nothing is
      -- computed against it (no guessing).
      return { name = name, levelText = "??", unknownDefense = true }
    end
    if level and level > 0 then
      local isPlayer = call(UnitIsPlayer, "target")
      return {
        name = name,
        levelText = tostring(level),
        level = level,
        defense = level * 5,
        player = isSecret(isPlayer) or isPlayer == true,
      }
    end
  end
  return {
    name = L.SAME_LEVEL,
    levelText = tostring(playerLevel),
    level = playerLevel,
    defense = playerLevel * 5,
    fallback = true,
  }
end

-- Short names for the weapon skills whose game name does not fit the row
-- (Locale.lua SKILL_SHORT_<skill line ID>). Only when the addon's texts are in
-- the client's language: the game's skill names come in the client language.
local SHORT_NAME_LOCALES = { enUS = true, enGB = true, deDE = true }
local function shortSkillName(id)
  local locale = str(call(GetLocale))
  if not (locale and SHORT_NAME_LOCALES[locale]) then
    return nil
  end
  return L["SKILL_SHORT_" .. tostring(id)]
end

-- A skill row in columns: +/- vs. target, bonus, current / max (right edge),
-- with a progress bar and the distance to the cap in the tooltip.
local function skillRow(key, label, s, opts)
  local max = s.max and s.max > 0 and s.max or nil
  local lines = {}
  if opts.equipped then
    lines[#lines + 1] = L.EQUIPPED
  end
  if max then
    if s.rank < max then
      lines[#lines + 1] = string.format(L.TO_CAP_FMT, max - s.rank, max)
      if opts.equipped and opts.weapon then
        lines[#lines + 1] = L.SKILL_RISES
      end
      if opts.eta then
        lines[#lines + 1] = string.format(L.SKILL_ETA_FMT, ns.LevelTime.Format(opts.eta))
      end
    else
      lines[#lines + 1] = L.AT_CAP
    end
  end
  if opts.extraTip then
    lines[#lines + 1] = opts.extraTip
  end
  return {
    key = key,
    partial = opts.partial,
    label = label,
    tipTitle = opts.fullName ~= label and opts.fullName or nil, -- full name over a shortened label
    labelColor = opts.equipped and "heading" or nil,
    marker = opts.equipped or nil, -- dot before the name: weapon in hand
    indent = opts.weapon or nil, -- names line up behind the dots
    value = max and string.format("%d / %d", s.rank, max) or tostring(s.rank),
    color = (max and s.rank < max) and "warn" or nil,
    barColor = (max and s.rank < max) and "warn" or "good",
    bonus = s.mod ~= 0 and signed(s.mod) or nil,
    pct = opts.pct,
    pctColor = opts.pctColor,
    columns = true,
    progress = max and math.min(1, s.rank / max) or nil,
    tip = #lines > 0 and table.concat(lines, "\n") or nil,
  }
end

local RANGED_SKILLS = {
  [SKILL.BOWS] = true,
  [SKILL.GUNS] = true,
  [SKILL.CROSSBOWS] = true,
  [SKILL.THROWN] = true,
  [SKILL.WANDS] = true,
}

-- Tooltip for a weapon row: what the skill alone changes against the target.
local function versusTip(foe, total, melee)
  local delta = (total - foe.defense) * SKILL_STEP
  local lines = {
    string.format("%s - " .. L.T_LEVEL_FMT, foe.name, foe.levelText, foe.defense),
    L.T_SKILL_PART,
    L.T_HIT .. ": " .. signedPct(delta),
    L.T_CRIT .. ": " .. signedPct(delta),
  }
  if melee then
    local chance, penalty = glancing(total, foe.defense)
    if chance then
      lines[#lines + 1] = L.T_GLANCE .. ": " .. string.format(L.T_GLANCE_FMT, chance, penalty)
    end
  end
  return table.concat(lines, "\n")
end

-- The one value behind a skill: how many attacks do not hit fully (no damage +
-- only glancing; ranged and against players: no damage). Returns the text,
-- its color and the split for the tooltip. The color follows the skill effect
-- against the target (as the tooltip's hit line): below its defense red, above
-- green, equal plain.
local function attackResult(total, foe, opts)
  local calcTip = opts.melee and L.R_CALC_TIP or L.R_CALC_RANGED_TIP
  if not opts.hit or (opts.melee and not opts.expertise) then
    return "...", nil, calcTip -- not known yet (logged in during combat)
  end
  local miss = missChance(total, foe.defense, opts.hit, foe.boss, opts.dual)
  local fail, split = miss, nil
  if opts.melee then
    local dodge, parry = avoidChance(total, foe.defense, opts.expertise, foe.boss)
    fail = math.min(100, miss + dodge + parry)
    split = string.format(L.R_SPLIT_TIP, miss, dodge, parry)
  end
  fail = math.floor(fail + 0.5)
  local glance = 0
  if opts.melee and not foe.player then
    local chance = glancing(total, foe.defense)
    if not chance then
      return "...", nil, calcTip -- without glancing the value would look far too good
    end
    glance = math.min(100 - fail, math.floor(chance + 0.5))
  end

  local lost = fail + glance
  local lines = { string.format("%s: %d%%", L.R_NOT_FULL, lost) }
  if split then
    lines[#lines + 1] = string.format("   %s: %d%% (%s)", L.R_FAIL, fail, split)
    lines[#lines + 1] = string.format("   %s: %d%%", L.R_GLANCE, glance)
    lines[#lines + 1] = string.format("%s: %d%%", L.R_FULL, 100 - lost)
  end
  lines[#lines + 1] = calcTip

  local color
  if total < foe.defense then
    color = "bad"
  elseif total > foe.defense then
    color = "good"
  end
  return string.format("%d%%", lost), color, table.concat(lines, "\n")
end

local function weaponSkillSection(skills, classicList, level, hit, expertise)
  local showEquipped, showOther = enabled("w_equipped"), enabled("w_other")
  if not showEquipped and not showOther then
    return nil
  end
  local rows = {}
  local foe = level and enabled("w_vs") and currentTarget(level) or nil
  local foeHidden = foe and foe.unknown
  if foeHidden then
    foe = nil
  end
  if foe and (not foe.fallback or enabled("w_vs_none")) then
    rows[1] = {
      key = "w_vs_target",
      label = foe.name,
      value = foe.unknownDefense and L.T_LEVEL_UNKNOWN or string.format(L.T_LEVEL_FMT, foe.levelText, foe.defense),
      labelColor = "heading",
      color = "dim",
      tip = L.W_VS_TIP,
    }
  end
  local equipped = {}
  for _, slot in ipairs({ SLOT_MAIN, SLOT_OFF, SLOT_RANGED }) do
    local id = skillForSlot(slot)
    if id then
      equipped[id] = true
    end
  end
  local mainID = mainHandSkill()
  if mainID then
    equipped[mainID] = true
  end
  local dual = isDualWielding()
  local offID = dual and skillForSlot(SLOT_OFF) or nil

  local function add(s, isEquipped, id)
    if (isEquipped and not showEquipped) or (not isEquipped and not showOther) then
      return
    end
    local total = s.rank + s.mod
    local melee = not RANGED_SKILLS[id]
    local pctText, pctColor, vs
    if foe and not foe.unknownDefense then
      local hand = not melee and "ranged" or (id == offID and id ~= mainID) and "off" or "main"
      local resultTip
      pctText, pctColor, resultTip = attackResult(total, foe, {
        melee = melee,
        dual = melee and dual,
        hit = hit[hand],
        expertise = expertise[hand],
      })
      vs = "\n" .. resultTip .. "\n\n" .. versusTip(foe, total, melee)
    end
    rows[#rows + 1] = skillRow("w:" .. s.name, shortSkillName(id) or s.name, s, {
      fullName = s.name,
      equipped = isEquipped,
      weapon = true,
      eta = ns.Session.SkillEta(id, s.rank, s.max),
      pct = pctText,
      pctColor = pctColor,
      partial = foeHidden or nil,
      extraTip = vs,
    })
  end

  local found = false
  for _, id in ipairs(WEAPON_SKILL_ORDER) do
    local s = skills[id]
    if s then
      found = true
      add(s, equipped[id], id)
    end
  end

  if not found and classicList then
    for _, s in ipairs(classicList) do
      if s.name ~= DEFENSE and s.rank > 0 then
        found = true
        add(s, false)
      end
    end
  end

  if not found then
    rows[#rows + 1] = { label = L.NONE_KNOWN, value = "", labelColor = "dim" }
  end
  return { key = "skills", title = L.WEAPON_SKILLS, rows = rows }
end

local function defenseSection(level, skills)
  local rows = {}

  -- The defense skill first, as current / max like the game's skill panel,
  -- then the values derived from it.
  local def = skills[SKILL.DEFENSE]
  local attackerSkill = level and level * 5
  if def and enabled("d_def") then
    rows[1] = skillRow("d_def", L.DEFENSE, def, {
      extraTip = level and ("\n" .. string.format(L.DEFENSE_TIP, level * 5)) or nil,
    })
  end
  if def then
    local total = def.rank + def.mod
    local tip = attackerSkill and string.format(L.DEFENSE_TIP, attackerSkill) or nil
    -- At the maximum level the raid boss (attack skill 315) is the attacker that counts.
    if tip and Data.AtMaxLevel(level) then
      local bossSkill = RAID_BOSS_LEVEL * 5
      local bossDiff = total - bossSkill
      tip = tip
        .. "\n"
        .. string.format(L.DEFENSE_BOSS_FMT, bossSkill, math.max(0, 5 + bossDiff * 0.04), signedPct(bossDiff * 0.04))
    end
    if attackerSkill then
      local diff = total - attackerSkill
      addRow(rows, "d_missed", L.MISSED_BY, pct(math.max(0, 5 + diff * 0.04)), nil, tip)
      if diff > 0 then
        addRow(rows, "d_critred", L.CRIT_REDUCTION, pct(diff * 0.04), "good", tip)
      end
    end
  end

  local _, rawArmor = call(UnitArmor, "player")
  local armor = num(rawArmor)
  if not armor and isSecret(rawArmor) then
    addRow(rows, "d_armor", L.ARMOR, show(rawArmor, "%d"))
  end
  if armor then
    addRow(rows, "d_armor", L.ARMOR, tostring(armor))
    if level then
      local dr = armorReduction(armor, level)
      local drBoss = armorReduction(armor, level + 3)
      local tip = string.format(L.ARMOR_DR_TIP, level, dr, level + 3, drBoss)
      addRow(rows, "d_armordr", L.ARMOR_DR, string.format("%.1f%%", dr), nil, tip)
      local last = rows[#rows]
      if last and last.key == "d_armordr" then
        last.pairLabel = L.ARMOR_DR_SHORT -- "Armor · Reduction" in the combined row (UI.lua)
      end
    end
  end

  addRow(rows, "d_dodge", L.DODGE, show(call(GetDodgeChance), "%.2f%%"))
  local rawParry = call(GetParryChance)
  if positive("parry", rawParry) then
    addRow(rows, "d_parry", L.PARRY, show(rawParry, "%.2f%%"))
  end
  if hasShield() then
    addRow(rows, "d_block", L.BLOCK, show(call(GetBlockChance), "%.2f%%"))
    local rawBlockValue = call(GetShieldBlock)
    if positive("blockValue", rawBlockValue) then
      addRow(rows, "d_blockval", L.BLOCK_VALUE, show(rawBlockValue, "%d"))
    end
  end

  -- Resistances below (one line in the window when rows are combined).
  for i = 2, 6 do
    local _, rawTotal = call(UnitResistance, "player", i)
    local total = num(rawTotal)
    local name = str(_G["RESISTANCE" .. i .. "_NAME"]) or ("Resist " .. i)
    if total then
      addRow(rows, "res" .. i, name, tostring(total), total == 0 and "dim" or nil)
    elseif isSecret(rawTotal) then
      addRow(rows, "res" .. i, name, show(rawTotal, "%d"))
    end
  end

  return { key = "defense", title = L.DEFENSE_SECTION, rows = rows }
end

-- ---------------------------------------------------------------- public

-- The glancing API is closed in combat: ask it beforehand for every enemy
-- level, and for the next few skill points of the weapons in hand.
local PRIME_SKILL_POINTS = 5
local PRIME_LEVELS_ABOVE = 5
local primed = {}

local function primeGlancing(level, s, isEquipped)
  if not s then
    return
  end
  local points = isEquipped and s.max and math.min(PRIME_SKILL_POINTS, s.max - s.rank) or 0
  for total = s.rank + s.mod, s.rank + s.mod + math.max(0, points) do
    local key = level .. ":" .. total
    if not primed[key] then
      local complete = true
      for foeLevel = 1, math.max(RAID_BOSS_LEVEL, level + PRIME_LEVELS_ABOVE) do
        if not glancing(total, foeLevel * 5) then
          complete = false
          break
        end
      end
      primed[key] = complete or nil
    end
  end
end

local function inLockdown()
  return type(InCombatLockdown) == "function" and InCombatLockdown()
end

-- Glancing values of the melee skills in `skills` (skill line -> GetSkill).
local function primeSkills(level, skills)
  if not level or not enabled("w_vs") then
    return
  end
  local mainID, offID = mainHandSkill(), skillForSlot(SLOT_OFF)
  for _, id in ipairs(WEAPON_SKILL_ORDER) do
    if not RANGED_SKILLS[id] then
      primeGlancing(level, skills[id], id == mainID or id == offID)
    end
  end
end

-- Reads what the game hides in combat (events, also with the window hidden).
function Data.Prime()
  if inLockdown() then
    return
  end
  readHit()
  readExpertise()
  local skills = {}
  for _, id in ipairs(WEAPON_SKILL_ORDER) do
    if not RANGED_SKILLS[id] then
      skills[id] = Data.GetSkill(id)
    end
  end
  primeSkills(num(call(UnitLevel, "player")), skills)
end

function Data.Collect()
  tileForced = {}
  if ns.GetTiles and ns.GetTiles() then
    for _, id in ipairs(Data.GetTileIds()) do
      tileForced[id] = true
    end
  end
  local level = num(call(UnitLevel, "player"))
  local hit, lastHit = readHit()
  local expertise = readExpertise()

  local skills = {}
  for _, id in ipairs(WEAPON_SKILL_ORDER) do
    skills[id] = Data.GetSkill(id)
  end
  skills[SKILL.DEFENSE] = Data.GetSkill(SKILL.DEFENSE)
  if not inLockdown() then
    primeSkills(level, skills) -- the skills just read, not a second time
  end

  local classicList
  if not next(skills) then
    classicList = scanClassicWeaponSkills()
    if classicList then
      for _, s in ipairs(classicList) do
        if s.name == DEFENSE then
          skills[SKILL.DEFENSE] = s
        end
      end
    end
  end

  -- Classic API fallback for the defense skill.
  if not skills[SKILL.DEFENSE] then
    local defBase, defMod = call(UnitDefense, "player")
    defBase, defMod = num(defBase), num(defMod) or 0
    if defBase and defBase > 0 then
      skills[SKILL.DEFENSE] = { name = DEFENSE or L.DEFENSE, rank = defBase, mod = defMod }
    end
  end

  local sections = {}
  local function push(section)
    if section and #section.rows > 0 then
      sections[#sections + 1] = section
    end
  end
  -- Status, level, attributes, offense, weapon skills, defense, gear, session.
  local sessionExtra = {}
  push(ns.Buffs.Section())
  push(warningSection())
  push(xpSection(level, sessionExtra))
  push(baseSection())
  push(meleeSection(level, skills, hit))
  push(rangedSection(hit))
  push(spellSection())
  push(weaponSkillSection(skills, classicList, level, lastHit, expertise))
  push(defenseSection(level, skills))
  push(gearSection())
  sessionExtra[#sessionExtra + 1] = hearthRow()
  push(sessionSection(sessionExtra, Data.AtMaxLevel(level)))

  if #sections == 0 then
    sections[1] =
      { key = "empty", title = "isiStatsForever", rows = { { label = L.ALL_HIDDEN, value = "", labelColor = "dim" } } }
  end
  return Data.ApplyCombatCache(sections)
end

-- /isistats debug: raw skill info so field names can be checked in game.
function Data.DebugDump(print)
  local hasSkillInfo = type(C_SkillInfo) == "table"
  print(
    "C_SkillInfo:",
    type(C_SkillInfo),
    "GetSkillLineInfoByID:",
    hasSkillInfo and type(C_SkillInfo.GetSkillLineInfoByID)
  )
  print(
    "GetSkillLineInfo:",
    type(GetSkillLineInfo),
    "UnitDefense:",
    type(UnitDefense),
    "UnitAttackBothHands:",
    type(UnitAttackBothHands),
    "GetHitModifier:",
    type(GetHitModifier)
  )
  print(
    "GetCombatRatingBonus:",
    type(GetCombatRatingBonus),
    "GetGlancingBlowChance:",
    type(GetGlancingBlowChance),
    "GetRangedHitModifier:",
    type(GetRangedHitModifier)
  )
  print("GetExpertise:", type(GetExpertise))
  print("gathering tracking:", ns.Tracking.State())
  print("stance:", ns.Warnings.StanceDebug())
  print("buff blockers:", ns.Warnings.BlockerDebug())
  local _, classToken = call(UnitClass, "player")
  for _, warning in ipairs(ns.Warnings.LIST) do
    if ns.Warnings.AppliesTo(warning, str(classToken)) then
      print("warning " .. warning.key .. ":", ns.Warnings.Peek(warning)) -- Peek: no once-only hint used up
    end
  end
  local buffs = ns.Buffs.Section()
  for _, row in ipairs(buffs and buffs.rows or {}) do
    print("buff " .. row.key .. ":", row.value, row.stale and "(last readable)" or "")
  end
  print("Settings:", type(Settings), "InterfaceOptions_AddCategory:", type(InterfaceOptions_AddCategory))
  local secret = Data.SecretApiNames()
  print("secret in combat:", #secret > 0 and table.concat(secret, ", ") or "-")
  print("in combat:", tostring(type(InCombatLockdown) == "function" and InCombatLockdown()))
  print("main hand skill line:", tostring(skillForSlot(SLOT_MAIN)), "off hand:", tostring(skillForSlot(SLOT_OFF)))
  -- Raw skill tables: confirms the field names isiStatsForever reads
  -- (rank / maxRank / modifier / tempPoints). Secret values print as <secret>.
  local api = hasSkillInfo and C_SkillInfo.GetSkillLineInfoByID
  local ids = { SKILL.DEFENSE }
  for _, id in ipairs(WEAPON_SKILL_ORDER) do
    ids[#ids + 1] = id
  end
  for _, id in ipairs(ids) do
    local info = api and call(api, id)
    if type(info) == "table" then
      local parts = {}
      for k, v in pairs(info) do
        local text = isSecret(v) and "<secret>" or tostring(v)
        parts[#parts + 1] = tostring(k) .. "=" .. text
      end
      table.sort(parts)
      print("skill " .. id .. ": " .. table.concat(parts, ", "))
    elseif info ~= nil then
      print("skill " .. id .. ": " .. (isSecret(info) and "<secret>" or tostring(info)))
    end
  end
  if ns.Warnings and ns.Warnings.LowDebug then
    ns.Warnings.LowDebug(print)
  end
end
