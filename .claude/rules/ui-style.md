---
paths:
  - "/UI.lua"
  - "/Widgets.lua"
  - "/Skins.lua"
  - "/Alerts.lua"
  - "/FlightBar.lua"
  - "/Options.lua"
  - "/TargetInfo.lua"
  - "/Locale.lua"
---

# UI style

isiLive "modern" look: graphite surfaces, hairline borders, cool blue accent (`C` palette in
`Widgets.lua`), dimmed labels (tiles: `label`; `dim` means stale). No gold glow, no scale bouncing. Colors only via the palette tokens
(class color only from `RAID_CLASS_COLORS` in the title bar).

- Key and mouse hints in tooltips (user request 2026-12-06): one hint per line `Keys: action` in the
  locale string (`\n` between hints), shown with `addHints` in `Widgets.lua`: keys in `C.accent`, the
  action in `C.label`; a tooltip title in `C.heading`. No hard-coded tooltip colors.
- Color codes in strings only via `Util.paint(key, text)` (palette key), the name via `Util.brandTitle()`
  / `Util.chatPrefix()` (tokens `brand`, `brandMuted`); textures via `ns.Colors` (settings page too, `track`
  for the slider). Lines added to Blizzard tooltips (loot, destroyed, flight time) use `label` / `value`.
  Deliberate exceptions: item level line in Blizzard gold (item tooltip), coin colors (Session.lua),
  the VIP cross (red overlay).

Skins (`Skins.lua`, user request 2027-01-01; `db.skin`, default glass by user decision, `db.skinMotion`):

- Data per skin: palette overrides written in place into `C` (graphite = the plain palette) and light layers behind
  the list. "No gold glow" stays for graphite, alerts and cards. Warning and accent colors are never overridden.
- Movement only through looping animation groups (textures one period larger than the window, moved by one period),
  no `OnUpdate`. The client has no blur. Layers are clipped 2 px inside the edge, so they stay in the rounded corners.
- The settings window paints itself from the same palette (`paintBy` / `repaint` in `Options.lua`), background always
  0.97 opaque; `Skins.Color(id, token)` gives the colors of a skin that is not worn (samples).
- Textures: `tools/generate_skin_textures.py` (own, nothing taken from other addons).

Layout 1 (user decision 2026-11-28, mockup in the chat):

- Order (`Data.Collect`): buffs + warnings (pills, no header) - XP (no header) - tiles - attributes -
  melee / ranged / spell - weapon skills - defense (defense skill first, resistances last) - gear -
  session (XP per hour, kills to the next level, hearthstone at the end). The settings catalog
  (`Catalog.lua`) follows the same order.
- Tiles: `C.tile` is graphite with 12 % accent and keeps at least `TILE_MIN_ALPHA` 0.6 opacity at any background
  opacity (user decision 2026-12-06: at 30 % they were no longer cards). `CLASS_TILES` / `Data.GetTileIds()`; their rows are collected even when off as rows
  (`tileOnly`) and shown only once. Combined rows (`PAIRS`, resistances) are built in `UI.lua` at
  render time, after the combat cache, so the cache and the tests keep the single row keys. Values
  are joined only with `string.format` (may be secret), never `..`.
- Collapsed header = the first values of the section (`summary`). `db.layout` = layout version:
  `applyLayoutDefaults` in Core turns headers on and collapses gear and session once per install.
- Font: Roboto (SIL OFL 1.1, `media/fonts/OFL.txt`), digits all the same width; `CreateFont`
  objects per role with the game fonts as fallback (`modernFont` off or file not loadable).
- Rounded pieces (pills, tiles, badge, alert cards) via `newBox` from the corner textures.
- Window height (user request 2026-11-28): the grip drags the height (`db.height`, 0 = fit the
  content), Shift + drag scales. Rows, pills and tiles live in `content` inside the clip frame
  `listClip` (under the title bar to the bottom margin); `setScroll` moves `content`, the mouse
  wheel is only taken while part of the list is hidden (`maxScroll > 0`).
- No text cut off with "..." (user request 2026-11-28). Room per row: width 254, label in a
  column row 106 px (96 behind the equipped dot), else 242 - value - label inset. In game Roboto
  is up to 8% wider than its metrics (calibrated on "Gegner auf gleicher St..."). Fixes: short
  labels (`SKILL_SHORT_<skill line ID>` for weapon names when the client language is enUS/enGB/deDE,
  full name as `tipTitle` in the tooltip; `pairLabel` for the second half of a combined row), tile
  labels fall back to the 9 px font (`tileLabelSmall`). Check new texts against these widths.
- Level 60 (user request 2026-11-28, `Data.AtMaxLevel`): no XP rows, no session XP / XP kills;
  defaults add `MAX_LEVEL_DEFAULTS` (durability, item level, resistances) and `m_miss` / `m_exp` for classes
  with melee AP; the defense tooltip adds the raid boss (attack skill 315). `rowDefaults` is built
  again on `PLAYER_LEVEL_UP` and 1 s later (UnitLevel lags behind the event).
