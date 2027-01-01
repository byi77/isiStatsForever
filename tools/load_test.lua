---@diagnostic disable: undefined-global
-- Runs in standalone Lua (io, os, loadfile), not in the WoW client.
local dir = arg[1]
-- Client language to simulate (second argument): deDE (default) or enUS.
local clientLocale = arg[2] or "deDE"
local ns = assert(loadfile(dir .. "/tools/wow_stub.lua"))(dir, clientLocale)
-- The addon checks auras once per frame for all UNIT_AURA of that frame
-- (Core.lua): here the check runs right after each one (own test below).
do
  local ev = StubFrames[1]
  local onEvent = ev.scripts.OnEvent
  StubOnEventUnflushed = onEvent -- the addon's own handler
  ev.scripts.OnEvent = function(self, event, ...)
    onEvent(self, event, ...)
    if event == "UNIT_AURA" then
      ns.FlushAuras()
    end
  end
end
assert(ns.UI.GetFrame():IsShown(), "fresh install: own window, open")
assert(ns.UI.GetFrame().version, "version text in the title bar")
-- Layout 1: headers on, gear and session collapsed (with their summary).
assert(IsiStatsDB.showHeaders == true and IsiStatsDB.layout == 1, "fresh install: headers on, layout 1")
assert(IsiStatsDB.collapsed.gear and IsiStatsDB.collapsed.session, "fresh install: gear and session collapsed")
assert(
  IsiStatsDB.tiles and IsiStatsDB.combineRows and IsiStatsDB.modernFont,
  "fresh install: tiles, combined rows, font"
)
C_AddOns = {
  GetAddOnMetadata = function(name, key)
    return name == "isiStatsForever" and key == "Version" and "1.2.3" or nil
  end,
}
assert(ns.ErrorLog.Version() == "1.2.3", "version from the TOC")
C_AddOns = nil
assert(ns.ErrorLog.Version() == "?", "no metadata API: unknown")
CharacterFrame:Show()
CharacterFrame:Hide()
SlashCmdList.ISISTATS("alpha 40")
SlashCmdList.ISISTATS("alpha 0")
SlashCmdList.ISISTATS("")
SlashCmdList.ISISTATS("config")
ns.Options.Close()
SlashCmdList.ISISTATS("free")
SlashCmdList.ISISTATS("dock")
SlashCmdList.ISISTATS("scale 1.2")
SlashCmdList.ISISTATS("reset")
ns.Options.Sync()
ns.SetRowEnabled("m_dps", true)
ns.SetAllRows(false)
ns.ResetRows()
ns.SetShowHeaders(true)
ns.SetShowHeaders(false)
ns.SetAlpha(55)

-- Asserts (exit 1 on the first failure).
local failures = 0
local function check(cond, msg)
  if not cond then
    failures = failures + 1
    io.write("FAIL " .. msg .. "\n")
  end
end

-- Warrior class defaults: strength, melee AP, defense, equipped skills + vs. target.
for _, id in ipairs({ "stat1", "m_ap", "m_dmg", "d_def", "w_equipped", "w_vs" }) do
  check(ns.IsRowEnabled(id), "default on: " .. id)
end
for _, id in ipairs({ "stat4", "s_dmg", "r_ap", "w_other", "m_dps" }) do
  check(not ns.IsRowEnabled(id), "default off: " .. id)
end
check(IsiStatsDB.showHeaders == false, "headers switch saved")
check(IsiStatsDB.layout == 1 and IsiStatsDB.collapsed.gear, "reset: layout defaults again")
-- Audit 2026-12-17: after a reset the item level, ammo and loot switches went
-- to the old table (lost at logout, the settings showed the old state).
ns.ItemLevel.Set("ilvlBags", false)
ns.Ammo.Set(false)
ns.LootLog.Set(false)
ns.LootLog.SetDestroyChat(false)
check(
  IsiStatsDB.ilvlBags == false
    and IsiStatsDB.ammoRoom == false
    and IsiStatsDB.lootTooltip == false
    and IsiStatsDB.destroyChat == false,
  "reset: item level, ammo and loot switches write to the new saved table"
)
ns.ItemLevel.Set("ilvlBags", true)
ns.Ammo.Set(true)
ns.LootLog.Set(true)
ns.LootLog.SetDestroyChat(true)
for _, id in ipairs({ "m_crit", "m_hit" }) do
  check(ns.IsRowEnabled(id), "default on: " .. id)
end
check(IsiStatsDB.alpha == 55, "alpha saved")
check(IsiStatsDB.scale == 1, "scale reset to 1")

-- Saved choices for rows that no longer exist are dropped.
IsiStatsCharDB.rows.t_info = true
IsiStatsCharDB.rows.m_skill_mh = false
ns.PruneRows()
check(IsiStatsCharDB.rows.t_info == nil and IsiStatsCharDB.rows.m_skill_mh == nil, "stale row settings pruned")

-- A user choice survives and wins over the class default.
ns.SetRowEnabled("stat1", false)
check(not ns.IsRowEnabled("stat1"), "user choice wins over default")
ns.ResetRows()
check(ns.IsRowEnabled("stat1"), "class default back after reset")

-- Collected sections: values the defaults switch on are there.
local function findRow(sections, label)
  for _, s in ipairs(sections) do
    for _, r in ipairs(s.rows) do
      if r.label == label then
        return r
      end
    end
  end
end
local sections = ns.Data.Collect()
check(
  findRow(sections, ns.L.ATTACK_POWER) and findRow(sections, ns.L.ATTACK_POWER).value == "1100",
  "attack power 1100"
)
check(findRow(sections, ns.L.DEFENSE) ~= nil, "defense row")

-- Fishing pole: red row at the very top, lasting text with sound from combat start.
GetInventoryItemID = function(_, slot)
  return slot == 16 and 6256 or nil
end
local savedItemInfo = C_Item
C_Item = {
  GetItemInfoInstant = function()
    return 6256, "Angel", "", "", 0, 2, 20
  end,
}
local fishSections = ns.Data.Collect()
check(fishSections[1].key == "warn" and fishSections[1].rows[1].key == "warn_fishing", "fishing pole row at the top")
local played, soundCount = nil, 0
SOUNDKIT = { RAID_WARNING = 8959 }
PlaySound = function(id)
  played = id
  soundCount = soundCount + 1
end
-- The warning sound is off by default (user decision 2026-11-28) and was
-- switched off once for installs from before: no sound until it is switched on.
check(IsiStatsDB.alertSound == false and IsiStatsDB.alertSoundOff == true, "fresh install: warning sound off")
check(not ns.GetAlertSound(), "warning sound off by default")
-- (the alert frame itself is made by the first alert below, where it is recorded)
ns.UI.PlayAlertSound()
check(soundCount == 0, "sound off: an alert plays nothing")
ns.SetAlertSound(true)
ns.UI.PlayAlertSound()
check(soundCount == 1, "sound on: an alert plays it")
soundCount, played = 0, nil
-- The first alert creates the frame: record where it sits and whether the
-- container is shown; the texts come from UI.AlertsShown (bottom first).
local alertAnchor, alertFrame, alertHolder = nil, nil, nil
local createFrame = CreateFrame
RaidWarningFrame = createFrame("Frame")
CreateFrame = function(...)
  local frame = createFrame(...)
  -- The alert container is the frame hung on the alert anchor's bottom.
  frame.SetPoint = function(self, point, relative, relativePoint)
    if
      alertHolder
      and relative == alertHolder
      and point == "BOTTOM"
      and relativePoint == "BOTTOM"
      and not alertFrame
    then
      alertFrame = self
    end
  end
  return frame
end
-- The cards hang on the alert anchor (UI.AlertAnchor), placed on the raid warnings.
alertHolder = ns.UI.AlertAnchor()
alertHolder.SetPoint = function(_, point, relative, relativePoint)
  if relative and relative == RaidWarningFrame then
    alertAnchor = point .. ">" .. relativePoint
  end
end
ns.UI.PlaceAlerts()
local function alertsUp()
  return #ns.UI.AlertsShown() > 0
end
local function alertText(i)
  return ns.UI.AlertsShown()[i] or ""
end
local function fireCore(event)
  StubFrames[1].scripts.OnEvent(StubFrames[1], event)
end
-- 2 s timers held back: the fishing warning must not start a sound series.
local afterNow, soundTimers = C_Timer.After, {}
C_Timer.After = function(delay, fn)
  if delay == 2 then
    soundTimers[#soundTimers + 1] = fn
  else
    afterNow(delay, fn)
  end
end
local function twoSeconds()
  local due = soundTimers
  soundTimers = {}
  for _, fn in ipairs(due) do
    fn()
  end
end
check(ns.UI.GetAlert("fishing") == nil, "pole outside combat: no screen text")
fireCore("PLAYER_REGEN_DISABLED")
check(ns.UI.GetAlert("fishing") == ns.L.WARN_FISHING_COMBAT and played == 8959, "text with sound when combat starts")
check(alertsUp() and alertText(1) == ns.L.WARN_FISHING_COMBAT, "fishing text drawn")
check(alertAnchor == "BOTTOM>TOP", "screen texts sit above the raid warnings")
check(soundCount == 1, "sound at once when combat starts")
for _ = 2, 8 do
  twoSeconds()
end
check(soundCount == 1, "no sound series while in combat")
fireCore("PLAYER_EQUIPMENT_CHANGED")
twoSeconds()
check(soundCount == 1, "other gear during the fight: no new sound")
fireCore("PLAYER_REGEN_ENABLED")
check(ns.UI.GetAlert("fishing") ~= nil, "fishing warning kept after the fight")
fireCore("PLAYER_EQUIPMENT_CHANGED")
check(ns.UI.GetAlert("fishing") ~= nil, "fishing warning kept when other gear changes")
fireCore("PLAYER_REGEN_DISABLED")
check(soundCount == 2, "next combat with the pole: one new warning with sound")
fireCore("PLAYER_REGEN_ENABLED")
soundCount = 1
ns.UI.SetAlert("tracking", "Radar")
check(soundCount == 2, "second text: its own sound")
ns.UI.SetAlert("tracking", "Radar")
check(soundCount == 2, "same text again: no sound")
check(alertText(1) == ns.L.WARN_FISHING_COMBAT and alertText(2) == "Radar", "both texts stacked")
-- Alerts don't nag: 5 s on screen, then hidden, back every 3 minutes while kept.
do
  local alertTime, alertClockNow = GetTime, 1000
  GetTime = function()
    return alertClockNow
  end
  ns.UI.SetAlert("fishing", nil)
  ns.UI.SetAlert("tracking", nil)
  soundCount = 0
  ns.UI.SetAlert("nag", "Gut erholt fehlt")
  check(alertsUp() and soundCount == 1, "alert shown with sound")
  alertClockNow = 1004
  ns.UI.AlertTick()
  check(alertsUp(), "still on screen after 4 s")
  alertClockNow = 1005
  ns.UI.AlertTick()
  check(not alertsUp() and ns.UI.GetAlert("nag") ~= nil, "hidden after 5 s, still kept")
  alertClockNow = 1179
  ns.UI.AlertTick()
  check(not alertsUp() and soundCount == 1, "quiet until 3 minutes are over")
  alertClockNow = 1180
  ns.UI.AlertTick()
  check(alertsUp() and soundCount == 2, "back after 3 minutes with sound")
  alertClockNow = 1185
  ns.UI.AlertTick()
  check(not alertsUp(), "hidden again after 5 s")
  ns.UI.SetAlert("nag", "Gut erholt fehlt (neu)")
  check(not alertsUp() and soundCount == 2, "new text while hidden: stays hidden, no sound")
  ns.UI.SetAlert("nag", nil)
  ns.UI.SetAlert("nag", "Gut erholt fehlt")
  check(alertsUp() and soundCount == 3, "taken away and back: shown at once")
  ns.UI.SetAlert("quiet", "x", true)
  alertClockNow = 1365
  ns.UI.AlertTick()
  check(soundCount == 4, "a silent alert comes back without its own sound")
  ns.UI.SetAlert("nag", nil)
  ns.UI.SetAlert("quiet", nil)
  check(not alertsUp(), "all taken away: hidden")
  soundCount = 0
  ns.UI.SetAlert("sticky", "Wiederbelebungsnachwirkungen", false, "warn", true)
  check(alertsUp() and soundCount == 0, "sticky alert: shown without sound")
  alertClockNow = 1700
  ns.UI.AlertTick()
  check(alertsUp() and soundCount == 0, "sticky alert: still on screen after minutes, no sound")
  ns.UI.SetAlert("sticky", nil)
  check(not alertsUp(), "sticky alert taken away: hidden")
  soundCount = 4
  GetTime = alertTime
  ns.UI.SetAlert("fishing", ns.L.WARN_FISHING_COMBAT)
  ns.UI.SetAlert("tracking", "Radar")
  soundCount = 2
end
-- Each alert line is its own frame (a card behind the text): record them
-- until two exist, then the plain CreateFrame again.
CreateFrame = createFrame

local poleInfo = C_Item
C_Item = {
  GetItemInfoInstant = function()
    return 1, "Schwert", "", "", 0, 2, 7
  end,
}
fireCore("PLAYER_EQUIPMENT_CHANGED")
check(ns.UI.GetAlert("fishing") == nil, "pole taken off: text gone")
check(alertsUp() and alertText(1) == "Radar" and alertText(2) == "", "other text moves down")
ns.UI.SetAlert("tracking", nil)
check(not alertsUp(), "no text left: nothing on screen")
check(alertFrame and alertFrame:IsShown(), "the last card still fades out")
ns.UI.FinishAlertFades()
check(not alertFrame:IsShown(), "faded out: container hidden")
check(soundCount == 2, "taking texts away is silent")
fireCore("PLAYER_REGEN_DISABLED")
check(ns.UI.GetAlert("fishing") == nil, "combat with a weapon: no text")

C_Item = poleInfo
soundCount = 0
fireCore("PLAYER_EQUIPMENT_CHANGED")
check(ns.UI.GetAlert("fishing") ~= nil and soundCount == 1, "pole equipped during a fight: text and sound")
local swordInfo = {
  GetItemInfoInstant = function()
    return 1, "Schwert", "", "", 0, 2, 7
  end,
}
C_Item = swordInfo
fireCore("PLAYER_EQUIPMENT_CHANGED")
twoSeconds()
check(soundCount == 1, "pole off during the fight: sound stops")
C_Item = poleInfo
fireCore("PLAYER_EQUIPMENT_CHANGED")
check(soundCount == 2, "pole on again: sound again")
ns.SetRowEnabled("warn_fishing_combat", false)
twoSeconds()
check(soundCount == 2, "setting off: sound stops")
check(ns.UI.GetAlert("fishing") == nil, "setting off hides the text at once")
ns.SetRowEnabled("warn_fishing", false)
soundCount = 0
fireCore("PLAYER_REGEN_DISABLED")
check(
  ns.UI.GetAlert("fishing") == nil and soundCount == 0 and ns.Data.Collect()[1].key ~= "warn",
  "fishing warnings switchable"
)
ns.ResetRows()
GetInventoryItemID, C_Item = nil, savedItemInfo
check(ns.Data.Collect()[1].key ~= "warn", "no warning without a fishing pole")
fireCore("PLAYER_EQUIPMENT_CHANGED")
fireCore("PLAYER_REGEN_ENABLED")
C_Timer.After = afterNow
RaidWarningFrame, SOUNDKIT, PlaySound = nil, nil, nil

-- Soul shard warning, through the real event handler.
do
  local backup = {
    UnitClass = UnitClass,
    C_Item = C_Item,
    C_SpellBook = C_SpellBook,
    UnitExists = UnitExists,
    GetInventoryItemID = GetInventoryItemID,
  }
  local after, timers = C_Timer.After, {}
  local class, known, shards, sounds = "WARLOCK", true, 3, 0
  C_Timer.After = function(_, fn)
    timers[#timers + 1] = fn
  end
  UnitClass = function()
    return "Hexenmeister", class
  end
  C_SpellBook = {
    IsSpellKnown = function(id)
      return known and id == 697
    end,
  }
  C_Item = {
    GetItemCount = function(id)
      return id == 6265 and shards or 0
    end,
  }
  SOUNDKIT = { RAID_WARNING = 8959 }
  PlaySound = function()
    sounds = sounds + 1
  end
  local function after3s(event)
    StubFrames[1].scripts.OnEvent(StubFrames[1], event or "BAG_UPDATE_DELAYED")
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do
      fn()
    end
    return ns.UI.GetAlert("shards")
  end
  ns.ResetRows()
  check(ns.IsRowEnabled("warn_shards"), "shard warning on by default")
  local text = after3s("PLAYER_ENTERING_WORLD")
  check(text == ns.L.WARN_SHARDS_FMT:format(3), "3 shards: warning with the count")
  check(sounds == 1, "sound once when it appears")
  shards = 5
  check(after3s() == ns.L.WARN_SHARDS_FMT:format(5), "5 shards: still a warning")
  check(sounds == 1, "new count: no new sound")
  shards = 6
  StubFrames[1].scripts.OnEvent(StubFrames[1], "BAG_UPDATE_DELAYED")
  check(ns.UI.GetAlert("shards") == nil, "6 shards: gone at once")
  shards = 0
  StubFrames[1].scripts.OnEvent(StubFrames[1], "BAG_UPDATE_DELAYED")
  check(ns.UI.GetAlert("shards") == nil, "waits before it appears")
  check(after3s() == ns.L.WARN_SHARDS_FMT:format(0), "no shards: warning")
  ns.SetRowEnabled("warn_shards", false)
  check(ns.UI.GetAlert("shards") == nil, "setting off hides at once")
  ns.SetRowEnabled("warn_shards", true)
  check(ns.UI.GetAlert("shards") ~= nil, "setting on shows at once")
  known = false
  check(after3s("SPELLS_CHANGED") == nil, "no shard spell known: no warning")
  known, class = true, "WARRIOR"
  check(after3s() == nil, "other classes: no warning")
  class = "WARLOCK"
  C_Item = {}
  check(after3s() == nil, "no count from the game: no guessing")
  C_SpellBook = nil
  check(after3s() == nil, "no spell API: no guessing")

  -- The other class warnings.
  local inv, ammo, auras, stance, happy, pet, deadPet = {}, 500, {}, 0, 3, true, false
  local alertStatus = {}
  C_SpellBook = {
    IsSpellKnown = function(id)
      return id == 883 or id == 6673
    end,
  }
  C_Item = {
    GetItemInfoInstant = function(id)
      local t = inv[id]
      if t then
        return id, "", "", "", 0, t[1], t[2]
      end
    end,
    GetItemCount = function()
      return 50
    end,
  }
  GetInventoryItemID = function(_, slot)
    return (slot == 18 and inv.ranged) or (slot == 17 and inv.off) or nil
  end
  GetInventoryItemCount = function(_, slot)
    return slot == 0 and ammo or 0
  end
  C_UnitAuras = {
    GetPlayerAuraBySpellID = function(id)
      return auras[id]
    end,
  }
  C_Secrets = {
    ShouldSpellAuraBeSecret = function()
      return false
    end,
  }
  -- The stance bar lies as in game (bug 2026-12-01, talent build 2): slot 1
  -- is Defensive Stance and always reads as active. Only the form ID tells.
  local stanceForm = { [2457] = 17, [71] = 18, [2458] = 19 }
  GetNumShapeshiftForms = function()
    return 2
  end
  GetShapeshiftForm = function()
    return stance == 0 and 0 or 1
  end
  GetShapeshiftFormInfo = function(i)
    return 0, i == 1 and stance ~= 0, true, i == 1 and 71 or 2458
  end
  GetShapeshiftFormID = function()
    return stanceForm[stance]
  end
  HasPetUI = function()
    return pet, pet
  end
  C_PetInfo = {
    GetPetHappiness = function()
      return happy, 100, 0
    end,
  }
  UnitExists = function(unit)
    return unit ~= "pet" or pet
  end
  UnitIsDead = function(unit)
    return unit == "pet" and deadPet
  end
  GetInventoryAlertStatus = function(index)
    return alertStatus[index] or 0
  end
  local function shown(key)
    return ns.UI.GetAlert(key)
  end
  local function fight(on)
    StubFrames[1].scripts.OnEvent(StubFrames[1], on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do
      fn()
    end
  end

  class = "HUNTER"
  ns.ResetRows()
  inv.ranged, inv[1] = 1, { 2, 2 } -- bow
  after3s()
  check(shown("ammo") == nil, "hunter with 500 arrows: no warning")
  ammo = 200
  after3s()
  check(shown("ammo") == ns.L.WARN_AMMO_FMT:format(200), "200 arrows: warning")
  inv[1] = { 2, 16 } -- thrown
  after3s()
  check(shown("ammo") == nil, "thrown weapon: no ammo warning")
  inv[1] = { 2, 2 }
  ammo = 900
  after3s()
  auras[5118] = {}
  check(shown("aspect") == nil, "cheetah out of combat: fine")
  fight(true)
  check(shown("aspect") == ns.L.WARN_ASPECT_TEXT, "cheetah in combat: warning")
  auras[5118], auras[13159] = nil, {}
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("aspect") ~= nil, "pack in combat: warning")
  auras[13159] = nil
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("aspect") == nil, "aspect changed: gone at once")
  auras[15007] = {}
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("res_sickness") == ns.L.WARN_RES_SICKNESS, "resurrection sickness: text at once")
  auras[15007] = nil
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("res_sickness") == nil, "resurrection sickness gone: text gone")
  -- User request 2026-12-10: Shadow Trance (Nightfall) while it is on.
  class = "WARLOCK"
  auras[17941] = {}
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("shadow_trance") == ns.L.WARN_SHADOW_TRANCE, "shadow trance: text at once")
  auras[17941] = nil
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("shadow_trance") == nil, "shadow trance used: text gone")
  local trancedCast, spellBackup, secretsBackup, knownBackup = 0, C_Spell, C_Secrets, C_SpellBook
  C_Secrets = {
    ShouldSpellAuraBeSecret = function()
      return true
    end,
  }
  C_SpellBook = {
    IsSpellKnown = function(id)
      return id == 705 or id == 883 or id == 6673
    end,
  }
  C_Spell = {
    GetSpellInfo = function(id)
      return id == 705 and { castTime = trancedCast } or nil
    end,
  }
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("shadow_trance") == ns.L.WARN_SHADOW_TRANCE, "hidden aura: Shadow Bolt cast time 0 tells")
  trancedCast = 2500
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("shadow_trance") == nil, "hidden aura: normal cast time, gone")
  C_Spell = {}
  trancedCast = 0
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("shadow_trance") == nil, "hidden aura, no cast time: nothing shown")
  -- User request 2026-12-10: the same for the other classes' procs; a hidden
  -- cost proc tells by the reference spell's power cost.
  class = "MAGE"
  C_Secrets = secretsBackup
  auras[12536] = {}
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("clearcast_mage") == ns.L.WARN_CLEARCAST_MAGE, "mage clearcasting: text at once")
  do -- user request 2026-12-31: the icon instead of the text
    local oldSpell, oldAura = C_Spell, auras[12536]
    auras[12536] = nil
    StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
    C_Spell = setmetatable({
      GetSpellTexture = function(id)
        return id + 100000
      end,
    }, { __index = oldSpell })
    auras[12536] = oldAura
    StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
    check(ns.UI.AlertIconsShown()[1] == 112536, "mage clearcasting: its icon")
    check(ns.UI.AlertIconNames()[1] == ns.L.PROC_FREE_NOW, "mage clearcasting: the call under its icon")
    C_Spell = oldSpell
  end
  auras[12536] = nil
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("clearcast_mage") == nil, "mage clearcasting used: gone")
  C_Secrets = {
    ShouldSpellAuraBeSecret = function()
      return true
    end,
  }
  local free = {}
  C_SpellBook = {
    IsSpellKnown = function(id)
      return id == 8400 or id == 5145
    end,
  }
  C_Spell = {
    GetSpellPowerCost = function(id)
      return { { type = 0, name = "MANA", cost = free[id] and 0 or 100 } }
    end,
  }
  free[5145] = true
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("missile_barrage") == ns.L.WARN_MISSILE_BARRAGE, "hidden: free missiles, paid fireball = barrage")
  check(shown("clearcast_mage") == nil, "hidden: paid fireball = no clearcasting")
  free[8400] = true
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("clearcast_mage") == ns.L.WARN_CLEARCAST_MAGE, "hidden: free fireball = clearcasting")
  check(shown("missile_barrage") == nil, "hidden: everything free = clearcasting, not barrage")
  free = {}
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("clearcast_mage") == nil and shown("missile_barrage") == nil, "hidden: costs back, both gone")
  C_Spell = {
    GetSpellPowerCost = function()
      return {}
    end,
  }
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(
    shown("clearcast_mage") == nil and shown("missile_barrage") == nil,
    "hidden, empty cost list: unknown, nothing shown"
  )
  C_Spell = {}
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("clearcast_mage") == nil, "hidden, no cost API: nothing shown")
  C_Spell, C_Secrets, C_SpellBook = spellBackup, secretsBackup, knownBackup
  class = "HUNTER"
  check(shown("pet_missing") == nil, "pet there: fine")
  deadPet = true
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_PET", "player")
  check(shown("pet_missing") == ns.L.WARN_PET_DEAD, "dead pet in combat")
  pet, deadPet = false, false
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_PET", "player")
  check(shown("pet_missing") == ns.L.WARN_PET_MISSING, "no pet in combat")
  local isPlayerSpell = IsPlayerSpell
  IsPlayerSpell = function(id)
    return id == 415370
  end
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_PET", "player")
  check(shown("pet_missing") == nil, "lone wolf talent: no pet on purpose")
  IsPlayerSpell = isPlayerSpell
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_PET", "player")
  check(shown("pet_missing") == ns.L.WARN_PET_MISSING, "lone wolf gone: no pet in combat again")
  fight(false)
  check(shown("pet_missing") == nil, "fight over: no pet text")
  pet, happy = true, 2
  check(after3s("UNIT_HAPPINESS") == nil and shown("pet_happy") == ns.L.WARN_PET_CONTENT, "content pet")
  local hasPetUI = HasPetUI
  HasPetUI = function()
    return true, true -- the game can still report a dismissed hunter pet
  end
  pet = false
  after3s("UNIT_HAPPINESS")
  check(shown("pet_happy") == nil, "dismissed pet: no mood text")
  pet, deadPet = true, true
  after3s("UNIT_HAPPINESS")
  check(shown("pet_happy") == nil, "dead pet: no mood text")
  HasPetUI, deadPet = hasPetUI, false
  after3s("UNIT_HAPPINESS")
  happy = 1
  after3s("UNIT_HAPPINESS")
  check(shown("pet_happy") == ns.L.WARN_PET_MAD, "unhappy pet")
  happy = 3
  after3s("UNIT_HAPPINESS")
  check(shown("pet_happy") == nil, "happy pet: fine")

  class = "WARRIOR"
  ns.ResetRows()
  after3s()
  check(shown("ammo") == nil and shown("pet_happy") == nil, "warrior: no hunter texts")
  stance = 2457
  after3s("UPDATE_SHAPESHIFT_FORM")
  check(shown("def_shield") == nil, "battle stance, bar says defensive: no warning")
  stance = 71
  after3s("UPDATE_SHAPESHIFT_FORM")
  check(shown("def_shield") == ns.L.WARN_DEF_SHIELD, "defensive stance, no shield")
  stance = 2457
  after3s("UPDATE_SHAPESHIFT_FORM")
  check(shown("def_shield") == nil, "back to battle stance: warning gone")
  -- Without GetShapeshiftFormID: the stance's aura 71.
  local formID = GetShapeshiftFormID
  GetShapeshiftFormID = nil
  after3s("UPDATE_SHAPESHIFT_FORM")
  check(shown("def_shield") == nil, "no form ID, no aura 71: no warning")
  auras[71] = {}
  after3s("UPDATE_SHAPESHIFT_FORM")
  check(shown("def_shield") == ns.L.WARN_DEF_SHIELD, "no form ID, aura 71: warning")
  auras[71] = nil
  GetShapeshiftFormID = formID
  stance = 71
  after3s("UPDATE_SHAPESHIFT_FORM")
  inv.off, inv[2] = 2, { 4, 6 }
  after3s("PLAYER_EQUIPMENT_CHANGED")
  check(shown("def_shield") == nil, "shield on: fine")
  check(ns.IsRowEnabled("warn_battle_shout"), "every warning on by default")
  fight(true)
  check(shown("battle_shout") == ns.L.WARN_BATTLE_SHOUT, "no battle shout in combat")
  check(shown("rage_stance") == nil, "no stance warning in combat (removed)")
  auras[6673] = {}
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("battle_shout") == nil, "battle shout on: fine")
  auras[6673] = nil
  C_Secrets.ShouldSpellAuraBeSecret = function()
    return true
  end
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
  check(shown("battle_shout") == nil, "hidden aura: no guessing")
  IsiStatsCharDB.rows.warn_rage_stance = true
  ns.PruneRows()
  check(IsiStatsCharDB.rows.warn_rage_stance == nil, "removed stance warning: saved setting dropped")
  fight(false)
  check(shown("battle_shout") == nil, "fight over: combat texts gone")

  alertStatus[9] = 1
  after3s("UPDATE_INVENTORY_ALERTS")
  check(shown("durability") == ns.L.WARN_GEAR_LOW, "weapon almost broken")
  alertStatus[3] = 2
  after3s("UPDATE_INVENTORY_ALERTS")
  check(shown("durability") == ns.L.WARN_GEAR_BROKEN, "chest broken")
  alertStatus = {}
  after3s("UPDATE_INVENTORY_ALERTS")
  check(shown("durability") == nil, "repaired: gone")

  -- Bags almost full; profession bags do not count.
  local freeSlots = { [0] = 1, [1] = 1, [2] = 5 }
  C_Container = {
    GetContainerNumSlots = function(bag)
      return freeSlots[bag] and 16 or 0
    end,
    GetContainerNumFreeSlots = function(bag)
      return freeSlots[bag], bag == 2 and 8 or 0
    end,
  }
  local bagTime, bagClock = GetTime, 100
  GetTime = function()
    return bagClock
  end
  after3s("BAG_UPDATE_DELAYED")
  check(shown("bags") == string.format(ns.L.WARN_BAGS_FMT, 2), "bags: 2 free slots, herb bag left out")
  bagClock = 106
  after3s("BAG_UPDATE_DELAYED")
  check(shown("bags") == nil, "bags: text only for 5 s")
  freeSlots[1] = 0
  after3s("BAG_UPDATE_DELAYED")
  check(shown("bags") == ns.L.WARN_BAGS_ONE, "bags: 1 free slot, singular")
  freeSlots[0] = 0
  after3s("BAG_UPDATE_DELAYED")
  check(shown("bags") == ns.L.WARN_BAGS_FULL, "bags full: shown again for the new text")
  bagClock = 112
  after3s("BAG_UPDATE_DELAYED")
  check(shown("bags") == nil, "bags full: gone after 5 s")
  GetTime = bagTime
  freeSlots[0] = 10
  after3s("BAG_UPDATE_DELAYED")
  check(shown("bags") == nil, "bags: room again")
  C_Container = nil

  -- Unspent talent points, out of combat only.
  local unspent = { true, 2, 0 }
  C_ClassTalents = {
    HasUnspentTalentPoints = function()
      return unspent[1], unspent[2], unspent[3]
    end,
  }
  after3s("TRAIT_CONFIG_UPDATED")
  check(shown("talents") == string.format(ns.L.WARN_TALENTS_FMT, 2), "talents: 2 points unspent")
  unspent = { true, 1, 0 }
  after3s("TRAIT_CONFIG_UPDATED")
  check(shown("talents") == ns.L.WARN_TALENTS_ONE, "talents: 1 point, singular")
  unspent = { false, 0, 0 }
  after3s("TRAIT_CONFIG_UPDATED")
  check(shown("talents") == nil, "talents spent: gone")
  C_ClassTalents = nil

  -- Weapon skill below max: shown in combat only.
  local skillInfo = C_SkillInfo
  C_SkillInfo = {
    GetSkillLineInfoByID = function(id)
      if id == ns.Skills.SUBCLASS_SKILL[2] then
        return { name = "Bogen", rank = 100, maxRank = 150, modifier = 0 }
      end
      return skillInfo.GetSkillLineInfoByID(id)
    end,
  }
  after3s()
  check(shown("skillup") == nil, "skill below max: nothing out of combat")
  local getTime, clock = GetTime, 100
  GetTime = function()
    return clock
  end
  -- Audit 2026-12-17: /isistats debug (and the test log's dump) read every
  -- check and used the once-per-login text up unseen.
  SlashCmdList.ISISTATS("debug")
  check(
    not (IsiStatsCharDB.skillupTold and IsiStatsCharDB.skillupTold.skills[ns.Skills.SUBCLASS_SKILL[2]]),
    "debug: the skill text is not counted as shown"
  )
  fight(true)
  check(shown("skillup") == string.format(ns.L.WARN_SKILLUP_FMT, "Bogen 100/150"), "skill below max in combat")
  clock = 106
  ns.Warnings.Update()
  check(shown("skillup") == nil, "skill text only briefly")
  StubFrames[1].scripts.OnEvent(StubFrames[1], "SKILL_LINES_CHANGED")
  check(shown("skillup") == nil, "skill text not again in the same fight")
  fight(false)
  check(shown("skillup") == nil, "skill text gone after the fight")
  clock = 200
  fight(true)
  check(shown("skillup") == nil, "skill text not again in the next fight (same login)")
  fight(false)
  local told = IsiStatsCharDB.skillupTold -- saved variables: a /reload keeps it
  check(
    told and told.session == IsiStatsCharDB.session.start and told.skills[ns.Skills.SUBCLASS_SKILL[2]] == true,
    "skill named once is kept for the login"
  )
  IsiStatsCharDB.session.start = IsiStatsCharDB.session.start + 3600 -- a new login
  clock = 300
  fight(true)
  check(shown("skillup") ~= nil, "skill text again after a new login")
  fight(false)
  -- only more than 10 below the maximum
  for _, case in ipairs({ { 140, false }, { 139, true } }) do
    C_SkillInfo = {
      GetSkillLineInfoByID = function(id)
        if id == ns.Skills.SUBCLASS_SKILL[2] then
          return { name = "Bogen", rank = case[1], maxRank = 150, modifier = 0 }
        end
        return skillInfo.GetSkillLineInfoByID(id)
      end,
    }
    IsiStatsCharDB.skillupTold = nil
    clock = clock + 10
    fight(true)
    check((shown("skillup") ~= nil) == case[2], "skill " .. case[1] .. "/150: text " .. tostring(case[2]))
    fight(false)
  end
  GetTime = getTime

  -- Weapon to train in the bags: only while the equipped ones are (nearly) at their maximum.
  local bowRank = 150
  C_SkillInfo = {
    GetSkillLineInfoByID = function(id)
      if id == ns.Skills.SUBCLASS_SKILL[2] then
        return { name = "Bogen", rank = bowRank, maxRank = 150, modifier = 0 }
      elseif id == ns.Skills.SKILL.DAGGERS then
        return { name = "Dolche", rank = 120, maxRank = 200, modifier = 0 }
      end
      return skillInfo.GetSkillLineInfoByID(id)
    end,
  }
  inv[3] = { 2, 15 } -- a dagger in the backpack
  C_Container = {
    GetContainerNumSlots = function(bag)
      return bag == 0 and 2 or 0
    end,
    GetContainerNumFreeSlots = function()
      return 10, 0
    end,
    GetContainerItemInfo = function(bag, slot)
      return bag == 0 and slot == 2 and { itemID = 3 } or nil
    end,
  }
  local bagHintTime, bagHintClock = GetTime, 500
  GetTime = function()
    return bagHintClock
  end
  -- Audit 2026-12-17: the debug dump must not use the once-ever hint up.
  local hintedBefore = IsiStatsCharDB.bagHinted and IsiStatsCharDB.bagHinted[ns.Skills.SKILL.DAGGERS]
  ns.Data.DebugDump(function() end)
  check(
    not hintedBefore and not (IsiStatsCharDB.bagHinted and IsiStatsCharDB.bagHinted[ns.Skills.SKILL.DAGGERS]),
    "debug: the bag hint is not counted as shown"
  )
  StubFrames[1].scripts.OnEvent(StubFrames[1], "BAG_UPDATE_DELAYED")
  check(shown("skill_bag") == string.format(ns.L.WARN_SKILL_BAG_FMT, "Dolche 120/200"), "weapon to train in the bags")
  check(IsiStatsCharDB.bagHinted[ns.Skills.SKILL.DAGGERS], "bag hint: the weapon remembered per character")
  bagHintClock = bagHintClock + 5
  after3s("BAG_UPDATE_DELAYED")
  check(shown("skill_bag") == nil, "bag hint gone after 5 s")
  fight(true)
  fight(false)
  after3s("BAG_UPDATE_DELAYED")
  check(shown("skill_bag") == nil, "bag hint once per weapon, not again after a fight")
  GetTime = bagHintTime
  bowRank = 120
  StubFrames[1].scripts.OnEvent(StubFrames[1], "SKILL_LINES_CHANGED")
  check(shown("skill_bag") == nil, "equipped weapon still rises: no bag hint")
  C_Container, inv[3] = nil, nil

  -- Profession at its rank's cap, only from the level the next rank needs.
  C_SkillInfo = {
    GetSkillLineInfoByID = function(id)
      if id == 182 then
        return { name = "Kräuterkunde", rank = 75, maxRank = 75, modifier = 0 }
      end
      return skillInfo.GetSkillLineInfoByID(id)
    end,
  }
  local profTime, profClock = GetTime, 1000
  GetTime = function()
    return profClock
  end
  after3s("SKILL_LINES_CHANGED")
  check(
    shown("profession") == string.format(ns.L.WARN_PROFESSION_FMT, "Kräuterkunde 75/75"),
    "profession at its rank's cap"
  )
  -- User decision 2026-12-06: 10 s once per session, again only when that
  -- profession's window opens.
  profClock = profClock + 10
  after3s("SKILL_LINES_CHANGED")
  check(shown("profession") == nil, "profession: gone after 10 s")
  fight(true)
  fight(false)
  after3s("SKILL_LINES_CHANGED")
  check(shown("profession") == nil, "profession: not again after a fight")
  profClock = profClock + 3600
  after3s("SKILL_LINES_CHANGED")
  check(shown("profession") == nil, "profession: not again an hour later")
  local child, base = { professionID = 0 }, { professionID = 185 } -- cooking window
  C_TradeSkillUI = {
    GetChildProfessionInfo = function()
      return child
    end,
    GetBaseProfessionInfo = function()
      return base
    end,
  }
  StubFrames[1].scripts.OnEvent(StubFrames[1], "TRADE_SKILL_SHOW")
  check(shown("profession") == nil, "another profession's window: nothing")
  child = { professionID = 2550, parentProfessionID = 182 } -- herbalism, child first
  StubFrames[1].scripts.OnEvent(StubFrames[1], "TRADE_SKILL_SHOW")
  check(
    shown("profession") == string.format(ns.L.WARN_PROFESSION_FMT, "Kräuterkunde 75/75"),
    "its own window: the text again"
  )
  profClock = profClock + 10
  after3s("SKILL_LINES_CHANGED")
  check(shown("profession") == nil, "window text gone after 10 s")
  -- User request 2026-12-07: entering Ironforge, Darnassus or Stormwind
  -- (uiMapIDs, any client language) shows it again for 10 s.
  local cMap, mapID = C_Map, 1429 -- Elwynn Forest
  C_Map = setmetatable({
    GetBestMapForUnit = function()
      return mapID
    end,
  }, { __index = cMap })
  local function zone(id)
    mapID = id
    StubFrames[1].scripts.OnEvent(StubFrames[1], "ZONE_CHANGED_NEW_AREA")
  end
  zone(1429)
  check(shown("profession") == nil, "profession: no capital, nothing")
  zone(1453)
  check(
    shown("profession") == string.format(ns.L.WARN_PROFESSION_FMT, "Kräuterkunde 75/75"),
    "profession: entering Stormwind shows it"
  )
  profClock = profClock + 10
  after3s("SKILL_LINES_CHANGED")
  check(shown("profession") == nil, "profession: gone 10 s after entering")
  StubFrames[1].scripts.OnEvent(StubFrames[1], "ZONE_CHANGED")
  check(shown("profession") == nil, "profession: moving inside the city - not again")
  zone(1429)
  zone(1455)
  check(shown("profession") ~= nil, "profession: entering Ironforge shows it")
  profClock = profClock + 10
  after3s("SKILL_LINES_CHANGED")
  zone(1457)
  check(shown("profession") ~= nil, "profession: Darnassus too")
  profClock = profClock + 10
  after3s("SKILL_LINES_CHANGED")
  zone(1429)
  ns.SetRowEnabled("warn_profession", false)
  zone(1453)
  check(shown("profession") == nil, "profession: switched off - no city text")
  ns.ResetRows()
  zone(1429)
  C_Map = cMap
  C_TradeSkillUI = nil
  GetTime = profTime
  local unitLevel = UnitLevel
  UnitLevel = function()
    return 8
  end
  after3s("SKILL_LINES_CHANGED")
  check(shown("profession") == nil, "too low for the next rank: nothing")
  UnitLevel = unitLevel
  C_SkillInfo = skillInfo

  -- Rogue: poison; Shaman: imbue in combat; self buffs; reagents.
  local enchanted, items = { [0] = false, [1] = false }, {}
  C_Item.GetWeaponEnchantInfo = function(slot)
    return { { hasEnchant = enchanted[slot] } }
  end
  C_Item.GetItemCount = function(id)
    return items[id] or 0
  end
  C_Item.GetItemNameByID = function(id)
    return "Item" .. id
  end
  local knownSpells = {}
  C_SpellBook.IsSpellKnown = function(id)
    return knownSpells[id] == true
  end
  UnitIsDeadOrGhost = function()
    return false
  end
  C_Secrets.ShouldSpellAuraBeSecret = function()
    return false
  end
  auras = {}
  inv.off, inv[1], inv[2] = 1, { 2, 7 }, nil -- sword in both hands
  inv.main = 1
  GetInventoryItemID = function(_, slot)
    return (slot == 16 and inv.main) or (slot == 17 and inv.off) or (slot == 18 and inv.ranged) or nil
  end

  local function findWarning(key)
    for _, warning in ipairs(ns.Warnings.LIST) do
      if warning.key == key then
        return warning
      end
    end
  end
  class = "ROGUE"
  ns.ResetRows()
  knownSpells = { [2842] = true }
  after3s()
  check(shown("poison") == ns.L.WARN_POISON, "rogue without poison")
  enchanted[0] = true
  after3s("UNIT_INVENTORY_CHANGED")
  check(shown("poison") == ns.L.WARN_POISON, "off hand still without poison")
  do -- the icons: one per bare hand, a click uses the poison from the bags
    local oldSpell = C_Spell
    C_Spell = setmetatable({
      GetSpellTexture = function(id)
        return id
      end,
    }, { __index = oldSpell })
    local function bare()
      local _, _, icons = ns.Warnings.Check(findWarning("poison"), "ROGUE")
      return icons
    end
    check(#bare() == 1 and bare()[1].slot == 17 and bare()[1].item == nil, "off hand bare, no poison in the bags")
    check(bare().clickText == ns.L.ICON_NO_POISON, "the caption says there is none")
    items[2892], items[6947] = 1, 1
    check(
      #bare() == 2 and bare()[1].item == 6947 and bare()[2].item == 2892,
      "every poison in the bags, in fixed order"
    )
    check(bare()[2].slot == 17 and bare()[2].slot2 == nil, "one bare hand: the click goes there")
    check(bare()[2].label == ns.L.POISON_DEADLY, "its label is the poison")
    check(
      bare().caption == ns.L.POISON_BARE_OFF and bare().clickText == ns.L.POISON_CLICK_ONE,
      "the caption names the off hand"
    )
    do -- on screen: both lines, without the click line in a fight
      local oldIcon = C_Item.GetItemIconByID
      C_Item.GetItemIconByID = function(id)
        return id
      end
      after3s("UNIT_INVENTORY_CHANGED")
      local row, icons = ns.UI.AlertIconFrame(), ns.UI.IconRow
      check(row.caption.text == ns.L.POISON_BARE_OFF .. "\n" .. ns.L.POISON_CLICK_ONE, "caption over the poison icons")
      local fighting = icons.fight
      icons.fight = true
      icons.paintCaption(row)
      check(row.caption.text == ns.L.POISON_BARE_OFF, "no click line in a fight")
      icons.fight = fighting
      C_Item.GetItemIconByID = oldIcon
    end
    do
      local oldLevel = UnitLevel
      items[8928] = 1
      check(bare()[1].item == 8928, "the best rank of a kind")
      UnitLevel = function()
        return 30
      end
      check(#bare() == 2 and bare()[1].item == 6947, "a rank above the player's level is skipped")
      UnitLevel, items[8928] = oldLevel, nil
    end
    ns.Warnings.OnCastSent(2823)
    enchanted[1] = true
    ns.Warnings.OnCastDone(2823)
    after3s("UNIT_INVENTORY_CHANGED")
    enchanted[1] = false
    check(#bare() == 2 and bare()[1].item == 2892, "deadly poison was put on the off hand: first")
    enchanted[0] = false
    check(#bare() == 2 and bare()[1].item == 6947, "the main hand keeps its own choice")
    check(bare()[1].slot == 16 and bare()[1].slot2 == 17, "both bare: left main hand, right off hand")
    check(
      bare().caption == ns.L.POISON_BARE_BOTH and bare().clickText == ns.L.POISON_CLICK_BOTH,
      "both bare: the caption tells the two mouse buttons"
    )
    do
      local oldA, oldB = items[2892], items[6947]
      items[2892], items[6947] = nil, nil
      check(#bare() == 2 and not bare()[1].item and not bare()[2].item, "both bare, no poison: one icon per hand")
      items[2892], items[6947] = oldA, oldB
    end
    enchanted[0] = true
    items[2892], items[6947] = nil, nil
    IsiStatsCharDB.buffChoice = nil
    C_Spell = oldSpell
  end
  enchanted[1] = true
  after3s("UNIT_INVENTORY_CHANGED")
  check(shown("poison") == nil, "both poisoned: fine")
  enchanted[0] = false
  local hiddenValue = {} -- stands for a secret value
  C_Item.GetWeaponEnchantInfo = function(slot)
    return { { hasEnchant = slot == 0 and hiddenValue or true } }
  end
  issecretvalue = function(v)
    return v == hiddenValue
  end
  after3s("UNIT_INVENTORY_CHANGED")
  check(shown("poison") == nil, "hidden enchant state: no error, no guessing")
  C_Item.GetWeaponEnchantInfo = function()
    return { { hasEnchant = false } }
  end
  after3s("UNIT_INVENTORY_CHANGED")
  check(shown("poison") == ns.L.WARN_POISON, "poison gone: text back")
  C_Item.GetWeaponEnchantInfo = function()
    return { { hasEnchant = hiddenValue } }
  end
  fight(true)
  check(shown("poison") == nil, "hidden in the fight: a lasting text does not go stale")
  fight(false)
  issecretvalue = function()
    return false
  end
  C_Item.GetWeaponEnchantInfo = function(slot)
    return { { hasEnchant = enchanted[slot] } }
  end
  inv[1] = { 2, 20 } -- fishing pole
  inv.off = nil
  after3s("PLAYER_EQUIPMENT_CHANGED")
  check(shown("poison") == nil, "fishing pole: no poison warning")
  inv[1], inv.off = { 2, 7 }, 1
  enchanted[0] = true
  knownSpells = { [2842] = true, [1856] = true, [1857] = true, [2094] = true }
  items[5140] = 3
  items[5530] = 9
  after3s()
  check(shown("reagents") == ns.L.WARN_REAGENTS_FMT:format("Item5140"), "flash powder low, blinding fine")
  local loading, requests = true, 0
  C_Item.GetItemNameByID = function(id)
    return not loading and ("Item" .. id) or nil
  end
  C_Item.RequestLoadItemDataByID = function()
    requests = requests + 1
  end
  items[5140] = 2
  items[5530] = 2
  after3s()
  -- 5140's name was read before and stays (the client drops items it no longer
  -- holds); 5530 is still loading: the warning waits, never "#5530"
  check(
    shown("reagents") == ns.L.WARN_REAGENTS_FMT:format("Item5140") and requests >= 1,
    "name loading: waits, known name kept"
  )
  loading = false
  StubFrames[1].scripts.OnEvent(StubFrames[1], "ITEM_DATA_LOAD_RESULT", 99999, true)
  check(not shown("reagents"):find("5530", 1, true), "other item loaded: no update")
  StubFrames[1].scripts.OnEvent(StubFrames[1], "ITEM_DATA_LOAD_RESULT", 5530, true)
  check(shown("reagents") == ns.L.WARN_REAGENTS_FMT:format("Item5140, Item5530"), "own item loaded: name")
  items[5530] = 9
  after3s()
  -- Defensive (user request 2026-12-08): 5 s once, again only when one runs
  -- out or after restocking once it is low again.
  do
    local reagentTime, reagentClock = GetTime, 5000
    GetTime = function()
      return reagentClock
    end
    after3s()
    reagentClock = reagentClock + 5
    after3s()
    check(shown("reagents") == nil, "reagents: gone after 5 s")
    items[5140] = 1
    after3s()
    check(shown("reagents") == nil, "reagents: one used - not again")
    fight(true)
    fight(false)
    after3s()
    check(shown("reagents") == nil, "reagents: not again after a fight")
    items[5140] = 0
    after3s()
    check(
      shown("reagents") == ns.L.WARN_REAGENTS_FMT:format(ns.L.WARN_REAGENT_EMPTY_FMT:format("Item5140")),
      "reagents: none left - once more"
    )
    reagentClock = reagentClock + 5
    after3s()
    items[5140] = 20
    after3s()
    check(shown("reagents") == nil, "reagents: restocked - nothing")
    items[5140] = 4
    after3s()
    check(shown("reagents") == ns.L.WARN_REAGENTS_FMT:format("Item5140"), "reagents: low again after restocking")
    GetTime = reagentTime
  end

  -- Conjured items (user request 2026-12-13): every rank counts, water and
  -- food low under 5, stones only when none is left.
  local L = ns.L
  class = "MAGE"
  ns.ResetRows()
  knownSpells = { [5504] = true, [587] = true }
  items = {}
  after3s()
  check(
    shown("conjured") == L.WARN_CONJURED_FMT:format(L.CONJ_WATER_NONE .. ", " .. L.CONJ_FOOD_NONE),
    "mage: no water, no food; mana gem not known"
  )
  knownSpells[759] = true
  items = { [5350] = 3, [5349] = 20 }
  after3s()
  check(
    shown("conjured") == L.WARN_CONJURED_FMT:format(L.CONJ_WATER_LOW .. ", " .. L.CONJ_MANA_GEM_NONE),
    "mage: 3 water is low, mana gem known and missing"
  )
  do -- user 2026-12-31: stays until conjured, pauses in a fight
    local oldTime, later = GetTime, 50000
    GetTime = function()
      return later
    end
    after3s()
    later = later + 600
    after3s()
    check(shown("conjured") ~= nil, "conjured: still there after minutes")
    fight(true)
    check(shown("conjured") == nil, "conjured: not in a fight")
    fight(false)
    after3s()
    check(shown("conjured") ~= nil, "conjured: back after the fight")
    GetTime = oldTime
  end
  do
    local _, _, icons = ns.Warnings.Check(findWarning("conjured"), "MAGE")
    check(#icons == 2 and icons[1].cast == 5504 and icons[2].cast == 759, "conjured: a click conjures each")
    check(icons[1].label == L.CONJ_WATER_LOW and icons[2].label == L.CONJ_MANA_GEM_NONE, "conjured: what is missing")
    knownSpells[5505] = true
    _, _, icons = ns.Warnings.Check(findWarning("conjured"), "MAGE")
    check(icons[1].cast == 5505, "conjured: the highest known rank")
    knownSpells[5505] = nil
  end
  items[8079], items[8008] = 2, 1 -- a higher rank's water and gem count too
  after3s()
  check(shown("conjured") == nil, "mage: 5 water of two ranks and a gem: fine")
  -- Rune of Teleportation stops counting once a portal is known (2026-12-14).
  knownSpells = { [3561] = true }
  items = { [17031] = 2 }
  after3s()
  check(shown("reagents") == L.WARN_REAGENTS_FMT:format("Item17031"), "mage: teleport runes low before portals")
  knownSpells[10059] = true
  items = { [17031] = 2, [17032] = 20 }
  after3s()
  check(shown("reagents") == nil, "mage: with a portal the teleport runes no longer count")
  items = { [17031] = 20, [17032] = 0 }
  after3s()
  check(
    shown("reagents") == L.WARN_REAGENTS_FMT:format(L.WARN_REAGENT_EMPTY_FMT:format("Item17032")),
    "mage: only the portal runes count"
  )
  -- Legacy talent Reagent Economy (2026-12-14): no vendor reagent counts.
  knownSpells[1225503] = true
  after3s()
  check(shown("reagents") == nil, "mage: Reagent Economy - no portal rune warning")
  class = "ROGUE"
  ns.ResetRows()
  knownSpells = { [1856] = true, [2094] = true, [1225503] = true }
  items = { [5140] = 0, [5530] = 2 }
  after3s()
  check(
    shown("reagents") == L.WARN_REAGENTS_FMT:format("Item5530"),
    "rogue: Reagent Economy - flash powder free, blinding powder still counts"
  )
  class = "WARLOCK"
  ns.ResetRows()
  knownSpells = { [6201] = true }
  items = {}
  after3s()
  check(shown("conjured") == L.WARN_CONJURED_FMT:format(L.CONJ_HEALTHSTONE_NONE), "warlock: no healthstone")
  items[19005] = 1 -- the Improved Healthstone variant
  after3s()
  check(shown("conjured") == nil, "warlock: a talent variant counts")
  knownSpells, items = {}, {}
  after3s()
  check(shown("conjured") == nil, "warlock: create spell not known: nothing")

  class = "DRUID"
  ns.ResetRows()
  knownSpells = { [20484] = true, [20739] = true, [1126] = true }
  items = { [17034] = 20 }
  after3s()
  check(
    shown("reagents") == ns.L.WARN_REAGENTS_FMT:format(ns.L.WARN_REAGENT_EMPTY_FMT:format("Item17035")),
    "only the highest rank's seed counts"
  )
  check(shown("druid_buffs") == ns.L.WARN_BUFFS_MISSING_FMT:format("#1126"), "mark of the wild missing")
  auras[21850] = {}
  after3s("UNIT_AURA")
  check(shown("druid_buffs") == nil, "gift of the wild counts")
  knownSpells[467] = true
  after3s("UNIT_AURA")
  check(shown("druid_thorns") == ns.L.WARN_BUFFS_MISSING_FMT:format("#467"), "thorns missing")
  check(shown("druid_buffs") == nil, "thorns: own switch, not in the mark text")
  ns.SetRowEnabled("warn_druid_thorns", false)
  after3s("UNIT_AURA")
  check(shown("druid_thorns") == nil, "thorns: switched off")
  ns.SetRowEnabled("warn_druid_thorns", true)
  auras[9910] = {}
  after3s("UNIT_AURA")
  check(shown("druid_thorns") == nil, "thorns counts")
  knownSpells[467] = nil
  auras = {}
  fight(true)
  check(shown("druid_buffs") == nil, "self buffs: not in combat")
  fight(false)
  UnitIsDeadOrGhost = function()
    return true
  end
  after3s()
  check(shown("druid_buffs") == nil, "dead: no buff text")
  UnitIsDeadOrGhost = function()
    return false
  end

  class = "PALADIN"
  ns.ResetRows()
  knownSpells = { [465] = true, [19740] = true, [25780] = true }
  inv.off, inv[2] = 2, { 4, 6 }
  after3s()
  local both = ns.L.WARN_BUFFS_MISSING_FMT:format(ns.L.WARN_LABEL_AURA .. ", " .. ns.L.WARN_LABEL_BLESSING)
  check(shown("paladin_buffs") == both, "paladin: aura and blessing missing")
  check(shown("righteous_fury") ~= nil, "paladin with shield: righteous fury missing")
  auras[19900], auras[25898] = {}, {}
  after3s("UNIT_AURA")
  check(shown("paladin_buffs") == nil, "any aura and a greater blessing count")
  check(shown("reagents") == nil, "no greater blessing known: no symbol warning")
  do -- Righteous Fury running out (user request 2027-01-01): under 5 min, only with a shield
    local function count(left)
      auras[25780] = { name = "Zorn", duration = 1800, expirationTime = (GetTime and GetTime() or 0) + left }
      local _, _, icons = ns.Warnings.Check(findWarning("buffs_expiring"), "PALADIN")
      return #icons
    end
    check(count(301) == 0 and count(299) == 1, "righteous fury: notice under 5 minutes")
    local shield = inv[2]
    inv.off, inv[2] = nil, nil
    check(count(299) == 0, "righteous fury without a shield: no notice")
    inv.off, inv[2] = 2, shield
    auras[25780] = nil
  end

  class = "SHAMAN"
  ns.ResetRows()
  knownSpells = { [8017] = true, [324] = true }
  enchanted[0] = false
  after3s()
  check(shown("imbue") == ns.L.WARN_IMBUE, "buffs stay (default): imbue also before the fight")
  ns.SetBuffsStay(false)
  check(shown("imbue") == nil, "buffs stay off: imbue only in combat")
  check(shown("shaman_buffs") ~= nil, "lightning shield missing out of combat")
  fight(true)
  check(shown("imbue") == ns.L.WARN_IMBUE, "no imbue in combat")
  enchanted[0] = true
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_INVENTORY_CHANGED", "player")
  check(shown("imbue") == nil, "imbued: gone at once")
  fight(false)
  ns.SetBuffsStay(true)

  -- Feedback 2026-12-09: Trueshot Aura was not checked for hunters.
  class = "HUNTER"
  ns.ResetRows()
  knownSpells = {}
  after3s()
  check(shown("hunter_buffs") == nil, "hunter without Trueshot Aura learned: nothing")
  knownSpells = { [1299346] = true, [1299348] = true }
  after3s()
  check(shown("hunter_buffs") ~= nil, "hunter: Trueshot Aura missing out of combat")
  auras[1299348] = {}
  after3s("UNIT_AURA")
  check(shown("hunter_buffs") == nil, "hunter: Trueshot Aura on - nothing")
  auras[1299348] = nil
  fight(true)
  check(shown("hunter_buffs") == nil, "hunter: not in combat")
  fight(false)

  -- User request 2026-12-09: hawk (or monkey) expected, cheetah / pack a calm hint.
  auras[1299348] = {}
  knownSpells = { [1299346] = true, [13165] = true, [14318] = true, [5118] = true }
  after3s("UNIT_AURA")
  check(shown("aspect_hawk") == ns.L.WARN_ASPECT_HAWK_TEXT, "hunter without an aspect: hawk not active")
  auras[14318] = {}
  after3s("UNIT_AURA")
  check(shown("aspect_hawk") == nil, "hawk on: fine")
  auras[14318], auras[13163] = nil, {}
  after3s("UNIT_AURA")
  check(shown("aspect_hawk") == nil, "monkey on: fine too")
  auras[13163], auras[20190] = nil, {}
  after3s("UNIT_AURA")
  check(shown("aspect_hawk") == nil, "aspect of the wild on: fine too (user decision 2026-12-13)")
  auras[20190] = nil
  auras[13163], auras[5118] = nil, {}
  after3s("UNIT_AURA")
  check(shown("aspect_hawk") == ns.L.WARN_ASPECT_HAWK_TEXT, "cheetah on: the hawk reminder comes too")
  local hint = shown("aspect_info")
  check(hint ~= nil and hint ~= ns.L.WARN_ASPECT_TEXT, "cheetah on out of combat: the calm hint")
  fight(true)
  check(shown("aspect_info") == nil, "cheetah in combat: no calm hint")
  check(shown("aspect") == ns.L.WARN_ASPECT_TEXT, "cheetah in combat: the red warning")
  fight(false)
  auras[5118] = nil
  after3s("UNIT_AURA")
  check(shown("aspect_info") == nil, "cheetah off: hint gone")
  knownSpells = { [1299346] = true, [13163] = true }
  after3s("UNIT_AURA")
  check(shown("aspect_hawk") == nil, "hawk not learned yet: no reminder")
  auras[1299348] = nil

  -- Bug 2026-12-05: Arcane Intellect "missing" while a buff of another name
  -- keeps it out ("A more powerful spell is already active").
  class = "MAGE"
  ns.ResetRows()
  knownSpells = { [10157] = true }
  auras = {}
  local aiMissing = ns.L.WARN_BUFFS_MISSING_FMT:format("#10157")
  after3s()
  check(shown("mage_buffs") == aiMissing, "mage: arcane intellect missing")
  auras[12176] = {}
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == nil, "scroll of intellect keeps it out: not missing")
  auras = {}
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == aiMissing, "scroll gone: missing again")
  -- A fight pauses it (log 2026-12-15: it came new with the sound after every pull).
  do
    local pauseTime, pauseClock = GetTime, 7000
    GetTime = function()
      return pauseClock
    end
    ns.SetBuffsStay(false) -- the brief, repeating way
    ns.UI.SetAlert("mage_buffs", nil)
    after3s()
    local function onScreen()
      for _, text in ipairs(ns.UI.AlertsShown()) do
        if text == aiMissing then
          return true
        end
      end
      return false
    end
    check(onScreen(), "missing buff on screen")
    fight(true)
    check(shown("mage_buffs") == nil, "calm warning hidden in a fight")
    pauseClock = pauseClock + 20
    fight(false)
    after3s()
    check(shown("mage_buffs") == aiMissing and not onScreen(), "after the fight: kept, not shown anew")
    pauseClock = pauseClock + 200
    ns.UI.AlertTick()
    check(onScreen(), "after the fight: back at its repeat")
    -- Audit 2026-12-17: cast in the fight, so gone after it; missing again soon
    -- after must come as a new card, not with the old clock.
    pauseClock = pauseClock + 10
    fight(true)
    auras[10157] = {}
    pauseClock = pauseClock + 10
    fight(false)
    after3s("UNIT_AURA")
    check(shown("mage_buffs") == nil, "cast in the fight: not missing after it")
    auras = {}
    pauseClock = pauseClock + 20
    after3s("UNIT_AURA")
    check(onScreen(), "missing again soon after: a new card, not the old clock")
    -- User request 2026-12-31: missing primary buffs stay on screen (default on).
    pauseClock = pauseClock + 20
    ns.UI.AlertTick()
    check(not onScreen(), "buffs stay off: gone after its seconds")
    ns.SetBuffsStay(true)
    check(onScreen(), "buffs stay switched on: back at once")
    pauseClock = pauseClock + 100
    ns.UI.AlertTick()
    check(onScreen(), "buffs stay: still on screen after minutes")
    fight(true)
    check(not onScreen(), "buffs stay: a calm one pauses in the fight")
    pauseClock = pauseClock + 20
    fight(false)
    after3s()
    check(onScreen(), "buffs stay: back after the fight")
    -- User request 2026-12-31: icons instead of the text.
    do
      local oldSpell = C_Spell
      C_Spell = setmetatable({
        GetSpellTexture = function(id)
          return id + 100000
        end,
      }, { __index = oldSpell })
      knownSpells = { [10157] = true, [168] = true }
      after3s()
      local icons = ns.UI.AlertIconsShown()
      check(#icons == 2 and icons[1] == 100168 and icons[2] == 110157, "missing buffs: armor and intellect icons")
      check(not onScreen(), "missing buffs: no text card")
      do -- 1 s after the buff is gone, 3 s right after a loading screen
        local savedTimer, waits = C_Timer, {}
        local function waitAfterLoss()
          ns.UI.SetAlert("mage_buffs", nil)
          waits = {}
          ns.Warnings.Update()
          return waits[1]
        end
        C_Timer = {
          After = function(seconds)
            waits[#waits + 1] = seconds
          end,
        }
        pauseClock = pauseClock + 100
        check(waitAfterLoss() == 1, "missing buff: shown after 1 s")
        auras = { [10157] = {}, [168] = {} }
        ns.Warnings.Update() -- on again: the waiting one is dropped
        auras = {}
        ns.Warnings.OnLoading()
        check(waitAfterLoss() == 3, "missing buff after a loading screen: 3 s")
        auras = { [10157] = {}, [168] = {} }
        ns.Warnings.Update()
        auras = {}
        pauseClock = pauseClock + 100
        C_Timer = savedTimer
        after3s("UNIT_AURA")
      end
      -- User request 2026-12-31: click casts it (secure buttons over the icons).
      do
        local row = ns.UI.IconRow
        local realCreate = CreateFrame
        CreateFrame = function(...)
          local f = realCreate(...)
          f.attributes = {}
          f.SetAttribute = function(self, key, value)
            self.attributes[key] = value
          end
          return f
        end
        local function placeIcons()
          local frame = ns.UI.AlertIconFrame()
          for i = 1, frame.count do
            frame.icons[i].GetBottom = function()
              return 700
            end
          end
          ns.UI.FinishAlertFades()
          ns.UI.FinishAlertFades()
        end
        for _, name in ipairs({ "168", "10157" }) do
          check(table.concat(ns.UI.AlertIconNames(), " "):find("#" .. name, 1, true), "icon name: " .. name)
        end
        placeIcons()
        check(#row.buttons == 2 and row.buttons[1].shown and row.buttons[2].shown, "icon buttons: there")
        check(
          row.buttons[1].attributes.spell == 168 and row.buttons[2].attributes.spell == 10157,
          "they cast the buffs"
        )
        check(row.buttons[1].attributes.type1 == "spell", "left click casts")
        check(row.buttons[1].attributes.type2 == nil, "right click does nothing on a buff")
        check(row.buttons[1].attributes["*type1"] == nil, "a shift click casts nothing")
        -- User request 2026-12-31: shift + left button held drags the row.
        do
          local frame = ns.UI.AlertIconFrame()
          local saved = { GetCursorPosition, IsShiftKeyDown, IsMouseButtonDown }
          local screen = {}
          for _, name in ipairs({ "GetWidth", "GetHeight", "GetCenter", "GetEffectiveScale" }) do
            screen[name] = rawget(UIParent, name) or false
          end
          local mouse, down, shift = { 500, 600 }, true, false
          GetCursorPosition = function()
            return mouse[1], mouse[2]
          end
          IsShiftKeyDown = function()
            return shift
          end
          IsMouseButtonDown = function()
            return down
          end
          UIParent.GetWidth, UIParent.GetHeight =
            function()
              return 1000
            end, function()
              return 800
            end
          UIParent.GetCenter, UIParent.GetEffectiveScale =
            function()
              return 500, 400
            end, function()
              return 1
            end
          frame.GetCenter, frame.GetBottom =
            function()
              return 500, 610
            end, function()
              return 600
            end
          local point
          frame.SetPoint = function(_, ...)
            point = { ... }
          end
          local grab = row.buttons[1].scripts.OnMouseDown
          grab(row.buttons[1], "LeftButton")
          check(row.drag == nil, "icon row: no drag without shift")
          shift = true
          grab(row.buttons[1], "LeftButton")
          check(row.drag and not row.buttons[1].shown, "icon row: shift + left button grabs it")
          down = false
          placeIcons()
          check(IsiStatsDB.iconPos == false, "icon row: a mere shift click moves nothing")
          down = true
          grab(frame.icons[1], "LeftButton")
          mouse = { 400, 300 }
          placeIcons()
          check(point[2] == UIParent and point[4] == -100 and point[5] == 300, "icon row: follows the mouse")
          down = false
          placeIcons()
          local pos = IsiStatsDB.iconPos
          check(not row.drag and pos and pos[1] == -100 and pos[2] == 300, "icon row: the drop saves the place")
          check(row.buttons[1].shown, "icon row: clickable again after the drop")
          IsiStatsDB.iconPos = { 5000, -50 }
          placeIcons()
          check(point[4] < 500 and point[5] == 0, "icon row: kept on the screen")
          SlashCmdList.ISISTATS("alerts reset")
          placeIcons()
          check(IsiStatsDB.iconPos == false and point[2] ~= UIParent, "icon row: reset puts it back")
          GetCursorPosition, IsShiftKeyDown, IsMouseButtonDown = saved[1], saved[2], saved[3]
          for name, fn in pairs(screen) do
            UIParent[name] = fn or nil
          end
          frame.GetCenter, frame.GetBottom, frame.SetPoint = nil, nil, nil
        end
        knownSpells[23028], knownSpells[6117] = true, true
        after3s("UNIT_AURA")
        placeIcons()
        check(row.buttons[2].attributes.spell == 10157, "never the group version (reagent)")
        -- The kind cast last on oneself: Frost Armor instead of the later Mage Armor.
        check(row.buttons[1].attributes.spell == 6117, "before any cast: the highest of the list")
        auras[168] = {}
        ns.Warnings.OnCastDone(168)
        after3s("UNIT_AURA")
        auras = {}
        after3s("UNIT_AURA")
        placeIcons()
        check(row.buttons[1].attributes.spell == 168, "the armor cast last")
        IsiStatsCharDB.buffChoice = nil
        knownSpells = { [10157] = true, [168] = true }
        after3s("UNIT_AURA")
        -- In a lockdown nothing of a secure button may be touched.
        local savedLock = InCombatLockdown
        InCombatLockdown = function()
          return true
        end
        for _, button in ipairs(row.buttons) do
          button.Hide = function()
            check(false, "secure button hidden in combat")
          end
          button.Show, button.SetAttribute = button.Hide, button.Hide
        end
        placeIcons()
        row.hideButtons()
        InCombatLockdown = savedLock
        row.buttons, row.placed = {}, nil
        CreateFrame = realCreate
      end
      auras[168] = {}
      after3s("UNIT_AURA")
      icons = ns.UI.AlertIconsShown()
      check(#icons == 1 and icons[1] == 110157, "armor on: only the intellect icon left")
      auras[10157] = {}
      after3s("UNIT_AURA")
      check(#ns.UI.AlertIconsShown() == 0, "both on: no icons")
      ns.UI.FinishAlertFades()
      C_Spell = oldSpell
      auras, knownSpells = {}, { [10157] = true }
      after3s("UNIT_AURA")
      check(onScreen(), "no icon from the game: the text shows")
    end
    ns.SetRowEnabled("warn_mage_buffs", false)
    check(not onScreen(), "buffs stay: the buff's own switch still turns it off")
    ns.SetRowEnabled("warn_mage_buffs", true)
    auras[10157] = {}
    after3s("UNIT_AURA")
    check(not onScreen(), "buffs stay: gone once the buff is on")
    auras = {}
    after3s("UNIT_AURA")
    GetTime = pauseTime
  end

  -- Running out soon (user request 2026-12-13): under 5 min left, only buffs
  -- that last longer than that.
  local expiryTime, now = GetTime, 1000
  GetTime = function()
    return now
  end
  local expiring = ns.L.WARN_BUFFS_EXPIRING_FMT:format("Arkane Intelligenz")
  auras = { [10157] = { name = "Arkane Intelligenz", duration = 1800, expirationTime = now + 600 } }
  after3s("UNIT_AURA")
  check(shown("buffs_expiring") == nil and shown("mage_buffs") == nil, "arcane intellect 10 min left: fine")
  auras[10157].expirationTime = now + 200
  after3s("UNIT_AURA")
  check(shown("buffs_expiring") == expiring, "arcane intellect under 5 min: notice")
  do
    local _, _, icons = ns.Warnings.Check(findWarning("buffs_expiring"), "MAGE")
    check(#icons == 1 and icons[1].label == "Arkane Intelligenz 4 min", "running out: name and minutes")
    check(icons[1].spell == 10157, "running out: its icon")
  end
  now = now + 60
  after3s("UNIT_AURA")
  check(shown("buffs_expiring") == expiring, "running out: stays until renewed")
  ns.SetBuffsStay(false) -- the brief way from here on
  local runningOut = auras[10157]
  auras[10157] = nil -- hidden in combat
  fight(true)
  after3s("UNIT_AURA")
  now = now + 30
  auras[10157] = runningOut
  fight(false)
  after3s("UNIT_AURA")
  check(shown("buffs_expiring") == nil, "running out: not again after a fight")
  ns.SetBuffsStay(true)
  check(shown("buffs_expiring") == expiring, "buffs stay on again: back")
  auras[10157].duration = 300
  after3s("UNIT_AURA")
  check(shown("buffs_expiring") == nil, "a 5 minute buff never warns")
  auras[10157] = { name = "Arkane Intelligenz", duration = 0, expirationTime = 0 }
  after3s("UNIT_AURA")
  check(shown("buffs_expiring") == nil, "a buff without an end never warns")
  -- Thorns: only in the last minute, with a look planned right at the limit.
  do
    local oldClass, oldKnown, oldAfter, planned = class, knownSpells, C_Timer.After, {}
    class, knownSpells = "DRUID", { [467] = true }
    ns.ResetRows()
    C_Timer.After = function(delay, fn)
      planned[#planned + 1] = delay
      return oldAfter(delay, fn)
    end
    local function icons()
      local _, _, list = ns.Warnings.Check(findWarning("buffs_expiring"), "DRUID")
      return list
    end
    auras = { [467] = { name = "Dornen", duration = 600, expirationTime = now + 200 } }
    check(#icons() == 0 and #planned == 0, "thorns 200 s left: silent, no look planned yet")
    auras[467].expirationTime = now + 80
    check(#icons() == 0 and planned[1] and math.abs(planned[1] - 20.1) < 0.01, "thorns 80 s left: look planned in 20 s")
    local count = #planned
    icons()
    check(#planned == count, "thorns: one look per buff run")
    auras[467].expirationTime = now + 59
    check(#icons() == 1 and icons()[1].label == "Dornen 1 min", "thorns under a minute: notice")
    -- The limit follows the duration: 10 min -> 1 min, 30 and 60 min -> 5 min.
    for _, case in ipairs({
      { "PRIEST", 588, 600, 60 }, -- Inner Fire
      { "SHAMAN", 324, 600, 60 }, -- Lightning Shield
      { "WARLOCK", 687, 1800, 300 }, -- Demon Skin
      { "PRIEST", 1243, 3600, 300 }, -- Power Word: Fortitude
    }) do
      local spellID, limit = case[2], case[4]
      class, knownSpells = case[1], { [spellID] = true }
      auras = { [spellID] = { name = "Buff", duration = case[3], expirationTime = now + limit + 1 } }
      check(#icons() == 0, "running out: " .. spellID .. " silent before its limit")
      auras[spellID].expirationTime = now + limit - 1
      check(#icons() == 1, "running out: " .. spellID .. " notice at its limit")
    end
    C_Timer.After, class, knownSpells = oldAfter, oldClass, oldKnown
    ns.ResetRows()
  end
  GetTime = expiryTime
  auras = {}
  after3s("UNIT_AURA")

  -- Warlock (audit 2026-12-13): Demon Skin / Demon Armor, missing and running out.
  class = "WARLOCK"
  ns.ResetRows()
  knownSpells = { [706] = true }
  after3s("UNIT_AURA")
  check(shown("warlock_buffs") == ns.L.WARN_BUFFS_MISSING_FMT:format("#706"), "warlock: demon armor missing")
  auras = { [696] = {} } -- an older Demon Skin rank still on
  after3s("UNIT_AURA")
  check(shown("warlock_buffs") == nil, "warlock: demon skin counts")
  auras = {}
  -- No demon in combat, not after Demonic Sacrifice (hidden in combat: the
  -- state seen before the fight counts); Soul Link with a demon out.
  knownSpells = { [688] = true, [19028] = true }
  pet, deadPet = false, false
  fight(true)
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_PET", "player")
  check(shown("demon_missing") == ns.L.WARN_DEMON_MISSING, "warlock: no demon in combat")
  fight(false)
  check(shown("demon_missing") == nil, "warlock: fight over, no demon text")
  auras = { [18791] = {} }
  after3s("UNIT_AURA")
  auras = {}
  C_Secrets.ShouldSpellAuraBeSecret = function()
    return true
  end
  fight(true)
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_PET", "player")
  check(shown("demon_missing") == nil, "warlock: sacrificed before the fight, aura hidden: no demon on purpose")
  fight(false)
  C_Secrets.ShouldSpellAuraBeSecret = function()
    return false
  end
  after3s("UNIT_AURA")
  pet = true
  after3s("UNIT_PET")
  check(shown("soul_link") == ns.L.WARN_BUFFS_MISSING_FMT:format("#19028"), "warlock: demon out, soul link missing")
  auras = { [25228] = {} }
  after3s("UNIT_AURA")
  check(shown("soul_link") == nil, "warlock: soul link on")
  auras, pet = {}, false
  after3s("UNIT_PET")
  check(shown("soul_link") == nil, "warlock: no demon, no soul link reminder")
  pet = true
  class = "MAGE"
  ns.ResetRows()
  knownSpells = { [10157] = true }
  after3s("UNIT_AURA")

  -- Camp elements (bug 2026-12-05): the Incense Candle's hidden bonus excludes Arcane Intellect.
  auras[1229513] = {}
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == nil, "incense candle bonus readable: not missing")
  local tipLines = {}
  C_TooltipInfo = {
    GetUnitBuffByAuraInstanceID = function(unit, instance)
      return unit == "player" and instance == 41 and { lines = tipLines } or nil
    end,
  }
  C_Spell = {
    GetSpellName = function(id)
      return ({ [1307251] = "Räucherkerze", [1307244] = "Verbandtasche" })[id]
    end,
  }
  auras = { [1229741] = { auraInstanceID = 41 } } -- the bonus aura itself not handed out
  tipLines = { { leftText = "Lagervorteile" }, { leftText = "Erhält die folgenden Lagerboni: Manabrunnen: ..." } }
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == aiMissing, "camp benefits without the candle: missing")
  tipLines[2] = { leftText = "Erhält die folgenden Lagerboni: Räucherkerze: Intelligenz um 25 erhöht." }
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == nil, "candle line in the camp benefits tooltip: not missing")
  -- The real tooltip from the game (2026-12-05, /dump of the lines): one line, CR LF between the bonuses.
  tipLines = {
    { leftText = "Lagervorteile" },
    {
      leftText = "Erhält die folgenden Lagerboni:\r\n\r\nFischglas: Alle Werte um 8% erhöht.\r\n\r\n"
        .. "Räucherkerze: Intelligenz um 2 erhöht.\r\n\r\n",
      wrapText = true,
    },
    { leftText = "Noch 38 |Minuten" },
  }
  auras[1229741] = { auraInstanceID = 41 }
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == nil, "real camp benefits tooltip (fish bowl + candle): not missing")
  class = "PRIEST"
  ns.ResetRows()
  knownSpells = { [1243] = true }
  tipLines[2] = { leftText = "Erhält die folgenden Lagerboni: Sanitätskasten: Ausdauer um 20 erhöht." }
  local getLocale = GetLocale
  GetLocale = function()
    return "deDE"
  end
  after3s("UNIT_AURA")
  check(shown("priest_buffs") == nil, "first aid kit (deDE label): fortitude not missing")
  GetLocale = getLocale
  class = "MAGE"
  ns.ResetRows()
  knownSpells = { [10157] = true }
  auras = {}
  C_TooltipInfo, C_Spell = nil, nil
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == aiMissing, "camp gone: missing again")

  -- Any other blocker: learned from the game's error text at the bounce.
  local castClock, buffList = 100, {}
  local getTime, unitName = GetTime, UnitName
  GetTime = function()
    return castClock
  end
  UnitName = function()
    return "Isi", nil
  end
  SPELL_FAILED_AURA_BOUNCED = "Ein mächtigerer Zauber ist bereits aktiv."
  local function playerBuffs(list)
    buffList, auras = list, {}
    for _, b in ipairs(list) do
      auras[b.spellId] = b
    end
  end
  C_UnitAuras.GetAuraDataByIndex = function(_, i)
    return buffList[i]
  end
  C_UnitAuras.GetAuraDataByAuraInstanceID = function(_, id)
    for _, b in ipairs(buffList) do
      if b.auraInstanceID == id then
        return b
      end
    end
  end
  local function cast(target, spellID, errorText)
    local ev = StubFrames[1]
    ev.scripts.OnEvent(ev, "UNIT_SPELLCAST_SENT", "player", target, "Cast-1", spellID)
    ev.scripts.OnEvent(ev, "UI_ERROR_MESSAGE", 53, errorText or SPELL_FAILED_AURA_BOUNCED)
    ev.scripts.OnEvent(ev, "UNIT_SPELLCAST_FAILED", "player", "Cast-1", spellID)
  end
  local campBuff = { spellId = 1229741, auraInstanceID = 79 } -- Camp Benefits: never learned
  playerBuffs({ campBuff })
  cast("Isi", 10157)
  check(not (IsiStatsDB.buffBlockers and IsiStatsDB.buffBlockers["1459"]), "camp benefits never kept as a blocker")
  castClock = castClock + 5
  local familiar = { spellId = 1296202, auraInstanceID = 77 } -- Rat Familiar, intellect
  local mark = { spellId = 9885, auraInstanceID = 78 } -- Mark of the Wild: a class buff
  playerBuffs({ familiar, mark })
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == aiMissing, "unknown blocker: missing before any cast")
  local unitExists = UnitExists
  UnitExists = function(unit)
    return unit ~= "target" and (unit ~= "pet" or pet)
  end
  cast("Freund", 10157)
  check(shown("mage_buffs") == aiMissing, "bounce on another player: learns nothing")
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UI_ERROR_MESSAGE", 53, SPELL_FAILED_AURA_BOUNCED)
  check(shown("mage_buffs") == aiMissing and not IsiStatsDB.buffBlockers, "its trailing failure is no new cast")
  UnitExists = unitExists
  castClock = castClock + 5
  cast("Isi", 10157, "Nicht genug Mana")
  check(shown("mage_buffs") == aiMissing, "other error text: learns nothing")
  cast("Isi", 133)
  check(shown("mage_buffs") == aiMissing, "bounce of another spell: learns nothing")
  cast("Isi Realm", 10157) -- the game names the own target "Name Realm" (log 2026-12-15)
  check(shown("mage_buffs") == nil, "bounce on self: not missing at once")
  local learnedIds = IsiStatsDB.buffBlockers and IsiStatsDB.buffBlockers["1459"] or {}
  check(learnedIds[1296202] and not learnedIds[9885], "single candidate kept, class buffs never")
  playerBuffs({ mark })
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == aiMissing, "blocker gone: missing again")
  playerBuffs({ { spellId = 1296202, auraInstanceID = 90 }, mark })
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == nil, "learned blocker counts next time without a cast")

  -- Two candidates: covered while both last, none kept.
  IsiStatsDB.buffBlockers = nil
  local food = { spellId = 555001, auraInstanceID = 91, duration = 900 }
  local other = { spellId = 555002, auraInstanceID = 92, duration = 1800 }
  playerBuffs({ food, other, mark })
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == aiMissing, "two unknown buffs: missing before a cast")
  cast("Isi", 10157)
  check(shown("mage_buffs") == nil, "two candidates: covered")
  check(IsiStatsDB.buffBlockers == nil, "two candidates: nothing kept")
  playerBuffs({ other, mark })
  after3s("UNIT_AURA")
  check(shown("mage_buffs") == aiMissing, "one of them gone: missing again")

  -- The error text too late after the cast; a bounce while the buff is on.
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_SPELLCAST_SENT", "player", "Isi", "Cast-2", 10157)
  castClock = castClock + 5
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UI_ERROR_MESSAGE", 53, SPELL_FAILED_AURA_BOUNCED)
  check(shown("mage_buffs") == aiMissing, "error text seconds after the cast: learns nothing")
  playerBuffs({ { spellId = 10156, auraInstanceID = 93 }, other })
  cast("Isi", 1459) -- a lower rank under a higher one
  check(IsiStatsDB.buffBlockers == nil, "bounce under the own buff: learns nothing")
  -- Without a target name (refused before it was sent): self when nothing friendly is targeted.
  castClock = castClock + 5 -- not the trailing failure of the cast before
  playerBuffs({ other, mark })
  UnitExists = function(unit)
    return unit ~= "target" and (unit ~= "pet" or pet)
  end
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UI_ERROR_MESSAGE", 53, SPELL_FAILED_AURA_BOUNCED)
  StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_SPELLCAST_FAILED", "player", "Cast-3", 10157)
  check(IsiStatsDB.buffBlockers and IsiStatsDB.buffBlockers["1459"][555002], "no target: self, learned")
  check(shown("mage_buffs") == nil, "no target: covered")
  SlashCmdList.ISISTATS("reset")
  check(IsiStatsDB.buffBlockers == nil, "/isistats reset clears the learned blockers")
  UnitExists = function(unit)
    return unit ~= "pet" or pet
  end
  GetTime, UnitName, SPELL_FAILED_AURA_BOUNCED = getTime, unitName, nil
  C_UnitAuras.GetAuraDataByIndex, C_UnitAuras.GetAuraDataByAuraInstanceID = nil, nil
  auras = {}
  class = "SHAMAN"
  ns.ResetRows()
  UnitIsDeadOrGhost = nil

  local catalogIds = {}
  for _, section in ipairs(ns.Data.GetCatalog()) do
    for _, row in ipairs(section.rows) do
      catalogIds[row.id] = row.label
    end
  end
  check(catalogIds.warn_imbue and catalogIds.warn_reagents and not catalogIds.warn_ammo, "own class only")
  for _, warning in ipairs(ns.Warnings.LIST) do
    check(ns.L["WARN_" .. warning.key:upper() .. "_OPT"], "option text for " .. warning.key)
  end
  GetShapeshiftForm, GetShapeshiftFormInfo, GetNumShapeshiftForms, GetShapeshiftFormID = nil, nil, nil, nil
  HasPetUI, C_PetInfo = nil, nil
  GetInventoryItemCount, GetInventoryAlertStatus, UnitIsDead, C_Secrets = nil, nil, nil, nil
  UnitExists, C_UnitAuras, GetInventoryItemID = backup.UnitExists, nil, backup.GetInventoryItemID

  for name, value in pairs(backup) do
    _G[name] = value
  end
  C_Timer.After = after
  SOUNDKIT, PlaySound = nil, nil
  after3s()
  check(ns.UI.GetAlert("shards") == nil, "warrior again: no text")
end

-- Damage meter: cleared once per group joined, through the real event handler.
do
  local resets, lines, printBackup, timeBackup = 0, {}, print, GetTime
  GetTime = function()
    return 500
  end
  C_DamageMeter = {
    ResetAllCombatSessions = function()
      resets = resets + 1
    end,
  }
  print = function(text)
    if text:find("^FAIL") then
      printBackup(text)
    else
      lines[#lines + 1] = text
    end
  end
  local afterBackup, held = C_Timer.After, {}
  C_Timer.After = function(delay, fn)
    held[#held + 1] = { delay = delay, fn = fn }
  end
  local function hold() -- the group lasted: run the timers waiting for it
    local due = held
    held = {}
    for _, t in ipairs(due) do
      if t.delay == 60 then -- the 60 s hold; a fight starts other short timers
        t.fn()
      end
    end
  end
  local members = 1
  GetNumGroupMembers = function()
    return members
  end
  local function group(event, guid)
    StubFrames[1].scripts.OnEvent(StubFrames[1], event, 1, guid)
  end
  local function roster(n)
    members = n
    StubFrames[1].scripts.OnEvent(StubFrames[1], "GROUP_ROSTER_UPDATE")
  end
  check(IsiStatsDB.resetMeterOnJoin == true, "meter reset on by default")
  -- Bug 2026-12-05: GROUP_FORMED comes with the invite; the other one accepts later.
  group("GROUP_FORMED", "Party-1")
  check(#held == 0, "invite sent, alone in the group: no timer yet")
  roster(2)
  check(#held == 1 and held[1].delay == 60 and resets == 0, "second member in: the 60 s start now")
  hold()
  check(resets == 1, "own group after 6 s with two members: meter cleared")
  check(lines[1] and lines[1]:find(ns.L.METER_RESET_DONE, 1, true), "chat line says so")
  group("GROUP_JOINED", "Party-1")
  roster(3)
  hold()
  check(resets == 1, "formed and joined for one group: one reset")
  -- Invite declined: the group never had a second member.
  group("GROUP_LEFT")
  members = 1
  group("GROUP_FORMED", "Party-6")
  hold()
  group("GROUP_LEFT")
  check(resets == 1, "invite declined: kept")
  -- Joined someone else's group: two members at once.
  members = 2
  group("GROUP_FORMED", "Party-5")
  group("GROUP_JOINED", "Party-5")
  check(#held == 1, "formed and joined while waiting: one timer")
  group("GROUP_LEFT", "Party-5")
  hold()
  check(resets == 1, "someone joined and left within 6 s: kept")
  members = 1
  group("GROUP_FORMED", "Party-7")
  roster(2)
  roster(1) -- the other one left again
  hold()
  check(resets == 1, "back to one member within 6 s: kept")
  roster(2)
  hold()
  check(resets == 2, "a member who stays 6 s: cleared")
  group("GROUP_LEFT")
  members = 4
  group("GROUP_JOINED", "Party-2")
  hold()
  check(resets == 3, "next group: cleared again")
  ns.SetResetMeterOnJoin(false)
  group("GROUP_JOINED", "Party-3")
  hold()
  check(resets == 3 and IsiStatsDB.resetMeterOnJoin == false, "switched off: kept")
  ns.SetResetMeterOnJoin(true)
  group("GROUP_JOINED", nil)
  group("GROUP_FORMED", nil)
  hold()
  check(resets == 4, "unreadable group id: one reset for both events")
  members = nil
  group("GROUP_JOINED", "Party-8")
  check(#held == 0, "no member count from the game: no guessing")
  members = 2
  C_DamageMeter = {}
  group("GROUP_JOINED", "Party-4")
  hold()
  check(#lines == 4, "no meter API: nothing happens")
  -- Layer hop: in a group for a few seconds, no fight, left again.
  C_DamageMeter = {
    ResetAllCombatSessions = function()
      resets = resets + 1
    end,
  }
  local function fight()
    StubFrames[1].scripts.OnEvent(StubFrames[1], "PLAYER_REGEN_DISABLED")
    StubFrames[1].scripts.OnEvent(StubFrames[1], "PLAYER_REGEN_ENABLED")
  end
  group("GROUP_LEFT")
  members = 2
  group("GROUP_JOINED", "Party-9")
  group("GROUP_LEFT", "Party-9")
  hold()
  check(resets == 4, "layer hop without a fight: kept")
  -- A real group fights before the 60 s: cleared at the pull, once.
  group("GROUP_JOINED", "Party-10")
  fight()
  check(resets == 5, "first fight in a new group: cleared at once")
  hold()
  fight()
  check(resets == 5, "later fights and the old timer: no second reset")
  -- Fighting alone after the invite, before anyone accepted: kept.
  group("GROUP_LEFT")
  members = 1
  group("GROUP_FORMED", "Party-11")
  fight()
  check(resets == 5, "fight while still alone in the group: kept")
  group("GROUP_LEFT")
  GetNumGroupMembers = nil
  C_DamageMeter = nil
  C_Timer.After = afterBackup
  print, GetTime = printBackup, timeBackup
end

-- Key hints in tooltips: one line each, the keys in the accent color.
do
  local added = {}
  local tip = {
    AddLine = function(_, text, r)
      added[#added + 1] = { text = text, r = r }
    end,
  }
  ns.UI.AddHints(tip, ns.L.FLIGHT_BAR_TIP)
  local accent = string.format("%02x", math.floor(ns.Colors.accent[1] * 255 + 0.5))
  check(#added == 2, "flight bar tip: two hint lines")
  check(added[1].text:find("^|cff" .. accent) and added[1].text:find(":|r ", 1, true), "keys in the accent color")
  check(added[1].r == ns.Colors.label[1], "the action in the label color")
end

-- Chat history: sent lines are saved, a repeat moves to the end, and the
-- saved lines go back into the edit box history (oldest first) on login.
check(IsiStatsDB.chatHistoryArrows == true, "chat history arrows on by default")
local box = ChatFrame1EditBox
check(box.ofaHist == true, "chat box reserved before PLAYER_LOGIN")
do
  local other = { ofaHist = nil, AddHistoryLine = function() end }
  local real = ChatFrame1EditBox
  ChatFrame1EditBox = other
  ns.ChatHistory.Reserve({ chatHistoryArrows = false })
  check(other.ofaHist == nil, "chat box not reserved with the setting off")
  ns.ChatHistory.Reserve({ chatHistoryArrows = true })
  check(other.ofaHist == true, "chat box reserved with the setting on")
  ChatFrame1EditBox = real
end
box:AddHistoryLine("/w Freund hi")
box:AddHistoryLine("hallo")
box:AddHistoryLine("/w Freund hi")
local saved = IsiStatsDB.chatHistory
check(#saved == 2 and saved[1] == "hallo" and saved[2] == "/w Freund hi", "chat lines saved, repeat moved to the end")
check(box.altArrow == false, "Up / Down walk the history without Alt")
-- /console: the game sends it without a history line; the typed text counts.
box:Fire("OnEditFocusGained")
box:SetText("/console gxRestart", true)
box:SetText("", false) -- the game clears the box while sending
box:Fire("OnEnterPressed")
check(
  saved[#saved] == "/console gxRestart" and box.history[#box.history] == "/console gxRestart",
  "/console saved from the typed text"
)
-- A line the game already added is not added twice.
box:Fire("OnEditFocusGained")
box:SetText("hallo", true)
box:AddHistoryLine("hallo")
local historyCount = #box.history
box:Fire("OnEnterPressed")
check(#box.history == historyCount, "no double line when the game added it")
-- Text deleted by hand before Enter is not saved.
box:Fire("OnEditFocusGained")
box:SetText("/console x", true)
box:SetText("", true)
box:Fire("OnEnterPressed")
check(saved[#saved] ~= "/console x", "deleted text is not saved")
-- Up / Down walk the saved list themselves (newest first), Down past the
-- newest gives an empty line.
box:Fire("OnEditFocusGained")
local n = #IsiStatsDB.chatHistory
local clock = 0
GetTime = function()
  clock = clock + 1
  return clock
end
box:FireKey("OnArrowPressed", "UP")
check(box.text == IsiStatsDB.chatHistory[n], "Up shows the newest line")
box:FireKey("OnArrowPressed", "UP")
check(box.text == IsiStatsDB.chatHistory[n - 1], "Up again shows the one before")
box:FireKey("OnArrowPressed", "DOWN")
check(box.text == IsiStatsDB.chatHistory[n], "Down goes back")
box:FireKey("OnArrowPressed", "DOWN")
check(box.text == "", "Down past the newest line empties the box")
GetTime = function()
  return 5
end
box:FireKey("OnArrowPressed", "UP")
box:FireKey("OnArrowPressed", "UP")
check(box.text == IsiStatsDB.chatHistory[n], "one key press reported twice steps once")
GetTime = nil
box:Fire("OnEditFocusGained")
ns.ChatHistory.SetArrows(false)
check(box.altArrow == true, "arrow keys switchable")
local savedCount = #IsiStatsDB.chatHistory
box:AddHistoryLine("geheim")
check(#IsiStatsDB.chatHistory == savedCount, "nothing saved with the setting off")
ns.ChatHistory.SetArrows(true)
SlashCmdList.ISISTATS("chat clear")
check(#IsiStatsDB.chatHistory == 0, "chat history cleared")

-- XP to the next level, in thousands, at the very top; gone at max level.
UnitXP = function()
  return 5000
end
UnitXPMax = function()
  return 17400
end
GetMaxPlayerLevel = function()
  return 60
end
UnitLevel = function()
  return 41
end
local xpSections = ns.Data.Collect()
local xpRow = xpSections[1] and xpSections[1].rows[1]
check(xpSections[1].key == "xp" and xpRow and xpRow.value == "12.4k", "XP row first, 12.4k to go")
check(xpRow and xpRow.label == string.format(ns.L.XP_NEXT_FMT, 42), "XP row names the next level")
-- The login query mutes the chat windows for TIME_PLAYED_MSG and lets them
-- listen again once the answer is in (no global function replaced).
local chatListens = true
ChatFrame1 = {
  IsEventRegistered = function(_, event)
    return event == "TIME_PLAYED_MSG" and chatListens
  end,
  UnregisterEvent = function()
    chatListens = false
  end,
  RegisterEvent = function()
    chatListens = true
  end,
}
local pendingTimers, asked = {}, false
local realAfter = C_Timer.After
C_Timer.After = function(_, fn)
  pendingTimers[#pendingTimers + 1] = fn
end
RequestTimePlayed = function()
  asked = true
end
ns.LevelTime.Request()
check(asked and not chatListens, "played-time query sent with the chat muted")
ns.LevelTime.OnTimePlayed(100000, 3600)
for _, fn in ipairs(pendingTimers) do
  fn()
end
check(chatListens, "chat listens again after the answer")
C_Timer.After = realAfter
ChatFrame1, RequestTimePlayed = nil, nil

-- Time on this level from TIME_PLAYED_MSG (through the real event handler)
-- and the estimate from the XP rate: 5000 XP in 1h, 12400 to go -> ~2h 28m.
local clock = 1000
GetTime = function()
  return clock
end
local evFrame = StubFrames[1]
evFrame.scripts.OnEvent(evFrame, "TIME_PLAYED_MSG", 100000, 3600)
local function xpRowByKey(key)
  for _, r in ipairs(ns.Data.Collect()[1].rows) do
    if r.key == key then
      return r
    end
  end
end
check(xpRowByKey("xp_time") and xpRowByKey("xp_time").value == "1h 0m", "time on this level 1h 0m")
check(xpRowByKey("xp_eta") and xpRowByKey("xp_eta").value == "~2h 28m", "estimate ~2h 28m")
clock = clock + 1800
check(xpRowByKey("xp_time").value == "1h 30m", "time on this level keeps counting")
evFrame.scripts.OnEvent(evFrame, "PLAYER_LEVEL_UP", 42)
check(xpRowByKey("xp_time").value == "0m", "level up restarts the level time")
check(xpRowByKey("xp_eta").value == "-", "no estimate without data")

-- Finished quests (user request 2026-12-14): XP of the complete ones, right
-- under the estimate; green once it covers the 12400 still needed.
do
  local savedLog, savedReward = C_QuestLog, GetQuestLogRewardXP
  local entries = {
    { isHeader = true },
    { questID = 11, isHeader = false },
    { questID = 12, isHeader = false },
    { questID = 13, isHeader = false, isHidden = true },
    { questID = 14, isHeader = false },
  }
  local done = { [11] = true, [13] = true, [14] = false }
  local reward = { [11] = 2500, [12] = 9000, [13] = 50000, [14] = 4000 }
  C_QuestLog = {
    GetNumQuestLogEntries = function()
      return #entries
    end,
    GetInfo = function(i)
      return entries[i]
    end,
    IsComplete = function(id)
      return done[id] == true
    end,
  }
  GetQuestLogRewardXP = function(id)
    return reward[id], reward[id]
  end
  local function rowIndex(key)
    for i, r in ipairs(ns.Data.Collect()[1].rows) do
      if r.key == key then
        return i, r
      end
    end
  end
  local etaAt = rowIndex("xp_eta")
  local at, row = rowIndex("xp_quests")
  check(at and etaAt and at == etaAt + 1, "finished quests right under the estimate")
  check(row.label == string.format(ns.L.XP_QUESTS_FMT, 1) and row.value == "+2.5k", "one finished quest: 2.5k")
  check(row.color == nil and not row.tip:find(string.format(ns.L.XP_QUESTS_LEVEL_FMT, 1), 1, true), "not enough yet")
  done[12] = true
  at, row = rowIndex("xp_quests")
  check(row.value == "+11.5k" and row.color == nil, "two quests 11.5k, still short of 12.4k")
  done[14] = true
  at, row = rowIndex("xp_quests")
  check(row.value == "+15.5k" and row.color == "good", "enough for the level: green")
  check(row.label == string.format(ns.L.XP_QUESTS_FMT, 3), "hidden entry not counted")
  done = {}
  at, row = rowIndex("xp_quests")
  check(row.value == "-" and row.tip == ns.L.XP_QUESTS_NONE, "none finished")
  C_QuestLog, GetQuestLogRewardXP = savedLog, savedReward
end

-- Rate from active play: 3h idle, then 10 kills of 500 XP a minute apart.
-- The idle gap counts as 5 min only: 5000 XP in 300 + 9 * 60 = 840 s,
-- 11400 to go -> 1915 s ~ 31m (the level average would say hours).
local xpNow = 1000
UnitXP = function()
  return xpNow
end
evFrame.scripts.OnEvent(evFrame, "PLAYER_XP_UPDATE", "player")
clock = clock + 3 * 3600
for i = 1, 10 do
  xpNow = xpNow + 500
  evFrame.scripts.OnEvent(evFrame, "PLAYER_XP_UPDATE", "player")
  if i < 10 then
    clock = clock + 60
  end
end
check(xpRowByKey("xp_eta").value == "~31m", "estimate from active play ignores the idle hours")
check(xpRowByKey("xp_eta").tip == ns.L.XP_ETA_TIP_ACTIVE, "tooltip names the active-play window")
check(#IsiStatsCharDB.xpRate.gains == 10, "gains saved per character")
clock = clock + 2 * 3600
check(xpRowByKey("xp_eta").value == "~31m", "rate stays frozen while idle")
-- Crossing a level: 17000 -> 400 of the next level is a gain of 800.
xpNow = 17000
evFrame.scripts.OnEvent(evFrame, "PLAYER_XP_UPDATE", "player")
xpNow = 400
evFrame.scripts.OnEvent(evFrame, "PLAYER_XP_UPDATE", "player")
local gains = IsiStatsCharDB.xpRate.gains
check(gains[#gains][3] == 800 and gains[#gains][2] == 0, "level-up gain counted across the level border")
-- Gains older than 30 min of active play leave the window.
for _ = 1, 8 do
  clock = clock + 300
  xpNow = xpNow + 100
  evFrame.scripts.OnEvent(evFrame, "PLAYER_XP_UPDATE", "player")
end
check(#IsiStatsCharDB.xpRate.gains <= 7, "old gains leave the window")
UnitLevel = function()
  return 60
end
do
  -- Level 60: no XP rows, only the gold of finished quests (2026-12-14).
  local first = ns.Data.Collect()[1]
  check(first.key == "xp" and #first.rows == 1 and first.rows[1].key == "xp_quests_gold", "max level: only quest gold")
  check(first.rows[1].value == "-" and first.rows[1].color == "dim", "max level: no finished quest")
  local savedLog, savedMoney = C_QuestLog, GetQuestLogRewardMoney
  C_QuestLog = {
    GetNumQuestLogEntries = function()
      return 2
    end,
    GetInfo = function(i)
      return { questID = 20 + i, isHeader = false }
    end,
    IsComplete = function()
      return true
    end,
  }
  GetQuestLogRewardMoney = function(id)
    return id == 21 and 15000 or 2550
  end
  local row = ns.Data.Collect()[1].rows[1]
  check(
    row.label == string.format(ns.L.XP_QUESTS_GOLD_FMT, 2) and row.value == ns.Session.FormatMoney(17550),
    "max level: gold of two finished quests"
  )
  C_QuestLog, GetQuestLogRewardMoney = savedLog, savedMoney
  IsiStatsCharDB.rows.xp_quests_gold = false
  check(ns.Data.Collect()[1].key ~= "xp", "max level: quest gold switched off - no XP section")
  IsiStatsCharDB.rows.xp_quests_gold = nil
end
UnitXP, UnitXPMax, GetMaxPlayerLevel = nil, nil, nil

-- No guessing: a hostile level ?? target (not a world boss) gets no defense.
UnitExists = function()
  return true
end
UnitCanAttack = function()
  return true
end
UnitName = function()
  return "Elite"
end
UnitClassification = function()
  return "elite"
end
UnitLevel = function(unit)
  return unit == "target" and -1 or 60
end
local target = findRow(ns.Data.Collect(), "Elite")
check(target and target.value == ns.L.T_LEVEL_UNKNOWN, "level ?? target shows unknown defense")

-- Error log: own errors are captured and de-duplicated, others are not
-- (debugstack is stubbed to point into isiStatsForever, so the filter is the message
-- for the foreign case).
debugstack = function()
  return "[Interface/AddOns/isiStatsForever/ErrorLog.lua]:84: in function <...>\n"
    .. "[Interface/AddOns/OtherAddon/x.lua]:1: in function <...>\n"
end
geterrorhandler()("Interface/AddOns/OtherAddon/x.lua:1: boom")
geterrorhandler()(
  "...face/AddOns/Blizzard_TextStatusBar/TextStatusBar.lua:110: attempt to compare a secret number value "
    .. "(execution tainted by 'ForeverLootSparkles_Coloring')"
)
check(#IsiStatsDB.errors == 0, "foreign error not logged, even with the error handler in the stack")
geterrorhandler()("Interface/AddOns/isiStatsForever/Data.lua:42: attempt to index nil")
geterrorhandler()("Interface/AddOns/isiStatsForever/Data.lua:42: attempt to index nil")
check(#IsiStatsDB.errors == 1 and IsiStatsDB.errors[1].count == 2, "own error logged once, counted twice")
SlashCmdList.ISISTATS("errors")
SlashCmdList.ISISTATS("reset")
check(#IsiStatsDB.errors == 1, "error log survives reset")
check(not ns.GetAlertSound(), "reset: warning sound off again")
ns.SetAlertSound(true) -- the sound tests below count it
SlashCmdList.ISISTATS("errors clear")
check(#IsiStatsDB.errors == 0, "error log cleared")

-- Test log (Log.lua): off writes nothing; on writes the dump, alerts, events
-- of its own frame, own errors; a secret never as text; state lines only on
-- change; flood limit; survives a settings reset; mark, off, clear.
do
  local function logLines()
    return IsiStatsDB.testLog.lines
  end
  local function count(pattern)
    local n = 0
    for _, l in ipairs(logLines()) do
      if l:find(pattern) then
        n = n + 1
      end
    end
    return n
  end
  ns.UI.SetAlert("logtest", "x")
  ns.UI.SetAlert("logtest", nil)
  check(#logLines() == 0, "log: off writes nothing")
  SlashCmdList.ISISTATS("log on")
  check(IsiStatsDB.testLog.on == true, "log: on")
  check(count("%[log%] start") == 1 and count("%[dump%] begin start") == 1, "log: start line and dump")
  check(count("%[dump%] gathering tracking") == 1, "log: dump holds the debug output")
  ns.UI.SetAlert("logtest", "Hallo |cffff0000rot|r")
  ns.UI.SetAlert("logtest", nil)
  check(count("%[alert%] logtest text=Hallo rot ") == 1, "log: alert without color codes")
  check(count("%[alert%] logtest text=nil") == 1, "log: alert cleared")
  ns.Log.State("t", "k", "v", 1)
  ns.Log.State("t", "k", "v", 1)
  ns.Log.State("t", "k", "v", 2)
  check(count("%[t%] k v=1") == 1 and count("%[t%] k v=2") == 1, "log: state lines only on change")
  local hidden = {}
  local oldSecret = issecretvalue
  issecretvalue = function(v)
    return v == hidden
  end
  ns.Log.Add("t", "secret", "value", hidden, "list", { a = hidden })
  issecretvalue = oldSecret
  check(count("%[t%] secret value=<secret> list={a=<secret>}") == 1, "log: secrets written as <secret>")
  -- Naming the secret APIs walks all of _G (~30 ms in game): never at a fight start / end.
  local namesCalls, oldNames = 0, ns.Data.SecretApiNames
  ns.Data.SecretApiNames = function()
    namesCalls = namesCalls + 1
    return oldNames()
  end
  ns.Log.frame.scripts.OnEvent(ns.Log.frame, "PLAYER_REGEN_DISABLED")
  check(count("%[event%] PLAYER_REGEN_DISABLED") == 1 and count("%[ctx%] fight start") == 1, "log: event and context")
  check(namesCalls == 0 and count("%[ctx%] fight start .*secretApis=%d") == 1, "log: context counts secret APIs only")
  ns.Data.SecretApiNames = oldNames
  ns.Log.frame.scripts.OnEvent(ns.Log.frame, "PLAYER_REGEN_ENABLED")
  geterrorhandler()("Interface/AddOns/isiStatsForever/Data.lua:7: log test")
  check(count("%[error%] .*log test") == 1, "log: own error in the log")
  SlashCmdList.ISISTATS("errors clear")
  ns.Warnings.Update()
  check(count("%[warn%] ") > 0, "log: warning results")
  for i = 1, 300 do
    ns.Log.Add("flood", "x", "i", i)
  end
  check(count("%[flood%] x") == 200, "log: flood limit per category")
  SlashCmdList.ISISTATS("reset")
  check(IsiStatsDB.testLog.on == true and count("%[log%] start") == 1, "log: survives a settings reset")
  ns.SetAlertSound(true) -- the reset switched it off; the sound tests below count it
  SlashCmdList.ISISTATS("log mark Mana-Test Jetzt")
  check(count("%[mark%] Mana%-Test Jetzt") == 1, "log: mark keeps its case")
  SlashCmdList.ISISTATS("log")
  SlashCmdList.ISISTATS("log off")
  check(IsiStatsDB.testLog.on == false and count("%[log%] stop") == 1, "log: off")
  local n = #logLines()
  ns.UI.SetAlert("logtest", "y")
  ns.UI.SetAlert("logtest", nil)
  check(#logLines() == n, "log: nothing written after off")
  SlashCmdList.ISISTATS("log clear")
  check(#logLines() == 0, "log: cleared")
  -- Every save (/reload, logout) switches it off; the next login says so once.
  check(IsiStatsDB.testLog.on == false, "log: off by default after clear")
  SlashCmdList.ISISTATS("log on")
  ns.Log.frame.scripts.OnEvent(ns.Log.frame, "PLAYER_LOGOUT")
  check(IsiStatsDB.testLog.on == false, "log: switched off at the save")
  check(count("%[log%] stop logout") == 1 and count("%[dump%] begin logout") == 1, "log: stop and dump at the save")
  local said = {}
  local function collect(msg)
    said[#said + 1] = msg
  end
  ns.Log.Login(collect)
  ns.Log.Login(collect)
  check(#said == 1 and said[1]:find(tostring(#logLines()), 1, true), "log: login says once that it was switched off")
  IsiStatsDB.testLog.on = true -- a session that ended without a save (crash)
  ns.Log.loaded = nil -- as at a new load of the file
  ns.Log.Init(IsiStatsDB)
  check(IsiStatsDB.testLog.on == false and IsiStatsDB.testLog.savedOff == true, "log: never on after a load")
  said = {}
  ns.Log.Login(collect)
  check(#said == 1, "log: crash notice")
  SlashCmdList.ISISTATS("log clear")
end

-- Fade-in: a changed value plays the animation, an unchanged one does not.
UnitLevel = function()
  return 60
end
UnitExists = function()
  return false
end
ns.Show()
check(ns.UI.GetFrame():IsShown(), "window shown for the fade-in test")
ns.Refresh()
local before = flashPlays
ns.Refresh()
check(flashPlays == before, "no fade-in without a change")
UnitAttackPower = function()
  return 900, 250, 0
end
ns.Refresh()
check(flashPlays > before, "fade-in when attack power changes")
ns.SetFlashChanges(false)
before = flashPlays
UnitAttackPower = function()
  return 900, 300, 0
end
ns.Refresh()
check(flashPlays == before, "no fade-in when switched off")

-- Hit results and the five corrected sources, through the real event handler.
do
  local names = {
    "GetInventoryItemID",
    "C_Item",
    "C_SkillInfo",
    "UnitLevel",
    "UnitExists",
    "UnitCanAttack",
    "UnitClassification",
    "UnitIsPlayer",
    "GetCombatRatingBonus",
    "GetHitModifier",
    "GetOffhandHitModifier",
    "GetRangedHitModifier",
    "GetGlancingBlowChance",
    "GetGlancingBlowPenalty",
    "GetExpertise",
    "issecretvalue",
    "InCombatLockdown",
    "UnitAttackSpeed",
    "UnitDamage",
  }
  local backup = {}
  for _, name in ipairs(names) do
    backup[name] = _G[name]
  end
  local handler = StubFrames[1]
  local targetLevel, rank, combat, hasTarget = 45, 207, false, true
  local hit, expertise = 0, 0
  local gear = { [16] = 7 }
  local hidden = {} -- stands for a secret value
  issecretvalue = function(v)
    return v == hidden
  end
  local function secretInCombat(value)
    if combat then
      return hidden
    end
    return value
  end
  InCombatLockdown = function()
    return combat
  end
  GetInventoryItemID = function(_, slot)
    return gear[slot] and slot or nil
  end
  C_Item = {
    GetItemInfoInstant = function(slot)
      return slot, nil, nil, nil, nil, 2, gear[slot]
    end,
  }
  C_SkillInfo = {
    GetSkillLineInfoByID = function(id)
      return { name = "S" .. id, rank = rank, maxRank = id == 95 and 300 or 230, modifier = 0 }
    end,
  }
  UnitExists = function()
    return hasTarget
  end
  UnitCanAttack = UnitExists
  UnitIsPlayer = function()
    return false
  end
  UnitClassification = function()
    return "normal"
  end
  UnitLevel = function(unit)
    return unit == "target" and targetLevel or 46
  end
  GetCombatRatingBonus = function()
    return secretInCombat(0)
  end
  GetHitModifier = function()
    return secretInCombat(hit)
  end
  GetExpertise = function()
    return secretInCombat(expertise), secretInCombat(expertise)
  end
  GetGlancingBlowChance = function(skill, defense)
    return secretInCombat(math.max(0, math.min(1, 0.1 + (defense - skill) * 0.02)))
  end
  GetGlancingBlowPenalty = function()
    return secretInCombat(0.47)
  end
  ns.ResetRows()

  local function byKey(key)
    for _, s in ipairs(ns.Data.Collect()) do
      for _, r in ipairs(s.rows) do
        if r.key == key then
          return r
        end
      end
    end
  end
  local function expect(message, value, color)
    local row = byKey("w:S43")
    check(
      row.pct == value and row.pctColor == color,
      message .. (" (got %s %s)"):format(row.pct, tostring(row.pctColor))
    )
  end

  expect("skill 207 vs. level 45", "63%", "bad")
  local tip = byKey("w:S43").tip
  for _, part in ipairs({ "63%", "17%", "46%", "37%" }) do
    check(tip:find(part, 1, true), "tooltip has the split: " .. part)
  end
  check(byKey("wr:43:fail") == nil, "one value, no rows below the weapon")
  hit = 2
  expect("hit lowers the miss", "61%", "bad")
  hit, expertise = 0, 2
  expect("expertise lowers dodge and parry", "59%", "bad")
  expertise = 0
  gear[17] = 7
  expect("dual wielding: 19% more miss", "82%", "bad")
  gear[17] = nil

  -- Primed by drawing the window alone (a skill-up without an event yet).
  -- Matters for a target level the window never showed at this skill.
  rank, targetLevel = 240, 45
  byKey("w:S43") -- drawing the window out of combat
  combat = true
  targetLevel = 42
  local primedPct = byKey("w:S43").pct
  combat = false
  local calmPct = byKey("w:S43").pct
  check(calmPct and primedPct == calmPct, ("primed by the window alone (got %s, %s)"):format(primedPct, calmPct))

  -- Primed through the event, as with a hidden window: no Collect before combat.
  targetLevel = 45
  rank = 210
  handler.scripts.OnEvent(handler, "SKILL_LINES_CHANGED")
  combat = true
  targetLevel = 42
  expect("another target level in combat", "25%", nil)
  targetLevel = 41
  expect("skill above the defense: green", "14%", "good")
  rank = 212
  targetLevel = 44
  expect("skill rises in combat", "42%", "bad")
  check(not byKey("w:S43").stale, "calculated live in combat")
  rank = 225 -- never asked before combat
  expect("glancing unknown: no value that looks too good", "...", nil)
  combat = false

  rank = 207
  hasTarget = false
  check(byKey("w_vs_target").label == ns.L.SAME_LEVEL, "without a target: an enemy of your level")
  hasTarget = true
  targetLevel = 45
  UnitIsPlayer = function()
    return true
  end
  expect("no glancing against players", "17%", "bad")
  UnitIsPlayer = function()
    return false
  end

  local U = ns.Util
  local function near(a, b)
    return math.abs(a - b) < 0.001
  end
  local dodge, parry = U.avoidChance(300, 315, 0, true)
  check(near(dodge, 6.5) and near(parry, 16.5), "boss dodge 6.5% / parry 16.5% as in the game's tooltip")
  dodge, parry = U.avoidChance(300, 300, 0)
  check(near(dodge, 5) and near(parry, 5), "same level dodge 5% / parry 5%")
  dodge, parry = U.avoidChance(300, 300, 7)
  check(dodge == 0 and parry == 0, "expertise never below 0")

  -- The five fixes.
  ns.SetAllRows(true)
  check(
    byKey("d_armordr") and byKey("d_armordr").pairLabel == ns.L.ARMOR_DR_SHORT,
    "armor reduction: short label for the combined row (fits the window)"
  )
  gear = { [16] = 7, [17] = 15, [18] = 2 }
  UnitAttackSpeed = function()
    return 2.6, 1.8
  end
  UnitDamage = function()
    return 100, 180, 50, 90
  end
  GetHitModifier = function()
    return 1
  end
  GetOffhandHitModifier = function()
    return 4
  end
  GetRangedHitModifier = function()
    return 3
  end
  GetCombatRatingBonus = function(rating)
    return rating == 6 and 2 or 0.5
  end
  check(byKey("m_hit").value == "3.00%", "hit = rating + modifier")
  check(byKey("m_hit").tip == ns.L.HIT_OFF:format(6), "off hand has its own hit")
  check(byKey("r_hit").value == "3.50%", "ranged hit from the ranged API")
  check(near(U.missChance(300, 315, 0, true), 8), "boss miss 8%")
  check(near(U.missChance(300, 315, 0, true, true), 27), "boss miss dual wield 27%")
  check(near(U.missChance(300, 300, 0, false, true), 24), "same level dual wield 24%")
  check(ns.Skills.SUBCLASS_SKILL[13] == 162, "fist weapons use unarmed")
  local chance, penalty = U.glancing(200, 225)
  check(near(chance, 60) and near(penalty, 47), "glancing from the game's API")

  -- What the test builds saved is dropped on load.
  IsiStatsCharDB.swings = { version = 3, trace = { "x" } }
  handler.scripts.OnEvent(handler, "ADDON_LOADED", "isiStatsForever")
  check(IsiStatsCharDB.swings == nil, "saved swings of the test builds removed")
  check(ns.GetAlertSound(), "switched on after the forced switch-off: stays on across a reload")
  IsiStatsDB.alertSound, IsiStatsDB.alertSoundOff = true, nil -- an install from before 0.15.2
  handler.scripts.OnEvent(handler, "ADDON_LOADED", "isiStatsForever")
  check(
    IsiStatsDB.alertSound == false and IsiStatsDB.alertSoundOff,
    "older install with the sound on: switched off once"
  )
  ns.SetAlertSound(true)

  ns.ResetRows()
  for _, name in ipairs(names) do
    _G[name] = backup[name]
  end
end

-- Gathering tracking warning, through the real event handler.
do
  local backup = { C_SkillInfo = C_SkillInfo, InCombatLockdown = InCombatLockdown, issecretvalue = issecretvalue }
  local after = C_Timer.After
  local herb, mining, herbOn, mineralsOn, otherOn, loaded, secret = false, false, false, false, false, true, false
  local combat = false
  local hidden = {}
  local timers = {}
  local alert = setmetatable({}, { -- what the player sees
    __index = function(_, key)
      local text = ns.UI.GetAlert("tracking")
      if key == "shown" then
        return text ~= nil
      end
      return text
    end,
  })
  C_Timer.After = function(_, fn)
    timers[#timers + 1] = fn
  end
  issecretvalue = function(v)
    return v == hidden
  end
  InCombatLockdown = function()
    return combat
  end
  C_SkillInfo = {
    GetSkillLineInfoByID = function(id)
      if (id == 182 and herb) or (id == 186 and mining) then
        return { name = "P" .. id, rank = 174, maxRank = 225, modifier = 0 }
      end
    end,
  }
  local function list()
    local out = { { name = "Briefkasten" }, { name = "Humanoide", spellID = 5225, active = otherOn } }
    if loaded and herb then
      out[#out + 1] = { name = "Kräutersuche", spellID = 2383, active = herbOn }
    end
    if loaded and mining then
      local active = mineralsOn
      if secret then
        active = hidden
      end
      out[#out + 1] = { name = "Mineraliensuche", spellID = 2580, active = active }
    end
    return out
  end
  C_Minimap = {
    GetNumTrackingTypes = function()
      return #list()
    end,
    GetTrackingInfo = function(index)
      return list()[index]
    end,
  }
  local function fire(event, arg1)
    StubFrames[1].scripts.OnEvent(StubFrames[1], event or "MINIMAP_UPDATE_TRACKING", arg1)
  end
  local function settle()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do
      fn()
    end
  end
  -- Is the text on screen after the event and the delay?
  local function after3s(event)
    fire(event)
    settle()
    return alert.shown
  end
  local function reset()
    herb, mining, herbOn, mineralsOn, otherOn, loaded, secret = false, false, false, false, false, true, false
    combat = false
    after3s()
  end
  local sounds = 0
  SOUNDKIT = { RAID_WARNING = 8959 }
  PlaySound = function()
    sounds = sounds + 1
  end
  ns.ResetRows()
  check(ns.IsRowEnabled("warn_tracking"), "tracking warning on by default")

  reset()
  check(not after3s("PLAYER_ENTERING_WORLD"), "no profession: no warning")

  mining = true
  fire("PLAYER_ENTERING_WORLD")
  check(not alert.shown, "waits before it appears")
  check(sounds == 0, "no sound before it appears")
  settle()
  check(alert.shown, "mining without tracking: warning")
  check(sounds == 0, "no sound when the warning appears (stays on screen silently)")
  check(alert.text == ns.L.WARN_TRACKING_FMT:format("Mineraliensuche"), "warning names the tracking")
  settle()
  check(alert.shown, "stays")
  -- Switching the tracking may only change the tracking cvar (bug 2026-11-29).
  local soundsBefore = sounds
  mineralsOn = true
  fire("CVAR_UPDATE", "minimapTrackedInfov4")
  check(not alert.shown, "tracking switched on (cvar only): warning gone at once")
  settle()
  mineralsOn = false
  fire("CVAR_UPDATE", "someOtherCVar")
  settle()
  check(not alert.shown, "another cvar: no check")
  fire("CVAR_UPDATE", "minimapTrackedInfov4")
  settle()
  check(alert.shown, "tracking switched off (cvar only): warning back")
  sounds = soundsBefore
  check(after3s("LOADING_SCREEN_DISABLED"), "stays after a loading screen")
  combat = true
  check(after3s("SKILL_LINES_CHANGED"), "stays in combat")
  combat = false
  check(after3s("PLAYER_REGEN_ENABLED"), "stays after a fight")
  loaded = false
  check(after3s(), "stays while the list is not loaded")
  loaded, secret = true, true
  check(after3s(), "stays while the state is hidden")
  check(sounds == 0, "no sound while it stays")
  ns.UI.AlertTick()
  check(ns.UI.GetAlert("tracking") ~= nil, "stays on screen (not the 5 s cycle)")
  secret, mineralsOn = false, true
  fire()
  check(not alert.shown, "gone at once when switched on")
  settle()
  check(not alert.shown, "stays gone while on")
  mineralsOn = false
  check(after3s(), "back when switched off")
  check(sounds == 0, "no sound when it appears again")
  herb = true
  check(after3s() and sounds == 0, "only the text changes: no sound")
  -- Dead or a ghost: no text; back once alive (tracking is lost on death).
  local deadBackup = UnitIsDeadOrGhost
  UnitIsDeadOrGhost = function()
    return true
  end
  check(not after3s("PLAYER_DEAD"), "dead: no tracking text")
  UnitIsDeadOrGhost = function()
    return false
  end
  check(after3s("PLAYER_ALIVE"), "alive again without tracking: text back")
  UnitIsDeadOrGhost = deadBackup

  reset()
  check(not alert.shown, "profession unlearned: gone")
  herb = true
  check(after3s() and alert.text:find("Kräutersuche", 1, true), "herbalism: warning")

  reset()
  herb, mining, herbOn = true, true, true
  check(not after3s(), "both learned, herbs on: no warning")
  herbOn, mineralsOn = false, true
  check(not after3s(), "both learned, minerals on: no warning")
  mineralsOn = false
  check(after3s(), "both learned, none on: warning")
  check(alert.text:find("Kräutersuche / Mineraliensuche", 1, true), "both trackings named")

  reset()
  herb, mining, herbOn = true, true, true
  after3s()
  herbOn = false
  fire()
  check(not alert.shown, "switching between both: nothing in between")
  mineralsOn = true
  fire()
  settle()
  check(not alert.shown, "switching between both: no warning")

  reset()
  mining, otherOn = true, true
  check(after3s(), "another tracking does not count")

  reset()
  mining, loaded = true, false
  check(not after3s(), "list not loaded: no guessing")
  loaded, secret = true, true
  check(not after3s(), "secret state: no guessing")

  reset()
  mining = true
  after3s()
  ns.SetRowEnabled("warn_tracking", false)
  check(not alert.shown, "switching the setting off hides at once")
  check(not after3s(), "stays off")
  ns.SetRowEnabled("warn_tracking", true)
  check(alert.shown, "switching the setting on shows at once")
  ns.SetAllRows(false)
  check(not alert.shown, "all off hides it")
  ns.ResetRows()
  check(alert.shown, "class defaults show it again")

  reset()
  for name, value in pairs(backup) do
    _G[name] = value
  end
  C_Timer.After = after
  C_Minimap, SOUNDKIT, PlaySound = nil, nil, nil
end

-- Buff reminder, through the real event handler.
do
  local afterNow = C_Timer.After
  C_Timer.After = function() end -- the warnings have their own test below
  local backup = {
    InCombatLockdown = InCombatLockdown,
    issecretvalue = issecretvalue,
    GetTime = GetTime,
    UnitLevel = UnitLevel,
  }
  local now, combat, restricted, faction, level = 1000, false, false, "Alliance", 46
  UnitLevel = function()
    return level
  end
  local auras, hidden = {}, {}
  GetTime = function()
    return now
  end
  InCombatLockdown = function()
    return combat
  end
  issecretvalue = function(v)
    return v == hidden
  end
  UnitFactionGroup = function()
    return faction
  end
  local names = { [429959] = "Gut erholt", [460939] = "Macht von Stormwind", [12345] = "Dritter Buff" }
  local bags, countBackup = 1, C_Item.GetItemCount -- the sleeping bag
  C_Item.GetItemCount = function(id, ...)
    if id == 211527 then
      return bags
    end
    return countBackup(id, ...)
  end
  C_Spell = {
    GetSpellName = function(id)
      return names[id]
    end,
  }
  C_Secrets = {
    ShouldSpellAuraBeSecret = function()
      return restricted
    end,
  }
  C_UnitAuras = {
    -- Like the client: a hidden aura is simply nil.
    GetPlayerAuraBySpellID = function(id)
      if not restricted then
        return auras[id]
      end
    end,
  }
  ns.ResetRows()

  local function buff(key)
    for _, s in ipairs(ns.Data.Collect()) do
      for _, r in ipairs(s.rows) do
        if r.key == "buff_" .. key then
          return r
        end
      end
    end
  end
  local function fire(event)
    StubFrames[1].scripts.OnEvent(StubFrames[1], event, "player")
  end
  local function expect(message, key, value, color)
    local r = buff(key)
    check(r and r.value == value and r.color == color, message .. (" (got %s)"):format(r and r.value or "no row"))
  end
  local missing = ns.L.BUFF_MISSING

  check(ns.IsRowEnabled("buff_well_rested") and ns.IsRowEnabled("buff_might_stormwind"), "both buffs on by default")
  -- Might of Stormwind only once the character was in Stormwind (user request 2026-12-05).
  local mapID = 1429 -- Elwynn Forest
  C_Map = {
    GetBestMapForUnit = function()
      return mapID
    end,
  }
  IsiStatsCharDB.buffMapsSeen = {}
  ns.Buffs.Init(IsiStatsCharDB)
  fire("ZONE_CHANGED_NEW_AREA")
  check(buff("might_stormwind") == nil and buff("well_rested") ~= nil, "never in Stormwind: no row")
  auras[460939] = { applications = 0, expirationTime = now + 3600 }
  expect("never in Stormwind but the buff is on: row", "might_stormwind", "1h 00min", "good")
  auras[460939] = nil
  check(buff("might_stormwind") == nil, "buff gone, still never there: no row")
  mapID = 1453
  fire("ZONE_CHANGED_NEW_AREA")
  check(IsiStatsCharDB.buffMapsSeen[1453] == true, "Stormwind kept per character")
  mapID = 1429
  fire("ZONE_CHANGED_NEW_AREA")
  ns.Buffs.Init(IsiStatsCharDB) -- a new login keeps it
  check(buff("might_stormwind") ~= nil, "after a visit: row also elsewhere")
  C_Map = nil
  -- Well-Rested only with a sleeping bag (user request 2026-12-05).
  bags = 0
  check(buff("well_rested") == nil, "no sleeping bag: no row")
  auras[429959] = { applications = 1, expirationTime = now + 3600 }
  check(buff("well_rested") ~= nil, "no bag but the buff is on: row")
  auras[429959] = nil
  bags = nil -- the game gives no count: keep the row
  check(buff("well_rested") ~= nil, "unknown count: row kept")
  bags = 1
  local top = ns.Data.Collect()[1]
  check(top.key == "buffs" and #top.rows == 2, "buffs at the very top")
  check(top.rows[1].label == "Gut erholt" and top.rows[2].label == "Macht von Stormwind", "names from the game")
  expect("well rested missing", "well_rested", missing, "bad")
  expect("stormwind missing", "might_stormwind", missing, "bad")

  auras[429959] = { applications = 3, expirationTime = now + 7200 }
  expect("3 stacks, full time", "well_rested", "3/3  2h 00min", "good")
  auras[429959] = { applications = 2, expirationTime = now + 6120 }
  expect("2 stacks", "well_rested", "2/3  1h 42min", "warn")
  auras[429959] = { applications = 0, expirationTime = now + 6120 }
  expect("no count means one stack", "well_rested", "1/3  1h 42min", "warn")
  auras[429959] = { applications = 3, expirationTime = now + 960 }
  expect("16 minutes left", "well_rested", "3/3  0h 16min", "good")
  auras[429959] = { applications = 3, expirationTime = now + 900 }
  expect("last 15 minutes", "well_rested", "3/3  0h 15min", "warn")
  auras[429959] = { applications = 3, expirationTime = now + 20 }
  expect("last minute is not 0m", "well_rested", "3/3  0h 01min", "warn")

  for _, id in ipairs({ 460939, 460940, 1304678 }) do
    auras[id] = { applications = 0, expirationTime = now + 3600 }
    expect("stormwind version " .. id, "might_stormwind", "1h 00min", "good")
    auras[id] = nil
  end
  auras[460939] = { applications = 0, expirationTime = 0 }
  expect("no time limit", "might_stormwind", ns.L.BUFF_ACTIVE, "good")

  -- Combat: hidden must not read as missing.
  auras[429959] = { applications = 3, expirationTime = now + 1500 }
  auras[460939] = nil
  fire("UNIT_AURA") -- read without drawing the window
  combat, restricted = true, true
  now = now + 120
  expect("hidden: last state, time counts on", "well_rested", "3/3  0h 23min", "dim")
  check(buff("well_rested").stale, "hidden: marked as last readable")
  expect("hidden and missing before", "might_stormwind", missing, "dim")
  now = now + 1500
  expect("run out while hidden", "well_rested", missing, "bad")
  combat, restricted = false, false
  auras[429959] = nil
  fire("PLAYER_REGEN_ENABLED")
  expect("readable again", "well_rested", missing, "bad")

  -- Readable in combat: live.
  combat = true
  auras[460939] = { applications = 0, expirationTime = now + 3600 }
  expect("readable in combat: live", "might_stormwind", "1h 00min", "good")
  combat = false
  auras[460939] = nil

  -- No C_Secrets: nothing is called missing during combat.
  local secrets = C_Secrets
  C_Secrets = nil
  auras[429959] = { applications = 3, expirationTime = now + 3600 }
  fire("UNIT_AURA")
  combat = true
  auras[429959] = nil
  expect("no secrecy API in combat: last state", "well_rested", "3/3  1h 00min", "dim")
  combat = false
  C_Secrets = secrets

  -- Switches, faction and a further buff.
  ns.SetRowEnabled("buff_well_rested", false)
  check(buff("well_rested") == nil and buff("might_stormwind") ~= nil, "each buff switchable")
  ns.SetRowEnabled("buff_might_stormwind", false)
  check(ns.Data.Collect()[1].key ~= "buffs", "both off: no section")
  ns.ResetRows()
  faction = "Horde"
  check(buff("might_stormwind") == nil and buff("well_rested") ~= nil, "stormwind only for the Alliance")
  faction = "Alliance"

  level = 59
  check(buff("well_rested") ~= nil, "well rested still shown at 59")
  level = 60
  check(buff("well_rested") == nil, "well rested gone at 60")
  check(buff("might_stormwind") ~= nil, "world buff stays at 60")
  check(ns.IsRowEnabled("buff_well_rested"), "level 60 does not change the saved switch")
  level = 46

  local list = ns.Buffs.LIST
  list[#list + 1] = { key = "third", spells = { 12345 } }
  ns.ResetRows()
  local option
  for _, row in ipairs(ns.Data.GetCatalog()[1].rows) do
    if row.id == "buff_third" then
      option = row
    end
  end
  check(option and option.label == "Dritter Buff", "new entry: option by itself")
  check(ns.IsRowEnabled("buff_third"), "new entry: on by default")
  expect("new entry: row by itself", "third", missing, "bad")
  table.remove(list)
  list[#list + 1] = { key = "unread", spells = { 23456 } }
  combat, restricted = true, true
  ns.ResetRows() -- already draws the window
  expect("never read and hidden: no guessing", "unread", "...", "dim")
  combat, restricted = false, false
  table.remove(list)
  ns.ResetRows()

  for name, value in pairs(backup) do
    _G[name] = value
  end
  GetTime = backup.GetTime
  C_Spell, C_Secrets, C_UnitAuras, UnitFactionGroup = nil, nil, nil, nil
  C_Timer.After = afterNow
end

-- Buff warnings: a clock and the timers run by hand.
do
  local backup = { InCombatLockdown = InCombatLockdown, UnitLevel = UnitLevel }
  local getTime, afterNow = GetTime, C_Timer.After
  local now, level, faction, restricted = 50000, 46, "Alliance", false
  local auras, timers, sounds = {}, {}, 0
  GetTime = function()
    return now
  end
  C_Timer.After = function(delay, fn)
    timers[#timers + 1] = { at = now + delay, fn = fn }
  end
  local function advance(seconds)
    local finish, steps = now + seconds, 0
    while true do
      local first
      for i, timer in ipairs(timers) do
        if timer.at <= finish and (not first or timer.at < timers[first].at) then
          first = i
        end
      end
      if not first then
        break
      end
      steps = steps + 1
      assert(steps < 2000, "timers never come to rest")
      local timer = table.remove(timers, first)
      now = math.max(now, timer.at)
      timer.fn()
    end
    now = finish
  end
  InCombatLockdown = function()
    return restricted
  end
  UnitLevel = function()
    return level
  end
  UnitFactionGroup = function()
    return faction
  end
  local names = { [429959] = "Gut erholt", [460939] = "Macht von Stormwind" }
  local countBackup = C_Item.GetItemCount
  C_Item.GetItemCount = function(id, ...)
    return id == 211527 and 1 or countBackup(id, ...)
  end
  C_Spell = {
    GetSpellName = function(id)
      return names[id]
    end,
  }
  C_Secrets = {
    ShouldSpellAuraBeSecret = function()
      return restricted
    end,
  }
  C_UnitAuras = {
    GetPlayerAuraBySpellID = function(id)
      if not restricted then
        return auras[id]
      end
    end,
  }
  SOUNDKIT = { RAID_WARNING = 8959 }
  PlaySound = function()
    sounds = sounds + 1
  end
  local function fire(event)
    StubFrames[1].scripts.OnEvent(StubFrames[1], event, "player")
  end
  local function rested(seconds)
    auras[429959] = seconds and { applications = 3, expirationTime = now + seconds } or nil
    fire("UNIT_AURA")
  end
  local function worldBuff(seconds)
    auras[460939] = seconds and { applications = 0, expirationTime = now + seconds } or nil
    fire("UNIT_AURA")
  end
  local function restedText()
    return ns.UI.GetAlert("buff_well_rested")
  end
  local function worldText()
    return ns.UI.GetAlert("buff_might_stormwind")
  end
  local missingText = ns.L.BUFF_MISSING_ALERT_FMT:format("Gut erholt")
  local soonRested = ns.L.BUFF_SOON_ALERT_FMT:format("Gut erholt", 15)
  local soonWorld = ns.L.BUFF_SOON_ALERT_FMT:format("Macht von Stormwind", 5)

  -- Login: the auras come a moment late.
  ns.ResetRows()
  fire("PLAYER_ENTERING_WORLD")
  advance(1)
  rested(7200)
  advance(10)
  check(restedText() == nil and sounds == 0, "auras late at login: no false alarm")
  check(ns.IsRowEnabled("buff_well_rested_alert"), "well rested warning on by default")
  check(ns.IsRowEnabled("buff_might_stormwind_alert"), "world buff warning on by default")

  -- 15 minutes before the end: once, 10 seconds.
  rested(920)
  advance(19)
  check(restedText() == nil, "nothing before the last 15 minutes")
  advance(2)
  check(restedText() == soonRested and sounds == 1, "15 minutes left: message with sound")
  fire("UNIT_AURA")
  advance(7)
  check(restedText() == soonRested and sounds == 1, "message stays a few seconds")
  advance(4)
  check(restedText() == nil, "message gone after 10 seconds")
  fire("UNIT_AURA")
  advance(120)
  fire("UNIT_AURA")
  check(restedText() == nil and sounds == 1, "message only once")
  local held = auras[429959]
  auras[429959] = nil
  fire("UNIT_AURA")
  advance(1)
  auras[429959] = held
  fire("UNIT_AURA")
  advance(1)
  check(restedText() == nil and sounds == 1, "a short gap: no second message")

  -- Reload: the saved flag holds, also with the auras empty for a moment.
  local saved = auras[429959]
  check(IsiStatsCharDB.buffNoticed.well_rested == true, "message saved per character")
  fire("LOADING_SCREEN_ENABLED")
  auras[429959] = nil
  fire("UNIT_AURA")
  advance(30)
  check(restedText() == nil, "no warning during a loading screen")
  fire("LOADING_SCREEN_DISABLED")
  advance(1)
  auras[429959] = saved
  fire("UNIT_AURA")
  advance(10)
  check(restedText() == nil and sounds == 1, "no second message after a loading screen")

  -- Run out: the text stays.
  advance(760)
  check(restedText() == missingText and sounds == 2, "run out: lasting text with sound")
  advance(1800)
  fire("UNIT_AURA")
  check(restedText() == missingText and sounds == 2, "stays, no repeated sound")
  restricted = true
  fire("UNIT_AURA")
  advance(60)
  check(restedText() == missingText, "stays while the game hides the buff")
  restricted = false
  rested(7200)
  check(restedText() == nil, "gone at once with the buff")
  check(IsiStatsCharDB.buffNoticed.well_rested == nil, "a new buff can warn again")

  rested(nil)
  advance(1)
  check(restedText() == nil, "a short gap is no alarm")
  rested(7200)
  advance(5)
  check(restedText() == nil and sounds == 2, "renewed within the gap: nothing")

  rested(905)
  advance(7)
  check(restedText() == soonRested and sounds == 3, "next run: message again")
  rested(7200)
  check(restedText() == nil, "renewed: message gone at once")

  -- Hidden in combat: the clock still runs.
  rested(905)
  restricted = true
  fire("UNIT_AURA")
  advance(7)
  check(restedText() == soonRested and sounds == 4, "15 minutes also while hidden")
  advance(910)
  check(restedText() == missingText and sounds == 5, "run out also while hidden")
  restricted = false
  rested(7200)
  restricted = true
  fire("UNIT_AURA")
  advance(30)
  check(restedText() == nil, "hidden is not missing")
  restricted = false

  -- World buff: one message, no text when it is missing.
  worldBuff(3600)
  advance(3290)
  check(worldText() == nil, "world buff: nothing before 5 minutes")
  advance(11)
  check(worldText() == soonWorld and sounds == 6, "world buff: message at 5 minutes")
  advance(11)
  check(worldText() == nil, "world buff message gone after 10 seconds")
  advance(320)
  worldBuff(nil)
  advance(30)
  check(worldText() == nil and sounds == 6, "world buff missing: no text")

  -- Switches, level, faction.
  rested(nil)
  advance(4)
  check(restedText() == missingText and sounds == 7, "missing: text after the delay")
  ns.SetRowEnabled("buff_well_rested", false)
  check(restedText() == missingText, "row and warning switch separately")
  ns.SetRowEnabled("buff_well_rested_alert", false)
  check(restedText() == nil, "warning off: gone at once")
  ns.ResetRows()
  advance(4)
  check(restedText() == missingText, "warning on again")
  level = 60
  fire("PLAYER_LEVEL_UP")
  advance(5)
  check(restedText() == nil, "no well rested warning at 60")
  faction = "Horde"
  worldBuff(200)
  advance(5)
  check(worldText() == nil, "no stormwind warning for the Horde")

  ns.SetAllRows(false)
  check(restedText() == nil and worldText() == nil, "all off hides the warnings")
  for name, value in pairs(backup) do
    _G[name] = value
  end
  GetTime, C_Timer.After = getTime, afterNow
  C_Spell, C_Secrets, C_UnitAuras, UnitFactionGroup, SOUNDKIT, PlaySound = nil, nil, nil, nil, nil, nil
  ns.ResetRows()
end

-- Language follows the client: German strings only on a deDE client.
if clientLocale == "deDE" then
  check(ns.L.MELEE == "Nahkampf", "deDE client shows German")
else
  check(ns.L.MELEE == "Melee", clientLocale .. " client shows English")
  -- UTF-8 umlauts/eszett all start with byte 195 (0xC3); English text has none.
  for key, value in pairs(ns.L) do
    for i = 1, #value do
      if value:byte(i) == 195 then
        check(false, "non-ASCII (German) text in English locale: " .. key)
        break
      end
    end
  end
end

-- Combat visibility: fired through the real event handler.
local ev = StubFrames[1]
local frame = ns.UI.GetFrame()
local combat = false
InCombatLockdown = function()
  return combat
end
SlashCmdList.ISISTATS("free")
ns.Show()
ns.SetCombatMode("hide")
-- InCombatLockdown() is still false while PLAYER_REGEN_DISABLED runs.
ev.scripts.OnEvent(ev, "PLAYER_REGEN_DISABLED")
combat = true
check(not frame:IsShown(), "hide in combat: hidden when combat starts")
combat = false
ev.scripts.OnEvent(ev, "PLAYER_REGEN_ENABLED")
check(frame:IsShown(), "hide in combat: back after combat")
ns.SetCombatMode("only")
check(not frame:IsShown(), "only in combat: hidden out of combat")
ev.scripts.OnEvent(ev, "PLAYER_REGEN_DISABLED")
combat = true
check(frame:IsShown(), "only in combat: shown when combat starts")
combat = false
ev.scripts.OnEvent(ev, "PLAYER_REGEN_ENABLED")
check(not frame:IsShown(), "only in combat: hidden after combat")
ns.SetCombatMode("always")
check(IsiStatsDB.combatMode == "always", "combat mode back to always")

-- Combat banner: big fading text on combat start and end.
check(IsiStatsDB.combatBanner == true, "combat banner on by default")
check(IsiStatsDB.buffsStay == true, "missing class buffs stay on screen by default")
ev.scripts.OnEvent(ev, "PLAYER_REGEN_DISABLED")
check(ns.UI.GetCombatBanner() == ns.L.COMBAT_START, "combat start shown")
local _, bannerFrame = ns.UI.GetCombatBanner()
do -- the text climbs: higher after every frame
  local setPoint, ys = bannerFrame.text.SetPoint, {}
  bannerFrame.text.SetPoint = function(self, a, b, c, x, y)
    ys[#ys + 1] = y
    return setPoint(self, a, b, c, x, y)
  end
  bannerFrame.scripts.OnUpdate(bannerFrame, 0.1)
  bannerFrame.scripts.OnUpdate(bannerFrame, 0.9)
  check(#ys == 2 and ys[1] < ys[2] and ys[2] - ys[1] > 40, "combat banner rises clearly")
  bannerFrame.text.SetPoint = setPoint
end
check(ns.UI.GetCombatBanner() == ns.L.COMBAT_START, "combat start still up after 1 s")
ev.scripts.OnEvent(ev, "PLAYER_REGEN_ENABLED")
check(ns.UI.GetCombatBanner() == ns.L.COMBAT_END, "combat end replaces it")
bannerFrame.scripts.OnUpdate(bannerFrame, 1.5)
check(ns.UI.GetCombatBanner() == ns.L.COMBAT_END, "combat end fading out")
bannerFrame.scripts.OnUpdate(bannerFrame, 1)
check(ns.UI.GetCombatBanner() == nil, "combat end gone after fading out")
ns.SetCombatBanner(false)
ev.scripts.OnEvent(ev, "PLAYER_REGEN_DISABLED")
check(ns.UI.GetCombatBanner() == nil, "combat banner switchable")
ev.scripts.OnEvent(ev, "PLAYER_REGEN_ENABLED")
ns.SetCombatBanner(true)

-- Flight times: click on a flight point, taxi start, landing.
do
  local now, taxi = 1000, false
  local backup = { n = 6, GetTime, GetTaxiMapID, C_TaxiMap, UnitOnTaxi, UnitFactionGroup, print }
  local printed = {}
  -- Shipped times: only for a route never flown here, an own measurement wins.
  local shipped = ns.FlightSeeds
  check(type(shipped) == "table" and next(shipped) ~= nil, "flight times shipped")
  ns.FlightSeeds = { Alliance = { [3242] = { [52] = 90, [559] = 37 } } }
  UnitFactionGroup = function()
    return "Alliance"
  end
  check(ns.Flights.Get(3242, 559) == 37, "shipped flight time for a route never flown")
  check(ns.Flights.Get(52, 3242) == nil, "no shipped time: unknown")
  IsiStatsDB.flights.Alliance = { [3242] = { [559] = 40 } }
  check(ns.Flights.Get(3242, 559) == 40, "own flight time before the shipped one")
  UnitFactionGroup = function()
    return "Horde"
  end
  check(ns.Flights.Get(3242, 52) == nil, "shipped times per faction")
  IsiStatsDB.flights.Alliance = nil
  ns.FlightSeeds = {} -- the flights below start unknown
  GetTime = function()
    return now
  end
  GetTaxiMapID = function()
    return 1415
  end
  C_TaxiMap = {
    GetAllTaxiNodes = function()
      return {
        { nodeID = 3242, slotIndex = 1, name = "Besudeltes Vorgebirge", state = 0 },
        { nodeID = 52, slotIndex = 2, name = "Hafen", state = 1 },
      }
    end,
  }
  UnitOnTaxi = function()
    return taxi
  end
  UnitFactionGroup = function()
    return "Alliance"
  end
  print = function(msg)
    printed[#printed + 1] = msg
  end
  Enum = Enum or {}
  Enum.FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 }
  local function fly(seconds)
    ev.scripts.OnEvent(ev, "TAXIMAP_OPENED")
    ns.Flights.OnTakeTaxi(2)
    now = now + 1
    taxi = true
    ev.scripts.OnEvent(ev, "PLAYER_CONTROL_LOST")
    now = now + seconds
    taxi = false
    ev.scripts.OnEvent(ev, "PLAYER_CONTROL_GAINED")
  end
  check(IsiStatsDB.flightTimes == true and IsiStatsDB.flightBar == true, "flight times and bar on by default")
  ev.scripts.OnEvent(ev, "TAXIMAP_OPENED")
  ns.Flights.OnTakeTaxi(2)
  taxi = true
  ev.scripts.OnEvent(ev, "PLAYER_CONTROL_LOST")
  local shown, _, unknownBar, mode = ns.UI.GetFlightBar()
  check(shown and mode == "unknown", "unknown flight time: bar counting up")
  check(unknownBar.text == string.format(ns.L.FLIGHT_BAR_DEST_FMT, "Hafen"), "bar: the destination only")
  check(
    unknownBar.route == string.format(ns.L.FLIGHT_ROUTE_FMT, "Besudeltes Vorgebirge", "Hafen"),
    "bar tooltip: the whole route"
  )
  local timeSets, setTime = 0, unknownBar.time.SetText
  unknownBar.time.SetText = function(self, text)
    timeSets = timeSets + 1
    setTime(self, text)
  end
  now = now + 0.1
  unknownBar.scripts.OnUpdate(unknownBar, 0.1)
  now = now + 0.1
  unknownBar.scripts.OnUpdate(unknownBar, 0.1)
  check(timeSets == 0, "bar: no new time text within the same second")
  now = now + 1
  unknownBar.scripts.OnUpdate(unknownBar, 1)
  check(timeSets == 1, "bar: new time text when the second changes")
  unknownBar.time.SetText = setTime
  ns.UI.ShowFlightBar("A", 60, now, "known")
  unknownBar.time.text = "stale"
  ns.UI.ShowFlightBar("B", 60, now, "known")
  check(unknownBar.time.text == "1:00", "bar: a new flight sets its time text at once")
  ns.UI.HideFlightBar()
  ns.SetFlightBarUnknown(false)
  check(not ns.UI.GetFlightBar(), "unknown flight time: bar switchable")
  ns.SetFlightBarUnknown(true)
  ns.Flights.Abort()
  taxi = false
  fly(75)
  check(ns.Flights.Get(3242, 52) == 75, "flight time saved")
  check(IsiStatsDB.flightNames[52] == "Hafen", "flight point name saved")
  check(printed[#printed]:find("1:15", 1, true), "saved time printed")
  ev.scripts.OnEvent(ev, "TAXIMAP_OPENED")
  ns.Flights.OnTakeTaxi(2)
  taxi = true
  ev.scripts.OnEvent(ev, "PLAYER_CONTROL_LOST")
  local barShown, _, bar = ns.UI.GetFlightBar()
  check(barShown, "known flight time: bar during the flight")
  now = now + 30
  bar.scripts.OnUpdate(bar)
  local _, share = ns.UI.GetFlightBar()
  check(share and math.abs(share - 0.4) < 0.001, "bar fills with the time passed")
  ns.Flights.Abort()
  check(not ns.UI.GetFlightBar(), "bar gone when the flight ends early")
  taxi = false
  fly(80)
  check(not ns.UI.GetFlightBar(), "bar gone after landing")
  check(printed[#printed - 1]:find("1:15", 1, true), "known time shown at departure")
  check(ns.Flights.Get(3242, 52) == 80, "last flight counts")
  check(ns.UI.GetFlightBar() == false, "no bar on the ground")

  -- UnitOnTaxi turns true only after PLAYER_CONTROL_LOST: take-off and landing polled
  ev.scripts.OnEvent(ev, "TAXIMAP_OPENED")
  local before = #printed
  ns.Flights.OnTakeTaxi(2)
  ns.Flights.OnTakeTaxi(2) -- the click hook and the TakeTaxiNode hook: one click
  check(#printed == before + 1, "one click reported twice: one message")
  ev.scripts.OnEvent(ev, "PLAYER_CONTROL_LOST")
  check(not ns.UI.GetFlightBar(), "not on the taxi yet: no bar")
  now = now + 1
  taxi = true
  ns.Flights.Poll()
  check(ns.UI.GetFlightBar(), "take-off seen by polling")
  now = now + 60
  taxi = false
  ns.Flights.Poll()
  check(not ns.UI.GetFlightBar() and ns.Flights.Get(3242, 52) == 60, "landing seen by polling")
  ns.Flights.OnTakeTaxi(2)
  now = now + 11
  ns.Flights.Poll()
  taxi = true
  ns.Flights.Poll()
  check(not ns.UI.GetFlightBar(), "no take-off within 10 s: click forgotten")
  taxi = false
  IsiStatsDB.flights.Alliance[3242][52] = 80

  -- landing announced LANDING_LEAD seconds before a known arrival
  local landingTimers = {}
  local timerAfter = C_Timer.After
  C_Timer.After = function(delay, fn)
    landingTimers[#landingTimers + 1] = { delay = delay, fn = fn }
  end
  ev.scripts.OnEvent(ev, "TAXIMAP_OPENED")
  ns.Flights.OnTakeTaxi(2)
  taxi = true
  ev.scripts.OnEvent(ev, "PLAYER_CONTROL_LOST")
  local landing = landingTimers[#landingTimers]
  check(landing and landing.delay == 75, "landing timer 5 s before arrival")
  landing.fn()
  check(ns.UI.GetCombatBanner() == ns.L.FLIGHT_LANDING, "landing shown in the middle")
  ns.Flights.Abort()
  taxi = false
  C_Timer.After = timerAfter
  check(IsiStatsDB.lastFlightMaster and IsiStatsDB.lastFlightMaster.from == 3242, "last flight master kept")

  -- a route over hops: 3242 -> 52 -> 7, only 52 -> 7 measured on its own
  IsiStatsDB.flights.Alliance[52] = { [7] = 40 }
  local nodes = C_TaxiMap.GetAllTaxiNodes
  C_TaxiMap.GetAllTaxiNodes = function()
    local list = nodes()
    list[#list + 1] = { nodeID = 7, slotIndex = 3, name = "Weit weg", state = 1 }
    return list
  end
  GetNumRoutes = function(slot)
    return slot == 3 and 2 or 1
  end
  TaxiGetNodeSlot = function(_, hop)
    return hop == 2 and 2 or nil
  end
  check(ns.Flights.Estimate(
    3,
    (function()
      ev.scripts.OnEvent(ev, "TAXIMAP_OPENED")
      local bySlot = {}
      for _, n in ipairs(C_TaxiMap.GetAllTaxiNodes()) do
        bySlot[n.slotIndex] = { id = n.nodeID, name = n.name }
      end
      return bySlot
    end)(),
    { id = 3242 }
  ) == 120, "estimate = sum of the saved hops")
  ns.Flights.OnTakeTaxi(3)
  taxi = true
  ev.scripts.OnEvent(ev, "PLAYER_CONTROL_LOST")
  local _, _, _, estMode = ns.UI.GetFlightBar()
  check(estMode == "estimate", "estimated time: bar with ~")
  C_SummonInfo.ConfirmSummon()
  check(not ns.UI.GetFlightBar(), "summon ends the flight")
  taxi = false
  ev.scripts.OnEvent(ev, "PLAYER_CONTROL_GAINED")
  check(ns.Flights.Get(3242, 7) == nil, "summoned away: nothing saved")

  -- tooltip on the flight map
  local tipLines = {}
  GameTooltip = {
    AddLine = function(_, text)
      tipLines[#tipLines + 1] = text
    end,
    Show = function() end,
  }
  local pin = {
    taxiNodeData = { slotIndex = 2 },
    HookScript = function(self, script, fn)
      self[script] = fn
    end,
  }
  local pool = {
    EnumerateActive = function()
      local done = false
      return function()
        if done then
          return nil
        end
        done = true
        return pin
      end
    end,
  }
  FlightMapFrame = { pinPools = { FlightMap_FlightPointPinTemplate = pool } }
  ev.scripts.OnEvent(ev, "TAXIMAP_OPENED")
  pin.OnEnter(pin)
  check(tipLines[1] and tipLines[1]:find("1:20", 1, true), "flight map tooltip: saved time")
  pin.taxiNodeData.slotIndex = 3
  pin.OnEnter(pin)
  check(tipLines[2] and tipLines[2]:find("~2:00", 1, true), "flight map tooltip: estimate")
  pin.taxiNodeData.slotIndex = 2
  pin.OnClick(pin, "LeftButton")
  now = now + 1
  taxi = true
  ns.Flights.Poll()
  check(ns.UI.GetFlightBar(), "click on a flight map pin starts the measurement")
  ns.Flights.Abort()
  taxi = false
  FlightMapFrame, GameTooltip, GetNumRoutes, TaxiGetNodeSlot = nil, nil, nil, nil
  C_TaxiMap.GetAllTaxiNodes = nodes
  IsiStatsDB.flights.Alliance[52] = nil
  ev.scripts.OnEvent(ev, "TAXIMAP_OPENED")
  ns.Flights.OnTakeTaxi(2)
  taxi = true
  ev.scripts.OnEvent(ev, "PLAYER_CONTROL_LOST")
  ns.Flights.Abort()
  now = now + 30
  taxi = false
  ev.scripts.OnEvent(ev, "PLAYER_CONTROL_GAINED")
  check(ns.Flights.Get(3242, 52) == 80, "early landing not saved")
  ns.SetFlightTimes(false)
  fly(90)
  check(ns.Flights.Get(3242, 52) == 80, "flight times switchable")
  ns.SetFlightTimes(true)
  SlashCmdList.ISISTATS("reset")
  check(ns.Flights.Get(3242, 52) == 80, "flight times survive a settings reset")
  IsiStatsDB.lastFlightMaster = { faction = "Alliance", from = 3242, targets = { 52, 99 } }
  IsiStatsDB.flightNames[99] = "Neu"
  SlashCmdList.ISISTATS("flights")
  check(printed[#printed - 2]:find("1:20", 1, true), "flights command lists the time")
  local stats = IsiStatsDB.flightStats
  check(
    stats.count
      and stats.count >= 3
      and printed[#printed - 1]
        == string.format(
          "|cff1e90ffisiStatsForever|r: " .. ns.L.FLIGHT_STATS_FMT,
          stats.count,
          ns.LevelTime.Format(stats.seconds)
        ),
    "flights command: number of flights and the time flown"
  )
  check(printed[#printed]:find("Neu", 1, true) and not printed[#printed]:find("Hafen", 1, true), "never flown listed")
  SlashCmdList.ISISTATS("flights clear")
  check(ns.Flights.Count() == 0, "flights clear")

  -- Frequent Flier (user request 2026-12-08): times with the perk kept apart,
  -- the other state's time converted by 20 % and marked.
  local perk = false
  IsPlayerSpell = function(id)
    return perk and id == 1225490
  end
  local function near(a, b)
    return type(a) == "number" and math.abs(a - b) < 0.01
  end
  ns.FlightSeeds = { Alliance = { [3242] = { [52] = 120 } } }
  local t, conv = ns.Flights.Get(3242, 52)
  check(t == 120 and conv == false, "perk: without it the shipped time")
  perk = true
  t, conv = ns.Flights.Get(3242, 52)
  check(near(t, 100) and conv == true, "perk: a time flown without it, 20 % faster and marked")
  -- IsPlayerSpell is a deprecation shim and can be missing.
  do
    local shim, book = IsPlayerSpell, C_SpellBook
    IsPlayerSpell = nil
    C_SpellBook = { IsSpellKnown = shim }
    check(ns.Flights.HasPerk(), "perk: found through C_SpellBook without IsPlayerSpell")
    IsPlayerSpell, C_SpellBook = shim, book
  end
  fly(90)
  check(
    IsiStatsDB.flightsPerk.Alliance[3242][52] == 90
      and not (IsiStatsDB.flights.Alliance and IsiStatsDB.flights.Alliance[3242]),
    "perk: flown with it, kept apart"
  )
  check(printed[#printed]:find(ns.L.FLIGHT_PERK_TAG, 1, true), "perk: the saved message says so")
  SlashCmdList.ISISTATS("reset") -- audit 2026-12-17: the perk times were lost
  check(IsiStatsDB.flightsPerk.Alliance[3242][52] == 90, "perk: times flown with it survive a settings reset")
  t, conv = ns.Flights.Get(3242, 52)
  check(t == 90 and conv == false, "perk: own time with it first")
  perk = false
  t, conv = ns.Flights.Get(3242, 52)
  check(near(t, 108) and conv == true, "perk: own time with it before the shipped one, slower and marked")
  ns.FlightSeeds = {}
  t, conv = ns.Flights.Get(3242, 52)
  check(near(t, 108) and conv == true, "perk: only a time with it - slower and marked")
  SlashCmdList.ISISTATS("flights")
  local listed = false
  for _, line in ipairs(printed) do
    listed = listed or (line:find("1:30", 1, true) and line:find(ns.L.FLIGHT_PERK_TAG, 1, true)) and true
  end
  check(listed, "perk: /isistats flights marks the time")
  SlashCmdList.ISISTATS("flights clear")

  -- Stops on the way (user request 2026-12-08): a mark on the bar, the stop in the tooltip.
  IsiStatsDB.flights.Alliance = { [3242] = { [52] = 30 }, [52] = { [7] = 40 } }
  C_TaxiMap.GetAllTaxiNodes = function()
    local list = nodes()
    list[#list + 1] = { nodeID = 7, slotIndex = 3, name = "Weit weg, Zone", state = 1 }
    return list
  end
  GetNumRoutes = function(slot)
    return slot == 3 and 2 or 1
  end
  TaxiGetNodeSlot = function(_, hop)
    return hop == 2 and 2 or nil
  end
  ev.scripts.OnEvent(ev, "TAXIMAP_OPENED")
  ns.Flights.OnTakeTaxi(3)
  now = now + 1
  taxi = true
  ev.scripts.OnEvent(ev, "PLAYER_CONTROL_LOST")
  local takeOffAt = now
  local _, _, stopBar, stopMode = ns.UI.GetFlightBar()
  check(
    stopMode == "estimate" and stopBar.stops and stopBar.stops[1].name == "Hafen" and stopBar.stops[1].at == 30,
    "stops: the stop with its time"
  )
  check(stopBar.tickCount == 1, "stops: one mark on the bar")

  -- A /reload on the way (user request 2026-12-08): the flight goes on and is measured whole.
  now = now + 20
  ev.scripts.OnEvent(ev, "PLAYER_LEAVING_WORLD")
  check(
    not ns.UI.GetFlightBar() and IsiStatsDB.activeFlight and IsiStatsDB.activeFlight.to == 7,
    "reload: the running flight kept"
  )
  now = now + 2
  ev.scripts.OnEvent(ev, "PLAYER_ENTERING_WORLD")
  local resumed, _, resumedBar = ns.UI.GetFlightBar()
  check(resumed and resumedBar.start == takeOffAt and IsiStatsDB.activeFlight == nil, "reload: taken up again")
  check(resumedBar.tickCount == 1, "reload: the stop mark is back")
  check(resumedBar.ticks[1].passed == false, "stops: a stop ahead is marked as ahead")
  now = now + 10
  resumedBar.scripts.OnUpdate(resumedBar, 0)
  check(resumedBar.ticks[1].passed == true, "stops: a reached stop turns to passed")
  now = now - 10
  now = now + 48
  taxi = false
  ev.scripts.OnEvent(ev, "PLAYER_CONTROL_GAINED")
  check(IsiStatsDB.flights.Alliance[3242][7] == 70, "reload: the whole flight measured")
  ev.scripts.OnEvent(ev, "TAXIMAP_OPENED")
  ns.Flights.OnTakeTaxi(3)
  now = now + 1
  taxi = true
  ev.scripts.OnEvent(ev, "PLAYER_CONTROL_LOST")
  ev.scripts.OnEvent(ev, "PLAYER_LEAVING_WORLD")
  taxi = false
  ev.scripts.OnEvent(ev, "PLAYER_ENTERING_WORLD")
  check(not ns.UI.GetFlightBar() and IsiStatsDB.activeFlight == nil, "reload: off the taxi afterwards - dropped")
  IsPlayerSpell, GetNumRoutes, TaxiGetNodeSlot = nil, nil, nil
  C_TaxiMap.GetAllTaxiNodes = nodes
  SlashCmdList.ISISTATS("flights clear")
  GetTime, GetTaxiMapID, C_TaxiMap, UnitOnTaxi, UnitFactionGroup, print = (table.unpack or unpack)(backup, 1, backup.n)
  ns.FlightSeeds = shipped
end

-- Session values and kills to the next level.
do
  local now, copper = 5000, 10000
  local backup = { n = 2, GetTime, GetMoney }
  GetTime = function()
    return now
  end
  GetMoney = function()
    return copper
  end
  ns.Session.Reset()
  for i = 1, 4 do
    now = now + 10
    ev.scripts.OnEvent(ev, "CHAT_MSG_COMBAT_XP_GAIN")
    ns.Session.OnXPGain(i % 2 == 0 and 100 or 50) -- the kill message first, then the gain
  end
  now = now + 10
  ns.Session.OnXPGain(300) -- quest XP: no kill message
  local kills, average = ns.Session.KillsToLevel(750)
  check(kills == 10 and average == 75, "kills to level from the kills' XP only")
  now = now + 10
  ns.Session.OnXPGain(100)
  ev.scripts.OnEvent(ev, "CHAT_MSG_COMBAT_XP_GAIN") -- the gain first, then the message
  local _, average2 = ns.Session.KillsToLevel(750)
  check(average2 == 80, "kill message after its XP gain")
  copper = 7500
  local v = ns.Session.Values()
  check(v.xp == 700 and v.kills == 5 and v.gold == -2500, "session XP, kills and gold")
  check(v.killXP == 400, "session XP from kills, quest XP apart")
  ev.scripts.OnEvent(ev, "PLAYER_DEAD")
  check(ns.Session.Values().deaths == 1, "session deaths")
  check(ns.Session.FormatMoney(-2500) == "-25|cffc7c7cfs|r 0|cffeda55fc|r", "gold text")
  ev.scripts.OnEvent(ev, "PLAYER_ENTERING_WORLD", false, true)
  check(ns.Session.Values().kills == 5, "session kept across /reload")
  -- A real /reload: the saved variables come back as a copy and Session.lua
  -- starts fresh (no memory of this run).
  do
    local function copy(t)
      if type(t) ~= "table" then
        return t
      end
      local out = {}
      for k, v in pairs(t) do
        out[k] = copy(v)
      end
      return out
    end
    local fresh = setmetatable({}, { __index = ns })
    assert(loadfile("Session.lua"))("isiStatsForever", fresh)
    fresh.Session.Init({ session = copy(IsiStatsCharDB.session) })
    local _, kept = fresh.Session.KillsToLevel(750)
    check(kept == 80, "kills to level: the kills' XP kept across /reload")
    check(fresh.Session.Values().gold == -2500, "session gold kept across /reload")
    local old = { session = { start = 1, money = 5, xp = 0, kills = 0, killXP = 0, deaths = 0, repairs = 0 } }
    fresh.Session.Init(old)
    check(type(old.session.killGains) == "table", "session from an older version: kills list added")
    old.session.money = nil
    copper = 9000
    fresh.Session.OnEvent("PLAYER_MONEY")
    check(old.session.money == 9000, "start gold taken at the next money change when unknown")
    copper = 7500
  end
  ev.scripts.OnEvent(ev, "PLAYER_ENTERING_WORLD", true, false)
  check(ns.Session.Values().kills == 0, "session new on login")

  -- gold per hour from 10 minutes on
  check(ns.Session.GoldPerHour({ seconds = 300, gold = 1000 }) == nil, "gold per hour: not before 10 minutes")
  check(ns.Session.GoldPerHour({ seconds = 1800, gold = 5000 }) == 10000, "gold per hour")

  -- weapon skill-ups: time to the maximum at their pace
  local rank = 50
  local skillInfo = C_SkillInfo
  C_SkillInfo = {
    GetSkillLineInfoByID = function(id)
      if id == ns.Skills.SKILL.BOWS then
        return { name = "Bogen", rank = rank, maxRank = 150, modifier = 0 }
      end
    end,
  }
  ns.Session.OnSkillsChanged()
  for _ = 1, 3 do
    now = now + 60
    rank = rank + 1
    ev.scripts.OnEvent(ev, "SKILL_LINES_CHANGED")
  end
  check(ns.Session.SkillEta(ns.Skills.SKILL.BOWS, rank, 150) == 97 * 60, "skill time to the maximum")
  do -- a /reload keeps the pace (saved with the session)
    local fresh = setmetatable({}, { __index = ns })
    assert(loadfile("Session.lua"))("isiStatsForever", fresh)
    fresh.Session.Init(IsiStatsCharDB)
    check(fresh.Session.SkillEta(ns.Skills.SKILL.BOWS, rank, 150) == 97 * 60, "skill pace kept across /reload")
  end
  now = now + 3600
  rank = rank + 1
  ns.Session.OnSkillsChanged()
  check(ns.Session.SkillEta(ns.Skills.SKILL.BOWS, rank, 150) == 96 * 480 / 4, "a long break counts as 5 minutes")
  C_SkillInfo = skillInfo

  -- time per level, kept on the level-up
  ns.LevelTime.OnTimePlayed(0, 100)
  ns.LevelTime.OnLevelUp(13)
  check(IsiStatsCharDB.levelTimes[12] == 100, "level time kept on the level-up")
  SlashCmdList.ISISTATS("levels")

  -- repair costs and automatic repair at a vendor
  local repaired, lines = 0, {}
  local saved = { n = 4, CanMerchantRepair, GetRepairAllCost, RepairAllItems, print }
  print = function(msg)
    lines[#lines + 1] = msg
  end
  CanMerchantRepair = function()
    return true
  end
  local repairCostNow = 12345
  GetRepairAllCost = function()
    return repairCostNow, true
  end
  RepairAllItems = function()
    repaired = repaired + 1
  end
  ev.scripts.OnEvent(ev, "MERCHANT_SHOW")
  check(
    repaired == 0 and lines[#lines] and lines[#lines]:find("1|cffffd700g|r 23|cffc7c7cfs|r 45", 1, true),
    "repair costs in the chat"
  )
  local repairsBefore = ns.Session.Values().repairs
  repairCostNow = 0
  ev.scripts.OnEvent(ev, "UPDATE_INVENTORY_DURABILITY")
  ev.scripts.OnEvent(ev, "MERCHANT_CLOSED")
  check(ns.Session.Values().repairs == repairsBefore + 12345, "repairs at the vendor counted")
  repairCostNow = 12345

  -- level-up: what the level gave, from the event
  local statNames = { SPELL_STAT1_NAME, SPELL_STAT3_NAME, SPELL_STAT5_NAME }
  SPELL_STAT1_NAME, SPELL_STAT3_NAME, SPELL_STAT5_NAME = "Stärke", "Ausdauer", "Willenskraft"
  ev.scripts.OnEvent(ev, "PLAYER_LEVEL_UP", 14, 18, 0, 1, 0, 3, 0, 2, 0, 1)
  local gains = "+3 Stärke, +2 Ausdauer, +1 Willenskraft, +18 " .. ns.L.HEALTH
  local found = false
  for _, line in ipairs(lines) do
    if line == "|cff1e90ffisiStatsForever|r: " .. string.format(ns.L.LEVEL_GAINS_FMT, 14, gains) then
      found = true
    end
  end
  check(found, "level-up gains in the chat")
  SPELL_STAT1_NAME, SPELL_STAT3_NAME, SPELL_STAT5_NAME = statNames[1], statNames[2], statNames[3]
  ns.SetAutoRepair(true)
  copper = 20000
  ev.scripts.OnEvent(ev, "MERCHANT_SHOW")
  check(repaired == 1, "automatic repair")
  copper = 100
  ev.scripts.OnEvent(ev, "MERCHANT_SHOW")
  check(repaired == 1, "automatic repair: not without the gold")
  ns.SetAutoRepair(false)
  CanMerchantRepair, GetRepairAllCost, RepairAllItems, print = (table.unpack or unpack)(saved, 1, saved.n)

  -- hearthstone: cooldown and place
  local hearthBackup = { n = 3, C_Item, C_Container, GetBindLocation }
  C_Item = {
    GetItemCount = function(id)
      return id == 6948 and 1 or 0
    end,
  }
  C_Container = {
    GetItemCooldown = function()
      return now - 600, 3600, 1
    end,
  }
  GetBindLocation = function()
    return "Goldhain"
  end
  ns.SetRowEnabled("hearth", true)
  local hearth = findRow(ns.Data.Collect(), ns.L.HEARTH)
  check(hearth and hearth.value == "50m" and hearth.tip:find("Goldhain", 1, true), "hearthstone cooldown and place")
  C_Container = {
    GetItemCooldown = function()
      return 0, 0, 1
    end,
  }
  hearth = findRow(ns.Data.Collect(), ns.L.HEARTH)
  check(hearth and hearth.value == ns.L.HEARTH_READY, "hearthstone ready")
  C_Item = {
    GetItemCount = function()
      return 0
    end,
  }
  check(not findRow(ns.Data.Collect(), ns.L.HEARTH), "no hearthstone: no row")
  ns.SetRowEnabled("hearth", false)

  -- durability of the gear: the whole share, the weakest in the tooltip
  local durability = GetInventoryItemDurability
  GetInventoryItemDurability = function(slot)
    if slot == 1 then
      return 50, 100
    elseif slot == 5 then
      return 20, 100
    end
  end
  ns.SetRowEnabled("gear_durability", true)
  local dur = findRow(ns.Data.Collect(), ns.L.GEAR_DURABILITY)
  check(dur and dur.value == "35%" and dur.color == "bad", "durability: share of all, colour of the weakest")
  check(dur and dur.tip:find("20%", 1, true), "durability tooltip: the weakest item")
  ns.SetRowEnabled("gear_durability", false)
  GetInventoryItemDurability = durability
  C_Item, C_Container, GetBindLocation = (table.unpack or unpack)(hearthBackup, 1, hearthBackup.n)
  SlashCmdList.ISISTATS("session reset")
  GetTime, GetMoney = (table.unpack or unpack)(backup, 1, backup.n)
end

-- Item levels: tooltip line, character slots, bag slots, average row.
do
  local backup = { C_Item, C_Container, GetInventoryItemLink, GetAverageItemLevel, ITEM_LEVEL, n = 5 }
  local LINK = { chest = "|Hitem:10|h[Brust]|h", ring = "|Hitem:11|h[Ring]|h", potion = "|Hitem:12|h[Trank]|h" }
  local ITEMS = { -- link -> class, equip slot, level, name
    [LINK.chest] = { 4, "INVTYPE_CHEST", 45, "Brust" },
    [LINK.ring] = { 4, "INVTYPE_FINGER", 30, "Ring" },
    [LINK.potion] = { 0, "", 20, "Trank" },
  }
  C_Item = {
    GetItemInfoInstant = function(link)
      local i = ITEMS[link]
      if i then
        return 1, "", "", i[2], 0, i[1], 0
      end
    end,
    GetDetailedItemLevelInfo = function(link)
      return ITEMS[link] and ITEMS[link][3]
    end,
    GetItemInfo = function(link)
      local i = ITEMS[link]
      if i then
        return i[4], link, 3, i[3]
      end
    end,
  }
  ITEM_LEVEL = "Gegenstandsstufe %d"
  check(ns.ItemLevel.Of(LINK.chest) == 45, "item level of a gear link")
  check(ns.ItemLevel.Of(LINK.potion) == nil, "no item level for a potion")
  local asked = 0
  local detailed = C_Item.GetDetailedItemLevelInfo
  C_Item.GetDetailedItemLevelInfo = function(link)
    asked = asked + 1
    return detailed(link)
  end
  ns.ItemLevel.Of(LINK.chest)
  ns.ItemLevel.Of(LINK.chest)
  check(asked == 0, "item level kept per link")
  local lateLink, loaded = "|Hitem:13|h[Helm]|h", false
  ITEMS[lateLink] = { 4, "INVTYPE_HEAD", 50, "Helm" }
  local itemInfo = C_Item.GetItemInfo
  C_Item.GetItemInfo = function(link)
    if link == lateLink and not loaded then
      return nil -- the client has not loaded it yet
    end
    return itemInfo(link)
  end
  local counted = C_Item.GetDetailedItemLevelInfo
  C_Item.GetDetailedItemLevelInfo = function(link)
    if link == lateLink and not loaded then
      return nil
    end
    return counted(link)
  end
  ns.ItemLevel.Of(lateLink)
  loaded = true
  check(ns.ItemLevel.Of(lateLink) == 50, "item not loaded yet: asked again later")
  C_Item.GetDetailedItemLevelInfo, C_Item.GetItemInfo = detailed, itemInfo

  -- tooltip: one line, not twice, not when switched off
  local function tooltip(link)
    local tt = { lines = {} }
    tt.GetItem = function()
      return "x", link
    end
    tt.AddLine = function(self, text)
      self.lines[#self.lines + 1] = text
    end
    return tt
  end
  local tt = tooltip(LINK.chest)
  ns.ItemLevel.OnTooltip(tt, { lines = { { leftText = "Brust" } } })
  check(tt.lines[1] == "Gegenstandsstufe 45", "tooltip: item level line")
  tt = tooltip(LINK.chest)
  ns.ItemLevel.OnTooltip(tt, { lines = { { leftText = "Brust" }, { leftText = "Gegenstandsstufe 45" } } })
  check(#tt.lines == 0, "tooltip: no second line when the game shows it")
  tt = tooltip(LINK.potion)
  ns.ItemLevel.OnTooltip(tt, { lines = {} })
  check(#tt.lines == 0, "tooltip: nothing for a potion")
  ns.ItemLevel.Set("ilvlTooltip", false)
  tt = tooltip(LINK.chest)
  ns.ItemLevel.OnTooltip(tt, { lines = {} })
  check(#tt.lines == 0, "tooltip: option off")
  ns.ItemLevel.Set("ilvlTooltip", true)

  -- character window: the number on the slot, gone when switched off
  local equipped = { [5] = LINK.chest, [11] = LINK.ring }
  GetInventoryItemLink = function(_, slot)
    return equipped[slot]
  end
  PaperDollItemSlotButton_Update = function() end
  local chestSlot = CreateFrame("Button", "CharacterChestSlot")
  chestSlot.GetID = function()
    return 5
  end
  ns.ItemLevel.Setup()
  PaperDollItemSlotButton_Update(chestSlot)
  local mark = chestSlot.isiItemLevel
  check(mark and mark.shown and mark.text == 45, "character slot: item level shown")
  ns.ItemLevel.Set("ilvlCharacter", false)
  check(mark ~= nil and not mark.shown, "character slot: hidden with the option off")
  ns.ItemLevel.Set("ilvlCharacter", true)

  -- bags: the hooked UpdateItems of a bag frame
  local bagButton = CreateFrame("Button")
  bagButton.GetBagID = function()
    return 0
  end
  bagButton.GetID = function()
    return 1
  end
  local bagFrame = CreateFrame("Frame", "ContainerFrameCombinedBags")
  bagFrame.UpdateItems = function() end
  bagFrame.EnumerateValidItems = function()
    return ipairs({ bagButton })
  end
  C_Container = {
    GetContainerItemInfo = function(bag, slot)
      return bag == 0 and slot == 1 and { hyperlink = LINK.ring } or nil
    end,
  }
  ns.ItemLevel.Setup()
  bagFrame:UpdateItems()
  local bagMark = bagButton.isiItemLevel
  check(bagMark and bagMark.shown and bagMark.text == 30, "bag slot: item level shown")
  bagFrame:Show()
  ns.ItemLevel.Set("ilvlBags", false)
  check(not bagButton.isiItemLevel.shown, "bag slot: hidden with the option off")
  ns.ItemLevel.Set("ilvlBags", true)

  -- average row: the game's value, the lowest item in the tooltip
  GetAverageItemLevel = function()
    return 40.6, 37.5, 40
  end
  ns.SetRowEnabled("gear_ilvl", true)
  local row = findRow(ns.Data.Collect(), ns.L.GEAR_ILVL)
  check(row and row.value == "37", "item level row: equipped average")
  check(row and row.tip == string.format(ns.L.GEAR_ILVL_TIP_FMT, "Ring", 30), "item level row: lowest item")
  ns.SetRowEnabled("gear_ilvl", false)
  _G.CharacterChestSlot, _G.ContainerFrameCombinedBags, PaperDollItemSlotButton_Update = nil, nil, nil
  C_Item, C_Container, GetInventoryItemLink, GetAverageItemLevel, ITEM_LEVEL = (table.unpack or unpack)(
    backup,
    1,
    backup.n
  )
end

-- Ammo room: "-N" on a quiver / pouch in the bag bar, hidden when full or off.
do
  local backup = { C_Item, C_Container, GetInventoryItemID, PaperDollItemSlotButton_Update, n = 4 }
  local bags = { [20] = 2101, [21] = 4500 } -- inventory slot -> bag item (quiver, normal bag)
  local CLASS = { [2101] = 11, [4500] = 1, [2512] = 6 }
  local freeNormal = 3
  local contents = { -- bag 1 = the quiver: 6 slots, one full stack, one of 76, four empty
    [1] = { { itemID = 2512, stackCount = 200 }, { itemID = 2512, stackCount = 76 } },
    [2] = {},
  }
  GetInventoryItemID = function(_, slot)
    return bags[slot]
  end
  C_Item = {
    GetItemInfoInstant = function(id)
      return id, "", "", "", 0, CLASS[id], 0
    end,
    GetItemMaxStackSizeByID = function(id)
      return id == 2512 and 200 or 1
    end,
  }
  C_Container = {
    GetContainerNumSlots = function(bag)
      return bag == 1 and 6 or 4
    end,
    GetContainerItemInfo = function(bag, slot)
      return contents[bag] and contents[bag][slot]
    end,
    GetContainerNumFreeSlots = function(bag)
      return bag == 2 and freeNormal or 7, 0
    end,
  }
  PaperDollItemSlotButton_Update = function() end
  local backpack = CreateFrame("Button", "MainMenuBarBackpackButton")
  backpack.GetID = function()
    return 0
  end
  local quiver = CreateFrame("Button", "CharacterBag0Slot")
  quiver.GetID = function()
    return 20
  end
  quiver.GetBagID = function()
    return 1
  end
  local normal = CreateFrame("Button", "CharacterBag1Slot")
  normal.GetID = function()
    return 21
  end
  normal.GetBagID = function()
    return 2
  end
  ns.Ammo.Setup()
  local mark = quiver.isiAmmoRoom
  check(mark and mark.shown and mark.text == "-924", "ammo room: 124 + 4 empty stacks on the quiver")
  check(normal.isiAmmoRoom == nil, "ammo room: nothing on a normal bag")
  -- Free slots (2026-12-14): normal bags and the backpack, red at 0.
  check(normal.isiBagFree and normal.isiBagFree.shown and normal.isiBagFree.text == "3", "bag free: 3 on a normal bag")
  check(quiver.isiBagFree == nil, "bag free: not on the quiver")
  check(backpack.isiBagFree and backpack.isiBagFree.text == "7", "bag free: backpack shows its own free slots")
  check(backpack.isiAmmoRoom == nil, "bag free: backpack is no quiver (ammo slot ID 0)")
  freeNormal = 0
  PaperDollItemSlotButton_Update(normal)
  check(normal.isiBagFree.text == "0", "bag free: full bag shows 0")
  ns.Ammo.Set(false, "bagFree")
  check(not normal.isiBagFree.shown and not backpack.isiBagFree.shown, "bag free: hidden with the option off")
  check(quiver.isiAmmoRoom.shown, "bag free: the ammo room has its own switch")
  ns.Ammo.Set(true, "bagFree")
  check(normal.isiBagFree.shown, "bag free: back with the option on")
  check(ns.Ammo.Room(1) == 924, "ammo room: Ammo.Room counts the bag")
  contents[1][2].stackCount = 100
  PaperDollItemSlotButton_Update(quiver)
  check(mark.text == "-900", "ammo room: updated through the bag button update")
  for slot = 1, 6 do
    contents[1][slot] = { itemID = 2512, stackCount = 200 }
  end
  PaperDollItemSlotButton_Update(quiver)
  check(not mark.shown, "ammo room: hidden when the quiver is full")
  contents[1] = {}
  ns.Ammo.Set(false)
  check(not mark.shown, "ammo room: hidden with the option off")
  ns.Ammo.Set(true)
  check(mark.shown and mark.text == "-1200", "ammo room: empty quiver = 6 stacks of 200")
  _G.CharacterBag0Slot, _G.CharacterBag1Slot, _G.MainMenuBarBackpackButton = nil, nil, nil
  C_Item, C_Container, GetInventoryItemID, PaperDollItemSlotButton_Update = (table.unpack or unpack)(
    backup,
    1,
    backup.n
  )
end

-- /isistats perf: CPU share as Blizzard's addon list computes it, and memory.
do
  local backup = { C_AddOnProfiler, GetAddOnMemoryUsage, UpdateAddOnMemoryUsage, print, n = 4 }
  local lines = {}
  print = function(msg)
    lines[#lines + 1] = msg
  end
  local values = { [1] = { 10, 2, 0.5 }, [0] = { 10, 5, 0.01 }, [4] = { 50, 20, 5 } }
  C_AddOnProfiler = {
    IsEnabled = function()
      return true
    end,
    GetApplicationMetric = function(metric)
      return values[metric][1]
    end,
    GetOverallMetric = function(metric)
      return values[metric][2]
    end,
    GetAddOnMetric = function(name, metric)
      return name == "isiStatsForever" and values[metric][3] or 0
    end,
  }
  GetAddOnMemoryUsage = function()
    return 412.4
  end
  UpdateAddOnMemoryUsage = function() end
  SlashCmdList.ISISTATS("perf")
  local prefix = "|cff1e90ffisiStatsForever|r: "
  -- recent: 0.5 / (10 - 2 + 0.5) = 5.9 %, of all addons 0.5 / 2 = 25 %
  -- session: 0.01 / 5.01 = 0.2 %, of all addons 0.01 / 5 = 0.2 %; peak: 5 / 35 = 14 %
  check(lines[1] == prefix .. string.format(ns.L.PERF_CPU_FMT, "6%", "0.2%", "14%"), "perf: CPU share of the game")
  check(lines[2] == prefix .. string.format(ns.L.PERF_ADDONS_FMT, "25%", "0.2%"), "perf: share of all addons")
  check(lines[3] == prefix .. string.format(ns.L.PERF_MEMORY_FMT, 412.4), "perf: memory")
  C_AddOnProfiler.IsEnabled = function()
    return false
  end
  lines = {}
  SlashCmdList.ISISTATS("perf")
  check(lines[1] == prefix .. ns.L.PERF_OFF, "perf: profiler off")
  C_AddOnProfiler, GetAddOnMemoryUsage, UpdateAddOnMemoryUsage, print = (table.unpack or unpack)(backup, 1, backup.n)
end

-- Several UNIT_AURA in one frame: one buff and warning check at the next frame.
do
  local after, queued, warned, update = C_Timer.After, {}, 0, ns.Warnings.Update
  C_Timer.After = function(delay, fn)
    if delay == 0 then
      queued[#queued + 1] = fn
    end
  end
  ns.Warnings.Update = function(...)
    warned = warned + 1
    return update(...)
  end
  for _ = 1, 3 do
    StubOnEventUnflushed(StubFrames[1], "UNIT_AURA", "player") -- no flush
  end
  check(warned == 0 and #queued == 1, "UNIT_AURA: checks wait for the next frame, once")
  queued[1]()
  check(warned == 1, "UNIT_AURA: one check for the whole frame")
  C_Timer.After, ns.Warnings.Update = after, update
end

-- Refresh pace: changes are gathered, less often in a fight.
do
  local after, delays = C_Timer.After, {}
  C_Timer.After = function(delay, fn)
    delays[#delays + 1] = delay
    fn()
  end
  ns.Show()
  ns.SetInFight(false)
  ns.RequestRefresh()
  ns.SetInFight(true)
  ns.RequestRefresh()
  ns.SetInFight(false)
  check(delays[1] == 0.15 and delays[2] == 0.5, "refresh gathered, slower in a fight")
  C_Timer.After = after
end

-- Debug output is kept for reading from the SavedVariables file.
SlashCmdList.ISISTATS("debug")
check(type(IsiStatsDB.lastDebug) == "table" and #IsiStatsDB.lastDebug.lines > 3, "debug dump saved")

-- New layout (0.15.0): section order, defense with the defense skill and the
-- resistances, XP rate and hearthstone with the session, key value tiles.
do
  local saved = { UnitResistance, UnitXP, UnitXPMax, C_Item, C_Container }
  UnitResistance = function()
    return 0, 10
  end
  UnitXP = function()
    return 500
  end
  UnitXPMax = function()
    return 2000
  end
  C_Item = {
    GetItemCount = function()
      return 1
    end,
  }
  C_Container = {
    GetItemCooldown = function()
      return 0, 0
    end,
  }
  ns.ResetRows()
  ns.SetRowEnabled("res3", true)
  ns.SetRowEnabled("xp_rate", true)
  ns.SetRowEnabled("hearth", true)
  ns.SetRowEnabled("gear_durability", true)
  local order, byKey = {}, {}
  for _, s in ipairs(ns.Data.Collect()) do
    order[#order + 1] = s.key
    byKey[s.key] = s
  end
  local pos = {}
  for i, key in ipairs(order) do
    pos[key] = i
  end
  local want = { "base", "melee", "skills", "defense" }
  for i = 2, #want do
    check(
      pos[want[i - 1]] and pos[want[i]] and pos[want[i - 1]] < pos[want[i]],
      "order: " .. want[i - 1] .. " before " .. want[i]
    )
  end
  check(byKey.resist == nil and byKey.travel == nil, "no own resistance or travel section")
  local function keysOf(section)
    local keys = {}
    for _, r in ipairs(section and section.rows or {}) do
      if r.key then
        keys[r.key] = r
      end
    end
    return keys
  end
  local defense, skills, session = keysOf(byKey.defense), keysOf(byKey.skills), keysOf(byKey.session)
  check(byKey.defense and byKey.defense.rows[1].key == "d_def", "defense skill first in the defense section")
  check(not skills.d_def, "defense skill no longer with the weapons")
  check(defense.res3 ~= nil, "resistances in the defense section")
  check(session.hearth ~= nil, "hearthstone with the session")
  check(session.xp_rate ~= nil and not keysOf(byKey.xp).xp_rate, "XP per hour with the session")
  -- m_dps is off as a row but a warrior tile: collected, marked tile only.
  local melee = keysOf(byKey.melee)
  check(melee.m_dps and melee.m_dps.tileOnly, "tile value collected as tile only")
  check(melee.m_ap and not melee.m_ap.tileOnly, "row that is on is a normal row")
  ns.SetLayout("tiles", false)
  check(not keysOf(ns.Data.Collect()[pos.melee]).m_dps, "tiles off: no tile-only rows")
  -- Every layout switch draws without an error, on and off.
  ns.Show()
  for _, key in ipairs({ "tiles", "combineRows", "spacious", "classAccent", "modernFont" }) do
    ns.SetLayout(key, false)
    check(ns.GetLayout(key) == false, "layout off: " .. key)
    ns.SetLayout(key, true)
    check(ns.GetLayout(key) == true, "layout on: " .. key)
  end
  ns.SetLayout("spacious", false)
  ns.SetShowHeaders(true)
  ns.ToggleSection("defense")
  check(IsiStatsDB.collapsed.defense == true, "section collapses")
  ns.ToggleSection("defense")
  ns.ResetRows()
  UnitResistance, UnitXP, UnitXPMax, C_Item, C_Container = saved[1], saved[2], saved[3], saved[4], saved[5]
end

-- Level 60: no XP rows, gear, resistances and the miss chance vs. a boss
-- on by default; the defense tooltip adds the raid boss.
do
  local saved = { IsPlayerAtEffectiveMaxLevel, UnitResistance, UnitXP, UnitXPMax }
  UnitXP = function()
    return 500
  end
  UnitXPMax = function()
    return 2000
  end
  UnitResistance = function()
    return 0, 10
  end
  IsPlayerAtEffectiveMaxLevel = function()
    return false
  end
  ns.ResetRows()
  check(not ns.IsRowEnabled("gear_ilvl") and not ns.IsRowEnabled("res2"), "below 60: gear and resistances off")
  check(not ns.IsRowEnabled("m_exp"), "below 60: expertise off")
  IsPlayerAtEffectiveMaxLevel = function()
    return true
  end
  ns.ResetRows()
  for _, id in ipairs({ "gear_durability", "gear_ilvl", "res2", "res6", "m_miss", "m_exp" }) do
    check(ns.IsRowEnabled(id), "level 60 default on: " .. id)
  end
  ns.SetRowEnabled("session_xp", true)
  ns.SetRowEnabled("session_kills", true)
  ns.SetRowEnabled("xp_rate", true)
  ns.SetRowEnabled("d_missed", true)
  local keys, byKey = {}, {}
  for _, s in ipairs(ns.Data.Collect()) do
    byKey[s.key] = s
    for _, r in ipairs(s.rows) do
      if r.key then
        keys[r.key] = r
      end
    end
  end
  check(
    byKey.xp and #byKey.xp.rows == 1 and keys.xp_quests_gold and not keys.xp_next and not keys.xp_rate,
    "level 60: no XP rows, only the quest gold"
  )
  check(not keys.session_xp and not keys.session_kills, "level 60: no session XP or XP kills")
  check(
    keys.d_missed and keys.d_missed.tip and keys.d_missed.tip:find("315", 1, true),
    "level 60: raid boss in the defense tooltip"
  )
  IsPlayerAtEffectiveMaxLevel, UnitResistance, UnitXP, UnitXPMax = saved[1], saved[2], saved[3], saved[4]
  ns.ResetRows()
end

-- Lock
SlashCmdList.ISISTATS("lock")
check(IsiStatsDB.locked == true and ns.IsLocked(), "lock")
SlashCmdList.ISISTATS("unlock")
check(IsiStatsDB.locked == false, "unlock")

-- Window height at the grip (user request 2026-11-28): drag = height, Shift + drag = scale.
do
  local win = ns.UI.GetFrame()
  local grip = win.grip
  local savedCursor, savedShift = GetCursorPosition, IsShiftKeyDown
  local cx, cy = 400, 500
  GetCursorPosition = function()
    return cx, cy
  end
  IsShiftKeyDown = function()
    return false
  end
  local function drag(toY)
    cy = 500
    grip.scripts.OnMouseDown(grip, "LeftButton")
    cy = toY
    if grip.scripts.OnUpdate then
      grip.scripts.OnUpdate(grip)
    end
    grip.scripts.OnMouseUp(grip)
  end
  ns.ApplyPosition()
  ns.Refresh()
  local shown, full, maxScroll = ns.UI.GetHeightState()
  check(full > 200 and shown == full and maxScroll == 0, "height: fits the content by default")
  local eff = win:GetEffectiveScale()
  -- Up by (full - 150) on screen: 150 high, the rest scrolls.
  drag(500 + (full - 150) * eff)
  shown, full, maxScroll = ns.UI.GetHeightState()
  check(shown == 150 and maxScroll == full - 150 and IsiStatsDB.height == 150, "height: dragged to 150, saved")
  ns.UI.ScrollBy(30)
  check(select(4, ns.UI.GetHeightState()) == 30, "height: scrolls")
  win.scripts.OnMouseWheel(win, -1)
  check(select(4, ns.UI.GetHeightState()) == 30 + 3 * 15, "height: mouse wheel down scrolls one step")
  ns.UI.ScrollBy(100000)
  check(select(4, ns.UI.GetHeightState()) == maxScroll, "height: no scrolling past the end")
  ns.UI.ScrollBy(-100000)
  check(select(4, ns.UI.GetHeightState()) == 0, "height: no scrolling past the top")
  ns.Refresh()
  check(ns.UI.GetHeightState() == 150, "height: kept on refresh")
  ns.UI.SetUserHeight(nil)
  ns.ApplyPosition()
  check(ns.UI.GetHeightState() == 150, "height: back from the saved variables")
  drag(500 + 5000)
  check(ns.UI.GetHeightState() == math.min(full, 22 + 60 + 16), "height: never below the minimum")
  drag(500 - 5000)
  shown, full, maxScroll = ns.UI.GetHeightState()
  check(
    shown == full and maxScroll == 0 and IsiStatsDB.height == 0,
    "height: dragged to the end fits the content again"
  )
  IsiStatsDB.locked = true
  drag(500 + 100)
  check(IsiStatsDB.height == 0 and ns.UI.GetHeightState() == full, "height: locked window keeps its height")
  IsiStatsDB.locked = false
  IsShiftKeyDown = function()
    return true
  end
  local scale = IsiStatsDB.scale
  cx = 400
  grip.scripts.OnMouseDown(grip, "LeftButton")
  cx = 400 + 270 * 1.5 -- left edge at 100 in the stub: 1.5 * 270 + 300 wide
  grip.scripts.OnUpdate(grip)
  grip.scripts.OnMouseUp(grip)
  check(IsiStatsDB.scale ~= scale and IsiStatsDB.height == 0, "Shift + drag scales, height untouched")
  IsiStatsDB.scale = scale
  ns.ApplyPosition()
  GetCursorPosition, IsShiftKeyDown = savedCursor, savedShift
end

-- Battle Shout at the pull: the hidden attack power from before the fight gets the shout added.
do
  local saved = { InCombatLockdown, C_UnitAuras, C_Secrets, UnitLevel, issecretvalue }
  local combat, aura, auraSecret = false, nil, false
  local hiddenValue = {}
  InCombatLockdown = function()
    return combat
  end
  issecretvalue = function(v)
    return v == hiddenValue
  end
  UnitLevel = function()
    return 40
  end
  C_UnitAuras = {
    GetPlayerAuraBySpellID = function(id)
      return id == 11550 and aura or nil
    end,
  }
  C_Secrets = {
    ShouldSpellAuraBeSecret = function()
      return auraSecret
    end,
  }
  IsiStatsCharDB.shoutAP = nil
  local calc = { minD = 100, maxD = 150, speedMain = 2, percent = 1 }
  local function sections(ap)
    return {
      {
        key = "melee",
        rows = {
          { key = "m_ap", label = "AP", value = ap },
          { key = "m_dmg", label = "D", value = "100 - 150", calc = calc },
          { key = "m_dps", label = "DPS", value = "62.5", calc = calc },
        },
      },
    }
  end
  local function rowOf(out, key)
    for _, s in ipairs(out) do
      for _, r in ipairs(s.rows) do
        if r.key == key then
          return r
        end
      end
    end
  end
  local function apRow(out)
    for _, s in ipairs(out) do
      for _, r in ipairs(s.rows) do
        if r.key == "m_ap" then
          return r
        end
      end
    end
  end
  local apply = ns.Data.ApplyCombatCache
  apply(sections("800")) -- out of combat, no shout
  combat = true
  aura = { points = { 140 } }
  local row = apRow(apply({ { key = "melee", rows = {} } }))
  check(
    row.stale and row.value == "940",
    "shout at the pull: added to the hidden attack power (" .. tostring(row.value) .. ")"
  )
  check(row.tip:find("+140", 1, true), "shout: tooltip says what was added")
  check(IsiStatsCharDB.shoutAP[11550].ap == 140, "shout value remembered per rank")
  local out = apply({ { key = "melee", rows = {} } })
  check(rowOf(out, "m_dmg").value == "120 - 170", "shout: damage +AP/14 per second of weapon speed")
  check(rowOf(out, "m_dps").value == "72.5", "shout: DPS +AP/14 (" .. tostring(rowOf(out, "m_dps").value) .. ")")
  combat = false
  calc.minOff, calc.maxOff, calc.speedOff = 50, 70, 1.5
  aura = nil
  apply(sections("800"))
  combat = true
  aura = { points = { 140 } }
  out = apply({ { key = "melee", rows = {} } })
  check(rowOf(out, "m_dmg").value == "120 - 170 / 57 - 77", "shout: off hand gets half")
  check(rowOf(out, "m_dps").tip:find(ns.L.STALE_TIP, 1, true) == 1, "damage not live: DPS keeps the general note")
  check(
    rowOf(out, "m_dps").value == "117.5",
    "shout: DPS of both hands (" .. tostring(rowOf(out, "m_dps").value) .. ")"
  )
  aura = { points = { hiddenValue } }
  row = apRow(apply({ { key = "melee", rows = {} } }))
  check(row.value == "940", "hidden points: remembered value of the rank")
  aura = nil
  row = apRow(apply({ { key = "melee", rows = {} } }))
  check(row.value == "800", "no shout: plain value from before the fight")
  auraSecret = true
  row = apRow(apply({ { key = "melee", rows = {} } }))
  check(row.value == "800", "hidden aura: no guessing")
  auraSecret = false
  combat = false
  aura = { points = { 140 } }
  apply(sections("940")) -- shout already on before the fight
  combat = true
  row = apRow(apply({ { key = "melee", rows = {} } }))
  check(row.value == "940", "shout from before the fight: not added twice")
  aura = nil
  row = apRow(apply({ { key = "melee", rows = {} } }))
  check(row.value == "800", "shout runs out in the fight: taken off")
  combat = false
  apply(sections("800"))
  InCombatLockdown, C_UnitAuras, C_Secrets, UnitLevel, issecretvalue = (table.unpack or unpack)(saved, 1, 5)
  IsiStatsCharDB.shoutAP = nil
end

-- In combat: damage, speed and attack power live from the game (secret, formatted), DPS from before.
do
  local names = {
    "InCombatLockdown",
    "issecretvalue",
    "UnitAttackPower",
    "UnitRangedAttackPower",
    "PlayerEffectiveAttackPower",
    "UnitDamage",
    "UnitAttackSpeed",
    "UnitRangedDamage",
    "GetInventoryItemID",
    "C_Item",
  }
  local backup = {}
  for _, name in ipairs(names) do
    backup[name] = _G[name]
  end
  local combat, effMain = false, 1100
  local secret = {}
  for _, v in ipairs({ 951, 251, -3, 1337, 777, 111, 222, 55, 66, 2.25, 1.5, 2.75, 91, 133 }) do
    secret[v] = true
  end
  InCombatLockdown = function()
    return combat
  end
  issecretvalue = function(v)
    return combat and type(v) == "number" and secret[v] == true
  end
  UnitAttackPower = function()
    if combat then
      return 951, 251, -3
    end
    return 900, 200, 0
  end
  UnitRangedAttackPower = function()
    if combat then
      return 951, 251, -3
    end
    return 600, 100, 0
  end
  PlayerEffectiveAttackPower = function()
    if combat then
      return 1337, 1337, 777, 951, 951
    end
    return effMain, effMain, 700, 900, 600
  end
  UnitDamage = function()
    if combat then
      return 111, 222, 55, 66
    end
    return 100, 180, 50, 90
  end
  UnitAttackSpeed = function()
    if combat then
      return 2.25, 1.5
    end
    return 2.6, 1.8
  end
  UnitRangedDamage = function()
    if combat then
      return 2.75, 91, 133
    end
    return 3, 80, 120
  end
  GetInventoryItemID = function(_, slot)
    return (slot == 16 or slot == 17 or slot == 18) and slot or nil
  end
  C_Item = {
    GetItemInfoInstant = function(slot)
      return slot, nil, nil, nil, nil, 2, slot == 18 and 2 or 7
    end,
  }
  for _, id in ipairs({ "m_ap", "m_dmg", "m_speed", "m_dps", "r_ap", "r_dmg", "r_speed" }) do
    ns.SetRowEnabled(id, true)
  end
  local function rows()
    local t = {}
    for _, sec in ipairs(ns.Data.Collect()) do
      for _, r in ipairs(sec.rows) do
        if r.key and not t[r.key] then
          t[r.key] = r
        end
      end
    end
    return t
  end
  local r = rows()
  check(r.m_ap.value == "1100" and r.r_ap.value == "700", "out of combat: attack power as before")
  combat = true
  r = rows()
  check(
    r.m_ap.value == "1337" and not r.m_ap.stale,
    "combat: melee attack power live (" .. tostring(r.m_ap.value) .. ")"
  )
  check(r.r_ap.value == "777" and not r.r_ap.stale, "combat: ranged attack power live")
  check(
    r.m_dmg.value == "111 - 222 |cff70829e/|r 55 - 66" and not r.m_dmg.stale,
    "combat: damage of both hands live (" .. tostring(r.m_dmg.value) .. ")"
  )
  check(r.m_speed.value == "2.25 |cff70829e/|r 1.50" and not r.m_speed.stale, "combat: speed of both hands live")
  check(r.r_dmg.value == "91 - 133" and r.r_speed.value == "2.75", "combat: ranged damage and speed live")
  check(
    r.m_dps.stale and r.m_dps.value == "92.7",
    "combat: DPS stays the value from before (" .. tostring(r.m_dps.value) .. ")"
  )
  check(r.m_dps.tip:find(ns.L.STALE_DPS_TIP, 1, true) == 1, "combat: DPS tooltip says damage and speed are live")
  check(not r.m_dps.tip:find(ns.L.STALE_TIP, 1, true), "combat: DPS tooltip without the general note")
  check(r.m_dps.tip:find(ns.L.DESC_M_DPS, 1, true), "combat: DPS tooltip keeps its description")
  combat, effMain = false, 1500
  rows()
  combat = true
  r = rows()
  check(r.m_ap.stale and r.m_ap.value == "1100", "effective attack power didn't match: value from before the fight")
  combat = false
  for _, name in ipairs(names) do
    _G[name] = backup[name]
  end
  ns.ResetRows()
  ns.Data.Collect()
end

-- Fight DPS: the player's own entry of Blizzard's damage meter, live in combat.
do
  local names = { "InCombatLockdown", "issecretvalue", "C_DamageMeter" }
  local backup = {}
  for _, name in ipairs(names) do
    backup[name] = _G[name]
  end
  local enumBackup = { Enum.DamageMeterSessionType, Enum.DamageMeterType }
  local function row()
    for _, sec in ipairs(ns.Data.Collect()) do
      for _, r in ipairs(sec.rows) do
        if r.key == "fight_dps" then
          return r
        end
      end
    end
  end
  C_DamageMeter = nil
  check(row() == nil, "fight DPS: no meter API, no row")
  Enum.DamageMeterSessionType = { Overall = 0, Current = 1 }
  Enum.DamageMeterType = { DamageDone = 0, Dps = 1 }
  local combat, sources, asked = false, {}, nil
  InCombatLockdown = function()
    return combat
  end
  issecretvalue = function(v)
    return combat and (v == 88.25 or v == 999.5)
  end
  C_DamageMeter = {
    GetCombatSessionFromType = function(session, kind)
      asked = session .. "/" .. kind
      return { combatSources = sources }
    end,
  }
  check(row().value == "-" and row().color == "dim", "fight DPS: on by default, - before the first fight")
  combat = true
  sources = { { isLocalPlayer = false, amountPerSecond = 999.5 }, { isLocalPlayer = true, amountPerSecond = 88.25 } }
  local r = row()
  check(asked == "1/0", "fight DPS: current session, damage done")
  check(r.value == "88.2" and not r.stale and not r.color, "fight DPS: own entry live (" .. tostring(r.value) .. ")")
  C_DamageMeter.GetCombatSessionFromType = function()
    return nil
  end
  check(row().value == "-", "fight DPS: no session, no error")
  combat = false
  -- A meter event refreshes only while the row is on.
  local refresh, count = ns.RequestRefresh, 0
  ns.RequestRefresh = function()
    count = count + 1
  end
  local function fire()
    StubFrames[1].scripts.OnEvent(StubFrames[1], "DAMAGE_METER_COMBAT_SESSION_UPDATED", 0, 1)
  end
  fire()
  check(count == 1, "fight DPS: meter update refreshes")
  ns.SetRowEnabled("fight_dps", false)
  count = 0
  fire()
  check(count == 0 and row() == nil, "fight DPS off: no row, no refresh")
  ns.RequestRefresh = refresh
  for _, name in ipairs(names) do
    _G[name] = backup[name]
  end
  Enum.DamageMeterSessionType, Enum.DamageMeterType = enumBackup[1], enumBackup[2]
  ns.ResetRows()
  ns.Data.Collect()
end

-- Haste, expertise, penetration and run speed (character sheet values).
do
  local names = {
    "InCombatLockdown",
    "issecretvalue",
    "GetMeleeHaste",
    "GetRangedHaste",
    "UnitSpellHaste",
    "GetExpertise",
    "GetArmorPenetration",
    "GetSpellPenetration",
    "GetUnitSpeed",
    "UnitAttackSpeed",
    "UnitDamage",
    "UnitPowerMax",
    "GetInventoryItemID",
    "C_Item",
  }
  local backup = {}
  for _, name in ipairs(names) do
    backup[name] = _G[name]
  end
  local combat, quiver, run = false, 0, 7
  -- Every value of these functions is secret in combat (SecretWhenUnitStatsRestricted).
  local secret = {}
  local function value(calm, fight)
    if combat then
      secret[fight] = true
      return fight
    end
    return calm
  end
  InCombatLockdown = function()
    return combat
  end
  issecretvalue = function(v)
    return combat and type(v) == "number" and secret[v] == true
  end
  GetMeleeHaste = function()
    return value(0, 30.125)
  end
  GetRangedHaste = function()
    return value(5, 45.125), value(quiver, 15.125)
  end
  UnitSpellHaste = function()
    return value(2, 12.125)
  end
  GetExpertise = function()
    return value(1.5, 3.125), value(2.5, 4.125), value(0, 0.125)
  end
  GetArmorPenetration = function()
    return value(100, 201)
  end
  GetSpellPenetration = function()
    return value(20, 31)
  end
  GetUnitSpeed = function()
    return value(0, 0.0625), value(run, 9.125), value(7, 7.125), value(4.7222, 5.125)
  end
  UnitAttackSpeed = function()
    return value(2.6, 2.125), value(1.8, 1.125)
  end
  UnitDamage = function()
    return value(100, 111), value(180, 222), value(50, 55), value(90, 66)
  end
  UnitPowerMax = function()
    return 1000
  end
  GetInventoryItemID = function(_, slot)
    return (slot == 16 or slot == 17 or slot == 18) and slot or nil
  end
  C_Item = {
    GetItemInfoInstant = function(slot)
      return slot, nil, nil, nil, nil, 2, slot == 18 and 2 or 7
    end,
  }
  local ids = { "m_haste", "m_exp", "m_arp", "r_haste", "s_haste", "s_pen", "move" }
  local function rows()
    local t = {}
    for _, sec in ipairs(ns.Data.Collect()) do
      for _, r in ipairs(sec.rows) do
        t[r.key or ""] = r
      end
    end
    return t
  end
  local r = rows()
  for _, id in ipairs(ids) do
    check(r[id] == nil, "new character value off by default: " .. id)
    ns.SetRowEnabled(id, true)
  end
  r = rows()
  check(r.m_haste.value == "0.0%", "melee haste: zero is shown")
  check(r.m_exp.value == "1.5% |cff70829e/|r 2.5%", "expertise of both hands (" .. tostring(r.m_exp.value) .. ")")
  check(r.m_arp.value == "100" and r.s_pen.value == "20", "armor and spell penetration as plain points")
  check(r.r_haste.value == "5.0%" and r.s_haste.value == "2.0%", "ranged and spell haste")
  check(r.move.value == "100%" and r.move.color == nil, "run speed 7 = 100%")
  check(r.move.tip:find(ns.L.MOVE_SWIM_FMT:format(67), 1, true), "run speed: swim speed in the tooltip")
  combat = true
  r = rows()
  check(r.m_haste.value == "30.1%" and not r.m_haste.stale, "combat: melee haste live though it was 0 before")
  check(r.m_exp.value == "3.1% |cff70829e/|r 4.1%" and not r.m_exp.stale, "combat: expertise live")
  check(r.m_arp.value == "201" and r.s_pen.value == "31" and r.s_haste.value == "12.1%", "combat: the others live")
  check(r.r_haste.value == "45.1%" and not r.r_haste.stale, "combat, no quiver haste: ranged haste live")
  check(r.move.stale and r.move.value == "100%", "combat: run speed keeps the last value")
  combat, quiver, run = false, 15, 3.5
  r = rows()
  check(r.r_haste.value == "20.0%", "ranged haste: with the quiver, as the character sheet")
  check(r.r_haste.tip:find(ns.L.QUIVER_HASTE_FMT:format(15), 1, true), "ranged haste: quiver share in the tooltip")
  check(r.move.value == "50%" and r.move.color == "warn", "slowed: run speed yellow")
  combat = true
  r = rows()
  check(r.r_haste.stale and r.r_haste.value == "20.0%", "combat with a quiver: two secrets are never added")
  combat = false
  GetMeleeHaste, GetUnitSpeed, GetExpertise = nil, nil, nil
  r = rows()
  check(not r.m_haste and not r.move and not r.m_exp, "removed API members: no row, no error")
  for _, name in ipairs(names) do
    _G[name] = backup[name]
  end
  ns.ResetRows()
  ns.Data.Collect()
end

-- Settings and window: every setting has its mouse-over help, no label is too
-- long for its column, every window row has a tooltip.
do
  local LABEL_MAX = 38 -- characters that fit the 250 px label column (Friz 12)
  for _, section in ipairs(ns.Data.GetCatalog()) do
    for _, row in ipairs(section.rows) do
      local title, help = ns.Options.Help(row.id)
      check(title == row.label, "settings help title for " .. row.id)
      check(help and help ~= string.format(ns.L.TIP_ROW_FMT, row.label), "settings help text of its own for " .. row.id)
    end
  end
  local utf8len = function(text)
    local _, n = text:gsub("[^\128-\191]", "")
    return n
  end
  for key, text in pairs(ns.L) do
    if type(text) == "string" and (key:match("^OPT_") or key:match("_OPT$")) and key ~= "OPT_INTRO" then
      check(utf8len(text) <= LABEL_MAX, "settings label not too long: " .. key .. " (" .. utf8len(text) .. ")")
    end
  end
  ns.SetAllRows(true)
  for _, section in ipairs(ns.Data.Collect()) do
    for _, row in ipairs(section.rows or {}) do
      if row.key and row.label ~= ns.L.ALL_HIDDEN then
        check(row.tip or ns.Data.RowTip(row.key), "window row has a tooltip: " .. tostring(row.key))
      end
    end
  end
  ns.ResetRows()
end

-- Hidden VIP helper: cross over Heroic Strike while a Protection warrior has 70 rage or less.
do
  local names = {
    "UnitClass",
    "C_ClassTalents",
    "C_Traits",
    "C_CurveUtil",
    "GetActionInfo",
    "GetMacroSpell",
    "UnitPowerPercent",
    "UnitPower",
    "UnitPowerMax",
    "issecretvalue",
    "CreateFrame",
    "ActionButton3",
    "ActionButton4",
  }
  local backup = {}
  for _, name in ipairs(names) do
    backup[name] = _G[name]
  end
  local spent = { 5, 0, 31 } -- Arms, Fury, Protection
  local rage, secretRage = 50, false
  local SECRET = {}
  UnitClass = function()
    return "Krieger", "WARRIOR"
  end
  C_ClassTalents = {
    GetActiveConfigID = function()
      return 7
    end,
    HasUnspentTalentPoints = function()
      return false
    end,
  }
  C_Traits = {
    GetConfigInfo = function()
      return { treeIDs = { 900 } }
    end,
    GetGroupDisplayInfoByTreeID = function()
      return {
        { groupID = 11, skillLineID = 26 },
        { groupID = 12, skillLineID = 256 },
        { groupID = 13, skillLineID = 257 },
      }
    end,
    GetGroupCurrencyInfo = function(_, groupIDs)
      local out = {}
      for i, id in ipairs(groupIDs) do
        out[i] = { traitNodeGroupID = id, currencyInfos = { { spent = spent[i] } } }
      end
      return out
    end,
  }
  C_CurveUtil = {
    CreateCurve = function()
      local points = {}
      return {
        SetType = function() end,
        AddPoint = function(_, x, y)
          points[#points + 1] = { x, y }
        end,
        Evaluate = function(_, x) -- linear between the points, flat outside
          if x <= points[1][1] then
            return points[1][2]
          end
          for i = 2, #points do
            local a, b = points[i - 1], points[i]
            if x <= b[1] then
              return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1])
            end
          end
          return points[#points][2]
        end,
      }
    end,
  }
  UnitPowerPercent = function(_, power, _, curve)
    if power ~= 1 then
      return nil
    end
    if secretRage then
      return SECRET
    end
    return curve and curve:Evaluate(rage / 100) or rage / 100
  end
  issecretvalue = function(v)
    return v == SECRET
  end
  -- A macro that shows a spell reports the spell ID with "spell" as third value.
  local actions = { [3] = { "spell", 285 }, [4] = { "macro", 11567, "spell" } }
  GetActionInfo = function(slot)
    local a = actions[slot]
    if a then
      return a[1], a[2], a[3]
    end
  end
  GetMacroSpell = function(id)
    return id == 1 and 11567 or nil
  end
  local createFrame = CreateFrame
  CreateFrame = function(...)
    local f = createFrame(...)
    f.SetAlpha = function(self, a)
      self.alpha = a
    end
    return f
  end
  local function button(slot)
    local b = createFrame("CheckButton")
    b.action = slot
    b.shown = true
    b.IsVisible = function(self)
      return self.shown
    end
    b.GetSize = function()
      return 36, 36
    end
    return b
  end
  ActionButton3, ActionButton4 = button(3), button(4)
  local function fire(event, ...)
    for _, frame in ipairs(StubFrames) do
      if frame.scripts.OnEvent and frame ~= StubFrames[1] then
        frame.scripts.OnEvent(frame, event, ...)
      end
    end
  end
  Enum = Enum or {}
  local curveTypes = Enum.LuaCurveType
  Enum.LuaCurveType = { Linear = 0, Step = 1 }
  IsiStatsCharDB.vipHeroicCross = nil
  ns.Vip.Setup()
  check(#ns.Vip.Crosses() == 0, "vip: off by default, no cross")
  SlashCmdList.ISISTATS("vip")
  check(ns.Vip.IsOn() and IsiStatsCharDB.vipHeroicCross == true, "vip: /isistats vip switches it on")
  local crosses = ns.Vip.Crosses()
  check(#crosses == 2, "vip: cross on Heroic Strike, also through a macro (" .. #crosses .. ")")
  check(crosses[1] and crosses[1].alpha == 1, "vip: 50 rage - cross shown")
  rage = 70
  fire("UNIT_POWER_FREQUENT", "player", "RAGE")
  check(crosses[1].alpha == 1, "vip: 70 rage - still shown")
  rage = 71
  fire("UNIT_POWER_FREQUENT", "player", "RAGE")
  check(crosses[1].alpha == 0 and crosses[2].alpha == 0, "vip: over 70 rage - hidden")
  secretRage = true
  fire("UNIT_POWER_FREQUENT", "player", "RAGE")
  check(crosses[1].alpha == SECRET, "vip: secret rage goes straight into SetAlpha")
  secretRage = false
  actions[4] = { "spell", 23922 }
  fire("ACTIONBAR_SLOT_CHANGED", 4)
  check(#ns.Vip.Crosses() == 1, "vip: button changed - its cross gone")
  spent = { 31, 5, 0 }
  fire("TRAIT_CONFIG_UPDATED")
  check(#ns.Vip.Crosses() == 0, "vip: Arms warrior - no cross")
  spent = { 0, 20, 20 }
  fire("TRAIT_CONFIG_UPDATED")
  check(#ns.Vip.Crosses() == 0, "vip: Protection only tied - no cross")
  spent = { 0, 0, 31 }
  fire("TRAIT_CONFIG_UPDATED")
  check(#ns.Vip.Crosses() == 1, "vip: Protection again - cross back")
  SlashCmdList.ISISTATS("vip")
  check(not ns.Vip.IsOn() and #ns.Vip.Crosses() == 0, "vip: switched off - crosses gone")
  Enum.LuaCurveType = curveTypes
  for _, name in ipairs(names) do
    _G[name] = backup[name]
  end
end

-- Loot log: when and where quest items and gear were looted, in the tooltip.
do
  local names = {
    "GetNumLootItems",
    "GetLootSlotLink",
    "GetLootSlotInfo",
    "GetRealZoneText",
    "C_Item",
    "time",
    "GetCursorInfo",
    "C_Cursor",
    "DeleteCursorItem",
    "print",
  }
  local backup = {}
  for _, name in ipairs(names) do
    backup[name] = _G[name]
  end
  local now = os.time({ year = 2026, month = 11, day = 30, hour = 14, min = 32 })
  time = function()
    return now
  end
  local loot = {
    { link = "|Hitem:901::|h[Wolfsfleisch]|h", quest = true }, -- quest item
    { link = "|Hitem:902::|h[Schwert]|h", class = 2 }, -- weapon
    { link = "|Hitem:903::|h[Brot]|h", class = 0 }, -- consumable
    { link = "|Hitem:904::|h[Leinenstoff]|h", class = 7 }, -- trade goods
  }
  GetNumLootItems = function()
    return #loot
  end
  GetLootSlotLink = function(slot)
    return loot[slot] and loot[slot].link
  end
  GetLootSlotInfo = function(slot)
    local l = loot[slot]
    return 1, "x", 1, nil, 1, false, l and l.quest or false, nil, false, false
  end
  GetRealZoneText = function()
    return "Westfall"
  end
  C_Item = {
    GetItemInfoInstant = function(id)
      local class = ({ [901] = 12, [902] = 2, [903] = 0, [904] = 7 })[id]
      return id, "", "", "", 0, class, 0
    end,
  }
  local function fire(event, ...)
    StubFrames[1].scripts.OnEvent(StubFrames[1], event, ...)
  end
  local lines = {}
  local tip = {
    AddLine = function(_, text)
      lines[#lines + 1] = text
    end,
  }
  local function tooltip(id)
    local before = #lines
    ns.LootLog.OnTooltip(tip, { id = id })
    return #lines > before and lines[#lines] or nil
  end
  IsiStatsCharDB.lootLog = nil
  check(ns.LootLog.Get(), "loot time in the tooltip: on by default")
  fire("LOOT_READY", true)
  fire("LOOT_OPENED", true, false)
  for slot = 1, 4 do
    fire("LOOT_SLOT_CLEARED", slot)
  end
  fire("LOOT_CLOSED")
  local today = string.format(ns.L.LOOT_TODAY_FMT, os.date("%H:%M", now))
  check(
    tooltip(901) == string.format(ns.L.LOOT_LINE_ZONE_FMT, today, "Westfall"),
    "quest item: loot time and zone (" .. tostring(lines[#lines]) .. ")"
  )
  check(tooltip(902) ~= nil, "weapon: loot time")
  check(tooltip(903) == nil and tooltip(904) == nil, "consumable and trade goods: not kept")
  -- a slot opened but not taken (left in the corpse) does not count
  IsiStatsCharDB.lootLog = nil
  fire("LOOT_OPENED", false, false)
  fire("LOOT_CLOSED")
  check(tooltip(901) == nil, "not taken: not kept")
  -- yesterday and older
  fire("LOOT_OPENED", false, false)
  fire("LOOT_SLOT_CLEARED", 2)
  now = now + 86400
  check(tooltip(902):find(string.format(ns.L.LOOT_YESTERDAY_FMT, ""), 1, true), "yesterday")
  now = now + 3 * 86400
  check(not tooltip(902):find(ns.L.LOOT_YESTERDAY_FMT:sub(1, 3), 1, true), "older: the date")
  ns.LootLog.Set(false)
  check(tooltip(902) == nil, "switched off: no line")
  ns.LootLog.Set(true)
  -- at most 500 items per character, the oldest go first
  IsiStatsCharDB.lootLog = {}
  for id = 1, 500 do
    IsiStatsCharDB.lootLog[id] = { t = id }
  end
  fire("LOOT_OPENED", false, false)
  fire("LOOT_SLOT_CLEARED", 1)
  local count = 0
  for _ in pairs(IsiStatsCharDB.lootLog) do
    count = count + 1
  end
  check(count == 500 and IsiStatsCharDB.lootLog[1] == nil and IsiStatsCharDB.lootLog[901], "kept: newest 500")
  IsiStatsCharDB.lootLog = nil

  -- Destroyed items (user request 2026-12-05): chat line and tooltip line, only once the item is gone.
  local printed, timers, afterBackup = {}, {}, C_Timer.After
  print = function(text)
    printed[#printed + 1] = text
  end
  C_Timer.After = function(_, fn)
    timers[#timers + 1] = fn
  end
  local function runTimers()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do
      fn()
    end
  end
  local inBags, cursorItem = {}, nil
  GetCursorInfo = function()
    if cursorItem then
      return "item", cursorItem.id, cursorItem.link
    end
  end
  C_Cursor = {
    GetCursorItem = function()
      return cursorItem and { slot = cursorItem.guid } or nil
    end,
  }
  C_Item.GetStackCount = function(location)
    return location and location.slot == "G-904" and 5 or 1
  end
  C_Item.IsItemGUIDInInventory = function(guid)
    return inBags[guid] == true
  end
  local deleted = 0
  C_Item.DeleteItem = function(guid)
    deleted = deleted + 1
    inBags[guid] = nil
  end
  DeleteCursorItem = function()
    if cursorItem then
      inBags[cursorItem.guid] = nil
    end
  end
  ns.LootLog.Setup() -- hooks both destroy calls
  local function pickUp(id, name, guid)
    cursorItem = { id = id, link = "|Hitem:" .. id .. "::|h[" .. name .. "]|h", guid = guid }
    inBags[guid] = true
    fire("DELETE_ITEM_CONFIRM", name, 1, 0, 0, guid)
  end
  local function chatHas(text)
    for _, line in ipairs(printed) do
      if line:find(text, 1, true) then
        return true
      end
    end
    return false
  end
  check(ns.LootLog.GetDestroyChat(), "destroyed items in the chat: on by default")
  -- 5 linen cloth, accepted (the dialog calls C_Item.DeleteItem with the GUID).
  pickUp(904, "Leinenstoff", "G-904")
  check(#printed == 0, "dialog open: nothing yet")
  C_Item.DeleteItem("G-904")
  check(deleted == 1, "the hook keeps the game's own call")
  check(chatHas(string.format(ns.L.DESTROYED_COUNT_FMT, "|Hitem:904::|h[Leinenstoff]|h", 5)), "chat: link and count")
  check(
    tooltip(904) == string.format(ns.L.DESTROYED_LINE_COUNT_FMT, string.format(ns.L.LOOT_TODAY_FMT, "14:32"), 5),
    "tooltip: last destroyed"
  )
  runTimers()
  check(#printed == 1, "reported once")
  -- Cancelled: the item stays, no line.
  printed = {}
  pickUp(902, "Schwert", "G-902")
  cursorItem = nil -- ClearCursor on cancel
  fire("BAG_UPDATE_DELAYED")
  runTimers()
  check(#printed == 0 and not ns.LootLog.DestroyedEntry(902), "cancelled: nothing")
  -- Without a GUID path: DeleteCursorItem; the item is gone only after the bag update.
  DeleteCursorItem = function() end -- the server takes it a moment later
  ns.LootLog.Setup()
  pickUp(903, "Brot", "G-903")
  DeleteCursorItem()
  check(#printed == 0, "still in the bags: not yet")
  inBags["G-903"] = nil
  fire("BAG_UPDATE_DELAYED")
  check(chatHas(string.format(ns.L.DESTROYED_FMT, "|Hitem:903::|h[Brot]|h")), "gone after the bag update: reported")
  check(
    tooltip(903) == string.format(ns.L.DESTROYED_LINE_FMT, string.format(ns.L.LOOT_TODAY_FMT, "14:32")),
    "single item: no count"
  )
  -- Accepted but never gone (refused by the game): dropped after the last look.
  printed = {}
  pickUp(901, "Wolfsfleisch", "G-901")
  DeleteCursorItem()
  runTimers()
  inBags["G-901"] = nil
  fire("BAG_UPDATE_DELAYED")
  check(#printed == 0, "still there at the last look: never reported")
  -- Chat switch off: still in the tooltip.
  ns.LootLog.SetDestroyChat(false)
  pickUp(905, "Kupfererz", "G-905")
  C_Item.DeleteItem("G-905")
  check(#printed == 0 and ns.LootLog.DestroyedEntry(905), "chat off: no line, tooltip entry kept")
  ns.LootLog.SetDestroyChat(true)
  IsiStatsCharDB.destroyLog = nil
  C_Timer.After = afterBackup
  for _, name in ipairs(names) do
    _G[name] = backup[name]
  end
end

-- Spell hit: talents for one school only are listed in the tooltip (user request 2026-12-05).
do
  local names = {
    "C_ClassTalents",
    "C_Traits",
    "C_Spell",
    "GetSpellHitModifier",
    "UnitPowerMax",
    "DAMAGE_SCHOOL2",
    "DAMAGE_SCHOOL6",
    "issecretvalue",
  }
  local backup = {}
  for _, name in ipairs(names) do
    backup[name] = _G[name]
  end
  local ranks, hit, SECRET = { [110851] = 3, [110852] = 2 }, 2, 2.5 -- a number the game marks secret
  UnitPowerMax = function(_, power)
    return power == 0 and 3000 or 0
  end
  GetSpellHitModifier = function()
    return hit
  end
  issecretvalue = function(v)
    return v == SECRET
  end
  DAMAGE_SCHOOL2, DAMAGE_SCHOOL6 = "Heilig", "Schatten"
  C_Spell = {
    GetSpellName = function(id)
      return ({ [15260] = "Schattenfokus", [1309957] = "Heilige Präzision" })[id]
    end,
  }
  C_ClassTalents = {
    GetActiveConfigID = function()
      return 7
    end,
  }
  C_Traits = {
    GetNodeInfo = function(configID, nodeID)
      return configID == 7 and { activeRank = ranks[nodeID] or 0 } or nil
    end,
  }
  ns.SetRowEnabled("s_hit", true)
  local function hitRow()
    for _, section in ipairs(ns.Data.Collect()) do
      for _, row in ipairs(section.rows) do
        if row.key == "s_hit" then
          return row
        end
      end
    end
  end
  local row = hitRow()
  local L = ns.L
  check(row and row.value == "2.00%", "spell hit: the game's value")
  check(
    row.tip and row.tip:find(string.format(L.SPELL_HIT_SCHOOL_FMT, "Schatten", "5.00%", "Schattenfokus", 3), 1, true),
    "shadow focus rank 3: +3% on shadow spells"
  )
  check(
    (row.tip or ""):find(string.format(L.SPELL_HIT_SCHOOL_FMT, "Heilig", "14.00%", "Heilige Präzision", 12), 1, true),
    "holy precision rank 2: +12% (game data curve)"
  )
  check(not (row.tip or ""):find("#1310904", 1, true), "talent not taken: no line")
  hit = SECRET
  row = hitRow()
  check(
    row.tip and row.tip:find(string.format(L.SPELL_HIT_SCHOOL_BONUS_FMT, "Schatten", "Schattenfokus", 3), 1, true),
    "hidden spell hit: only the bonus, no sum"
  )
  hit, ranks = 2, {}
  row = hitRow()
  check(row.tip == nil, "no school talent: the plain description")
  C_Traits = nil
  check(hitRow().tip == nil, "no trait API: no guessing")
  ns.ResetRows()
  for _, name in ipairs(names) do
    _G[name] = backup[name]
  end
end

-- Low health / mana / both: one line each, rises like the combat banner, at
-- most every 10 s; critical (<= 10 %) stops at the top and stays blinking;
-- secret values go through gate curves into the gates' SetAlpha.
do
  local names = {
    "UnitHealth",
    "UnitHealthMax",
    "UnitPower",
    "UnitPowerMax",
    "UnitHealthPercent",
    "UnitPowerPercent",
    "UnitIsDeadOrGhost",
    "C_CurveUtil",
    "issecretvalue",
    "GetTime",
    "CreateFrame",
  }
  local backup = {}
  for _, name in ipairs(names) do
    backup[name] = _G[name]
  end
  local afterBackup, timers = C_Timer.After, {}
  C_Timer.After = function(delay, fn)
    timers[#timers + 1] = { delay = delay, fn = fn }
  end
  local enumBackup = Enum and Enum.LuaCurveType
  Enum = Enum or {}
  Enum.LuaCurveType = { Linear = 0, Step = 1 }
  local SECRET = {}
  local health, mana, maxMana, dead, secretHealth, secretMana, clock = 2000, 500, 1000, false, false, false, 100
  issecretvalue = function(v)
    return v == SECRET
  end
  GetTime = function()
    return clock
  end
  UnitHealthMax = function()
    return 4000
  end
  UnitHealth = function()
    return secretHealth and SECRET or health
  end
  UnitPower = function(_, power)
    if power == 0 and secretMana then
      return SECRET
    end
    return power == 0 and mana or 0
  end
  UnitPowerMax = function(_, power)
    return power == 0 and maxMana or 0
  end
  UnitIsDeadOrGhost = function()
    return dead
  end
  C_CurveUtil = {
    CreateCurve = function()
      local points = {}
      return {
        SetType = function() end,
        AddPoint = function(_, x, y)
          points[#points + 1] = { x, y }
        end,
        Evaluate = function(_, x) -- linear between the points, flat outside
          if x <= points[1][1] then
            return points[1][2]
          end
          for i = 2, #points do
            local a, b = points[i - 1], points[i]
            if x <= b[1] then
              return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1])
            end
          end
          return points[#points][2]
        end,
      }
    end,
  }
  UnitHealthPercent = function()
    return SECRET
  end
  UnitPowerPercent = function(_, power, _, curve)
    return power == 0 and curve:Evaluate(mana / maxMana) or nil
  end
  local createFrame = CreateFrame
  CreateFrame = function(...)
    local f = createFrame(...)
    f.SetAlpha = function(self, a)
      self.alpha = a
    end
    return f
  end
  ns.Warnings.SetupLow()
  local W = ns.Warnings
  local edge = ns.Util.gateCurve(0.3, 0.0005)
  local notLow = ns.Util.gateCurve(0.3, 0.0005, true)
  check(
    edge:Evaluate(0.1) == 1 and edge:Evaluate(0.3) == 1 and edge:Evaluate(0.31) == 0 and edge:Evaluate(1) == 0,
    "gate curve: 1 up to the limit, 0 above"
  )
  check(notLow:Evaluate(0.3) == 0 and notLow:Evaluate(0.31) == 1, "gate curve inverse: 0 up to the limit, 1 above")
  local function lane(kind)
    local lanes = ns.UI.LowFrames()
    return lanes and lanes[kind]
  end
  -- A chain is shut when one of its alphas is a plain 0 (a secret may be open).
  local function open(gates)
    for _, g in ipairs(gates) do
      if g.alpha == 0 then
        return false
      end
    end
    return true
  end
  -- A riser face running (not fading out) behind a chain that is not plainly shut.
  local function rising(kind)
    local l = lane(kind)
    for i, riser in ipairs(l and l.risers or {}) do
      if riser.shown and not riser.leaving and open(l.riserGates[i]) then
        return true
      end
    end
    return false
  end
  local function holding(kind)
    local l = lane(kind)
    return l and l.holder.shown and not l.holder.leaving or false
  end
  -- The holder could be seen: running and its chain not plainly shut.
  local function holdingOpen(kind)
    local l = lane(kind)
    return holding(kind) and open(l.holdGates)
  end
  local function quiet()
    return not rising("health")
      and not rising("mana")
      and not rising("both")
      and not holding("health")
      and not holding("mana")
      and not holding("both")
  end
  -- Run the lane's fade-out to its end.
  local function settle(kind)
    for _, face in ipairs(lane(kind) and lane(kind).faces or {}) do
      face.scripts.OnUpdate(face, 1)
    end
  end
  -- Lowest and highest text y and alpha of a face over `seconds`, in 0.05 s steps.
  local function sweep(face, seconds)
    local yMin, yMax, aMin, aMax = math.huge, -math.huge, math.huge, -math.huge
    for _ = 1, math.floor(seconds / 0.05) do
      face.scripts.OnUpdate(face, 0.05)
      yMin, yMax = math.min(yMin, face.text.y), math.max(yMax, face.text.y)
      aMin, aMax = math.min(aMin, face.alpha), math.max(aMax, face.alpha)
    end
    return yMax - yMin, aMin, aMax
  end
  local function trackY(kind)
    for _, face in ipairs(lane(kind).faces) do
      face.text.SetPoint = function(self, _, _, _, _, y)
        self.y = y
      end
    end
  end
  check(IsiStatsDB.lowWarning == true, "low warning: on by default")
  W.CheckLow()
  check(quiet(), "low warning: 50% health, 50% mana - nothing")

  -- Each kind on its own (user request 2026-12-08).
  mana = 300
  W.CheckLow()
  check(rising("mana") and not rising("health") and not rising("both"), "low mana alone: the mana line")
  check(lane("mana").risers[1].shownText == ns.L.LOW_MANA, "low mana alone: its text")
  check(not ns.UI.LowFrames().health or not rising("health"), "low mana alone: no health line")

  -- Stays at the top bobbing while low (user request 2026-12-09), no new climb.
  trackY("mana")
  local stay = lane("mana").risers[1]
  stay.scripts.OnUpdate(stay, 0.1)
  local yLow = stay.text.y
  stay.scripts.OnUpdate(stay, 1.4) -- at the top (BANNER_IN + BANNER_HOLD = 1.45)
  check(stay.text.y > yLow and stay.alpha == 1, "low mana: rises like the combat banner")
  stay.scripts.OnUpdate(stay, 20)
  check(stay.shown and stay.alpha == 1, "low mana: still there after 20 s, not faded")
  local span, aMin = sweep(stay, 2)
  check(span > 8 and span < 12, "low mana: bobs about 5 px up and down at the top")
  check(aMin == 1, "low mana, not critical: no blinking")
  local age = stay.age
  clock = 130
  mana = 290
  W.CheckLow()
  check(rising("mana") and stay.age == age, "low mana: a change keeps the line where it is, no new climb")
  mana = 500
  W.CheckLow()
  check(not rising("mana") and stay.shown, "mana back: the line fades out")
  settle("mana")
  check(not stay.shown, "mana back: gone after the fade")

  clock = 140
  health = 1200
  W.CheckLow()
  check(rising("health") and not rising("mana") and not rising("both"), "low health alone: the health line")
  check(lane("health").risers[1].shownText == ns.L.LOW_HEALTH, "low health alone: its text")
  health, mana = 1240, 300
  W.CheckLow()
  check(not rising("both") and rising("mana") and not rising("health"), "31% health, 30% mana: the mana line")
  health = 1200
  W.CheckLow()
  check(rising("both") and not rising("health") and not rising("mana"), "30% health and 30% mana: combined only")
  local both = lane("both")
  check(both.risers[1].shownText == ns.L.LOW_HEALTH_MANA, "combined: its text")
  check(open(both.riserGates[1]), "combined: plain values open the first riser's gates")
  check(not open(both.riserGates[2]), "combined: health not critical - the second riser is shut")
  check(not open(both.holdGates), "combined: not critical - holder gates shut")
  check(#timers == 0, "low warning: no timers any more")

  -- Critical: the same line blinks as well (the holder behind its gates).
  trackY("both")
  local holder = both.holder
  for _, face in ipairs(both.faces) do
    face.scripts.OnUpdate(face, 3)
  end
  health, mana = 400, 100
  W.CheckLow()
  check(holdingOpen("both") and not rising("both"), "critical: only the blinking face can be seen")
  check(not open(both.riserGates[1]) and not open(both.riserGates[2]), "critical: riser gates shut")
  local hSpan, dark, bright = sweep(holder, 2)
  check(dark < 0.5 and bright > 0.9, "critical: blinks")
  check(hSpan > 8, "critical: bobs too")
  health, mana = 800, 200
  W.CheckLow()
  check(rising("both") and not holdingOpen("both"), "critical over (20%): the bobbing line again, no blinking")
  check(holder.shown, "critical over: the faces keep running, the gates switch")
  health, mana = 400, 500
  W.CheckLow()
  check(holdingOpen("health") and not rising("both"), "critical health alone: the health line blinks")
  health = 2000
  W.CheckLow()
  check(quiet(), "health back: all gone")
  settle("health")
  settle("both")

  -- Secret health (always in Forever): the kinds behind their gates.
  clock = 185
  mana, secretHealth = 50, true
  W.CheckLow()
  check(not rising("health") and not holding("health"), "secret health, mana 5%: no health-only line")
  check(holdingOpen("mana") and not rising("mana"), "secret health, mana 5%: the mana line blinks, no plain riser")
  check(
    lane("mana").riserGates[1][2].alpha == SECRET and lane("mana").holdGates[2].alpha == SECRET,
    "secret health: the mana line's 'health not low' gates are the secret"
  )
  check(rising("both") and holding("both"), "secret health, mana 5%: combined riser and holder behind their gates")
  check(
    both.riserGates[1][1].alpha == SECRET and both.riserGates[1][2].alpha == 1,
    "secret health goes straight into SetAlpha"
  )
  check(both.riserGates[1][3].alpha == SECRET, "secret health: the riser waits behind 'health not critical'")
  check(not open(both.riserGates[2]), "secret health, mana 5%: the second riser (mana not critical) is shut")
  check(both.holdGates[1].alpha == SECRET and both.holdGates[2].alpha == 1, "secret health into the holder gate too")
  clock = 200
  mana = 400
  W.CheckLow()
  check(not holding("mana") and not rising("both") and not holding("both"), "secret health, mana 40%: mana kinds gone")
  check(
    rising("health") and lane("health").riserGates[1][1].alpha == SECRET,
    "secret health, mana 40%: health line behind its gate"
  )
  secretHealth = false
  clock = 215
  health, mana = 1000, 250
  dead = true
  W.CheckLow()
  check(quiet(), "low warning: dead - nothing")
  dead = false
  ns.SetLowWarning(false)
  W.CheckLow()
  check(quiet(), "low warning: switched off - nothing")
  ns.SetLowWarning(true)
  check(rising("both"), "low warning: switched on again - shows")
  clock = 230
  maxMana = 0
  W.CheckLow()
  check(rising("health") and not rising("both") and not rising("mana"), "no mana bar: the health line only")
  health = 3000
  W.CheckLow()
  check(quiet(), "no mana bar, health fine: nothing")
  maxMana = 1000
  SlashCmdList.ISISTATS("lowtest")
  check(rising("both") and not holdingOpen("both"), "lowtest: one face, the riser, through the real gates")
  check(
    both.riserGates[1][1].alpha == SECRET and both.riserGates[1][2].alpha == 1,
    "lowtest: the API answers go into the gates"
  )
  W.CheckLow()
  check(rising("both"), "lowtest: real checks wait")
  -- Audit 2026-12-17: afterwards the real check runs by itself (health and
  -- mana need not change): mana 25 %, health 75 % = the mana line, not "both".
  local lowtestTimer
  for _, t in ipairs(timers) do
    if t.fn == W.CheckLow and t.delay > 6 then
      lowtestTimer = t
    end
  end
  check(lowtestTimer ~= nil, "lowtest: the real check is planned")
  if lowtestTimer then
    clock = clock + lowtestTimer.delay
    lowtestTimer.fn()
    check(not ns.UI.LowUp("both") and ns.UI.LowUp("mana"), "lowtest: afterwards the real state")
  end
  ns.UI.HideLow()
  clock = 240
  SlashCmdList.ISISTATS("lowtest hold")
  check(holdingOpen("both") and not rising("both"), "lowtest hold: only the holder")
  check(both.holdGates[1].alpha == SECRET, "lowtest hold: the API answer goes into the holder gate")
  ns.UI.HideLow()
  clock = 250
  SlashCmdList.ISISTATS("lowtest plain")
  check(
    rising("both") and both.riserGates[1][1].alpha == 1 and both.riserGates[1][2].alpha == 1,
    "lowtest plain: plain 1s in the gates"
  )
  ns.UI.HideLow()

  -- Bug 2026-12-09: with secret mana at 10 % or less the line came twice (riser
  -- and holder both behind open gates). Now exactly one of them can be seen.
  clock = 300
  health, mana, secretMana = 2000, 50, true
  W.CheckLow()
  check(holdingOpen("mana") and not rising("mana"), "secret mana 5%: only the holder can be seen, no riser")
  clock = 320
  W.CheckLow()
  check(not rising("mana") and holdingOpen("mana"), "secret mana 5%: still one line 20 s later")
  mana = 200
  W.CheckLow()
  check(rising("mana") and not holdingOpen("mana"), "secret mana 20%: only the riser can be seen")
  ns.UI.HideLow()
  secretMana, mana = false, 500
  for _, name in ipairs(names) do
    _G[name] = backup[name]
  end
  Enum.LuaCurveType = enumBackup
  C_Timer.After = afterBackup
end

-- Dispel hint: a debuff of a type the player can remove with a learned spell.
do
  local backup = {
    UnitClass = UnitClass,
    C_UnitAuras = C_UnitAuras,
    C_SpellBook = C_SpellBook,
    GetTime = GetTime,
    issecretvalue = issecretvalue,
  }
  local SECRET = {}
  local clock, ids, raid, kinds, known = 100, {}, {}, {}, {}
  GetTime = function()
    return clock
  end
  issecretvalue = function(v)
    return v == SECRET
  end
  UnitClass = function()
    return "Magier", "MAGE"
  end
  C_SpellBook = setmetatable({
    IsSpellKnown = function(id)
      return known[id] == true
    end,
  }, { __index = backup.C_SpellBook })
  C_UnitAuras = setmetatable({
    GetUnitAuraInstanceIDs = function(_, filter)
      return filter == "HARMFUL|RAID" and raid or ids
    end,
    GetAuraDataByAuraInstanceID = function(_, id)
      return { auraInstanceID = id, dispelName = kinds[id] }
    end,
  }, { __index = backup.C_UnitAuras })
  local function aura()
    StubFrames[1].scripts.OnEvent(StubFrames[1], "UNIT_AURA", "player")
    ns.FlushAuras()
    return ns.UI.GetAlert("dispel")
  end
  ids, kinds = { 7 }, { [7] = "Curse" }
  check(aura() == nil, "dispel: Remove Lesser Curse not learned - nothing")
  ids = {}
  aura()
  known[475] = true -- Remove Lesser Curse
  check(aura() == nil, "dispel: no debuff - nothing")
  ids, kinds = { 7, 8 }, { [7] = "Poison", [8] = "Magic" }
  check(aura() == nil, "dispel: mage with poison and magic - nothing")
  ids, kinds[9] = { 7, 8, 9 }, "Curse"
  check(aura() == string.format(ns.L.WARN_DISPEL_FMT, ns.L.DISPEL_CURSE), "dispel: curse - shown at once")
  clock = clock + 4
  check(aura() == nil, "dispel: gone after 4 s while it lasts")
  ids = {}
  check(aura() == nil, "dispel: removed - nothing")
  ids, kinds = { 10 }, { [10] = SECRET }
  check(aura() == nil, "dispel: hidden type, nothing in the game's dispel list - nothing")
  raid = { 10 }
  check(aura() == ns.L.WARN_DISPEL, "dispel: hidden type in the game's dispel list - the plain text")
  ids, raid = {}, {}
  aura()
  known = { [20594] = true } -- Stoneform, a dwarf warrior
  UnitClass = function()
    return "Krieger", "WARRIOR"
  end
  ids, kinds = { 11, 12 }, { [11] = "Disease", [12] = "Poison" }
  check(
    aura() == string.format(ns.L.WARN_DISPEL_FMT, ns.L.DISPEL_DISEASE .. ", " .. ns.L.DISPEL_POISON),
    "dispel: dwarf with Stoneform - disease and poison"
  )
  ids = {}
  aura()
  ns.SetRowEnabled("warn_dispel", false)
  ids = { 11 }
  check(aura() == nil, "dispel: switched off - nothing")
  ns.ResetRows()
  ids = {}
  aura()
  for name, v in pairs(backup) do
    _G[name] = v
  end
end

-- Quest level in the quest window's title (user request 2026-12-08).
do
  local backup = { QuestInfoTitleHeader = QuestInfoTitleHeader, GetQuestID = GetQuestID, C_QuestLog = C_QuestLog }
  local text, questLevel = "Der verlorene Brief", 25
  QuestInfoTitleHeader = {
    GetText = function()
      return text
    end,
    SetText = function(_, value)
      text = value
    end,
  }
  GetQuestID = function()
    return 1234
  end
  C_QuestLog = setmetatable({
    GetQuestDifficultyLevel = function(id)
      return id == 1234 and questLevel or 0
    end,
  }, { __index = backup.C_QuestLog })
  check(IsiStatsDB.questLevel == true, "quest level: on by default")
  ns.ItemLevel.OnQuestDisplay({ questLog = true })
  check(text == "Der verlorene Brief", "quest level: the quest log's view left alone")
  ns.ItemLevel.OnQuestDisplay({})
  check(text == string.format(ns.L.QUEST_LEVEL_FMT, 25, "Der verlorene Brief"), "quest level: in front of the title")
  text, questLevel = "Ohne Level", 0
  ns.ItemLevel.OnQuestDisplay({})
  check(text == "Ohne Level", "quest level: none from the game - title unchanged")
  questLevel = 12
  ns.ItemLevel.Set("questLevel", false)
  ns.ItemLevel.OnQuestDisplay({})
  check(text == "Ohne Level", "quest level: switched off")
  ns.ItemLevel.Set("questLevel", true)
  -- Bug 2026-12-08: a quest offered right after a turn-in is not loaded yet.
  local asked, timers = nil, {}
  local after = C_Timer.After
  C_Timer.After = function(delay, fn)
    timers[#timers + 1] = { delay = delay, fn = fn }
  end
  C_QuestLog.RequestLoadQuestByID = function(id)
    asked = id
  end
  text, questLevel = "Folgequest", 0
  ns.ItemLevel.OnQuestDisplay({})
  check(text == "Folgequest" and asked == 1234, "quest level: not loaded - its data asked for")
  check(#timers == 2, "quest level: looked at again later")
  questLevel = 27
  ns.ItemLevel.RetryQuestLevel(999)
  check(text == "Folgequest", "quest level: another quest loaded - nothing")
  ns.ItemLevel.RetryQuestLevel(1234)
  check(text == string.format(ns.L.QUEST_LEVEL_FMT, 27, "Folgequest"), "quest level: set once its data is in")
  timers[1].fn()
  check(text == string.format(ns.L.QUEST_LEVEL_FMT, 27, "Folgequest"), "quest level: set only once")
  text, questLevel, timers = "Noch eine", 0, {}
  ns.ItemLevel.OnQuestDisplay({})
  questLevel = 31
  timers[2].fn()
  check(text == string.format(ns.L.QUEST_LEVEL_FMT, 31, "Noch eine"), "quest level: the later look sets it too")
  text, questLevel, timers = "Weggeklickt", 0, {}
  ns.ItemLevel.OnQuestDisplay({})
  GetQuestID = function()
    return 0
  end
  questLevel = 5
  timers[1].fn()
  check(text == "Weggeklickt", "quest level: window on another quest - left alone")
  C_Timer.After = after
  for name, v in pairs(backup) do
    _G[name] = v
  end
end

-- Target info (user request 2026-12-10): the "i" button in the title bar.
do
  local names = {
    "GameTooltip",
    "UnitExists",
    "UnitIsPlayer",
    "UnitIsUnit",
    "UnitGUID",
    "InCombatLockdown",
    "CanInspect",
    "NotifyInspect",
    "ClearInspectPlayer",
    "SetAchievementComparisonUnit",
    "ClearAchievementComparisonUnit",
    "GetComparisonStatistic",
    "GetComparisonAchievementPoints",
    "GetStatistic",
    "GetTotalAchievementPoints",
    "GetAverageItemLevel",
    "C_ClassTalents",
    "C_Traits",
    "C_PaperDollInfo",
    "GetUnitName",
    "UnitLevel",
    "UnitRace",
    "UnitClass",
    "GetGuildInfo",
    "GetTime",
  }
  local backup = {}
  for _, name in ipairs(names) do
    backup[name] = _G[name]
  end
  local after = C_Timer.After
  C_Timer.After = function() end
  local tip, clock, fight, near, target = {}, 100, false, true, true
  local sent = { inspect = 0, compare = 0, clear = 0 }
  GameTooltip = {
    SetOwner = function()
      tip = {}
    end,
    AddLine = function(_, text)
      tip[#tip + 1] = text
    end,
    AddDoubleLine = function(_, left, right)
      tip[#tip + 1] = left .. "=" .. right
    end,
    IsOwned = function()
      return true
    end,
    Show = function() end,
    Hide = function() end,
  }
  local function has(text)
    for _, l in ipairs(tip) do
      if l == text then
        return true
      end
    end
    return false
  end
  GetTime = function()
    return clock
  end
  UnitExists = function()
    return target
  end
  UnitIsPlayer = function()
    return true
  end
  UnitIsUnit = function()
    return false
  end
  UnitGUID = function()
    return "Player-1-ABC"
  end
  InCombatLockdown = function()
    return fight
  end
  CanInspect = function()
    return near
  end
  NotifyInspect = function()
    sent.inspect = sent.inspect + 1
  end
  ClearInspectPlayer = function() end
  SetAchievementComparisonUnit = function()
    sent.compare = sent.compare + 1
  end
  ClearAchievementComparisonUnit = function()
    sent.clear = sent.clear + 1
  end
  local statValues = { [1527] = "225", [1538] = "300", [334] = "12g 5s", [107] = "4711", [1532] = "--", [319] = "12" }
  GetComparisonStatistic = function(id)
    return statValues[id] or "--"
  end
  GetComparisonAchievementPoints = function()
    return 120
  end
  C_Traits = {
    GetConfigInfo = function(id)
      return (id == -1 or id == 77) and { treeIDs = { 1116 } } or nil
    end,
    GetGroupDisplayInfoByTreeID = function()
      return { { groupID = 1, displayName = "Gebrechen" }, { groupID = 2, displayName = "Dämonologie" } }
    end,
    GetGroupCurrencyInfo = function()
      return {
        { traitNodeGroupID = 1, currencyInfos = { { spent = 31 } } },
        { traitNodeGroupID = 2, currencyInfos = { { spent = 20 } } },
      }
    end,
  }
  C_PaperDollInfo = {
    GetInspectItemLevel = function()
      return 52.4
    end,
  }
  GetUnitName = function()
    return "Ada Brightwood"
  end
  UnitLevel = function()
    return 42
  end
  UnitRace = function()
    return "Mensch"
  end
  UnitClass = function()
    return "Hexenmeister", "WARLOCK"
  end
  GetGuildInfo = function()
    return "Die Gilde", "Offizier"
  end
  local button = {}
  local ev = StubFrames[1]
  target = false
  ns.TargetInfo.OnEnter(button)
  check(has(ns.L.TI_NO_PLAYER), "target info: no player in the target")
  target, fight = true, true
  ns.TargetInfo.OnEnter(button)
  check(has(ns.L.TI_COMBAT) and sent.inspect == 0 and sent.compare == 0, "target info: locked in combat, nothing sent")
  fight = false
  ns.TargetInfo.OnEnter(button)
  check(has(ns.L.TI_WAIT), "target info: wait text while loading")
  check(has("Ada Brightwood=" .. string.format(ns.L.TI_LEVEL_FMT, 42)), "target info: name and level at once")
  check(has("Mensch Hexenmeister=<Die Gilde>") and has("Offizier"), "target info: race, class, guild and rank")
  check(sent.inspect == 1 and sent.compare == 1, "target info: inspect and statistics requested")
  ev.scripts.OnEvent(ev, "INSPECT_READY", "Player-1-OTHER")
  check(not has(ns.L.TI_TALENTS .. "=Gebrechen  31 / 20"), "target info: another player's answer ignored")
  ev.scripts.OnEvent(ev, "INSPECT_READY", "Player-1-ABC")
  check(has(ns.L.TI_TALENTS .. "=Gebrechen  31 / 20"), "target info: main tree and points per tree")
  check(has(ns.L.TI_ITEM_LEVEL .. "=52"), "target info: item level")
  check(has(ns.L.TI_WAIT), "target info: still waiting for the statistics")
  ev.scripts.OnEvent(ev, "INSPECT_ACHIEVEMENT_READY", "Player-1-ABC")
  check(not has(ns.L.TI_WAIT), "target info: all in, no wait text")
  check(
    has(ns.L.TI_PROF_ALCHEMY .. "=225") and not has(ns.L.TI_PROF_BLACKSMITHING .. "=--"),
    "target info: professions"
  )
  check(has(ns.L.TI_GOLD_PEAK .. "=12g 5s") and has(ns.L.TI_KILLS .. "=4711"), "target info: gold and counters")
  check(has(ns.L.TI_DUELS .. "=12 : 0"), "target info: duels in one line")
  local herbs, alchemy
  for i, l in ipairs(tip) do
    if l == ns.L.TI_PROF_HERBALISM .. "=300" then
      herbs = i
    elseif l == ns.L.TI_PROF_ALCHEMY .. "=225" then
      alchemy = i
    end
  end
  check(herbs and alchemy and herbs < alchemy, "target info: professions sorted by value")
  check(sent.clear == 1, "target info: comparison released after the answer")
  clock = clock + 10
  ns.TargetInfo.OnEnter(button)
  check(
    sent.inspect == 1 and has(ns.L.TI_TALENTS .. "=Gebrechen  31 / 20"),
    "target info: fresh reading, no new request"
  )
  clock = clock + 120
  near = false
  ns.TargetInfo.OnEnter(button)
  check(sent.inspect == 1, "target info: too far, nothing sent")
  near = true
  CheckInteractDistance = function()
    return false
  end
  ns.TargetInfo.OnEnter(button)
  check(sent.inspect == 1, "target info: out of inspect range, nothing sent")
  CheckInteractDistance = nil
  -- You in the target (user request 2026-12-14): own data, no request, no range.
  UnitIsUnit = function()
    return true
  end
  C_ClassTalents = {
    GetActiveConfigID = function()
      return 77
    end,
  }
  GetAverageItemLevel = function()
    return 55.1, 48.6
  end
  GetTotalAchievementPoints = function()
    return 345
  end
  GetStatistic = function(id)
    return ({ [1535] = "150", [107] = "999" })[id] or "--"
  end
  local sentBefore = sent.inspect + sent.compare
  near = false
  ns.TargetInfo.OnEnter(button)
  check(has(ns.L.TI_TALENTS .. "=Gebrechen  31 / 20"), "target info self: own talents")
  check(has(ns.L.TI_ITEM_LEVEL .. "=49") and has(ns.L.TI_POINTS .. "=345"), "target info self: item level, points")
  check(
    has(ns.L.TI_PROF_ENCHANTING .. "=150") and has(ns.L.TI_KILLS .. "=999") and not has(ns.L.TI_WAIT),
    "target info self: own statistics at once"
  )
  check(sent.inspect + sent.compare == sentBefore, "target info self: no server request")
  fight = true
  ns.TargetInfo.OnEnter(button)
  check(has(ns.L.TI_COMBAT), "target info self: locked in combat")
  fight, near = false, true
  UnitIsUnit = function()
    return false
  end
  -- NPCs (user request 2026-12-10): read on the spot, only out of combat.
  CheckInteractDistance = nil
  local npcBackup = {}
  for _, name in ipairs({
    "UnitName",
    "UnitClassification",
    "UnitCreatureType",
    "UnitCreatureFamily",
    "UnitReaction",
    "UnitIsTapDenied",
    "UnitPlayerControlled",
  }) do
    npcBackup[name] = _G[name]
  end
  local npcLevel, npcRead = 45, 0
  UnitIsPlayer = function()
    return false
  end
  UnitName = function()
    return "Grauer Wolf"
  end
  UnitLevel = function(unit)
    return unit == "player" and 42 or npcLevel
  end
  UnitClassification = function()
    npcRead = npcRead + 1
    return "elite"
  end
  UnitCreatureType = function()
    return "Wildtier"
  end
  UnitCreatureFamily = function()
    return "Wolf"
  end
  UnitReaction = function()
    return 2
  end
  UnitIsTapDenied = function()
    return true
  end
  UnitPlayerControlled = function()
    return false
  end
  local before = sent.inspect + sent.compare
  ns.TargetInfo.OnEnter(button)
  check(has("Grauer Wolf=" .. string.format(ns.L.TI_LEVEL_TEXT_FMT, "45")), "target info npc: name and level")
  check(has("Wildtier · Wolf=" .. ns.L.TI_NPC_ELITE), "target info npc: type, family, elite")
  check(has(ns.L.TI_REACTION .. "=" .. ns.L.TI_HOSTILE), "target info npc: hostile")
  check(has(ns.L.TI_DEFENSE .. "=225") and has(ns.L.TI_LEVEL_DIFF .. "=+3"), "target info npc: defense and level gap")
  check(has(ns.L.TI_TAPPED), "target info npc: tapped by someone else")
  check(sent.inspect + sent.compare == before, "target info npc: no server request")
  npcLevel = -1
  ns.TargetInfo.OnEnter(button)
  check(has(ns.L.TI_DEFENSE .. "=??"), "target info npc: level ?? - defense unknown")
  fight, npcRead = true, 0
  ns.TargetInfo.OnEnter(button)
  check(has(ns.L.TI_COMBAT) and npcRead == 0, "target info npc: locked in combat, nothing read")
  fight = false
  for name, v in pairs(npcBackup) do
    _G[name] = v
  end
  ns.TargetInfo.OnLeave()
  for _, name in ipairs(names) do
    _G[name] = backup[name]
  end
  C_Timer.After = after
end

-- Mana regeneration right now (user request 2026-12-15): casting rate for 5 s
-- after an own cast that cost mana, else the base rate; in combat the last
-- plain rates.
do
  local names = { "GetManaRegen", "UnitPowerMax", "GetTime", "C_Spell", "issecretvalue", "InCombatLockdown" }
  local backup = {}
  for _, name in ipairs(names) do
    backup[name] = _G[name]
  end
  local after = C_Timer.After
  local refreshes = 0
  C_Timer.After = function(_, fn)
    refreshes = refreshes + (fn == ns.RequestRefresh and 1 or 0)
  end
  local hidden = {}
  local clock, base, casting = 500, 2, 0.4
  GetTime = function()
    return clock
  end
  GetManaRegen = function()
    return base, casting
  end
  UnitPowerMax = function()
    return 1000
  end
  C_Spell = {
    GetSpellPowerCost = function(id)
      return id == 133 and { { type = 0, cost = 30 } } or {}
    end,
  }
  issecretvalue = function(v)
    return v == hidden
  end
  ns.SetRowEnabled("s_mp5", true)
  local function mp5()
    for _, sec in ipairs(ns.Data.Collect()) do
      for _, r in ipairs(sec.rows) do
        if r.key == "s_mp5" then
          return r
        end
      end
    end
  end
  local ev = StubFrames[1]
  check(mp5().value == "10" and mp5().color == nil, "mana regen: full rate 2/s = 10 per 5 s")
  ev.scripts.OnEvent(ev, "UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 6603) -- costs no mana
  check(mp5().value == "10", "mana regen: a cast without mana cost changes nothing")
  ev.scripts.OnEvent(ev, "UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", hidden)
  check(mp5().value == "10", "mana regen: a hidden spell ID is no spend")
  ev.scripts.OnEvent(ev, "UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 133)
  local row = mp5()
  check(row.value == "2" and row.color == "warn", "mana regen: casting rate after a mana spell")
  check(row.tip:find(string.format(ns.L.MP5_RULE_FMT, 5), 1, true), "mana regen: tooltip names the 5 s rule")
  check(refreshes == 1, "mana regen: a refresh when the rule ends")
  clock = clock + 3.2
  check(mp5().tip:find(string.format(ns.L.MP5_RULE_FMT, 2), 1, true), "mana regen: seconds left count down")
  clock = clock + 2
  check(mp5().value == "10" and mp5().tip:find(ns.L.MP5_FULL, 1, true), "mana regen: full rate after 5 s")
  GetManaRegen = function()
    return hidden, hidden
  end
  row = mp5()
  check(
    row and row.value == "10" and row.tip:find(ns.L.MP5_STALE, 1, true),
    "mana regen: hidden rates use the last plain"
  )
  check(row.tileLabel == ns.L.MP5_TILE, "mana regen: short tile label")
  -- Tile for casters (user decision 2026-12-15), not for paladins / hunters.
  local savedClass = UnitClass
  local wantTile =
    { MAGE = true, PRIEST = true, WARLOCK = true, DRUID = true, SHAMAN = true, PALADIN = false, HUNTER = false }
  for class, want in pairs(wantTile) do
    UnitClass = function()
      return class, class
    end
    local has = false
    for _, id in ipairs(ns.Data.GetTileIds()) do
      has = has or id == "s_mp5"
    end
    check(has == want, "mana regen tile: " .. class)
  end
  UnitClass = savedClass
  ns.SetRowEnabled("s_mp5", false)
  for _, name in ipairs(names) do
    _G[name] = backup[name]
  end
  C_Timer.After = after
end

-- Movable screen alerts (CurseForge request 2026-12-15): move mode, a drag
-- saves the place, reset clears it; the alert cards hang on the anchor.
do
  local anchor = ns.UI.AlertAnchor()
  SlashCmdList.ISISTATS("alerts")
  check(ns.UI.MovingAlerts(), "alerts: move mode on")
  local mover = anchor.mover
  check(mover and mover.scripts.OnDragStart and mover.scripts.OnDragStop, "alerts: mover drags")
  mover.scripts.OnDragStart(mover)
  mover.scripts.OnDragStop(mover)
  local pos = IsiStatsDB.alertPos
  check(type(pos) == "table" and pos[1] == "TOPLEFT" and pos[4] == 800, "alerts: drag saves the place")
  mover.scripts.OnMouseUp(mover, "RightButton")
  check(not ns.UI.MovingAlerts(), "alerts: right click ends move mode")
  SlashCmdList.ISISTATS("alerts")
  SlashCmdList.ISISTATS("alerts")
  check(not ns.UI.MovingAlerts(), "alerts: command toggles move mode off")
  SlashCmdList.ISISTATS("alerts reset")
  check(IsiStatsDB.alertPos == false, "alerts: reset clears the place")
  IsiStatsDB.alertPos = { "CENTER", "CENTER", 10, 20 }
  SlashCmdList.ISISTATS("reset")
  check(IsiStatsDB.alertPos == false, "alerts: settings reset clears the place")
  ns.UI.SetAlert("movetest", "x")
  check(alertsUp(), "alerts: still drawn on the anchor")
  ns.UI.SetAlert("movetest", nil)
end

-- Review 2026-12-22: at most four cards, danger first, worse news at once,
-- font with the window closed, buttons per scope, parts of the settings page.
do
  local oldTime, now = GetTime, 90000
  GetTime = function()
    return now
  end
  local UI = ns.UI
  local kept = {}
  for _, section in ipairs(ns.Data.GetCatalog()) do
    if ns.IsWarningSection(section) then
      for _, row in ipairs(section.rows) do
        kept[#kept + 1] = row.id
      end
    end
  end
  ns.SetAllRows(false)
  check(#UI.AlertsShown() == 0, "review: no card left over")
  local function shownText()
    return table.concat(UI.AlertsShown(), " ")
  end

  UI.SetAlert("t_note", "note", true, "accent")
  UI.SetAlert("t_hint", "hint", true, "warn")
  UI.SetAlert("t_proc", "proc", true, "good", true)
  UI.SetAlert("t_zdanger", "danger", true, "bad")
  check(shownText() == "danger proc hint note", "cards: danger, proc, hint, note: " .. shownText())
  now = now + 2
  UI.SetAlert("t_danger2", "danger2", true, "bad")
  check(shownText() == "danger2 danger proc hint", "cards: four at most, the least urgent waits: " .. shownText())
  check(UI.AlertWaiting("t_note") and not UI.AlertWaiting("t_hint"), "cards: waiting is known")
  now = now + 3
  UI.AlertTick()
  check(shownText() == "danger2 proc note", "cards: a free place goes to the waiting one: " .. shownText())
  now = now + 4
  UI.AlertTick()
  check(shownText() == "proc note", "cards: the waiting one gets its full time: " .. shownText())
  now = now + 1
  UI.AlertTick()
  check(shownText() == "proc", "cards: and then goes: " .. shownText())
  for _, key in ipairs({ "t_note", "t_hint", "t_proc", "t_zdanger", "t_danger2" }) do
    UI.SetAlert(key, nil)
  end

  UI.SetAlert("t_gear", "low", true, "warn")
  now = now + 6
  UI.AlertTick()
  check(shownText() == "", "worse: hidden after its time")
  UI.SetAlert("t_gear", "low, other text", true, "warn")
  check(shownText() == "", "worse: another text of the same weight stays hidden")
  UI.SetAlert("t_gear", "broken", true, "bad")
  check(shownText() == "broken", "worse: turned red, shows at once")
  now = now + 6
  UI.AlertTick()
  UI.SetAlert("t_gear", "low", true, "warn")
  check(shownText() == "", "worse: getting better stays quiet")
  UI.SetAlert("t_gear", nil)

  -- The real durability warning, from low to broken.
  local oldStatus, status = GetInventoryAlertStatus, 1
  GetInventoryAlertStatus = function(slot)
    return slot == 1 and status or 0
  end
  ns.SetRowEnabled("warn_durability", true)
  check(shownText() == ns.L.WARN_GEAR_LOW, "durability: low is shown")
  now = now + 6
  UI.AlertTick()
  check(shownText() == "", "durability: low hidden after its time")
  status = 2
  ns.Warnings.Update()
  check(shownText() == ns.L.WARN_GEAR_BROKEN, "durability: broken shows at once")
  GetInventoryAlertStatus = oldStatus

  -- Buttons of the settings page.
  ns.SetAllRows(true)
  ns.SetAllRows(false, "values")
  for _, id in ipairs(kept) do
    check(ns.IsRowEnabled(id), "values off: warning stays on: " .. id)
  end
  check(not ns.IsRowEnabled("m_dps"), "values off: value off")
  ns.SetAllRows(true)
  ns.SetAllRows(false, "warnings")
  for _, id in ipairs(kept) do
    check(not ns.IsRowEnabled(id), "warnings off: " .. id)
  end
  check(ns.IsRowEnabled("m_dps"), "warnings off: value stays on")
  ns.ResetRows("values")
  check(not ns.IsRowEnabled("warn_durability"), "value defaults: warnings untouched")
  ns.ResetRows("warnings")
  check(ns.IsRowEnabled("warn_durability"), "warning defaults: back on")
  ns.ResetRows()

  -- "Not enough mana / rage": Blizzard's own switch per message type.
  do
    local oldFrame, off, calls = UIErrorsFrame, {}, 0
    LE_GAME_ERR_OUT_OF_MANA, LE_GAME_ERR_OUT_OF_RAGE, LE_GAME_ERR_OUT_OF_RANGE = 901, 902, 903
    UIErrorsFrame = {
      SetMessageTypeEnabled = function(_, messageType, enabled)
        calls = calls + 1
        off[messageType] = not enabled
      end,
    }
    check(IsiStatsDB.muteNoPower == true and ns.GetMuteNoPower(), "no power: muted by default")
    StubFrames[1].scripts.OnEvent(StubFrames[1], "PLAYER_LOGIN")
    check(off[901] and off[902], "no power: mana and rage off at login")
    check(off[903] == nil and calls == 2, "no power: other messages untouched")
    local box = ns.Options.Panel().muteNoPower
    box.GetChecked = function()
      return false
    end
    box.scripts.OnClick(box)
    check(IsiStatsDB.muteNoPower == false, "no power: the box saves the choice")
    check(off[901] == false and off[902] == false, "no power: switched off, both back")
    box.GetChecked = nil
    calls = 0
    StubFrames[1].scripts.OnEvent(StubFrames[1], "PLAYER_LOGIN")
    check(calls == 0, "no power: setting off, Blizzard's list untouched at login")
    ns.SetMuteNoPower(true)
    check(off[901] and off[902], "no power: muted again")
    ns.SetMuteNoPower(false)
    UIErrorsFrame = {}
    ns.SetMuteNoPower(true) -- member missing: no error
    UIErrorsFrame = oldFrame
    LE_GAME_ERR_OUT_OF_MANA, LE_GAME_ERR_OUT_OF_RAGE, LE_GAME_ERR_OUT_OF_RANGE = nil, nil, nil
  end

  -- The same by text, whatever type it comes with, and "not ready yet".
  do
    local oldFrame, shown = UIErrorsFrame, 0
    ERR_OUT_OF_ENERGY, SPELL_FAILED_NO_COMBO_POINTS = "no energy", "no combo points"
    ERR_ABILITY_COOLDOWN, SPELL_FAILED_CASTER_AURASTATE = "not ready", "not yet"
    UIErrorsFrame = {
      ShouldDisplayMessageType = function()
        shown = shown + 1
        return true
      end,
    }
    ns.SetMuteNoPower(true)
    local function asks(text)
      return UIErrorsFrame:ShouldDisplayMessageType(57, text)
    end
    check(ns.GetMuteNotReady(), "not ready: muted by default")
    for _, text in ipairs({ "no energy", "no combo points", "not ready", "not yet" }) do
      check(asks(text) == false, "muted by text: " .. text)
    end
    check(asks("out of range") == true and shown == 1, "other texts go to the game's own check")
    ns.SetMuteNotReady(false)
    check(asks("not ready") == true and asks("no energy") == false, "not ready: its own switch")
    ns.SetMuteNoPower(false)
    check(asks("no energy") == true, "no power off: text back")
    ns.SetMuteNoPower(true)
    ns.SetMuteNotReady(true)
    local oldSecret = issecretvalue
    issecretvalue = function()
      return true
    end
    check(asks("no energy") == true, "a secret text is never read")
    issecretvalue = oldSecret
    UIErrorsFrame = oldFrame
    ERR_OUT_OF_ENERGY, SPELL_FAILED_NO_COMBO_POINTS = nil, nil
    ERR_ABILITY_COOLDOWN, SPELL_FAILED_CASTER_AURASTATE = nil, nil
  end

  -- The font setting reaches the cards while the window is closed.
  local W, oldUse, used = ns.Widgets, ns.Widgets.UseFonts, nil
  W.UseFonts = function(modern)
    used = modern
    return oldUse(modern)
  end
  local modern = IsiStatsDB.modernFont
  ns.Hide()
  ns.SetLayout("modernFont", false)
  check(used == false, "font: off reaches the cards with the window closed")
  ns.SetLayout("modernFont", true)
  check(used == true, "font: on reaches the cards with the window closed")
  ns.SetLayout("modernFont", modern)
  used = nil
  StubFrames[1].scripts.OnEvent(StubFrames[1], "PLAYER_LOGIN")
  check(used == modern, "font: set at login")
  W.UseFonts = oldUse
  ns.Show()

  -- Settings window: seven pages, every switch still there.
  local panel = ns.Options.Panel()
  local pages, rowSwitch = ns.Options.Pages()
  local order = {}
  for i, page in ipairs(pages) do
    order[i] = page.key
    check(#page.switches > 0 or page.full, "settings: page has switches: " .. page.key)
    local icon = io.open(dir .. "/media/nav_" .. page.key .. ".tga", "rb")
    check(icon ~= nil, "settings: page icon is shipped: " .. page.key)
    if icon then
      icon:close()
    end
  end
  check(table.concat(order, " ") == "look window warnings flights items values other stats", "settings: pages in order")
  for _, section in ipairs(ns.Data.GetCatalog()) do
    for _, row in ipairs(section.rows) do
      check(rowSwitch[row.id] ~= nil, "settings: switch for the row " .. row.id)
    end
  end
  for _, key in ipairs({
    "dock lock headers flash combatHide combatOnly alpha lowWarning combatBanner alertSound buffsStay",
    "flightTimes flightBar flightLanding flightBarUnknown ilvlTooltip ilvlCharacter ilvlBags bagFree",
    "ammoRoom lootTooltip repairCost autoRepair destroyChat questLevel chatHistory meterReset muteNoPower versionCheck",
  }) do
    for name in key:gmatch("%S+") do
      check(type(panel[name]) == "table", "settings: switch still there: " .. name)
    end
  end
  for _, key in ipairs({ "tiles", "combineRows", "spacious", "classAccent", "modernFont", "skinMotion", "muteNotReady" }) do
    check(type(panel[key]) == "table", "settings: layout switch still there: " .. key)
  end

  local first = ns.Options.FirstSentence
  check(first("One, e.g. Crit vs. Hit here. Two.") == "One, e.g. Crit vs. Hit here.", "settings: first sentence")
  check(first("Ein Wort, z. B. Krit") == "Ein Wort, z. B. Krit", "settings: one sentence stays whole")

  -- A click saves and the switch follows; the nav counts it.
  local function press(box, on)
    box.GetChecked = function()
      return on
    end
    box.scripts.OnClick(box)
    box.GetChecked = nil
  end
  local before = panel.nav[1].count.text
  press(panel.tiles, not ns.GetLayout("tiles"))
  check(panel.tiles.on == ns.GetLayout("tiles"), "settings: switch shows what is saved")
  check(panel.nav[1].count.text ~= before, "settings: the page counts its switches")
  press(panel.tiles, not ns.GetLayout("tiles"))
  press(panel.combatHide, true)
  press(panel.combatOnly, true)
  check(panel.combatOnly.on and not panel.combatHide.on, "settings: combat switches exclude each other")
  press(panel.combatOnly, false)
  check(ns.GetCombatMode() == "always", "settings: both off = always visible")

  -- Search: only hits, over all pages, also for a capital umlaut.
  local function visible()
    local n = 0
    for _, page in ipairs(pages) do
      for _, box in ipairs(page.switches) do
        n = n + (box:IsShown() and 1 or 0)
      end
    end
    return n
  end
  ns.Options.ShowPage("flights")
  check(visible() == #pages.flights.switches, "settings: a page shows its own switches")
  ns.Options.Search(ns.L.OPT_HEADERS:upper())
  check(visible() == 1 and panel.headers:IsShown(), "settings: search finds one setting")
  ns.Options.Search(ns.L.SKIN_EMBER)
  check(panel.shownCards >= 1 and panel.skins.ember:IsShown() ~= nil, "settings: search finds a skin")
  ns.Options.Search("xyzzy")
  check(visible() == 0 and panel.shownCards == 0, "settings: no hit says so")
  ns.Options.ShowPage("warnings")
  check(panel.bulk:IsShown() and visible() == #pages.warnings.switches, "settings: back to a page")
  panel.bulkButtons.off.scripts.OnClick(panel.bulkButtons.off)
  check(not ns.IsRowEnabled("warn_durability") and ns.IsRowEnabled("m_ap"), "settings: all off, this page only")
  panel.bulkButtons.defaults.scripts.OnClick(panel.bulkButtons.defaults)
  check(ns.IsRowEnabled("warn_durability"), "settings: class defaults")
  ns.Options.ShowPage("look")
  check(not panel.bulk:IsShown(), "settings: no bulk buttons on the look page")

  -- Live preview: the stats window sits in the settings and goes back.
  local win = ns.UI.GetFrame()
  local anchored, strata
  win.SetPoint = function(_, _, to)
    anchored = to
  end
  win.SetFrameStrata = function(_, value)
    strata = value
  end
  local pos, shownBefore = IsiStatsDB.pos, IsiStatsDB.shown
  ns.Hide()
  ns.Options.Open()
  check(win:IsShown() and anchored == panel.preview and strata == "FULLSCREEN", "settings: stats window is the preview")
  check(ns.IsFixed() and not ns.IsLocked(), "settings: the preview cannot be dragged")
  SlashCmdList.ISISTATS("scale 1.5")
  check(win.scale == 1 and IsiStatsDB.scale == 1.5, "settings: preview in natural size, the scale is saved")
  ns.ToggleDock()
  check(win:IsShown() and anchored == panel.preview, "settings: docking does not move the preview")
  ns.ToggleDock()
  ns.Hide()
  ns.Options.Close()
  check(not win:IsShown() and strata == "MEDIUM" and win.scale == 1.5, "settings: a hidden window is hidden again")
  check(anchored ~= panel.preview and not ns.IsFixed(), "settings: back at its own place")
  check(IsiStatsDB.pos == pos, "settings: the preview does not touch the saved place")
  ns.Options.Open()
  panel.showButton.scripts.OnClick(panel.showButton)
  check(win:IsShown() and not panel:IsShown(), "settings: the button closes them and opens the window")
  SlashCmdList.ISISTATS("stats")
  check(panel:IsShown() and panel.stats:IsShown() and not panel.side:IsShown(), "statistics: page open, no preview")
  check(anchored ~= panel.preview and strata == "MEDIUM", "statistics: the stats window is at its own place")
  ns.Options.ShowPage("look")
  check(anchored == panel.preview and not panel.stats:IsShown(), "statistics: another page brings the preview back")
  ns.Options.ShowPage("stats")
  ns.Options.Search(ns.L.OPT_HEADERS)
  check(not panel.stats:IsShown() and visible() == 1, "statistics: the search shows the settings")
  ns.Options.ShowPage("look")
  ns.Options.Close()
  ns.Show()
  SlashCmdList.ISISTATS("scale 1")
  IsiStatsDB.shown = shownBefore
  win.SetPoint, win.SetFrameStrata = nil, nil
  GetTime = oldTime
end

-- Statistics per level (user request 2027-01-02): the counts go to the right
-- level whichever of level-up and XP update comes first.
do
  local H = ns.History
  local names = { "UnitLevel", "UnitXP", "UnitXPMax", "GetMoney", "GetTime", "GetMaxPlayerLevel" }
  local backup = {}
  for _, name in ipairs(names) do
    backup[name] = _G[name]
  end
  local oldHistory, oldTimes = IsiStatsCharDB.history, IsiStatsCharDB.levelTimes
  local lvl, xp, max, gold, now = 10, 100, 1000, 500, 1000
  UnitLevel = function()
    return lvl
  end
  UnitXP = function()
    return xp
  end
  UnitXPMax = function()
    return max
  end
  GetMoney = function()
    return gold
  end
  GetTime = function()
    return now
  end
  GetMaxPlayerLevel = function()
    return 60
  end
  local ev = StubFrames[1]
  local function fire(...)
    ev.scripts.OnEvent(ev, ...)
  end
  local function login()
    ns.LevelTime.Start()
    H.Start()
    fire("PLAYER_ENTERING_WORLD", false)
  end
  IsiStatsCharDB.history, IsiStatsCharDB.levelTimes = nil, { [8] = 1800, [9] = 3600 }
  H.Init(IsiStatsCharDB)
  login()
  ns.LevelTime.OnTimePlayed(9000, 600)
  check(H.Level(7) == nil and H.Level(9).seconds == 3600, "history: times from before are used")
  check(not H.Level(9).counted and not H.Level(10).whole, "history: what was not counted says so")

  now, gold = now + 60, 800
  fire("PLAYER_MONEY")
  gold = 700
  fire("PLAYER_MONEY")
  fire("PLAYER_DEAD")
  fire("QUEST_TURNED_IN", 1, 300, 50)
  now, xp = now + 5, 400
  fire("PLAYER_XP_UPDATE", "player")
  now = now + 5
  fire("CHAT_MSG_COMBAT_XP_GAIN", "")
  xp = 450
  fire("PLAYER_XP_UPDATE", "player")
  local v = H.Level(10)
  check(v.earned == 300 and v.spent == 100 and v.deaths == 1, "history: gold in and out, deaths")
  check(v.quests == 1 and v.questXP == 300 and v.kills == 1 and v.killXP == 50, "history: kills and quests with XP")

  -- level-up first, then the XP
  now, lvl = now + 5, 11
  fire("PLAYER_LEVEL_UP", 11)
  xp, max = 20, 1200
  fire("PLAYER_XP_UPDATE", "player")
  fire("PLAYER_DEAD")
  local store = IsiStatsCharDB.history.levels
  check(store[10].max == 1000 and store[11].max == 1200, "history: level-up, then XP")
  check(store[11].deaths == 1 and store[10].deaths == 1, "history: counts go to the new level")
  check(H.Level(11).whole and H.Level(11).reached ~= nil, "history: counted from the start of the level")
  check(math.abs(H.Level(10).seconds - 675) < 1, "history: time of the finished level")
  -- the XP first, then the level-up
  now, xp, max = now + 600, 30, 1400
  xp = 10
  fire("PLAYER_XP_UPDATE", "player")
  lvl = 12
  fire("PLAYER_LEVEL_UP", 12)
  check(store[11].max == 1200 and store[12].max == 1400 and store[13] == nil, "history: XP, then level-up")
  check(H.Level(12).whole and H.Level(12).current and not H.Level(11).current, "history: the running level")

  local s = H.Summary()
  check(#s.levels == 12 and s.levels[7] == false, "history: a level without data stays a gap")
  check(s.fastest.level == 11 and s.slowest.level == 9 and s.finished == 4, "history: fastest and longest level")
  check(s.average.deaths == 1 and s.total.deaths == 2, "history: average of whole levels only, total of all")
  check(
    s.missing and math.abs(s.missing - (s.played - 1800 - 3600 - 675 - 600)) < 2,
    "history: time before the recording"
  )

  -- played without the addon: a gap
  xp = 700
  login()
  check(not H.Level(12).whole, "history: XP won without the addon is a gap")
  -- a secret value is never counted
  local oldSecret = issecretvalue
  issecretvalue = function()
    return true
  end
  gold = 99999
  fire("PLAYER_MONEY")
  issecretvalue = oldSecret
  check((store[12].earned or 0) == 0, "history: secret money is not counted")

  local P = ns.StatsPage
  ns.Options.Open("stats")
  for i, m in ipairs(H.METRICS) do
    P.SetMetric(i)
    local _, parts = P.State()
    check(#parts.bars >= 12 and parts.rows[i].value.text ~= nil, "statistics: drawn for " .. m.key)
  end
  P.SetMetric(1)
  local _, parts = P.State()
  check(parts.rows[1].average.text == ns.LevelTime.Format((1800 + 3600 + 675 + 600) / 4), "statistics: average time")
  parts.bars[9].scripts.OnEnter(parts.bars[9])
  check(parts.level.text == ns.L.TI_LEVEL_FMT:format(9), "statistics: the mouse shows a level's details")
  check(parts.note.text:find(ns.L.ST_TIME_ONLY, 1, true), "statistics: says that only the time is known")
  parts.bars[9].scripts.OnLeave(parts.bars[9])
  check(parts.level.text == ns.L.ST_LEVEL_NOW_FMT:format(12), "statistics: back to the running level")
  parts.bars[8].scripts.OnClick(parts.bars[8])
  check(parts.level.text == ns.L.TI_LEVEL_FMT:format(8), "statistics: a click keeps a level")
  parts.bars[8].scripts.OnClick(parts.bars[8])
  lvl = 60
  H.Start()
  P.Refresh()
  check(#H.Summary().levels == 59, "statistics: the maximum level has no bar")
  check(P.NiceStep("time", 3.5 * 3600) == 3600 and P.NiceStep("number", 170) == 50, "statistics: round axis steps")
  check(P.NiceStep("money", 7 * 10000) == 2 * 10000, "statistics: axis in whole gold")
  ns.Options.ShowPage("look")
  ns.Options.Close()

  IsiStatsCharDB.history, IsiStatsCharDB.levelTimes = oldHistory, oldTimes
  H.Init(IsiStatsCharDB)
  for _, name in ipairs(names) do
    _G[name] = backup[name]
  end
  ns.LevelTime.Start()
  H.Start()
end

-- New version notice (user request 2026-12-31): two clients on one channel.
do
  local V = ns.Version
  local savedTimer, savedAddOns, savedChat, savedPrint = C_Timer, C_AddOns, C_ChatInfo, print
  local savedGuild, savedGroup, savedRaid, savedTime = IsInGuild, IsInGroup, IsInRaid, GetTime
  local savedFight = ns.IsInFight
  local timers, sent, lines, version, now, fighting, result = {}, {}, {}, "0.15.45", 90000, false, 0
  C_Timer = {
    After = function(seconds, fn)
      timers[#timers + 1] = { at = now + seconds, fn = fn }
    end,
  }
  C_AddOns = {
    GetAddOnMetadata = function()
      return version
    end,
  }
  C_ChatInfo = {
    SendAddonMessage = function(prefix, text, channel)
      sent[#sent + 1] = prefix .. " " .. text .. " " .. channel
      return result
    end,
  }
  GetTime = function()
    return now
  end
  ns.IsInFight = function()
    return fighting
  end
  IsInGuild = function()
    return true
  end
  IsInRaid = function()
    return false
  end
  IsInGroup = function(category)
    return category == 1
  end
  local function pass(seconds)
    local goal = now + seconds
    while true do
      table.sort(timers, function(a, b)
        return a.at < b.at
      end)
      if not timers[1] or timers[1].at > goal then
        break
      end
      local timer = table.remove(timers, 1)
      now = math.max(now, timer.at)
      timer.fn()
    end
    now = goal
  end
  print = function(text) -- luacheck: ignore
    lines[#lines + 1] = tostring(text)
  end
  check(ns.GetVersionCheck(), "version check on by default")
  V.Announce()
  pass(1)
  check(
    #sent == 2 and sent[1] == "isiStatsF V:0.15.45 GUILD" and sent[2] == "isiStatsF V:0.15.45 PARTY",
    "version told to guild and party"
  )
  V.OnMessage("isiStatsF", "V:0.15.45", "GUILD")
  pass(100)
  check(#sent == 2 and #lines == 0, "same version: silence")
  V.OnMessage("isiStatsF", "V:0.15.9", "GUILD")
  pass(10)
  check(#sent == 3 and #lines == 0, "older one (9 < 45): told ours, no notice for us")
  pass(100)
  V.OnMessage("isiStatsF", "V:0.15.9", "GUILD")
  V.OnMessage("isiStatsF", "V:0.15.45", "GUILD")
  pass(100)
  check(#sent == 3, "someone else answered first: no second answer")
  V.OnMessage("isiStatsF", "V:0.16.0", "PARTY")
  check(
    #lines == 1 and lines[1]:find("0.16.0", 1, true) and lines[1]:find("0.15.45", 1, true),
    "newer one: chat line with both versions"
  )
  check(ns.UI.GetAlert("version") ~= nil, "newer one: card")
  pass(10)
  check(ns.UI.GetAlert("version") == nil, "card gone")
  V.OnMessage("isiStatsF", "V:0.16.0", "GUILD")
  check(#lines == 1, "the same newer version: once a day")
  for _, bad in ipairs({ "V:99.0.0", "V:0.17", "V:abc", "0.17.0", "V:0.17.0|cffff0000", "" }) do
    V.OnMessage("isiStatsF", bad, "GUILD")
  end
  V.OnMessage("other", "V:0.17.0", "GUILD")
  V.OnMessage("isiStatsF", "V:0.17.0", "WHISPER")
  check(#lines == 1, "nonsense, other prefixes and whispers: ignored")
  pass(100)
  fighting = true
  V.Announce()
  pass(1)
  check(#sent == 3, "nothing sent in a fight")
  fighting = false
  pass(61)
  check(#sent == 5, "sent after the fight")
  pass(100)
  result = 11 -- AddOnMessageLockdown
  V.Announce()
  pass(1)
  check(#sent == 7, "refused by the game")
  result = 0
  pass(61)
  check(#sent == 9, "refused: again later")
  pass(200)
  check(#sent == 9, "then silence")
  ns.SetVersionCheck(false)
  V.OnMessage("isiStatsF", "V:0.18.0", "GUILD")
  V.OnMessage("isiStatsF", "V:0.1.0", "GUILD")
  pass(100)
  check(#sent == 9 and #lines == 1, "switched off: neither sends nor tells")
  ns.SetVersionCheck(true)
  C_Timer, C_AddOns, C_ChatInfo, print = savedTimer, savedAddOns, savedChat, savedPrint -- luacheck: ignore
  IsInGuild, IsInGroup, IsInRaid, GetTime = savedGuild, savedGroup, savedRaid, savedTime
  ns.IsInFight = savedFight
end

-- Skins: glass is the default, graphite the untouched palette; each glass skin
-- builds its layers once, moves only when wanted, and leaves nothing behind.
do
  local S, C = ns.Skins, ns.Colors
  local function copy()
    local t = {}
    for token, c in pairs(C) do
      t[token] = table.concat({ c[1], c[2], c[3], c[4] or "-" }, " ")
    end
    return t
  end
  SlashCmdList.ISISTATS("reset")
  check(ns.GetSkin() == "glass" and select(2, S.Current()) ~= nil, "skin: glass by default")
  ns.SetSkin("graphite")
  check(select(2, S.Current()) == nil, "skin: graphite has no layers")
  local plain, bg = copy(), C.bg
  for _, id in ipairs(S.ORDER) do
    check(ns.L["SKIN_" .. id:upper()] ~= nil, "skin " .. id .. ": has a name")
    SlashCmdList.ISISTATS("skin " .. id)
    local worn, art = S.Current()
    check(worn == id and IsiStatsDB.skin == id, "skin " .. id .. ": worn and saved")
    if id ~= "graphite" then
      check(art and #art.groups > 0 and art.clip:IsShown(), "skin " .. id .. ": layers shown")
      for _, group in ipairs(art.groups) do
        check(group:IsPlaying(), "skin " .. id .. ": moves")
      end
      ns.SetSkinMotion(false)
      for _, group in ipairs(art.groups) do
        check(not group:IsPlaying(), "skin " .. id .. ": stands still")
      end
      ns.SetSkinMotion(true)
      ns.SetSkin("graphite")
      check(not art.clip:IsShown(), "skin " .. id .. ": layers hidden")
      ns.SetSkin(id)
      check(select(2, S.Current()) == art, "skin " .. id .. ": layers built once")
    end
  end
  SlashCmdList.ISISTATS("skin nonsense")
  check(ns.GetSkin() == "arcane", "skin: unknown name changes nothing")
  SlashCmdList.ISISTATS("reset")
  check(ns.GetSkin() == "glass" and C.bg == bg, "skin: reset")
  ns.SetSkin("graphite")
  for token, value in pairs(copy()) do
    check(value == plain[token], "skin: palette restored: " .. token)
  end
end

if failures > 0 then
  print(("load test: %d failure(s)"):format(failures))
  os.exit(1)
end
print("load test (" .. clientLocale .. "): all checks passed")
