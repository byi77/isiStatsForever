---
paths:
  - "/LootLog.lua"
  - "/ItemLevel.lua"
  - "/Ammo.lua"
---

# Loot log, destroyed items, item and quest level, bag buttons

- Loot log (`LootLog.lua`, user request 2026-11-30): one grey tooltip line "Gelootet: heute 14:32 · Zone"
  for quest items (class 12 or `isQuestItem` / `questID` of the loot slot) and gear (class 2 weapon, 4 armor),
  never consumables, trade goods or junk. Source = the loot window as Blizzard's Mainline LootFrame.lua reads it:
  `GetLootSlotLink` / `GetLootSlotInfo` on `LOOT_READY` / `LOOT_OPENED`, kept on `LOOT_SLOT_CLEARED` (taken),
  so bought, mailed or traded items never count. `IsiStatsCharDB.lootLog[itemID] = { t, zone }` (last loot,
  `GetRealZoneText`), newest 500. Switch `db.lootTooltip` (default on, general settings). `num()` takes no
  strings: link IDs via `tonumber`.
- Destroyed items (`LootLog.lua`, user request 2026-12-05): Forever asks before every destroy (Camelot
  `GameEvent.HandleDeleteItemConfirm`: `DELETE_ITEM_CONFIRM` (name, quality, bonding, questWarn, itemGUID) ->
  StaticPopup). There the item is read from the cursor (`GetCursorInfo`, `C_Cursor.GetCursorItem`,
  `C_Item.GetStackCount`). On accept the dialog calls `C_Item.DeleteItem(itemGUID)`, else `DeleteCursorItem()`
  (Mainline GameDialogDefs.lua): both post-hooked; reported only once `C_Item.IsItemGUIDInInventory` (else
  `DoesItemExist` of the slot) says gone, checked at once, on `BAG_UPDATE_DELAYED` and after 0.5 / 2 s (then
  dropped). Chat line: switch `db.destroyChat` (default on); tooltip line "Zuletzt zerstört" under
  `db.lootTooltip`; `IsiStatsCharDB.destroyLog[itemID] = { t, count }`, newest 500. Not checked in game.
- Item levels (`ItemLevel.lua`): Forever has them but hides them (Camelot `PAPERDOLL_STATCATEGORIES`
  leaves out the `ITEMLEVEL` stat). Tooltip via `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item)`
  (runs before the tooltip's `Show`), own line only when no line starts like `ITEM_LEVEL`, since the
  C++ tooltip text is not in the Lua source. Slots: `hooksecurefunc("PaperDollItemSlotButton_Update")`;
  bags: `hooksecurefunc(frame, "UpdateItems")` on `ContainerFrame1..13` + `ContainerFrameCombinedBags`
  (Forever loads the Mainline ContainerFrame.lua). Row: `GetAverageItemLevel()` 2nd return (equipped),
  as Blizzard's own Camelot `PaperDollFrame_SetItemLevel`; not in the generated API docs.
- Quest level (user request 2026-12-08, `ItemLevel.OnQuestDisplay`): post-hook on `QuestInfo_Display` (Forever loads the
  Mainline QuestInfo.lua; its templates keep the original `QuestInfo_ShowTitle`, so hooking that would do nothing),
  not for `template.questLog`; `C_QuestLog.GetQuestDifficultyLevel(GetQuestID())` -> `QuestInfoTitleHeader` "[25] Title",
  switch `db.questLevel`. A follow-up quest offered right after a turn-in is not loaded yet (level 0, bug 2026-12-08):
  `RequestLoadQuestByID`, set on `QUEST_DATA_LOAD_RESULT` or the retries after 0.3 / 1 s, only for the same quest and
  an unchanged title (`ItemLevel.RetryQuestLevel`).
- Ammo room (user request 2026-12-12, `Ammo.lua`): "-N" (palette `warn`, top of the button) on `CharacterBag0Slot`..`3Slot`
  when the bag is item class 11 (quiver / ammo pouch, as Blizzard's `GamepadBagSlotMixin:IsAmmunitionBag`); N = per slot
  `C_Item.GetItemMaxStackSizeByID` - `stackCount`, an empty slot a whole stack (stack of the bag's ammo, else equipped ammo
  slot 0, else 200: every arrow / bullet stacks to 200 in ItemSparse 1.60.1.71309). Hidden at 0 or with `db.ammoRoom` off
  (default on); an unreadable slot keeps the last number. Updates through a post-hook on `PaperDollItemSlotButton_Update`
  (the bag buttons call it on `BAG_UPDATE_DELAYED`). Ammo in normal bags is not subtracted. Not checked in game.
  Free slots (user request 2026-12-14, `updateFree`, `db.bagFree` default on, own checkbox): every other bag button and
  `MainMenuBarBackpackButton` (bag 0, `isiBagID`; its `GetID` would read the ammo slot) show
  `C_Container.GetContainerNumFreeSlots` at the same top spot (`value`, `bad` at 0). Blizzard's own backpack count
  (cvar `displayFreeBagSlots`) is the total and sits lower. The backpack is no item slot: Core calls `Ammo.Update` on
  `BAG_UPDATE_DELAYED`. Not checked in game.
