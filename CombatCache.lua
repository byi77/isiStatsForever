local _, ns = ...
local L = ns.L
local Data = ns.Data
local U = ns.Util
local secretFns = U.secretFns
local call, isSecret, num = U.call, U.isSecret, U.num

-- Combat cache and the list of APIs that returned secret values.
-- ---------------------------------------------------------------- combat cache

-- In combat the client hides some values (secret values). Out of combat the
-- full result is kept; in combat every row or section that is missing (or
-- only partly known) is filled with its last value from before the fight,
-- greyed out. Rows are matched by their key.
local lastSnapshot

local function stripColors(text)
  return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function staleCopy(row)
  return {
    key = row.key,
    label = row.label,
    pairLabel = row.pairLabel,
    tipTitle = row.tipTitle,
    value = stripColors(row.value),
    pct = row.pct and stripColors(row.pct) or nil,
    bonus = row.bonus and stripColors(row.bonus) or nil,
    columns = row.columns,
    progress = row.progress,
    calc = row.calc,
    labelColor = "dim",
    color = "dim",
    tip = L.STALE_TIP .. (row.tip and ("\n\n" .. row.tip) or ""),
    baseTip = row.tip,
    stale = true,
  }
end

local function mergeRows(current, previous)
  local byKey, prevKeys = {}, {}
  for _, r in ipairs(previous) do
    if r.key then
      prevKeys[r.key] = true
    end
  end
  for _, r in ipairs(current) do
    if r.key and not r.partial then
      byKey[r.key] = r
    end
  end
  local out, used = {}, {}
  for _, p in ipairs(previous) do
    local c = p.key and byKey[p.key]
    if c then
      out[#out + 1] = c
      used[c] = true
    elseif p.key then
      out[#out + 1] = staleCopy(p)
    end
  end
  for _, r in ipairs(current) do
    if not used[r] and not (r.partial and r.key and prevKeys[r.key]) and not (r.key == nil and #out > 0) then
      out[#out + 1] = r
    end
  end
  return out
end

-- ---------------------------------------------------------------- battle shout

-- Attack power is hidden in combat, and warriors shout at the pull: the value
-- from before the fight lacks the shout. Its attack power comes from the aura
-- (Forever scales it with the caster's level, so no table of ranks); when the
-- aura's points are hidden, the last value read for that rank at this level
-- (IsiStatsCharDB.shoutAP[spellID] = { level, ap }). Returns the attack power
-- of the shout on you, 0 without one, nil when unknown.
local snapshotShout

local function shoutAP()
  local ids = ns.Warnings and ns.Warnings.BATTLE_SHOUT
  local getAura = type(C_UnitAuras) == "table" and C_UnitAuras.GetPlayerAuraBySpellID or nil
  if type(ids) ~= "table" or type(getAura) ~= "function" then
    return nil
  end
  local level = num(call(UnitLevel, "player"))
  local store = type(IsiStatsCharDB) == "table" and IsiStatsCharDB or nil
  local hidden = ns.Warnings.auraHidden
  local unknown = false
  for _, id in ipairs(ids) do
    local aura = call(getAura, id)
    if isSecret(aura) then
      unknown = true
    elseif type(aura) == "table" then
      local points = aura.points
      local ap = type(points) == "table" and not isSecret(points) and num(points[1]) or nil
      if ap and ap > 0 then
        if store and level then
          store.shoutAP = type(store.shoutAP) == "table" and store.shoutAP or {}
          store.shoutAP[id] = { level = level, ap = ap }
        end
        return ap
      end
      local learned = store and type(store.shoutAP) == "table" and store.shoutAP[id]
      if type(learned) == "table" and learned.level == level and num(learned.ap) then
        return learned.ap
      end
      return nil
    elseif type(hidden) == "function" and hidden(id) then
      unknown = true
    end
  end
  return not unknown and 0 or nil
end

-- Damage and DPS text from the plain numbers of before the fight plus the
-- shout's attack power: classic rule, 14 attack power = 1 damage per second
-- of weapon speed, times the game's damage percent; the off hand gets half.
local function shoutDamage(c, delta)
  local per = delta / 14 * c.percent
  local minD, maxD = c.minD + per * c.speedMain, c.maxD + per * c.speedMain
  local dmg = string.format("%d - %d", math.floor(minD), math.floor(maxD))
  local dps = (minD + maxD) / 2 / c.speedMain
  if c.minOff and c.speedOff and c.speedOff > 0 then
    local off = per * c.speedOff * 0.5
    local minOff, maxOff = c.minOff + off, c.maxOff + off
    dmg = dmg .. string.format(" / %d - %d", math.floor(minOff), math.floor(maxOff))
    dps = dps + (minOff + maxOff) / 2 / c.speedOff
  end
  return dmg, string.format("%.1f", dps)
end

-- The stale melee attack power, damage and DPS plus what the shout changed
-- since the snapshot.
local function addShout(sections)
  if snapshotShout == nil then
    return
  end
  local now = shoutAP()
  if now == nil or now == snapshotShout then
    return
  end
  local delta = now - snapshotShout
  ns.Log.State("shout", "delta", "before", snapshotShout, "now", now, "delta", delta)
  local note = "\n\n" .. string.format(L.STALE_SHOUT_FMT, string.format("%+d", delta))
  for _, s in ipairs(sections) do
    for _, r in ipairs(s.key == "melee" and s.rows or {}) do
      local changed
      if r.stale and r.key == "m_ap" and tonumber(r.value) then
        changed = tostring(tonumber(r.value) + delta)
      elseif r.stale and (r.key == "m_dmg" or r.key == "m_dps") and type(r.calc) == "table" then
        local dmg, dps = shoutDamage(r.calc, delta)
        changed = r.key == "m_dmg" and dmg or dps
      end
      if changed then
        r.value = changed
        r.tip = (r.tip or "") .. note
      end
    end
  end
end

-- DPS is a sum of damage and speed, so in combat it is the value from before
-- the fight; damage and speed above it are single API values and live (TODO,
-- user request 2026-12-15). Its tooltip says so, only while both of them are
-- live in the same section.
local DPS_PARTS = {
  m_dps = { "m_dmg", "m_speed" },
  r_dps = { "r_dmg", "r_speed" },
}

local function dpsNote(sections)
  for _, s in ipairs(sections) do
    local live = {}
    for _, r in ipairs(s.rows) do
      if r.key and not r.stale then
        live[r.key] = true
      end
    end
    for _, r in ipairs(s.rows) do
      local parts = r.stale and DPS_PARTS[r.key]
      if parts and live[parts[1]] and live[parts[2]] then
        local desc = r.baseTip or Data.RowTip(r.key) -- the row's own text, else its description
        r.tip = L.STALE_DPS_TIP .. (desc and ("\n\n" .. desc) or "")
      end
    end
  end
end

function Data.ApplyCombatCache(sections)
  local inCombat = type(InCombatLockdown) == "function" and InCombatLockdown()
  if not inCombat then
    lastSnapshot = sections
    snapshotShout = shoutAP()
    return sections
  end
  if not lastSnapshot then
    return sections
  end
  local currentByKey = {}
  for _, s in ipairs(sections) do
    currentByKey[s.key] = s
  end
  local out, used = {}, {}
  for _, prev in ipairs(lastSnapshot) do
    local cur = currentByKey[prev.key]
    if cur then
      out[#out + 1] = { key = cur.key, title = cur.title, rows = mergeRows(cur.rows, prev.rows) }
      used[prev.key] = true
    elseif prev.key ~= "empty" then
      out[#out + 1] = { key = prev.key, title = prev.title, rows = mergeRows({}, prev.rows) }
    end
  end
  for _, s in ipairs(sections) do
    if not used[s.key] and s.key ~= "empty" then
      out[#out + 1] = s
    end
  end
  dpsNote(out)
  addShout(out) -- after the note: the shout line goes under it
  return out
end

-- Names of the API functions that returned secret values so far.
function Data.SecretApiNames()
  local names = {}
  for k, v in pairs(_G) do
    if type(v) == "function" and secretFns[v] then
      names[#names + 1] = k
    elseif type(v) == "table" and type(k) == "string" and k:match("^C_") then
      for k2, v2 in pairs(v) do
        if type(v2) == "function" and secretFns[v2] then
          names[#names + 1] = k .. "." .. tostring(k2)
        end
      end
    end
  end
  table.sort(names)
  return names
end
