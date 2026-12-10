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
  { id = 349, label = "TI_FLIGHTS" },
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

-- Talent points per tree of the inspected player: { { name, spent } }.
local function readTrees()
  local traits = type(C_Traits) == "table" and C_Traits or {}
  local consts = type(Constants) == "table" and type(Constants.TraitConsts) == "table" and Constants.TraitConsts
  local configID = consts and num(consts.INSPECT_TRAIT_CONFIG_ID) or INSPECT_CONFIG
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
local function statistic(id)
  local raw = call(GetComparisonStatistic, id)
  if type(raw) == "number" and not isSecret(raw) then
    raw = tostring(raw)
  end
  local text = str(raw)
  if not text or text == "--" or text == "-" or text == "0" then
    return nil
  end
  return text
end

local function readStats()
  local stats = {}
  for _, list in ipairs({ GOLD, PROFESSIONS, COUNTERS }) do
    for _, entry in ipairs(list) do
      stats[entry.id] = statistic(entry.id)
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
    pending.inspectUntil = nil
    failed[pending.guid] = failed[pending.guid] or "timeout"
  end
  if pending.statsUntil and t > pending.statsUntil then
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
    return
  end
  if event == "INSPECT_READY" and pending.inspectUntil then
    pending.inspectUntil = nil
    finishInspect(guid)
  elseif event == "INSPECT_ACHIEVEMENT_READY" and pending.statsUntil then
    pending.statsUntil = nil
    local entry = entryOf(guid)
    entry.stats = readStats()
    entry.points = str(call(GetComparisonAchievementPoints)) or num(call(GetComparisonAchievementPoints))
    entry.statsAt = now()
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

local function pair(left, right)
  local lr, lg, lb = rgb("label")
  local rr, rg, rb = rgb("value")
  GameTooltip:AddDoubleLine(left, right, lr, lg, lb, rr, rg, rb)
end

local function heading(text)
  GameTooltip:AddLine(" ")
  line(text, "section")
end

local function pairs_of(list, stats)
  local shown = 0
  for _, entry in ipairs(list) do
    local value = stats[entry.id]
    if value then
      pair(L[entry.label], value)
      shown = shown + 1
    end
  end
  return shown
end

-- "Stufe 42 Mensch Krieger", guild with rank and the PvP / group state.
local function basics()
  local name = str(call(GetUnitName, UNIT, true)) or str(call(UnitName, UNIT)) or "?"
  GameTooltip:AddLine(name, rgb("heading"))
  local level = num(call(UnitLevel, UNIT))
  local race = str(call(UnitRace, UNIT))
  local class = str(call(UnitClass, UNIT))
  local parts = {}
  if level and level > 0 then
    parts[#parts + 1] = string.format(L.TI_LEVEL_FMT, level)
  end
  parts[#parts + 1] = race
  parts[#parts + 1] = class
  if #parts > 0 then
    line(table.concat(parts, " "), "value")
  end
  local guild, rank = call(GetGuildInfo, UNIT)
  guild, rank = str(guild), str(rank)
  if guild then
    pair(L.TI_GUILD, rank and string.format("%s (%s)", guild, rank) or guild)
  end
  local state = {}
  if flag(UnitIsPVP, UNIT) then
    state[#state + 1] = L.TI_PVP
  end
  if flag(UnitInRaid, UNIT) or flag(UnitInParty, UNIT) then
    state[#state + 1] = L.TI_GROUP
  end
  if #state > 0 then
    line(table.concat(state, " · "), "dim")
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
    GameTooltip:AddLine(L.TI_TITLE, rgb("heading"))
    line(L.TI_NO_PLAYER)
    GameTooltip:Show()
    return
  end
  TargetInfo.Expire()
  local entry = cache[guid] or {}
  basics()
  local waiting = pending and pending.guid == guid
  if waiting then
    GameTooltip:AddLine(" ")
    line(L.TI_WAIT, "accent")
  elseif failed[guid] and not (entry.inspectAt and entry.statsAt) then
    GameTooltip:AddLine(" ")
    line(L["TI_FAIL_" .. failed[guid]:upper()], "warn")
  end
  if entry.trees or entry.itemLevel then
    heading(L.TI_TALENTS)
    for _, tree in ipairs(entry.trees or {}) do
      pair(tree.name, tostring(tree.spent))
    end
    if entry.itemLevel and entry.itemLevel > 0 then
      pair(L.TI_ITEM_LEVEL, string.format("%.0f", entry.itemLevel))
    end
  end
  local stats = entry.stats
  if stats then
    heading(L.TI_PROFESSIONS)
    if pairs_of(PROFESSIONS, stats) == 0 then
      line(L.TI_NONE, "dim")
    end
    heading(L.TI_GOLD)
    if pairs_of(GOLD, stats) == 0 then
      line(L.TI_NONE, "dim")
    end
    heading(L.TI_COUNTERS)
    pairs_of(COUNTERS, stats)
    if entry.points then
      pair(L.TI_POINTS, tostring(entry.points))
    end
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
