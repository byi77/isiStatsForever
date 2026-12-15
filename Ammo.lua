local _, ns = ...
local U = ns.Util
local call, num = U.call, U.num

-- Ammo room: how many arrows / bullets still fit into an equipped quiver or
-- ammo pouch, as "-1124" on that bag's button in the bag bar (hidden when full).
-- A quiver or pouch is item class 11 (Enum.ItemClass.Quiver), the same check
-- as Blizzard's GamepadBagSlotMixin:IsAmmunitionBag (Shared
-- MainMenuBarBagButtons.lua, branch forever). Room = for each slot the stack
-- size minus the count, an empty slot a whole stack: the stack size of the ammo
-- already in the bag, else of the equipped ammo (slot 0), else AMMO_STACK
-- (every arrow and bullet stacks to 200 in ItemSparse 1.60.1.71309).
-- The bag buttons call PaperDollItemSlotButton_Update on BAG_UPDATE_DELAYED
-- and on equipment changes; the post-hook on it keeps the number current.
--
-- Free slots (user request 2026-12-14): every other bag and the backpack show
-- their own free slots at the same place (C_Container.GetContainerNumFreeSlots,
-- as Blizzard's GamepadBagSlotMixin:UpdateItemCount), red at 0. Blizzard's
-- own backpack count (cvar displayFreeBagSlots) is the total of all bags and
-- sits lower on the button. The backpack button is no item slot: Core calls
-- Ammo.Update on BAG_UPDATE_DELAYED.
local Ammo = {}
ns.Ammo = Ammo

local QUIVER_CLASS = 11
local AMMO_STACK = 200
local SLOT_AMMO = 0
-- Blizzard's bag bar buttons (bags 1-4, right to left).
local BAG_BUTTONS = { "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot" }
local BACKPACK = "MainMenuBarBackpackButton" -- bag 0

local db

local function itemApi()
  return type(C_Item) == "table" and C_Item or {}
end

local function stackSize(itemID)
  local size = itemID and num(call(itemApi().GetItemMaxStackSizeByID, itemID))
  return size and size > 0 and size or nil
end

-- The room left in bag 1-4, nil when a slot cannot be read.
function Ammo.Room(bag)
  local api = type(C_Container) == "table" and C_Container or {}
  local slots = num(call(api.GetContainerNumSlots, bag))
  if not slots or slots <= 0 then
    return nil
  end
  local room, empty, size = 0, 0, nil
  for slot = 1, slots do
    local info = call(api.GetContainerItemInfo, bag, slot)
    if type(info) == "table" then
      local count = num(info.stackCount)
      local max = stackSize(num(info.itemID))
      if not (count and max) then
        return nil -- not loaded yet or hidden: keep what is shown
      end
      room = room + math.max(0, max - count)
      size = size or max
    else
      empty = empty + 1
    end
  end
  if empty > 0 then
    size = size or stackSize(num(call(GetInventoryItemID, "player", SLOT_AMMO))) or AMMO_STACK
    room = room + empty * size
  end
  return room
end

-- True when the bag button holds a quiver or an ammo pouch.
local function isAmmoBag(button)
  if button.isiBagID == 0 then
    return false -- the backpack (its ID would read the ammo slot)
  end
  local invSlot = button.GetID and num(button:GetID())
  local itemID = invSlot and num(call(GetInventoryItemID, "player", invSlot))
  if not itemID then
    return false
  end
  local api = itemApi()
  local _, _, _, _, _, classID = call(api.GetItemInfoInstant or GetItemInfoInstant, itemID)
  return num(classID) == QUIVER_CLASS
end

local function hide(button, key)
  if button[key] then
    button[key]:Hide()
  end
end

-- The text at the top of the button (key: isiAmmoRoom / isiBagFree).
local function label(button, key, color, text)
  local fs = button[key]
  if not fs then
    fs = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    fs:SetPoint("TOP", button, "TOP", 0, -3)
    button[key] = fs
  end
  local c = ns.Colors and ns.Colors[color] or { 1, 1, 1 }
  fs:SetTextColor(c[1], c[2], c[3])
  fs:SetText(text)
  fs:Show()
end

local function bagOf(button)
  if button.isiBagID then
    return button.isiBagID
  end
  return button.GetBagID and num(call(button.GetBagID, button))
end

-- Free slots of a normal bag; hidden for an empty bag slot.
local function updateFree(button)
  local api = type(C_Container) == "table" and C_Container or {}
  local bag = bagOf(button)
  local slots = bag and num(call(api.GetContainerNumSlots, bag))
  if not (db and db.bagFree) or not slots or slots <= 0 then
    hide(button, "isiBagFree")
    return
  end
  local free = num(call(api.GetContainerNumFreeSlots, bag))
  ns.Log.State("bags", "free " .. tostring(bag), "slots", slots, "free", free)
  if free == nil then
    return -- unreadable for now: the last number stays
  end
  label(button, "isiBagFree", free > 0 and "value" or "bad", tostring(free))
end

local function update(button)
  if type(button) ~= "table" or not button.isiAmmoBag then
    return
  end
  if not isAmmoBag(button) then
    hide(button, "isiAmmoRoom")
    updateFree(button)
    return
  end
  hide(button, "isiBagFree")
  if not (db and db.ammoRoom) then
    hide(button, "isiAmmoRoom")
    return
  end
  local bag = bagOf(button)
  local room = bag and Ammo.Room(bag)
  ns.Log.State("bags", "ammo " .. tostring(bag), "room", room)
  if room == nil then
    return -- unreadable for now: the last number stays
  end
  if room <= 0 then
    hide(button, "isiAmmoRoom")
    return
  end
  label(button, "isiAmmoRoom", "warn", "-" .. room)
end

function Ammo.Update()
  for _, name in ipairs(BAG_BUTTONS) do
    update(_G[name])
  end
  update(_G[BACKPACK])
end

function Ammo.Init(saved)
  db = saved
end

-- PLAYER_LOGIN: hooks only, nothing replaced.
function Ammo.Setup()
  for _, name in ipairs(BAG_BUTTONS) do
    local button = _G[name]
    if type(button) == "table" then
      button.isiAmmoBag = true
    end
  end
  local backpack = _G[BACKPACK]
  if type(backpack) == "table" then
    backpack.isiAmmoBag, backpack.isiBagID = true, 0
  end
  if type(PaperDollItemSlotButton_Update) == "function" then
    hooksecurefunc("PaperDollItemSlotButton_Update", update)
  end
  Ammo.Update()
end

-- key: "ammoRoom" (default) or "bagFree".
function Ammo.Get(key)
  return db and db[key or "ammoRoom"] and true or false
end

function Ammo.Set(value, key)
  db[key or "ammoRoom"] = value and true or false
  Ammo.Update()
end
