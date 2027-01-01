local _, ns = ...
local L = ns.L
local C = ns.Colors
local W = ns.Widgets
local UI = ns.UI
local newCard, paintCard, labelCard, cardBar, smooth, addHints, WHITE =
  W.newCard, W.paintCard, W.labelCard, W.cardBar, W.smooth, W.addHints, W.WHITE

-- Everything the addon writes on the screen outside its window: the warning
-- cards, the combat banner and the low health / mana line. Adds to ns.UI.

-- ---------------------------------------------------------------- screen alerts

-- Texts in the middle of the screen, above the raid warnings (so they never
-- cover one), stacked upwards: danger (red) first, then ready procs (green),
-- hints (yellow) and notes (blue); within a color the keys in ALERT_FIRST, then
-- by key. At most ALERT_MAX at once: the others wait and get their full time
-- when a place is free. So they don't nag (user decision 2026-11-28), an alert is on screen
-- for ALERT_SHOW seconds with the warning sound (unless its caller does the
-- sound), then hidden, and while its caller keeps it (the cause lasts) it comes
-- back for ALERT_SHOW seconds every ALERT_REPEAT seconds, with the sound again.
-- UI.GetAlert still answers with the text while it waits hidden. A sticky
-- alert (resurrection sickness, user request 2026-11-29) stays on screen
-- without any sound until its caller takes it away. An alert that turns red
-- (gear low -> broken) is worse news: it shows at once, also while hidden. Any
-- other new text stays as quiet as before.
local ALERT_FIRST = { fishing = 1, tracking = 2 }
local ALERT_RANK = { bad = 1, good = 2, warn = 3, accent = 4 } -- by palette key
local ALERT_MAX = 4 -- cards on screen at once
local ALERT_LINE_H = 40 -- slot height: card plus a gap
local ALERT_BOX_H = 32
local ALERT_GAP = 2
local ALERT_IN, ALERT_OUT = 0.25, 0.5 -- fade seconds
local ALERT_RISE = 10 -- px a card slides up while it fades in
local ALERT_GLIDE = 12 -- how fast a card moves to its new place
local ICON_SIZE, ICON_GAP, ICON_EDGE, ICON_SLOT_H = 48, 12, 2, 66 -- icon row (missing buffs, procs)
local ICON_CAPTION_H = 36 -- two lines over the icon row (poisons)
local ALERT_FALLBACK_Y = -156
local ALERT_SHOW = 5
local ALERT_REPEAT = 180
local ALERT_TICK = 0.5
local alerts, alertTexts, alertColors = nil, {}, {}
local alertSince, alertSilent = {}, {} -- key -> GetTime() it was last shown; key -> no sound
local alertSticky = {} -- key -> stays on screen while kept, never a sound
local alertIcons = {} -- key -> icon textures shown in the icon row instead of a card with the text
local alertClock -- frame whose OnUpdate hides and brings back the alerts
local alertsOnScreen = {} -- key -> true while drawn
local ICON_ROW = {} -- the icon row's key in alerts.cards (no alert key can equal it)
local alertWaiting = {} -- key -> true while there is no free place for its card

local animateAlerts -- below

-- Where the alert cards sit, and with them the low health / mana lanes under
-- them (CurseForge request 2026-12-15: let the player move them). Default: on
-- top of the raid warnings (follows them in edit mode); after a drag in move
-- mode (UI.MoveAlerts) the saved IsiStatsDB.alertPos { point, relativePoint,
-- x, y }. The anchor's bottom edge is where the lowest card's slot starts.
-- Places the anchor if it exists (it is made with the first alert).
function UI.PlaceAlerts()
  local anchor = UI.alertAnchor
  if not anchor then
    return
  end
  anchor:ClearAllPoints()
  local pos = IsiStatsDB and IsiStatsDB.alertPos
  ns.Log.Add("alert", "place", "pos", pos, "raidWarningFrame", RaidWarningFrame ~= nil)
  if type(pos) == "table" and pos[1] then
    anchor:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  elseif RaidWarningFrame then
    anchor:SetPoint("BOTTOM", RaidWarningFrame, "TOP", 0, ALERT_GAP)
  else
    anchor:SetPoint("TOP", UIParent, "TOP", 0, ALERT_FALLBACK_Y)
  end
end

function UI.AlertAnchor()
  if not UI.alertAnchor then
    local anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetSize(300, ALERT_LINE_H) -- narrow, so the clamp still lets it reach the screen sides
    anchor:SetMovable(true)
    anchor:SetClampedToScreen(true)
    anchor:EnableMouse(false)
    anchor:Show()
    UI.alertAnchor = anchor
    UI.PlaceAlerts()
  end
  return UI.alertAnchor
end

-- Move mode: a sample card on the anchor that the left button drags (saved
-- at once); a right click, the command or the settings button again end it.
-- on nil toggles. Out of move mode nothing of it takes the mouse. Returns
-- whether move mode is on.
function UI.MoveAlerts(on)
  local anchor = UI.AlertAnchor()
  local mover = anchor.mover
  if on == nil then
    on = not (mover and mover:IsShown())
  end
  if not on then
    if mover then
      mover:Hide()
    end
    return false
  end
  if not mover then
    mover = newCard(anchor, ALERT_BOX_H, "alert")
    mover:SetPoint("BOTTOM", anchor, "BOTTOM", 0, 0)
    mover:SetFrameStrata("DIALOG")
    mover:EnableMouse(true)
    mover:RegisterForDrag("LeftButton")
    mover:SetScript("OnDragStart", function()
      anchor:StartMoving()
    end)
    mover:SetScript("OnDragStop", function()
      anchor:StopMovingOrSizing()
      local point, _, relativePoint, x, y = anchor:GetPoint()
      if point and IsiStatsDB then
        IsiStatsDB.alertPos = { point, relativePoint, x, y }
      end
      ns.Log.Add("alert", "moved", "pos", IsiStatsDB and IsiStatsDB.alertPos)
    end)
    mover:SetScript("OnMouseUp", function(_, button)
      if button == "RightButton" then
        UI.MoveAlerts(false)
      end
    end)
    mover:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine("isiStatsForever", C.heading[1], C.heading[2], C.heading[3])
      addHints(GameTooltip, L.ALERT_MOVE_TIP)
      GameTooltip:Show()
    end)
    mover:SetScript("OnLeave", function()
      GameTooltip:Hide()
    end)
    anchor.mover = mover
  end
  paintCard(mover, "accent")
  labelCard(mover, L.ALERT_MOVE)
  cardBar(mover, nil)
  mover:Show()
  return true
end

function UI.MovingAlerts()
  local mover = UI.alertAnchor and UI.alertAnchor.mover
  return mover ~= nil and mover:IsShown() == true
end

local function createAlerts()
  alerts = CreateFrame("Frame", nil, UIParent)
  alerts:SetSize(800, ALERT_LINE_H)
  alerts:SetFrameStrata("HIGH")
  alerts:EnableMouse(false)
  alerts:SetPoint("BOTTOM", UI.AlertAnchor(), "BOTTOM", 0, 0)
  alerts.cards, alerts.pool, alerts.order = {}, {}, {}
  alerts:SetScript("OnUpdate", function(self, elapsed)
    animateAlerts(self, elapsed)
  end)
  alerts:Hide()
end

local function alertBefore(a, b)
  local rankA, rankB = ALERT_RANK[alertColors[a] or "bad"] or 1, ALERT_RANK[alertColors[b] or "bad"] or 1
  if rankA ~= rankB then
    return rankA < rankB
  end
  rankA, rankB = ALERT_FIRST[a] or math.huge, ALERT_FIRST[b] or math.huge
  if rankA ~= rankB then
    return rankA < rankB
  end
  return a < b
end

-- Only with the sound switched on in the settings (off by default).
function UI.PlayAlertSound()
  if not ns.GetAlertSound() then
    return
  end
  if type(PlaySound) == "function" and type(SOUNDKIT) == "table" and SOUNDKIT.RAID_WARNING then
    pcall(PlaySound, SOUNDKIT.RAID_WARNING, "Master")
  end
end

-- text nil: takes the alert away. silent: the caller does the sound.
-- color: a palette key, default "bad".
local function alertNow()
  return type(GetTime) == "function" and GetTime() or 0
end

-- Cards fade in while sliding up ALERT_RISE px, glide to a new place when
-- another one goes, and fade out; each alert key keeps its own card.
function animateAlerts(self, elapsed)
  local now, alive = alertNow(), false
  for key, card in pairs(self.cards) do
    if card.target == 1 then
      card.cur = math.min(1, card.cur + elapsed / ALERT_IN)
    else
      card.cur = math.max(0, card.cur - elapsed / ALERT_OUT)
    end
    card.y = card.y + (card.slotY - card.y) * math.min(1, elapsed * ALERT_GLIDE)
    if math.abs(card.slotY - card.y) < 0.5 then
      card.y = card.slotY
    end
    local rise = card.target == 1 and (1 - smooth(card.cur)) * ALERT_RISE or 0
    card:SetAlpha(smooth(card.cur))
    local x, y
    if card.icons then
      x, y = UI.IconRow.place(card)
    end
    if x then
      card:SetPoint("BOTTOM", UIParent, "BOTTOM", x, y - rise)
    else
      card:SetPoint("BOTTOM", self, "BOTTOM", 0, card.y - rise)
    end
    if card.icons then
      UI.IconRow.sync(card) -- no time bar, but buttons
    elseif card.sticky then
      cardBar(card, nil)
    else
      cardBar(card, 1 - (now - (alertSince[key] or now)) / ALERT_SHOW)
    end
    if card.cur <= 0 and card.target == 0 then
      card:Hide()
      self.cards[key] = nil
      if card.icons then -- the icon row is kept as self.iconRow
        UI.IconRow.drop()
      else
        self.pool[#self.pool + 1] = card
      end
    else
      alive = true
    end
  end
  if not alive then
    self:Hide()
  end
end

-- Missing buffs (yellow edge) and ready procs (green edge, first) as one row of
-- spell icons with their names (user requests 2026-12-31: icons instead of text,
-- then name, tooltip and click) in the lowest slot, under the cards; it fades
-- like a card and takes none of the ALERT_MAX places.
local IconRow = { buttons = {}, fight = false }

-- The tooltip of the spell or poison; clickable: with the click hint.
function IconRow.tooltip(owner, data, clickable)
  if not data then
    return
  end
  GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
  if data.item then
    GameTooltip:SetItemByID(data.item)
  else
    GameTooltip:SetSpellByID(data.spell)
  end
  local hint
  if clickable then
    hint = data.hint or (data.item and L.ICON_CLICK_POISON) or L.ICON_CLICK_CAST
  elseif data.slot and not data.item then
    hint = L.ICON_NO_POISON
  end
  addHints(GameTooltip, (hint and hint .. "\n" or "") .. L.ICON_MOVE_TIP)
  GameTooltip:Show()
end

-- Shift + left button held on an icon drags the whole row (user request
-- 2026-12-31; the same gesture as the flight bar). Its own place,
-- IsiStatsDB.iconPos = { x, y } of the row's bottom center from the bottom center
-- of the screen; false = lowest slot of the alerts. The row follows the cursor
-- by hand: no StartMoving, so it does not matter which frame got the click or
-- that a fight hides the buttons meanwhile.
function IconRow.shiftDown()
  return type(IsShiftKeyDown) == "function" and IsShiftKeyDown() == true
end

function IconRow.cursor()
  local x, y = GetCursorPosition()
  local scale = UIParent:GetEffectiveScale()
  return x / scale, y / scale
end

-- Own place of the row, kept on the screen; nil = in the alerts' lowest slot.
function IconRow.place(row)
  local drag = IconRow.drag
  local pos = drag and drag.pos or IsiStatsDB and IsiStatsDB.iconPos
  if type(pos) ~= "table" or not pos[1] or not pos[2] then
    return nil
  end
  local side = math.max(0, (UIParent:GetWidth() - (row.width or 0)) / 2)
  local top = math.max(0, UIParent:GetHeight() - ICON_SLOT_H - (row.captionH or 0))
  return math.max(-side, math.min(side, pos[1])), math.max(0, math.min(top, pos[2]))
end

function IconRow.grab(_, button)
  local row = IconRow.row
  if button ~= "LeftButton" or IconRow.drag or not row or not IconRow.shiftDown() then
    return
  end
  local center, bottom, middle = row:GetCenter(), row:GetBottom(), UIParent:GetCenter()
  if not center or not bottom or not middle then
    return
  end
  local x, y = IconRow.cursor()
  IconRow.drag = { x = x, y = y, fromX = center - middle, fromY = bottom }
  GameTooltip:Hide()
  IconRow.hideButtons()
end

-- Every frame while dragging; ends it when the button is up.
function IconRow.follow()
  local drag = IconRow.drag
  if not IsMouseButtonDown("LeftButton") then
    IconRow.drop()
    return
  end
  local x, y = IconRow.cursor()
  local dx, dy = x - drag.x, y - drag.y
  if drag.pos or math.abs(dx) + math.abs(dy) >= 3 then -- a mere click does not move it
    drag.pos = { drag.fromX + dx, drag.fromY + dy }
  end
end

function IconRow.drop()
  local drag = IconRow.drag
  if not drag then
    return
  end
  if drag.pos and IsiStatsDB then
    IsiStatsDB.iconPos = { IconRow.place(IconRow.row) }
    ns.Log.Add("alert", "icons moved", "pos", IsiStatsDB.iconPos)
  end
  IconRow.drag = nil
  IconRow.listen()
  IconRow.redraw() -- the cards take the free slot
end

-- The icons let clicks through to the game world, except while shift is down.
function IconRow.listen()
  if IconRow.row and not IconRow.drag then
    local shift = IconRow.shiftDown()
    for _, icon in ipairs(IconRow.row.icons) do
      icon:SetMouseClickEnabled(shift)
    end
  end
end

-- The click needs a secure button, which can neither be shown, hidden nor moved
-- in combat, and neither can a frame it hangs on. So the buttons lie over the
-- icons at the same screen place, tied to UIParent only: there once the row
-- stands still, gone at the start of a fight.
function IconRow.hideButtons()
  if type(InCombatLockdown) == "function" and InCombatLockdown() then
    return
  end
  if IconRow.placed then
    IconRow.placed = nil
    for _, button in ipairs(IconRow.buttons) do
      button:Hide()
    end
  end
end

function IconRow.newButton()
  local button = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
  button:SetFrameStrata("HIGH")
  button:SetFrameLevel(100)
  button:SetSize(ICON_SIZE, ICON_SIZE)
  button:RegisterForClicks("AnyUp", "AnyDown") -- the template picks one by the game's key-down setting
  button:SetAttribute("unit", "player")
  button:SetScript("OnMouseDown", IconRow.grab)
  button:SetScript("OnEnter", function(self)
    IconRow.tooltip(self, self.data, true)
  end)
  button:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  return button
end

-- Every frame while the row is up: puts the buttons where the icons are.
function IconRow.sync(row)
  if IconRow.drag then
    IconRow.follow()
    return
  end
  if type(InCombatLockdown) == "function" and InCombatLockdown() then
    return
  end
  if IconRow.fight or row.target ~= 1 or row.cur < 1 or row.y ~= row.slotY then
    IconRow.hideButtons()
    return
  end
  local first = row.icons[1]
  local left, bottom = first:GetLeft(), first:GetBottom()
  if not left or not bottom then
    return
  end
  local place = string.format("%.1f/%.1f/%s", left, bottom, row.sig)
  if IconRow.placed == place then
    return
  end
  IconRow.hideButtons()
  IconRow.placed = place
  local n = 0
  for i = 1, row.count do
    local icon = row.icons[i]
    local data = icon.data
    if data.cast or data.item then
      n = n + 1
      local button = IconRow.buttons[n] or IconRow.newButton()
      IconRow.buttons[n] = button
      button.data = data
      -- "type1", not "*type1": with shift down (dragging) a click casts nothing.
      button:SetAttribute("type1", data.item and "item" or "spell")
      button:SetAttribute("spell", data.cast)
      button:SetAttribute("item", data.item and "item:" .. data.item or nil)
      button:SetAttribute("target-slot", data.item and data.slot or nil)
      -- Both weapons bare: the right button puts the poison on the off hand.
      button:SetAttribute("type2", data.slot2 and "item" or nil)
      button:SetAttribute("target-slot2", data.slot2)
      button:ClearAllPoints()
      button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", icon:GetLeft(), icon:GetBottom())
      button:Show()
    end
  end
  ns.Log.Add("alert", "icon buttons", "count", n, "place", place)
end
UI.IconRow = IconRow -- for the load test

function IconRow.newIcon(row)
  local icon = CreateFrame("Frame", nil, row)
  icon:SetSize(ICON_SIZE, ICON_SIZE)
  icon.edge = icon:CreateTexture(nil, "BACKGROUND")
  icon.edge:SetAllPoints(icon)
  icon.image = icon:CreateTexture(nil, "ARTWORK")
  icon.image:SetPoint("TOPLEFT", ICON_EDGE, -ICON_EDGE)
  icon.image:SetPoint("BOTTOMRIGHT", -ICON_EDGE, ICON_EDGE)
  icon.image:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- without the icon's own border
  icon.label = icon:CreateFontString(nil, "OVERLAY")
  icon.label:SetPoint("TOP", icon, "BOTTOM", 0, -2)
  icon.label:SetShadowOffset(1, -1)
  icon.label:SetShadowColor(0, 0, 0, 1)
  -- Tooltip also in a fight; clicks go through to the game world (IconRow.listen).
  icon:EnableMouse(true)
  icon:SetMouseClickEnabled(IconRow.shiftDown())
  icon:SetScript("OnMouseDown", IconRow.grab)
  icon:SetScript("OnEnter", function(self)
    IconRow.tooltip(self, self.data, false)
  end)
  icon:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  return icon
end

-- The lines over the icons: what is missing, and out of combat what a click does.
function IconRow.paintCaption(row)
  local icons = row.captionOf
  local text = icons and icons.caption or ""
  if icons and icons.clickText and not IconRow.fight then
    text = text .. "\n" .. icons.clickText
  end
  row.caption:SetText(text)
end

local function drawIconRow(names)
  local row = alerts.iconRow
  if #names == 0 then
    return -- drawAlerts has set its target to 0: it fades out with its icons
  end
  if not row then
    row = CreateFrame("Frame", nil, alerts)
    row:SetHeight(ICON_SLOT_H)
    row.icons = {}
    row.caption = row:CreateFontString(nil, "OVERLAY")
    row.caption:SetFontObject(W.Font("iconCaption"))
    row.caption:SetPoint("BOTTOM", row, "TOP", 0, 6)
    row.caption:SetJustifyH("CENTER")
    row.caption:SetShadowOffset(1, -1)
    row.caption:SetShadowColor(0, 0, 0, 1)
    W.setColor(row.caption, "value")
    alerts.iconRow, IconRow.row = row, row
    IconRow.fight = type(InCombatLockdown) == "function" and InCombatLockdown() == true
    local watch = CreateFrame("Frame")
    pcall(watch.RegisterEvent, watch, "PLAYER_REGEN_DISABLED")
    pcall(watch.RegisterEvent, watch, "PLAYER_REGEN_ENABLED")
    pcall(watch.RegisterEvent, watch, "MODIFIER_STATE_CHANGED")
    watch:SetScript("OnEvent", function(_, event)
      if event == "MODIFIER_STATE_CHANGED" then
        IconRow.listen()
        return
      end
      IconRow.fight = event == "PLAYER_REGEN_DISABLED"
      IconRow.hideButtons() -- the lockdown only starts after this event
      IconRow.paintCaption(row)
    end)
  end
  if not alerts.cards[ICON_ROW] then
    row.cur, row.y = 0, 0
    alerts.cards[ICON_ROW] = row
    row:Show()
  end
  row.slotY, row.target = 0, 1
  row.captionOf = nil
  local n, width, sigs = 0, 0, {}
  for _, name in ipairs(names) do
    sigs[#sigs + 1] = alertIcons[name].sig
    if alertIcons[name].caption then
      row.captionOf = alertIcons[name]
    end
    for _, data in ipairs(alertIcons[name]) do
      n = n + 1
      local icon = row.icons[n] or IconRow.newIcon(row)
      row.icons[n] = icon
      local color = C[alertColors[name] or "bad"]
      icon.data = data
      icon.edge:SetColorTexture(color[1], color[2], color[3], 1)
      icon.image:SetTexture(data.texture)
      icon.label:SetFontObject(W.Font("icon"))
      icon.label:SetText(data.name)
      W.setColor(icon.label, data.color or "value")
      icon.cell = math.max(ICON_SIZE, math.ceil(icon.label:GetStringWidth() or 0))
      width = width + icon.cell + (n > 1 and ICON_GAP or 0)
      icon:Show()
    end
  end
  for i = n + 1, #row.icons do
    row.icons[i]:Hide()
  end
  row.captionH = row.captionOf and ICON_CAPTION_H or 0
  IconRow.paintCaption(row)
  row.count, row.sig = n, table.concat(sigs, ",")
  row.width = width
  row:SetWidth(width)
  local x = 0
  for i = 1, n do
    local icon = row.icons[i]
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", row, "TOPLEFT", x + (icon.cell - ICON_SIZE) / 2, 0)
    x = x + icon.cell + ICON_GAP
  end
end

-- Draws the alerts that are in their ALERT_SHOW seconds, ALERT_MAX at most.
local function drawAlerts()
  if not alerts then
    createAlerts()
  end
  local now = alertNow()
  local keys, iconKeys = {}, {}
  alertsOnScreen = {}
  for name in pairs(alertTexts) do
    if alertSticky[name] or alertWaiting[name] or now - (alertSince[name] or now) < ALERT_SHOW then
      if alertIcons[name] then
        iconKeys[#iconKeys + 1] = name
        alertsOnScreen[name], alertWaiting[name] = true, nil
      else
        keys[#keys + 1] = name
      end
    end
  end
  table.sort(keys, alertBefore)
  table.sort(iconKeys, alertBefore)
  for i = #keys, 1, -1 do
    local name = keys[i]
    if i > ALERT_MAX then
      keys[i] = nil
      alertWaiting[name] = true
    else
      if alertWaiting[name] then
        alertWaiting[name] = nil
        alertSince[name] = now -- its seconds start now
      end
      alertsOnScreen[name] = true
    end
  end
  for _, card in pairs(alerts.cards) do
    card.target = 0
  end
  drawIconRow(iconKeys)
  -- The cards start over the icon row, unless it has its own place.
  local above = 0
  if #iconKeys > 0 and not (IsiStatsDB and IsiStatsDB.iconPos) then
    above = ICON_SLOT_H + alerts.iconRow.captionH
  end
  for i, name in ipairs(keys) do
    local card = alerts.cards[name]
    local slotY = (i - 1) * ALERT_LINE_H + above
    if not card then
      card = table.remove(alerts.pool) or newCard(alerts, ALERT_BOX_H, "alert")
      card.cur, card.y = 0, slotY
      alerts.cards[name] = card
      card:Show()
    end
    card.slotY, card.target, card.sticky = slotY, 1, alertSticky[name]
    paintCard(card, alertColors[name])
    labelCard(card, alertTexts[name])
  end
  alerts.order = keys
  if next(alerts.cards) then
    alerts:Show()
  end
end

IconRow.redraw = drawAlerts

-- For the load test: the texts on screen (fading in or shown), bottom first.
function UI.AlertsShown()
  local out = {}
  for i, name in ipairs(alerts and alerts.order or {}) do
    out[i] = alertTexts[name]
  end
  return out
end

-- For the load test: the textures in the icon row, left to right.
function UI.AlertIconsShown()
  local out = {}
  local row = alerts and alerts.cards[ICON_ROW]
  if row and row.target == 1 then
    for i = 1, row.count do
      out[i] = row.icons[i].data.texture
    end
  end
  return out
end

function UI.AlertIconFrame()
  return alerts and alerts.iconRow
end

function UI.AlertIconNames()
  local out = {}
  for i = 1, #UI.AlertIconsShown() do
    out[i] = alerts.cards[ICON_ROW].icons[i].data.name
  end
  return out
end

-- For the load test: run the fades to the end.
function UI.FinishAlertFades()
  if alerts and alerts:IsShown() then
    animateAlerts(alerts, 10)
  end
end

-- Every ALERT_TICK seconds while an alert is kept: hide the ones whose time is
-- up, bring back the ones whose ALERT_REPEAT is over.
local function alertTick()
  local now, changed = alertNow(), false
  for name in pairs(alertTexts) do
    local age = now - (alertSince[name] or now)
    if alertSticky[name] or alertWaiting[name] then -- luacheck: ignore 542
      -- stays on screen, never comes back with a sound; or waits for a place
    elseif age >= ALERT_REPEAT then
      alertSince[name] = now
      changed = true
      if not alertSilent[name] then
        UI.PlayAlertSound()
      end
    elseif alertsOnScreen[name] and age >= ALERT_SHOW then
      changed = true
    end
  end
  if changed then
    drawAlerts()
  end
end

local function startAlertClock()
  if not alertClock then
    alertClock = CreateFrame("Frame", nil, UIParent)
    alertClock.wait = 0
    alertClock:SetScript("OnUpdate", function(self, elapsed)
      self.wait = self.wait - (elapsed or 0)
      if self.wait > 0 then
        return
      end
      self.wait = ALERT_TICK
      if next(alertTexts) == nil then
        self:Hide() -- nothing kept: no OnUpdate until the next alert
        return
      end
      alertTick()
    end)
  end
  alertClock:Show()
end

-- For the offline test: run the clock once.
UI.AlertTick = alertTick

-- A fight pauses a calm alert (log 2026-12-15: "Fehlt: Eisrüstung" came new with
-- the sound after every pull): hidden now, the same text after the fight keeps its
-- old clock instead of appearing anew. key -> { text, since }.
UI.alertPaused = {}
function UI.PauseAlert(key)
  if alertTexts[key] ~= nil then
    local kept = { text = alertTexts[key], since = alertSince[key] }
    UI.SetAlert(key, nil)
    UI.alertPaused[key] = kept
  end
end

-- sticky: stays on screen while kept, no sound (also not with silent false).
-- icons: textures shown instead of the text, in the icon row.
function UI.SetAlert(key, text, silent, color, sticky, icons)
  if alertTexts[key] == text then
    if text == nil then
      -- gone while paused (in the fight): a later alert starts anew (audit
      -- 2026-12-17: it took the old clock and did not show)
      UI.alertPaused[key] = nil
    elseif (alertSticky[key] or false) ~= (sticky or false) then
      -- the setting "buffsStay" was switched: stays now, or 5 s from now on
      alertSticky[key] = sticky or nil
      alertSilent[key] = silent or sticky or nil
      alertSince[key] = alertNow()
      startAlertClock()
      drawAlerts()
    elseif (icons and icons.sig) ~= (alertIcons[key] and alertIcons[key].sig) then
      alertIcons[key] = icons -- the same text, other icons (one hand poisoned, new rank)
      drawAlerts()
    end
    return
  end
  local paused = UI.alertPaused[key]
  UI.alertPaused[key] = nil
  local appears = text ~= nil and alertTexts[key] == nil
  local worse = text ~= nil and not appears and (color or "bad") == "bad" and (alertColors[key] or "bad") ~= "bad"
  ns.Log.Add("alert", key, "text", text, "color", color, "silent", silent, "sticky", sticky, "icons", icons and #icons)
  alertTexts[key], alertColors[key] = text, color
  alertIcons[key] = text ~= nil and icons or nil
  alertSticky[key] = text ~= nil and sticky or nil
  silent = silent or alertSticky[key]
  alertSilent[key] = silent or nil
  if text == nil then
    alertSince[key], alertWaiting[key] = nil, nil
  elseif appears and paused and paused.text == text and paused.since and alertNow() - paused.since < ALERT_REPEAT then
    alertSince[key] = paused.since -- back after a fight: no new show, no sound
    startAlertClock()
  elseif appears or worse then
    alertSince[key] = alertNow()
    if not silent then
      UI.PlayAlertSound()
    end
    startAlertClock()
  end
  drawAlerts()
end

function UI.GetAlert(key)
  return alertTexts[key]
end

-- Kept, but not seen yet: ALERT_MAX others are on screen.
function UI.AlertWaiting(key)
  return alertWaiting[key] == true
end

-- ---------------------------------------------------------------- combat banner

-- Combat start / end: one big line in the middle of the screen that fades in,
-- stays a moment and fades out, rising all the while (user request 2026-11-29:
-- a clearly visible upward move): it starts BANNER_START below its place and
-- climbs BANNER_RISE px, fast at first, then slower (ease out). A new one
-- replaces the one still showing. Calm look (user request 2026-12-07): the
-- window font with a soft shadow instead of a thick outline, the text a light
-- tint of its color, and two hairlines that open out to both sides and fade
-- towards their ends.
local BANNER_IN, BANNER_HOLD, BANNER_OUT = 0.25, 1.2, 0.8
local BANNER_Y = 120 -- above the character
local BANNER_START = -30 -- px below BANNER_Y where the text appears
local BANNER_RISE = 150 -- px the text climbs from fading in to gone
local BANNER_SIZE = 34
local BANNER_LINE = 90 -- px each hairline reaches out
local BANNER_LINE_GAP = 16 -- px between text and hairline
local BANNER_TINT = 0.55 -- share of the color in the text (rest: value white)
local banner

-- Position and hairlines of a banner face at `age` (seconds since it began).
local function bannerMotion(self, age)
  local life = BANNER_IN + BANNER_HOLD + BANNER_OUT
  local left = math.max(0, 1 - age / life)
  local y = BANNER_START + BANNER_RISE * (1 - left * left)
  self.text:SetPoint("CENTER", self, "CENTER", 0, y)
  local open = smooth(age / (BANNER_IN + 0.35))
  local w = math.max(1, BANNER_LINE * open)
  self.lineL:SetWidth(w)
  self.lineR:SetWidth(w)
  return y
end

local function bannerUpdate(self, elapsed)
  local age = self.age + elapsed
  self.age = age
  if age >= BANNER_IN + BANNER_HOLD + BANNER_OUT then
    self:Hide()
    return
  elseif age < BANNER_IN then
    self:SetAlpha(smooth(age / BANNER_IN))
  elseif age > BANNER_IN + BANNER_HOLD then
    self:SetAlpha(1 - smooth((age - BANNER_IN - BANNER_HOLD) / BANNER_OUT))
  else
    self:SetAlpha(1)
  end
  bannerMotion(self, age)
end

local function bannerLine(owner, point, relPoint, x, outward)
  local tex = owner:CreateTexture(nil, "ARTWORK")
  tex:SetTexture(WHITE)
  tex:SetHeight(1)
  tex:SetPoint(point, owner.text, relPoint, x, 0)
  tex.outward = outward
  return tex
end

local function paintBannerLine(tex, c)
  if type(CreateColor) == "function" and tex.SetGradient then
    local inner, outer = CreateColor(c[1], c[2], c[3], 0.7), CreateColor(c[1], c[2], c[3], 0)
    if tex.outward == "left" then
      tex:SetGradient("HORIZONTAL", outer, inner)
    else
      tex:SetGradient("HORIZONTAL", inner, outer)
    end
  else
    tex:SetColorTexture(c[1], c[2], c[3], 0.5)
  end
end

-- One banner face (text + two hairlines); the combat banner and the low
-- health / mana warning look the same (user request 2026-12-08).
local function newBannerFace(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:EnableMouse(false)
  f.text = f:CreateFontString(nil, "OVERLAY")
  f.text:SetPoint("CENTER", f, "CENTER", 0, 0)
  f.lineL = bannerLine(f, "RIGHT", "LEFT", -BANNER_LINE_GAP, "left")
  f.lineR = bannerLine(f, "LEFT", "RIGHT", BANNER_LINE_GAP, "right")
  f:Hide()
  return f
end

-- Text and color, back to the start of the rise (hidden until shown).
local function startBannerFace(f, text, color)
  f.text:SetFontObject(W.Font("banner"))
  f.text:SetShadowOffset(0, -2)
  f.text:SetShadowColor(0, 0, 0, 0.8)
  f.text:SetText(text)
  f.shownText = text
  local c, v = C[color or "value"] or C.value, C.value
  local t = BANNER_TINT
  f.text:SetTextColor(v[1] + (c[1] - v[1]) * t, v[2] + (c[2] - v[2]) * t, v[3] + (c[3] - v[3]) * t)
  paintBannerLine(f.lineL, c)
  paintBannerLine(f.lineR, c)
  f.lineL:SetWidth(1)
  f.lineR:SetWidth(1)
  f.age = 0
  f.text:SetPoint("CENTER", f, "CENTER", 0, BANNER_START)
  f:SetAlpha(0)
end

function UI.ShowCombatBanner(text, color)
  if not banner then
    banner = newBannerFace(UIParent)
    banner:SetSize(800, BANNER_SIZE + 10)
    banner:SetPoint("CENTER", UIParent, "CENTER", 0, BANNER_Y)
    banner:SetFrameStrata("HIGH")
    banner:SetScript("OnUpdate", bannerUpdate)
  end
  startBannerFace(banner, text, color)
  banner:Show()
end

-- ---------------------------------------------------------------- low health and mana

-- Warnings.CheckLow (user requests 2026-12-07 / 08 / 09): the line looks like
-- the combat banner and rises like it, but stops at the top of its climb and
-- stays there bobbing gently up and down while the value is low (the `riser`,
-- user request 2026-12-09: stay and bob instead of rising every 10 s); then it
-- fades out. Critical: the same, blinking as well (the `holder`). One lane per kind ("health",
-- "mana", "both", user request 2026-12-08: each on its own), all at the same
-- place; their gates exclude each other, so at most one is seen. A lane holds
-- gate chains (nested frames) whose alphas are 1 = open, 0 = shut (may be
-- secret, from a gate curve: SetAlpha takes secrets): one per riser face and
-- one for the holder. A riser's chain also holds "not critical", the holder's
-- "critical", so the two never show at once, also when critical is secret (bug
-- 2026-12-09: both ran behind open gates at 10 % or less, a line rose, faded at
-- the top and came back blinking there, and every 10 s a new one climbed into
-- it). "Not critical" of the combined kind is "health above 10 % or mana above
-- 10 %", an or that one chain cannot hold: it gets two risers (health not
-- critical / health critical but mana not), which exclude each other too.
-- LOW: below = px from the alert cards' bottom edge down to the lanes' center
-- (user request 2026-12-08: up where the alert cards are, a little below them;
-- the rise ends at +BANNER_START + BANNER_RISE = 120 from the center, so the
-- text ends some px under the lowest card), period / dim = the holder's blink,
-- leave = the fade-out; bob / bobPeriod = px up and down and seconds of the bobbing; risers /
-- riserGates / holdGates = faces and chain lengths per lane.
local LOW = {
  below = 150,
  period = 1.1,
  dim = 0.3,
  leave = 0.4,
  bob = 5,
  bobPeriod = 1.8,
  risers = 2,
  riserGates = 4,
  holdGates = 2,
}
local low -- kind -> lane

local function lowHoldUpdate(self, elapsed)
  local age = self.age + elapsed
  self.age = age
  if self.leaving then
    self.fade = math.max(0, self.fade - elapsed / LOW.leave)
    if self.fade <= 0 then
      self:Hide()
      return
    end
  end
  local stop = BANNER_IN + BANNER_HOLD
  local alpha
  if age < stop then
    bannerMotion(self, age)
    alpha = age < BANNER_IN and smooth(age / BANNER_IN) or 1
  else
    -- at the top: bob, going on upwards where the climb stopped
    local t = age - stop
    local y = bannerMotion(self, stop)
    self.text:SetPoint("CENTER", self, "CENTER", 0, y + LOW.bob * math.sin(2 * math.pi * t / LOW.bobPeriod))
    alpha = 1
    if self.blink then
      alpha = LOW.dim + (1 - LOW.dim) * (0.5 + 0.5 * math.cos(2 * math.pi * t / LOW.period))
    end
  end
  self:SetAlpha(alpha * self.fade)
end

-- `n` nested frames on `root`; the last one parents the face.
local function lowChain(root, n)
  local gates, parent = {}, root
  for i = 1, n do
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    gates[i], parent = f, f
  end
  return gates
end

local function lowLane(kind)
  low = low or {}
  if low[kind] then
    return low[kind]
  end
  local root = CreateFrame("Frame", nil, UIParent)
  root:SetSize(800, BANNER_SIZE + 10)
  root:SetPoint("CENTER", UI.AlertAnchor(), "BOTTOM", 0, -LOW.below) -- under the alert cards, moves with them
  root:SetFrameStrata("HIGH")
  root:EnableMouse(false)
  local lane = { root = root, risers = {}, riserGates = {} }
  for i = 1, LOW.risers do
    local gates = lowChain(root, LOW.riserGates)
    local face = newBannerFace(gates[#gates])
    face:SetAllPoints(gates[#gates])
    face:SetScript("OnUpdate", lowHoldUpdate)
    lane.risers[i], lane.riserGates[i] = face, gates
  end
  lane.holdGates = lowChain(root, LOW.holdGates)
  lane.holder = newBannerFace(lane.holdGates[#lane.holdGates])
  lane.holder:SetAllPoints(lane.holdGates[#lane.holdGates])
  lane.holder:SetScript("OnUpdate", lowHoldUpdate)
  lane.holder.blink = true
  lane.faces = { lane.holder }
  for _, riser in ipairs(lane.risers) do
    lane.faces[#lane.faces + 1] = riser
  end
  low[kind] = lane
  return lane
end

-- The gates of one lane, also while a face runs (a secret gate follows every
-- change): risers = one alpha list per riser face (missing = that face shut),
-- hold = the holder's list. A list shorter than its chain leaves the rest
-- open. Never `or 0` on a value: a secret must not be tested.
function UI.SetLowGates(kind, risers, hold)
  local function setGates(gates, alphas)
    for i, gate in ipairs(gates) do
      if not alphas then
        gate:SetAlpha(i == 1 and 0 or 1)
      elseif i <= #alphas then
        gate:SetAlpha(alphas[i])
      else
        gate:SetAlpha(1)
      end
    end
  end
  local lane = lowLane(kind)
  for i, gates in ipairs(lane.riserGates) do
    setGates(gates, risers[i])
  end
  setGates(lane.holdGates, hold)
end

-- The lane is up: its faces run (and are not fading out).
function UI.LowUp(kind)
  local lane = low and low[kind]
  return lane ~= nil and lane.holder:IsShown() and not lane.holder.leaving
end

-- Puts the lane up: every face (risers and holder) starts its climb at the
-- same moment, so the gates only switch which one is seen, at the same place.
-- Already up: nothing, the line stays where it is.
function UI.ShowLow(kind, text)
  if UI.LowUp(kind) then
    return
  end
  ns.Log.Add("low", "show", "kind", kind)
  local lane = lowLane(kind)
  for _, face in ipairs(lane.faces) do
    startBannerFace(face, text, "bad")
    face.fade, face.leaving = 1, nil
    face:Show()
  end
end

-- No longer low: the lane's faces fade out.
function UI.ReleaseLow(kind)
  local lane = low and low[kind]
  if lane and UI.LowUp(kind) then
    ns.Log.Add("low", "release", "kind", kind)
    for _, face in ipairs(lane.faces) do
      face.leaving = true
    end
  end
end

-- kind nil: every lane.
function UI.HideLow(kind)
  for k, lane in pairs(low or {}) do
    if kind == nil or k == kind then
      for _, face in ipairs(lane.faces) do
        face:Hide()
      end
    end
  end
end

-- For the load test and /isistats debug: kind -> lane, once they exist.
function UI.LowFrames()
  return low
end

-- The text on screen (nil: none) and the frame (for the load test).
function UI.GetCombatBanner()
  return banner and banner:IsShown() and banner.shownText or nil, banner
end
