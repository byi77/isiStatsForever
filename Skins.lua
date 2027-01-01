local _, ns = ...
local C = ns.Colors
local W = ns.Widgets

-- Window skins: the graphite look (the palette as it is) or tinted glass with
-- slow moving light behind the list. A skin is data: palette overrides plus
-- layers. All movement is WoW animation groups on looping textures, played by
-- the game itself: no OnUpdate, no Lua work while the window is open.
-- The client has no blur, so "glass" is a translucent tint, a gloss at the top
-- and bright edges.
local Skins = {}
ns.Skins = Skins

local MEDIA = "Interface\\AddOns\\isiStatsForever\\media\\skin_"
local INSET = 2 -- the clip area stays inside the window's rounded corners (radius 6)
local GLOSS_H = 70
local SPARK_RISE = 170 -- px a spark travels
local SHEEN_W = 110

Skins.DEFAULT = "glass"
Skins.ORDER = { "graphite", "glass", "frost", "fel", "ember", "arcane" }

-- colors: overrides of palette tokens (Widgets.lua).
-- layers: { texture, color, alpha, period in px, x and y direction, seconds per period }
-- glow: light from the bottom edge that breathes { color, low alpha, high alpha, seconds }
-- sparks: { color, number, direction (1 up, -1 down), seconds }
-- sheen: a streak of light crosses the window { alpha, seconds between }
local SKINS = {
  graphite = {},
  glass = {
    colors = {
      bg = { 0.060, 0.075, 0.105, 0.74 },
      title = { 0.55, 0.68, 0.88, 0.14 },
      border = { 0.80, 0.90, 1, 0.34 },
      tile = { 0.16, 0.20, 0.27, 0.60 },
      tileEdge = { 1, 1, 1, 0.26 },
      gloss = { 1, 1, 1, 0.10 },
    },
    layers = { { "haze", { 0.70, 0.82, 1 }, 0.10, 360, 1, 0, 70 } },
    sheen = { 0.10, 9 },
  },
  frost = {
    colors = {
      bg = { 0.030, 0.085, 0.125, 0.80 },
      title = { 0.36, 0.72, 1, 0.18 },
      border = { 0.60, 0.88, 1, 0.48 },
      section = { 0.60, 0.80, 0.94 },
      tile = { 0.085, 0.185, 0.275, 0.62 },
      tileEdge = { 0.75, 0.94, 1, 0.42 },
      gloss = { 0.75, 0.93, 1, 0.13 },
      bar = { 0.40, 0.80, 1, 0.9 },
      hover = { 0.45, 0.82, 1, 0.13 },
    },
    layers = {
      { "haze", { 0.35, 0.72, 1 }, 0.17, 340, 1, 0, 55 },
      { "veins", { 0.70, 0.93, 1 }, 0.13, 260, -1, -1, 90 },
    },
    glow = { { 0.30, 0.70, 1 }, 0.07, 0.16, 5 },
    sparks = { { 0.88, 0.97, 1 }, 9, -1, 11 },
    sheen = { 0.14, 8 },
  },
  fel = {
    colors = {
      bg = { 0.030, 0.080, 0.036, 0.82 },
      title = { 0.38, 0.95, 0.25, 0.15 },
      border = { 0.52, 1, 0.36, 0.42 },
      section = { 0.66, 0.84, 0.62 },
      tile = { 0.085, 0.180, 0.095, 0.62 },
      tileEdge = { 0.66, 1, 0.48, 0.38 },
      gloss = { 0.70, 1, 0.60, 0.09 },
      bar = { 0.38, 0.86, 0.26, 0.9 },
      hover = { 0.45, 1, 0.30, 0.11 },
    },
    layers = {
      { "haze", { 0.20, 0.70, 0.14 }, 0.16, 320, 0, 1, 34 },
      { "flame", { 0.45, 1, 0.22 }, 0.14, 280, 0, 1, 15 },
    },
    glow = { { 0.32, 1, 0.14 }, 0.08, 0.19, 3.2 },
    sparks = { { 0.70, 1, 0.40 }, 9, 1, 6 },
  },
  ember = {
    colors = {
      bg = { 0.090, 0.038, 0.026, 0.82 },
      title = { 1, 0.45, 0.16, 0.16 },
      border = { 1, 0.60, 0.32, 0.44 },
      section = { 0.92, 0.74, 0.62 },
      tile = { 0.225, 0.105, 0.070, 0.64 },
      tileEdge = { 1, 0.74, 0.46, 0.40 },
      gloss = { 1, 0.82, 0.66, 0.09 },
      bar = { 1, 0.50, 0.18, 0.9 },
      hover = { 1, 0.55, 0.22, 0.12 },
    },
    layers = {
      { "haze", { 0.85, 0.24, 0.07 }, 0.18, 320, 0, 1, 38 },
      { "flame", { 1, 0.48, 0.12 }, 0.15, 300, 0, 1, 17 },
    },
    glow = { { 1, 0.34, 0.06 }, 0.10, 0.24, 3.6 },
    sparks = { { 1, 0.72, 0.32 }, 11, 1, 6.5 },
  },
  arcane = {
    colors = {
      bg = { 0.070, 0.040, 0.115, 0.82 },
      title = { 0.66, 0.42, 1, 0.18 },
      border = { 0.78, 0.60, 1, 0.46 },
      section = { 0.78, 0.70, 0.95 },
      tile = { 0.155, 0.100, 0.255, 0.62 },
      tileEdge = { 0.88, 0.76, 1, 0.40 },
      gloss = { 0.90, 0.80, 1, 0.11 },
      bar = { 0.66, 0.44, 1, 0.9 },
      hover = { 0.70, 0.48, 1, 0.13 },
    },
    layers = {
      { "haze", { 0.52, 0.22, 1 }, 0.19, 330, 1, 1, 50 },
      { "veins", { 0.88, 0.52, 1 }, 0.14, 290, -1, 0, 36 },
    },
    glow = { { 0.56, 0.24, 1 }, 0.08, 0.19, 4.2 },
    sparks = { { 0.92, 0.80, 1 }, 8, 1, 9 },
    sheen = { 0.10, 10 },
  },
}

function Skins.Valid(id)
  return SKINS[id] ~= nil
end

-- ---------------------------------------------------------------- palette

local base = {} -- the palette's own values of every token a skin overrides
for _, skin in pairs(SKINS) do
  for token in pairs(skin.colors or {}) do
    local c = C[token]
    base[token] = base[token] or { c[1], c[2], c[3], c[4] }
  end
end

-- Written in place: painted pieces keep a reference to their palette color.
local function applyPalette(skin)
  for token, own in pairs(base) do
    local from = skin.colors and skin.colors[token] or own
    local c = C[token]
    c[1], c[2], c[3], c[4] = from[1], from[2], from[3], from[4]
  end
end

-- ---------------------------------------------------------------- layers

local owner -- the window
local built = {} -- skin id -> { frame, groups, tiled }, built when first worn
local current, motion, strength = Skins.DEFAULT, true, 1

local function gradient(tex, c, bottom, top)
  tex:SetTexture(W.WHITE)
  tex:SetGradient("VERTICAL", CreateColor(c[1], c[2], c[3], bottom), CreateColor(c[1], c[2], c[3], top))
end

local function light(parent, sublevel, file, color, alpha)
  local tex = parent:CreateTexture(nil, "ARTWORK", nil, sublevel)
  if file then
    tex:SetTexture(MEDIA .. file, "REPEAT", "REPEAT")
    tex:SetVertexColor(color[1], color[2], color[3], alpha)
  end
  tex:SetBlendMode("ADD")
  return tex
end

local function newGroup(art, tex, looping)
  local group = tex:CreateAnimationGroup()
  group:SetLooping(looping or "REPEAT")
  art.groups[#art.groups + 1] = group
  return group
end

local function move(group, order, x, y, seconds)
  local anim = group:CreateAnimation("Translation")
  anim:SetOrder(order)
  anim:SetOffset(x, y)
  anim:SetDuration(seconds)
  return anim
end

local function fade(group, order, from, to, seconds)
  local anim = group:CreateAnimation("Alpha")
  anim:SetOrder(order)
  anim:SetFromAlpha(from)
  anim:SetToAlpha(to)
  anim:SetDuration(seconds)
  return anim
end

-- A seamless texture one period larger than the window on every side: moved by
-- exactly one period it looks the same, so the loop has no visible jump.
local function addLayer(art, index, spec)
  local period = spec[4]
  local tex = light(art.frame, index, spec[1], spec[2], spec[3])
  tex:SetPoint("TOPLEFT", -period, period)
  tex:SetPoint("BOTTOMRIGHT", period, -period)
  art.tiled[#art.tiled + 1] = { tex = tex, period = period }
  move(newGroup(art, tex), 1, spec[5] * period, spec[6] * period, spec[7])
end

local function fitLayers(art)
  local w, h = art.frame:GetWidth(), art.frame:GetHeight()
  for _, layer in ipairs(art.tiled) do
    layer.tex:SetTexCoord(0, w / layer.period + 2, 0, h / layer.period + 2)
  end
end

local function addGlow(art, spec)
  local tex = light(art.frame, 3)
  tex:SetPoint("BOTTOMLEFT")
  tex:SetPoint("BOTTOMRIGHT")
  tex:SetHeight(90)
  gradient(tex, spec[1], 1, 0)
  tex:SetAlpha(spec[2])
  local anim = fade(newGroup(art, tex, "BOUNCE"), 1, spec[2], spec[3], spec[4])
  anim:SetSmoothing("IN_OUT")
end

-- Fixed places and speeds (no random numbers): spread by steps that do not repeat soon.
local function addSparks(art, spec)
  local color, count, dir, seconds = spec[1], spec[2], spec[3], spec[4]
  local width = owner:GetWidth() - 2 * INSET
  for i = 1, count do
    local size = 3 + (i * 5) % 4
    local tex = light(art.frame, 4, "spark", color, 1)
    tex:SetSize(size, size)
    local x = (i * 0.618 % 1) * (width - 12) + 6
    tex:SetPoint("CENTER", art.frame, dir > 0 and "BOTTOMLEFT" or "TOPLEFT", x, dir * ((i * 37) % 60 - 6))
    tex:SetAlpha(0)
    local time = seconds * (0.75 + (i * 0.381 % 1) * 0.6)
    local drift = ((i * 7) % 5 - 2) * 6
    local group = newGroup(art, tex)
    move(group, 1, drift * 0.4, dir * SPARK_RISE * 0.3, time * 0.3)
    fade(group, 1, 0, 0.9, time * 0.3)
    move(group, 2, -drift, dir * SPARK_RISE * 0.7, time * 0.7)
    fade(group, 2, 0.9, 0, time * 0.7)
  end
end

local function addSheen(art, spec)
  local tex = light(art.frame, 5, "sheen", { 1, 1, 1 }, spec[1])
  tex:SetWidth(SHEEN_W)
  tex:SetPoint("TOPRIGHT", art.frame, "TOPLEFT", 0, 0)
  tex:SetPoint("BOTTOMRIGHT", art.frame, "BOTTOMLEFT", 0, 0)
  local group = newGroup(art, tex)
  move(group, 1, owner:GetWidth() + SHEEN_W, 0, 2.6)
  move(group, 2, 0, 0, spec[2])
end

local function play(art)
  for _, group in ipairs(art.groups) do
    if not motion then
      group:Stop()
    elseif not group:IsPlaying() then
      group:Play()
    end
  end
end

local function build(skin)
  local art = { groups = {}, tiled = {} }
  local f = CreateFrame("Frame", nil, owner)
  art.frame = f
  f:SetPoint("TOPLEFT", INSET, -INSET)
  f:SetPoint("BOTTOMRIGHT", -INSET, INSET)
  f:SetFrameLevel(owner:GetFrameLevel() + 1) -- under the title bar and the list
  f:SetClipsChildren(true)
  -- Clipping cuts child frames: the textures sit in one.
  local inner = CreateFrame("Frame", nil, f)
  inner:SetAllPoints()
  inner:SetFrameLevel(owner:GetFrameLevel() + 1)
  art.clip, art.frame = f, inner
  for i, spec in ipairs(skin.layers) do
    addLayer(art, i, spec)
  end
  if skin.glow then
    addGlow(art, skin.glow)
  end
  if skin.sparks then
    addSparks(art, skin.sparks)
  end
  if skin.sheen then
    addSheen(art, skin.sheen)
  end
  local gloss = inner:CreateTexture(nil, "ARTWORK", nil, 6)
  gloss:SetPoint("TOPLEFT")
  gloss:SetPoint("TOPRIGHT")
  gloss:SetHeight(GLOSS_H)
  gradient(gloss, skin.colors.gloss, 0, skin.colors.gloss[4])
  inner:SetScript("OnSizeChanged", function()
    fitLayers(art)
  end)
  -- A hidden window does not play its animations: start them again.
  inner:SetScript("OnShow", function()
    play(art)
  end)
  fitLayers(art)
  return art
end

local function wear()
  if not owner then
    return
  end
  local skin = SKINS[current]
  if skin.layers and not built[current] then
    built[current] = build(skin)
  end
  for id, art in pairs(built) do
    art.clip:SetShown(id == current)
    if id == current then
      art.clip:SetAlpha(strength)
      play(art)
    end
  end
end

-- ---------------------------------------------------------------- API

-- The window the layers belong to (UI.Create).
function Skins.Attach(frame)
  owner = frame
  wear()
end

-- Palette and layers of a skin; an unknown id is the default. The
-- caller repaints the window (UI.SetSkin).
function Skins.Apply(id, moving)
  current = SKINS[id] and id or Skins.DEFAULT
  motion = moving and true or false
  applyPalette(SKINS[current])
  wear()
end

-- Background opacity 0..1: the layers fade with the window.
function Skins.SetStrength(a)
  strength = a
  local art = built[current]
  if art then
    art.clip:SetAlpha(a)
  end
end

-- A palette color as the skin `id` shows it (the samples in the settings).
function Skins.Color(id, token)
  local skin = SKINS[id]
  return skin and skin.colors and skin.colors[token] or base[token] or C[token]
end

-- For the tests: the skin worn now and its layers (nil for graphite).
function Skins.Current()
  return current, built[current]
end
