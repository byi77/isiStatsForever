local _, ns = ...
local L = ns.L
local U = ns.Util
local call, num, str, isSecret = U.call, U.num, U.str, U.isSecret

-- Quest items in the bags that no quest needs any more (user request
-- 2026-11-29). Safety first (user decision 2026-11-29: never risk deleting an
-- item that is still needed): an item is only reported when the game confirms
-- it is done with it.
--   * It starts a quest (C_Container.GetContainerItemQuestInfo questID) and
--     that quest is flagged completed.
--   * Or it was seen named by quests in the log (objectives, description,
--     objective text: delivery letters are only named there), every one of
--     those quests is flagged completed now, none is repeatable, and no quest
--     in the log names it.
-- Everything else stays silent: an item no quest was ever seen with may belong
-- to a quest not taken yet or a repeatable turn-in. An abandoned quest is not
-- completed, so its items stay. The objectives carry no item IDs: the name is
-- the link, kept per item in IsiStatsCharDB.questItemQuests. It is only a
-- hint: the tooltip says that destroying or selling is at the user's own risk
-- (user request 2026-11-29), as do the README and the CurseForge text.
local QuestItems = {}
ns.QuestItems = QuestItems

local QUEST_CLASS = 12 -- Enum.ItemClass.Questitem
local BAG_FIRST, BAG_LAST = 0, 4 -- backpack and the four bag slots

local spare = {} -- itemID -> text for the tooltip: found by the last scan
local logLoaded = false -- a QUEST_LOG_UPDATE came: the log is filled

-- The scan reads every bag slot and every log quest with its texts. Warnings.Update runs it on many events
-- (QUEST_LOG_UPDATE comes in bursts, BAG_UPDATE_DELAYED, combat start and end, the 30 s ticker): StutterAlert
-- showed a 438 ms frame 2026-11-30. Now it scans again only after the log or the bags changed, at most every
-- SCAN_GAP seconds and never in combat; in between the last result stands.
local SCAN_GAP = 2
local dirty, lastScan, lastList = true, nil, nil

-- Core: QUEST_LOG_UPDATE. Before it the log can read empty after a login.
function QuestItems.OnQuestLog()
  logLoaded = true
  dirty = true
end

-- Core: BAG_UPDATE_DELAYED.
function QuestItems.OnBags()
  dirty = true
end

local function questLog()
  return type(C_QuestLog) == "table" and C_QuestLog or {}
end

-- itemID -> { [questID] = { title, repeatable } } seen naming it, per character.
local function memory()
  local db = type(IsiStatsCharDB) == "table" and IsiStatsCharDB
  if not db then
    return nil
  end
  db.questItemQuests = type(db.questItemQuests) == "table" and db.questItemQuests or {}
  return db.questItemQuests
end

-- The quests in the log with all their texts, or nil when the game does not say.
local function logQuests()
  local log = questLog()
  local count = num(call(log.GetNumQuestLogEntries))
  if not count or type(log.GetInfo) ~= "function" then
    return nil
  end
  local quests = {}
  for index = 1, count do
    local info = call(log.GetInfo, index)
    local header = type(info) == "table" and info.isHeader
    if isSecret(header) then
      return nil
    end
    local questID = type(info) == "table" and not header and num(info.questID)
    if questID then
      local texts = {}
      local function add(text)
        text = str(text)
        if text and text ~= "" then
          texts[#texts + 1] = text
        end
      end
      local objectives = call(log.GetQuestObjectives, questID)
      if type(objectives) == "table" then
        for _, objective in ipairs(objectives) do
          add(type(objective) == "table" and objective.text)
        end
      end
      local description, objectiveText = call(GetQuestLogQuestText, index)
      add(description)
      add(objectiveText)
      local repeatable = call(log.IsRepeatableQuest, questID)
      quests[#quests + 1] = {
        id = questID,
        title = str(info.title) or str(call(log.GetTitleForQuestID, questID)),
        texts = texts,
        repeatable = repeatable == true or isSecret(repeatable) or nil,
      }
    end
  end
  return quests
end

-- The log quests naming this item.
local function namedBy(name, quests)
  local found = {}
  for _, quest in ipairs(quests) do
    for _, text in ipairs(quest.texts) do
      if text:find(name, 1, true) then
        found[#found + 1] = quest
        break
      end
    end
  end
  return found
end

local function completed(questID)
  local done = call(questLog().IsQuestFlaggedCompleted, questID)
  if isSecret(done) then
    return nil
  end
  return done == true
end

-- Tooltip text when the game is done with the item, else nil.
local function spareText(itemID, name, questInfo, quests, known)
  local starts = type(questInfo) == "table" and num(questInfo.questID)
  local marked = type(questInfo) == "table" and questInfo.isQuestItem
  if isSecret(marked) then
    return nil
  end
  if starts then
    if completed(starts) then
      local title = str(call(questLog().GetTitleForQuestID, starts))
      return string.format(L.QUEST_ITEM_DONE_FMT, title or L.QUEST_ITEM_STARTER)
    end
    return nil -- it can still start its quest
  end
  local item = type(C_Item) == "table" and C_Item or {}
  local _, _, _, _, _, classID = call(item.GetItemInfoInstant or GetItemInfoInstant, itemID)
  if (marked ~= true and num(classID) ~= QUEST_CLASS) or not name or not known then
    return nil
  end
  local now = namedBy(name, quests)
  if #now > 0 then
    known[itemID] = type(known[itemID]) == "table" and known[itemID] or {}
    for _, quest in ipairs(now) do
      known[itemID][quest.id] = { title = quest.title, repeatable = quest.repeatable }
    end
    return nil -- a quest in the log needs it
  end
  local seen = known[itemID]
  if type(seen) ~= "table" or next(seen) == nil then
    return nil -- never seen with a quest: it may be for one not taken yet
  end
  local titles = {}
  for questID, quest in pairs(seen) do
    if type(quest) ~= "table" or quest.repeatable or not completed(questID) then
      return nil
    end
    titles[#titles + 1] = str(quest.title) or tostring(questID)
  end
  table.sort(titles)
  return string.format(L.QUEST_ITEM_DONE_FMT, table.concat(titles, ", "))
end

-- Scans the bags: list of { id, name } the game is done with, or nil when the
-- quest log is not known yet. Remembers them for the tooltip.
function QuestItems.Scan()
  if not logLoaded then
    return nil
  end
  if not dirty or call(InCombatLockdown) == true then
    return lastList
  end
  local t = num(call(GetTime)) or 0
  if lastScan and t - lastScan < SCAN_GAP then
    return lastList -- still dirty: the next update after the gap scans
  end
  local quests = logQuests()
  if not quests then
    return nil
  end
  local known = memory()
  local api = type(C_Container) == "table" and C_Container or {}
  local found, list, seen = {}, {}, {}
  for bag = BAG_FIRST, BAG_LAST do
    for slot = 1, num(call(api.GetContainerNumSlots, bag)) or 0 do
      local info = call(api.GetContainerItemInfo, bag, slot)
      local itemID = type(info) == "table" and num(info.itemID)
      if itemID and not seen[itemID] then
        seen[itemID] = true
        local name = str(info.itemName)
        local text = spareText(itemID, name, call(api.GetContainerItemQuestInfo, bag, slot), quests, known)
        if text then
          found[itemID] = text
          list[#list + 1] = { id = itemID, name = name or tostring(itemID) }
        end
      end
    end
  end
  spare = found
  dirty, lastScan, lastList = false, t, list
  return list
end

function QuestItems.IsSpare(itemID)
  return spare[itemID] ~= nil
end

-- Item tooltips: one line under an item the last scan found.
function QuestItems.OnTooltip(tooltip, data)
  if type(tooltip) ~= "table" or type(tooltip.AddLine) ~= "function" or next(spare) == nil then
    return
  end
  if not ns.IsRowEnabled("warn_quest_items") then
    return
  end
  local itemID = type(data) == "table" and num(data.id)
  if itemID and spare[itemID] then
    tooltip:AddLine(spare[itemID], 1, 0.82, 0)
    tooltip:AddLine(L.QUEST_ITEM_RISK, 0.6, 0.6, 0.6) -- user request 2026-11-29: the user carries the risk
  end
end

-- PLAYER_LOGIN: hook only.
function QuestItems.Setup()
  local processor = type(TooltipDataProcessor) == "table" and TooltipDataProcessor
  local types = type(Enum) == "table" and Enum.TooltipDataType
  if processor and processor.AddTooltipPostCall and types and types.Item then
    processor.AddTooltipPostCall(types.Item, QuestItems.OnTooltip)
  end
end
