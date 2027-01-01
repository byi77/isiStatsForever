local _, ns = ...

-- Per level statistics of this character for the statistics page (user request
-- 2027-01-02). The time per level is kept by LevelTime.lua
-- (IsiStatsCharDB.levelTimes, since 0.15.x); this file counts the rest from now
-- on: IsiStatsCharDB.history.levels[level] = {
--   kills, killXP, quests, questXP, deaths, earned, spent (copper),
--   max (XP this level needs), reached (time() of the level-up),
--   partial (the counting did not cover the whole level) }
-- Nothing is asked from the server; every value comes with an event.
local History = {}
ns.History = History

History.EVENTS = {
  PLAYER_ENTERING_WORLD = true,
  PLAYER_DEAD = true,
  PLAYER_MONEY = true,
  QUEST_TURNED_IN = true, -- questID, xpReward, moneyReward
}

local charDB, store
local level -- the level the counts go to
local gold -- money at the last look
-- The level-up and the XP update that crosses it come in either order: the one
-- that came first waits here for the other.
local upsAhead, rollsAhead = 0, 0

local function plain(fn, ...)
  return ns.Util.num(ns.Util.call(fn, ...))
end

local function record(n)
  local r = store.levels[n]
  if not r then
    r = { partial = true }
    store.levels[n] = r
  end
  return r
end

local function add(key, amount, n)
  n = n or level
  if store and n and amount and amount > 0 then
    local r = record(n)
    r[key] = (r[key] or 0) + amount
  end
end

-- ADDON_LOADED
function History.Init(saved)
  charDB = saved
  if type(charDB.history) ~= "table" or type(charDB.history.levels) ~= "table" then
    charDB.history = { levels = {} }
  end
  store = charDB.history
end

-- PLAYER_LOGIN. Played without the addon since the last time: the XP differs
-- from what was seen last, so the counts of these levels have a gap.
function History.Start()
  level = plain(UnitLevel, "player")
  local xp, max = plain(UnitXP, "player"), plain(UnitXPMax, "player")
  gold, upsAhead, rollsAhead = nil, 0, 0
  if not level then
    return
  end
  local seen = store.seen
  if seen and (seen.level ~= level or (xp and seen.xp ~= xp)) then
    record(seen.level).partial = true
    record(level).partial = true
  end
  local isNew = store.levels[level] == nil
  local r = record(level)
  if isNew and xp == 0 then
    r.partial = nil
  end
  if max and max > 0 then
    r.max = max
  end
  store.seen = { level = level, xp = xp }
end

-- From LevelTime.OnXPUpdate at every update. oldMax: set when the gain crossed
-- a level-up, the XP the finished level needed.
function History.OnXP(xp, max, oldMax)
  if not store or not level then
    return
  end
  local now = level
  if oldMax then
    if upsAhead > 0 then
      upsAhead = upsAhead - 1
    else
      rollsAhead = rollsAhead + 1
      now = level + 1
    end
    record(now - 1).max = oldMax
  elseif rollsAhead > 0 then
    now = level + rollsAhead
  end
  record(now).max = max
  store.seen = { level = now, xp = xp }
end

-- PLAYER_LEVEL_UP
function History.OnLevelUp(newLevel)
  newLevel = ns.Util.num(newLevel)
  if not store or not newLevel then
    return
  end
  if rollsAhead > 0 then
    rollsAhead = rollsAhead - 1
  else
    upsAhead = upsAhead + 1
  end
  level = newLevel
  local r = record(newLevel)
  r.partial = nil -- counted from its first second
  r.reached = type(time) == "function" and time() or nil
  local done = store.levels[newLevel - 1] or {}
  ns.Log.Add("history", "level", "new", newLevel, "kills", done.kills, "quests", done.quests, "partial", done.partial)
end

-- From Session.lua: a kill that gave XP, and the XP of it.
function History.OnKill()
  add("kills", 1)
end

function History.OnKillXP(xp)
  add("killXP", xp)
end

function History.OnEvent(event, _, xpReward)
  if not store then
    return
  end
  if event == "PLAYER_DEAD" then
    add("deaths", 1)
  elseif event == "QUEST_TURNED_IN" then
    local xp = ns.Util.num(xpReward)
    add("quests", 1)
    add("questXP", xp)
    ns.Log.Add("history", "quest", "xp", xp)
  else -- money, also the first look after the login
    local now = plain(GetMoney)
    if now and gold then
      add("earned", now - gold)
      add("spent", gold - now)
    end
    gold = now or gold
  end
end

-- ---------------------------------------------------------------- reading

-- Everything known of one level, or nil. seconds: its played time; current:
-- still running; perHour: XP per hour; whole: the counts cover all of it.
function History.Level(n)
  if not store then
    return nil
  end
  local r = store.levels[n]
  local current = n == level
  local seconds
  if current then
    seconds = ns.LevelTime.Seconds()
  else
    seconds = ns.Util.num(charDB.levelTimes and charDB.levelTimes[n])
  end
  if not r and not seconds then
    return nil
  end
  r = r or {}
  local xp = r.max
  if current then
    xp = plain(UnitXP, "player")
  end
  return {
    level = n,
    current = current,
    seconds = seconds,
    perHour = xp and xp > 0 and seconds and seconds >= 60 and xp * 3600 / seconds or nil,
    counted = store.levels[n] ~= nil,
    whole = store.levels[n] ~= nil and not r.partial,
    reached = r.reached,
    kills = r.kills or 0,
    killXP = r.killXP or 0,
    quests = r.quests or 0,
    questXP = r.questXP or 0,
    deaths = r.deaths or 0,
    earned = r.earned or 0,
    spent = r.spent or 0,
  }
end

-- The values the chart and the table show; get returns nil for "not known".
local function count(key)
  return function(v)
    return v.counted and v[key] or nil
  end
end
History.METRICS = {
  {
    key = "time",
    kind = "time",
    get = function(v)
      return v.seconds
    end,
  },
  {
    key = "rate",
    kind = "number",
    noTotal = true,
    get = function(v)
      return v.perHour
    end,
  },
  { key = "kills", kind = "number", get = count("kills") },
  { key = "quests", kind = "number", get = count("quests") },
  { key = "deaths", kind = "number", get = count("deaths") },
  { key = "earned", kind = "money", get = count("earned") },
  { key = "spent", kind = "money", get = count("spent") },
}

-- levels: list of History.Level from 1 to the current level, false for a level
-- without data (the maximum level is left out: it never ends). For each metric
-- average (finished levels, counted from start to end) and total; the fastest
-- and the slowest finished level; played: /played of the character; missing:
-- played time no level accounts for (before the addon kept it).
function History.Summary()
  local out = { levels = {}, average = {}, total = {}, finished = 0 }
  if not store or not level then
    return out
  end
  local sums, counts, known = {}, {}, 0
  for n = 1, level do
    local v = History.Level(n)
    if not ns.Data.AtMaxLevel(n) then
      out.levels[n] = v or false
    end
    if v then
      known = known + (v.seconds or 0)
      for _, m in ipairs(History.METRICS) do
        local value = m.get(v)
        if value then
          out.total[m.key] = (out.total[m.key] or 0) + value
          local timed = m.key == "time" or m.key == "rate"
          if not v.current and (timed or v.whole) then
            sums[m.key] = (sums[m.key] or 0) + value
            counts[m.key] = (counts[m.key] or 0) + 1
          end
        end
      end
      if not v.current and v.seconds then
        out.finished = out.finished + 1
        if not out.fastest or v.seconds < out.fastest.seconds then
          out.fastest = v
        end
        if not out.slowest or v.seconds > out.slowest.seconds then
          out.slowest = v
        end
      end
    end
  end
  for key, sum in pairs(sums) do
    out.average[key] = sum / counts[key]
  end
  out.current = level
  out.played = ns.LevelTime.Total()
  if out.played then
    out.total.time = out.played
    local missing = out.played - known
    out.missing = missing >= 60 and ns.LevelTime.Seconds() and missing or nil
  end
  return out
end
