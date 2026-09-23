# Duskroots Visuals v2 — Übergabe an Claude Code

Stand: 2026-09-23. Alle gelieferten Bilder sind **Review-Kandidaten**. Keine
Sichtfreigabe durch den User und keine Godot-Laufzeitabnahme wurden behauptet.

## A — Welt-Props

- 60 bestehende IDs unter `game/assets/runtime/world/{trees,rocks,bushes,plants,props}/<id>/<id>.png` ersetzt, jeweils mit `.png.import`.
- Die vollständige ID-Liste und Pfade stehen in `game/assets/registry/world_props.json`.
- Alle 60 Einträge stehen auf `status: staging`; der `WorldPropCatalog` lädt daher vor der User-Freigabe absichtlich **keinen** davon.
- Neueste User-Korrektur zur Darstellung: **40 px pro Weltmeter** als Mittelweg zwischen anfänglichen 20 px/m und der tatsächlichen Charakterdarstellung von ungefähr 60 px/m. `world_height_m` ist deshalb Bildhöhe/40. Die Baumhöhen liegen im angeforderten Meterbereich. Keine KI-Grafik wurde verkleinert oder nachträglich gerastert; die Sprites wurden direkt auf dem Zielraster gezeichnet.
- Technisches Gate: 60/60 PASS für RGBA-Alpha 0/255, höchstens 32 opake Farben, geschlossenen dunklen Außenrand, Anker unten mittig, Höhenmetadaten und `.import`.
- Sichtprüfung: `visuals_v2_review/A_props/<category>_{1,4}x_{light,dark}.png` für `tree`, `rock`, `bush`, `plant`, `prop`. Automatisches Ergebnis: `visuals_v2_review/A_props/technical_gate.json`. Visuelle Freigabe bleibt beim User.
- `tools/world_props/import_reference.py` erhielt nur den verlangten `SUPERSEDED by Codex visuals v2`-Docstring-Hinweis und wurde nicht ausgeführt. Der alte Importer darf die neue Registry nicht erneut überschreiben.

## B — Statisches Terrain

- 15 `ground_<biom>_<a..c>.png` à 160×160 px, fünf `cliff_face_<biom>_a.png` à 160×30 px, zehn `cliff_corner_<biom>_<outer|inner>.png` à 30×30 px und fünf `shore_edge_<biom>.png` à 160×12 px geliefert. Biome: `grass`, `meadow`, `forest_floor`, `dirt`, `sand`.
- Alle 35 Dateien liegen direkt unter `game/assets/runtime/world/terrain/`, jeweils mit `.png.import`. Technisches Gate 35/35 PASS; 3×3-Wiederholungsbilder je Ground-Kachel in `visuals_v2_review/B_terrain/`.
- Die festen Terrain-Maße bleiben beim Runtime-Vertrag 160 px/8 m und 30 px/1,5 m, also 20 px/m. Die 40-px/m-Korrektur betrifft die Prop-Sprites. Dieser Dichteunterschied sollte im tatsächlichen Kamera- und Materialrender geprüft werden.
- **Keine `water_surface_*.png`:** Der User hat die Wasseroberfläche ausdrücklich Claudes Shader-Arbeit zugewiesen. Statische Uferkanten bleiben hier im Lieferumfang.
- Im gerade gelesenen `terrain_presenter.gd` werden die Ground-Varianten `b`/`c` und die `cliff_corner`-Dateien noch nicht geladen. Die Wasser-Fallbackbilder entstehen dort derzeit prozedural. Bitte beim Runtime-Abgleich berücksichtigen; dieser Art-Auftrag ändert keine Skripte.

## C — Nachtstimmung

- Zielbild: `visuals_v2_review/C_night/night_mood_1280x800.png` (1280×800; reiner Ausschnitt des Imagegen-Entwurfs, keine Größeninterpolation). Provenienz und Referenz-Hashes: `visuals_v2_review/C_night/provenance.json`.
- Die sichtbare Zielstimmung nutzt lesbare schieferblaue Mondflächen, klar unterscheidbare Gras-, Erd- und Fels-Terrassen, ein dunkelblaues Wasserbecken, lokale amberfarbene Laternenlichter und dunkle, aber erkennbare Figuren. Flächen sollen nachts nicht zu Schwarz zusammenfallen. Das Zielbild ist eine Illustration, kein Laufzeit-Screenshot und keine Freigabe weiterer Weltobjekte.
- Das eingebaute `image_gen`-Tool meldete keine konkrete Modellversionskennung; eine Versionsnummer wird daher nicht behauptet.

## Abnahmegrenze

Technische PNG-Gates sind bestanden. Als Nächstes: Kontaktbögen durch den User
sichten, korrigierte Kandidaten bei Bedarf erneut prüfen und erst nach expliziter
Freigabe einzelne Registry-Einträge auf `approved` setzen. Danach echte
Godot-Laufzeit-Sichtprüfung bei Tag/Nacht, Zielkamera, Höhenstufen und
Verdeckung durchführen.

Godot 4.6 Headless nach Lieferung: `test_terrain_v2.gd` **12/12 PASS**.
`test_world_props.gd` **16/17 PASS**, ein Fehler in Zeile 43: Der Test verlangt
mindestens 50 bereits `approved`e Einträge aus der ausgelieferten Registry.
Die 60 v2-Kandidaten stehen wegen des User-Freigabe-Gates auf `staging` und
werden deshalb vom Katalog nicht geladen. Der Fehler ist eine bekannte
Abnahmegrenze, kein PNG-Importfehler. Test, Runtime und Status wurden dafür
nicht umgangen.
