local addonName, ns = ...
local L = ns.L

local DEFAULTS = {
  dock = false, -- follow the character frame (off: own window, the player docks it in the settings)
  shown = true, -- free window open (only when not docked)
  scale = 1,
  height = 0, -- window height dragged at the grip, 0 = fit the content (longer lists scroll)
  alpha = 100, -- background opacity in percent
  showHeaders = true, -- section headers (collapsible, with a summary when collapsed)
  tiles = true, -- key values as tiles under the level bar (Data.GetTileIds)
  combineRows = true, -- related values share a row ("Crit · Hit"), resistances in one row
  spacious = false, -- taller rows
  classAccent = true, -- class color in the title bar
  modernFont = true, -- shipped font with even digits (media/fonts) instead of the game font
  skin = "glass", -- look of the window (Skins.ORDER; glass since 2027-01-01, user decision)
  skinMotion = true, -- the light of a glass skin moves
  flashChanges = true, -- fade a value in when it changes
  combatMode = "always", -- "always" | "hide" (hidden in combat) | "only" (shown only in combat)
  locked = false, -- no moving / resizing
  chatHistoryArrows = true, -- Up / Down in the chat input walk the sent lines
  chatHistory = {}, -- sent chat lines, oldest first (ChatHistory.lua)
  resetMeterOnJoin = true, -- clear Blizzard's damage meter when joining a group
  combatBanner = true, -- big fading text in the middle on combat start and end
  lowWarning = true, -- text in the middle: health or mana at 30 % or less, blinking at 10 %
  buffsStay = true, -- missing primary buffs (armor, poison, ...) stay on screen (user request 2026-12-31)
  alertSound = false, -- warning sound with the screen alerts (off by default, user decision 2026-11-28)
  alertPos = false, -- { point, relativePoint, x, y } of the screen alerts after a drag (UI.MoveAlerts), false = default
  iconPos = false, -- { x, y } of the icon row after a shift drag (IconRow.place), false = under the screen alerts
  muteNoPower = true, -- no "Not enough mana / rage / ..." text and voice of the game (user request 2026-12-30)
  muteNotReady = true, -- no "not ready yet" / "can't do that yet" text and voice (user request 2027-01-01)
  versionCheck = true, -- tell guild and group the own version, notice for a newer one (Version.lua)
  repairCost = true, -- repair costs as a chat line at a vendor that repairs
  autoRepair = false, -- repair everything at such a vendor (own gold)
  ilvlTooltip = true, -- item level line in item tooltips (ItemLevel.lua)
  lootTooltip = true, -- when and where an item was looted, in its tooltip (LootLog.lua)
  destroyChat = true, -- a chat line for each destroyed item (LootLog.lua)
  ilvlCharacter = true, -- item level on the character window's slots
  ilvlBags = true, -- item level on the bag slots
  questLevel = true, -- "[25] Title" in the quest window (ItemLevel.lua)
  ammoRoom = true, -- ammo that still fits, on the quiver / pouch in the bag bar (Ammo.lua)
  bagFree = true, -- free slots on the other bags and the backpack in the bag bar (Ammo.lua)
  flightTimes = true, -- measure and keep flight times (Flights.lua)
  flightBar = true, -- bar during a flight with a known or estimated time
  flightBarUnknown = true, -- also for an unknown time (counting up)
  flightLanding = true, -- "Landing" in the middle a few seconds before arrival
  flightBarPos = false, -- { point, relativePoint, x, y } after Shift + drag
  flights = {}, -- flights[faction][fromNodeID][toNodeID] = seconds
  flightNames = {}, -- flight point names by node ID
  flightStats = {}, -- { count, seconds } of all measured flights
  errors = {}, -- own Lua errors (ErrorLog.lua)
  testLog = {}, -- { on, lines, started } test and debug log (Log.lua, /isistats log)
  pos = nil, -- { point, relativePoint, x, y }
  optionsPos = false, -- the same for the settings window, false = middle of the screen
  collapsed = {},
}

local db
local charDB -- per character: rows[id] = true/false where the user chose
local rowDefaults

-- ---------------------------------------------------------------- row visibility

function ns.IsRowEnabled(id)
  local chosen = charDB and charDB.rows and charDB.rows[id]
  if chosen ~= nil then
    return chosen
  end
  rowDefaults = rowDefaults or ns.Data.GetDefaults()
  return rowDefaults[id] == true
end

function ns.SetRowEnabled(id, value)
  charDB.rows[id] = value and true or false
  if id == "warn_tracking" then
    ns.Tracking.Update()
  elseif id == "warn_fishing_combat" then
    ns.UpdateFishingAlert()
  end
  ns.Warnings.Update(true)
  ns.Buffs.Update()
  ns.Refresh()
end

local function rowsChanged()
  ns.Tracking.Update()
  ns.Warnings.Update(true)
  ns.UpdateFishingAlert()
  ns.Buffs.Update()
  ns.Refresh()
end

-- Rows for the buttons of the settings page. scope: "warnings" (buffs and
-- warnings), "values" (all the others), nil = every row. So "All off" for the
-- values no longer silences the warnings.
local WARNING_SECTIONS = { buffs = true, warn = true }

function ns.IsWarningSection(section)
  return WARNING_SECTIONS[section.key] == true
end

local function setRows(value, scope)
  for _, section in ipairs(ns.Data.GetCatalog()) do
    if scope == nil or (scope == "warnings") == ns.IsWarningSection(section) then
      for _, row in ipairs(section.rows) do
        charDB.rows[row.id] = value
      end
    end
  end
end

function ns.SetAllRows(value, scope)
  setRows(value and true or false, scope)
  rowsChanged()
end

-- Back to the class defaults.
function ns.ResetRows(scope)
  if scope then
    setRows(nil, scope)
  else
    charDB.rows = {}
  end
  rowDefaults = nil
  rowsChanged()
end

function ns.GetAlpha()
  return db and db.alpha or 100
end

function ns.SetAlpha(percent)
  db.alpha = math.floor(math.max(0, math.min(100, percent)) + 0.5)
  ns.UI.SetBackgroundAlpha(db.alpha / 100)
  if ns.Options then
    ns.Options.Sync()
  end
end

function ns.GetSkin()
  return db and db.skin or ns.Skins.DEFAULT
end

function ns.SetSkin(id)
  if not ns.Skins.Valid(id) then
    return false
  end
  db.skin = id
  ns.UI.SetSkin(db.skin, db.skinMotion)
  ns.Options.Sync()
  return true
end

function ns.GetSkinMotion()
  return db and db.skinMotion and true or false
end

function ns.SetSkinMotion(value)
  db.skinMotion = value and true or false
  ns.UI.SetSkin(db.skin, db.skinMotion)
end

function ns.GetFlashChanges()
  return db and db.flashChanges and true or false
end

function ns.SetFlashChanges(value)
  db.flashChanges = value and true or false
  ns.UI.SetFlashEnabled(db.flashChanges)
end

function ns.GetShowHeaders()
  return db and db.showHeaders and true or false
end

function ns.SetShowHeaders(value)
  db.showHeaders = value and true or false
  ns.Refresh()
end

-- Layout switches (account-wide), each redraws the window.
local LAYOUT_KEYS = { "tiles", "combineRows", "spacious", "classAccent", "modernFont" }

function ns.GetLayout(key)
  return db and db[key] and true or false
end

function ns.SetLayout(key, value)
  db[key] = value and true or false
  if key == "modernFont" then
    ns.UI.SetFont(db.modernFont) -- the warning cards, also with the window closed
  end
  ns.Refresh()
end

function ns.GetTiles()
  return ns.GetLayout("tiles")
end

-- Layout 1 (0.15.0, user decision 2026-11-28): headers on, gear and session
-- collapsed (their summary stays in the header). Once per install, also for
-- installs that had the headers off before.
local LAYOUT_VERSION = 1

local function applyLayoutDefaults()
  if (db.layout or 0) >= LAYOUT_VERSION then
    return
  end
  db.showHeaders = true
  db.collapsed.gear = true
  db.collapsed.session = true
  db.layout = LAYOUT_VERSION
end

-- The warning sound came with every screen alert until 0.15.1: switched off
-- once for every install (user decision 2026-11-28), then the setting rules.
local function applySoundOff()
  if db.alertSoundOff then
    return
  end
  db.alertSound = false
  db.alertSoundOff = true
end

-- Everything the window needs to lay out the sections.
local function layoutOptions()
  local opts = { headers = db.showHeaders }
  for _, key in ipairs(LAYOUT_KEYS) do
    opts[key] = db[key] and true or false
  end
  if db.tiles then
    opts.tileIds = ns.Data.GetTileIds()
  end
  return opts
end

-- Drops saved choices for rows that no longer exist (e.g. the removed
-- "vs. target" section or the main-hand skill row).
function ns.PruneRows()
  local valid = {}
  for _, section in ipairs(ns.Data.GetCatalog()) do
    for _, row in ipairs(section.rows) do
      valid[row.id] = true
    end
  end
  for id in pairs(charDB.rows) do
    if not valid[id] then
      charDB.rows[id] = nil
    end
  end
end

-- Fishing pole in combat (also with the window closed): one warning with sound
-- as each fight starts with the pole on, shown briefly and again every few
-- minutes like every screen alert (UI.SetAlert), until the pole is taken off.
-- It does not start outside combat, fishing needs the pole.
-- Own flag: InCombatLockdown() is still false during PLAYER_REGEN_DISABLED.
local inFight = false
local fishingFight = false -- this fight's warning came

local function fishingWarningWanted()
  return ns.IsRowEnabled("warn_fishing_combat") and ns.Skills.hasFishingPole()
end

-- After combat, gear and settings changes.
function ns.UpdateFishingAlert()
  if not fishingWarningWanted() then
    ns.UI.SetAlert("fishing", nil)
    fishingFight = false
  elseif not inFight then
    fishingFight = false -- the next fight warns again
  elseif not fishingFight then
    fishingFight = true
    ns.UI.SetAlert("fishing", nil) -- a new fight: a new warning with its sound
    ns.UI.SetAlert("fishing", L.WARN_FISHING_COMBAT)
  end
end

function ns.IsInFight()
  return inFight
end

function ns.SetInFight(value)
  inFight = value
  ns.UpdateFishingAlert()
end

-- Blizzard's damage meter is cleared once per group the player joins (the
-- same call as its own "reset all sessions" menu entry). The game sends no
-- GROUP_JOINED on a login or /reload inside a group, so those keep the numbers.
-- GROUP_FORMED and GROUP_JOINED can both come for one group: its partyGUID
-- makes that one reset; without a readable GUID, one per JOIN_SAME_GROUP seconds.
-- The group must last METER_GROUP_HOLD seconds first (user request 2026-11-29:
-- someone joining and leaving at once must not clear it); GROUP_LEFT cancels.
-- The hold counts from the moment a second member is in (GetNumGroupMembers on
-- GROUP_ROSTER_UPDATE), not from GROUP_FORMED: that one comes when the player
-- sends an invite, so the meter was cleared the moment the other one accepted,
-- or even when nobody came (bug 2026-12-05). Back to one member cancels.
-- Layer hops: a short group only to change the layer, left again after a few
-- seconds (up to about 20 s for the inviting side) and never fighting. So the
-- hold is 60 s, and the first fight in the group clears at once (user request
-- 2026-12-05: clearing for every layer hop makes no sense).
local JOIN_SAME_GROUP = 2
local METER_GROUP_HOLD = 60
local meterGroup, meterResetAt
local meterRun, meterWatch = 0, nil -- run counter of the hold timer; { group, timer } of the group waited for

function ns.GetResetMeterOnJoin()
  return db and db.resetMeterOnJoin and true or false
end

function ns.SetResetMeterOnJoin(value)
  db.resetMeterOnJoin = value and true or false
end

function ns.GetFlightTimes()
  return db and db.flightTimes and true or false
end

function ns.SetFlightTimes(value)
  ns.Flights.SetEnabled(value)
end

function ns.GetFlightBar()
  return db and db.flightBar and true or false
end

function ns.SetFlightBar(value)
  ns.Flights.SetBar(value)
end

function ns.GetFlightLanding()
  return db and db.flightLanding and true or false
end

function ns.SetFlightLanding(value)
  db.flightLanding = value and true or false
end

function ns.GetFlightBarUnknown()
  return db and db.flightBarUnknown and true or false
end

function ns.SetFlightBarUnknown(value)
  ns.Flights.SetBarUnknown(value)
end

function ns.GetAlertSound()
  return db and db.alertSound and true or false
end

function ns.SetAlertSound(value)
  db.alertSound = value and true or false
end

-- Screen alerts back to their default place (on top of the raid warnings),
-- the icon row back under them.
function ns.ResetAlertPosition()
  db.alertPos, db.iconPos = false, false
  ns.UI.PlaceAlerts()
  ns.UI.IconRow.redraw()
end

function ns.GetCombatBanner()
  return db and db.combatBanner and true or false
end

function ns.SetCombatBanner(value)
  db.combatBanner = value and true or false
end

function ns.GetLowWarning()
  return db and db.lowWarning and true or false
end

function ns.SetLowWarning(value)
  db.lowWarning = value and true or false
  ns.Warnings.CheckLow()
end

function ns.GetVersionCheck()
  return db and db.versionCheck and true or false
end

function ns.SetVersionCheck(value)
  db.versionCheck = value and true or false
  if db.versionCheck then
    ns.Version.Announce()
  end
end

function ns.GetBuffsStay()
  return db and db.buffsStay and true or false
end

function ns.SetBuffsStay(value)
  db.buffsStay = value and true or false
  ns.Warnings.Update(true)
end

-- The game's red "Not enough mana / rage / energy ..." text and the voice of the
-- character with it. Blizzard's UIErrorsFrame shows the text and plays the voice
-- in one place (TryDisplayMessage) and skips both for a message type switched off
-- with its own SetMessageTypeEnabled. The event itself still reaches addons.
local NO_POWER_TYPES = {
  "LE_GAME_ERR_OUT_OF_MANA",
  "LE_GAME_ERR_OUT_OF_RAGE",
  "LE_GAME_ERR_OUT_OF_ENERGY",
  "LE_GAME_ERR_OUT_OF_FOCUS",
  "LE_GAME_ERR_OUT_OF_COMBO_POINTS",
  "LE_GAME_ERR_OUT_OF_HEALTH",
  "LE_GAME_ERR_OUT_OF_SOUL_SHARDS",
  "LE_GAME_ERR_OUT_OF_POWER_DISPLAY", -- "Not enough %s"
}
local noPowerMuted = false -- the types are switched off by us

-- The same messages by their text, whatever type they come with (combo points
-- arrive as a general spell error too), and "not ready yet": cooldowns, which
-- retail hides by itself but Forever's shorter list does not, and abilities that
-- wait for something (Riposte, Overpower: "You can't do that yet").
local MUTED_TEXTS = {
  muteNoPower = {
    "ERR_OUT_OF_MANA",
    "ERR_OUT_OF_RAGE",
    "ERR_OUT_OF_ENERGY",
    "ERR_OUT_OF_FOCUS",
    "ERR_OUT_OF_COMBO_POINTS",
    "ERR_OUT_OF_HEALTH",
    "ERR_OUT_OF_SOUL_SHARDS",
    "SPELL_FAILED_NO_COMBO_POINTS",
  },
  muteNotReady = {
    "ERR_ABILITY_COOLDOWN",
    "ERR_SPELL_COOLDOWN",
    "SPELL_FAILED_NOT_READY",
    "SPELL_FAILED_CASTER_AURASTATE",
    "SPELL_FAILED_TARGET_AURASTATE",
  },
}
local mutedTexts -- text in the client's language -> setting, built at login

local function mutedBy(message)
  if type(message) ~= "string" or ns.Util.isSecret(message) then
    return nil
  end
  local setting = mutedTexts[message]
  return setting and db[setting] and setting or nil
end

-- Blizzard's frame asks its own ShouldDisplayMessageType before it shows the
-- text and plays the voice: answer "no" for a muted text, else ask the original.
local function installTextFilter()
  local frame = UIErrorsFrame
  local original = type(frame) == "table" and frame.ShouldDisplayMessageType or nil
  if mutedTexts or type(original) ~= "function" then
    return
  end
  mutedTexts = {}
  for setting, names in pairs(MUTED_TEXTS) do
    for _, name in ipairs(names) do
      local message = _G[name]
      if type(message) == "string" and message ~= "" then
        mutedTexts[message] = setting
      end
    end
  end
  frame.ShouldDisplayMessageType = function(self, messageType, message) -- luacheck: ignore 122
    local setting = mutedBy(message)
    ns.Log.Add("errors", "shown", messageType, "muted", setting or "no")
    if setting then
      return false
    end
    return original(self, messageType, message)
  end
end

local function applyMuteNoPower()
  if db.muteNoPower or db.muteNotReady then
    installTextFilter()
  end
  local mute = db.muteNoPower and true or false
  if mute == noPowerMuted then
    return -- never touched while the setting is off
  end
  local frame = UIErrorsFrame
  local setEnabled = type(frame) == "table" and frame.SetMessageTypeEnabled or nil
  if type(setEnabled) ~= "function" then
    ns.Log.State("errors", "mute", "on", mute, "types", 0)
    return
  end
  local types = 0
  for _, name in ipairs(NO_POWER_TYPES) do
    local messageType = _G[name]
    if type(messageType) == "number" then
      ns.Util.call(setEnabled, frame, messageType, not mute)
      types = types + 1
    end
  end
  noPowerMuted = mute
  ns.Log.State("errors", "mute", "on", mute, "types", types)
end

function ns.GetMuteNoPower()
  return db and db.muteNoPower and true or false
end

function ns.SetMuteNoPower(value)
  db.muteNoPower = value and true or false
  applyMuteNoPower()
end

function ns.GetMuteNotReady()
  return db and db.muteNotReady and true or false
end

function ns.SetMuteNotReady(value)
  db.muteNotReady = value and true or false
  applyMuteNoPower()
end

function ns.GetRepairCost()
  return db and db.repairCost and true or false
end

function ns.SetRepairCost(value)
  db.repairCost = value and true or false
end

function ns.GetAutoRepair()
  return db and db.autoRepair and true or false
end

function ns.SetAutoRepair(value)
  db.autoRepair = value and true or false
end

-- MERCHANT_SHOW: the repair costs in the chat, or repaired right away.
local function onMerchantShow()
  local U = ns.Util
  if not (db.repairCost or db.autoRepair) then
    return
  end
  local canHere = U.call(CanMerchantRepair)
  if U.isSecret(canHere) or not canHere then
    return
  end
  local cost, canRepair = U.call(GetRepairAllCost)
  cost = U.num(cost)
  if not cost or cost <= 0 or U.isSecret(canRepair) then
    return
  end
  local price = ns.Session.FormatMoney(cost, true)
  if db.autoRepair and canRepair then
    local money = U.num(U.call(GetMoney))
    if money and money >= cost then
      U.call(RepairAllItems)
      ns.Print(string.format(L.REPAIR_DONE_FMT, price))
    else
      ns.Print(string.format(L.REPAIR_NO_MONEY_FMT, price))
    end
  elseif db.repairCost then
    ns.Print(string.format(L.REPAIR_COST_FMT, price))
  end
end

local function resetMeterNow(group)
  local meter = type(C_DamageMeter) == "table" and C_DamageMeter or nil
  local reset = meter and meter.ResetAllCombatSessions
  if not db.resetMeterOnJoin or type(reset) ~= "function" then
    return
  end
  local now = ns.Util.num(ns.Util.call(GetTime))
  if group then
    if group == meterGroup then
      return
    end
  elseif meterGroup == nil and meterResetAt and now and now - meterResetAt < JOIN_SAME_GROUP then
    return
  end
  meterGroup, meterResetAt = group, now
  ns.Log.Add("meter", "reset", "group", group ~= nil)
  if pcall(reset) then
    print(ns.Util.chatPrefix() .. ": " .. L.METER_RESET_DONE)
  end
end

local function groupMembers()
  return ns.Util.num(ns.Util.call(GetNumGroupMembers))
end

-- The group waited for: the hold timer runs while it has two members or more.
local function meterCheck()
  local watch = meterWatch
  if not watch or not db.resetMeterOnJoin then
    return
  end
  local members = groupMembers()
  if not members or members < 2 then
    if watch.timer then
      meterRun = meterRun + 1 -- back to one: the running hold no longer counts
      watch.timer = nil
    end
    return
  end
  local after = type(C_Timer) == "table" and C_Timer.After or nil
  if watch.timer or type(after) ~= "function" then
    return
  end
  meterRun = meterRun + 1
  local run = meterRun
  watch.timer = run
  after(METER_GROUP_HOLD, function()
    if meterRun ~= run or meterWatch ~= watch then
      return
    end
    local now = groupMembers()
    if not now or now < 2 then
      watch.timer = nil
      return
    end
    meterWatch = nil
    resetMeterNow(watch.group or nil)
  end)
end

-- GROUP_JOINED / GROUP_FORMED: clear only once the group has had a second
-- member for METER_GROUP_HOLD seconds without a GROUP_LEFT.
local function resetMeterOnJoin(partyGUID)
  if not db.resetMeterOnJoin then
    return
  end
  local group = ns.Util.str(partyGUID) or false
  if not (meterWatch and meterWatch.group == group) then -- formed and joined for one group: one watch
    meterRun = meterRun + 1
    meterWatch = { group = group }
  end
  meterCheck()
end

local function meterGroupLeft()
  meterRun = meterRun + 1
  meterWatch = nil
end

-- PLAYER_REGEN_DISABLED: a fight with two members or more makes the group a
-- real one; a layer hop group does not fight.
local function meterFight()
  local watch = meterWatch
  if not watch or not db.resetMeterOnJoin then
    return
  end
  local members = groupMembers()
  if not members or members < 2 then
    return
  end
  meterRun = meterRun + 1
  meterWatch = nil
  resetMeterNow(watch.group or nil)
end

function ns.IsLocked()
  return db and db.locked and true or false
end

function ns.SetLocked(value)
  db.locked = value and true or false
  if ns.Options then
    ns.Options.Sync()
  end
end

-- The place in the settings window where the stats window sits as the live
-- preview while the settings are open, else nil (Options.lua).
local function previewHost()
  return ns.Options and ns.Options.PreviewHost() or nil
end

-- No moving or resizing by mouse: locked, or shown as the settings' preview.
function ns.IsFixed()
  return ns.IsLocked() or previewHost() ~= nil
end

local function inCombat()
  return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

-- Whether the window should be visible from dock state, open state and the
-- combat mode. Explicit /isistats show/hide still works in every mode.
local function wantedVisible()
  if previewHost() then
    return true
  end
  local mode = db.combatMode
  if mode == "only" then
    return inFight
  end
  if mode == "hide" and inFight then
    return false
  end
  local cf = _G.CharacterFrame
  if db.dock then
    return cf ~= nil and cf:IsShown()
  end
  return db.shown == true
end

function ns.ApplyCombatVisibility()
  local frame = ns.UI.GetFrame()
  if not frame then
    return
  end
  if wantedVisible() then
    ns.ApplyPosition()
    frame:Show()
  else
    frame:Hide()
  end
end

function ns.GetCombatMode()
  return db and db.combatMode or "always"
end

function ns.SetCombatMode(mode)
  if mode ~= "hide" and mode ~= "only" then
    mode = "always"
  end
  db.combatMode = mode
  ns.ApplyCombatVisibility()
  if ns.Options then
    ns.Options.Sync()
  end
end

function ns.IsDocked()
  return db and db.dock and true or false
end

local function out(msg)
  print(ns.Util.chatPrefix() .. ": " .. tostring(msg))
end
ns.Print = out

local function characterFrame()
  return _G.CharacterFrame
end

local function isDockedNow()
  local cf = characterFrame()
  return db.dock and cf and cf:IsShown()
end

-- ---------------------------------------------------------------- position

function ns.ApplyPosition()
  local frame = ns.UI.GetFrame()
  if not frame then
    return
  end
  local host = previewHost()
  if host then
    -- Natural size, at most as tall as its place (a longer list scrolls).
    frame:SetScale(1)
    ns.UI.SetUserHeight(host:GetHeight())
    ns.UI.SetBackgroundAlpha((db.alpha or 100) / 100)
    frame:SetFrameStrata("FULLSCREEN") -- over the settings window
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    return
  end
  frame:SetFrameStrata("MEDIUM")
  frame:SetScale(db.scale or 1)
  ns.UI.SetUserHeight(db.height)
  ns.UI.SetBackgroundAlpha((db.alpha or 100) / 100)
  frame:ClearAllPoints()
  if isDockedNow() then
    frame:SetPoint("TOPLEFT", characterFrame(), "TOPRIGHT", 2, 0)
  elseif db.pos then
    local p = db.pos
    frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  else
    frame:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
  end
end

function ns.IsAnchoredToCharacter()
  return isDockedNow() and true or false
end

function ns.OnScaleChanged(scale, savePosition)
  db.scale = math.floor(scale * 100 + 0.5) / 100
  if savePosition then
    ns.SavePosition()
  end
end

-- h: dragged height in pixels, nil = fit the content again.
function ns.OnHeightChanged(h, savePosition)
  db.height = h or 0
  if savePosition then
    ns.SavePosition()
  end
end

function ns.SavePosition()
  local frame = ns.UI.GetFrame()
  local point, _, relativePoint, x, y = frame:GetPoint(1)
  if point then
    db.pos = { point, relativePoint, x, y }
  end
end

function ns.OnDragStart()
  if db.dock then
    db.dock = false
    db.shown = true
  end
end

function ns.GetOptionsPosition()
  return db and db.optionsPos or nil
end

function ns.SetOptionsPosition(pos)
  db.optionsPos = pos
end

function ns.ToggleDock()
  db.dock = not db.dock
  if db.dock then
    out(L.CMD_DOCKED)
    local cf = characterFrame()
    if cf and not cf:IsShown() and not previewHost() then
      ns.UI.GetFrame():Hide()
    end
  else
    db.shown = true
    out(L.CMD_FREE)
  end
  ns.ApplyPosition()
  if ns.Options then
    ns.Options.Sync()
  end
end

-- ---------------------------------------------------------------- show / refresh

local pending = false
local REFRESH_CALM = 0.15 -- s: changes within this time make one refresh
local REFRESH_FIGHT = 0.5 -- the same in a fight

-- C_Timer.After through call(); false when the game has no timer.
local function after(seconds, fn)
  local timer = type(C_Timer) == "table" and C_Timer.After or nil
  if type(timer) ~= "function" then
    return false
  end
  ns.Util.call(timer, seconds, fn)
  return true
end

function ns.Refresh()
  pending = false
  local frame = ns.UI.GetFrame()
  if not frame or not frame:IsShown() then
    return
  end
  -- Through call() and plain checks: a secret value must not be concatenated.
  local level = ns.Util.num(ns.Util.call(UnitLevel, "player"))
  local class, classToken = ns.Util.call(UnitClass, "player")
  ns.UI.SetTitle(ns.Util.str(class), level, db.classAccent and ns.Util.str(classToken) or nil)
  ns.UI.SetFlashEnabled(db.flashChanges)
  ns.UI.Render(ns.Data.Collect(), db.collapsed, layoutOptions())
end

function ns.RequestRefresh()
  local frame = ns.UI.GetFrame()
  if pending or not frame or not frame:IsShown() then
    return
  end
  pending = true
  -- In a fight auras and stats change all the time: refresh less often.
  if not after(ns.IsInFight() and REFRESH_FIGHT or REFRESH_CALM, ns.Refresh) then
    ns.Refresh() -- no timer: at once
  end
end

function ns.ToggleSection(key)
  db.collapsed[key] = not db.collapsed[key] or nil
  ns.Refresh()
end

function ns.Show()
  if not isDockedNow() then
    db.shown = true
  end
  ns.ApplyPosition()
  ns.UI.GetFrame():Show()
end

function ns.Hide()
  db.shown = false
  ns.UI.GetFrame():Hide()
end

function ns.Toggle()
  if ns.UI.GetFrame():IsShown() then
    ns.Hide()
  else
    ns.Show()
  end
end

function IsiStats_OnAddonCompartmentClick()
  ns.Toggle()
end

-- ---------------------------------------------------------------- character frame

local function hookCharacterFrame()
  local cf = characterFrame()
  if not cf or cf.isiStatsForeverHooked then
    return
  end
  cf.isiStatsForeverHooked = true
  cf:HookScript("OnShow", function()
    if db.dock then
      ns.ApplyCombatVisibility()
    end
  end)
  cf:HookScript("OnHide", function()
    if db.dock then
      ns.ApplyCombatVisibility()
    end
  end)
end

-- ---------------------------------------------------------------- events

local REFRESH_EVENTS = {
  "PLAYER_EQUIPMENT_CHANGED",
  "PLAYER_LEVEL_UP",
  "SKILL_LINES_CHANGED",
  "CHARACTER_POINTS_CHANGED",
  "UPDATE_SHAPESHIFT_FORM",
  "COMBAT_RATING_UPDATE",
  "PLAYER_TARGET_CHANGED",
  "PLAYER_XP_UPDATE",
  "TIME_PLAYED_MSG",
  "UPDATE_EXHAUSTION",
  "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED",
  "PLAYER_AVG_ITEM_LEVEL_UPDATE", -- the item level row
  "QUEST_LOG_UPDATE", -- the finished quests row
}
-- The game hides hit, expertise and glancing in combat: read them on these
-- events, also while the window is hidden (e.g. "show only in combat").
local PRIME_EVENTS = {
  PLAYER_EQUIPMENT_CHANGED = true,
  PLAYER_LEVEL_UP = true,
  SKILL_LINES_CHANGED = true,
  CHARACTER_POINTS_CHANGED = true,
  COMBAT_RATING_UPDATE = true,
  PLAYER_REGEN_ENABLED = true,
}
local BUFF_EVENTS = {
  UNIT_AURA = true,
  UNIT_LEVEL = true,
  PLAYER_LEVEL_UP = true,
  PLAYER_REGEN_ENABLED = true,
}
-- New numbers of Blizzard's damage meter (the fight DPS row).
local METER_EVENTS = {
  DAMAGE_METER_COMBAT_SESSION_UPDATED = true,
  DAMAGE_METER_CURRENT_SESSION_UPDATED = true,
  DAMAGE_METER_RESET = true,
}
local UNIT_EVENTS = {
  "UNIT_STATS",
  "UNIT_AURA",
  "UNIT_ATTACK_POWER",
  "UNIT_RANGED_ATTACK_POWER",
  "UNIT_DAMAGE",
  "UNIT_RANGEDDAMAGE",
  "UNIT_ATTACK_SPEED",
  "UNIT_RESISTANCES",
  "UNIT_MAXHEALTH",
  "UNIT_MAXPOWER",
  "UNIT_DEFENSE",
  "UNIT_LEVEL", -- player only: fires for every nameplate and group member otherwise
}

-- UNIT_AURA often comes several times in one frame (raids, procs): the buff
-- and warning checks run once at the next frame for all of them.
local auraPending = false
local function auraUpdate()
  if not auraPending then
    return -- already run by FlushAuras
  end
  auraPending = false
  ns.Buffs.Update()
  ns.Warnings.Update()
end

-- Runs a pending aura check now (the load test, after each UNIT_AURA).
function ns.FlushAuras()
  auraUpdate()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, arg1, arg2, ...)
  if event == "ADDON_LOADED" then
    if arg1 ~= addonName then
      return
    end
    IsiStatsDB = IsiStatsDB or {}
    db = IsiStatsDB
    for k, v in pairs(DEFAULTS) do
      if db[k] == nil then
        db[k] = type(v) == "table" and {} or v
      end
    end
    applyLayoutDefaults()
    applySoundOff()
    ns.ErrorLog.Install(db)
    ns.Log.Init(db)
    ns.Flights.Init(db)
    ns.ItemLevel.Init(db)
    ns.Ammo.Init(db)
    ns.LootLog.Init(db)
    ns.ChatHistory.Reserve(db) -- before PLAYER_LOGIN
    IsiStatsCharDB = IsiStatsCharDB or {}
    charDB = IsiStatsCharDB
    charDB.rows = charDB.rows or {}
    charDB.swings = nil -- left over from test builds that counted swings
    charDB.questItemQuests, charDB.questItemTold = nil, nil -- quest item check, removed 2026-12-05
    ns.LevelTime.Init(charDB)
    ns.History.Init(charDB)
    ns.Session.Init(charDB)
    ns.Buffs.Init(charDB)
    ns.PruneRows()
    self:UnregisterEvent("ADDON_LOADED")
  elseif event == "PLAYER_LOGIN" then
    ns.UI.SetFont(db.modernFont)
    ns.UI.SetSkin(db.skin, db.skinMotion)
    ns.UI.Create()
    ns.Options.Register()
    hookCharacterFrame()
    ns.ItemLevel.Setup()
    ns.Ammo.Setup()
    ns.LootLog.Setup()
    ns.Vip.Setup()
    ns.Warnings.SetupLow()
    ns.ChatHistory.Setup(db)
    applyMuteNoPower()
    ns.Version.Setup()
    for _, e in ipairs(REFRESH_EVENTS) do
      pcall(self.RegisterEvent, self, e)
    end
    for e in pairs(METER_EVENTS) do
      pcall(self.RegisterEvent, self, e)
    end
    for _, e in ipairs(UNIT_EVENTS) do
      pcall(self.RegisterUnitEvent, self, e, "player")
    end
    for e in pairs(ns.Tracking.EVENTS) do
      pcall(self.RegisterEvent, self, e)
    end
    for e in pairs(ns.Flights.EVENTS) do
      pcall(self.RegisterEvent, self, e)
    end
    for e in pairs(ns.Session.EVENTS) do
      pcall(self.RegisterEvent, self, e)
    end
    for e in pairs(ns.History.EVENTS) do
      pcall(self.RegisterEvent, self, e)
    end
    for e in pairs(ns.LootLog.EVENTS) do
      pcall(self.RegisterEvent, self, e)
    end
    for e in pairs(ns.TargetInfo.EVENTS) do
      pcall(self.RegisterEvent, self, e)
    end
    for e in pairs(ns.Warnings.EVENTS) do
      if e ~= "UNIT_AURA" then -- registered for the player only, above
        pcall(self.RegisterEvent, self, e)
      end
    end
    for e, unit in pairs(ns.Warnings.UNIT_EVENTS) do
      pcall(self.RegisterUnitEvent, self, e, unit)
    end
    for e, unit in pairs(ns.Warnings.CAST_EVENTS) do
      pcall(self.RegisterUnitEvent, self, e, unit)
    end
    for e, unit in pairs(ns.Data.MANA_EVENTS) do
      pcall(self.RegisterUnitEvent, self, e, unit)
    end
    pcall(self.RegisterEvent, self, ns.Warnings.ERROR_EVENT)
    pcall(self.RegisterEvent, self, ns.Warnings.TRADE_EVENT)
    for e in pairs(ns.Buffs.MAP_EVENTS) do
      pcall(self.RegisterEvent, self, e)
    end
    pcall(self.RegisterEvent, self, ns.Buffs.ITEM_EVENT)
    ns.Data.Prime()
    pcall(self.RegisterEvent, self, "LOADING_SCREEN_ENABLED")
    pcall(self.RegisterEvent, self, "GROUP_JOINED")
    pcall(self.RegisterEvent, self, "GROUP_FORMED")
    pcall(self.RegisterEvent, self, "GROUP_LEFT")
    pcall(self.RegisterEvent, self, "GROUP_ROSTER_UPDATE")
    pcall(self.RegisterEvent, self, "ITEM_DATA_LOAD_RESULT")
    pcall(self.RegisterEvent, self, "MERCHANT_SHOW")
    ns.Log.Login(out)
    ns.Warnings.OnLoading()
    ns.Buffs.SetLoading(false)
    ns.Buffs.CheckMap()
    ns.Tracking.Schedule()
    ns.SetInFight(inCombat()) -- a reload during a fight
    ns.Warnings.Update() -- after the fight flag
    if db.combatMode ~= "always" then
      ns.ApplyCombatVisibility()
    elseif db.shown and not db.dock then
      ns.Show()
    end
    -- Played time for "time on this level"; the shown time ticks on.
    ns.LevelTime.Request()
    ns.LevelTime.Start()
    ns.History.Start()
    if type(C_Timer) == "table" and C_Timer.NewTicker then
      C_Timer.NewTicker(30, function()
        ns.RequestRefresh()
        ns.StatsPage.Refresh() -- only while it is open
        ns.Warnings.Update() -- poisons and imbues run out without an event
        ns.Tracking.Update() -- safety net: a tracking switch without any event we listen to
      end)
    end
  else
    if ns.TargetInfo.EVENTS[event] then
      ns.TargetInfo.OnEvent(event, arg1) -- target info; the others may use the event too
    end
    if event == "GROUP_JOINED" or event == "GROUP_FORMED" then
      resetMeterOnJoin(arg2)
      return
    elseif METER_EVENTS[event] then
      if ns.IsRowEnabled("fight_dps") then
        ns.RequestRefresh()
      end
      return
    elseif event == "GROUP_LEFT" then
      meterGroupLeft()
      return
    elseif event == "GROUP_ROSTER_UPDATE" then
      meterCheck()
      return
    elseif event == ns.Warnings.TRADE_EVENT then
      ns.Warnings.OnTradeSkillShow()
      return
    elseif event == "ITEM_DATA_LOAD_RESULT" then
      ns.Warnings.OnItemLoaded(arg1)
      return
    elseif event == "MERCHANT_SHOW" then
      ns.Session.OnEvent(event) -- the costs before an automatic repair
      onMerchantShow()
      return
    elseif ns.Data.MANA_EVENTS[event] then
      ns.Data.OnManaCast(event, arg1, arg2, ...)
      ns.Warnings.OnCastDone(...)
    elseif ns.Warnings.CAST_EVENTS[event] or event == ns.Warnings.ERROR_EVENT then
      ns.Warnings.OnCastEvent(event, arg1, arg2, ...)
      return
    elseif event == "UNIT_AURA" then
      if not auraPending then
        auraPending = true
        if not after(0, auraUpdate) then
          auraUpdate()
        end
      end
      ns.RequestRefresh()
      return
    end
    if event == "TIME_PLAYED_MSG" then
      ns.LevelTime.OnTimePlayed(arg1, arg2)
    elseif event == "PLAYER_LEVEL_UP" then
      ns.LevelTime.OnLevelUp(arg1, arg2, ...)
      ns.History.OnLevelUp(arg1)
      ns.StatsPage.Refresh()
      -- Defaults depend on the level (60): build them again once the game
      -- reports the new level (UnitLevel lags behind this event).
      rowDefaults = nil
      after(1, function()
        rowDefaults = nil
        ns.RequestRefresh()
      end)
    elseif event == "PLAYER_XP_UPDATE" then
      ns.LevelTime.OnXPUpdate()
    end
    if ns.Flights.EVENTS[event] then
      ns.Flights.OnEvent(event)
    end
    if event == ns.Buffs.ITEM_EVENT then
      ns.Buffs.Update() -- the sleeping bag came or went
      ns.Ammo.Update() -- free slots on the backpack (no item slot button)
    end
    if ns.LootLog.EVENTS[event] then
      ns.LootLog.OnEvent(event, arg1, arg2, ...)
    end
    if ns.History.EVENTS[event] then
      ns.History.OnEvent(event, arg1, arg2)
    end
    if ns.Session.EVENTS[event] then
      ns.Session.OnEvent(event, arg1)
    end
    if PRIME_EVENTS[event] then
      ns.Data.Prime()
    end
    if ns.Tracking.EVENTS[event] and ns.Tracking.Relevant(event, arg1) then
      ns.Tracking.Schedule()
    end
    if ns.Buffs.MAP_EVENTS[event] then
      ns.Buffs.CheckMap()
      ns.Warnings.OnMapChanged()
    end
    if event == "LOADING_SCREEN_ENABLED" then
      ns.Warnings.OnLoading()
      ns.Buffs.SetLoading(true)
    elseif event == "LOADING_SCREEN_DISABLED" or event == "PLAYER_ENTERING_WORLD" then
      ns.Warnings.OnLoading()
      ns.Buffs.SetLoading(false)
    elseif BUFF_EVENTS[event] then
      ns.Buffs.Update()
    end
    if event == "PLAYER_EQUIPMENT_CHANGED" then
      ns.UpdateFishingAlert()
    end
    if event == "PLAYER_REGEN_DISABLED" then
      ns.SetInFight(true)
      meterFight()
      if db.combatBanner then
        ns.UI.ShowCombatBanner(L.COMBAT_START, "bad")
      end
    elseif event == "PLAYER_REGEN_ENABLED" then
      ns.SetInFight(false)
      if db.combatBanner then
        ns.UI.ShowCombatBanner(L.COMBAT_END, "good")
      end
    end
    if ns.Warnings.EVENTS[event] or ns.Warnings.UNIT_EVENTS[event] then
      ns.Warnings.Update() -- after SetInFight
    end
    if (event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED") and db.combatMode ~= "always" then
      ns.ApplyCombatVisibility()
    end
    ns.RequestRefresh()
  end
end)

-- ---------------------------------------------------------------- performance

-- Like Blizzard's addon list (AddonList.lua FormatProfilerPercent).
local function profilerPercent(share)
  local pct = share * 100
  if pct >= 1 then
    return string.format("%.0f%%", pct)
  elseif pct >= 0.1 then
    return string.format("%.1f%%", pct)
  elseif pct >= 0.01 then
    return string.format("%.2f%%", pct)
  end
  return "0%"
end

-- /isistats perf: this addon's CPU share of the game, computed as Blizzard's
-- addon list does (addon / (game - all addons + addon)), its share of all
-- addons, and its memory.
local function printPerf()
  local U = ns.Util
  local profiler = type(C_AddOnProfiler) == "table" and C_AddOnProfiler or {}
  local metrics = type(Enum) == "table" and Enum.AddOnProfilerMetric or {}
  if U.call(profiler.IsEnabled) ~= true then
    out(L.PERF_OFF)
  else
    local function share(metric)
      local app = U.num(U.call(profiler.GetApplicationMetric, metric))
      local all = U.num(U.call(profiler.GetOverallMetric, metric))
      local own = U.num(U.call(profiler.GetAddOnMetric, addonName, metric))
      if not (app and all and own) or app - all + own <= 0 then
        return "?", "?"
      end
      return profilerPercent(own / (app - all + own)), all > 0 and profilerPercent(own / all) or "0%"
    end
    local recent, recentOfAddons = share(metrics.RecentAverageTime or 1)
    local session, sessionOfAddons = share(metrics.SessionAverageTime or 0)
    local peak = share(metrics.PeakTime or 4)
    out(string.format(L.PERF_CPU_FMT, recent, session, peak))
    out(string.format(L.PERF_ADDONS_FMT, recentOfAddons, sessionOfAddons))
  end
  U.call(UpdateAddOnMemoryUsage)
  local kb = U.num(U.call(GetAddOnMemoryUsage, addonName))
  if kb then
    out(string.format(L.PERF_MEMORY_FMT, kb))
  end
end

-- ---------------------------------------------------------------- slash

SLASH_ISISTATS1 = "/isistats"
SLASH_ISISTATS2 = "/istats"
SlashCmdList.ISISTATS = function(msg)
  local cmd, arg = strtrim(msg or ""):lower():match("^(%S*)%s*(.-)$")
  if cmd == "" then
    ns.Toggle()
  elseif cmd == "show" then
    ns.Show()
  elseif cmd == "hide" then
    ns.Hide()
  elseif cmd == "config" or cmd == "options" or cmd == "settings" then
    ns.Options.Open()
  elseif cmd == "stats" then
    ns.Options.Open("stats")
  elseif cmd == "dock" then
    if not db.dock then
      ns.ToggleDock()
    end
  elseif cmd == "free" or cmd == "undock" then
    if db.dock then
      ns.ToggleDock()
    end
    ns.Show()
  elseif cmd == "alpha" then
    local v = tonumber(arg)
    if v and v >= 0 and v <= 100 then
      ns.SetAlpha(v)
    end
    out(string.format(L.CMD_ALPHA, db.alpha))
  elseif cmd == "skin" then
    ns.SetSkin(arg)
    out(string.format(L.CMD_SKIN, L["SKIN_" .. ns.GetSkin():upper()], table.concat(ns.Skins.ORDER, ", ")))
  elseif cmd == "scale" then
    local v = tonumber(arg)
    if v and v >= 0.5 and v <= 2 then
      db.scale = v
      ns.ApplyPosition()
    end
    out(string.format(L.CMD_SCALE, db.scale))
  elseif cmd == "reset" then
    local errors = db.errors -- the error log survives a settings reset
    local testLog = db.testLog -- so does the test log
    local chatHistory = db.chatHistory -- so do the sent chat lines
    -- and the flight times (with Frequent Flier too) and a running flight
    local flights, flightNames, master, stats = db.flights, db.flightNames, db.lastFlightMaster, db.flightStats
    local flightsPerk, activeFlight = db.flightsPerk, db.activeFlight
    IsiStatsDB = {}
    db = IsiStatsDB
    for k, v in pairs(DEFAULTS) do
      db[k] = type(v) == "table" and {} or v
    end
    db.errors = errors
    db.testLog = testLog
    db.chatHistory = chatHistory
    db.flights, db.flightNames, db.lastFlightMaster, db.flightStats = flights, flightNames, master, stats
    db.flightsPerk, db.activeFlight = flightsPerk, activeFlight
    applyLayoutDefaults()
    applySoundOff()
    -- every module that keeps IsiStatsDB gets the new table (audit 2026-12-17:
    -- item level, ammo and loot switches went to the old one until a /reload)
    ns.ErrorLog.Install(db)
    ns.Log.Init(db)
    ns.Flights.Init(db)
    ns.ItemLevel.Init(db)
    ns.Ammo.Init(db)
    ns.LootLog.Init(db)
    ns.ChatHistory.Setup(db)
    applyMuteNoPower()
    ns.ItemLevel.UpdateCharacter()
    ns.ItemLevel.UpdateBags()
    ns.Ammo.Update()
    ns.ApplyPosition()
    ns.UI.SetFont(db.modernFont)
    ns.UI.SetSkin(db.skin, db.skinMotion)
    ns.UI.PlaceAlerts()
    ns.ResetRows()
    ns.Options.Place()
    ns.Options.Sync()
    out(L.CMD_RESET)
  elseif cmd == "lock" or cmd == "unlock" then
    ns.SetLocked(cmd == "lock")
    out(cmd == "lock" and L.CMD_LOCKED or L.CMD_UNLOCKED)
  elseif cmd == "alerts" then
    if arg == "reset" then
      ns.ResetAlertPosition()
      out(L.CMD_ALERTS_RESET)
    else
      out(ns.UI.MoveAlerts() and L.CMD_ALERTS_MOVE or L.CMD_ALERTS_DONE)
    end
  elseif cmd == "chat" and arg == "clear" then
    ns.ChatHistory.Clear()
    out(L.CHAT_CLEARED)
  elseif cmd == "session" and arg == "reset" then
    ns.Session.Reset()
    ns.RequestRefresh()
    out(L.SESSION_RESET)
  elseif cmd == "levels" then
    ns.LevelTime.PrintLevels(out)
  elseif cmd == "perf" then
    printPerf()
  elseif cmd == "flights" then
    if arg == "clear" then
      ns.Flights.Clear()
      out(L.FLIGHT_CLEARED)
    else
      ns.Flights.Print(out)
    end
  elseif cmd == "errors" then
    if arg == "clear" then
      ns.ErrorLog.Clear()
      out(L.ERR_CLEARED)
    else
      ns.ErrorLog.Print(out)
    end
  elseif cmd == "log" then
    -- the mark text keeps its case; the subcommand is matched in lower case
    local rest = strtrim(msg or ""):match("^%S*%s*(.-)$")
    ns.Log.Command(arg, out, rest)
  elseif cmd == "lowtest" then
    -- Diagnosis (not in the help): the low warning through its real secret
    -- gates, opened by a curve that is 1 at any value (Warnings.LowTest).
    -- "hold": the holder only; "plain": the gates get plain 1s instead (secret gates or the faces?).
    ns.Warnings.LowTest(arg)
  elseif cmd == "vip" then
    -- Hidden VIP helper (Vip.lua): not in the help text, the settings or the README.
    out(ns.Vip.Toggle() and L.CMD_VIP_ON or L.CMD_VIP_OFF)
  elseif cmd == "debug" then
    -- Printed and kept in IsiStatsDB.lastDebug, so it can be read from the
    -- SavedVariables file after a /reload (no copying from the chat).
    local lines = {}
    ns.Data.DebugDump(function(...)
      local parts = {}
      for i = 1, select("#", ...) do
        parts[#parts + 1] = tostring((select(i, ...)))
      end
      local line = table.concat(parts, " ")
      lines[#lines + 1] = line
      print(ns.Util.chatPrefix() .. " " .. line)
    end)
    db.lastDebug = { time = type(date) == "function" and date("%Y-%m-%d %H:%M:%S") or "", lines = lines }
    out(L.DEBUG_SAVED)
  else
    out(L.CMD_HELP)
  end
end
