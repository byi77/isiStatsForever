# TODO

## Werte im Kampf (Kampf-Cache)

Hintergrund: Forever gibt im Kampf `UnitAttackPower`, `UnitRangedAttackPower`, `UnitDamage`,
`UnitAttackSpeed`, `UnitRangedDamage` usw. nur als geheime Werte heraus. Berechnete Zeilen zeigen dann
grau den letzten Wert vor dem Kampf (`CombatCache.lua`). Alles, was sich erst im Kampf ändert, fehlt
darin.

- [x] Schlachtruf beim Pull fehlte in Angriffskraft, Schaden und DPS: v0.15.3 (`addShout`, rechnet die
      Änderung des Rufs seit dem Wert vor dem Kampf ein).
- [x] **Schaden und Tempo live statt grau** (erledigt 2026-11-28, im Spiel noch nicht angesehen) (`m_dmg`, `m_speed`, `r_dmg`, `r_speed`): das sind einzelne
      API-Werte ohne Rechnung, sie lassen sich wie Leben/Rüstung per `string.format("%d - %d", ...)`
      geheim anzeigen. Damit stimmen sie bei **jedem** Buff im Kampf, ohne Liste: Hast (Schurke
      Zerhäckseln, Krieger/Schamane Schlaghagel, Klingenwirbel, Schnellfeuer, Berserker, Kuss der Spinne),
      Schadens-% (Todeswunsch, Zornige Vergeltung, Seele der Macht, Zorn des Wildtiers), jede Angriffskraft.
      Der Schlachtruf-Aufschlag auf `m_dmg` wird dann überflüssig (bleibt nur für DPS).
      Der off-hand-Teil fällt weg, wenn `speedOff` geheim ist: Beidhändigkeit vorher merken (`positive()`).
- [x] **Angriffskraft live** (erledigt 2026-11-28 mit Abgleich `apMatch`; ob er im Spiel greift, zeigt der Kampf: Angriffskraft weiß statt grau): `PlayerEffectiveAttackPower()` liefert laut Forever-API-Doku (PlayerScript,
      1.60.1.70938) die Angriffskraft als einzelne Werte (Haupthand, Nebenhand, Fernkampf). Ob sie
      gleich `base + pos + neg` sind, ist unbekannt. Vorschlag: außerhalb des Kampfes vergleichen und nur
      bei Gleichheit im Kampf live anzeigen; sonst wie bisher (Schlachtruf-Aufschlag). Würde `m_ap` und
      `r_ap` für alle Klassen lösen.
- [x] **DPS-Tooltip** im Kampf (2026-12-15): sagt, dass DPS von vor dem Kampf ist und Schaden/Tempo live sind
      (`dpsNote` in `CombatCache.lua`), nur wenn beide im Abschnitt live sind. Im Spiel nicht angesehen.
- [x] **DPS im Kampf** (2026-12-24, im Spiel nicht angesehen): Der Waffen-DPS bleibt grau, er lässt sich aus geheimen
      Werten nicht rechnen (Begründung in `.claude/rules/values.md`). Dafür zeigt die neue Zeile „Kampf-DPS“ den
      echten DPS live aus Blizzards Damage Meter.
- [x] „Nicht genug Mana / Wut“ als Text und Ansage abschaltbar (2026-12-30, vom Nutzer im Spiel angesehen).
- [ ] Im Spiel ansehen: „Kampf-DPS“ läuft im Kampf mit und stimmt mit Blizzards Damage Meter überein.

### Andere Klassen mit demselben Problem (Spieldaten 1.60.1.71139, SpellEffect + SkillLineAbility)

| Klasse | Buff im Kampf | Was dann grau falsch ist |
|---|---|---|
| Druide | Katzen-, Bären-, Terrorbärengestalt (768, 5487, 9634; Passiv-AP 3025, 1178, 9635, Raubtierschläge 16972) | Angriffskraft, Schaden, DPS komplett: Werte von vor dem Kampf sind meist Menschengestalt |
| Paladin (auf Krieger, Schurke, Jäger) | Segen der Macht (19740 ... 25291), Großer Segen der Macht (25782, 25916), Siegel des Kreuzfahrers (20162 ...) | Angriffskraft (gleicher Weg wie Schlachtruf möglich: Aura-Typ 99) |
| Jäger | Aspekt des Falken (13165 ... 25296, Aura 124), Schnellfeuer (3045), Aura des Volltreffers (19506 ...) | Fernkampf-Angriffskraft, Tempo, DPS |
| Schurke | Zerhäckseln (5171, 6434, 6774, Aura 319), Klingenwirbel (13877), Adrenalinrausch | Tempo, DPS |
| Krieger | Schlaghagel (12966 ..., Aura 319), Todeswunsch (12328), Tollkühnheit (1719) | Tempo, DPS |
| Orc / Troll | Kochendes Blut (20572, AP-%), Berserker (20554, Hast) | Angriffskraft, Tempo, DPS |
| Alle | Schmuckstücke und Tränke (Erdschlag 25891, Kuss der Spinne 28866, Macht des Juju 16329, Feuerwasser der Winterfelle 17038) | Angriffskraft, Tempo |
| Zauberklassen | nur Buffs mit festem Zauberschaden (Schmuckstücke, Tränke); Prozent-Buffs wie Seele der Macht (10060) oder Schattengestalt (15473) ändern den Wert nicht | Zauberschaden `s_dmg` (Maximum der Schulen = Rechnung, grau); geringes Problem |

Nicht betroffen: Attribute, Leben, Mana, Rüstung, Krit, Ausweichen, Parieren, Blocken, Widerstände,
Heilung, Zaubertreffer; die werden im Kampf schon live (geheim formatiert) angezeigt.

Mit Punkt 1 und 2 sind Angriffskraft, Schaden und Tempo bei allen Klassen live, auch Druidengestalten.
Offen bleiben Waffen-DPS (Rechnung, geht nicht) und Zauberschaden `s_dmg`.
