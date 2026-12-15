local _, ns = ...
local L = ns.L

-- Settings page (Game Menu -> Options -> AddOns -> isiStatsForever): one checkbox
-- per value, grouped like the window. Canvas layout so it works without the
-- typed RegisterAddOnSetting API, whose signature differs between clients.

local Options = {}
ns.Options = Options

local panel, category
local checkboxes = {}

local COL_W = 290
local ROW_H = 26
local SLIDER_W = 220
local LABEL_W = COL_W - 40 -- room for a label next to its box
local LABEL_TOP = 6 -- label top below the box top (one line sits centered)
local LINE_H = 12 -- fallback height of one label line

-- Boxes of the line being laid out: the next line starts below the tallest
-- (a label too long for its column wraps instead of being cut off, user
-- request 2026-11-29).
local lineBoxes = {}

local function nextLine()
  local h = ROW_H
  for _, cb in ipairs(lineBoxes) do
    h = math.max(h, cb.labelHeight + 2 * LABEL_TOP)
  end
  lineBoxes = {}
  return h
end

-- Mouse-over help on every setting (user request 2026-11-29): the full name
-- and what it does.
local function addHelp(frame, title, text)
  frame:SetScript("OnEnter", function(self)
    if type(GameTooltip) ~= "table" or not GameTooltip.SetOwner then
      return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, 1, 1, 1, 1, true)
    if text and text ~= "" then
      GameTooltip:AddLine(text, nil, nil, nil, true)
    end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function()
    if type(GameTooltip) == "table" and GameTooltip.Hide then
      GameTooltip:Hide()
    end
  end)
  frame.helpTitle, frame.helpText = title, text
end

local function heading(parent, text, y)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  fs:SetPoint("TOPLEFT", 16, y)
  fs:SetText(text)
  local line = parent:CreateTexture(nil, "ARTWORK")
  local C = ns.Colors
  line:SetColorTexture(C.border[1], C.border[2], C.border[3], C.border[4])
  line:SetHeight(1)
  line:SetPoint("TOPLEFT", 16, y - 18)
  line:SetPoint("RIGHT", parent, "RIGHT", -16, 0)
  return y - 26
end

local function checkbox(parent, x, y, label, onClick, help)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetSize(24, 24)
  cb:SetPoint("TOPLEFT", x, y)
  -- Own label: the template's text region is named differently per client.
  local template = cb.Text or cb.text
  if type(template) == "table" and template.SetText then
    template:SetText("")
  end
  local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  fs:SetPoint("TOPLEFT", cb, "TOPRIGHT", 4, -LABEL_TOP)
  fs:SetWidth(LABEL_W)
  fs:SetJustifyH("LEFT")
  fs:SetJustifyV("TOP")
  fs:SetWordWrap(true)
  fs:SetText(label)
  local h = fs.GetStringHeight and tonumber(fs:GetStringHeight()) or nil
  cb.labelHeight = (h and h > 0) and h or LINE_H
  cb.label = fs
  cb:SetHitRectInsets(0, -LABEL_W, 0, -math.max(0, cb.labelHeight + LABEL_TOP - 24))
  cb:SetScript("OnClick", function(self)
    onClick(self:GetChecked() and true or false)
  end)
  addHelp(cb, label, help)
  lineBoxes[#lineBoxes + 1] = cb
  return cb
end

local function button(parent, text, width, help)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width or 130, 22)
  b:SetText(text)
  addHelp(b, text, help)
  return b
end

-- Self-built slider (no template: their names differ between clients).
local function slider(parent, x, y, label, minV, maxV, step, onChange, help)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetPoint("TOPLEFT", x, y)
  holder:SetSize(COL_W * 2 - 40, 24)

  local fs = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  fs:SetPoint("LEFT", 4, 0)
  fs:SetText(label)

  local s = CreateFrame("Slider", nil, holder)
  s:SetOrientation("HORIZONTAL")
  s:SetSize(SLIDER_W, 16)
  s:SetPoint("LEFT", holder, "LEFT", COL_W - 10, 0)
  s:SetMinMaxValues(minV, maxV)
  s:SetValueStep(step)
  if s.SetObeyStepOnDrag then
    s:SetObeyStepOnDrag(true)
  end
  s:EnableMouse(true)
  s:EnableMouseWheel(true)
  holder:EnableMouse(true)
  addHelp(holder, label, help)
  addHelp(s, label, help)

  local track = s:CreateTexture(nil, "BACKGROUND")
  local C = ns.Colors
  track:SetColorTexture(C.track[1], C.track[2], C.track[3], C.track[4])
  track:SetPoint("LEFT")
  track:SetPoint("RIGHT")
  track:SetHeight(4)
  local fill = s:CreateTexture(nil, "BORDER")
  fill:SetColorTexture(C.bar[1], C.bar[2], C.bar[3], C.bar[4])
  fill:SetPoint("LEFT", track, "LEFT")
  fill:SetHeight(4)
  local thumb = s:CreateTexture(nil, "OVERLAY")
  thumb:SetColorTexture(C.value[1], C.value[2], C.value[3], 1)
  thumb:SetSize(8, 16)
  s:SetThumbTexture(thumb)

  local valueText = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  valueText:SetPoint("LEFT", s, "RIGHT", 10, 0)

  local syncing = false
  local function show(v)
    valueText:SetText(string.format("%d%%", v))
    local w = SLIDER_W * (v - minV) / (maxV - minV)
    fill:SetWidth(math.max(1, w))
  end
  s:SetScript("OnValueChanged", function(_, v)
    v = math.floor(v / step + 0.5) * step
    show(v)
    if not syncing then
      onChange(v)
    end
  end)
  s:SetScript("OnMouseWheel", function(self, delta)
    self:SetValue(math.max(minV, math.min(maxV, self:GetValue() + delta * step)))
  end)

  holder.SetSliderValue = function(_, v)
    syncing = true
    s:SetValue(v)
    show(v)
    syncing = false
  end
  return holder
end

function Options.Sync()
  if not panel then
    return
  end
  for id, cb in pairs(checkboxes) do
    cb:SetChecked(ns.IsRowEnabled(id))
  end
  if panel.dock then
    panel.dock:SetChecked(ns.IsDocked())
  end
  if panel.headers then
    panel.headers:SetChecked(ns.GetShowHeaders())
  end
  if panel.flash then
    panel.flash:SetChecked(ns.GetFlashChanges())
  end
  for key, cb in pairs(panel.layout or {}) do
    cb:SetChecked(ns.GetLayout(key))
  end
  if panel.lock then
    panel.lock:SetChecked(ns.IsLocked())
  end
  if panel.chatHistory then
    panel.chatHistory:SetChecked(ns.ChatHistory.GetArrows())
  end
  if panel.meterReset then
    panel.meterReset:SetChecked(ns.GetResetMeterOnJoin())
  end
  if panel.combatBanner then
    panel.combatBanner:SetChecked(ns.GetCombatBanner())
  end
  if panel.lowWarning then
    panel.lowWarning:SetChecked(ns.GetLowWarning())
  end
  if panel.alertSound then
    panel.alertSound:SetChecked(ns.GetAlertSound())
  end
  if panel.repairCost then
    panel.repairCost:SetChecked(ns.GetRepairCost())
    panel.autoRepair:SetChecked(ns.GetAutoRepair())
  end
  if panel.ilvlTooltip then
    panel.ilvlTooltip:SetChecked(ns.ItemLevel.Get("ilvlTooltip"))
    panel.ilvlCharacter:SetChecked(ns.ItemLevel.Get("ilvlCharacter"))
    panel.ilvlBags:SetChecked(ns.ItemLevel.Get("ilvlBags"))
  end
  if panel.questLevel then
    panel.questLevel:SetChecked(ns.ItemLevel.Get("questLevel"))
    panel.ammoRoom:SetChecked(ns.Ammo.Get())
    panel.bagFree:SetChecked(ns.Ammo.Get("bagFree"))
    panel.lootTooltip:SetChecked(ns.LootLog.Get())
    panel.destroyChat:SetChecked(ns.LootLog.GetDestroyChat())
  end
  if panel.flightTimes then
    panel.flightTimes:SetChecked(ns.GetFlightTimes())
    panel.flightBar:SetChecked(ns.GetFlightBar())
    panel.flightBarUnknown:SetChecked(ns.GetFlightBarUnknown())
    panel.flightLanding:SetChecked(ns.GetFlightLanding())
  end
  if panel.combatHide then
    panel.combatHide:SetChecked(ns.GetCombatMode() == "hide")
    panel.combatOnly:SetChecked(ns.GetCombatMode() == "only")
  end
  if panel.alpha then
    panel.alpha:SetSliderValue(ns.GetAlpha())
  end
end

local function build()
  panel = CreateFrame("Frame")
  panel.name = "isiStatsForever"
  panel:Hide()

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(ns.Util.brandTitle())

  local intro = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
  intro:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
  intro:SetJustifyH("LEFT")
  intro:SetText(L.OPT_INTRO)

  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 0, -62)
  scroll:SetPoint("BOTTOMRIGHT", -28, 8)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(2 * COL_W + 40, 100)
  scroll:SetScrollChild(content)
  scroll:SetScript("OnSizeChanged", function(_, w)
    content:SetWidth(w)
  end)

  local y = -4
  lineBoxes = {}
  y = heading(content, L.OPT_GENERAL, y)
  panel.dock = checkbox(content, 16, y, L.OPT_DOCK, function(checked)
    if checked ~= ns.IsDocked() then
      ns.ToggleDock()
    end
  end, L.TIP_DOCK)
  local open = button(content, L.OPT_OPEN, nil, L.TIP_OPEN)
  open:SetPoint("TOPLEFT", 16 + COL_W, y - 1)
  open:SetScript("OnClick", function()
    ns.Show()
  end)
  y = y - nextLine() - 4

  panel.headers = checkbox(content, 16, y, L.OPT_HEADERS, function(checked)
    ns.SetShowHeaders(checked)
  end, L.TIP_HEADERS)
  panel.flash = checkbox(content, 16 + COL_W, y, L.OPT_FLASH, function(checked)
    ns.SetFlashChanges(checked)
  end, L.TIP_FLASH)
  y = y - nextLine() - 4

  -- Layout switches (Core.lua LAYOUT_KEYS), two per line.
  panel.layout = {}
  local layoutBoxes = {
    { "tiles", L.OPT_TILES, L.TIP_TILES },
    { "combineRows", L.OPT_COMBINE, L.TIP_COMBINE },
    { "classAccent", L.OPT_CLASS_ACCENT, L.TIP_CLASS_ACCENT },
    { "modernFont", L.OPT_FONT, L.TIP_FONT },
    { "spacious", L.OPT_SPACIOUS, L.TIP_SPACIOUS },
  }
  for i, spec in ipairs(layoutBoxes) do
    local key = spec[1]
    local col = (i - 1) % 2
    panel.layout[key] = checkbox(content, 16 + col * COL_W, y, spec[2], function(checked)
      ns.SetLayout(key, checked)
    end, spec[3])
    if col == 1 or i == #layoutBoxes then
      y = y - nextLine() - 4
    end
  end

  panel.lock = checkbox(content, 16, y, L.OPT_LOCK, function(checked)
    ns.SetLocked(checked)
  end, L.TIP_LOCK)
  panel.chatHistory = checkbox(content, 16 + COL_W, y, L.OPT_CHAT_HISTORY, function(checked)
    ns.ChatHistory.SetArrows(checked)
  end, L.TIP_CHAT_HISTORY)
  y = y - nextLine() - 4

  -- Combat visibility: two boxes that exclude each other (none = always).
  panel.combatHide = checkbox(content, 16, y, L.OPT_COMBAT_HIDE, function(checked)
    ns.SetCombatMode(checked and "hide" or "always")
  end, L.TIP_COMBAT_HIDE)
  panel.combatOnly = checkbox(content, 16 + COL_W, y, L.OPT_COMBAT_ONLY, function(checked)
    ns.SetCombatMode(checked and "only" or "always")
  end, L.TIP_COMBAT_ONLY)
  y = y - nextLine() - 4

  panel.meterReset = checkbox(content, 16, y, L.OPT_METER_RESET, function(checked)
    ns.SetResetMeterOnJoin(checked)
  end, L.TIP_METER_RESET)
  panel.combatBanner = checkbox(content, 16 + COL_W, y, L.OPT_COMBAT_BANNER, function(checked)
    ns.SetCombatBanner(checked)
  end, L.TIP_COMBAT_BANNER)
  y = y - nextLine() - 4
  panel.lowWarning = checkbox(content, 16, y, L.OPT_LOW_WARNING, function(checked)
    ns.SetLowWarning(checked)
  end, L.TIP_LOW_WARNING)
  y = y - nextLine() - 4

  panel.flightTimes = checkbox(content, 16, y, L.OPT_FLIGHT_TIMES, function(checked)
    ns.SetFlightTimes(checked)
  end, L.TIP_FLIGHT_TIMES)
  panel.flightBar = checkbox(content, 16 + COL_W, y, L.OPT_FLIGHT_BAR, function(checked)
    ns.SetFlightBar(checked)
  end, L.TIP_FLIGHT_BAR)
  y = y - nextLine() - 4
  panel.flightLanding = checkbox(content, 16, y, L.OPT_FLIGHT_LANDING, function(checked)
    ns.SetFlightLanding(checked)
  end, L.TIP_FLIGHT_LANDING)
  panel.flightBarUnknown = checkbox(content, 16 + COL_W, y, L.OPT_FLIGHT_BAR_UNKNOWN, function(checked)
    ns.SetFlightBarUnknown(checked)
  end, L.TIP_FLIGHT_BAR_UNKNOWN)
  y = y - nextLine() - 4

  panel.repairCost = checkbox(content, 16, y, L.OPT_REPAIR_COST, function(checked)
    ns.SetRepairCost(checked)
  end, L.TIP_REPAIR_COST)
  panel.autoRepair = checkbox(content, 16 + COL_W, y, L.OPT_AUTO_REPAIR, function(checked)
    ns.SetAutoRepair(checked)
  end, L.TIP_AUTO_REPAIR)
  y = y - nextLine() - 4

  panel.ilvlTooltip = checkbox(content, 16, y, L.OPT_ILVL_TOOLTIP, function(checked)
    ns.ItemLevel.Set("ilvlTooltip", checked)
  end, L.TIP_ILVL_TOOLTIP)
  panel.ilvlCharacter = checkbox(content, 16 + COL_W, y, L.OPT_ILVL_CHARACTER, function(checked)
    ns.ItemLevel.Set("ilvlCharacter", checked)
  end, L.TIP_ILVL_CHARACTER)
  y = y - nextLine() - 4
  panel.ilvlBags = checkbox(content, 16, y, L.OPT_ILVL_BAGS, function(checked)
    ns.ItemLevel.Set("ilvlBags", checked)
  end, L.TIP_ILVL_BAGS)
  panel.alertSound = checkbox(content, 16 + COL_W, y, L.OPT_ALERT_SOUND, function(checked)
    ns.SetAlertSound(checked)
  end, L.TIP_ALERT_SOUND)
  y = y - nextLine() - 4
  panel.lootTooltip = checkbox(content, 16, y, L.OPT_LOOT_TOOLTIP, function(checked)
    ns.LootLog.Set(checked)
  end, L.TIP_LOOT_TOOLTIP)
  panel.destroyChat = checkbox(content, 16 + COL_W, y, L.OPT_DESTROY_CHAT, function(checked)
    ns.LootLog.SetDestroyChat(checked)
  end, L.TIP_DESTROY_CHAT)
  y = y - nextLine() - 4
  panel.questLevel = checkbox(content, 16, y, L.OPT_QUEST_LEVEL, function(checked)
    ns.ItemLevel.Set("questLevel", checked)
  end, L.TIP_QUEST_LEVEL)
  panel.ammoRoom = checkbox(content, 16 + COL_W, y, L.OPT_AMMO_ROOM, function(checked)
    ns.Ammo.Set(checked)
  end, L.TIP_AMMO_ROOM)
  y = y - nextLine() - 4
  panel.bagFree = checkbox(content, 16, y, L.OPT_BAG_FREE, function(checked)
    ns.Ammo.Set(checked, "bagFree")
  end, L.TIP_BAG_FREE)
  y = y - nextLine() - 4

  local moveAlerts = button(content, L.OPT_MOVE_ALERTS, 200, L.TIP_MOVE_ALERTS)
  moveAlerts:SetPoint("TOPLEFT", 16, y)
  moveAlerts:SetScript("OnClick", function()
    ns.UI.MoveAlerts()
  end)
  local resetAlerts = button(content, L.OPT_RESET_ALERTS, 200, L.TIP_RESET_ALERTS)
  resetAlerts:SetPoint("LEFT", moveAlerts, "RIGHT", 8, 0)
  resetAlerts:SetScript("OnClick", function()
    ns.ResetAlertPosition()
  end)
  y = y - 32

  panel.alpha = slider(content, 16, y, L.OPT_ALPHA, 0, 100, 5, function(v)
    ns.SetAlpha(v)
  end, L.TIP_ALPHA)
  y = y - ROW_H - 8

  local defaults = button(content, L.OPT_DEFAULTS, nil, L.TIP_DEFAULTS)
  defaults:SetPoint("TOPLEFT", 16, y)
  defaults:SetScript("OnClick", function()
    ns.ResetRows()
    Options.Sync()
  end)
  local allOn = button(content, L.OPT_ALL_ON, 100, L.TIP_ALL_ON)
  allOn:SetPoint("LEFT", defaults, "RIGHT", 8, 0)
  allOn:SetScript("OnClick", function()
    ns.SetAllRows(true)
    Options.Sync()
  end)
  local allOff = button(content, L.OPT_ALL_OFF, 100, L.TIP_ALL_OFF)
  allOff:SetPoint("LEFT", allOn, "RIGHT", 8, 0)
  allOff:SetScript("OnClick", function()
    ns.SetAllRows(false)
    Options.Sync()
  end)
  y = y - 36

  for _, section in ipairs(ns.Data.GetCatalog()) do
    y = heading(content, section.title, y)
    for i, row in ipairs(section.rows) do
      local col = (i - 1) % 2
      local x = 16 + col * COL_W
      local id = row.id
      checkboxes[id] = checkbox(content, x, y, row.label, function(checked)
        ns.SetRowEnabled(id, checked)
      end, row.tip or ns.Data.RowTip(id) or string.format(L.TIP_ROW_FMT, row.label))
      if col == 1 or i == #section.rows then
        y = y - nextLine()
      end
    end
    y = y - 8
  end
  content:SetHeight(-y + 8)

  panel:SetScript("OnShow", Options.Sync)
  -- Callbacks the settings frame may call on canvas pages.
  panel.OnCommit = function() end
  panel.OnRefresh = Options.Sync
  panel.OnDefault = function()
    ns.ResetRows()
    Options.Sync()
  end
end

-- For the tests: the mouse-over title and text of a setting's checkbox.
function Options.Help(id)
  local cb = checkboxes[id]
  return cb and cb.helpTitle, cb and cb.helpText
end

function Options.Register()
  if panel then
    return
  end
  build()
  if type(Settings) == "table" and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(panel, "isiStatsForever")
    Settings.RegisterAddOnCategory(category)
  elseif type(InterfaceOptions_AddCategory) == "function" then
    InterfaceOptions_AddCategory(panel)
  end
end

function Options.Open()
  if category and type(Settings) == "table" and Settings.OpenToCategory then
    local id = category.GetID and category:GetID() or category.ID
    Settings.OpenToCategory(id)
  elseif type(InterfaceOptionsFrame_OpenToCategory) == "function" then
    InterfaceOptionsFrame_OpenToCategory(panel)
    InterfaceOptionsFrame_OpenToCategory(panel)
  end
end
