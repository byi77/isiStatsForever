local _, ns = ...
local U = ns.Util
local call, str = U.call, U.str

-- The layer the player is on (user request 2026-12-05), shown in the title bar
-- next to the level. The game has no layer API: a creature's GUID is
-- Creature-0-[server]-[map]-[zoneUID]-[npc]-[spawn], and zoneUID is the same
-- for every creature of one layer and differs between layers. Read from the
-- target, the mouseover and the nameplates as they come into view. While no
-- layer is known, the first creature shows it (in game 2026-12-05 often only one
-- creature came in view: with nameplates off only target and mouseover read).
-- A change to another layer needs two different creatures that agree, so one
-- creature left over from the old layer does not flip it. Pets and totems carry the layer they
-- were made on: units the player controls do not count. Unknown after a
-- loading screen or a new zone until two creatures agree again.
local Layer = {}
ns.Layer = Layer

Layer.EVENTS = {
  PLAYER_TARGET_CHANGED = "target",
  UPDATE_MOUSEOVER_UNIT = "mouseover",
  NAME_PLATE_UNIT_ADDED = true, -- the unit is the event's first argument
  PLAYER_ENTERING_WORLD = false, -- forget
  ZONE_CHANGED_NEW_AREA = false,
}

local VOTES = 2 -- different creatures that must agree for a change
local VOTE_TTL = 30 -- seconds a reading for another layer stays counted

local current -- the zoneUID believed, or nil
local votes = {} -- [zoneUID] = { [guid] = GetTime() }
local last = "nothing read" -- the last reading, for /isistats debug
local reads = 0 -- units looked at since login

function Layer.Get()
  return current
end

function Layer.Reset()
  current = nil
  votes = {}
end

local function clock()
  return U.num(call(GetTime)) or 0
end

-- The zoneUID of a creature's GUID, or nil for a player, a pet, a secret.
function Layer.FromGUID(guid)
  guid = str(guid)
  if not guid then
    return nil
  end
  local kind, _, _, _, zone = strsplit("-", guid)
  if (kind ~= "Creature" and kind ~= "Vehicle") or not zone or not zone:find("^%d+$") then
    return nil
  end
  return zone
end

-- Reads one unit; true when the believed layer changed.
function Layer.Observe(unit)
  if type(unit) ~= "string" then
    return false
  end
  reads = reads + 1
  local raw = call(UnitGUID, unit)
  local guid = str(raw)
  local zone = Layer.FromGUID(guid)
  if not zone then
    last = unit .. ": " .. (U.isSecret(raw) and "secret" or tostring(guid)) .. " (no creature)"
    return false
  end
  if call(UnitPlayerControlled, unit) == true then
    last = unit .. ": " .. guid .. " (player controlled)"
    return false
  end
  last = unit .. ": " .. guid
  if zone == current then
    return false
  end
  local now = clock()
  local seen = votes[zone] or {}
  votes[zone] = seen
  seen[guid] = now
  local count = 0
  for g, t in pairs(seen) do
    if now - t > VOTE_TTL then
      seen[g] = nil
    else
      count = count + 1
    end
  end
  if current and count < VOTES then
    return false
  end
  current = zone
  votes = {}
  return true
end

-- One line for /isistats debug: the layer, the readings, the title text.
function Layer.Debug()
  local parts = {}
  for zone, seen in pairs(votes) do
    local n = 0
    for _ in pairs(seen) do
      n = n + 1
    end
    parts[#parts + 1] = zone .. "=" .. n
  end
  local frame = ns.UI.GetFrame()
  local text = frame and frame.layerText
  return string.format(
    "current %s, %d reads, last %s, votes {%s}, title %s %s",
    tostring(current),
    reads,
    last,
    table.concat(parts, " "),
    text and text.IsShown and (text:IsShown() and "shown" or "hidden") or "none",
    text and text.GetText and tostring(text:GetText()) or ""
  )
end

-- An event of Layer.EVENTS; true when the title needs a refresh.
function Layer.OnEvent(event, arg1)
  local what = Layer.EVENTS[event]
  if what == false then
    local had = current
    Layer.Reset()
    return had ~= nil
  elseif what == true then
    return Layer.Observe(arg1)
  elseif what then
    return Layer.Observe(what)
  end
  return false
end
