local _, ns = ...
local U = ns.Util
local call, num, isSecret = U.call, U.num, U.isSecret

-- Hidden VIP helper (user request 2026-11-29, idea from isiBlightfallTracker's
-- DK crosses): a red cross over Heroic Strike on the action bars while a
-- Protection warrior has 70 rage or less, so it is not pressed too early.
-- Off by default; only "/isistats vip" switches it, per character
-- (IsiStatsCharDB.vipHeroicCross). Not in the settings, README or store text.
--
-- Rage is secret in combat and must never be compared. UnitPowerPercent takes
-- a step curve (0..1 rage share -> 1 below the limit, 0 above) and its result
-- goes straight into SetAlpha, which takes secret values.
local Vip = {}
ns.Vip = Vip

-- Every rank warriors learn (SkillLineAbility 1.60.1.71037, skill line 26, class mask 1).
local HEROIC_STRIKE = {
  [78] = true,
  [284] = true,
  [285] = true,
  [1608] = true,
  [11564] = true,
  [11565] = true,
  [11566] = true,
  [11567] = true,
  [25286] = true,
}
local PROT_SKILL_LINE = 257 -- warrior Protection tree (SkillLine 1.60.1.71037; 267 is the paladin's)
local RAGE = 1 -- Enum.PowerType.Rage
local RAGE_FREE = 0.705 -- share of 100 rage: 71 and more lifts the cross ("over 70")

local BUTTON_NAMES = {}
do
  for i = 1, 12 do
    for _, bar in ipairs({
      "ActionButton",
      "MultiBarBottomLeftButton",
      "MultiBarBottomRightButton",
      "MultiBarRightButton",
      "MultiBarLeftButton",
      "MultiBar5Button",
      "MultiBar6Button",
      "MultiBar7Button",
    }) do
      BUTTON_NAMES[#BUTTON_NAMES + 1] = bar .. i
    end
  end
  for i = 1, 180 do
    BUTTON_NAMES[#BUTTON_NAMES + 1] = "BT4Button" .. i
  end
  for bar = 1, 10 do
    for button = 1, 12 do
      BUTTON_NAMES[#BUTTON_NAMES + 1] = "ElvUI_Bar" .. bar .. "Button" .. button
    end
  end
  for i = 1, 168 do
    BUTTON_NAMES[#BUTTON_NAMES + 1] = "DominosActionButton" .. i
  end
end

local overlays = {} -- button -> cross frame
local shown = {} -- cross frames on Heroic Strike right now
local curve
local prot = false

local function enabled()
  return type(IsiStatsCharDB) == "table" and IsiStatsCharDB.vipHeroicCross == true
end

function Vip.IsOn()
  return enabled()
end

-- ------------------------------------------------------------------ talents

-- Protection warrior: the Protection tree holds more points than each other
-- tree (the Camelot talent frame's tree headers: C_Traits group currency).
local function readProt()
  local _, classToken = call(UnitClass, "player")
  if isSecret(classToken) or classToken ~= "WARRIOR" then
    return false
  end
  local talents = type(C_ClassTalents) == "table" and C_ClassTalents or {}
  local traits = type(C_Traits) == "table" and C_Traits or {}
  local configID = num(call(talents.GetActiveConfigID))
  local config = configID and call(traits.GetConfigInfo, configID)
  local treeID = type(config) == "table" and type(config.treeIDs) == "table" and num(config.treeIDs[1])
  local displays = treeID and call(traits.GetGroupDisplayInfoByTreeID, treeID)
  if type(displays) ~= "table" then
    return false
  end
  local groupIDs, protGroup = {}, nil
  for _, display in ipairs(displays) do
    local groupID = type(display) == "table" and num(display.groupID)
    if groupID then
      groupIDs[#groupIDs + 1] = groupID
      if num(display.skillLineID) == PROT_SKILL_LINE then
        protGroup = groupID
      end
    end
  end
  local infos = protGroup and call(traits.GetGroupCurrencyInfo, configID, groupIDs)
  if type(infos) ~= "table" then
    return false
  end
  local spent = {}
  for _, info in ipairs(infos) do
    local groupID = type(info) == "table" and num(info.traitNodeGroupID)
    local currency = groupID and type(info.currencyInfos) == "table" and info.currencyInfos[1]
    spent[groupID or false] = type(currency) == "table" and num(currency.spent) or 0
  end
  local mine = spent[protGroup] or 0
  if mine <= 0 then
    return false
  end
  for groupID, points in pairs(spent) do
    if groupID ~= protGroup and points >= mine then
      return false
    end
  end
  return true
end

-- ------------------------------------------------------------------ buttons

-- The spell on an action button (also through a macro), or nil.
local function buttonSpell(button)
  local slot = num(button.action)
  if not slot and type(button.GetAttribute) == "function" then
    slot = num(call(button.GetAttribute, button, "action"))
  end
  slot = slot or num(rawget(button, "_state_action"))
  if not slot then
    return nil
  end
  local kind, id = call(GetActionInfo, slot)
  if isSecret(kind) or isSecret(id) then
    return nil
  elseif kind == "spell" then
    return num(id)
  elseif kind == "macro" and id then
    return num(call(GetMacroSpell, id))
  end
  return nil
end

local function cross(button)
  local overlay = overlays[button]
  if overlay then
    return overlay
  end
  overlay = CreateFrame("Frame", nil, button)
  overlay:SetAllPoints(button)
  overlay:SetFrameLevel((num(call(button.GetFrameLevel, button)) or 0) + 10)
  overlay:EnableMouse(false)
  local w, h = button:GetSize()
  w, h = num(w) or 36, num(h) or 36
  local bar = overlay:CreateTexture(nil, "OVERLAY")
  bar:SetColorTexture(1, 0, 0, 0.88)
  bar:SetPoint("LEFT")
  bar:SetPoint("RIGHT")
  bar:SetHeight(math.max(2, h * 0.24))
  local post = overlay:CreateTexture(nil, "OVERLAY")
  post:SetColorTexture(1, 0, 0, 0.88)
  post:SetPoint("TOP")
  post:SetPoint("BOTTOM")
  post:SetWidth(math.max(2, w * 0.24))
  overlay:Hide()
  overlays[button] = overlay
  return overlay
end

-- Sets every shown cross from the rage: secret-safe, see the top.
function Vip.UpdateRage()
  if #shown == 0 then
    return
  end
  local alpha = curve and call(UnitPowerPercent, "player", RAGE, false, curve)
  if not isSecret(alpha) and type(alpha) ~= "number" then
    -- no curve API: plain numbers only (out of combat or an older client)
    local rage, max = num(call(UnitPower, "player", RAGE)), num(call(UnitPowerMax, "player", RAGE))
    if not rage or not max or max <= 0 then
      return
    end
    alpha = rage / max >= RAGE_FREE and 0 or 1
  end
  for _, overlay in ipairs(shown) do
    overlay:SetAlpha(alpha)
  end
end

-- Puts the crosses on the buttons that hold Heroic Strike right now.
function Vip.Scan()
  shown = {}
  local on = enabled() and prot
  for _, name in ipairs(BUTTON_NAMES) do
    local button = rawget(_G, name)
    if type(button) == "table" then
      local visible = type(button.IsVisible) == "function" and button:IsVisible()
      local hit = on and visible and HEROIC_STRIKE[buttonSpell(button) or 0]
      if hit then
        local overlay = cross(button)
        overlay:Show()
        shown[#shown + 1] = overlay
      elseif overlays[button] then
        overlays[button]:Hide()
      end
    end
  end
  Vip.UpdateRage()
end

-- For the tests: the crosses on Heroic Strike right now.
function Vip.Crosses()
  return shown
end

function Vip.Refresh()
  prot = enabled() and readProt() or false
  Vip.Scan()
end

-- /isistats vip
function Vip.Toggle()
  if type(IsiStatsCharDB) ~= "table" then
    return nil
  end
  IsiStatsCharDB.vipHeroicCross = not enabled() or nil
  Vip.Refresh()
  return enabled()
end

-- ------------------------------------------------------------------ events

local SCAN_EVENTS = {
  ACTIONBAR_SLOT_CHANGED = true,
  ACTIONBAR_PAGE_CHANGED = true,
  UPDATE_BONUS_ACTIONBAR = true,
  UPDATE_SHAPESHIFT_FORM = true,
  UPDATE_MACROS = true,
}
local TALENT_EVENTS = {
  PLAYER_ENTERING_WORLD = true,
  TRAIT_CONFIG_UPDATED = true,
  CHARACTER_POINTS_CHANGED = true,
  SPELLS_CHANGED = true,
}

-- PLAYER_LOGIN (Core).
function Vip.Setup()
  local util = type(C_CurveUtil) == "table" and C_CurveUtil or {}
  curve = call(util.CreateCurve)
  local step = type(Enum) == "table" and type(Enum.LuaCurveType) == "table" and Enum.LuaCurveType.Step
  if curve and step then
    curve:SetType(step)
    curve:AddPoint(0, 1)
    curve:AddPoint(RAGE_FREE, 0)
  else
    curve = nil
  end
  local events = CreateFrame("Frame")
  for event in pairs(SCAN_EVENTS) do
    pcall(events.RegisterEvent, events, event)
  end
  for event in pairs(TALENT_EVENTS) do
    pcall(events.RegisterEvent, events, event)
  end
  pcall(events.RegisterUnitEvent, events, "UNIT_POWER_FREQUENT", "player")
  events:SetScript("OnEvent", function(_, event)
    if not enabled() then
      if #shown > 0 then
        Vip.Scan() -- switched off: take the crosses away
      end
      return
    end
    if event == "UNIT_POWER_FREQUENT" then
      Vip.UpdateRage()
    elseif TALENT_EVENTS[event] then
      Vip.Refresh()
    else
      Vip.Scan()
    end
  end)
  Vip.Refresh()
end
