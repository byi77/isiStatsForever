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
    labelColor = "dim",
    color = "dim",
    tip = L.STALE_TIP .. (row.tip and ("\n\n" .. row.tip) or ""),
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

-- The stale melee attack power plus what the shout changed since the snapshot.
local function addShout(sections)
  if snapshotShout == nil then
    return
  end
  local now = shoutAP()
  if now == nil or now == snapshotShout then
    return
  end
  local delta = now - snapshotShout
  for _, s in ipairs(sections) do
    for _, r in ipairs(s.key == "melee" and s.rows or {}) do
      local v = r.key == "m_ap" and r.stale and tonumber(r.value)
      if v then
        r.value = tostring(v + delta)
        r.tip = (r.tip or "") .. "\n\n" .. string.format(L.STALE_SHOUT_FMT, string.format("%+d", delta))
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
  addShout(out)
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
