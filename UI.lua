local _, ns = ...
local L = ns.L
local C = ns.Colors
local W = ns.Widgets
local rgba, isSecret, setColor, hex, addHints = W.rgba, W.isSecret, W.setColor, W.hex, W.addHints
local newBox, WHITE, RADIUS = W.newBox, W.WHITE, W.RADIUS
local CORNER_DISC, CORNER_RING, CORNER_SHADOW = W.CORNER_DISC, W.CORNER_RING, W.CORNER_SHADOW
local CORNER_COORDS = W.CORNER_COORDS

local CHIP_ALPHA = 0.16 -- tint of a colored pill
-- Key value cards keep at least this opacity when the window background is
-- turned down (user decision 2026-12-06: at 30 % they were no longer cards).
local TILE_MIN_ALPHA = 0.6
local WIDTH = 270
local PAD = 8
local TITLE_H = 22
local HEADER_H = 20
local ROW_H = 15
local ROW_H_SPACIOUS = 18
local SECTION_GAP = 4
local TEXT_X = 6 -- text inset inside a row
local INDENT = 10 -- label inset behind the "equipped" dot
local TILE_H = 34
local TILE_GAP = 6
local PILL_H = 16
local PILL_GAP = 4
local PILL_PAD = 7
local GRIP_SIZE = 14
local SHADOW_SIZE = 7
local SHADOW_ALPHA = 0.2

-- Skill rows use fixed right-aligned columns so the numbers line up:
-- [label ........ ] [not a full hit] [bonus] [current / max]
local COL_VALUE = 64
local COL_BONUS = 26
local COL_PCT = 34 -- the percentage sits in a pill of this width
local PCT_PILL_H = 13
local COL_GAP = 4
local BAR_HEIGHT = 3
local BAR_ROOM = 3 -- extra row height for a row with a bar
local MIN_SCALE, MAX_SCALE = 0.5, 2
local MIN_VIEW_H = 60 -- smallest visible list height when the height is dragged
local WHEEL_STEP = 3 * ROW_H -- pixels per mouse wheel notch

-- Value fade-in when a shown value changes (from isiLive's stats box).
local FLASH_FROM_ALPHA = 0.15
local FLASH_DURATION = 0.5

local UI = {}
ns.UI = UI
UI.AddHints = W.addHints

local frame, rows, rowCount = nil, {}, 0
-- The list (rows, pills, tiles) sits in `content`, clipped between
-- the title bar and the bottom margin (listClip); a dragged height shorter than the list
-- scrolls it with the mouse wheel.
local listClip, content, scrollThumb
local userHeight -- dragged window height, nil: fit the content
local fullHeight, shownHeight, scrollY, maxScroll = 120, 120, 0, 0
local titleLine -- surface under the title band (class color)
local bgAlpha = 1 -- background opacity factor (0..1); text is never faded
local surfaces = {} -- painted background pieces, repainted on opacity changes
local flashEnabled = true
local lastValues = {} -- last plain value text per row key
local fonts = W.GAME_FONTS -- role -> font object, follows the font setting (UI.Render)

-- ---------------------------------------------------------------- surfaces

local function paint(surface)
  local tex, kind = surface.texture, surface.kind
  if kind == "corner" then
    tex:SetVertexColor(rgba(surface.color, bgAlpha))
  elseif kind == "rect" then
    tex:SetColorTexture(rgba(surface.color, bgAlpha))
  elseif kind == "gradient" then
    local from, to = surface.from * bgAlpha, surface.to * bgAlpha
    local c = surface.color
    if type(CreateColor) == "function" and tex.SetGradient then
      tex:SetTexture(WHITE)
      tex:SetGradient(surface.orientation, CreateColor(c[1], c[2], c[3], from), CreateColor(c[1], c[2], c[3], to))
    else
      tex:SetColorTexture(c[1], c[2], c[3], math.max(from, to))
    end
  end
end

local function addSurface(texture, kind, color, extra)
  local surface = extra or {}
  surface.texture, surface.kind, surface.color = texture, kind, color
  surfaces[#surfaces + 1] = surface
  paint(surface)
end

local function newCorner(layer, sublevel, path, corner, size)
  local texture = frame:CreateTexture(nil, layer, nil, sublevel)
  texture:SetTexture(path)
  local coords = CORNER_COORDS[corner]
  texture:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
  texture:SetSize(size, size)
  texture:SetPoint(corner, frame, corner, 0, 0)
  return texture
end

local function newRect(layer, sublevel, point1, x1, y1, point2, x2, y2)
  local texture = frame:CreateTexture(nil, layer, nil, sublevel)
  texture:SetPoint(point1, frame, point1, x1, y1)
  texture:SetPoint(point2, frame, point2, x2, y2)
  return texture
end

-- Rounded fill; with `topHeight` only the top corners are rounded and the
-- fill stops at that height (title band).
local function roundedFill(layer, sublevel, color, topHeight)
  local r = RADIUS
  addSurface(newCorner(layer, sublevel, CORNER_DISC, "TOPLEFT", r), "corner", color)
  addSurface(newCorner(layer, sublevel, CORNER_DISC, "TOPRIGHT", r), "corner", color)
  local top = newRect(layer, sublevel, "TOPLEFT", r, 0, "TOPRIGHT", -r, 0)
  top:SetHeight(r)
  addSurface(top, "rect", color)
  if topHeight then
    local body = newRect(layer, sublevel, "TOPLEFT", 0, -r, "TOPRIGHT", 0, -r)
    body:SetHeight(math.max(1, topHeight - r))
    addSurface(body, "rect", color)
    return
  end
  addSurface(newCorner(layer, sublevel, CORNER_DISC, "BOTTOMLEFT", r), "corner", color)
  addSurface(newCorner(layer, sublevel, CORNER_DISC, "BOTTOMRIGHT", r), "corner", color)
  local bottom = newRect(layer, sublevel, "BOTTOMLEFT", r, 0, "BOTTOMRIGHT", -r, 0)
  bottom:SetHeight(r)
  addSurface(bottom, "rect", color)
  addSurface(newRect(layer, sublevel, "TOPLEFT", 0, -r, "BOTTOMRIGHT", 0, r), "rect", color)
end

-- One-unit rounded outline along the frame edge.
local function roundedRing(layer, sublevel, color)
  local r = RADIUS
  for corner in pairs(CORNER_COORDS) do
    addSurface(newCorner(layer, sublevel, CORNER_RING, corner, r), "corner", color)
  end
  local edges = {
    { "TOPLEFT", r, 0, "TOPRIGHT", -r, 0, nil, 1 },
    { "BOTTOMLEFT", r, 0, "BOTTOMRIGHT", -r, 0, nil, 1 },
    { "TOPLEFT", 0, -r, "BOTTOMLEFT", 0, r, 1, nil },
    { "TOPRIGHT", 0, -r, "BOTTOMRIGHT", 0, r, 1, nil },
  }
  for _, e in ipairs(edges) do
    local line = newRect(layer, sublevel, e[1], e[2], e[3], e[4], e[5], e[6])
    if e[7] then
      line:SetWidth(e[7])
    else
      line:SetHeight(e[8])
    end
    addSurface(line, "rect", color)
  end
end

-- Soft drop shadow: straight edges stop where the corner arcs begin; each
-- corner gets a quarter shadow ring so the shadow follows the rounding.
local function dropShadow()
  local r, s = RADIUS, SHADOW_SIZE
  local function edge(p1, rel1, x1, y1, p2, rel2, x2, y2, orientation, from, to, width, height)
    local tex = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    tex:SetPoint(p1, frame, rel1, x1, y1)
    tex:SetPoint(p2, frame, rel2, x2, y2)
    if width then
      tex:SetWidth(width)
    end
    if height then
      tex:SetHeight(height)
    end
    addSurface(tex, "gradient", C.shadow, { orientation = orientation, from = from, to = to })
  end
  edge("BOTTOMLEFT", "TOPLEFT", r, 0, "BOTTOMRIGHT", "TOPRIGHT", -r, 0, "VERTICAL", SHADOW_ALPHA, 0, nil, s)
  edge("TOPLEFT", "BOTTOMLEFT", r, 0, "TOPRIGHT", "BOTTOMRIGHT", -r, 0, "VERTICAL", 0, SHADOW_ALPHA, nil, s)
  edge("TOPRIGHT", "TOPLEFT", 0, -r, "BOTTOMRIGHT", "BOTTOMLEFT", 0, r, "HORIZONTAL", 0, SHADOW_ALPHA, s, nil)
  edge("TOPLEFT", "TOPRIGHT", 0, -r, "BOTTOMLEFT", "BOTTOMRIGHT", 0, r, "HORIZONTAL", SHADOW_ALPHA, 0, s, nil)
  local corners = {
    { "TOPLEFT", "BOTTOMRIGHT", r, -r },
    { "TOPRIGHT", "BOTTOMLEFT", -r, -r },
    { "BOTTOMLEFT", "TOPRIGHT", r, r },
    { "BOTTOMRIGHT", "TOPLEFT", -r, r },
  }
  local shadowColor = { 0, 0, 0, SHADOW_ALPHA }
  for _, spec in ipairs(corners) do
    local tex = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    tex:SetTexture(CORNER_SHADOW)
    local coords = CORNER_COORDS[spec[1]]
    tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    tex:SetSize(r + s, r + s)
    tex:SetPoint(spec[2], frame, spec[1], spec[3], spec[4])
    addSurface(tex, "corner", shadowColor)
  end
end

-- ---------------------------------------------------------------- rows

-- Every row, pill and tile has a tooltip: its own, else what the row shows
-- (Data.RowTip; user request 2026-11-29).
local function tipOf(data)
  return data and (data.tip or ns.Data.RowTip(data.key))
end

local function showTip(owner)
  local data = owner.data
  local tip = tipOf(data)
  if not tip then
    return
  end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine(data.tipTitle or data.label or "", 1, 1, 1)
  GameTooltip:AddLine(tip, C.label[1], C.label[2], C.label[3], true)
  GameTooltip:Show()
end

local function hideTip()
  GameTooltip:Hide()
end

local function flash(row)
  if not row.fade then
    local group = row.value.CreateAnimationGroup and row.value:CreateAnimationGroup()
    if not group then
      return
    end
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(FLASH_FROM_ALPHA)
    alpha:SetToAlpha(1)
    alpha:SetDuration(FLASH_DURATION)
    alpha:SetSmoothing("OUT")
    row.fade = group
  end
  row.fade:Stop()
  row.fade:Play()
end

-- Fades a value in when it differs from the last value shown under the same
-- key. Secret values are never compared (that would raise and taint) and
-- reset the memory; greyed-out stale values are not remembered.
local function maybeFlash(row, data)
  local key = data.key
  if not key or data.stale then
    return
  end
  if isSecret(data.value) then
    lastValues[key] = nil
    return
  end
  local shown = (data.pct or "") .. "|" .. (data.bonus or "") .. "|" .. data.value
  local previous = lastValues[key]
  lastValues[key] = shown
  if flashEnabled and previous ~= nil and previous ~= shown then
    flash(row)
  end
end

-- Section icons (game icons, cropped) in the headers.
local SECTION_ICONS = {
  base = "Interface\\Icons\\Spell_Nature_Strength",
  melee = "Interface\\Icons\\Ability_MeleeDamage",
  ranged = "Interface\\Icons\\Ability_Marksmanship",
  spell = "Interface\\Icons\\Spell_Fire_FlameBolt",
  skills = "Interface\\Icons\\INV_Sword_04",
  defense = "Interface\\Icons\\Ability_Defend",
  gear = "Interface\\Icons\\INV_Chest_Chain",
  session = "Interface\\Icons\\INV_Misc_PocketWatch_01",
  xp = "Interface\\Icons\\Spell_Holy_HolyBolt",
  buffs = "Interface\\Icons\\Spell_Holy_WordFortitude",
  warn = "Interface\\Icons\\Ability_Warrior_Rampage",
}
local ICON_SIZE = 12
local CHEVRON = "Interface\\ChatFrame\\ChatFrameExpandArrow" -- points right
local CHEVRON_SIZE = 10

-- The row colors set once; a skin change paints them again.
local function paintRow(row)
  row.hl:SetColorTexture(rgba(C.hover, 1))
  row.line:SetColorTexture(rgba(C.border, 1))
  row.track:SetColorTexture(rgba(C.barTrack, 1))
end

local function acquireRow(index)
  local row = rows[index]
  if row then
    return row
  end
  row = CreateFrame("Button", nil, content)
  row:SetHeight(ROW_H)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  row.bg:SetTexture(WHITE)
  row.hl = row:CreateTexture(nil, "HIGHLIGHT")
  row.hl:SetAllPoints()
  -- Header parts: hairline on top, chevron, section icon.
  row.line = row:CreateTexture(nil, "BORDER")
  row.line:SetPoint("TOPLEFT", 0, 0)
  row.line:SetPoint("TOPRIGHT", 0, 0)
  row.line:SetHeight(1)
  row.chev = row:CreateTexture(nil, "ARTWORK")
  row.chev:SetTexture(CHEVRON)
  row.chev:SetSize(CHEVRON_SIZE, CHEVRON_SIZE)
  row.chev:SetPoint("LEFT", TEXT_X - 2, -1)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(ICON_SIZE, ICON_SIZE)
  row.icon:SetPoint("LEFT", row.chev, "RIGHT", 3, 0)
  row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- "Equipped" dot before a weapon name.
  row.dot = CreateFrame("Frame", nil, row)
  row.dot:SetSize(5, 5)
  row.dotBox = newBox(row.dot, "ARTWORK", 0, 2.5)
  row.dotBox:SetColor(C.accent, 1)
  row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.label:SetJustifyH("LEFT")
  row.label:SetWordWrap(false)
  row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.value:SetJustifyH("RIGHT")
  row.value:SetWordWrap(false)
  row.bonus = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.bonus:SetJustifyH("RIGHT")
  row.bonus:SetWordWrap(false)
  -- The percentage vs. the target sits in a small pill (own frame, so the
  -- pill is drawn below its text).
  row.pctPill = CreateFrame("Frame", nil, row)
  row.pctPill:SetSize(COL_PCT, PCT_PILL_H)
  row.pctBox = newBox(row.pctPill, "BACKGROUND", 0, 6)
  row.pct = row.pctPill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.pct:SetAllPoints()
  row.pct:SetJustifyH("CENTER")
  row.pct:SetWordWrap(false)
  row.track = row:CreateTexture(nil, "ARTWORK")
  row.track:SetPoint("BOTTOMLEFT", TEXT_X, 1)
  row.track:SetPoint("BOTTOMRIGHT", -TEXT_X, 1)
  row.track:SetHeight(BAR_HEIGHT)
  row.bar = row:CreateTexture(nil, "ARTWORK", nil, 1)
  row.bar:SetPoint("BOTTOMLEFT", TEXT_X, 1)
  row.bar:SetHeight(BAR_HEIGHT)
  paintRow(row)
  row:RegisterForClicks("LeftButtonUp")
  row:SetScript("OnEnter", showTip)
  row:SetScript("OnLeave", hideTip)
  row:SetScript("OnClick", function(self)
    if self.sectionKey then
      ns.ToggleSection(self.sectionKey)
    end
  end)
  rows[index] = row
  return row
end

-- Places value (and for skill rows bonus and percent columns) and the label.
-- yOff lifts the text in rows with a bar; indent leaves room for the dot.
local function anchorColumns(row, columns, yOff, labelX)
  row.value:ClearAllPoints()
  row.label:ClearAllPoints()
  row.label:SetPoint("LEFT", labelX, yOff)
  row.value:SetPoint("RIGHT", -TEXT_X, yOff)
  if columns then
    row.value:SetWidth(COL_VALUE)
    row.bonus:ClearAllPoints()
    row.bonus:SetPoint("RIGHT", row.value, "LEFT", -COL_GAP, 0)
    row.bonus:SetWidth(COL_BONUS)
    row.pctPill:ClearAllPoints()
    row.pctPill:SetPoint("RIGHT", row.bonus, "LEFT", -COL_GAP, 0)
    row.label:SetPoint("RIGHT", row.pctPill, "LEFT", -COL_GAP, 0)
    row.bonus:Show()
    row.pctPill:Show()
  else
    row.value:SetWidth(0)
    row.label:SetPoint("RIGHT", row.value, "LEFT", -TEXT_X, 0)
    row.bonus:Hide()
    row.pctPill:Hide()
  end
end

local function layoutProgress(row, progress, colorKey)
  if not progress then
    row.track:Hide()
    row.bar:Hide()
    return
  end
  local width = WIDTH - 2 * PAD - 2 * TEXT_X
  local c = C[colorKey or "bar"] or C.bar
  row.bar:SetColorTexture(c[1], c[2], c[3], colorKey == "dim" and 0.5 or 0.85)
  row.track:Show()
  row.bar:SetWidth(math.max(1, width * math.max(0, math.min(1, progress))))
  row.bar:Show()
end

-- Height, position and font only when they change: each SetPoint and
-- SetFontObject makes the game lay the row out again, on every refresh.
-- (Texts are set every time: a value may be secret and must not be compared.)
local function placeRow(row, height, y, font)
  if row.placedY ~= y or row.placedH ~= height then
    row:SetHeight(height)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, y)
    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", -PAD, y)
    row.placedY, row.placedH = y, height
  end
  if row.font ~= font then
    row.label:SetFontObject(font)
    row.value:SetFontObject(font)
    row.bonus:SetFontObject(font)
    row.pct:SetFontObject(font)
    row.font = font
  end
end

local function hideHeaderParts(row)
  row.line:Hide()
  row.chev:Hide()
  row.icon:Hide()
end

-- Up to three values of a collapsed section, joined (string.format: a value
-- may be secret and must not be concatenated).
local SUMMARY_MAX = 3

local function summary(sectionRows)
  local text
  for i = 1, math.min(SUMMARY_MAX, #sectionRows) do
    local v = sectionRows[i].value
    -- a secret is never compared (audit 2026-12-17: "" test on a live value in combat)
    if v ~= nil and (isSecret(v) or v ~= "") then
      text = text and string.format("%s  |cff%s·|r  %s", text, hex(C.dim), v) or v
    end
  end
  return text or ""
end

local function layoutHeader(row, section, sectionRows, collapsed, y, first)
  placeRow(row, HEADER_H, y, fonts.header)
  row.bg:SetVertexColor(0, 0, 0, 0)
  if first then
    row.line:Hide()
  else
    row.line:Show()
  end
  row.chev:Show()
  if row.chev.SetRotation then
    row.chev:SetRotation(collapsed and 0 or -math.pi / 2)
  end
  row.chev:SetVertexColor(C.dim[1], C.dim[2], C.dim[3])
  local icon = SECTION_ICONS[section.key]
  local labelX = TEXT_X - 2 + CHEVRON_SIZE + 4
  if icon then
    row.icon:SetTexture(icon)
    row.icon:SetAlpha(0.85)
    row.icon:Show()
    labelX = labelX + ICON_SIZE + 4
  else
    row.icon:Hide()
  end
  row.dot:Hide()
  anchorColumns(row, false, -1, labelX)
  row.label:SetText(string.upper(section.title))
  setColor(row.label, "section")
  row.value:SetText(collapsed and summary(sectionRows) or "")
  setColor(row.value, "label")
  layoutProgress(row, nil)
  row.sectionKey = section.key
  row.data = nil
  row:Show()
end

local function layoutRow(row, data, alt, y, rowH)
  local barred = data.progress ~= nil
  placeRow(row, rowH + (barred and BAR_ROOM or 0), y, fonts.row)
  hideHeaderParts(row)
  row.alt = alt
  if alt then
    row.bg:SetVertexColor(rgba(C.alt, bgAlpha))
  else
    row.bg:SetVertexColor(0, 0, 0, 0)
  end
  local labelX = TEXT_X + (data.indent and INDENT or 0)
  local yOff = barred and math.floor(BAR_ROOM / 2 + 0.5) or 0
  if data.marker and not data.stale then
    row.dot:ClearAllPoints()
    row.dot:SetPoint("LEFT", row, "LEFT", TEXT_X + 1, yOff)
    row.dot:Show()
  else
    row.dot:Hide()
  end
  row.label:SetText(data.label or "")
  setColor(row.label, data.labelColor, "label")
  row.value:SetText(data.value or "")
  setColor(row.value, data.color, "value")
  anchorColumns(row, data.columns, yOff, labelX)
  if data.columns then
    row.bonus:SetText(data.bonus or "")
    setColor(row.bonus, data.stale and "dim" or nil, "label")
    row.pct:SetText(data.pct or "")
    local pctKey = data.stale and "dim" or data.pctColor
    setColor(row.pct, pctKey, "label")
    if data.pct and data.pct ~= "" and not data.stale then
      local tint = data.pctColor and C[data.pctColor]
      row.pctBox:SetColor(tint or C.chip, (tint and CHIP_ALPHA or C.chip[4]) * bgAlpha)
    else
      row.pctBox:SetColor(C.chip, 0)
    end
  end
  layoutProgress(row, data.progress, data.stale and "dim" or data.barColor)
  row.sectionKey = nil
  row.data = data
  row:Show()
  maybeFlash(row, data)
end

-- ---------------------------------------------------------------- pills

-- Buffs and warnings as small colored pills that wrap, at the top.
local PILL_SECTIONS = { buffs = true, warn = true }
local pills, pillCount = {}, 0

local function acquirePill(index)
  local pill = pills[index]
  if pill then
    return pill
  end
  pill = CreateFrame("Button", nil, content)
  pill:SetHeight(PILL_H)
  pill.box = newBox(pill, "BACKGROUND", 0, 6)
  pill.label = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  pill.label:SetPoint("LEFT", PILL_PAD, 0)
  pill.label:SetWordWrap(false)
  pill.value = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  pill.value:SetPoint("CENTER", 0, 0)
  pill.value:SetWordWrap(false)
  pill:SetScript("OnEnter", showTip)
  pill:SetScript("OnLeave", hideTip)
  pills[index] = pill
  return pill
end

-- Lays the rows of the pill sections out from y; returns the new y. A pill
-- with a plain value (the buffs) takes a whole line: label on the left, value
-- on the right (user request 2026-12-08), so the times line up; the others
-- (warnings) wrap as small pills with the text in the middle.
local function layoutPills(pillRows, y)
  local left, right = PAD + TEXT_X, WIDTH - PAD - TEXT_X
  local x = left
  for _, data in ipairs(pillRows) do
    pillCount = pillCount + 1
    local pill = acquirePill(pillCount)
    if pill.font ~= fonts.pill then
      pill.label:SetFontObject(fonts.pill)
      pill.value:SetFontObject(fonts.pill)
      pill.font = fonts.pill
    end
    -- The value only when it is plain (a secret cannot be joined or measured).
    local value = data.value
    local wide = value ~= nil and not isSecret(value) and value ~= "" and value ~= "!"
    local key = data.stale and "dim" or data.labelColor or data.color or "label"
    pill.value:ClearAllPoints()
    local width
    if wide then
      pill.label:SetText(data.label or "")
      pill.label:Show()
      pill.value:SetPoint("RIGHT", -PILL_PAD, 0)
      pill.value:SetText(value)
      width = right - left
    else
      pill.label:SetText("")
      pill.label:Hide()
      pill.value:SetPoint("CENTER", 0, 0)
      pill.value:SetText(data.label or "")
      width = math.min(math.floor((pill.value:GetStringWidth() or 40) + 2 * PILL_PAD + 0.5), right - left)
    end
    setColor(pill.label, key, "label")
    setColor(pill.value, key, "label")
    local c = C[key] or C.label
    pill.box:SetColor(c, (key == "label" and C.chip[4] or CHIP_ALPHA) * bgAlpha)
    if x > left and x + width > right then
      x = left
      y = y - PILL_H - PILL_GAP
    end
    pill:SetWidth(width)
    pill:ClearAllPoints()
    pill:SetPoint("TOPLEFT", content, "TOPLEFT", x, y)
    pill.data = data
    pill:Show()
    x = x + width + PILL_GAP
  end
  if #pillRows > 0 then
    y = y - PILL_H - PILL_GAP - 2
  end
  return y
end

-- ---------------------------------------------------------------- tiles

local tiles = {}

local function acquireTile(index)
  local tile = tiles[index]
  if tile then
    return tile
  end
  tile = CreateFrame("Button", nil, content)
  tile:SetHeight(TILE_H)
  tile.box = newBox(tile, "BACKGROUND", 0, 5)
  tile.edge = tile:CreateTexture(nil, "BORDER")
  tile.edge:SetPoint("TOPLEFT", 5, 0)
  tile.edge:SetPoint("TOPRIGHT", -5, 0)
  tile.edge:SetHeight(1)
  tile.label = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  tile.label:SetPoint("TOPLEFT", 7, -5)
  tile.label:SetPoint("TOPRIGHT", -5, -5)
  tile.label:SetJustifyH("LEFT")
  tile.label:SetWordWrap(false)
  tile.value = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  tile.value:SetPoint("BOTTOMLEFT", 7, 4)
  tile.value:SetPoint("BOTTOMRIGHT", -5, 4)
  tile.value:SetJustifyH("LEFT")
  tile.value:SetWordWrap(false)
  tile:SetScript("OnEnter", showTip)
  tile:SetScript("OnLeave", hideTip)
  tiles[index] = tile
  return tile
end

local function layoutTiles(tileRows, y)
  local n = #tileRows
  for i = n + 1, #tiles do
    tiles[i]:Hide()
  end
  if n == 0 then
    return y
  end
  local width = (WIDTH - 2 * PAD - (n - 1) * TILE_GAP) / n
  -- Values may be secret (not measurable): the font goes by the tile count.
  local valueFont = n >= 4 and fonts.tileValueSmall or fonts.tileValue
  for i, data in ipairs(tileRows) do
    local tile = acquireTile(i)
    if tile.font ~= valueFont then
      tile.value:SetFontObject(valueFont)
      tile.font = valueFont
    end
    tile.box:SetColor(C.tile, math.max(TILE_MIN_ALPHA, C.tile[4] * bgAlpha))
    tile.edge:SetColorTexture(rgba(C.tileEdge, 1))
    -- A label wider than its tile (label inset 7 left, 5 right) gets the
    -- smaller font instead of being cut off with "...". Labels are locale
    -- texts; only re-measured when text, width or font set change.
    local label = data.label or ""
    if isSecret(label) then
      tile.label:SetFontObject(fonts.tileLabel)
      tile.label:SetText(label)
      tile.labelText = nil
    elseif tile.labelText ~= label or tile.labelWidth ~= width or tile.labelFonts ~= fonts then
      tile.label:SetFontObject(fonts.tileLabel)
      tile.label:SetText(label)
      if (tile.label:GetStringWidth() or 0) > width - 12 then
        tile.label:SetFontObject(fonts.tileLabelSmall)
        -- still too wide (four tiles): the row's short tile label
        if data.tileLabel and (tile.label:GetStringWidth() or 0) > width - 12 then
          tile.label:SetFontObject(fonts.tileLabel)
          tile.label:SetText(data.tileLabel)
          if (tile.label:GetStringWidth() or 0) > width - 12 then
            tile.label:SetFontObject(fonts.tileLabelSmall)
          end
        end
      end
      tile.labelText, tile.labelWidth, tile.labelFonts = label, width, fonts
    end
    setColor(tile.label, data.stale and "dim" or "label") -- dim means stale
    tile.value:SetText(data.value or "")
    setColor(tile.value, data.color, "value")
    tile:SetWidth(width)
    tile:ClearAllPoints()
    tile:SetPoint("TOPLEFT", content, "TOPLEFT", PAD + (i - 1) * (width + TILE_GAP), y)
    tile.data = data
    tile:Show()
    maybeFlash(tile, data)
  end
  return y - TILE_H - 8
end

-- ---------------------------------------------------------------- combined rows

-- Related values share a row ("Crit · Hit"); the second one keeps its own
-- color, set into the text. Only when both rows are there.
local PAIRS = {
  { "m_dmg", "m_speed" },
  { "m_crit", "m_hit" },
  { "r_dmg", "r_speed" },
  { "r_crit", "r_hit" },
  { "s_crit", "s_hit" },
  { "d_armor", "d_armordr" },
  { "d_dodge", "d_parry" },
  { "d_block", "d_blockval" },
}
local RESIST_KEYS = { "res2", "res3", "res4", "res5", "res6" }
local RESIST_COLORS =
  { res2 = "resFire", res3 = "resNature", res4 = "resFrost", res5 = "resShadow", res6 = "resArcane" }

-- string.format, not "..": a value may be secret.
local function colored(value, key)
  local c = key and C[key]
  if not c then
    return value
  end
  return string.format("|cff%s%s|r", hex(c), value)
end

local function joinTips(parts)
  local lines = {}
  for _, row in ipairs(parts) do
    local tip = tipOf(row)
    if tip then
      lines[#lines + 1] = (row.label or "") .. ":\n" .. tip
    end
  end
  return #lines > 0 and table.concat(lines, "\n\n") or nil
end

local function merged(key, label, value, parts, tip)
  local stale = false
  for _, row in ipairs(parts) do
    stale = stale or row.stale or false
  end
  return {
    key = key,
    label = label,
    value = value,
    labelColor = stale and "dim" or parts[1].labelColor,
    tip = tip or joinTips(parts),
    stale = stale or nil,
  }
end

local function mergePair(a, b)
  local value = string.format("%s  |cff%s·|r  %s", colored(a.value, a.color), hex(C.dim), colored(b.value, b.color))
  return merged(a.key .. "+" .. b.key, a.label .. " · " .. (b.pairLabel or b.label), value, { a, b })
end

local function mergeResist(parts)
  local value, names = nil, {}
  for _, row in ipairs(parts) do
    local key = (row.stale or row.color == "dim") and "dim" or RESIST_COLORS[row.key]
    local part = colored(row.value, key)
    value = value and string.format("%s |cff%s·|r %s", value, hex(C.dim), part) or part
    names[#names + 1] = colored(row.label or "", RESIST_COLORS[row.key])
  end
  return merged("resist", L.RESISTANCES, value, parts, table.concat(names, "  ·  "))
end

local function combineRows(sectionRows)
  local byKey = {}
  for _, row in ipairs(sectionRows) do
    if row.key then
      byKey[row.key] = row
    end
  end
  local replace, drop = {}, {}
  for _, pair in ipairs(PAIRS) do
    local a, b = byKey[pair[1]], byKey[pair[2]]
    if a and b and not a.columns and not b.columns then
      replace[a] = mergePair(a, b)
      drop[b] = true
    end
  end
  local resist = {}
  for _, key in ipairs(RESIST_KEYS) do
    resist[#resist + 1] = byKey[key]
  end
  if #resist >= 2 then
    replace[resist[1]] = mergeResist(resist)
    for i = 2, #resist do
      drop[resist[i]] = true
    end
  end
  local out = {}
  for _, row in ipairs(sectionRows) do
    if not drop[row] then
      out[#out + 1] = replace[row] or row
    end
  end
  return out
end

-- ---------------------------------------------------------------- height and scrolling

local function minHeight()
  return math.min(fullHeight, TITLE_H + MIN_VIEW_H + GRIP_SIZE + 2)
end

-- Scroll offset in pixels (0 = top), kept within the list; places the list
-- and the thin scroll thumb on the right.
local function setScroll(v)
  v = math.max(0, math.min(maxScroll, math.floor(v + 0.5)))
  if v ~= scrollY or not content.placed then
    scrollY = v
    content:ClearAllPoints()
    content:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, v)
    content:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, v)
    content.placed = true
  end
  if maxScroll > 0 then
    local track = shownHeight - TITLE_H - GRIP_SIZE - 2 - 4
    local thumbH = math.max(12, track * track / (track + maxScroll))
    local offset = (track - thumbH) * scrollY / maxScroll
    scrollThumb:SetHeight(thumbH)
    scrollThumb:ClearAllPoints()
    scrollThumb:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -TITLE_H - 2 - offset)
    scrollThumb:Show()
  else
    scrollThumb:Hide()
  end
end

-- Window height: the content's, or the dragged one (never taller than the
-- content, never shorter than minHeight). The mouse wheel only scrolls (and
-- only takes the wheel from the camera) while part of the list is hidden.
local function applyHeight()
  local h = fullHeight
  if userHeight then
    h = math.max(minHeight(), math.min(fullHeight, userHeight))
  end
  if h ~= shownHeight then
    frame:SetHeight(h)
    shownHeight = h
  end
  content:SetHeight(fullHeight)
  maxScroll = math.max(0, fullHeight - h)
  frame:EnableMouseWheel(maxScroll > 0)
  setScroll(scrollY)
end

-- h in pixels (frame units) or nil / 0: fit the content.
function UI.SetUserHeight(h)
  userHeight = (type(h) == "number" and h > 0) and h or nil
  if frame then
    applyHeight()
  end
end

function UI.ScrollBy(pixels)
  if frame then
    setScroll(scrollY + pixels)
  end
end

-- Shown height, content height, largest and current scroll offset (load test).
function UI.GetHeightState()
  return shownHeight, fullHeight, maxScroll, scrollY
end

-- ---------------------------------------------------------------- render

-- The rows of one section as the list shows them: without the tile rows,
-- combined when switched on.
local function listRows(section, tileKeys, combine)
  local out = {}
  for _, row in ipairs(section.rows) do
    if not row.tileOnly and not (row.key and tileKeys[row.key]) then
      out[#out + 1] = row
    end
  end
  return combine and combineRows(out) or out
end

-- The tile rows in the order of `ids`, from wherever they were collected.
local function pickTiles(sections, ids)
  local found = {}
  for _, section in ipairs(sections) do
    for _, row in ipairs(section.rows) do
      if row.key then
        found[row.key] = row
      end
    end
  end
  local out, keys = {}, {}
  for _, id in ipairs(ids or {}) do
    if found[id] then
      out[#out + 1] = found[id]
      keys[id] = true
    end
  end
  return out, keys
end

-- Sections without a header: the status pills, the level bar and the tiles
-- form the top block.
local TOP_SECTIONS = { buffs = true, warn = true, xp = true }

-- opts (Core.lua layoutOptions): headers, tileIds, combineRows, spacious,
-- modernFont; a plain boolean is read as `headers` (older callers).
-- Without headers there are no gaps and nothing can be collapsed; the row
-- striping runs on across sections as one continuous list.
-- Also called at login and when the setting changes: the warning cards need
-- the font while the window has not been drawn yet.
function UI.SetFont(modern)
  fonts = W.UseFonts(modern)
end

function UI.Render(sections, collapsedMap, opts)
  if not frame then
    return
  end
  if type(opts) ~= "table" then
    opts = { headers = opts }
  end
  UI.SetFont(opts.modernFont)
  local showHeaders = opts.headers
  local rowH = opts.spacious and ROW_H_SPACIOUS or ROW_H
  local tileRows, tileKeys = pickTiles(sections, opts.tileIds)

  rowCount, pillCount = 0, 0
  local y = -TITLE_H - 6
  local stripe = 0
  local tilesDone, firstHeader = false, true
  local pillRows = {}

  local function flushPills()
    if #pillRows > 0 then
      y = layoutPills(pillRows, y)
      pillRows = {}
    end
  end
  local function placeTiles()
    if not tilesDone then
      tilesDone = true
      flushPills()
      y = layoutTiles(tileRows, y)
    end
  end

  for _, section in ipairs(sections) do
    local sectionRows = listRows(section, tileKeys, opts.combineRows)
    if PILL_SECTIONS[section.key] then
      for _, data in ipairs(sectionRows) do
        pillRows[#pillRows + 1] = data
      end
    elseif #sectionRows > 0 then
      flushPills()
      local top = TOP_SECTIONS[section.key]
      if not top then
        placeTiles()
      end
      local headed = showHeaders and not top
      local collapsed = headed and collapsedMap and collapsedMap[section.key]
      if headed then
        if not firstHeader then
          y = y - SECTION_GAP
        end
        rowCount = rowCount + 1
        layoutHeader(acquireRow(rowCount), section, sectionRows, collapsed, y, firstHeader and tilesDone)
        firstHeader = false
        y = y - HEADER_H
      end
      if not collapsed then
        for ri, data in ipairs(sectionRows) do
          rowCount = rowCount + 1
          stripe = headed and ri or (stripe + 1)
          local row = acquireRow(rowCount)
          layoutRow(row, data, stripe % 2 == 0, y, rowH)
          y = y - row.placedH
        end
      end
    end
  end
  flushPills()
  placeTiles()
  for i = rowCount + 1, #rows do
    rows[i]:Hide()
  end
  for i = pillCount + 1, #pills do
    pills[i]:Hide()
  end
  -- Bottom margin leaves room for the version text and the resize grip.
  fullHeight = -y + GRIP_SIZE + 2
  applyHeight()
end

function UI.SetFlashEnabled(enabled)
  flashEnabled = enabled and true or false
end

-- ---------------------------------------------------------------- frame

-- Bottom-right grip (user request 2026-11-28): dragging it sets the window's
-- height (the width stays; a list taller than the window scrolls with the
-- mouse wheel), down to the end of the list = fit the content again.
-- Shift + drag scales the whole window as before. The top-left corner stays put.
local function createResizeGrip()
  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(GRIP_SIZE, GRIP_SIZE)
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
  grip:SetFrameLevel(frame:GetFrameLevel() + 10)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  frame.grip = grip

  local leftPx, topPx, keepCorner, mode, startY, startH
  local function keepTopLeft()
    if keepCorner then
      local eff = frame:GetEffectiveScale()
      frame:ClearAllPoints()
      frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", leftPx / eff, topPx / eff)
    end
  end
  local function update()
    local cursorX, cursorY = GetCursorPosition()
    if mode == "height" then
      local h = startH + (startY - cursorY) / frame:GetEffectiveScale()
      userHeight = math.max(minHeight(), math.min(fullHeight, h))
      applyHeight()
      return
    end
    local parentScale = UIParent:GetEffectiveScale()
    local scale = (cursorX - leftPx) / (WIDTH * parentScale)
    scale = math.max(MIN_SCALE, math.min(MAX_SCALE, scale))
    frame:SetScale(scale)
    keepTopLeft()
  end

  grip:SetScript("OnMouseDown", function(self, mouseButton)
    if mouseButton ~= "LeftButton" or ns.IsLocked() then
      return
    end
    local eff = frame:GetEffectiveScale()
    leftPx, topPx = frame:GetLeft() * eff, frame:GetTop() * eff
    keepCorner = not ns.IsAnchoredToCharacter()
    mode = (type(IsShiftKeyDown) == "function" and IsShiftKeyDown()) and "scale" or "height"
    if mode == "height" then
      local _, cursorY = GetCursorPosition()
      startY, startH = cursorY, shownHeight
      keepTopLeft() -- the window grows and shrinks downwards
    end
    self:SetScript("OnUpdate", update)
  end)
  grip:SetScript("OnMouseUp", function(self)
    if not self:GetScript("OnUpdate") then
      return
    end
    self:SetScript("OnUpdate", nil)
    if mode == "height" then
      -- Dragged down to the list's end: fit the content again.
      local h = userHeight and userHeight < fullHeight - 0.5 and math.floor(userHeight + 0.5) or nil
      UI.SetUserHeight(h)
      ns.OnHeightChanged(h, keepCorner)
    else
      ns.OnScaleChanged(frame:GetScale(), keepCorner)
    end
  end)
  grip:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    addHints(GameTooltip, L.RESIZE_HINT)
    GameTooltip:Show()
  end)
  grip:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
end

function UI.Create()
  if frame then
    return frame
  end
  frame = CreateFrame("Frame", "IsiStatsFrame", UIParent)
  frame:SetSize(WIDTH, 120)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:Hide()

  -- The list's clip area: from under the title bar to the bottom margin
  -- (version text, grip). Rows, pills and tiles live in `content`, which
  -- setScroll moves up by the scroll offset.
  listClip = CreateFrame("Frame", nil, frame)
  listClip:SetPoint("TOPLEFT", 0, -TITLE_H)
  listClip:SetPoint("BOTTOMRIGHT", 0, GRIP_SIZE + 2)
  if listClip.SetClipsChildren then
    listClip:SetClipsChildren(true)
  end
  content = CreateFrame("Frame", nil, listClip)
  content:SetHeight(fullHeight)
  -- Thin scroll thumb on the right edge, only while part of the list is hidden.
  local thumbHolder = CreateFrame("Frame", nil, frame)
  thumbHolder:SetAllPoints()
  thumbHolder:SetFrameLevel(frame:GetFrameLevel() + 20)
  scrollThumb = thumbHolder:CreateTexture(nil, "OVERLAY")
  scrollThumb:SetWidth(2)
  scrollThumb:SetColorTexture(C.dim[1], C.dim[2], C.dim[3], 0.7)
  scrollThumb:Hide()
  frame:EnableMouseWheel(false)
  frame:SetScript("OnMouseWheel", function(_, delta)
    UI.ScrollBy(-delta * WHEEL_STEP)
  end)
  setScroll(0)

  -- Background: shadow, rounded fill, rounded title band, hairline ring.
  dropShadow()
  roundedFill("BACKGROUND", -7, C.bg)
  roundedFill("BACKGROUND", -6, C.title, TITLE_H)
  roundedRing("BORDER", 0, C.border)

  -- Title bar: drag handle, right click docks/undocks.
  local bar = CreateFrame("Button", nil, frame)
  bar:SetPoint("TOPLEFT", 0, 0)
  bar:SetPoint("TOPRIGHT", 0, 0)
  bar:SetHeight(TITLE_H)
  bar:SetFrameLevel(frame:GetFrameLevel() + 2) -- above the skin's layers
  -- Line under the title band: the class color (UI.SetTitle) or a hairline.
  local line = bar:CreateTexture(nil, "BORDER")
  line:SetPoint("BOTTOMLEFT", 1, 0)
  line:SetPoint("BOTTOMRIGHT", -1, 0)
  line:SetHeight(1)
  titleLine = { texture = line, kind = "rect", color = C.border }
  addSurface(line, "rect", C.border, titleLine)

  local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("LEFT", 9, 0)
  title:SetText(ns.Util.brandTitle())
  setColor(title, "heading")

  -- Class name, then the level in a small badge.
  local class = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  class:SetPoint("LEFT", title, "RIGHT", 6, 0)
  setColor(class, "dim")
  frame.subtitle = class
  local badge = CreateFrame("Frame", nil, bar)
  badge:SetSize(22, 13)
  badge:SetPoint("LEFT", class, "RIGHT", 5, 0)
  badge.box = newBox(badge, "BACKGROUND", 0, 6)
  badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  badge.text:SetPoint("CENTER", 0, 0)
  badge:Hide()
  frame.levelBadge = badge

  bar:RegisterForDrag("LeftButton")
  bar:RegisterForClicks("RightButtonUp")
  bar:SetScript("OnDragStart", function()
    if ns.IsLocked() then
      return
    end
    ns.OnDragStart()
    frame.isMoving = true
    frame:StartMoving()
  end)
  bar:SetScript("OnDragStop", function()
    if not frame.isMoving then
      return
    end
    frame.isMoving = nil
    frame:StopMovingOrSizing()
    ns.SavePosition()
  end)
  bar:SetScript("OnClick", function()
    ns.ToggleDock()
  end)
  bar:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("isiStatsForever", C.heading[1], C.heading[2], C.heading[3])
    addHints(GameTooltip, L.DRAG_HINT)
    GameTooltip:Show()
  end)
  bar:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)

  local close = CreateFrame("Button", nil, bar)
  close:SetSize(TITLE_H, TITLE_H)
  close:SetPoint("RIGHT", -2, 0)
  local x = close:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  x:SetPoint("CENTER", 0, 1)
  x:SetText("x")
  setColor(x, "dim")
  close:SetScript("OnEnter", function()
    setColor(x, "close")
  end)
  close:SetScript("OnLeave", function()
    setColor(x, "dim")
  end)
  close:SetScript("OnClick", function()
    ns.Hide()
  end)

  -- Target info (user request 2026-12-10): "i" left of the close button; the
  -- mouse on it shows the target player's info (TargetInfo.lua).
  local info = CreateFrame("Button", nil, bar)
  info:SetSize(TITLE_H, TITLE_H)
  info:SetPoint("RIGHT", close, "LEFT", 0, 0)
  local i = info:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  i:SetPoint("CENTER", 0, 1)
  i:SetText("i")
  setColor(i, "dim")
  info:SetScript("OnEnter", function(self)
    setColor(i, "accent")
    ns.TargetInfo.OnEnter(self)
  end)
  info:SetScript("OnLeave", function()
    setColor(i, "dim")
    ns.TargetInfo.OnLeave()
  end)
  frame.targetInfo = info

  -- The installed version (TOC) at the bottom left, in the margin the resize
  -- grip keeps free on the right; nothing if unknown.
  local version = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  version:SetPoint("BOTTOMLEFT", PAD, 3)
  local fontPath, _, fontFlags = version:GetFont()
  if fontPath then
    version:SetFont(fontPath, 9, fontFlags) -- small
  end
  setColor(version, "dim")
  local v = ns.ErrorLog.Version()
  version:SetText(v ~= "?" and ("v" .. v) or "")
  frame.version = version

  createResizeGrip()
  ns.Skins.Attach(frame)
  UI.SetBackgroundAlpha(bgAlpha)

  frame:SetScript("OnShow", function()
    ns.Refresh()
  end)
  return frame
end

-- Background opacity 0..1: window, shadow, border, title bar and row tints;
-- pills, tiles and pill backgrounds follow with the next refresh.
function UI.SetBackgroundAlpha(a)
  bgAlpha = math.max(0, math.min(1, a or 1))
  if not frame then
    return
  end
  ns.Skins.SetStrength(bgAlpha)
  for _, surface in ipairs(surfaces) do
    paint(surface)
  end
  for _, row in ipairs(rows) do
    if row:IsShown() and not row.sectionKey and row.alt then
      row.bg:SetVertexColor(rgba(C.alt, bgAlpha))
    end
  end
  if ns.RequestRefresh then
    ns.RequestRefresh()
  end
end

-- Skin of the window (Skins.lua) and whether its light moves; before
-- UI.Create only the palette changes.
function UI.SetSkin(id, motion)
  ns.Skins.Apply(id, motion)
  for _, row in ipairs(rows) do
    paintRow(row)
  end
  UI.SetBackgroundAlpha(bgAlpha) -- paints the surfaces, asks for a refresh
end

-- Title bar: class name and level badge; classToken (or nil) colors the class
-- name, the badge and the line under the title band.
function UI.SetTitle(className, level, classToken)
  if not frame then
    return
  end
  local colors = type(RAID_CLASS_COLORS) == "table" and classToken and RAID_CLASS_COLORS[classToken]
  local c = colors and type(colors.r) == "number" and { colors.r, colors.g, colors.b } or nil
  frame.subtitle:SetText(className or "")
  if c then
    frame.subtitle:SetTextColor(c[1], c[2], c[3])
  else
    setColor(frame.subtitle, "label")
  end
  local badge = frame.levelBadge
  if level then
    badge.text:SetText(tostring(level))
    badge.box:SetColor(c or C.dim, 0.2)
    if c then
      badge.text:SetTextColor(c[1] * 0.5 + 0.5, c[2] * 0.5 + 0.5, c[3] * 0.5 + 0.5)
    else
      setColor(badge.text, "label")
    end
    badge:Show()
  else
    badge:Hide()
  end
  titleLine.color = c and { c[1], c[2], c[3], 0.7 } or C.border
  paint(titleLine)
end

function UI.GetFrame()
  return frame
end
