-- Runs in standalone Lua, not in the WoW client.
-- Reads the test log (/isistats log on) out of a SavedVariables file and
-- prints a summary: lines per category and kind, split into in combat (C)
-- and out of combat, the open in-game checks with what the log says about
-- them, and the own errors. With an output path it also writes the plain
-- lines there (never into the repo: the log holds character and zone names).
-- Usage: lua tools/analyze_log.lua <SavedVariables/isiStatsForever.lua> [out.txt]
local path, outPath = ...
if not path then
  io.stderr:write("usage: lua tools/analyze_log.lua <SavedVariables/isiStatsForever.lua> [out.txt]\n")
  os.exit(2)
end

local env = {}
local chunk, err = loadfile(path)
if not chunk then
  io.stderr:write("cannot read " .. path .. ": " .. tostring(err) .. "\n")
  os.exit(1)
end
if setfenv then -- Lua 5.1
  setfenv(chunk, env)
else
  debug.setupvalue(chunk, 1, env) -- _ENV of a main chunk
end
chunk()
local db = env.IsiStatsDB
local log = type(db) == "table" and db.testLog
if type(log) ~= "table" or type(log.lines) ~= "table" then
  io.stderr:write("no test log in " .. path .. " (/isistats log on, then /reload)\n")
  os.exit(1)
end
local lines = log.lines

if outPath then
  local f = assert(io.open(outPath, "w"))
  f:write(table.concat(lines, "\n"), "\n")
  f:close()
end

-- "12:03:44 1234.56 C [cat] body"
local function parse(l)
  local stamp, t, fight, cat, body = l:match("^(%S*) ([%d%.%-]+) (%S) %[([^%]]+)%] ?(.*)$")
  if not cat then
    return nil
  end
  return { stamp = stamp, t = tonumber(t), fight = fight == "C", cat = cat, body = body }
end

local entries, byCat, order = {}, {}, {}
for _, l in ipairs(lines) do
  local e = parse(l)
  if e then
    entries[#entries + 1] = e
    local head = e.body:match("^(%S+)") or "-"
    -- warning results and state keys: the key is the interesting part
    local c = byCat[e.cat]
    if not c then
      c = { n = 0, heads = {}, order = {} }
      byCat[e.cat] = c
      order[#order + 1] = e.cat
    end
    c.n = c.n + 1
    local h = c.heads[head]
    if not h then
      h = { n = 0, fight = 0, last = nil }
      c.heads[head] = h
      c.order[#c.order + 1] = head
    end
    h.n = h.n + 1
    h.fight = h.fight + (e.fight and 1 or 0)
    h.last = e.body
  end
end

print(
  string.format(
    "test log: %d lines (on=%s, since %s, dropped %d)",
    #lines,
    tostring(log.on),
    tostring(log.started),
    log.dropped or 0
  )
)
if #entries > 0 then
  print(string.format("from %s to %s", entries[1].stamp, entries[#entries].stamp))
end

-- Lines whose body matches all patterns, with their combat split.
local function find(cat, ...)
  local pats = { ... }
  local n, fight = 0, 0
  local example
  for _, e in ipairs(entries) do
    if e.cat == cat then
      local ok = true
      for _, p in ipairs(pats) do
        if not e.body:find(p) then
          ok = false
          break
        end
      end
      if ok then
        n = n + 1
        fight = fight + (e.fight and 1 or 0)
        example = example or e.body
      end
    end
  end
  return n, fight, example
end

local function report(label, cat, ...)
  local n, fight, example = find(cat, ...)
  print(
    string.format("  %-46s %5d (in combat %d)%s", label, n, fight, example and ("  e.g. " .. example:sub(1, 90)) or "")
  )
end

print("\nopen in-game checks:")
report("alerts placed / moved", "alert", "^place")
report("alerts moved by drag", "alert", "^moved")
report("missing class buff stays on screen", "alert", "^%a+_buffs", "sticky=true")
report("missing class buff as icon", "alert", "^%a+_buffs", "icons=%d")
report("icon buttons placed", "alert", "^icon buttons")
report("proc as icon", "alert", "icons=%d", "color=good")
report("version: sent", "version", "^send", "result=0")
report("version: refused", "version", "^send", "result=[^0]")
report("version: heard", "version", "^heard")
report("proc aura read (out of combat)", "proc", "aura=true")
report("proc hidden, next cast free", "proc", "aura=hidden", "free=true")
report("proc hidden, next cast not free", "proc", "aura=hidden", "free=false")
report("proc hidden, unknown", "proc", "aura=hidden", "free=nil")
report("mana: casts that cost mana", "mana", "^cast", "costsMana=true")
report("mana: casts with a secret spell ID", "mana", "^cast", "spell=<secret>")
report("mana: regen secret (memo used)", "mana", "^regen", "stale=true")
report("mana: 5 s rule active", "mana", "^regen", "rule=true")
report("attack power: effective = sum", "ap", "match=true")
report("attack power: effective ~= sum", "ap", "match=false")
report("character values read plain", "stats", "=%d")
report("character values secret", "stats", "=<secret>")
report("ranged haste: base and quiver", "stats", "^ranged haste")
report("run speed", "stats", "^move")
report("Battle Shout delta in combat", "shout", "^delta")
report("dispel: types readable", "dispel", "^read", "hidden=false")
report("dispel: types hidden", "dispel", "^read", "hidden=true")
report("dispel: raid list", "dispel", "^raidList")
report("bounce: self buff cast sent", "bounce", "^sent")
report("bounce: error text seen", "bounce", "^error")
report("bounce: blocker learned", "bounce", "^learned")
report("target info: request", "target", "^request")
report("target info: inspect read", "target", "^inspect")
report("target info: statistics read", "target", "^stats")
report("target info: timeout", "target", "^timeout")
report("target info: answer ignored", "target", "^answer")
report("destroy: confirm dialog", "destroy", "^confirm")
report("destroy: delete hook", "destroy", "^delete")
report("destroy: gone", "destroy", "^check", "gone=true")
report("flight: take off", "flight", "^take")
report("flight: take off with perk", "flight", "^take", "perk=true")
report("flight: landed", "flight", "^landed")
report("flight: kept over reload", "flight", "^keep")
report("flight: resume", "flight", "^resume")
report("bags: free slots", "bags", "^free")
report("bags: ammo room", "bags", "^ammo")
report("quest level shown late", "quest", "late")
report("reagent economy detected", "reagents", "via=")
report("low warning shown", "low", "^show")
report("low warning: secret, no curve", "low", "secret, no curve")
report("no power messages muted", "errors", "^mute", "on=true")
report("error texts muted", "errors", "^shown", "muted=mute")
report("history: level-up", "history", "^level")
report("history: quest turned in", "history", "^quest")
report("settings window opened", "options", "^open")
report("settings: preview placed", "options", "^open", "preview=true")
report("damage meter reset", "meter", "^reset")
report("fight DPS secret in combat", "meter", "^fight dps", "value=<secret>")
report("fight DPS plain", "meter", "^fight dps", "value=%d")

print("\nlines per category and kind (total, in combat, last):")
table.sort(order)
for _, cat in ipairs(order) do
  local c = byCat[cat]
  print(string.format("[%s] %d", cat, c.n))
  if cat ~= "dump" then
    for _, head in ipairs(c.order) do
      local h = c.heads[head]
      print(string.format("  %-30s %5d %5d  %s", head, h.n, h.fight, h.last:sub(1, 100)))
    end
  end
end

local errors = type(db.errors) == "table" and db.errors or {}
print(string.format("\nown errors: %d", #errors))
for i, e in ipairs(errors) do
  print(string.format("%d. [v%s, %dx] %s", i, tostring(e.version), e.count or 1, tostring(e.message)))
end
