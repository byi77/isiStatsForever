local _, ns = ...
local L = ns.L
local C = ns.Colors
local W = ns.Widgets
local UI = ns.UI
local rgba, setColor, circle, addHints, WHITE = W.rgba, W.setColor, W.circle, W.addHints, W.WHITE

-- The bar shown while on a flight (Flights.lua drives it). Adds to ns.UI.

-- ---------------------------------------------------------------- flight bar

-- While on a flight (Flights.lua): a bar with start -> destination on the left.
-- mode "known": fills as the flight goes on, the time still to go on the
-- right; "estimate": the same with "~" before the time; "unknown": full and
-- dimmed, the time since take-off counting up ("+"). Shift + left drag moves it
-- (saved in IsiStatsDB.flightBarPos), Ctrl + click closes it for this flight.
-- Stops on the way (user request 2026-12-08): a waypoint where a stop's time
-- falls, the stops with their times in the tooltip. A waypoint is a round node
-- sitting on the bar's bottom edge, like a stop on a route map: a dark ring cut
-- out of the bar, inside a light hollow dot while the stop is ahead, filled in
-- the bar's blue once it is reached (user 2026-12-08: a line through the bar,
-- and short notches, were no design).
local FBAR_W, FBAR_H = 320, 20
local FBAR_NODE = { outer = 11, inner = 7, core = 3 }
local FBAR_Y = -200
local flightBar

local function mmss(seconds)
  seconds = math.max(0, math.floor(seconds + 0.5))
  return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

-- Every frame while flying: the fill moves smoothly, the time text is only
-- built again when the shown second changes.
local function setBarTime(self, prefix, seconds)
  local whole = math.max(0, math.floor(seconds + 0.5))
  if self.shownSecond ~= whole or self.shownPrefix ~= prefix then
    self.shownSecond, self.shownPrefix = whole, prefix
    self.time:SetText(prefix .. mmss(whole))
  end
end

-- A waypoint's look only when its state changes.
local function paintTick(tick, passed)
  if tick.passed == passed then
    return
  end
  tick.passed = passed
  tick.ring.box:SetColor(C.bg, 1)
  if passed then
    tick.dot.box:SetColor(C.bar, 1)
    tick.core:Hide()
  else
    tick.dot.box:SetColor(C.value, 0.9)
    tick.core.box:SetColor(C.bg, 1)
    tick.core:Show()
  end
end

local function flightBarUpdate(self)
  local passed = math.max(0, GetTime() - self.start)
  if self.mode == "unknown" then
    self.fill:SetWidth(FBAR_W - 2)
    setBarTime(self, "+", passed)
    self.share = 1
    return
  end
  local share = math.min(1, passed / self.total)
  self.fill:SetWidth(math.max(1, (FBAR_W - 2) * share))
  setBarTime(self, self.mode == "estimate" and "~" or "", self.total - passed)
  self.share = share
  for i = 1, self.tickCount or 0 do
    local tick = self.ticks[i]
    paintTick(tick, share >= tick.share)
  end
end

local function createFlightBar()
  local f = CreateFrame("Frame", nil, UIParent)
  f:SetSize(FBAR_W, FBAR_H)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  local edge = f:CreateTexture(nil, "BACKGROUND", nil, 0)
  edge:SetTexture(WHITE)
  edge:SetPoint("TOPLEFT", -1, 1)
  edge:SetPoint("BOTTOMRIGHT", 1, -1)
  edge:SetVertexColor(rgba(C.border, 1))
  local bg = f:CreateTexture(nil, "BACKGROUND", nil, 1)
  bg:SetTexture(WHITE)
  bg:SetAllPoints()
  bg:SetVertexColor(rgba(C.bg, 1))
  local track = f:CreateTexture(nil, "ARTWORK", nil, 0)
  track:SetTexture(WHITE)
  track:SetPoint("TOPLEFT", 1, -1)
  track:SetPoint("BOTTOMRIGHT", -1, 1)
  track:SetVertexColor(rgba(C.barTrack, 1))
  f.fill = f:CreateTexture(nil, "ARTWORK", nil, 1)
  f.fill:SetTexture(WHITE)
  f.fill:SetPoint("TOPLEFT", 1, -1)
  f.fill:SetPoint("BOTTOMLEFT", 1, 1)
  f.fill:SetWidth(1)
  f.fill:SetVertexColor(rgba(C.bar, 1))
  f.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.label:SetPoint("LEFT", 8, 0)
  f.label:SetPoint("RIGHT", -52, 0)
  f.label:SetJustifyH("LEFT")
  f.label:SetWordWrap(false)
  setColor(f.label, "value")
  f.time = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.time:SetPoint("RIGHT", -8, 0)
  setColor(f.time, "value")
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() then
      self:StartMoving()
    end
  end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relativePoint, x, y = self:GetPoint()
    if point then
      IsiStatsDB.flightBarPos = { point, relativePoint, x, y }
    end
  end)
  f:SetScript("OnMouseUp", function(self, button)
    if button == "LeftButton" and IsControlKeyDown() then
      self:Hide()
    end
  end)
  f:SetScript("OnEnter", function(self)
    if type(GameTooltip) == "table" then
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(self.route or "isiStatsForever", C.heading[1], C.heading[2], C.heading[3], 1, true)
      for _, stop in ipairs(self.stops or {}) do
        local line = stop.at and string.format(L.FLIGHT_STOP_FMT, stop.name, mmss(stop.at))
          or string.format(L.FLIGHT_STOP_NOTIME_FMT, stop.name)
        GameTooltip:AddLine(line, C.label[1], C.label[2], C.label[3])
      end
      addHints(GameTooltip, L.FLIGHT_BAR_TIP)
      GameTooltip:Show()
    end
  end)
  f:SetScript("OnLeave", function()
    if type(GameTooltip) == "table" then
      GameTooltip:Hide()
    end
  end)
  f:SetScript("OnUpdate", flightBarUpdate)
  f.ticks = {}
  f:Hide()
  return f
end

-- One mark per stop whose time falls inside the bar's total.
local function placeTicks(bar, stops, total, mode)
  local used = 0
  if mode ~= "unknown" and type(total) == "number" and total > 0 then
    for _, stop in ipairs(stops or {}) do
      if type(stop.at) == "number" and stop.at > 0 and stop.at < total then
        used = used + 1
        local tick = bar.ticks[used]
        if not tick then
          tick = { ring = circle(bar, FBAR_NODE.outer) }
          tick.dot = circle(tick.ring, FBAR_NODE.inner)
          tick.dot:SetPoint("CENTER", tick.ring, "CENTER", 0, 0)
          tick.core = circle(tick.dot, FBAR_NODE.core)
          tick.core:SetPoint("CENTER", tick.dot, "CENTER", 0, 0)
          bar.ticks[used] = tick
        end
        tick.share = stop.at / total
        local x = math.floor(1 + (FBAR_W - 2) * tick.share + 0.5)
        tick.ring:ClearAllPoints()
        tick.ring:SetPoint("CENTER", bar, "BOTTOMLEFT", x, 0)
        tick.passed = nil
        paintTick(tick, false)
        tick.ring:Show()
      end
    end
  end
  for i = used + 1, #bar.ticks do
    bar.ticks[i].ring:Hide()
  end
  bar.tickCount = used
end

-- mode: "known" | "estimate" (total = seconds) | "unknown" (total nil).
-- destination: the text in the bar (a smaller font when it does not fit);
-- route: the whole route for the tooltip; stops: { name, at = seconds or nil }.
function UI.ShowFlightBar(destination, total, start, mode, route, stops)
  mode = mode or "known"
  if mode ~= "unknown" and (type(total) ~= "number" or total <= 0) then
    return
  end
  flightBar = flightBar or createFlightBar()
  flightBar:ClearAllPoints()
  local pos = IsiStatsDB and IsiStatsDB.flightBarPos
  if type(pos) == "table" and pos[1] then
    flightBar:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else
    flightBar:SetPoint("CENTER", UIParent, "CENTER", 0, FBAR_Y)
  end
  local label = flightBar.label
  label:SetFontObject("GameFontHighlight")
  label:SetText(destination or "")
  if label:IsTruncated() then
    label:SetFontObject("GameFontHighlightSmall")
  end
  setColor(label, "value")
  flightBar.text, flightBar.route, flightBar.stops = destination, route, stops
  flightBar.total, flightBar.start, flightBar.mode = total, start or GetTime(), mode
  flightBar.shownSecond = nil -- a new flight: its first time text in any case
  flightBar.fill:SetVertexColor(rgba(mode == "unknown" and C.dim or C.bar, mode == "unknown" and 0.5 or 1))
  placeTicks(flightBar, stops, total, mode)
  flightBarUpdate(flightBar)
  flightBar:Show()
end

function UI.HideFlightBar()
  if flightBar then
    flightBar:Hide()
  end
end

-- Shown or not, how full (0..1), the frame and the mode (for the load test).
function UI.GetFlightBar()
  return flightBar and flightBar:IsShown() or false,
    flightBar and flightBar.share,
    flightBar,
    flightBar and flightBar.mode
end
