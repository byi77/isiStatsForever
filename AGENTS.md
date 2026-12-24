# AGENTS

Regeln fuer Agenten in isiStatsForever (angepasst aus isiLive). Technische Details stehen in `CLAUDE.md`,
allgemeine Coding-Regeln in `docs/RULES.md`.

## No-Guess-Vertrag

- Niemals raten.
- Niemals spekulative Fallbacks bauen.
- Ein Wert, der nicht direkt aus einer belastbaren Quelle stammt, gilt als unbekannt: Zeile
  ausblenden, `??` anzeigen oder (im Kampf) den letzten echten Wert ausgegraut zeigen - nie einen
  geschaetzten Wert als echt darstellen.
- Erlaubte Quellen: Live-Werte der WoW-API, die Anzeige im Spiel (Fertigkeitenfenster, Tooltips)
  und eindeutig dokumentierte Benutzerentscheidungen.
- Fehlt eine belastbare Quelle, stoppe, benenne die Luecke konkret und frage den User gezielt
  (z. B. nach einem Screenshot des Spielfensters oder der Ausgabe von `/isistats debug`).

## Dokument- und Verzeichnisstruktur

- `README.md` - Features, Befehle, Entwicklung (Englisch)
- `CHANGELOG.md` - Changelog, oben `## Unreleased` (Englisch)
- `CLAUDE.md` - technische Projektregeln, die immer gelten (Englisch)
- `.claude/rules/` - technische Regeln je Thema (Englisch); vor einer Aenderung die passende Datei laut Tabelle
  "Topic rules" in `CLAUDE.md` lesen
- `AGENTS.md` - diese Datei
- `docs/RULES.md` - allgemeine Coding-, Doku- und UI-Regeln
- `docs/curseforge.md` - Vorlage fuer die CurseForge-Projektseite
- `docs/logo.svg`, `docs/logo.png` - Logo; `media/icon.tga` - Icon in der Addon-Liste
- `media/fonts/` - Roboto (SIL OFL 1.1, Lizenz in `OFL.txt`) fuer das Fenster
- `tools/` - Pruefwerkzeuge (nicht im Release-Zip)

## Sprachregel

- Chat-Antworten immer auf Deutsch, jede einzelne.
- Code und Code-Kommentare auf Englisch.
- `README.md` und `CHANGELOG.md` Englisch, alle anderen Dokus Deutsch.

## Verbindliche Validierung

Vor dem Abschliessen einer Aenderung muessen alle Pruefungen aus `CLAUDE.md` gruen sein
(stylua, luacheck, Locale-Check, Ladetest). Schlaegt eine fehl, wird nicht abgeschlossen, bis die
Ursache behoben ist. Ingame-Verhalten, das nicht im Spiel geprueft wurde, wird dem User als
"nicht ingame getestet" gemeldet.

## Release

Kein Release, kein Tag und kein CurseForge-Upload ohne ausdrueckliche Ansage des Users.
Committen und auf `main` pushen ist erlaubt.

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

When the user types `/graphify`, use the installed graphify skill or instructions before doing anything else.

Rules:
- When graphify-out/graph.json exists, use the graph before your first grep, search or source-file read for a codebase question, and put this rule in every subagent prompt that explores code. For a precise structural lookup, run a terse `file:line` command — `graphify def NAME`, `graphify callers NAME` / `graphify callees NAME` (add `--depth 3` for callers of callers), `graphify chain FROM TO`, `graphify importers FILE`, `graphify tests NAME`, or `graphify outline FILE`; `callers` already cross-checks with rg, so do not grep again to confirm. Use `graphify query "<question>"` for a broad question about how a feature spans files. Read raw files only for the lines these commands point to. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. When the answer is under a Markdown heading, `graphify section "<heading>"` prints that section's text, so the .md need not be opened. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- Dirty graphify-out/ files are expected after hooks or incremental updates; dirty graph files are not a reason to skip graphify. Only skip graphify if the task is about stale or incorrect graph output, or the user explicitly says not to use it.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).
- A committed graphify-out/graph.json is rewritten whole on every build, so a large diff to it in a pull request is expected. Do not flag it as churn or suggest skipping the graph rebuild or its hooks.
