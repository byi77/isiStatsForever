local _, ns = ...
local L = ns.L
local U = ns.Util
local call, num, str, isSecret = U.call, U.num, U.str, U.isSecret

-- Target info (user request 2026-12-10): the "i" button in the title bar shows
-- what the game tells about another player in the target, who must stand in
-- inspect range. Two server requests, both only out of combat:
--   * Inspect (NotifyInspect -> INSPECT_READY, as Blizzard's Camelot
--     InspectFrame): talent points per tree from the inspect trait config
--     (Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID, as the Camelot talent
--     frame's tree headers read them) and the equipped item level.
--   * Statistics (SetAchievementComparisonUnit -> INSPECT_ACHIEVEMENT_READY ->
--     GetComparisonStatistic, the achievement window's comparison): highest
--     profession skills, most gold ever owned, gold acquired and a few counters.
-- The current gold and the professions as such are never sent for another
-- player; the statistics are the highest values ever reached.
local TargetInfo = {}
ns.TargetInfo = TargetInfo

local UNIT = "target"
local TIMEOUT = 15 -- seconds without an answer: give up
local REQUEST_GAP = 5 -- seconds between two requests of this addon
local FRESH = 60 -- seconds a reading counts as current
local EXTERNAL_HOLD = 5 -- seconds to keep off after another addon used the comparison
local INSPECT_CONFIG = -1 -- Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID

-- Statistic IDs: Achievement 1.60.1.71309 (deDE titles checked).
local GOLD = {
  { id = 334, label = "TI_GOLD_PEAK" }, -- Die größte Menge jemals besessenen Goldes
  { id = 328, label = "TI_GOLD_TOTAL" }, -- Erhaltenes Gold insgesamt
}
local PROFESSIONS = { -- "Höchste ...fertigkeit"
  { id = 1527, label = "TI_PROF_ALCHEMY" },
  { id = 1532, label = "TI_PROF_BLACKSMITHING" },
  { id = 1535, label = "TI_PROF_ENCHANTING" },
  { id = 1544, label = "TI_PROF_ENGINEERING" },
  { id = 1538, label = "TI_PROF_HERBALISM" },
  { id = 1536, label = "TI_PROF_LEATHERWORKING" },
  { id = 1537, label = "TI_PROF_MINING" },
  { id = 1541, label = "TI_PROF_SKINNING" },
  { id = 1542, label = "TI_PROF_TAILORING" },
  { id = 281, label = "TI_PROF_FIRST_AID" },
  { id = 1524, label = "TI_PROF_COOKING" },
  { id = 1519, label = "TI_PROF_FISHING" },
}
local COUNTERS = {
  { id = 107, label = "TI_KILLS" },
  { id = 98, label = "TI_QUESTS" },
  { id = 60, label = "TI_DEATHS" },
  { id = 932, label = "TI_DUNGEONS" },
  { id = 1487, label = "TI_KILLING_BLOWS" },
  { id = 588, label = "TI_HONOR_KILLS" },
  { id = 319, label = "TI_DUELS_WON" },
  { id = 320, label = "TI_DUELS_LOST" },
  { id = 342, label = "TI_EPICS" },
  { id = 339, label = "TI_MOUNTS" },
  { id = 193, label = "TI_BIG_HIT" },
}

local cache = {} -- guid -> { inspectAt, trees, itemLevel, statsAt, stats, points }
local pending -- { guid, inspectUntil, statsUntil }
local failed = {} -- guid -> reason of the last request ("far", "timeout", "busy")
local owner -- the button while the mouse is on it
local nextRequest, externalUntil = 0, 0
local internal, ownsComparison = false, false

local function now()
  return num(call(GetTime)) or 0
end

local function flag(fn, ...)
  local v = call(fn, ...)
  if isSecret(v) then
    return nil
  end
  return v and true or false
end

-- GUID of another player in the target, else nil.
local function targetGUID()
  if not flag(UnitExists, UNIT) or not flag(UnitIsPlayer, UNIT) or flag(UnitIsUnit, UNIT, "player") ~= false then
    return nil
  end
  return str(call(UnitGUID, UNIT))
end

local function inFight()
  return flag(InCombatLockdown) ~= false
end

local function inspectFrameShown()
  return type(InspectFrame) == "table" and InspectFrame.IsShown and InspectFrame:IsShown() and true or false
end

local function comparisonShown()
  local frame = AchievementFrame
  return type(frame) == "table" and frame.IsShown and frame:IsShown() and frame.isComparison and true or false
end

-- Blizzard's achievement comparison frame listens for INSPECT_ACHIEVEMENT_READY
-- even while hidden and then reads a request it did not send. Let it listen
-- only while it is visible (its scripts stay as they are). Done before every
-- request, so it also catches the achievement UI loaded on demand later.
local guarded
local function guardComparison()
  local comparison = AchievementFrameComparison
  if guarded or type(comparison) ~= "table" or type(comparison.HookScript) ~= "function" then
    return
  end
  guarded = true
  local function sync(self)
    if self:IsVisible() then
      self:RegisterEvent("INSPECT_ACHIEVEMENT_READY")
    else
      self:UnregisterEvent("INSPECT_ACHIEVEMENT_READY")
    end
  end
  comparison:HookScript("OnShow", sync)
  comparison:HookScript("OnHide", sync)
  sync(comparison)
end

local function releaseComparison()
  if ownsComparison then
    ownsComparison = false
    internal = true
    call(ClearAchievementComparisonUnit)
    internal = false
  end
end

-- Another addon or the achievement window set or cleared the comparison.
local hooked
local function hookComparison()
  if hooked or type(hooksecurefunc) ~= "function" then
    return
  end
  local function displaced()
    if internal then
      return
    end
    ownsComparison = false
    externalUntil = now() + EXTERNAL_HOLD
    if pending and pending.statsUntil then
      pending.statsUntil = nil
      failed[pending.guid] = "busy"
    end
  end
  local okSet = type(SetAchievementComparisonUnit) == "function"
    and pcall(hooksecurefunc, "SetAchievementComparisonUnit", displaced)
  local okClear = type(ClearAchievementComparisonUnit) == "function"
    and pcall(hooksecurefunc, "ClearAchievementComparisonUnit", displaced)
  hooked = okSet and okClear
end

-- Talent points per tree: { { name, spent } }. configID: the inspected
-- player's config when nil, else the own active one.
local function readTrees(configID)
  local traits = type(C_Traits) == "table" and C_Traits or {}
  local consts = type(Constants) == "table" and type(Constants.TraitConsts) == "table" and Constants.TraitConsts
  configID = configID or consts and num(consts.INSPECT_TRAIT_CONFIG_ID) or INSPECT_CONFIG
  local config = call(traits.GetConfigInfo, configID)
  local treeID = type(config) == "table" and type(config.treeIDs) == "table" and num(config.treeIDs[1])
  local displays = treeID and call(traits.GetGroupDisplayInfoByTreeID, treeID)
  if type(displays) ~= "table" then
    return nil
  end
  local groupIDs = {}
  for _, display in ipairs(displays) do
    local groupID = type(display) == "table" and num(display.groupID)
    if groupID then
      groupIDs[#groupIDs + 1] = groupID
    end
  end
  local infos = call(traits.GetGroupCurrencyInfo, configID, groupIDs)
  if type(infos) ~= "table" then
    return nil
  end
  local spent = {}
  for _, info in ipairs(infos) do
    local groupID = type(info) == "table" and num(info.traitNodeGroupID)
    local currency = groupID and type(info.currencyInfos) == "table" and info.currencyInfos[1]
    if groupID then
      spent[groupID] = type(currency) == "table" and num(currency.spent) or 0
    end
  end
  local trees = {}
  for _, display in ipairs(displays) do
    local groupID = type(display) == "table" and num(display.groupID)
    local name = groupID and str(display.displayName)
    if name then
      trees[#trees + 1] = { name = name, spent = spent[groupID] or 0 }
    end
  end
  return #trees > 0 and trees or nil
end

-- A statistic as the game formats it (money with coin icons); nil for none.
-- fn: GetComparisonStatistic (the compared player) or GetStatistic (own).
local function statistic(fn, id)
  local raw = call(fn, id)
  if type(raw) == "number" and not isSecret(raw) then
    raw = tostring(raw)
  end
  local text = str(raw)
  if not text or text == "--" or text == "-" or text == "0" then
    return nil
  end
  return text
end

local function readStats(fn)
  local stats = {}
  for _, list in ipairs({ GOLD, PROFESSIONS, COUNTERS }) do
    for _, entry in ipairs(list) do
      stats[entry.id] = statistic(fn, entry.id)
    end
  end
  return stats
end

local function entryOf(guid)
  cache[guid] = cache[guid] or {}
  return cache[guid]
end

local function render()
  if owner and type(GameTooltip) == "table" and GameTooltip:IsOwned(owner) then
    TargetInfo.Show(owner)
  end
end

local function finishInspect(guid)
  local entry = entryOf(guid)
  entry.trees = readTrees()
  local paper = type(C_PaperDollInfo) == "table" and C_PaperDollInfo or {}
  entry.itemLevel = num(call(paper.GetInspectItemLevel, UNIT))
  entry.inspectAt = now()
  ns.Log.Add("target", "inspect read", "trees", entry.trees, "itemLevel", entry.itemLevel)
  if not inspectFrameShown() then
    call(ClearInspectPlayer)
  end
end

-- Sends what is missing for the target; false when nothing could be sent.
local function request(guid)
  if inFight() then
    return false
  end
  -- CanInspect: inspectable at all; CheckInteractDistance(unit, 1): inspect
  -- range (only out of combat, which is the case here).
  local inRange = call(CheckInteractDistance, UNIT, 1) -- bool, never nil; nil = no such function
  ns.Log.Add("target", "request", "canInspect", call(CanInspect, UNIT, false), "inRange", inRange)
  if not flag(CanInspect, UNIT, false) or (not isSecret(inRange) and inRange == false) then
    failed[guid] = "far"
    return false
  end
  local t = now()
  local readyAt = math.max(nextRequest, externalUntil)
  if t < readyAt then
    if type(C_Timer) == "table" and C_Timer.After then
      C_Timer.After(readyAt - t + 0.05, function()
        if owner and targetGUID() == guid then
          TargetInfo.Load()
          render()
        end
      end)
    end
    return true
  end
  local entry = entryOf(guid)
  failed[guid] = nil
  pending = { guid = guid }
  if not entry.inspectAt or t - entry.inspectAt > FRESH then
    if inspectFrameShown() then
      local unit = InspectFrame.unit
      if unit and str(call(UnitGUID, unit)) == guid then
        finishInspect(guid)
      end
    elseif type(NotifyInspect) == "function" then
      call(NotifyInspect, UNIT)
      pending.inspectUntil = t + TIMEOUT
    end
  end
  if not entry.statsAt or t - entry.statsAt > FRESH then
    if comparisonShown() then
      failed[guid] = "busy"
    elseif type(SetAchievementComparisonUnit) == "function" then
      guardComparison()
      hookComparison()
      internal = true
      local ok = call(SetAchievementComparisonUnit, UNIT)
      internal = false
      if ok ~= false then
        ownsComparison = true
        pending.statsUntil = t + TIMEOUT
      end
    end
  end
  nextRequest = t + REQUEST_GAP
  ns.Log.Add(
    "target",
    "sent",
    "inspect",
    pending.inspectUntil ~= nil,
    "stats",
    pending.statsUntil ~= nil,
    "failed",
    failed[guid]
  )
  if not pending.inspectUntil and not pending.statsUntil then
    pending = nil
  elseif type(C_Timer) == "table" and C_Timer.After then
    C_Timer.After(TIMEOUT + 0.1, function()
      TargetInfo.Expire()
      render()
    end)
  end
  return true
end

-- Requests that ran out without an answer.
function TargetInfo.Expire()
  if not pending then
    return
  end
  local t = now()
  if pending.inspectUntil and t > pending.inspectUntil then
    ns.Log.Add("target", "timeout", "part", "inspect")
    pending.inspectUntil = nil
    failed[pending.guid] = failed[pending.guid] or "timeout"
  end
  if pending.statsUntil and t > pending.statsUntil then
    ns.Log.Add("target", "timeout", "part", "stats")
    pending.statsUntil = nil
    failed[pending.guid] = failed[pending.guid] or "timeout"
    releaseComparison()
  end
  if not pending.inspectUntil and not pending.statsUntil then
    pending = nil
  end
end

-- Starts the requests for the current target unless a fresh reading exists.
function TargetInfo.Load()
  local guid = targetGUID()
  if not guid or (pending and pending.guid == guid) then
    return
  end
  if pending then -- another target: the old answers no longer matter
    releaseComparison()
    pending = nil
  end
  local entry = cache[guid]
  local t = now()
  if entry and entry.inspectAt and entry.statsAt and t - entry.inspectAt <= FRESH and t - entry.statsAt <= FRESH then
    return
  end
  request(guid)
end

-- Registered by Core (its frame hands them over).
TargetInfo.EVENTS = {
  INSPECT_READY = true,
  INSPECT_ACHIEVEMENT_READY = true,
  PLAYER_TARGET_CHANGED = true,
  PLAYER_REGEN_DISABLED = true,
}

function TargetInfo.OnEvent(event, arg1)
  if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_TARGET_CHANGED" then
    if pending and (event == "PLAYER_REGEN_DISABLED" or targetGUID() ~= pending.guid) then
      releaseComparison()
      pending = nil
    end
    render()
    return
  end
  local guid = str(arg1)
  if not pending or not guid or guid ~= pending.guid or targetGUID() ~= guid then
    ns.Log.Add("target", "answer ignored", "event", event, "pending", pending ~= nil, "secretGuid", isSecret(arg1))
    return
  end
  if event == "INSPECT_READY" and pending.inspectUntil then
    pending.inspectUntil = nil
    finishInspect(guid)
  elseif event == "INSPECT_ACHIEVEMENT_READY" and pending.statsUntil then
    pending.statsUntil = nil
    local entry = entryOf(guid)
    entry.stats = readStats(GetComparisonStatistic)
    entry.points = str(call(GetComparisonAchievementPoints)) or num(call(GetComparisonAchievementPoints))
    entry.statsAt = now()
    local n = 0
    for _ in pairs(entry.stats) do
      n = n + 1
    end
    ns.Log.Add("target", "stats read", "values", n, "points", entry.points)
    releaseComparison()
  end
  if not pending.inspectUntil and not pending.statsUntil then
    pending = nil
  end
  render()
end

-- ---------------------------------------------------------------- tooltip

local function rgb(key)
  local c = ns.Colors and ns.Colors[key] or { 1, 1, 1 }
  return c[1], c[2], c[3]
end

local function line(text, key)
  local r, g, b = rgb(key or "label")
  GameTooltip:AddLine(text, r, g, b, true)
end

local function pair(left, right, key)
  local lr, lg, lb = rgb("label")
  local rr, rg, rb = rgb(key or "value")
  GameTooltip:AddDoubleLine(left, right, lr, lg, lb, rr, rg, rb)
end

local function heading(text)
  GameTooltip:AddLine(" ")
  line(text, "section")
end

local function joined(list, sep)
  local parts = {}
  for _, v in ipairs(list) do
    if v then
      parts[#parts + 1] = v
    end
  end
  return #parts > 0 and table.concat(parts, sep) or nil
end

-- Head: name and level, race and class with the guild, then rank and state.
local function header()
  local name = str(call(GetUnitName, UNIT, true)) or str(call(UnitName, UNIT)) or "?"
  local level = num(call(UnitLevel, UNIT))
  local hr, hg, hb = rgb("heading")
  local vr, vg, vb = rgb("value")
  GameTooltip:AddDoubleLine(
    name,
    level and level > 0 and string.format(L.TI_LEVEL_FMT, level) or "",
    hr,
    hg,
    hb,
    vr,
    vg,
    vb
  )
  local guild, rank = call(GetGuildInfo, UNIT)
  guild, rank = str(guild), str(rank)
  local who = joined({ str(call(UnitRace, UNIT)), str(call(UnitClass, UNIT)) }, " ")
  local lr, lg, lb = rgb("label")
  local ar, ag, ab = rgb("accent")
  GameTooltip:AddDoubleLine(who or "", guild and string.format("<%s>", guild) or "", lr, lg, lb, ar, ag, ab)
  local state = joined({
    rank,
    flag(UnitIsPVP, UNIT) and L.TI_PVP or nil,
    (flag(UnitInRaid, UNIT) or flag(UnitInParty, UNIT)) and L.TI_GROUP or nil,
  }, " · ")
  if state then
    line(state, "dim")
  end
end

-- "Gebrechen  31 / 20 / 0": the tree with the most points, then all trees.
local function talentText(trees)
  local top, points = nil, {}
  for _, tree in ipairs(trees) do
    points[#points + 1] = tostring(tree.spent)
    if tree.spent > 0 and (not top or tree.spent > top.spent) then
      top = tree
    end
  end
  if not top then
    return L.TI_NO_POINTS
  end
  return string.format("%s  %s", top.name, table.concat(points, " / "))
end

local function count(stats, id)
  return stats[id] or "0"
end

-- Overview: what tells most at a glance.
local function overview(entry)
  local stats = entry.stats or {}
  if not (entry.trees or entry.itemLevel or entry.points or stats[334] or stats[328]) then
    return
  end
  heading(L.TI_OVERVIEW)
  if entry.trees then
    pair(L.TI_TALENTS, talentText(entry.trees))
  end
  if entry.itemLevel and entry.itemLevel > 0 then
    pair(L.TI_ITEM_LEVEL, string.format("%.0f", entry.itemLevel))
  end
  if entry.points then
    pair(L.TI_POINTS, tostring(entry.points))
  end
  for _, gold in ipairs(GOLD) do
    if stats[gold.id] then
      pair(L[gold.label], stats[gold.id])
    end
  end
end

-- Professions with a value, highest first.
local function professions(stats)
  local list = {}
  for index, prof in ipairs(PROFESSIONS) do
    local value = stats[prof.id]
    if value then
      list[#list + 1] = { label = L[prof.label], value = value, n = tonumber(value) or 0, index = index }
    end
  end
  table.sort(list, function(a, b)
    if a.n ~= b.n then
      return a.n > b.n
    end
    return a.index < b.index
  end)
  heading(L.TI_PROFESSIONS)
  if #list == 0 then
    line(L.TI_NONE, "dim")
  end
  for _, prof in ipairs(list) do
    pair(prof.label, prof.value)
  end
end

-- Statistics, related counters in one line.
local function counters(stats)
  heading(L.TI_COUNTERS)
  pair(L.TI_KILLS, count(stats, 107))
  pair(L.TI_QUESTS, count(stats, 98))
  pair(L.TI_DEATHS, count(stats, 60))
  pair(L.TI_DUNGEONS, count(stats, 932))
  if stats[588] or stats[1487] then
    pair(L.TI_PVP_KILLS, string.format("%s / %s", count(stats, 588), count(stats, 1487)))
  end
  if stats[319] or stats[320] then
    pair(L.TI_DUELS, string.format("%s : %s", count(stats, 319), count(stats, 320)))
  end
  pair(L.TI_EPICS_MOUNTS, string.format("%s / %s", count(stats, 342), count(stats, 339)))
  if stats[193] then
    pair(L.TI_BIG_HIT, stats[193])
  end
end

-- ---------------------------------------------------------------- NPCs

-- User request 2026-12-10: NPCs too, only out of combat (Show returns before
-- this in a fight). Only what the game tells about the unit right here, no
-- server request; every value through the secret checks (creature type and
-- family are SecretWhenUnitIdentityRestricted), health left out.
local RAID_BOSS_DEFENSE = 315 -- "Schlachtzugsboss" = level 63 (game's skill panel)
local CLASSIFICATION = {
  worldboss = { "TI_NPC_BOSS", "bad" },
  rareelite = { "TI_NPC_RAREELITE", "warn" },
  elite = { "TI_NPC_ELITE", "warn" },
  rare = { "TI_NPC_RARE", "accent" },
}

-- You in the target (user request 2026-12-14): the same view from your own
-- data, no server request and no range: own trait config (C_ClassTalents
-- .GetActiveConfigID, as Vip.lua), GetAverageItemLevel's equipped value,
-- GetTotalAchievementPoints and GetStatistic (both as Blizzard's Mainline
-- achievement window, which Forever loads).
local function targetSelf()
  return flag(UnitExists, UNIT) and flag(UnitIsUnit, UNIT, "player") == true
end

local function selfEntry()
  local talents = type(C_ClassTalents) == "table" and C_ClassTalents or {}
  local configID = num(call(talents.GetActiveConfigID))
  local _, equipped = call(GetAverageItemLevel)
  return {
    trees = configID and readTrees(configID) or nil,
    itemLevel = num(equipped),
    points = num(call(GetTotalAchievementPoints)),
    stats = readStats(GetStatistic),
  }
end

-- Another unit (not a player, not you) in the target.
local function targetNPC()
  return flag(UnitExists, UNIT) and flag(UnitIsPlayer, UNIT) == false and flag(UnitIsUnit, UNIT, "player") == false
end

local function npcInfo()
  local name = str(call(UnitName, UNIT)) or "?"
  local level = num(call(UnitLevel, UNIT))
  local classification = str(call(UnitClassification, UNIT))
  local boss = classification == "worldboss"
  local hr, hg, hb = rgb("heading")
  local vr, vg, vb = rgb("value")
  local levelText = (boss or level == -1) and "??" or (level and level > 0 and tostring(level)) or nil
  GameTooltip:AddDoubleLine(
    name,
    levelText and string.format(L.TI_LEVEL_TEXT_FMT, levelText) or "",
    hr,
    hg,
    hb,
    vr,
    vg,
    vb
  )
  local kind = joined({ str(call(UnitCreatureType, UNIT)), str(call(UnitCreatureFamily, UNIT)) }, " · ")
  local class = CLASSIFICATION[classification or ""]
  local lr, lg, lb = rgb("label")
  local cr, cg, cb = rgb(class and class[2] or "value")
  GameTooltip:AddDoubleLine(kind or "", class and L[class[1]] or "", lr, lg, lb, cr, cg, cb)

  heading(L.TI_OVERVIEW)
  local reaction = num(call(UnitReaction, UNIT, "player"))
  if reaction then
    local text, key = L.TI_FRIENDLY, "good"
    if reaction <= 3 then
      text, key = L.TI_HOSTILE, "bad"
    elseif reaction == 4 then
      text, key = L.TI_NEUTRAL, "warn"
    end
    pair(L.TI_REACTION, text, key)
  end
  local mine = num(call(UnitLevel, "player"))
  if boss then
    pair(L.TI_DEFENSE, tostring(RAID_BOSS_DEFENSE))
  elseif level and level > 0 then
    pair(L.TI_DEFENSE, tostring(level * 5))
    if mine then
      local diff = level - mine
      pair(
        L.TI_LEVEL_DIFF,
        diff > 0 and ("+" .. diff) or tostring(diff),
        diff >= 3 and "bad" or diff > 0 and "warn" or "value"
      )
    end
  else
    pair(L.TI_DEFENSE, "??")
  end
  local notes = {}
  if flag(UnitPlayerControlled, UNIT) then
    notes[#notes + 1] = { L.TI_PET, "dim" }
  end
  local quest = type(C_QuestLog) == "table" and C_QuestLog.UnitIsRelatedToActiveQuest or nil
  if flag(quest, UNIT) then
    notes[#notes + 1] = { L.TI_QUEST, "accent" }
  end
  if flag(UnitIsTapDenied, UNIT) then
    notes[#notes + 1] = { L.TI_TAPPED, "warn" }
  end
  if #notes > 0 then
    GameTooltip:AddLine(" ")
    for _, note in ipairs(notes) do
      line(note[1], note[2])
    end
  end
end

function TargetInfo.Show(button)
  owner = button
  GameTooltip:SetOwner(button, "ANCHOR_BOTTOMLEFT")
  -- User 2026-12-10: only out of combat; in a fight nothing, not even old values.
  if inFight() then
    GameTooltip:AddLine(L.TI_TITLE, rgb("heading"))
    line(L.TI_COMBAT, "warn")
    GameTooltip:Show()
    return
  end
  local guid = targetGUID()
  if not guid then
    if targetSelf() then
      local entry = selfEntry()
      header()
      overview(entry)
      professions(entry.stats)
      counters(entry.stats)
      GameTooltip:AddLine(" ")
      line(L.TI_NOTE, "dim")
    elseif targetNPC() then
      npcInfo()
    else
      GameTooltip:AddLine(L.TI_TITLE, rgb("heading"))
      line(L.TI_NO_PLAYER)
    end
    GameTooltip:Show()
    return
  end
  TargetInfo.Expire()
  local entry = cache[guid] or {}
  header()
  if pending and pending.guid == guid then
    GameTooltip:AddLine(" ")
    line(L.TI_WAIT, "accent")
  elseif failed[guid] and not (entry.inspectAt and entry.statsAt) then
    GameTooltip:AddLine(" ")
    line(L["TI_FAIL_" .. failed[guid]:upper()], "warn")
  end
  overview(entry)
  if entry.stats then
    professions(entry.stats)
    counters(entry.stats)
    GameTooltip:AddLine(" ")
    line(L.TI_NOTE, "dim")
  end
  GameTooltip:Show()
end

-- Mouse on the button: show what is known and fetch the rest.
function TargetInfo.OnEnter(button)
  owner = button
  TargetInfo.Load()
  TargetInfo.Show(button)
end

function TargetInfo.OnLeave()
  owner = nil
  if type(GameTooltip) == "table" then
    GameTooltip:Hide()
  end
end
