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
-- Destroyed items (user request 2026-12-05): a chat line and a tooltip line.
-- Forever asks before every destroy (Camelot EventImplementation.lua
-- HandleDeleteItemConfirm: DELETE_ITEM_CONFIRM -> StaticPopup), the item still
-- on the cursor; on accept the dialog calls C_Item.DeleteItem(itemGUID), or
-- DeleteCursorItem() without a GUID (Mainline GameDialogDefs.lua). Both are
-- hooked; the item counts as destroyed only once its GUID (else its slot) is
-- gone. IsiStatsCharDB.destroyLog[itemID] = { t = time(), count }.
local DESTROY_CHECKS = { 0.5, 2 } -- seconds after the accept: look, last look
local pending -- the item of the open destroy dialog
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

function LootLog.GetDestroyChat()
  return db and db.destroyChat ~= false
end

function LootLog.SetDestroyChat(value)
  db.destroyChat = value and true or false
end

local function charTable(key)
  local char = type(IsiStatsCharDB) == "table" and IsiStatsCharDB
  if not char then
    return nil
  end
  char[key] = type(char[key]) == "table" and char[key] or {}
  return char[key]
end

local function log()
  return charTable("lootLog")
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

function LootLog.DestroyedEntry(id)
  local entries = charTable("destroyLog")
  local e = entries and entries[id]
  return type(e) == "table" and e or nil
end

-- ---------------------------------------------------------------- destroyed items

-- DELETE_ITEM_CONFIRM (itemName, quality, bonding, questWarn, itemGUID): the
-- dialog opens, the item is still on the cursor.
function LootLog.OnDeleteConfirm(name, guid)
  local kind, id, link = call(GetCursorInfo)
  local cursor = type(C_Cursor) == "table" and C_Cursor or {}
  local item = type(C_Item) == "table" and C_Item or {}
  local location = call(cursor.GetCursorItem)
  if isSecret(location) or type(location) ~= "table" then
    location = nil
  end
  local isItem = not isSecret(kind) and kind == "item"
  pending = {
    id = isItem and (num(id) or itemID(link)) or nil,
    link = isItem and str(link) or nil,
    name = str(name),
    count = location and num(call(item.GetStackCount, location)) or 1,
    guid = not isSecret(guid) and type(guid) == "string" and guid or nil,
    location = location,
  }
  ns.Log.Add(
    "destroy",
    "confirm",
    "cursor",
    kind,
    "item",
    pending.id,
    "count",
    pending.count,
    "guid",
    pending.guid ~= nil,
    "location",
    location ~= nil
  )
end

-- true: the item is gone, false: still there, nil: the game does not say.
local function gone(p)
  local item = type(C_Item) == "table" and C_Item or {}
  if p.guid then
    local inBags = call(item.IsItemGUIDInInventory, p.guid)
    if not isSecret(inBags) and inBags ~= nil then
      return not inBags
    end
  end
  if p.location then
    local exists = call(item.DoesItemExist, p.location)
    if not isSecret(exists) and exists ~= nil then
      return not exists
    end
  end
  return nil
end

local function reportDestroyed(p)
  if LootLog.GetDestroyChat() then
    local what = p.link or p.name or (p.id and ("#" .. p.id)) or "?"
    if p.count and p.count > 1 then
      ns.Print(string.format(L.DESTROYED_COUNT_FMT, what, p.count))
    else
      ns.Print(string.format(L.DESTROYED_FMT, what))
    end
  end
  local entries = p.id and charTable("destroyLog")
  if entries then
    entries[p.id] = { t = time(), count = p.count or 1 }
    prune(entries)
  end
end

-- After the accept: reported once the item is gone; at the last look an item
-- still there (or unknown) is dropped.
local function checkDestroyed(last)
  local p = pending
  if not (p and p.accepted) then
    return
  end
  local isGone = gone(p)
  ns.Log.Add("destroy", "check", "item", p.id, "gone", isGone, "last", last)
  if isGone then
    pending = nil
    reportDestroyed(p)
  elseif last then
    pending = nil
  end
end
LootLog.CheckDestroyed = checkDestroyed

-- Post-hook of DeleteCursorItem and C_Item.DeleteItem.
local function onDelete()
  local p = pending
  if not p or p.accepted then
    return
  end
  p.accepted = true
  ns.Log.Add("destroy", "delete hook", "item", p.id)
  checkDestroyed(false)
  if type(C_Timer) == "table" and C_Timer.After then
    for i, delay in ipairs(DESTROY_CHECKS) do
      C_Timer.After(delay, function()
        if pending == p then
          checkDestroyed(i == #DESTROY_CHECKS)
        end
      end)
    end
  end
end
LootLog.OnDelete = onDelete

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

-- Item tooltips: the loot line under a kept item, the line of the last
-- destroy of this item.
function LootLog.OnTooltip(tooltip, data)
  if not LootLog.Get() or type(tooltip) ~= "table" or type(tooltip.AddLine) ~= "function" then
    return
  end
  local id = type(data) == "table" and num(data.id)
  if not id then
    return
  end
  local e = LootLog.Entry(id)
  local t = e and num(e.t)
  if t then
    local when = LootLog.FormatTime(t)
    local zone = str(e.zone)
    local text = zone and string.format(L.LOOT_LINE_ZONE_FMT, when, zone) or string.format(L.LOOT_LINE_FMT, when)
    tooltip:AddLine(text, ns.Colors.label[1], ns.Colors.label[2], ns.Colors.label[3])
  end
  local d = LootLog.DestroyedEntry(id)
  local dt = d and num(d.t)
  if dt then
    local count = num(d.count) or 1
    local when = LootLog.FormatTime(dt)
    local text = count > 1 and string.format(L.DESTROYED_LINE_COUNT_FMT, when, count)
      or string.format(L.DESTROYED_LINE_FMT, when)
    tooltip:AddLine(text, ns.Colors.label[1], ns.Colors.label[2], ns.Colors.label[3])
  end
end

LootLog.EVENTS = {
  LOOT_READY = true,
  LOOT_OPENED = true,
  LOOT_SLOT_CLEARED = true,
  LOOT_CLOSED = true,
  DELETE_ITEM_CONFIRM = true,
  BAG_UPDATE_DELAYED = true,
}

function LootLog.OnEvent(event, arg1, _, _, _, arg5)
  if event == "DELETE_ITEM_CONFIRM" then
    LootLog.OnDeleteConfirm(arg1, arg5)
  elseif event == "BAG_UPDATE_DELAYED" then
    checkDestroyed(false)
  elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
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
  if type(hooksecurefunc) == "function" then
    if type(DeleteCursorItem) == "function" then
      hooksecurefunc("DeleteCursorItem", onDelete)
    end
    if type(C_Item) == "table" and type(C_Item.DeleteItem) == "function" then
      hooksecurefunc(C_Item, "DeleteItem", onDelete)
    end
  end
end
