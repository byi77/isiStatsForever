local _, ns = ...
local L = ns.L
local U = ns.Util
local call, num, str, isSecret = U.call, U.num, U.str, U.isSecret

-- Quest items in the bags that no quest in the log needs any more (user
-- request 2026-11-29). An item counts as a quest item when its class is Quest
-- or the game marks it as one (C_Container.GetContainerItemQuestInfo). It is
-- needed when its name is in a quest's objectives, its description or its
-- objective text (delivery items such as letters are only named there), or
-- when it starts a quest that is neither done nor in the log. The objectives
-- carry no item IDs, so the name is the only link. Repeatable turn-ins whose
-- quest is not in the log are reported too: the text says "no quest in your
-- log", which is true.
local QuestItems = {}
ns.QuestItems = QuestItems

local QUEST_CLASS = 12 -- Enum.ItemClass.Questitem
local BAG_FIRST, BAG_LAST = 0, 4 -- backpack and the four bag slots

local spare = {} -- itemID -> true: found by the last scan
local logLoaded = false -- a QUEST_LOG_UPDATE came: the log is filled

-- Core: QUEST_LOG_UPDATE. Before it the log can read empty after a login.
function QuestItems.OnQuestLog()
  logLoaded = true
end

local function questLog()
  return type(C_QuestLog) == "table" and C_QuestLog or {}
end

-- Every text of every quest in the log, or nil when the game does not say.
local function questTexts()
  local log = questLog()
  local count = num(call(log.GetNumQuestLogEntries))
  if not count or type(log.GetInfo) ~= "function" then
    return nil
  end
  local texts = {}
  local function add(text)
    text = str(text)
    if text and text ~= "" then
      texts[#texts + 1] = text
    end
  end
  for index = 1, count do
    local info = call(log.GetInfo, index)
    local header = type(info) == "table" and info.isHeader
    if isSecret(header) then
      return nil
    end
    local questID = type(info) == "table" and not header and num(info.questID)
    if questID then
      local objectives = call(log.GetQuestObjectives, questID)
      if type(objectives) == "table" then
        for _, objective in ipairs(objectives) do
          add(type(objective) == "table" and objective.text)
        end
      end
      local description, objectiveText = call(GetQuestLogQuestText, index)
      add(description)
      add(objectiveText)
    end
  end
  return texts
end

local function named(name, texts)
  for _, text in ipairs(texts) do
    if text:find(name, 1, true) then
      return true
    end
  end
  return false
end

-- true: no quest needs it; false: needed or no quest item; nil: unknown.
local function isSpare(itemID, name, questInfo, texts)
  local starts = type(questInfo) == "table" and num(questInfo.questID)
  local marked = type(questInfo) == "table" and questInfo.isQuestItem
  if isSecret(marked) then
    return nil
  end
  local item = type(C_Item) == "table" and C_Item or {}
  local _, _, _, _, _, classID = call(item.GetItemInfoInstant or GetItemInfoInstant, itemID)
  if not starts and marked ~= true and num(classID) ~= QUEST_CLASS then
    return false
  end
  if starts then
    local done = call(questLog().IsQuestFlaggedCompleted, starts)
    local active = questInfo.isActive
    if isSecret(done) or isSecret(active) then
      return nil
    elseif done == true then
      return true -- its quest is done: it starts nothing any more
    elseif active ~= true then
      return false -- it can still start its quest
    end
  end
  if not name then
    return nil
  end
  return not named(name, texts)
end

-- Scans the bags: list of { id, name } that no quest needs, or nil when the
-- quest log is not known yet. Remembers them for the tooltip.
function QuestItems.Scan()
  if not logLoaded then
    return nil
  end
  local texts = questTexts()
  if not texts then
    return nil
  end
  local api = type(C_Container) == "table" and C_Container or {}
  local found, list, seen = {}, {}, {}
  for bag = BAG_FIRST, BAG_LAST do
    for slot = 1, num(call(api.GetContainerNumSlots, bag)) or 0 do
      local info = call(api.GetContainerItemInfo, bag, slot)
      local itemID = type(info) == "table" and num(info.itemID)
      if itemID and not seen[itemID] then
        seen[itemID] = true
        local name = str(info.itemName)
        if isSpare(itemID, name, call(api.GetContainerItemQuestInfo, bag, slot), texts) then
          found[itemID] = true
          list[#list + 1] = { id = itemID, name = name or tostring(itemID) }
        end
      end
    end
  end
  spare = found
  return list
end

function QuestItems.IsSpare(itemID)
  return spare[itemID] == true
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
    tooltip:AddLine(L.QUEST_ITEM_SPARE, 1, 0.82, 0)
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
