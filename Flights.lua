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
-- finder port or a loading screen on the way drops the measurement (a /reload
-- does not, see below). Saved account-wide per faction in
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
-- for an unknown one (own setting), with a mark for every stop on the way
-- (user request 2026-12-08).
--
-- Frequent Flier (user request 2026-12-08): the Forever perk 1225490 makes
-- flights 20 % faster (SpellEffect aura 388 MOD_TAXI_FLIGHT_SPEED, base 20;
-- 1.60.1.71309). Times flown with it go to IsiStatsDB.flightsPerk, the others
-- stay in IsiStatsDB.flights; a route takes the time of the character's own
-- state first. A time of the other state only is converted by the 20 % and
-- marked "~" (whether take-off and landing speed up too is not in the data).
-- The shipped times count as flown without the perk (assumption, not checked).
--
-- A /reload on the way (user request 2026-12-08): PLAYER_LEAVING_WORLD keeps the
-- running flight in IsiStatsDB.activeFlight; GetTime() runs on across a
-- reload, so PLAYER_ENTERING_WORLD takes it up again while still on the taxi
-- and the measurement stays whole.
local Flights = {}
ns.Flights = Flights

local START_WINDOW = 10 -- s: the taxi has to start this soon after the click
local LANDING_LEAD = 5 -- s: "Landing" this long before the known arrival
local MIN_SECONDS = 5 -- shorter: not a real flight
local POLL = 0.2 -- s between UnitOnTaxi checks while waiting or flying
local SAME_CLICK = 1 -- s: the click hook and the TakeTaxiNode hook report one click
local PERK = 1225490 -- Frequent Flier
local PERK_SPEED = 1.2 -- flights with the perk: 20 % faster
local RESUME_MAX = 3600 -- s: an older kept flight is not taken up again
local RESUME_RETRY = 1 -- s: the taxi state may lag behind the loading screen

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
  PLAYER_ENTERING_WORLD = true,
  LFG_PROPOSAL_SUCCEEDED = true,
}

local function onTaxi()
  local v = call(UnitOnTaxi, "player")
  return not isSecret(v) and v == true
end

local function faction()
  return str(call(UnitFactionGroup, "player"))
end

-- Frequent Flier learned (a passive spell; its aura as a second way).
function Flights.HasPerk()
  local known = call(IsPlayerSpell, PERK)
  if not isSecret(known) and known == true then
    return true
  end
  known = call(type(C_SpellBook) == "table" and C_SpellBook.IsSpellKnown or nil, PERK)
  if not isSecret(known) and known == true then
    return true
  end
  local auras = type(C_UnitAuras) == "table" and C_UnitAuras or {}
  local aura = call(auras.GetPlayerAuraBySpellID, PERK)
  return aura ~= nil and not isSecret(aura)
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

-- Seconds for a route and whether they are converted ("~"). Own measurements
-- always come before shipped ones (user request 2026-12-13): own time in the
-- character's Frequent Flier state, else own time of the other state with the
-- perk's 20 %, else shipped (counted as without the perk). perk: the state to
-- ask for (default: the character's now).
function Flights.Get(fromID, toID, perk)
  local side = faction() or ""
  if perk == nil then
    perk = Flights.HasPerk()
  end
  local fast = lookup(db and db.flightsPerk, side, fromID, toID)
  local slow = lookup(db and db.flights, side, fromID, toID)
  if perk then
    if fast then
      return fast, false
    end
    slow = slow or lookup(ns.FlightSeeds, side, fromID, toID)
    return slow and slow / PERK_SPEED, slow and true or nil
  end
  if slow then
    return slow, false
  end
  if fast then
    return fast * PERK_SPEED, true
  end
  local shipped = lookup(ns.FlightSeeds, side, fromID, toID)
  if shipped then
    return shipped, false
  end
  return nil
end

local function clock(seconds)
  seconds = math.floor(seconds + 0.5)
  return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end
Flights.Clock = clock

-- Estimate for the route to `slot` from its hops (the game's own route): the
-- shortest chain of saved times from start to destination along the hops.
-- nil when the game has no hops for it or a part has no saved time.
-- The game's route to `slot`: node IDs from start to destination; nil for a
-- direct flight or when a hop is unknown.
local function routeChain(slot, bySlot, current)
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
    remember(node)
    chain[#chain + 1] = node.id
  end
  chain[#chain + 1] = target.id
  return chain
end

-- The stops on the way: { id, at = seconds after take-off or nil }, the
-- times summed up leg by leg while every leg has a time.
local function routeStops(slot, bySlot, current)
  local chain = routeChain(slot, bySlot, current)
  if not chain then
    return nil
  end
  local stops, at = {}, 0
  for i = 2, #chain - 1 do
    local leg = at and Flights.Get(chain[i - 1], chain[i])
    at = leg and at + leg or nil
    stops[#stops + 1] = { id = chain[i], at = at }
  end
  return stops
end

function Flights.Estimate(slot, bySlot, current)
  local chain = routeChain(slot, bySlot, current)
  if not chain then
    return nil
  end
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
  local known, converted = Flights.Get(current.id, target.id)
  if known then
    return known, converted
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
  pending = { from = current.id, to = target.id, at = GetTime(), stops = routeStops(slot, bySlot, current) }
  local known, converted = Flights.Get(current.id, target.id)
  if known and not converted then
    ns.Print(string.format(L.FLIGHT_KNOWN_FMT, Flights.Name(target.id), clock(known)))
  elseif known then
    pending.estimate = known
  else
    pending.estimate = Flights.Estimate(slot, bySlot, current)
  end
  Flights.Watch()
end

-- "Landing" in the middle shortly before a known or estimated arrival.
-- passed: seconds already flown (a flight taken up after a /reload).
local function scheduleLanding(total, passed)
  landingRun = landingRun + 1
  local run = landingRun
  passed = passed or 0
  if not (total and total > LANDING_LEAD * 2) or type(C_Timer) ~= "table" or not C_Timer.After then
    return
  end
  if total - LANDING_LEAD - passed <= 0 then
    return
  end
  C_Timer.After(total - LANDING_LEAD - passed, function()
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
  local stops = {}
  for _, stop in ipairs(flight.stops or {}) do
    local stopName = Flights.Name(stop.id)
    stops[#stops + 1] = { name = stopName:match("^(.-),") or stopName, at = stop.at }
  end
  local known, converted = Flights.Get(flight.from, flight.to, flight.perk)
  if known and not converted then
    ns.UI.ShowFlightBar(name, known, flight.start, "known", route, stops)
  elseif flight.estimate then
    ns.UI.ShowFlightBar(name, flight.estimate, flight.start, "estimate", route, stops)
  elseif db.flightBarUnknown then
    ns.UI.ShowFlightBar(name, nil, flight.start, "unknown", route, stops)
  else
    ns.UI.HideFlightBar()
  end
end

-- On the taxi now: the flight starts.
local function takeOff()
  flight = {
    from = pending.from,
    to = pending.to,
    start = GetTime(),
    estimate = pending.estimate,
    stops = pending.stops,
    perk = Flights.HasPerk(),
  }
  pending = nil
  ns.Log.Add(
    "flight",
    "take off",
    "from",
    flight.from,
    "to",
    flight.to,
    "perk",
    flight.perk,
    "estimate",
    flight.estimate,
    "known",
    (Flights.Get(flight.from, flight.to, flight.perk))
  )
  showBar()
  scheduleLanding((Flights.Get(flight.from, flight.to, flight.perk)) or flight.estimate)
end

-- Off the taxi again: the flight is over, its time saved.
local function land()
  local done = flight
  flight = nil
  landingRun = landingRun + 1
  ns.UI.HideFlightBar()
  local seconds = math.floor(GetTime() - done.start + 0.5)
  local side = faction()
  ns.Log.Add(
    "flight",
    "landed",
    "from",
    done.from,
    "to",
    done.to,
    "seconds",
    seconds,
    "perk",
    done.perk,
    "estimate",
    done.estimate
  )
  if not (db and db.flightTimes and side) or seconds < MIN_SECONDS then
    return
  end
  local byFaction = done.perk and db.flightsPerk or db.flights
  byFaction[side] = byFaction[side] or {}
  local list = byFaction[side]
  list[done.from] = list[done.from] or {}
  list[done.from][done.to] = seconds
  local stats = db.flightStats
  stats.count, stats.seconds = (stats.count or 0) + 1, (stats.seconds or 0) + seconds
  local text = string.format(L.FLIGHT_SAVED_FMT, Flights.Name(done.from), Flights.Name(done.to), clock(seconds))
  ns.Print(done.perk and text .. L.FLIGHT_PERK_TAG or text)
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
  elseif event == "PLAYER_LEAVING_WORLD" then
    Flights.Keep()
    Flights.Abort()
  elseif event == "PLAYER_ENTERING_WORLD" then
    Flights.Resume()
  elseif event == "LFG_PROPOSAL_SUCCEEDED" then
    Flights.Abort()
  end
end

-- PLAYER_LEAVING_WORLD on a flight (a /reload, also a loading screen): keep it.
function Flights.Keep()
  if db and flight then
    ns.Log.Add("flight", "keep", "from", flight.from, "to", flight.to, "flown", GetTime() - flight.start)
    db.activeFlight = {
      faction = faction(),
      from = flight.from,
      to = flight.to,
      start = flight.start,
      estimate = flight.estimate,
      stops = flight.stops,
      perk = flight.perk,
    }
  end
end

-- PLAYER_ENTERING_WORLD: a kept flight goes on while the character is still on
-- the taxi (looked at once more RESUME_RETRY s later), else it is dropped.
function Flights.Resume(again)
  local kept = db and db.activeFlight
  if type(kept) ~= "table" then
    return
  end
  local passed = type(kept.start) == "number" and GetTime() - kept.start or -1
  ns.Log.Add("flight", "resume", "passed", passed, "onTaxi", onTaxi(), "again", again == true)
  if not (db.flightTimes and kept.faction == faction() and passed >= 0 and passed < RESUME_MAX) then
    db.activeFlight = nil
    return
  end
  if not onTaxi() then
    if not again and type(C_Timer) == "table" and C_Timer.After then
      C_Timer.After(RESUME_RETRY, function()
        Flights.Resume(true)
      end)
    else
      db.activeFlight = nil
    end
    return
  end
  db.activeFlight = nil
  pending = nil
  flight = {
    from = kept.from,
    to = kept.to,
    start = kept.start,
    estimate = kept.estimate,
    stops = kept.stops,
    perk = kept.perk and true or false,
  }
  showBar()
  scheduleLanding((Flights.Get(flight.from, flight.to, flight.perk)) or flight.estimate, passed)
  Flights.Watch()
end

-- An early landing, a summon or a port: not the whole route.
function Flights.Abort()
  if flight or pending then
    ns.Log.Add("flight", "abort", "flying", flight ~= nil)
  end
  pending, flight = nil, nil
  landingRun = landingRun + 1
  ns.UI.HideFlightBar()
end

function Flights.Count()
  local n = 0
  for _, byFaction in ipairs({ db and db.flights or {}, db and db.flightsPerk or {} }) do
    for _, list in pairs(byFaction) do
      for _, targets in pairs(list) do
        for _ in pairs(targets) do
          n = n + 1
        end
      end
    end
  end
  return n
end

-- /isistats flights: the saved times of this faction, by start.
function Flights.Print(out)
  local side = faction()
  local lines = {}
  for _, kind in ipairs({ { db.flights, "" }, { db.flightsPerk, L.FLIGHT_PERK_TAG } }) do
    local list = side and kind[1][side]
    for fromID, targets in pairs(list or {}) do
      for toID, seconds in pairs(targets) do
        lines[#lines + 1] = string.format("%s -> %s: %s", Flights.Name(fromID), Flights.Name(toID), clock(seconds))
          .. kind[2]
      end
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
  db.flightsPerk, db.activeFlight = {}, nil
end

function Flights.Init(saved)
  db = saved
  db.flights = type(db.flights) == "table" and db.flights or {}
  db.flightsPerk = type(db.flightsPerk) == "table" and db.flightsPerk or {}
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
  -- a /reload on the way: taken up again from db.activeFlight (Flights.Resume)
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
