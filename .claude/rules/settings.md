---
paths:
  - "/Options.lua"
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
- The settings page has six parts (`group` in `Options.lua`). `ns.SetAllRows(value, scope)` / `ns.ResetRows(scope)`: scope
  `"warnings"` (catalog sections buffs + warn) or `"values"` for the buttons, nil = every row.
- `/isistats reset` builds a new `IsiStatsDB` table: every module that keeps it (`Init(db)`) must be handed the new
  one there too, and data that survives the reset (errors, test log, chat lines, all flight tables incl.
  `flightsPerk`) is carried over (audit 2026-12-17: ItemLevel / Ammo / LootLog kept the old table).

## Settings help and tooltips

User request 2026-11-29: every setting has a mouse-over help (`addHelp` in `Options.lua`: title = the label,
text = `row.tip`, else `Data.RowTip(id)`, else `TIP_ROW_FMT`); general switches use `TIP_<NAME>`. Every window
row, pill and tile has a tooltip: its own `tip`, else `Data.RowTip(key)` (`DESC_<ID>`, `DESC_STAT` / `DESC_RES`
for the numbered rows, `TIP_WARN_*`, `TIP_BUFF_*`). A new row or setting needs a `DESC_` / `TIP_` text in enUS
and deDE (load test checks). Setting labels: at most 38 characters (250 px column, Friz 12; load test checks);
longer ones still wrap (`nextLine` takes the tallest label of a line) instead of being cut off.
