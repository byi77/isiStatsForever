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
local Ammo = {}
ns.Ammo = Ammo

local QUIVER_CLASS = 11
local AMMO_STACK = 200
local SLOT_AMMO = 0
-- Blizzard's bag bar buttons (bags 1-4, right to left).
local BAG_BUTTONS = { "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot" }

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
  local invSlot = button.GetID and num(button:GetID())
  local itemID = invSlot and num(call(GetInventoryItemID, "player", invSlot))
  if not itemID then
    return false
  end
  local api = itemApi()
  local _, _, _, _, _, classID = call(api.GetItemInfoInstant or GetItemInfoInstant, itemID)
  return num(classID) == QUIVER_CLASS
end

local function hide(button)
  if button.isiAmmoRoom then
    button.isiAmmoRoom:Hide()
  end
end

local function update(button)
  if type(button) ~= "table" or not button.isiAmmoBag then
    return
  end
  if not (db and db.ammoRoom) or not isAmmoBag(button) then
    hide(button)
    return
  end
  local bag = button.GetBagID and num(call(button.GetBagID, button))
  local room = bag and Ammo.Room(bag)
  if room == nil then
    return -- unreadable for now: the last number stays
  end
  if room <= 0 then
    hide(button)
    return
  end
  local text = button.isiAmmoRoom
  if not text then
    text = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    text:SetPoint("TOP", button, "TOP", 0, -3)
    button.isiAmmoRoom = text
  end
  local c = ns.Colors and ns.Colors.warn or { 1, 0.82, 0.18 }
  text:SetTextColor(c[1], c[2], c[3])
  text:SetText("-" .. room)
  text:Show()
end

function Ammo.Update()
  for _, name in ipairs(BAG_BUTTONS) do
    update(_G[name])
  end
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
  if type(PaperDollItemSlotButton_Update) == "function" then
    hooksecurefunc("PaperDollItemSlotButton_Update", update)
  end
  Ammo.Update()
end

function Ammo.Get()
  return db and db.ammoRoom and true or false
end

function Ammo.Set(value)
  db.ammoRoom = value and true or false
  Ammo.Update()
end
