---
paths:
  - "/Options.lua"
  - "/StatsPage.lua"
  - "/Catalog.lua"
  - "/Core.lua"
  - "/Locale.lua"
---

# Settings, reset, help texts

## Settings pattern

The saved variables keep their names from before the rename (`IsiStatsDB`, `IsiStatsCharDB`), and so
do the slash commands `/isistats` and `/istats` - do not rename them.

- `IsiStatsDB` (account-wide): window settings, defaults in `DEFAULTS` in `Core.lua`
  (missing keys are filled on load; a new key needs a default there).
- `IsiStatsCharDB.rows` (per character): `rows[id] = true/false` only where the user chose; `nil`
  means the class default from `Data.GetDefaults()` (`Catalog.lua`). Changing a default therefore changes it for
  everyone who never touched that row - intended, mention it in the changelog.
- A new value row needs: catalog entry in `Data.GetCatalog()` (`Catalog.lua`), an `addRow(rows, id, ...)` call in `Data.lua`,
  locale keys in enUS **and** deDE.
- The settings window has seven pages (`buildPages` in `Options.lua`, see below). `ns.SetAllRows(value, scope)` / `ns.ResetRows(scope)`: scope
  `"warnings"` (catalog sections buffs + warn) or `"values"` for the buttons, nil = every row.
- `/isistats reset` builds a new `IsiStatsDB` table: every module that keeps it (`Init(db)`) must be handed the new
  one there too, and data that survives the reset (errors, test log, chat lines, all flight tables incl.
  `flightsPerk`) is carried over (audit 2026-12-17: ItemLevel / Ammo / LootLog kept the old table).

## Settings window (user request and mockup 2027-01-02)

Own window `IsiStatsOptionsFrame`, built on the first opening; Options -> AddOns only holds a button for it.

- Model: pages -> cards -> switches. A new general setting is one `spec(name, label, get, set, tip)` in `buildPages`;
  `Options.Sync` reads every `get`, no second list to keep. Value and warning rows come from the catalog (`addRows`).
  A new page also needs `media/nav_<key>.tga` (`tools/generate_settings_textures.py`).
- `layout()` places the current page or, while searching, every card with a hit (label, card, page). Texts wrap, so it
  runs again on a font change and once more in the frame after opening (heights can still be 0).
- Live preview = the real stats window: while the settings are open `Options.PreviewHost()` returns its place and
  `ns.ApplyPosition` anchors it there (scale 1, strata FULLSCREEN, height limited, always visible). Nothing of that is
  saved; `ns.IsFixed()` blocks drag and grip. On closing it goes back to place, scale and visibility of the settings.
- Place of the window: `IsiStatsDB.optionsPos` after a drag, cleared by `/isistats reset`.
- Own design from the mockup, nothing taken from other addons.

## Statistics page (user request 2027-01-02)

`StatsPage.lua`, last page (`page.full`): it takes the whole width, so `Options.PreviewHost()` is nil and the stats window
goes to its own place (`previewOn`). Pieces (text, cards, repaint) come from `Options.lua`. One value at a time in one
color, axis from zero with round steps (`niceStep`), the running level paler, a level without data as a faint stub, the
maximum level has no bar. Drawn again on opening, level-up and the 30 s ticker.

## Settings help and tooltips

User request 2026-11-29: every setting has a mouse-over help (`addHelp` in `Options.lua`; general switches also show the first sentence under the label: title = the label,
text = `row.tip`, else `Data.RowTip(id)`, else `TIP_ROW_FMT`); general switches use `TIP_<NAME>`. Every window
row, pill and tile has a tooltip: its own `tip`, else `Data.RowTip(key)` (`DESC_<ID>`, `DESC_STAT` / `DESC_RES`
for the numbered rows, `TIP_WARN_*`, `TIP_BUFF_*`). A new row or setting needs a `DESC_` / `TIP_` text in enUS
and deDE (load test checks). Setting labels: at most 38 characters (load test checks);
longer ones still wrap instead of being cut off.
