local _, ns = ...
local L = ns.L
local U = ns.Util
local call, num, str, isSecret = U.call, U.num, U.str, U.isSecret

-- When and where an item was looted (user request 2026-11-30), shown as one
-- grey line in its tooltip. Only quest items and equipment (weapons, armor);
-- consumables, trade goods and the rest are not kept. Source: the loot window
-- as Blizzard's Mainline LootFrame.lua reads it (GetLootSlotInfo / -Link when it
-- opens, LOOT_SLOT_CLEARED when a slot is taken), so bought, mailed or traded
-- items never count. Per character, the newest MAX_ENTRIES items
-- (IsiStatsCharDB.lootLog[itemID] = { t = time(), zone = text }).
local LootLog = {}
ns.LootLog = LootLog

local MAX_ENTRIES = 500
local CLASS_WEAPON, CLASS_ARMOR, CLASS_QUEST = 2, 4, 12 -- Enum.ItemClass
local KEEP_CLASS = { [CLASS_WEAPON] = true, [CLASS_ARMOR] = true, [CLASS_QUEST] = true }

local db -- IsiStatsDB (the switch)
local slots = {} -- loot slot -> { id, quest } while the loot window is open

function LootLog.Init(saved)
  db = saved
end

function LootLog.Get()
  return db and db.lootTooltip ~= false
end

function LootLog.Set(value)
  db.lootTooltip = value and true or false
end

local function log()
  local char = type(IsiStatsCharDB) == "table" and IsiStatsCharDB
  if not char then
    return nil
  end
  char.lootLog = type(char.lootLog) == "table" and char.lootLog or {}
  return char.lootLog
end

local function itemID(link)
  link = str(link)
  return link and tonumber(link:match("item:(%d+)")) -- num() takes no strings
end

-- Quest item or equipment: kept; anything else: not.
local function keep(id, quest)
  if quest then
    return true
  end
  local item = type(C_Item) == "table" and C_Item or {}
  local _, _, _, _, _, classID = call(item.GetItemInfoInstant or GetItemInfoInstant, id)
  return KEEP_CLASS[num(classID) or -1] == true
end

-- LOOT_READY / LOOT_OPENED: what lies in each slot (cleared slots read empty).
function LootLog.OnOpen()
  slots = {}
  local count = num(call(GetNumLootItems)) or 0
  for slot = 1, count do
    local id = itemID(call(GetLootSlotLink, slot))
    if id then
      local _, _, _, _, _, _, isQuestItem, questID = call(GetLootSlotInfo, slot)
      local quest = (not isSecret(isQuestItem) and isQuestItem == true) or num(questID) ~= nil
      slots[slot] = { id = id, quest = quest }
    end
  end
end

local function prune(entries)
  local n, oldestID, oldestT = 0, nil, nil
  for id, e in pairs(entries) do
    n = n + 1
    local t = type(e) == "table" and num(e.t) or 0
    if not oldestT or t < oldestT then
      oldestID, oldestT = id, t
    end
  end
  if n > MAX_ENTRIES and oldestID then
    entries[oldestID] = nil
  end
end

-- LOOT_SLOT_CLEARED: the slot was taken.
function LootLog.OnSlotCleared(slot)
  slot = num(slot)
  local taken = slot and slots[slot]
  if not taken then
    return
  end
  slots[slot] = nil
  local entries = log()
  if not entries or not keep(taken.id, taken.quest) then
    return
  end
  local zone = str(call(GetRealZoneText))
  entries[taken.id] = { t = time(), zone = zone ~= "" and zone or nil }
  prune(entries)
end

function LootLog.OnClosed()
  slots = {}
end

function LootLog.Entry(id)
  local entries = log()
  local e = entries and entries[id]
  return type(e) == "table" and e or nil
end

-- "heute 14:32" / "gestern 09:05" / "28.11. 17:40"
function LootLog.FormatTime(t, now)
  now = now or time()
  local day, today = date("*t", t), date("*t", now)
  local clock = date("%H:%M", t)
  if day.year == today.year and day.yday == today.yday then
    return string.format(L.LOOT_TODAY_FMT, clock)
  end
  local yesterday = date("*t", now - 86400)
  if day.year == yesterday.year and day.yday == yesterday.yday then
    return string.format(L.LOOT_YESTERDAY_FMT, clock)
  end
  return date(L.LOOT_DATE_FMT, t)
end

-- Item tooltips: the loot line under a kept item.
function LootLog.OnTooltip(tooltip, data)
  if not LootLog.Get() or type(tooltip) ~= "table" or type(tooltip.AddLine) ~= "function" then
    return
  end
  local id = type(data) == "table" and num(data.id)
  local e = id and LootLog.Entry(id)
  local t = e and num(e.t)
  if not t then
    return
  end
  local when = LootLog.FormatTime(t)
  local zone = str(e.zone)
  local text = zone and string.format(L.LOOT_LINE_ZONE_FMT, when, zone) or string.format(L.LOOT_LINE_FMT, when)
  tooltip:AddLine(text, 0.6, 0.6, 0.6)
end

LootLog.EVENTS = {
  LOOT_READY = true,
  LOOT_OPENED = true,
  LOOT_SLOT_CLEARED = true,
  LOOT_CLOSED = true,
}

function LootLog.OnEvent(event, arg1)
  if event == "LOOT_READY" or event == "LOOT_OPENED" then
    LootLog.OnOpen()
  elseif event == "LOOT_SLOT_CLEARED" then
    LootLog.OnSlotCleared(arg1)
  elseif event == "LOOT_CLOSED" then
    LootLog.OnClosed()
  end
end

-- PLAYER_LOGIN: hook only.
function LootLog.Setup()
  local processor = type(TooltipDataProcessor) == "table" and TooltipDataProcessor
  local types = type(Enum) == "table" and Enum.TooltipDataType
  if processor and processor.AddTooltipPostCall and types and types.Item then
    processor.AddTooltipPostCall(types.Item, LootLog.OnTooltip)
  end
end
