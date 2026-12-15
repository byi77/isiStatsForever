local _, ns = ...
local L = ns.L

-- Test and debug log (user request 2026-12-15): switched on with
-- /isistats log on, it writes what the features read and decide while the
-- player just plays (warning results, alerts, proc readings, mana regen,
-- target info requests, destroyed items, flights, bag numbers, events with
-- their arguments, own errors). Kept in IsiStatsDB.testLog, so it lands in
-- the SavedVariables file at the next /reload or logout - and that save
-- switches it off. Off by default; read it with tools/analyze_log.lua. Off:
-- every call returns at once.
-- Values are never compared or joined before the secret check: a secret
-- writes "<secret>".

local Log = {}
ns.Log = Log

local MAX_LINES = 20000 -- newest kept; ~2 MB in the SavedVariables file
local DROP = 2000 -- dropped at once when full (no table.remove per line)
local MAX_TEXT = 240 -- characters per value
local FLOOD_WINDOW = 10 -- seconds
local FLOOD_MAX = 200 -- lines per category and window, then a note

local db -- IsiStatsDB
local states = {} -- "cat key" -> last text written by Log.State
local flood = {} -- cat -> { at, count, dropped }

local function isSecret(v)
  return type(issecretvalue) == "function" and issecretvalue(v) or false
end

local function log()
  local t = db and db.testLog
  return type(t) == "table" and t or nil
end

function Log.On()
  local t = log()
  return t ~= nil and t.on == true
end

local function clean(s)
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("[\r\n]+", " / ")
  if #s > MAX_TEXT then
    s = s:sub(1, MAX_TEXT) .. "..."
  end
  return s
end

-- One value as plain text; tables one level deep, keys sorted.
local function text(v, deep)
  if isSecret(v) then
    return "<secret>"
  end
  local kind = type(v)
  if kind == "nil" or kind == "boolean" then
    return tostring(v)
  elseif kind == "number" then
    if v == math.floor(v) and math.abs(v) < 1e15 then
      return string.format("%d", v)
    end
    return string.format("%.3f", v)
  elseif kind == "string" then
    return clean(v)
  elseif kind == "table" then
    if deep then
      return "{...}"
    end
    local parts = {}
    for k, item in pairs(v) do
      if not isSecret(k) then
        parts[#parts + 1] = tostring(k) .. "=" .. text(item, true)
      end
      if #parts >= 40 then
        break
      end
    end
    table.sort(parts)
    return clean("{" .. table.concat(parts, ", ") .. "}")
  end
  return kind
end
Log.Text = text

-- "msg k1=v1 k2=v2" from msg and key / value pairs.
local function line(msg, ...)
  local parts = { text(msg) }
  local n = select("#", ...)
  for i = 1, n, 2 do
    local key, value = select(i, ...)
    if i == n then
      parts[#parts + 1] = text(key) -- a single trailing value
    else
      parts[#parts + 1] = tostring(key) .. "=" .. text(value)
    end
  end
  return table.concat(parts, " ")
end

local function clock()
  local t = type(GetTime) == "function" and GetTime() or 0
  return isSecret(t) and 0 or t
end

local function fighting()
  if ns.IsInFight then
    return ns.IsInFight() == true
  end
  return false
end

local function stamp()
  return type(date) == "function" and date("%H:%M:%S") or ""
end

-- force: no flood limit (the dump comes as one block).
local function write(cat, body, force)
  local t = log()
  local lines = t.lines
  local now = clock()
  local f = flood[cat]
  if force then
    f = { at = now, count = 0, dropped = 0 } -- counted apart, never dropped
  elseif not f or now - f.at > FLOOD_WINDOW then
    if f and f.dropped > 0 then
      lines[#lines + 1] = string.format("%s %.2f - [log] flood %s dropped=%d", stamp(), now, cat, f.dropped)
    end
    f = { at = now, count = 0, dropped = 0 }
    flood[cat] = f
  end
  f.count = f.count + 1
  if f.count > FLOOD_MAX then
    f.dropped = f.dropped + 1
    return
  end
  lines[#lines + 1] = string.format("%s %.2f %s [%s] %s", stamp(), now, fighting() and "C" or "-", cat, body)
  if #lines > MAX_LINES + DROP then
    local keep = {}
    for i = #lines - MAX_LINES + 1, #lines do
      keep[#keep + 1] = lines[i]
    end
    t.lines = keep
    t.dropped = (t.dropped or 0) + (#lines - #keep)
  end
end

-- Log.Add("alert", "set", "key", key, "text", text): one line.
function Log.Add(cat, msg, ...)
  if not Log.On() then
    return
  end
  write(cat, line(msg, ...))
end

-- Like Add, but only when the text differs from the last one of this
-- category and key (checks that run on every aura change).
function Log.State(cat, key, ...)
  if not Log.On() then
    return
  end
  local body = line(key, ...)
  local id = cat .. " " .. tostring(key)
  if states[id] == body then
    return
  end
  states[id] = body
  write(cat, body)
end

local function call(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, a, b, c, d = pcall(fn, ...)
  if not ok then
    return nil
  end
  return a, b, c, d
end

-- Where the player is and what is around: on start, login, zone, fights.
function Log.Context(why)
  if not Log.On() then
    return
  end
  local _, class = call(UnitClass, "player")
  local name, instanceType, difficulty = call(GetInstanceInfo)
  local map = type(C_Map) == "table" and call(C_Map.GetBestMapForUnit, "player") or nil
  local tLevel = call(UnitLevel, "target")
  local tPlayer = call(UnitIsPlayer, "target")
  local tClass = call(UnitClassification, "target")
  -- Only the count: naming them walks all of _G and every C_* table (~30 ms, a stutter at each
  -- fight start / end); the names come with the [dump] at start, stop and logout.
  local secrets = ns.Util and ns.Util.secretFns and ns.Util.secretFns.n or 0
  Log.Add(
    "ctx",
    why,
    "level",
    call(UnitLevel, "player"),
    "class",
    class,
    "zone",
    call(GetRealZoneText),
    "map",
    map,
    "instance",
    name and (tostring(instanceType) .. "/" .. tostring(difficulty)) or nil,
    "group",
    call(GetNumGroupMembers),
    "form",
    call(GetShapeshiftFormID),
    "target",
    tLevel ~= nil and (tPlayer and "player" or "npc") or "none",
    "tLevel",
    tLevel,
    "tClass",
    tClass,
    "secretApis",
    secrets
  )
end

-- The whole /isistats debug output into the log (start and logout).
function Log.Dump(why)
  if not Log.On() or not (ns.Data and ns.Data.DebugDump) then
    return
  end
  Log.Add("dump", "begin " .. tostring(why))
  pcall(ns.Data.DebugDump, function(...)
    local parts = {}
    for i = 1, select("#", ...) do
      parts[#parts + 1] = text((select(i, ...)))
    end
    write("dump", table.concat(parts, " "), true)
  end)
  Log.Add("dump", "end")
end

-- Events written with their arguments, on the log's own frame (Log.Setup),
-- so Core's handler sees nothing new.
Log.EVENTS = {
  PLAYER_ENTERING_WORLD = true,
  PLAYER_LEAVING_WORLD = true,
  PLAYER_LOGOUT = true,
  PLAYER_REGEN_DISABLED = true,
  PLAYER_REGEN_ENABLED = true,
  PLAYER_LEVEL_UP = true,
  PLAYER_DEAD = true,
  PLAYER_ALIVE = true,
  PLAYER_UNGHOST = true,
  ZONE_CHANGED_NEW_AREA = true,
  GROUP_JOINED = true,
  GROUP_FORMED = true,
  GROUP_LEFT = true,
  MERCHANT_SHOW = true,
  TAXIMAP_OPENED = true,
  PLAYER_CONTROL_LOST = true,
  PLAYER_CONTROL_GAINED = true,
  TRADE_SKILL_SHOW = true,
  LOOT_OPENED = true,
  DELETE_ITEM_CONFIRM = true,
  INSPECT_READY = true,
  INSPECT_ACHIEVEMENT_READY = true,
  QUEST_DATA_LOAD_RESULT = true,
  UI_ERROR_MESSAGE = true,
  MINIMAP_UPDATE_TRACKING = true,
}
Log.UNIT_EVENTS = { UNIT_SPELLCAST_FAILED = "player" }

local CONTEXT_EVENTS = {
  PLAYER_ENTERING_WORLD = "world",
  PLAYER_REGEN_DISABLED = "fight start",
  PLAYER_REGEN_ENABLED = "fight end",
  PLAYER_LEVEL_UP = "level up",
  ZONE_CHANGED_NEW_AREA = "zone",
}

function Log.OnEvent(event, ...)
  if not Log.On() or not (Log.EVENTS[event] or Log.UNIT_EVENTS[event]) then
    return
  end
  local parts = {}
  for i = 1, math.min(select("#", ...), 6) do
    parts[#parts + 1] = text((select(i, ...)))
  end
  write("event", event .. (#parts > 0 and " " .. table.concat(parts, " ") or ""))
  if CONTEXT_EVENTS[event] then
    Log.Context(CONTEXT_EVENTS[event])
  end
  if event == "PLAYER_LOGOUT" then
    -- The game saves right after this event (/reload or logout): the log is
    -- switched off with it, so a forgotten log never runs on (user request
    -- 2026-12-15); the next login says so once.
    Log.Stop("logout")
    log().savedOff = true
  end
end

function Log.Init(saved)
  db = saved
  if type(db.testLog) ~= "table" then
    db.testLog = { on = false, lines = {} }
  end
  if type(db.testLog.lines) ~= "table" then
    db.testLog.lines = {}
  end
  -- Still on when the file was loaded: that session never saved its end
  -- (crash), so off too. Only at the load, not again after /isistats reset.
  if not Log.loaded and db.testLog.on then
    db.testLog.on, db.testLog.savedOff = false, true
  end
  Log.loaded = true
end

-- Who, which version and client: the first lines of every run.
local function header()
  local name, realm = call(UnitFullName, "player")
  local version = ns.ErrorLog and ns.ErrorLog.Version() or "?"
  local build, buildNo = call(GetBuildInfo)
  Log.Add(
    "log",
    "start",
    "char",
    tostring(name) .. "-" .. tostring(realm),
    "version",
    version,
    "client",
    tostring(build) .. "." .. tostring(buildNo),
    "locale",
    call(GetLocale)
  )
  Log.Context("start")
end

-- PLAYER_LOGIN: registers the log's events (the log is always off here, it
-- is switched off at every save); after a save that ended a run it says so once.
function Log.Login(out)
  if type(CreateFrame) == "function" and not Log.frame then
    local frame = CreateFrame("Frame")
    for e in pairs(Log.EVENTS) do
      pcall(frame.RegisterEvent, frame, e)
    end
    for e, unit in pairs(Log.UNIT_EVENTS) do
      pcall(frame.RegisterUnitEvent, frame, e, unit)
    end
    frame:SetScript("OnEvent", function(_, event, ...)
      Log.OnEvent(event, ...)
    end)
    Log.frame = frame
  end
  local t = log()
  if t and t.savedOff then
    t.savedOff = nil
    out(string.format(L.LOG_SAVED_OFF_FMT, #t.lines))
  end
end

function Log.Start()
  local t = log()
  if not t then
    return
  end
  t.on = true
  t.started = t.started or (type(date) == "function" and date("%Y-%m-%d %H:%M:%S") or "")
  t.savedOff = nil
  states = {}
  header()
  Log.Dump("start")
end

-- why: "logout" when the save switches it off.
function Log.Stop(why)
  local t = log()
  if not t or not t.on then
    return
  end
  Log.Dump(why or "stop")
  Log.Add("log", "stop", why)
  t.on = false
end

function Log.Clear()
  local t = log()
  if t then
    t.lines, t.dropped, t.started = {}, nil, nil
    states = {}
    if t.on then
      t.started = type(date) == "function" and date("%Y-%m-%d %H:%M:%S") or ""
      Log.Add("log", "cleared")
    end
  end
end

function Log.Status()
  local t = log()
  return t and t.on == true, t and #t.lines or 0, t and t.started or nil
end

-- /isistats log [on|off|clear|mark <text>]
function Log.Command(arg, out, raw)
  local sub, rest = (arg or ""):match("^(%S*)%s*(.-)$")
  rest = raw and raw:match("^%S*%s*(.-)$") or rest
  if sub == "on" then
    Log.Start()
    out(L.LOG_ON)
  elseif sub == "off" then
    Log.Stop()
    out(L.LOG_OFF)
  elseif sub == "clear" then
    Log.Clear()
    out(L.LOG_CLEARED)
  elseif sub == "mark" then
    -- The player's own note ("now: low mana test") to find a spot later.
    Log.Add("mark", rest ~= "" and rest or "-")
    out(Log.On() and L.LOG_MARKED or L.LOG_IS_OFF)
  else
    local on, count, started = Log.Status()
    out(string.format(on and L.LOG_STATUS_ON_FMT or L.LOG_STATUS_OFF_FMT, count, started or "-"))
  end
end
