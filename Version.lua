local _, ns = ...
local L = ns.L
local U = ns.Util
local call, num, isSecret = U.call, U.num, U.isSecret

-- New version notice (user request 2026-12-31): players with this addon tell
-- each other their version through hidden addon messages in the guild and the
-- group; who hears of a newer one gets a chat line and a short blue card, once
-- a day per version. An addon cannot ask CurseForge, so the version number has
-- to stand for "is on CurseForge": it only rises with a release (CLAUDE.md,
-- "Releases and commits").
local Version = {}
ns.Version = Version

local PREFIX = "isiStatsF" -- at most 16 characters; never rename it
local LOGIN_WAIT = 10 -- the guild and the group are not known right at login
local JOIN_WAIT = 4
local ANSWER_MIN, ANSWER_MAX = 2, 8 -- an answer waits a random time, so only one of many answers
local SEND_GAP = 60 -- seconds between two messages to the same channel
local RETRY = 60 -- the game refused (lockdown, throttle)
local CARD_SECONDS = 6
local CHANNELS = { GUILD = true, PARTY = true, RAID = true, INSTANCE_CHAT = true }
local CATEGORY_HOME, CATEGORY_INSTANCE = 1, 2 -- LE_PARTY_CATEGORY_*

local sentAt = {} -- channel -> GetTime() of the last message
local queued = {} -- channel -> true while a message waits
local heard = {} -- channel -> the newest version said there since the answer was queued

local function clock()
  return num(call(GetTime)) or 0
end

local function after(seconds, fn)
  if type(C_Timer) == "table" and C_Timer.After then
    C_Timer.After(seconds, fn)
  end
end

-- "0.15.45" -> { 0, 15, 45 }; nil for anything else.
local function parse(text)
  if isSecret(text) or type(text) ~= "string" then
    return nil
  end
  local a, b, c = text:match("^(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)$")
  if not a then
    return nil
  end
  return { tonumber(a), tonumber(b), tonumber(c) }
end

-- 1: a is newer, -1: b is newer, 0: the same.
local function compare(a, b)
  for i = 1, 3 do
    if a[i] ~= b[i] then
      return a[i] > b[i] and 1 or -1
    end
  end
  return 0
end

local function own()
  return parse(ns.ErrorLog.Version())
end

-- The channels the player can write to right now.
local function openChannels()
  local list = {}
  if call(IsInGuild) == true then
    list[#list + 1] = "GUILD"
  end
  if call(IsInRaid, CATEGORY_HOME) == true then
    list[#list + 1] = "RAID"
  elseif call(IsInGroup, CATEGORY_HOME) == true then
    list[#list + 1] = "PARTY"
  end
  if call(IsInGroup, CATEGORY_INSTANCE) == true then
    list[#list + 1] = "INSTANCE_CHAT"
  end
  return list
end

local function isOpen(channel)
  for _, name in ipairs(openChannels()) do
    if name == channel then
      return true
    end
  end
  return false
end

local queue -- below

local function send(channel)
  queued[channel] = nil
  local version = own()
  if not version or not ns.GetVersionCheck() or not isOpen(channel) then
    return
  end
  local chat = type(C_ChatInfo) == "table" and C_ChatInfo or {}
  local result = "lockdown"
  if not ns.IsInFight() and call(chat.InChatMessagingLockdown) ~= true then
    result = call(chat.SendAddonMessage, PREFIX, "V:" .. table.concat(version, "."), channel)
  end
  ns.Log.Add("version", "send", "channel", channel, "result", result)
  if result == 0 or result == true then -- Enum.SendAddonMessageResult.Success
    sentAt[channel] = clock()
  elseif result ~= nil then
    queue(channel, RETRY)
  end
end

-- answer: only sent if nobody else named this version (or a newer one) first.
function queue(channel, wait, answer)
  if queued[channel] then
    return
  end
  queued[channel] = true
  heard[channel] = nil
  local gap = sentAt[channel] and sentAt[channel] + SEND_GAP - clock() or 0
  after(math.max(wait, gap), function()
    local mine = own()
    if answer and mine and heard[channel] and compare(heard[channel], mine) >= 0 then
      queued[channel] = nil
      return
    end
    send(channel)
  end)
end

local function announce(wait, groupOnly)
  if not ns.GetVersionCheck() then
    return
  end
  after(wait, function()
    for _, channel in ipairs(openChannels()) do
      if not (groupOnly and channel == "GUILD") then
        queue(channel, 0)
      end
    end
  end)
end

local function notice(text)
  local today = type(date) == "function" and date("%Y-%m-%d") or "?"
  local told = IsiStatsDB.versionTold
  if type(told) == "table" and told.version == text and told.day == today then
    return
  end
  IsiStatsDB.versionTold = { version = text, day = today }
  print(U.chatPrefix() .. ": " .. string.format(L.VERSION_NEW_FMT, text, ns.ErrorLog.Version()))
  ns.UI.SetAlert("version", string.format(L.VERSION_NEW_CARD_FMT, text), true, "accent")
  after(CARD_SECONDS, function()
    ns.UI.SetAlert("version", nil)
  end)
end

function Version.OnMessage(prefix, message, channel)
  if isSecret(prefix) or isSecret(message) or isSecret(channel) then
    return
  end
  if prefix ~= PREFIX or not CHANNELS[channel] or type(message) ~= "string" or not ns.GetVersionCheck() then
    return
  end
  local mine, other = own(), parse(message:match("^V:(.+)$"))
  if not mine or not other or other[1] > mine[1] + 1 then
    return -- not a version, or a made-up one
  end
  if not heard[channel] or compare(other, heard[channel]) > 0 then
    heard[channel] = other
  end
  local order = compare(other, mine)
  ns.Log.Add("version", "heard", "channel", channel, "version", table.concat(other, "."), "order", order)
  if order > 0 then
    notice(table.concat(other, "."))
  elseif order < 0 then
    queue(channel, math.random(ANSWER_MIN * 10, ANSWER_MAX * 10) / 10, true)
  end
end

-- Switched on in the settings: say it now.
function Version.Announce()
  announce(0)
end

-- PLAYER_LOGIN (Core).
function Version.Setup()
  if Version.frame then
    return
  end
  local chat = type(C_ChatInfo) == "table" and C_ChatInfo or {}
  call(chat.RegisterAddonMessagePrefix, PREFIX)
  local frame = CreateFrame("Frame")
  Version.frame = frame
  pcall(frame.RegisterEvent, frame, "CHAT_MSG_ADDON")
  pcall(frame.RegisterEvent, frame, "GROUP_JOINED")
  frame:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_ADDON" then
      Version.OnMessage(...)
    else
      announce(JOIN_WAIT, true) -- who joins says it; the others only answer an older one
    end
  end)
  announce(LOGIN_WAIT)
end
