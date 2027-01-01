local _, ns = ...
local L = ns.L
local C = ns.Colors
local W = ns.Widgets

-- The statistics page of the settings window (/isistats stats): key numbers, a
-- bar chart over the levels for one value at a time, and the details of the
-- level under the mouse or clicked last. Data: History.lua. It uses the whole
-- width, so the live preview rests while it is open (Options.lua).
local StatsPage = {}
ns.StatsPage = StatsPage

local GAP = 10
local PAD = 12
local TILE_H = 48
local CHART_H = 238
local PLOT_TOP = 46 -- under the buttons
local PLOT_BOTTOM = 26 -- room for the level numbers
local AXIS_W = 52
local BAR_GAP = 2
local BAR_MAX = 26
local TICKS = 4
local ROW_H = 17
local LABEL_EVERY = { 1, 2, 5, 10 }
local LABEL_ROOM = 20 -- px between two level numbers

local host, width
local metric = 1
local picked, hovered -- levels; the details show hovered, else picked, else the current one
local summary
local parts = {} -- tiles, buttons, lines, bars, table

local NAMES = {
  time = L.ST_TIME,
  rate = L.ST_RATE,
  kills = L.ST_KILLS,
  quests = L.ST_QUESTS,
  deaths = L.ST_DEATHS,
  earned = L.ST_EARNED,
  spent = L.ST_SPENT,
}

-- ---------------------------------------------------------------- numbers

-- 12345 -> "12.345" / "12,345"
local function grouped(v)
  local text = string.format("%d", math.floor(v + 0.5))
  local out, n = text
  repeat
    out, n = out:gsub("^(%d+)(%d%d%d)", "%1" .. L.ST_THOUSANDS .. "%2")
  until n == 0
  return out
end

local function format(kind, v, average)
  if not v then
    return "-"
  elseif kind == "time" then
    return ns.LevelTime.Format(v)
  elseif kind == "money" then
    return ns.Session.FormatMoney(math.floor(v + 0.5), true)
  elseif average and v < 10 then
    return (string.format("%.1f", v):gsub("%.", L.ST_DECIMAL))
  end
  return grouped(v)
end

local TIME_STEPS =
  { 60, 300, 600, 900, 1800, 3600, 5400, 7200, 10800, 14400, 21600, 43200, 86400, 172800, 432000, 864000 }

-- A round distance between two lines so that TICKS of them hold `max`.
local function niceStep(kind, max)
  if kind == "time" then
    for _, step in ipairs(TIME_STEPS) do
      if step * TICKS >= max then
        return step
      end
    end
  end
  local unit = 1
  if kind == "money" then
    unit = max >= 10000 * TICKS and 10000 or (max >= 100 * TICKS and 100 or 1)
  end
  local power = 1
  while true do
    for _, m in ipairs({ 1, 2, 3, 5 }) do
      if m * power * unit * TICKS >= max then
        return m * power * unit
      end
    end
    power = power * 10
  end
end
StatsPage.NiceStep = niceStep -- for the tests

local function axisText(kind, v)
  if v == 0 then
    return "0"
  elseif kind == "time" then
    if v % 86400 == 0 then
      return string.format(L.ST_AXIS_DAYS_FMT, v / 86400)
    elseif v >= 3600 then
      return v % 3600 == 0 and string.format("%dh", v / 3600)
        or string.format("%d:%02dh", math.floor(v / 3600), v % 3600 / 60)
    end
    return string.format("%dm", v / 60)
  elseif kind == "money" then
    if v >= 10000 then
      return grouped(v / 10000) .. "g"
    elseif v >= 100 then
      return string.format("%ds", v / 100)
    end
    return string.format("%dc", v)
  end
  return grouped(v)
end

-- ---------------------------------------------------------------- drawing

local function hint(frame)
  if type(GameTooltip) ~= "table" then
    return
  end
  local v = summary.levels[frame.level]
  GameTooltip:SetOwner(frame, "ANCHOR_TOP")
  GameTooltip:SetText(string.format(L.TI_LEVEL_FMT, frame.level), C.heading[1], C.heading[2], C.heading[3], 1, true)
  local m = ns.History.METRICS[metric]
  local value = v and m.get(v)
  local text = value and string.format("%s: %s", NAMES[m.key], format(m.kind, value)) or L.ST_NOT_KEPT
  GameTooltip:AddLine(text, C.label[1], C.label[2], C.label[3], true)
  GameTooltip:Show()
end

local drawDetails, drawChart

local function bar(i)
  local b = parts.bars[i]
  if b then
    return b
  end
  b = CreateFrame("Button", nil, parts.plot)
  b.fill = b:CreateTexture(nil, "ARTWORK")
  b.fill:SetPoint("BOTTOMLEFT")
  b.fill:SetPoint("BOTTOMRIGHT")
  b.back = b:CreateTexture(nil, "BACKGROUND")
  b.back:SetAllPoints()
  b.label = parts.text(b, "optSmall", "label", "")
  b.label:SetPoint("TOP", b, "BOTTOM", 0, -4)
  b:SetScript("OnEnter", function(self)
    hovered = self.level
    hint(self)
    drawDetails()
    drawChart()
  end)
  b:SetScript("OnLeave", function()
    hovered = nil
    if type(GameTooltip) == "table" then
      GameTooltip:Hide()
    end
    drawDetails()
    drawChart()
  end)
  b:SetScript("OnClick", function(self)
    picked = picked ~= self.level and self.level or nil
    drawDetails()
    drawChart()
  end)
  parts.bars[i] = b
  return b
end

local function shownLevel()
  return hovered or picked or summary.current
end

function drawChart()
  local m = ns.History.METRICS[metric]
  local n = #summary.levels
  local max = 0
  for _, v in ipairs(summary.levels) do
    max = math.max(max, v and m.get(v) or 0)
  end
  local plotW, plotH = width - 2 * PAD - AXIS_W, CHART_H - PLOT_TOP - PLOT_BOTTOM
  parts.empty:SetShown(max <= 0)
  local step = niceStep(m.kind, math.max(max, 1))
  for i = 0, TICKS do
    parts.ticks[i]:SetText(max > 0 and axisText(m.kind, step * i) or "")
  end
  local top = step * TICKS

  local slot = n > 0 and math.min(BAR_MAX + BAR_GAP, plotW / n) or 0
  local every = 10
  for _, e in ipairs(LABEL_EVERY) do
    if e * slot >= LABEL_ROOM then
      every = e
      break
    end
  end
  for i = 1, math.max(n, #parts.bars) do
    if i > n then
      parts.bars[i]:Hide()
    else
      local b, v = bar(i), summary.levels[i]
      b.level = i
      b:ClearAllPoints()
      b:SetPoint("BOTTOMLEFT", parts.plot, "BOTTOMLEFT", (i - 1) * slot, 0)
      b:SetSize(slot, plotH)
      b.fill:ClearAllPoints()
      b.fill:SetPoint("BOTTOMLEFT", 0, 0)
      b.fill:SetWidth(math.max(1, slot - BAR_GAP))
      local value = v and m.get(v)
      local lit = i == hovered or i == picked
      if value and value > 0 then
        b.fill:SetHeight(math.max(2, plotH * value / top))
        local c = lit and C.value or C.bar
        -- the running level is paler: it is not finished
        b.fill:SetColorTexture(c[1], c[2], c[3], (v.current and not lit) and 0.5 or 1)
      else
        b.fill:SetHeight(1)
        b.fill:SetColorTexture(C.dim[1], C.dim[2], C.dim[3], value and 0.8 or 0.25)
      end
      b.back:SetColorTexture(C.hover[1], C.hover[2], C.hover[3], lit and C.hover[4] or 0)
      b.label:SetText((i % every == 0 or (i == n and i % every > every / 2)) and tostring(i) or "")
      b:Show()
    end
  end

  local average = summary.average[m.key]
  local showAverage = max > 0 and average ~= nil and average <= top
  parts.average:SetShown(showAverage)
  parts.averageText:SetText(showAverage and string.format(L.ST_AVERAGE_FMT, format(m.kind, average, true)) or "")
  if showAverage then
    local y = plotH * average / top
    parts.average:ClearAllPoints()
    parts.average:SetPoint("BOTTOMLEFT", parts.plot, "BOTTOMLEFT", 0, y)
    parts.average:SetPoint("BOTTOMRIGHT", parts.plot, "BOTTOMRIGHT", 0, y)
  end
  for i, b in ipairs(parts.buttons) do
    b.mark:SetShown(i == metric)
    W.setColor(b.label, i == metric and "value" or "label")
  end
end

function drawDetails()
  local n = shownLevel()
  if not n then
    return
  end
  local v = ns.History.Level(n)
  parts.level:SetText(string.format(n == summary.current and L.ST_LEVEL_NOW_FMT or L.TI_LEVEL_FMT, n))
  for i, m in ipairs(ns.History.METRICS) do
    local row = parts.rows[i]
    row.value:SetText(format(m.kind, v and m.get(v)))
    row.average:SetText(format(m.kind, summary.average[m.key], true))
    row.total:SetText(m.noTotal and "-" or format(m.kind, summary.total[m.key]))
  end
  local notes = {}
  if v and v.reached and type(date) == "function" then
    notes[#notes + 1] = string.format(L.ST_REACHED_FMT, date(L.ST_DATE, v.reached))
  end
  local split = v and v.killXP + v.questXP or 0
  if split > 0 then
    notes[#notes + 1] =
      string.format(L.ST_SPLIT_FMT, math.floor(100 * v.killXP / split + 0.5), math.floor(100 * v.questXP / split + 0.5))
  end
  if not v then
    notes[#notes + 1] = L.ST_NOT_KEPT
  elseif not v.counted then
    notes[#notes + 1] = L.ST_TIME_ONLY
  elseif not v.whole then
    notes[#notes + 1] = L.ST_PARTIAL
  end
  parts.note:SetText(table.concat(notes, "\n\n"))
end

local function drawTiles()
  local s = summary
  local function extreme(v)
    return v and string.format(L.ST_EXTREME_FMT, v.level, ns.LevelTime.Format(v.seconds)) or "-"
  end
  local values = {
    format("time", s.played),
    format("time", s.average.time),
    extreme(s.fastest),
    extreme(s.slowest),
  }
  for i, tile in ipairs(parts.tiles) do
    tile.value:SetText(values[i])
  end
  parts.missing:SetText(s.missing and string.format(L.ST_MISSING_FMT, ns.LevelTime.Format(s.missing)) or "")
end

-- Reads the numbers again and draws them; nothing while the page is hidden.
function StatsPage.Refresh()
  if not host or not host:IsShown() then
    return
  end
  summary = ns.History.Summary()
  drawTiles()
  drawChart()
  drawDetails()
end

function StatsPage.SetMetric(i)
  metric = ns.History.METRICS[i] and i or 1
  StatsPage.Refresh()
end

-- For the tests: the numbers on screen and its pieces.
function StatsPage.State()
  return summary, parts
end

-- ---------------------------------------------------------------- building

-- pieces: the building blocks of the settings window (Options.lua), which also
-- repaints them when the skin or the font changes.
function StatsPage.Build(frame, w, pieces)
  host, width = frame, w
  local text, fill, paintBy = pieces.text, pieces.fill, pieces.paintBy
  parts.text = text
  local function card(y, height)
    local f = CreateFrame("Frame", nil, host)
    f:SetPoint("TOPLEFT", 0, -y)
    f:SetSize(width, height)
    pieces.cardLook(f)
    return f
  end

  parts.tiles = {}
  local tileW = (width - 3 * GAP) / 4
  for i, name in ipairs({ L.ST_PLAYED, L.ST_PER_LEVEL, L.ST_FASTEST, L.ST_SLOWEST }) do
    local tile = card(0, TILE_H)
    tile:SetWidth(tileW)
    tile:ClearAllPoints()
    tile:SetPoint("TOPLEFT", (i - 1) * (tileW + GAP), 0)
    text(tile, "optSmall", "section", name):SetPoint("TOPLEFT", PAD, -7)
    tile.value = text(tile, "optTitle", "value", "-")
    tile.value:SetPoint("BOTTOMLEFT", PAD, 6)
    parts.tiles[i] = tile
  end

  local chart = card(TILE_H + GAP, CHART_H)
  parts.buttons = {}
  local buttonW = (width - 2 * PAD - 6 * (#ns.History.METRICS - 1)) / #ns.History.METRICS
  for i, m in ipairs(ns.History.METRICS) do
    local b = CreateFrame("Button", nil, chart)
    b:SetSize(buttonW, 22)
    b:SetPoint("TOPLEFT", PAD + (i - 1) * (buttonW + 6), -10)
    pieces.hover(b)
    b.label = text(b, "optSmall", "label", NAMES[m.key])
    b.label:SetPoint("CENTER", 0, 0)
    local under = b:CreateTexture(nil, "ARTWORK")
    under:SetPoint("BOTTOMLEFT")
    under:SetPoint("BOTTOMRIGHT")
    under:SetHeight(2)
    fill(under, "bar")
    b.mark = under
    b:SetScript("OnClick", function()
      StatsPage.SetMetric(i)
    end)
    parts.buttons[i] = b
  end
  local plot = CreateFrame("Frame", nil, chart)
  parts.plot = plot
  plot:SetPoint("TOPLEFT", PAD + AXIS_W, -PLOT_TOP)
  plot:SetPoint("BOTTOMRIGHT", -PAD, PLOT_BOTTOM)
  parts.ticks = {}
  local plotH = CHART_H - PLOT_TOP - PLOT_BOTTOM
  for i = 0, TICKS do
    local line = plot:CreateTexture(nil, "BACKGROUND")
    line:SetPoint("BOTTOMLEFT", 0, i * plotH / TICKS)
    line:SetPoint("BOTTOMRIGHT", 0, i * plotH / TICKS)
    line:SetHeight(1)
    paintBy(function()
      line:SetColorTexture(C.label[1], C.label[2], C.label[3], i == 0 and 0.45 or 0.12)
    end)
    parts.ticks[i] = text(chart, "optSmall", "label", "")
    parts.ticks[i]:SetPoint("RIGHT", plot, "BOTTOMLEFT", -8, i * plotH / TICKS)
  end
  -- Above the bars: the average as a line with its value at the top right.
  local over = CreateFrame("Frame", nil, plot)
  over:SetAllPoints()
  over:SetFrameLevel(plot:GetFrameLevel() + 5)
  over:EnableMouse(false)
  parts.average = over:CreateTexture(nil, "OVERLAY")
  parts.average:SetHeight(1)
  fill(parts.average, "warn")
  parts.averageText = text(over, "optSmall", "warn", "")
  parts.averageText:SetPoint("BOTTOMRIGHT", plot, "TOPRIGHT", 0, 1)
  parts.empty = text(over, "optText", "label", L.ST_EMPTY)
  parts.empty:SetPoint("CENTER", 0, 0)
  parts.bars = {}

  local y = TILE_H + CHART_H + 2 * GAP
  local details = card(y, pieces.height - y)
  parts.level = text(details, "optText", "heading", "")
  parts.level:SetPoint("TOPLEFT", PAD, -9)
  local right = { value = 250, average = 360, total = 480 }
  for key, name in pairs({ value = L.ST_COL_LEVEL, average = L.ST_COL_AVERAGE, total = L.ST_COL_TOTAL }) do
    text(details, "optSmall", "section", name):SetPoint("TOPRIGHT", details, "TOPLEFT", right[key], -11)
  end
  parts.rows = {}
  for i, m in ipairs(ns.History.METRICS) do
    local row = {}
    local top = -30 - (i - 1) * ROW_H
    text(details, "optSmall", "label", NAMES[m.key]):SetPoint("TOPLEFT", PAD, top)
    for key, x in pairs(right) do
      row[key] = text(details, "optSmall", key == "value" and "value" or "label", "")
      row[key]:SetPoint("TOPRIGHT", details, "TOPLEFT", x, top)
    end
    parts.rows[i] = row
  end
  local noteX = right.total + 24
  parts.note = text(details, "optSmall", "label", "")
  parts.note:SetPoint("TOPLEFT", noteX, -11)
  parts.note:SetWidth(width - noteX - PAD)
  parts.note:SetWordWrap(true)
  parts.missing = text(details, "optSmall", "section", "")
  parts.missing:SetPoint("BOTTOMLEFT", noteX, 9)
  parts.missing:SetWidth(width - noteX - PAD)
  parts.missing:SetWordWrap(true)
  host:SetScript("OnShow", StatsPage.Refresh)
end
