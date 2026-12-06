local _, ns = ...
local L = ns.L
local U = ns.Util
local call, num, str, isSecret = U.call, U.num, U.str, U.isSecret

-- Flight times, measured by this game install: taking a flight at a flight
-- master notes where from and where to (the game's flight point IDs), the
-- flight starts when the character is on the taxi and ends when it is off it
-- again. UnitOnTaxi turns true only a moment after PLAYER_CONTROL_LOST, so
-- take-off and landing are polled (POLL) besides the events. Only whole
-- flights are kept: an early landing, a summon, a battleground or dungeon
-- finder port, a loading screen or a /reload on the way drops the measurement. Saved account-wide per faction in
-- IsiStatsDB.flights[faction][fromID][toID] = seconds (the last flight counts),
-- the names in IsiStatsDB.flightNames[nodeID]. A route never flown here takes
-- the time shipped in FlightSeeds.lua (measured the same way in game, user
-- decision 2026-11-28); an own measurement always wins.
--
-- A route never flown as a whole but made of hops whose times are all saved
-- gets an estimate: the sum of those saved times (user decision 2026-11-27),
-- always marked with "~" and never saved as a measured time.
--
-- Shown: the time in the flight map tooltip of every flight point, and while on
-- the taxi a bar (UI.lua): filling for a known or estimated time, counting up
-- for an unknown one (own setting).
local Flights = {}
ns.Flights = Flights

local START_WINDOW = 10 -- s: the taxi has to start this soon after the click
local LANDING_LEAD = 5 -- s: "Landing" this long before the known arrival
local MIN_SECONDS = 5 -- shorter: not a real flight
local POLL = 0.2 -- s between UnitOnTaxi checks while waiting or flying
local SAME_CLICK = 1 -- s: the click hook and the TakeTaxiNode hook report one click

local db
local pending -- { from, to, at, estimate } from the click
local flight -- { from, to, start, estimate } while on the taxi
local opened -- { bySlot, current } of the open flight map (read when it opens)
local hookedButtons = setmetatable({}, { __mode = "k" })
local watcher -- frame polling UnitOnTaxi while a flight is pending or running
local landingRun = 0

Flights.EVENTS = {
  TAXIMAP_OPENED = true,
  PLAYER_CONTROL_LOST = true,
  PLAYER_CONTROL_GAINED = true,
  PLAYER_LEAVING_WORLD = true,
  LFG_PROPOSAL_SUCCEEDED = true,
}

local function onTaxi()
  local v = call(UnitOnTaxi, "player")
  return not isSecret(v) and v == true
end

local function faction()
  return str(call(UnitFactionGroup, "player"))
end

-- The flight map's nodes by slot: { id, name }, and the one the character is at.
local function nodesBySlot()
  local mapID = num(call(GetTaxiMapID))
  local api = type(C_TaxiMap) == "table" and C_TaxiMap or {}
  local list = mapID and call(api.GetAllTaxiNodes, mapID)
  local bySlot, current = {}, nil
  if type(list) ~= "table" or isSecret(list) then
    return bySlot, current
  end
  local state = type(Enum) == "table" and Enum.FlightPathState or {}
  for _, info in ipairs(list) do
    local id, slot = type(info) == "table" and num(info.nodeID), type(info) == "table" and num(info.slotIndex)
    if id and slot then
      local node = { id = id, name = str(info.name) }
      bySlot[slot] = node
      if state.Current ~= nil and info.state == state.Current then
        current = node
      end
    end
  end
  return bySlot, current
end

local function mapNodes()
  local bySlot, current = nodesBySlot()
  if not current and opened then
    return opened.bySlot, opened.current -- the map may be closed already
  end
  return bySlot, current
end

local function remember(node)
  if node and node.name then
    db.flightNames[node.id] = node.name
  end
end

function Flights.Name(id)
  return db and db.flightNames[id] or ("#" .. tostring(id))
end

local function lookup(byFaction, side, fromID, toID)
  local list = type(byFaction) == "table" and byFaction[side]
  return list and list[fromID] and list[fromID][toID] or nil
end

-- Seconds for a route: measured here, else shipped (FlightSeeds.lua).
function Flights.Get(fromID, toID)
  local side = faction() or ""
  return lookup(db and db.flights, side, fromID, toID) or lookup(ns.FlightSeeds, side, fromID, toID)
end

local function clock(seconds)
  seconds = math.floor(seconds + 0.5)
  return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end
Flights.Clock = clock

-- Estimate for the route to `slot` from its hops (the game's own route): the
-- shortest chain of saved times from start to destination along the hops.
-- nil when the game has no hops for it or a part has no saved time.
function Flights.Estimate(slot, bySlot, current)
  local hops = num(call(GetNumRoutes, slot))
  local target = bySlot[slot]
  if not (hops and hops >= 2 and current and target) then
    return nil
  end
  local chain = { current.id }
  for hop = 2, hops do
    local hopSlot = num(call(TaxiGetNodeSlot, slot, hop, true))
    local node = hopSlot and bySlot[hopSlot]
    if not node then
      return nil
    end
    chain[#chain + 1] = node.id
  end
  chain[#chain + 1] = target.id
  local best = { [1] = 0 }
  for j = 2, #chain do
    for i = 1, j - 1 do
      local t = best[i] and Flights.Get(chain[i], chain[j])
      if t and (not best[j] or best[i] + t < best[j]) then
        best[j] = best[i] + t
      end
    end
  end
  return best[#chain]
end

-- Known time or estimate for a flight point of the open map.
local function timeFor(slot)
  local bySlot, current = mapNodes()
  local target = bySlot[slot]
  if not (current and target) or current.id == target.id then
    return nil
  end
  local known = Flights.Get(current.id, target.id)
  if known then
    return known, false
  end
  local estimate = Flights.Estimate(slot, bySlot, current)
  if estimate then
    return estimate, true
  end
  return nil, nil
end

-- ---------------------------------------------------------------- flight map tooltip

local function addTooltipLine(slot)
  if not (db and db.flightTimes) or type(GameTooltip) ~= "table" or not slot then
    return
  end
  local seconds, estimated = timeFor(slot)
  if estimated == nil and seconds == nil then
    local bySlot, current = mapNodes()
    if not (current and bySlot[slot]) or current.id == bySlot[slot].id then
      return -- the point the character is at, or not a flight point of this map
    end
    local c = ns.Colors.label
    GameTooltip:AddLine(L.FLIGHT_TIP_UNKNOWN, c[1], c[2], c[3])
  elseif estimated then
    local c = ns.Colors.value
    GameTooltip:AddLine(string.format(L.FLIGHT_TIP_ESTIMATE_FMT, clock(seconds)), c[1], c[2], c[3])
  else
    local c = ns.Colors.value
    GameTooltip:AddLine(string.format(L.FLIGHT_TIP_FMT, clock(seconds)), c[1], c[2], c[3])
  end
  GameTooltip:Show()
end

-- Classic taxi frame: TaxiButton<slot>.
local function onTaxiButtonEnter(button)
  addTooltipLine(num(call(button.GetID, button)))
end

-- Flight map pins carry their node data.
local function onPinEnter(pin)
  local data = type(pin.taxiNodeData) == "table" and pin.taxiNodeData or nil
  addTooltipLine(data and num(data.slotIndex))
end

-- The clicks themselves, in case another addon replaces the TakeTaxiNode
-- global after this hook was placed.
local function onTaxiButtonClick(button)
  Flights.OnTakeTaxi(num(call(button.GetID, button)))
end

local function onPinClick(pin, mouse)
  local data = type(pin.taxiNodeData) == "table" and pin.taxiNodeData or nil
  if mouse == "LeftButton" and data and not pin.isMapLayerTransition then
    Flights.OnTakeTaxi(num(data.slotIndex))
  end
end

local function hookButton(button, enter, click)
  if type(button) == "table" and not hookedButtons[button] and button.HookScript then
    hookedButtons[button] = true
    button:HookScript("OnEnter", enter)
    button:HookScript("OnClick", click)
  end
end

function Flights.HookMap()
  for slot in pairs(opened and opened.bySlot or {}) do
    hookButton(_G["TaxiButton" .. slot], onTaxiButtonEnter, onTaxiButtonClick)
  end
  local map = _G.FlightMapFrame
  local pool = type(map) == "table" and type(map.pinPools) == "table" and map.pinPools.FlightMap_FlightPointPinTemplate
  if type(pool) == "table" and pool.EnumerateActive then
    for pin in pool:EnumerateActive() do
      hookButton(pin, onPinEnter, onPinClick)
    end
  end
end

-- ---------------------------------------------------------------- flights

-- After TakeTaxiNode(slot): the click on a flight point.
function Flights.OnTakeTaxi(slot)
  slot = num(slot)
  if not (db and db.flightTimes and slot) then
    return
  end
  local bySlot, current = mapNodes()
  local target = bySlot[slot]
  if not (current and target) or current.id == target.id then
    pending = nil
    return
  end
  if pending and pending.to == target.id and GetTime() - pending.at <= SAME_CLICK then
    return -- the same click, reported by both hooks
  end
  remember(current)
  remember(target)
  pending = { from = current.id, to = target.id, at = GetTime() }
  local known = Flights.Get(current.id, target.id)
  if known then
    ns.Print(string.format(L.FLIGHT_KNOWN_FMT, Flights.Name(target.id), clock(known)))
  else
    pending.estimate = Flights.Estimate(slot, bySlot, current)
  end
  Flights.Watch()
end

-- "Landing" in the middle shortly before a known or estimated arrival.
local function scheduleLanding(total)
  landingRun = landingRun + 1
  local run = landingRun
  if not (total and total > LANDING_LEAD * 2) or type(C_Timer) ~= "table" or not C_Timer.After then
    return
  end
  C_Timer.After(total - LANDING_LEAD, function()
    if run == landingRun and flight and db.flightLanding then
      ns.UI.ShowCombatBanner(L.FLIGHT_LANDING, "accent")
    end
  end)
end

local function showBar()
  if not (flight and db.flightBar) then
    ns.UI.HideFlightBar()
    return
  end
  -- in the bar only the destination without its zone ("Name, Zone"), the whole route in the tooltip
  local to = Flights.Name(flight.to)
  local name = string.format(L.FLIGHT_BAR_DEST_FMT, to:match("^(.-),") or to)
  local route = string.format(L.FLIGHT_ROUTE_FMT, Flights.Name(flight.from), to)
  local known = Flights.Get(flight.from, flight.to)
  if known then
    ns.UI.ShowFlightBar(name, known, flight.start, "known", route)
  elseif flight.estimate then
    ns.UI.ShowFlightBar(name, flight.estimate, flight.start, "estimate", route)
  elseif db.flightBarUnknown then
    ns.UI.ShowFlightBar(name, nil, flight.start, "unknown", route)
  else
    ns.UI.HideFlightBar()
  end
end

-- On the taxi now: the flight starts.
local function takeOff()
  flight = { from = pending.from, to = pending.to, start = GetTime(), estimate = pending.estimate }
  pending = nil
  showBar()
  scheduleLanding(Flights.Get(flight.from, flight.to) or flight.estimate)
end

-- Off the taxi again: the flight is over, its time saved.
local function land()
  local done = flight
  flight = nil
  landingRun = landingRun + 1
  ns.UI.HideFlightBar()
  local seconds = math.floor(GetTime() - done.start + 0.5)
  local side = faction()
  if not (db and db.flightTimes and side) or seconds < MIN_SECONDS then
    return
  end
  db.flights[side] = db.flights[side] or {}
  local list = db.flights[side]
  list[done.from] = list[done.from] or {}
  list[done.from][done.to] = seconds
  local stats = db.flightStats
  stats.count, stats.seconds = (stats.count or 0) + 1, (stats.seconds or 0) + seconds
  ns.Print(string.format(L.FLIGHT_SAVED_FMT, Flights.Name(done.from), Flights.Name(done.to), clock(seconds)))
end

-- One check: waiting for the take-off or for the landing.
function Flights.Poll()
  if flight then
    if not onTaxi() then
      land()
    end
  elseif pending then
    if onTaxi() then
      takeOff()
    elseif GetTime() - pending.at > START_WINDOW then
      pending = nil -- clicked, but never took off
    end
  end
  if watcher and not (flight or pending) then
    watcher:Hide()
  end
end

function Flights.Watch()
  if not watcher and type(CreateFrame) == "function" then
    watcher = CreateFrame("Frame")
    local wait = 0
    watcher:SetScript("OnUpdate", function(_, elapsed)
      wait = wait + (num(elapsed) or 0)
      if wait >= POLL then
        wait = 0
        Flights.Poll()
      end
    end)
  end
  if watcher then
    watcher:Show()
  end
end

function Flights.OnEvent(event)
  if event == "TAXIMAP_OPENED" then
    local bySlot, current = nodesBySlot()
    opened = { bySlot = bySlot, current = current }
    -- the flight points known here, for "never flown" in /isistats flights
    if current and db then
      local targets = {}
      remember(current)
      for _, node in pairs(bySlot) do
        if node.id ~= current.id then
          remember(node)
          targets[#targets + 1] = node.id
        end
      end
      db.lastFlightMaster = { faction = faction(), from = current.id, targets = targets }
    end
    -- pins are placed after the event
    if type(C_Timer) == "table" and C_Timer.After then
      C_Timer.After(0, Flights.HookMap)
    end
    Flights.HookMap()
  elseif event == "PLAYER_CONTROL_LOST" or event == "PLAYER_CONTROL_GAINED" then
    Flights.Poll()
  elseif event == "PLAYER_LEAVING_WORLD" or event == "LFG_PROPOSAL_SUCCEEDED" then
    Flights.Abort()
  end
end

-- An early landing, a summon or a port: not the whole route.
function Flights.Abort()
  pending, flight = nil, nil
  landingRun = landingRun + 1
  ns.UI.HideFlightBar()
end

function Flights.Count()
  local n = 0
  for _, list in pairs(db and db.flights or {}) do
    for _, targets in pairs(list) do
      for _ in pairs(targets) do
        n = n + 1
      end
    end
  end
  return n
end

-- /isistats flights: the saved times of this faction, by start.
function Flights.Print(out)
  local side = faction()
  local list = side and db.flights[side]
  local lines = {}
  for fromID, targets in pairs(list or {}) do
    for toID, seconds in pairs(targets) do
      lines[#lines + 1] = string.format("%s -> %s: %s", Flights.Name(fromID), Flights.Name(toID), clock(seconds))
    end
  end
  table.sort(lines)
  if #lines == 0 then
    out(L.FLIGHT_NONE)
  else
    out(#lines == 1 and L.FLIGHT_LIST_ONE or string.format(L.FLIGHT_LIST_FMT, #lines))
    for _, line in ipairs(lines) do
      out(line)
    end
  end
  local stats = db.flightStats
  if stats and (stats.count or 0) > 0 then
    local total = ns.LevelTime.Format(stats.seconds or 0)
    out(
      stats.count == 1 and string.format(L.FLIGHT_STATS_ONE_FMT, total)
        or string.format(L.FLIGHT_STATS_FMT, stats.count, total)
    )
  end
  -- routes from the last flight master that were never flown
  local master = db.lastFlightMaster
  if type(master) == "table" and master.faction == side and type(master.targets) == "table" then
    local never = {}
    for _, toID in ipairs(master.targets) do
      if not Flights.Get(master.from, toID) then
        never[#never + 1] = Flights.Name(toID)
      end
    end
    table.sort(never)
    if #never > 0 then
      out(string.format(L.FLIGHT_NEVER_FMT, Flights.Name(master.from), #never, table.concat(never, ", ")))
    end
  end
end

function Flights.Clear()
  db.flights, db.flightNames, db.lastFlightMaster, db.flightStats = {}, {}, nil, {}
end

function Flights.Init(saved)
  db = saved
  db.flights = type(db.flights) == "table" and db.flights or {}
  db.flightNames = type(db.flightNames) == "table" and db.flightNames or {}
  db.flightStats = type(db.flightStats) == "table" and db.flightStats or {}
  if Flights.hooked then
    return -- a settings reset hands over the new table only
  end
  Flights.hooked = true
  if type(hooksecurefunc) == "function" then
    if type(TakeTaxiNode) == "function" then
      hooksecurefunc("TakeTaxiNode", Flights.OnTakeTaxi)
    end
    if type(TaxiRequestEarlyLanding) == "function" then
      hooksecurefunc("TaxiRequestEarlyLanding", Flights.Abort)
    end
    if type(C_SummonInfo) == "table" and type(C_SummonInfo.ConfirmSummon) == "function" then
      hooksecurefunc(C_SummonInfo, "ConfirmSummon", Flights.Abort)
    end
    if type(AcceptBattlefieldPort) == "function" then
      hooksecurefunc("AcceptBattlefieldPort", function(_, accept)
        if accept then
          Flights.Abort()
        end
      end)
    end
  end
  -- a /reload on the way: no start time, so no measurement
  pending, flight = nil, nil
end

function Flights.SetEnabled(value)
  db.flightTimes = value and true or false
  if not db.flightTimes then
    Flights.Abort()
  end
end

function Flights.SetBar(value)
  db.flightBar = value and true or false
  showBar()
end

function Flights.SetBarUnknown(value)
  db.flightBarUnknown = value and true or false
  showBar()
end
