local _, ns = ...
local L = ns.L
local C = ns.Colors
local W = ns.Widgets

-- Settings window (/isistats config; user request 2027-01-02): pages on the
-- left, cards with switches in the middle, the stats window itself as the live
-- preview on the right (Core.lua ApplyPosition asks for PreviewHost). It wears
-- the skin and the font of the stats window. Options -> AddOns only holds a
-- button that opens it. Built on the first opening.

local Options = {}
ns.Options = Options

local MEDIA = "Interface\\AddOns\\isiStatsForever\\media\\"
local WIDTH, HEIGHT = 960, 610
local TITLE_H = 40
local NAV_W = 168
local NAV_H = 34
local SIDE_W = 302 -- the stats window is 270 wide
local PAD = 16
local HEAD_H = 46 -- page title and the buttons for all rows
local CONTENT_W = WIDTH - NAV_W - SIDE_W - 2 * PAD - 12 -- 12: scroll bar
local CARD_GAP = 12
local CARD_PAD = 12
local CARD_HEAD = 30
local ROW_PAD = 7
local SWITCH_W, SWITCH_H, KNOB = 32, 16, 12
local LABEL_W = CONTENT_W - 2 * CARD_PAD - SWITCH_W - 14
local LINE_H = 13 -- fallback height of one text line
local WHEEL_STEP = 60
local SWATCH_H, SWATCH_GAP = 66, 8

local panel, category -- the window; Blizzard's settings page
local open = false
local previewOn = true -- the stats window sits in the preview (not on a full page)
local pages, cards, switches = {}, {}, {} -- switches: in page order
local rowSwitch = {} -- value row id -> switch
local current, query = "look", ""
local texts, painters = {}, {} -- follow the font setting and the skin
local look -- skin and font the window was last painted with

-- ---------------------------------------------------------------- pieces

local function text(parent, role, color, str)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFontObject(W.Font(role))
  fs:SetJustifyH("LEFT")
  fs:SetText(str or "")
  texts[#texts + 1] = { fs = fs, role = role, color = color }
  W.setColor(fs, color)
  return fs
end

local function paintBy(fn)
  painters[#painters + 1] = fn
  fn()
end

local function fill(tex, token)
  paintBy(function()
    tex:SetColorTexture(W.rgba(C[token], 1))
  end)
end

local function hover(button)
  local tex = button:CreateTexture(nil, "HIGHLIGHT")
  tex:SetAllPoints()
  fill(tex, "hover")
end

-- Mouse-over help: the full name and what it does.
local function addHelp(frame, title, help)
  frame:SetScript("OnEnter", function(self)
    if type(GameTooltip) ~= "table" or not GameTooltip.SetOwner then
      return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, C.heading[1], C.heading[2], C.heading[3], 1, true)
    if help and help ~= "" then
      GameTooltip:AddLine(help, C.label[1], C.label[2], C.label[3], true)
    end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function()
    if type(GameTooltip) == "table" and GameTooltip.Hide then
      GameTooltip:Hide()
    end
  end)
end

local function flatButton(parent, label, width, help, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, 24)
  local box = W.newBox(b, "BACKGROUND", 0, W.RADIUS)
  box:SetColor(C.value, 0.12)
  hover(b)
  local fs = text(b, "optSmall", "value", label)
  fs:SetPoint("CENTER", 0, 0)
  b:SetScript("OnClick", onClick)
  addHelp(b, label, help)
  return b
end

-- ---------------------------------------------------------------- switches

local function paintSwitch(cb)
  local on = cb.on
  local c = on and C.bar or C.track
  cb.track:SetVertexColor(c[1], c[2], c[3], 1)
  local k = on and C.value or C.label
  cb.knob:SetVertexColor(k[1], k[2], k[3], 1)
  cb.knob:ClearAllPoints()
  cb.knob:SetPoint("CENTER", cb.track, on and "RIGHT" or "LEFT", on and -SWITCH_H / 2 or SWITCH_H / 2, 0)
  W.setColor(cb.label, on and "value" or "label")
end

-- The first sentence of a help text: what stands under the label, the tooltip
-- has all of it. A dot after one or two letters is an abbreviation (e.g.).
local function firstSentence(str)
  local from = 1
  while true do
    local dot = str:find(". ", from, true)
    if not dot then
      return str
    end
    if #(str:sub(1, dot - 1):match("[^%s%.]*$")) > 2 then
      return str:sub(1, dot)
    end
    from = dot + 1
  end
end

-- A whole line to click: label, short help under it (spec.brief: only in the
-- tooltip) and the switch on the right.
-- spec: { label, get, set, tip, brief, id (value row), name (place in panel) }
local function newSwitch(parent, spec)
  local cb = CreateFrame("CheckButton", nil, parent)
  cb.spec = spec
  hover(cb)
  cb.label = text(cb, "optText", "value", spec.label)
  cb.label:SetPoint("TOPLEFT", CARD_PAD, -ROW_PAD)
  cb.label:SetWidth(LABEL_W)
  cb.label:SetWordWrap(true)
  if not spec.brief then
    cb.help = text(cb, "optSmall", "label", firstSentence(spec.tip))
    cb.help:SetPoint("TOPLEFT", cb.label, "BOTTOMLEFT", 0, -2)
    cb.help:SetWidth(LABEL_W)
    cb.help:SetWordWrap(true)
  end
  cb.track = cb:CreateTexture(nil, "ARTWORK")
  cb.track:SetTexture(MEDIA .. "switch_track")
  cb.track:SetSize(SWITCH_W, SWITCH_H)
  cb.track:SetPoint("RIGHT", -CARD_PAD, 0)
  cb.knob = cb:CreateTexture(nil, "OVERLAY")
  cb.knob:SetTexture(MEDIA .. "switch_knob")
  cb.knob:SetSize(KNOB, KNOB)
  cb:SetScript("OnClick", function(self)
    spec.set(self:GetChecked() and true or false)
    Options.Sync()
  end)
  addHelp(cb, spec.label, spec.tip)
  return cb
end

local function syncSwitch(cb)
  cb.on = cb.spec.get() and true or false
  cb:SetChecked(cb.on)
  paintSwitch(cb)
end

local function stringHeight(fs)
  local h = fs.GetStringHeight and tonumber(fs:GetStringHeight()) or nil
  return (h and h > 0) and h or LINE_H
end

local function switchHeight(cb)
  local h = 2 * ROW_PAD + stringHeight(cb.label)
  if cb.help then
    h = h + 2 + stringHeight(cb.help)
  end
  return math.ceil(h)
end

-- ---------------------------------------------------------------- other controls

-- Self-built slider (no template: their names differ between clients).
local function slider(parent, label, step, onChange, help)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(CONTENT_W - 2 * CARD_PAD, 24)
  holder:EnableMouse(true)
  local fs = text(holder, "optText", "value", label)
  fs:SetPoint("LEFT", 0, 0)
  local valueText = text(holder, "optText", "value", "")
  valueText:SetPoint("RIGHT", 0, 0)
  local width = 200

  local s = CreateFrame("Slider", nil, holder)
  s:SetOrientation("HORIZONTAL")
  s:SetSize(width, 16)
  s:SetPoint("RIGHT", -48, 0)
  s:SetMinMaxValues(0, 100)
  s:SetValueStep(step)
  if s.SetObeyStepOnDrag then
    s:SetObeyStepOnDrag(true)
  end
  s:EnableMouse(true)
  addHelp(holder, label, help)
  addHelp(s, label, help)

  local track = s:CreateTexture(nil, "BACKGROUND")
  track:SetPoint("LEFT")
  track:SetPoint("RIGHT")
  track:SetHeight(4)
  fill(track, "track")
  local bar = s:CreateTexture(nil, "BORDER")
  bar:SetPoint("LEFT", track, "LEFT")
  bar:SetHeight(4)
  fill(bar, "bar")
  local thumb = s:CreateTexture(nil, "OVERLAY")
  thumb:SetTexture(MEDIA .. "switch_knob")
  thumb:SetVertexColor(C.value[1], C.value[2], C.value[3], 1)
  thumb:SetSize(14, 14)
  s:SetThumbTexture(thumb)

  local syncing = false
  local function show(v)
    valueText:SetText(string.format("%d%%", v))
    bar:SetWidth(math.max(1, width * v / 100))
  end
  s:SetScript("OnValueChanged", function(_, v)
    v = math.floor(v / step + 0.5) * step
    show(v)
    if not syncing then
      onChange(v)
    end
  end)
  holder.SetSliderValue = function(_, v)
    syncing = true
    s:SetValue(v)
    show(v)
    syncing = false
  end
  return holder
end

-- One skin as a small picture of the window in its own colors.
local function swatch(parent, id, width)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, SWATCH_H)
  local function color(token)
    return ns.Skins.Color(id, token)
  end
  W.newBox(b, "BACKGROUND", 0, W.RADIUS):SetColor(color("bg"), 1)
  local band = b:CreateTexture(nil, "BORDER")
  band:SetPoint("TOPLEFT", 8, -8)
  band:SetPoint("TOPRIGHT", -8, -8)
  band:SetHeight(6)
  local t = color("title")
  band:SetColorTexture(t[1], t[2], t[3], math.max(0.25, t[4] or 1))
  local part = (width - 16 - 2 * 4) / 3
  for i = 1, 3 do
    local tile = b:CreateTexture(nil, "BORDER")
    tile:SetPoint("TOPLEFT", 8 + (i - 1) * (part + 4), -19)
    tile:SetSize(part, 14)
    local c = color(i == 3 and "bar" or "tile")
    tile:SetColorTexture(c[1], c[2], c[3], 1)
  end
  local label = text(b, "optText", "value", L["SKIN_" .. id:upper()])
  label:SetPoint("BOTTOMLEFT", 9, 9)
  -- The skin in use: its edge lit and a dot next to the name.
  local ring = W.newRing(b, "OVERLAY", 0)
  local dot = b:CreateTexture(nil, "OVERLAY")
  dot:SetTexture(MEDIA .. "switch_knob")
  dot:SetSize(10, 10)
  dot:SetPoint("BOTTOMRIGHT", -9, 10)
  local own = color("bar")
  dot:SetVertexColor(own[1], own[2], own[3], 1)
  hover(b)
  function b.SetWorn(_, worn)
    b.worn = worn
    ring:SetColor(worn and own or C.border, worn and 1 or nil)
    dot:SetShown(worn)
  end
  b:SetScript("OnClick", function()
    ns.SetSkin(id)
  end)
  addHelp(b, L["SKIN_" .. id:upper()], L.TIP_SKIN)
  return b
end

-- ---------------------------------------------------------------- pages

local function addPage(key, title, scope)
  local page = { key = key, title = title, scope = scope, switches = {} }
  pages[#pages + 1] = page
  pages[key] = page
  return page
end

-- extra: { height, words (for the search), build(card) } above the switches.
local function cardLook(card)
  local box = W.newBox(card, "BACKGROUND", 0, W.RADIUS)
  local ring = W.newRing(card, "BORDER", 0)
  paintBy(function()
    box:SetColor(C.tile, 0.75)
    ring:SetColor(C.border)
  end)
end

local function addCard(page, title, specs, extra)
  local card = CreateFrame("Frame", nil, panel.content)
  card:SetWidth(CONTENT_W)
  card.page, card.title, card.switches, card.extra = page, title, {}, extra
  cardLook(card)
  card.head = text(card, "optSmall", "section", title)
  card.head:SetPoint("TOPLEFT", CARD_PAD, -10)
  if extra then
    card.block = CreateFrame("Frame", nil, card)
    card.block:SetPoint("TOPLEFT", CARD_PAD, -CARD_HEAD)
    card.block:SetSize(CONTENT_W - 2 * CARD_PAD, extra.height)
    extra.build(card.block)
  end
  for _, spec in ipairs(specs) do
    local cb = newSwitch(card, spec)
    card.switches[#card.switches + 1] = cb
    page.switches[#page.switches + 1] = cb
    switches[#switches + 1] = cb
    if spec.id then
      rowSwitch[spec.id] = cb
    elseif spec.name then
      panel[spec.name] = cb
    end
  end
  cards[#cards + 1] = card
  return card
end

local function layoutSpec(key, label, tip)
  return {
    name = key,
    label = label,
    tip = tip,
    get = function()
      return ns.GetLayout(key)
    end,
    set = function(on)
      ns.SetLayout(key, on)
    end,
  }
end

local function spec(name, label, get, set, tip)
  return { name = name, label = label, get = get, set = set, tip = tip }
end

-- Two boxes that exclude each other (none = always visible).
local function combatSpec(name, mode, label, tip)
  return spec(name, label, function()
    return ns.GetCombatMode() == mode
  end, function(on)
    ns.SetCombatMode(on and mode or "always")
  end, tip)
end

local function itemLevelSpec(key, label, tip)
  return spec(key, label, function()
    return ns.ItemLevel.Get(key)
  end, function(on)
    ns.ItemLevel.Set(key, on)
  end, tip)
end

local function ammoSpec(name, key, label, tip)
  return spec(name, label, function()
    return ns.Ammo.Get(key)
  end, function(on)
    ns.Ammo.Set(on, key)
  end, tip)
end

-- The catalog's sections: the buffs and warnings, or all the others.
local function addRows(page, warnings)
  for _, section in ipairs(ns.Data.GetCatalog()) do
    if ns.IsWarningSection(section) == warnings and #section.rows > 0 then
      local specs = {}
      for i, row in ipairs(section.rows) do
        local id = row.id
        specs[i] = {
          id = id,
          label = row.label,
          brief = true,
          tip = row.tip or ns.Data.RowTip(id) or string.format(L.TIP_ROW_FMT, row.label),
          get = function()
            return ns.IsRowEnabled(id)
          end,
          set = function(on)
            ns.SetRowEnabled(id, on)
          end,
        }
      end
      addCard(page, section.title, specs)
    end
  end
end

local function buildPages()
  local page = addPage("look", L.OPT_GROUP_LOOK)
  local skinRows = math.ceil(#ns.Skins.ORDER / 3)
  local names = { L.OPT_ALPHA }
  for _, id in ipairs(ns.Skins.ORDER) do
    names[#names + 1] = L["SKIN_" .. id:upper()]
  end
  addCard(
    page,
    L.SET_CARD_SKIN,
    { spec("skinMotion", L.OPT_SKIN_MOTION, ns.GetSkinMotion, ns.SetSkinMotion, L.TIP_SKIN_MOTION) },
    {
      height = skinRows * (SWATCH_H + SWATCH_GAP) + 32,
      words = table.concat(names, " "),
      build = function(block)
        panel.skins = {}
        local width = (CONTENT_W - 2 * CARD_PAD - 2 * SWATCH_GAP) / 3
        for i, id in ipairs(ns.Skins.ORDER) do
          local b = swatch(block, id, width)
          local col, line = (i - 1) % 3, math.floor((i - 1) / 3)
          b:SetPoint("TOPLEFT", col * (width + SWATCH_GAP), -line * (SWATCH_H + SWATCH_GAP))
          panel.skins[id] = b
        end
        panel.alpha = slider(block, L.OPT_ALPHA, 5, ns.SetAlpha, L.TIP_ALPHA)
        panel.alpha:SetPoint("BOTTOMLEFT", 0, 4)
      end,
    }
  )
  addCard(page, L.SET_CARD_DISPLAY, {
    layoutSpec("tiles", L.OPT_TILES, L.TIP_TILES),
    spec("headers", L.OPT_HEADERS, ns.GetShowHeaders, ns.SetShowHeaders, L.TIP_HEADERS),
    layoutSpec("combineRows", L.OPT_COMBINE, L.TIP_COMBINE),
    layoutSpec("classAccent", L.OPT_CLASS_ACCENT, L.TIP_CLASS_ACCENT),
    layoutSpec("modernFont", L.OPT_FONT, L.TIP_FONT),
    layoutSpec("spacious", L.OPT_SPACIOUS, L.TIP_SPACIOUS),
    spec("flash", L.OPT_FLASH, ns.GetFlashChanges, ns.SetFlashChanges, L.TIP_FLASH),
  })

  page = addPage("window", L.OPT_GENERAL)
  addCard(page, L.SET_CARD_POSITION, {
    spec("dock", L.OPT_DOCK, ns.IsDocked, function(on)
      if on ~= ns.IsDocked() then
        ns.ToggleDock()
      end
    end, L.TIP_DOCK),
    spec("lock", L.OPT_LOCK, ns.IsLocked, ns.SetLocked, L.TIP_LOCK),
  })
  addCard(page, L.SET_CARD_COMBAT, {
    combatSpec("combatHide", "hide", L.OPT_COMBAT_HIDE, L.TIP_COMBAT_HIDE),
    combatSpec("combatOnly", "only", L.OPT_COMBAT_ONLY, L.TIP_COMBAT_ONLY),
  })

  page = addPage("warnings", L.OPT_GROUP_WARNINGS, "warnings")
  addCard(page, L.SET_CARD_ALERTS, {
    spec("buffsStay", L.OPT_BUFFS_STAY, ns.GetBuffsStay, ns.SetBuffsStay, L.TIP_BUFFS_STAY),
    spec("lowWarning", L.OPT_LOW_WARNING, ns.GetLowWarning, ns.SetLowWarning, L.TIP_LOW_WARNING),
    spec("combatBanner", L.OPT_COMBAT_BANNER, ns.GetCombatBanner, ns.SetCombatBanner, L.TIP_COMBAT_BANNER),
    spec("alertSound", L.OPT_ALERT_SOUND, ns.GetAlertSound, ns.SetAlertSound, L.TIP_ALERT_SOUND),
  }, {
    height = 30,
    words = L.OPT_MOVE_ALERTS .. " " .. L.OPT_RESET_ALERTS,
    build = function(block)
      local width = (CONTENT_W - 2 * CARD_PAD - 8) / 2
      local move = flatButton(block, L.OPT_MOVE_ALERTS, width, L.TIP_MOVE_ALERTS, function()
        Options.Close() -- the sample card must not hide behind the window
        ns.UI.MoveAlerts()
      end)
      move:SetPoint("TOPLEFT", 0, 0)
      local reset = flatButton(block, L.OPT_RESET_ALERTS, width, L.TIP_RESET_ALERTS, ns.ResetAlertPosition)
      reset:SetPoint("TOPRIGHT", 0, 0)
    end,
  })
  addRows(page, true)

  page = addPage("flights", L.OPT_GROUP_FLIGHT)
  addCard(page, L.SET_CARD_FLIGHT, {
    spec("flightTimes", L.OPT_FLIGHT_TIMES, ns.GetFlightTimes, ns.SetFlightTimes, L.TIP_FLIGHT_TIMES),
    spec("flightBar", L.OPT_FLIGHT_BAR, ns.GetFlightBar, ns.SetFlightBar, L.TIP_FLIGHT_BAR),
    spec("flightLanding", L.OPT_FLIGHT_LANDING, ns.GetFlightLanding, ns.SetFlightLanding, L.TIP_FLIGHT_LANDING),
    spec(
      "flightBarUnknown",
      L.OPT_FLIGHT_BAR_UNKNOWN,
      ns.GetFlightBarUnknown,
      ns.SetFlightBarUnknown,
      L.TIP_FLIGHT_BAR_UNKNOWN
    ),
  })

  page = addPage("items", L.OPT_GROUP_ITEMS)
  addCard(page, L.SET_CARD_ILVL, {
    itemLevelSpec("ilvlTooltip", L.OPT_ILVL_TOOLTIP, L.TIP_ILVL_TOOLTIP),
    itemLevelSpec("ilvlCharacter", L.OPT_ILVL_CHARACTER, L.TIP_ILVL_CHARACTER),
    itemLevelSpec("ilvlBags", L.OPT_ILVL_BAGS, L.TIP_ILVL_BAGS),
  })
  addCard(page, L.SET_CARD_BAGS, {
    ammoSpec("bagFree", "bagFree", L.OPT_BAG_FREE, L.TIP_BAG_FREE),
    ammoSpec("ammoRoom", nil, L.OPT_AMMO_ROOM, L.TIP_AMMO_ROOM),
    spec("lootTooltip", L.OPT_LOOT_TOOLTIP, function()
      return ns.LootLog.Get()
    end, ns.LootLog.Set, L.TIP_LOOT_TOOLTIP),
    spec("destroyChat", L.OPT_DESTROY_CHAT, ns.LootLog.GetDestroyChat, ns.LootLog.SetDestroyChat, L.TIP_DESTROY_CHAT),
  })
  addCard(page, L.SET_CARD_VENDOR, {
    spec("repairCost", L.OPT_REPAIR_COST, ns.GetRepairCost, ns.SetRepairCost, L.TIP_REPAIR_COST),
    spec("autoRepair", L.OPT_AUTO_REPAIR, ns.GetAutoRepair, ns.SetAutoRepair, L.TIP_AUTO_REPAIR),
  })

  page = addPage("values", L.OPT_GROUP_VALUES, "values")
  addRows(page, false)

  page = addPage("other", L.OPT_GROUP_OTHER)
  addCard(page, L.SET_CARD_CHAT, {
    spec("chatHistory", L.OPT_CHAT_HISTORY, ns.ChatHistory.GetArrows, ns.ChatHistory.SetArrows, L.TIP_CHAT_HISTORY),
    spec("muteNoPower", L.OPT_MUTE_NO_POWER, ns.GetMuteNoPower, ns.SetMuteNoPower, L.TIP_MUTE_NO_POWER),
    spec("muteNotReady", L.OPT_MUTE_NOT_READY, ns.GetMuteNotReady, ns.SetMuteNotReady, L.TIP_MUTE_NOT_READY),
    spec("versionCheck", L.OPT_VERSION_CHECK, ns.GetVersionCheck, ns.SetVersionCheck, L.TIP_VERSION_CHECK),
  })
  addCard(page, L.SET_CARD_GAME, {
    itemLevelSpec("questLevel", L.OPT_QUEST_LEVEL, L.TIP_QUEST_LEVEL),
    spec("meterReset", L.OPT_METER_RESET, ns.GetResetMeterOnJoin, ns.SetResetMeterOnJoin, L.TIP_METER_RESET),
  })
end

-- The statistics page (StatsPage.lua) fills the cards' and the preview's place.
local function buildStats()
  addPage("stats", L.ST_PAGE).full = true
  panel.stats = CreateFrame("Frame", nil, panel)
  panel.stats:Hide()
  panel.stats:SetPoint("TOPLEFT", NAV_W + PAD, -TITLE_H - HEAD_H)
  local width, height = WIDTH - NAV_W - 2 * PAD, HEIGHT - TITLE_H - HEAD_H - PAD
  panel.stats:SetSize(width, height)
  ns.StatsPage.Build(panel.stats, width, {
    text = text,
    fill = fill,
    hover = hover,
    paintBy = paintBy,
    cardLook = cardLook,
    height = height,
  })
end

local function fullPage()
  return query == "" and pages[current].full or false
end

-- ---------------------------------------------------------------- search and layout

-- Lower case, also for the German letters string.lower leaves alone.
local function fold(str)
  return (str:lower():gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"))
end

local function found(...)
  return fold(table.concat({ ... }, " ")):find(query, 1, true) ~= nil
end

-- Places the cards of the page, or while searching every card with a hit and
-- only its matching switches. Text heights depend on the font: run again when
-- it changes.
local function layout()
  local y, shownCards = 0, 0
  local searching = query ~= ""
  for _, card in ipairs(cards) do
    local cardY, hits = -CARD_HEAD, 0
    local inPage = searching or card.page.key == current
    if card.block then
      local show = inPage and (not searching or found(card.title, card.extra.words))
      card.block:SetShown(show)
      if show then
        cardY, hits = cardY - card.extra.height, 1
      end
    end
    for _, cb in ipairs(card.switches) do
      local show = inPage and (not searching or found(card.page.title, card.title, cb.spec.label))
      if show then
        hits = hits + 1
        local h = switchHeight(cb)
        cb:ClearAllPoints()
        cb:SetPoint("TOPLEFT", 0, cardY)
        cb:SetSize(CONTENT_W, h)
        cardY = cardY - h
      end
      cb:SetShown(show)
    end
    if hits > 0 then
      shownCards = shownCards + 1
      card.head:SetText(searching and string.format("%s · %s", card.page.title, card.title) or card.title)
      card:ClearAllPoints()
      card:SetPoint("TOPLEFT", 0, y)
      card:SetHeight(-cardY + 8)
      y = y + cardY - 8 - CARD_GAP
    end
    card:SetShown(hits > 0)
  end
  local full = fullPage()
  panel.none:SetShown(shownCards == 0 and not full)
  panel.stats:SetShown(full)
  panel.side:SetShown(not full)
  panel.pageTitle:SetText(searching and L.SET_RESULTS or pages[current].title)
  panel.bulk:SetShown(not searching and pages[current].scope ~= nil)
  panel.bulk:SetScope(pages[current].scope)
  local height = math.max(1, -y)
  panel.content:SetHeight(height)
  local hidden = math.max(0, height - (HEIGHT - TITLE_H - HEAD_H - PAD))
  panel.bar:SetMinMaxValues(0, hidden)
  panel.bar:SetShown(hidden > 0)
  panel.shownCards = shownCards
end

local function scrollTo(v)
  panel.bar:SetValue(v)
  panel.scroll:SetVerticalScroll(v)
end

local function setQuery(str)
  query = fold(strtrim(str or ""))
  panel.placeholder:SetShown((str or "") == "")
  layout()
  scrollTo(0)
  if open and previewOn == fullPage() then
    previewOn = not previewOn
    ns.ApplyPosition() -- the stats window comes or goes
    ns.ApplyCombatVisibility()
  end
  Options.Sync()
end

function Options.ShowPage(key)
  if not panel or not pages[key] then
    return
  end
  current = key
  panel.search:ClearFocus()
  panel.search:SetText("")
  setQuery("")
end

-- For the search box and the tests.
Options.Search = function(str)
  if panel then
    setQuery(str)
  end
end

-- ---------------------------------------------------------------- state

local function paintNav(button)
  local active = query == "" and button.page.key == current
  button.mark:SetShown(active)
  button.back:SetShown(active)
  W.setColor(button.label, active and "value" or "label")
  local c = active and C.bar or C.label
  button.icon:SetVertexColor(c[1], c[2], c[3], 1)
  local on = 0
  for _, cb in ipairs(button.page.switches) do
    on = on + (cb.on and 1 or 0)
  end
  button.count:SetText(button.page.full and "" or string.format("%d/%d", on, #button.page.switches))
end

-- The colors and the font of the stats window, only when one of them changed.
local function repaint()
  local now = ns.GetSkin() .. tostring(ns.GetLayout("modernFont"))
  if now == look then
    return
  end
  look = now
  for _, entry in ipairs(texts) do
    entry.fs:SetFontObject(W.Font(entry.role))
    W.setColor(entry.fs, entry.color)
  end
  for _, paint in ipairs(painters) do
    paint()
  end
  layout()
end

function Options.Sync()
  if not panel then
    return
  end
  repaint()
  for _, cb in ipairs(switches) do
    syncSwitch(cb)
  end
  for id, b in pairs(panel.skins) do
    b:SetWorn(id == ns.GetSkin())
  end
  panel.alpha:SetSliderValue(ns.GetAlpha())
  for _, button in ipairs(panel.nav) do
    paintNav(button)
  end
end

-- Where the stats window sits while the settings are open, else nil.
function Options.PreviewHost()
  return open and panel and not fullPage() and panel.preview or nil
end

-- ---------------------------------------------------------------- window

local function buildTitle()
  local bar = CreateFrame("Frame", nil, panel)
  bar:SetPoint("TOPLEFT")
  bar:SetPoint("TOPRIGHT")
  bar:SetHeight(TITLE_H)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function()
    panel:StartMoving()
  end)
  bar:SetScript("OnDragStop", function()
    panel:StopMovingOrSizing()
    local point, _, relativePoint, x, y = panel:GetPoint(1)
    if point then
      ns.SetOptionsPosition({ point, relativePoint, x, y })
    end
  end)
  local band = W.newBox(bar, "BACKGROUND", 0, W.RADIUS, true)
  paintBy(function()
    band:SetColor(C.title)
  end)
  local under = bar:CreateTexture(nil, "BORDER")
  under:SetPoint("BOTTOMLEFT", 1, 0)
  under:SetPoint("BOTTOMRIGHT", -1, 0)
  under:SetHeight(1)
  fill(under, "border")
  local title = text(bar, "optTitle", "heading", ns.Util.brandTitle())
  title:SetPoint("LEFT", PAD, 0)

  local close = CreateFrame("Button", nil, bar)
  close:SetSize(28, 28)
  close:SetPoint("RIGHT", -6, 0)
  local x = text(close, "optText", "label", "x")
  x:SetPoint("CENTER", 0, 1)
  close:SetScript("OnEnter", function()
    W.setColor(x, "close")
  end)
  close:SetScript("OnLeave", function()
    W.setColor(x, "label")
  end)
  close:SetScript("OnClick", Options.Close)

  local search = CreateFrame("EditBox", nil, bar)
  panel.search = search
  search:SetSize(220, 24)
  search:SetPoint("RIGHT", close, "LEFT", -8, 0)
  search:SetAutoFocus(false)
  search:SetMaxLetters(40)
  search:SetTextInsets(9, 9, 0, 0)
  texts[#texts + 1] = { fs = search, role = "optText", color = "value" }
  search:SetFontObject(W.Font("optText"))
  W.newBox(search, "BACKGROUND", 0, W.RADIUS):SetColor(C.shadow, 0.35)
  local ring = W.newRing(search, "BORDER", 0)
  paintBy(function()
    ring:SetColor(C.border)
  end)
  panel.placeholder = text(search, "optText", "section", L.SET_SEARCH)
  panel.placeholder:SetPoint("LEFT", 10, 0)
  search:SetScript("OnTextChanged", function(self, userInput)
    if userInput then
      setQuery(self:GetText())
    end
  end)
  search:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
  end)
  search:SetScript("OnEscapePressed", function()
    Options.ShowPage(current)
  end)
end

local function line(parent, anchorX)
  local tex = parent:CreateTexture(nil, "BORDER")
  tex:SetWidth(1)
  tex:SetPoint("TOPLEFT", panel, "TOPLEFT", anchorX, -TITLE_H)
  tex:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", anchorX, 1)
  fill(tex, "border")
end

local function buildNav()
  panel.nav = {}
  for i, page in ipairs(pages) do
    local b = CreateFrame("Button", nil, panel)
    b.page = page
    b:SetSize(NAV_W - 16, NAV_H)
    b:SetPoint("TOPLEFT", 8, -TITLE_H - 10 - (i - 1) * (NAV_H + 3) - (page.full and 12 or 0)) -- set apart
    b.back = b:CreateTexture(nil, "BACKGROUND")
    b.back:SetAllPoints()
    paintBy(function()
      b.back:SetColorTexture(C.tile[1], C.tile[2], C.tile[3], 0.95)
    end)
    hover(b)
    b.mark = b:CreateTexture(nil, "ARTWORK")
    b.mark:SetPoint("LEFT", 0, 0)
    b.mark:SetSize(2, NAV_H - 12)
    fill(b.mark, "bar")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexture(MEDIA .. "nav_" .. page.key)
    b.icon:SetSize(18, 18)
    b.icon:SetPoint("LEFT", 10, 0)
    b.label = text(b, "optText", "label", page.title)
    b.label:SetPoint("LEFT", 36, 0)
    b.count = text(b, "optSmall", "section", "")
    b.count:SetPoint("RIGHT", -8, 0)
    b:SetScript("OnClick", function()
      Options.ShowPage(page.key)
    end)
    panel.nav[i] = b
  end
  local note = text(panel, "optSmall", "section", L.SET_NOTE)
  note:SetPoint("BOTTOMLEFT", 16, 14)
  note:SetWidth(NAV_W - 32)
  note:SetWordWrap(true)
end

-- Class defaults / all on / all off for the rows of the page's scope
-- (ns.SetAllRows, ns.ResetRows).
local function buildHead()
  panel.pageTitle = text(panel, "optTitle", "heading", "")
  panel.pageTitle:SetPoint("LEFT", panel, "TOPLEFT", NAV_W + PAD, -TITLE_H - HEAD_H / 2)
  panel.bulk = CreateFrame("Frame", nil, panel)
  panel.bulk:SetSize(286, 24)
  panel.bulk:SetPoint("RIGHT", panel, "TOPLEFT", NAV_W + PAD + CONTENT_W, -TITLE_H - HEAD_H / 2)
  local function bulkButton(label, width, onClick)
    return flatButton(panel.bulk, label, width, nil, function()
      onClick(pages[current].scope)
      Options.Sync()
    end)
  end
  -- The help depends on the page (layout sets it).
  local helps = {}
  local function help(b, label, warnTip, valueTip)
    helps[#helps + 1] = function(scope)
      addHelp(b, label, scope == "warnings" and warnTip or valueTip)
    end
  end
  function panel.bulk.SetScope(_, scope)
    for _, set in ipairs(helps) do
      set(scope)
    end
  end
  local off = bulkButton(L.OPT_ALL_OFF, 76, function(scope)
    ns.SetAllRows(false, scope)
  end)
  off:SetPoint("RIGHT", 0, 0)
  help(off, L.OPT_ALL_OFF, L.TIP_WARN_ALL_OFF, L.TIP_ALL_OFF)
  local on = bulkButton(L.OPT_ALL_ON, 76, function(scope)
    ns.SetAllRows(true, scope)
  end)
  on:SetPoint("RIGHT", off, "LEFT", -6, 0)
  help(on, L.OPT_ALL_ON, L.TIP_WARN_ALL_ON, L.TIP_ALL_ON)
  local defaults = bulkButton(L.OPT_DEFAULTS, 122, ns.ResetRows)
  defaults:SetPoint("RIGHT", on, "LEFT", -6, 0)
  help(defaults, L.OPT_DEFAULTS, L.TIP_WARN_DEFAULTS, L.TIP_DEFAULTS)
  panel.bulkButtons = { defaults = defaults, on = on, off = off }
end

local function buildScroll()
  local scroll = CreateFrame("ScrollFrame", nil, panel)
  panel.scroll = scroll
  scroll:SetPoint("TOPLEFT", NAV_W + PAD, -TITLE_H - HEAD_H)
  scroll:SetSize(CONTENT_W, HEIGHT - TITLE_H - HEAD_H - PAD)
  panel.content = CreateFrame("Frame", nil, scroll)
  panel.content:SetSize(CONTENT_W, 100)
  scroll:SetScrollChild(panel.content)
  local bar = CreateFrame("Slider", nil, panel)
  panel.bar = bar
  bar:SetOrientation("VERTICAL")
  bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 7, 0)
  bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 7, 0)
  bar:SetWidth(8)
  bar:SetMinMaxValues(0, 0)
  bar:SetValueStep(1)
  bar:EnableMouse(true)
  local track = bar:CreateTexture(nil, "BACKGROUND")
  track:SetPoint("TOP")
  track:SetPoint("BOTTOM")
  track:SetWidth(4)
  fill(track, "barTrack")
  local thumb = bar:CreateTexture(nil, "ARTWORK")
  thumb:SetSize(4, 60)
  thumb:SetColorTexture(C.dim[1], C.dim[2], C.dim[3], 0.9)
  bar:SetThumbTexture(thumb)
  bar:SetScript("OnValueChanged", function(_, v)
    scroll:SetVerticalScroll(v)
  end)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(_, delta)
    bar:SetValue((bar:GetValue() or 0) - delta * WHEEL_STEP) -- the slider keeps its limits
  end)
  panel.none = text(panel.content, "optText", "label", L.SET_NO_RESULT)
  panel.none:SetPoint("TOPLEFT", 0, -6)
  panel.none:SetWidth(CONTENT_W)
end

local function buildSide()
  local x = WIDTH - SIDE_W + 16
  panel.side = CreateFrame("Frame", nil, panel)
  panel.side:SetAllPoints()
  local head = text(panel.side, "optSmall", "section", L.SET_PREVIEW)
  head:SetPoint("LEFT", panel, "TOPLEFT", x, -TITLE_H - HEAD_H / 2)
  local show = flatButton(panel.side, L.OPT_OPEN, SIDE_W - 32, L.TIP_OPEN, function()
    Options.Close()
    ns.Show()
  end)
  show:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", x, PAD)
  panel.showButton = show
  panel.preview = CreateFrame("Frame", nil, panel.side)
  panel.preview:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -TITLE_H - HEAD_H)
  panel.preview:SetSize(SIDE_W - 32, HEIGHT - TITLE_H - HEAD_H - 2 * PAD - 24)
end

-- Where the player dragged the window, else the middle of the screen.
function Options.Place()
  if not panel then
    return
  end
  panel:ClearAllPoints()
  local p = ns.GetOptionsPosition()
  if p then
    panel:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  else
    panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
end

local function build()
  if panel then
    return
  end
  panel = CreateFrame("Frame", "IsiStatsOptionsFrame", UIParent)
  panel:Hide()
  panel:SetSize(WIDTH, HEIGHT)
  panel:SetFrameStrata("DIALOG") -- over Blizzard's settings (HIGH)
  panel:SetToplevel(true)
  panel:SetClampedToScreen(true)
  panel:SetMovable(true)
  panel:EnableMouse(true)
  Options.Place()
  local back = W.newBox(panel, "BACKGROUND", -7, W.RADIUS)
  local ring = W.newRing(panel, "BORDER", 1)
  paintBy(function()
    back:SetColor(C.bg, 0.97) -- text to read: never see-through like the stats window
    ring:SetColor(C.border)
  end)

  buildTitle()
  buildScroll()
  buildPages()
  buildStats()
  buildNav()
  buildHead()
  buildSide()
  line(panel, NAV_W)
  line(panel.side, WIDTH - SIDE_W)
  layout()

  -- Escape closes it, like the game's own windows.
  if type(UISpecialFrames) == "table" then
    table.insert(UISpecialFrames, "IsiStatsOptionsFrame")
  end
  panel:SetScript("OnShow", function()
    open, previewOn = true, not fullPage()
    ns.ApplyCombatVisibility() -- the stats window moves into the preview
    Options.Sync()
    layout()
    -- Text heights can still be 0 in the frame the window is first drawn.
    local timer = type(C_Timer) == "table" and C_Timer.After or nil
    ns.Util.call(timer, 0, layout)
    ns.Log.Add("options", "open", "page", current, "preview", ns.UI.GetFrame():IsShown() and true or false)
  end)
  panel:SetScript("OnHide", function()
    open = false
    ns.ApplyPosition() -- and back to its place, also when it is hidden
    ns.ApplyCombatVisibility()
  end)
end

-- For the tests: the window (built if it was not opened yet).
function Options.Panel()
  build()
  return panel
end

-- For the tests: the mouse-over title and text of a value row's switch.
function Options.Help(id)
  build()
  local cb = rowSwitch[id]
  return cb and cb.spec.label, cb and cb.spec.tip
end

-- For the tests: the pages in order (also by key) and the switch of a value row.
function Options.Pages()
  build()
  return pages, rowSwitch
end

Options.FirstSentence = firstSentence -- for the tests

-- key: the page to show (/isistats stats), else the one shown last.
function Options.Open(key)
  build()
  panel:Show()
  if pages[key] then
    Options.ShowPage(key)
  end
  panel:Raise()
end

function Options.Close()
  if panel then
    panel:Hide()
  end
end

-- The page under Options -> AddOns: one button that opens the window.
function Options.Register()
  if category then
    return
  end
  local page = CreateFrame("Frame")
  page.name = "isiStatsForever"
  page:Hide()
  local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(ns.Util.brandTitle())
  local intro = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
  intro:SetPoint("RIGHT", page, "RIGHT", -16, 0)
  intro:SetJustifyH("LEFT")
  intro:SetText(L.OPT_INTRO)
  local button = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
  button:SetSize(180, 26)
  button:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -14)
  button:SetText(L.SET_OPEN)
  button:SetScript("OnClick", function()
    Options.Open()
  end)
  -- Callbacks the settings frame may call on canvas pages.
  page.OnCommit = function() end
  page.OnRefresh = function() end
  page.OnDefault = function()
    ns.ResetRows()
    Options.Sync()
  end
  if type(Settings) == "table" and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(page, "isiStatsForever")
    Settings.RegisterAddOnCategory(category)
  elseif type(InterfaceOptions_AddCategory) == "function" then
    InterfaceOptions_AddCategory(page)
    category = page
  end
end
