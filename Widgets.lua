local _, ns = ...

-- Shared look for everything drawn on screen: palette, fonts, rounded boxes,
-- the alert card and tooltip hints. Used by UI.lua (window), Alerts.lua (screen
-- warnings) and FlightBar.lua. It knows nothing of the window or its data.
local W = {}
ns.Widgets = W

-- isiLive "modern" look: graphite surface, hairline border, cool accent,
-- dimmed labels so the values carry the weight.
local C = {
  bg = { 0.043, 0.047, 0.060, 0.94 },
  title = { 0.090, 0.098, 0.122, 0.95 },
  border = { 0.62, 0.72, 0.86, 0.16 },
  heading = { 0.96, 0.97, 1 },
  section = { 0.60, 0.67, 0.78 },
  sectionBg = { 0.105, 0.115, 0.145, 0.85 },
  label = { 0.70, 0.74, 0.82 },
  value = { 0.96, 0.97, 1 },
  alt = { 1, 1, 1, 0.028 },
  hover = { 0.3, 0.65, 1, 0.10 },
  accent = { 0.46, 0.72, 1.0 },
  good = { 0.45, 0.85, 0.45 },
  warn = { 1, 0.82, 0.18 },
  bad = { 1, 0.42, 0.38 },
  dim = { 0.44, 0.51, 0.62 },
  close = { 1, 0.35, 0.35 },
  brand = { 0.118, 0.565, 1 }, -- the blue of "Stats" in the name (#1e90ff)
  brandMuted = { 0.541, 0.588, 0.659 }, -- "Forever" in the name (#8a96a8)
  track = { 0.20, 0.23, 0.29, 0.9 }, -- slider track (settings page)
  bar = { 0.30, 0.62, 1.0, 0.85 },
  barTrack = { 1, 1, 1, 0.06 },
  shadow = { 0, 0, 0 },
  tile = { 0.150, 0.188, 0.248, 0.95 }, -- graphite with 12 % accent: the key value cards stand out
  chip = { 1, 1, 1, 0.06 }, -- neutral pill
  tileEdge = { 1, 1, 1, 0 }, -- light line on top of a card, glass skins only (Skins.lua)
  gloss = { 1, 1, 1, 0 }, -- gloss at the window's top, glass skins only
  alertBg = { 0.043, 0.047, 0.060, 0.82 },
  -- Resistance schools in the combined row (fire, nature, frost, shadow, arcane).
  resFire = { 1, 0.55, 0.30 },
  resNature = { 0.50, 0.85, 0.45 },
  resFrost = { 0.50, 0.78, 1 },
  resShadow = { 0.72, 0.56, 1 },
  resArcane = { 0.90, 0.88, 1 },
}
ns.Colors = C

local WHITE = "Interface\\Buttons\\WHITE8X8"

-- Rounded window (from isiLive's modern design): quarter-circle corner
-- textures mirrored with SetTexCoord, plain rectangles in between, a hairline
-- ring and a soft drop shadow that follows the rounding.
local MEDIA = "Interface\\AddOns\\isiStatsForever\\media\\"
local CORNER_DISC = MEDIA .. "corner_disc"
local CORNER_RING = MEDIA .. "corner_ring6"
local CORNER_SHADOW = MEDIA .. "corner_shadow"
-- Roboto (SIL OFL 1.1, media/fonts/OFL.txt): all digits the same width, so the
-- numbers line up. Falls back to the game fonts when it cannot be loaded.
local FONT_REGULAR = MEDIA .. "fonts\\Roboto-Regular.ttf"
local FONT_MEDIUM = MEDIA .. "fonts\\Roboto-Medium.ttf"
local RADIUS = 6 -- corner_ring6 is drawn for this radius
local CORNER_COORDS = {
  TOPLEFT = { 0, 1, 0, 1 },
  TOPRIGHT = { 1, 0, 0, 1 },
  BOTTOMLEFT = { 0, 1, 1, 0 },
  BOTTOMRIGHT = { 1, 0, 1, 0 },
}

local function rgba(c, a)
  return c[1], c[2], c[3], (c[4] or 1) * a
end

local function isSecret(v)
  return type(issecretvalue) == "function" and issecretvalue(v) or false
end

local function setColor(fs, key, fallback)
  local c = C[key or fallback] or C[fallback]
  fs:SetTextColor(c[1], c[2], c[3])
end

-- ---------------------------------------------------------------- fonts

-- Font objects per role. "modern": the shipped Roboto; otherwise (or when the
-- file cannot be loaded) the game's own font objects.
local GAME_FONTS = {
  row = "GameFontHighlightSmall",
  header = "GameFontNormalSmall",
  pill = "GameFontHighlightSmall",
  tileLabel = "GameFontHighlightSmall",
  tileLabelSmall = "GameFontHighlightSmall",
  tileValue = "GameFontHighlightLarge",
  tileValueSmall = "GameFontHighlight",
  alert = "GameFontHighlightLarge",
  alertBig = "GameFontHighlightLarge",
  icon = "GameFontHighlightSmall",
  iconCaption = "GameFontHighlight",
  banner = "GameFontNormalHuge",
  optTitle = "GameFontNormalLarge",
  optText = "GameFontHighlight",
  optSmall = "GameFontHighlightSmall",
}
local MODERN_SPECS = {
  row = { FONT_REGULAR, 11.5 },
  header = { FONT_MEDIUM, 10 },
  pill = { FONT_MEDIUM, 10.5 },
  tileLabel = { FONT_REGULAR, 10 },
  tileLabelSmall = { FONT_REGULAR, 9 }, -- a label that does not fit its tile
  tileValue = { FONT_MEDIUM, 16 },
  -- four tiles (user report 2026-12-15: "13.21%" was cut): 47 px room, the
  -- widest value "13.21%" is 46 px at 13 (Roboto Medium + 8 %)
  tileValueSmall = { FONT_MEDIUM, 13 },
  alert = { FONT_MEDIUM, 15 }, -- screen alert cards
  icon = { FONT_MEDIUM, 11 }, -- names under the icon row
  iconCaption = { FONT_MEDIUM, 13 }, -- lines over the icon row
  alertBig = { FONT_MEDIUM, 18 }, -- low health and mana card
  banner = { FONT_MEDIUM, 28 }, -- combat start / end
  optTitle = { FONT_MEDIUM, 17 }, -- settings window (Options.lua)
  optText = { FONT_REGULAR, 13 },
  optSmall = { FONT_REGULAR, 11 },
}
local modernFonts -- role -> font object, false when the font did not load
local fonts = GAME_FONTS

local function loadModernFonts()
  if modernFonts ~= nil then
    return modernFonts
  end
  modernFonts = false
  if type(CreateFont) ~= "function" then
    return false
  end
  local made = {}
  for role, spec in pairs(MODERN_SPECS) do
    local font = CreateFont("IsiStatsFont_" .. role)
    if not font then
      return false
    end
    -- SetFont returns false when the file cannot be read.
    if font:SetFont(spec[1], spec[2], "") == false or not font:GetFont() then
      return false -- the file is missing: keep the game fonts
    end
    font:SetShadowOffset(1, -1)
    font:SetShadowColor(0, 0, 0, 0.75)
    made[role] = font
  end
  modernFonts = made
  return made
end

-- Switches the fonts and returns the table in use (role -> font object).
local function useFonts(modern)
  fonts = modern and loadModernFonts() or GAME_FONTS
  return fonts
end

-- The font object of a role right now.
function W.Font(role)
  return fonts[role]
end

-- ---------------------------------------------------------------- boxes

-- Rounded box on `owner` (any frame): quarter-circle corners plus three
-- rectangles, one color. Pills, tiles, the level badge, alert backings.
-- topOnly: square corners at the bottom (a title band).
local function newBox(owner, layer, sublevel, r, topOnly)
  local box = { parts = {} }
  local corners = CORNER_COORDS
  if topOnly then
    corners = { TOPLEFT = CORNER_COORDS.TOPLEFT, TOPRIGHT = CORNER_COORDS.TOPRIGHT }
  end
  for corner, coords in pairs(corners) do
    local tex = owner:CreateTexture(nil, layer, nil, sublevel)
    tex:SetTexture(CORNER_DISC)
    tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    tex:SetSize(r, r)
    tex:SetPoint(corner, owner, corner, 0, 0)
    box.parts[#box.parts + 1] = { tex = tex, corner = true }
  end
  local function rect(p1, x1, y1, p2, x2, y2, height)
    local tex = owner:CreateTexture(nil, layer, nil, sublevel)
    tex:SetPoint(p1, owner, p1, x1, y1)
    tex:SetPoint(p2, owner, p2, x2, y2)
    if height then
      tex:SetHeight(height)
    end
    box.parts[#box.parts + 1] = { tex = tex }
  end
  rect("TOPLEFT", r, 0, "TOPRIGHT", -r, 0, r)
  if not topOnly then
    rect("BOTTOMLEFT", r, 0, "BOTTOMRIGHT", -r, 0, r)
  end
  rect("TOPLEFT", 0, -r, "BOTTOMRIGHT", 0, topOnly and 0 or r)
  function box.SetColor(_, c, alpha)
    local a = alpha or c[4] or 1
    for _, part in ipairs(box.parts) do
      if part.corner then
        part.tex:SetVertexColor(c[1], c[2], c[3], a)
      else
        part.tex:SetColorTexture(c[1], c[2], c[3], a)
      end
    end
  end
  return box
end

-- One-unit rounded outline on `owner` (radius RADIUS, the ring texture's).
local function newRing(owner, layer, sublevel)
  local ring = { parts = {} }
  local r = RADIUS
  for corner, coords in pairs(CORNER_COORDS) do
    local tex = owner:CreateTexture(nil, layer, nil, sublevel)
    tex:SetTexture(CORNER_RING)
    tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    tex:SetSize(r, r)
    tex:SetPoint(corner, owner, corner, 0, 0)
    ring.parts[#ring.parts + 1] = { tex = tex, corner = true }
  end
  local edges = {
    { "TOPLEFT", r, 0, "TOPRIGHT", -r, 0, nil, 1 },
    { "BOTTOMLEFT", r, 0, "BOTTOMRIGHT", -r, 0, nil, 1 },
    { "TOPLEFT", 0, -r, "BOTTOMLEFT", 0, r, 1, nil },
    { "TOPRIGHT", 0, -r, "BOTTOMRIGHT", 0, r, 1, nil },
  }
  for _, e in ipairs(edges) do
    local tex = owner:CreateTexture(nil, layer, nil, sublevel)
    tex:SetPoint(e[1], owner, e[1], e[2], e[3])
    tex:SetPoint(e[4], owner, e[4], e[5], e[6])
    if e[7] then
      tex:SetWidth(e[7])
    else
      tex:SetHeight(e[8])
    end
    ring.parts[#ring.parts + 1] = { tex = tex }
  end
  ring.SetColor = function(_, c, alpha)
    local a = alpha or c[4] or 1
    for _, part in ipairs(ring.parts) do
      if part.corner then
        part.tex:SetVertexColor(c[1], c[2], c[3], a)
      else
        part.tex:SetColorTexture(c[1], c[2], c[3], a)
      end
    end
  end
  return ring
end

-- ---------------------------------------------------------------- alert cards

-- Screen alerts and the low health / mana warning share one calm card
-- (user request 2026-12-07: nicer, never aggressive): graphite body with a
-- faint tint and a hairline ring in the alert's color, a soft shadow, a small
-- colored dot with a halo on the left, the text in the value color (the color
-- only marks, it does not shout) and a hairline at the bottom that runs down
-- while the alert is on screen.
local CARD_PAD = 14
local CARD_DOT = 8
local CARD_HALO = 18
local CARD_DOT_GAP = 10
local CARD_SHADOW = 4 -- px the shadow reaches out (more below)
local CARD_TINT = 0.10
local CARD_RING = 0.38
local CARD_HALO_ALPHA = 0.22
local CARD_BAR_ALPHA = 0.55

local function circle(owner, size)
  local f = CreateFrame("Frame", nil, owner)
  f:SetSize(size, size)
  f.box = newBox(f, "ARTWORK", 0, size / 2)
  return f
end

-- height: of the body; font: role in `fonts`.
local function newCard(parent, height, font)
  local card = CreateFrame("Frame", nil, parent)
  card:SetHeight(height + CARD_SHADOW * 2)
  card:EnableMouse(false)
  card.font = font
  card.shadow = newBox(card, "BACKGROUND", -8, RADIUS + CARD_SHADOW)
  card.shadow:SetColor(C.shadow, 0.28)
  local body = CreateFrame("Frame", nil, card)
  body:SetPoint("TOPLEFT", CARD_SHADOW, -CARD_SHADOW + 1)
  body:SetPoint("BOTTOMRIGHT", -CARD_SHADOW, CARD_SHADOW + 1)
  card.body = body
  card.bg = newBox(body, "BACKGROUND", 0, RADIUS)
  card.tint = newBox(body, "BACKGROUND", 1, RADIUS)
  card.ring = newRing(body, "BORDER", 0)
  card.halo = circle(body, CARD_HALO)
  card.halo:SetPoint("CENTER", body, "LEFT", CARD_PAD + CARD_DOT / 2, 0)
  card.dot = circle(body, CARD_DOT)
  card.dot:SetPoint("CENTER", card.halo, "CENTER", 0, 0)
  card.bar = body:CreateTexture(nil, "ARTWORK")
  card.bar:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", RADIUS, 1)
  card.bar:SetHeight(1)
  card.text = body:CreateFontString(nil, "OVERLAY")
  card.text:SetFontObject(fonts[font])
  card.text:SetPoint("LEFT", body, "LEFT", CARD_PAD + CARD_DOT + CARD_DOT_GAP, 0)
  return card
end

local function paintCard(card, colorKey)
  local c = C[colorKey or "bad"] or C.bad
  card.bg:SetColor(C.alertBg)
  card.tint:SetColor(c, CARD_TINT)
  card.ring:SetColor(c, CARD_RING)
  card.dot.box:SetColor(c, 1)
  card.halo.box:SetColor(c, CARD_HALO_ALPHA)
  card.bar:SetColorTexture(c[1], c[2], c[3], CARD_BAR_ALPHA)
  setColor(card.text, "value")
end

-- Text and width; the font follows the window's font setting.
local function labelCard(card, text)
  card.text:SetFontObject(fonts[card.font])
  card.text:SetText(text)
  local w = card.text:GetStringWidth() or 200
  card.innerW = math.floor(w + 2 * CARD_PAD + CARD_DOT + CARD_DOT_GAP + 0.5)
  card:SetWidth(card.innerW + CARD_SHADOW * 2)
end

-- share: 0..1 of the bottom hairline still to run; nil hides it.
local function cardBar(card, share)
  if not share or share <= 0 then
    card.bar:Hide()
    return
  end
  card.bar:SetWidth(math.max(1, ((card.innerW or 200) - 2 * RADIUS) * share))
  card.bar:Show()
end

local function smooth(t)
  t = math.max(0, math.min(1, t))
  return t * t * (3 - 2 * t)
end

local function hex(c)
  local function byte(v)
    return math.floor(v * 255 + 0.5)
  end
  return string.format("%02x%02x%02x", byte(c[1]), byte(c[2]), byte(c[3]))
end

-- Key and mouse hints in a tooltip (user request 2026-12-06): one hint per
-- line "Keys: what it does"; the keys in the accent color, the rest as label.
local function addHints(tooltip, text)
  for line in string.gmatch(text, "[^\n]+") do
    local keys, rest = line:match("^(.-):%s*(.+)$")
    if keys then
      tooltip:AddLine(
        string.format("|cff%s%s:|r %s", hex(C.accent), keys, rest),
        C.label[1],
        C.label[2],
        C.label[3],
        true
      )
    else
      tooltip:AddLine(line, C.label[1], C.label[2], C.label[3], true)
    end
  end
end

-- ---------------------------------------------------------------- exports

W.WHITE, W.RADIUS = WHITE, RADIUS
W.CORNER_DISC, W.CORNER_RING, W.CORNER_SHADOW = CORNER_DISC, CORNER_RING, CORNER_SHADOW
W.CORNER_COORDS = CORNER_COORDS
W.GAME_FONTS, W.UseFonts = GAME_FONTS, useFonts
W.rgba = rgba
W.isSecret = isSecret
W.setColor = setColor
W.newBox = newBox
W.newRing = newRing
W.newCard = newCard
W.paintCard = paintCard
W.labelCard = labelCard
W.cardBar = cardBar
W.circle = circle
W.smooth = smooth
W.hex = hex
W.addHints = addHints
