# Slime — Game-Ready-Animationspaket und Godot-Labor

## Aktueller Abschluss: schwarze Kontur

Stand 2026-09-12, Folgeauftrag. Der Nutzer bestätigt den Slime-Look als passend
und wählt ihn als Detailebene; die frühere Forderung nach Mooslings Detailgrad
ist damit überholt. Gewünscht und umgesetzt ist eine dezente schwarze Kontur.

Aktuelle Lieferung: `artifacts/slime/2026-09-12-refinement/slime/`.
32 Clips, 416 native und 416 HD-Frames, 96×96 / 384×384; unveränderte
Timings, Posen und Anker. Eine 1-Pixel-Außenkontur in Schwarz wird als eigene
Ebene nach der Komposition berechnet. Alle bisherigen deckenden Körperpixel
bleiben unverändert; nur zusätzliche äußere Pixel sind Schwarz. Palette nun
15 erlaubte Graustufen einschließlich Schwarz. Kein Bodenschatten.

**Game Ready als Animationspaket:** Gestaltung gemäß Nutzerauftrag, technische
Prüfung und aktueller Godot-Laboranschluss sind erledigt. Das ist keine neue
Behauptung implementierter Gegner-KI, Gesundheitslogik oder Hauptweltaktivierung.
Die Basisgestaltung wurde vom Nutzer akzeptiert; die neue Kontur wurde vom
Agenten geprüft, eine separate nachträgliche Nutzersichtprüfung wird nicht erfunden.

Runtime: `game/assets/runtime/creatures/slime/v2/`, ausgewählt durch
`SlimeMotion.DATA_ROOT`. V1 bleibt erhalten. Alle 416 Runtime-PNGs sind identisch
mit der aktuellen Lieferung. Die Hauptszene/Registry bleiben unverändert.

Aktuelle Belege in `artifacts/slime/2026-09-12-refinement/`:

- `outline-regression.json`: 416 Frames, alte deckende Pixel erhalten,
  alle zusätzlichen Pixel schwarz, Canvas-Rand frei, Runtime-Hashes identisch.
- `preview-regression.json`: 416 Slime-Zeitslots gegen dekodierte APNG-Bilder
  einschließlich dokumentierter Höhen-/Hintergrundkomposition geprüft.
- `godot-headless.json`, `godot-graphical.json`: je 975 Checks ohne Fehler;
  aktuelle grafische Wiedergabe aller 32 Clips, inklusive neuer Rasteraufnahmen.
- `slime/*/qa.json`: alle vier Clipgruppen technisch PASS.
- `delivery-manifest.json`: Abschlussinventar und Hashes. `backup/` sichert
  die hier geänderten bestehenden Dateien; V1-Frames wurden nicht überschrieben.

Sichtprüfung: alle vier Kontaktbögen mit allen Richtungen, native Bilder,
Browser-Walk mit Kontur und neue Engine-Aufnahmen. Nutzerwünsche ersetzen die
alten agentenseitigen Detailpräferenzen; technische Checks ersetzen keine
allgemeine Spiel-/Zielhardware-Abnahme. Moosling-Korrektur siehe [Moosling](moosling.md).
Verallgemeinerte Erkenntnisse: [Slime-Verfahren](slime-lessons.md).

## Historischer Ausgangskandidat ohne schwarze Kontur

Historischer Stand: 2026-09-12. **Partially Implemented** hinsichtlich des vollständigen
Produktionsauftrags: 32 Clips sind exportiert und im isolierten Godot-Labor
abspielbar. Technische Prüfungen bestehen. Künstlerische Gleichwertigkeit zum
Moosling und eine finale Produktionsfreigabe sind **nicht** bestätigt.

## Aktueller Export

Arbeits-/Belegwurzel: `artifacts/slime/2026-09-12-v1/`.
Aktuell ist `library-v2/`; `library-v1/` und `prototype*/` sind historische
Zwischenstände mit inzwischen entferntem Vorschau-Schatten.
Der gemeinsame QA-Export liegt unter `export-v2/`.

| Clip | Frames je Richtung | Unterschiedliche Rasterposen | Dauer | Runtime |
|---|---:|---:|---:|---|
| idle | 8 | 6 | 1400 ms | Loop |
| walk | 12 | 10–11 | 750 ms | Loop |
| attack | 16 | 15 | 1100 ms | einmal |
| death | 16 | 15 | 1360 ms | einmal; Pfütze halten |

Richtungen: south, southwest, west, northwest, north, northeast, east,
southeast. 416 native RGBA-Frames und 416 HD-Frames; je 32 native und
HD-Sheets. Native Zelle 96×96, Anker [48,72], HD ausschließlich 4× Nearest
Neighbor (384×384). Palette: 14 zugelassene Graustufen, R=G=B, Alpha 0/255.
Die Ausgangs-/Rückkehrpose und bewusst gehaltene Pfütze erklären wiederholte
Zeitslots; Dateianzahl wird nicht als Zahl unterschiedlicher Posen ausgegeben.

`library-v2/index.html` bietet Clip-/Framewahl, Pause, Neustart, 1×/2×/4×,
helle/dunkle/Schachbrett-Hintergründe und vier Einfärbungen. Alle Richtungen
teilen die Zeitbasis. Die 32 `preview.png` sind APNGs mit exakt den
Manifestzeiten; sie wiederholen auch One-Shots ausschließlich zur Betrachtung.
Die HTML-/Godot-Wiedergabe hält dagegen das One-Shot-Ende. PNG-Frames enthalten
keinen Flugversatz und keinen separaten Bodenschatten.

**Nutzerkorrektur:** Ein zusätzlicher Bodenschatten wurde aus APNGs,
Kontaktbögen und Labor entfernt. Alle 416 nativen Produktionsframes sind
zwischen v1 und v2 bytegleich geblieben: Dort war bereits kein separat
gezeichneter Schatten vorhanden. Der körperliche Schleimsaum ist erhalten.
Die spätere Schattenbildung gehört dem vorhandenen Spielshader; hier wurde
kein Ersatzshader für Bodenschatten implementiert.

## Quellen und Rekonstruktion

Verbindliche Originaldatei:
`/Users/christiandreger/Downloads/ChatGPT Image 12. Sept. 2026, 16_23_43.png`.
Unveränderter gehashter Snapshot: `sources-v1/original.png`.
Die Datei ist 1536×1024 RGBA, mit geglätteten Konturen, nicht rein grauen
RGB-Werten und **keinem** vollständig deckenden Pixel. Ihre native logische
Pixelauflösung ist unbekannt.

`sources-v1/` enthält pro Richtung Originalausschnitte, separate deckende
Körper-/Saum-/Augenebenen, unabhängig aus der Vollansicht gewonnene
Vergleichsreferenzen, Rekonstruktion, Overlay/Differenz und Rasterproben.
Die 2-Pixel-Probe bewahrt mehr Zwischencluster als die 3-Pixel-Probe; der
52×44-Körper ist eine dokumentierte Neuregistrierung, keine behauptete
Pixelidentität zur großen Vorlage. Quellenkontrakt und Agenten-Grundposenprüfung
sind gehasht. NW/N/NE haben keine Augen; W/E jeweils ein Auge am passenden Rand.
An keiner Grundpose liegen Augenpixel außerhalb des vollständigen Körpers.

Der generative Reparaturversuch `generated-source-rejected.png` wurde wegen
eingebranntem Schachbrett und fehlerhafter Registrierung verworfen. Er ist kein
Produktionsinput. Tatsächliche Frames entstehen deterministisch aus den
Originalteilen und den dokumentierten Posen. Idle/Walk/Attack verwenden eine
nichtlineare, höhenabhängige Massenverformung mit verzögerter Spitze und
gekoppeltem Gesicht. Death besitzt gesonderte gefaltete Kollapskonturen und
eine dauerhafte Pfütze. Keine humanoiden Bewegungsmuster wurden übernommen.

## Stil- und Qualitätsvergleich mit Moosling

Verglichen wurde der tatsächlich vorhandene Export
`/Users/christiandreger/Desktop/Moosling_Animations/2026-09-10_21-33-26_pixelart_v01`.
Belege: `style-comparison/comparison.png`, `metrics.json`, `index.html`.
Originale Moosling-Dateien wurden nicht geändert. South/West/North wurden
bei nativem Raster, gleichem 2×-Raster und ungefähr gleicher Figurenhöhe
verglichen; Idle-/Walk-Wiedergabe liegt ebenfalls nebeneinander vor.

**Befund: gestalterisch verwandt, noch nicht gleichwertig ausgearbeitet.**
Dunkle organische Form, helle Gesichtselemente, reduzierte Silhouette und
Pixelkanten passen grundsätzlich zur Figurenwelt. Die einfachen Slime-Details
sind für diese Wesenart plausibel. Die Graustufenbasis ist absichtlich anders
als Mooslings farbige Pflanzen-/Holzmaterialien; mehr Farben wären allein
keine Qualitätsverbesserung.

Offene Sichtbefunde:

- **SLIME-QA-01 / REVIEW:** Die umlaufende helle Außenkontur liest sich neben
  Mooslings dunklerer Kontur weich. Die Alpha-Kante ist technisch hart; der
  Eindruck entsteht aus der Helligkeitsgliederung der Quellpixel.
- **SLIME-QA-02 / REVIEW:** Die Materialflächen sind weniger bewusst in
  deutliche Pixelgruppen gegliedert. Einige kleine Abstufungen wirken eher wie
  gerasterte Ausgangsschattierung als gezielt ausgearbeitete Oberflächen.
- **SLIME-QA-03 / UNVERIFIZIERT:** Bei gleichem Pixelmaß ist der südliche Slime
  52×44 sichtbare Pixel groß, Moosling 67×81. Als kleineres Wesen ist das
  plausibel. Bei etwa gleicher Figurenhöhe (Slime 4× / Moosling 2×) fällt
  Slimes gröbere Detailauflösung klar auf. Ein gemeinsamer finaler Weltmaßstab
  ist nicht festgelegt oder live abgenommen.

Bewegungsarten unterscheiden sich sinnvoll: Moosling schreitet mit separaten
Gliedmaßen; Slime hüpft als Masse. Das ist kein Grund, identische Bewegungen
oder gleiche Framezahlen zu erzwingen. Die Stilbefunde bleiben offen;
technische PASS-Ergebnisse heben sie nicht auf.

## Godot-Anschluss und Grenzen

Start aus Projektwurzel:

```sh
tools/godot.sh res://scenes/slime_lab.tscn
```

`game/scripts/gameplay/slime_motion.gd` verwendet den vorhandenen
`SpriteAnimationSystem.build_image_sequences` mit 32 gewichteten SpriteFrames.
`game/scripts/presentation/slime_lab.gd` bietet Richtungs-/Clipwahl, Pause,
Einzelschritt, Zoom, Einfärbungen, WASD-Bewegung, Angriff und Tod/Reset.
Die Daten liegen in `game/assets/runtime/creatures/slime/v1/`; trotz dieses
Ressourcenpfads ist dies ein **isolierter Laborkandidat**. Die zentrale Registry
und `main.tscn` wurden nicht geändert, kein Gegner wurde in die leere Hauptwelt
gesetzt und kein neues KI-/Kampfframework eingeführt.

Der kleine Adapter trennt kollisionsgeprüfte Bodenbewegung (`move_and_collide`),
rein visuelle Sprunghöhe und verformte PNG-Pose. Die Höhe wird genau einmal
angewendet. Eine gemeinsame Timeline schneidet auch große Updates an Frame-
und Ereignisgrenzen. Walk besitzt kein Trefferfenster. Attack markiert
Vorbereitung, Absprung, Aktivbeginn/-ende, Aufprall und Erholungsende;
pro explizitem Testkontaktziel wird höchstens ein `contact_hit` gesendet.
Dies ist ein lokaler Ereignis-/Kontaktadapter, keine implementierte
Gesundheits-, Schadens-, Netzwerk- oder Gegnerzielverwaltung.

Richtungswechsel erhalten die laufende Walk-Phase. Stop wartet die Landung ab;
Attack wartet bei laufendem Hüpfer auf Bodenkontakt und hält seine Weltflugrichtung.
Logischer Tod sperrt Schaden sofort; vorhandene visuelle Höhe fällt kontrolliert
ab, danach läuft Death bis zur gehaltenen Pfütze. Physisches Springen über
Hindernisse wurde nicht hinzugefügt. Kameradrehungs-/Hauptwelt-Kampfabnahme,
Despawn und finale Gegnerintegration bleiben offen.

## Validierung und Reproduktion

`tools/animation_pipeline/slime.py` ergänzt ausschließlich das Slime-Profil.
Der vorhandene humanoide `production.py` und der auf `duskroot_default`
festgelegte `import_character_motion.py` wurden nicht zweckentfremdet oder
geändert. `qa.py` wurde tatsächlich für Check, Export, Backup und Restore
verwendet. Die drei angeforderten Skills steuern Produktion, QA und Export;
Imagegen wurde nur für den dokumentiert verworfenen Reparaturversuch benutzt.

```sh
python3 tools/animation_pipeline/slime.py build --sources artifacts/slime/2026-09-12-v1/sources-v1 --output artifacts/slime/NEW_VERSION
python3 tools/animation_pipeline/qa.py check artifacts/slime/NEW_VERSION/idle --output artifacts/slime/NEW_IDLE_QA
python3 tools/animation_pipeline/qa.py export artifacts/slime/NEW_VERSION/idle artifacts/slime/NEW_EXPORT/idle
# Check/export ebenso für walk, attack und death; jedes Ziel muss neu sein.
.tools/Godot.app/Contents/MacOS/Godot --headless --path game --script res://tests/test_slime_motion.gd
.tools/Godot.app/Contents/MacOS/Godot --path game --script res://tests/test_slime_motion.gd -- --capture-slime
```

Aktuelle Belege unter der Arbeitswurzel:

- `export-v2/*/qa.json`: 5152 Prüfeinträge, kein FAIL; technische PASS für
  alle vier Clipgruppen. Automatische Sicht-REVIEWs werden nicht als Freigabe
  umbenannt.
- `reproduction-report.json`: 832 native/HD-Frame-PNGs bytegleich neu erzeugt.
- `shadow-and-timing-verification.json`: 416 native Frames unverändert;
  alle 32 APNG-Gesamtdauern entsprechen den Manifesten.
- `godot-headless.json` und `godot-graphical-functional.json`: je 975 Checks,
  keine Fehler; einschließlich Tod direkt in einem Treffer-Callback.
- `godot-graphical.json`: 973 Checks ohne Fehler und tatsächliche Wiedergabe
  aller 32 Clips auf macOS/Compatibility. Diese längere Aufnahme erfolgte vor
  den zwei ergänzenden Callback-Checks; die unveränderten Frameinhalte bleiben
  gültige Bildbelege. `engine-captures-v2/` enthält 32 zugehörige Aufnahmen.
- `qa-helper-tests.log`: 10 bestehende QA-Helper-Tests bestanden.
- `player-preservation-final.log`: bestehende Bewegungsintegration mit
  270 Checks ohne Fehler abgeschlossen.
- `engine-grid/slime-{1,2,4}x.png`: separate Rasteraufnahmen. Das Labor
  deaktiviert das geerbte Fenster-Stretching nur für sein eigenes Fenster,
  damit die Zoomwahl nicht zusätzlich skaliert wird. Bei 2×/4× beträgt die
  sichtbare Körperbreite 104/208 Bildschirmpixel bei 52 Quellpixeln.

Sichtprüfung: Grundposen/Rastervergleich aller Richtungen, alle finalen
Kontaktbögen nativ, ausgewählte NN-/Hintergrund-/Farbprüfungen und tatsächliche
Browser-/Godot-Wiedergabe. **Keine vollständige Kunstfreigabe**, keine behauptete
Nutzerabnahme und keine Zielhardware-/Export-/Multiplayer-Abnahme.
Die ersten Engine-Aufnahmen mit verdeckendem Testziel wurden verworfen;
maßgeblich ist `engine-captures-v2/`.

## Sicherung und Rückweg

`backup/transfer-manifest.json` sichert eine explizite Auswahl ursprünglicher
Projektdateien außerhalb `game/`; `restore-proof/` beweist die isolierte
Wiederherstellung. Die Auswahl ist kein vollständiges Projektbackup. Neue
Slime-Dateien stehen im Abschlussinventar `delivery-manifest.json`.
Für Rücknahme zuerst spätere Arbeit sichern und Hashes prüfen; ausschließlich
dort gelistete eigene neue Pfade gezielt behandeln. Kein Registry-Restore ist
für diese Installation erforderlich. Zwischenzeitliche fremde Änderungen an
Projektstatusdateien dürfen nicht aus diesem Snapshot überschrieben werden.

Kontext: Root-Guidance, Animationsstandard/-Skills, SpriteFrames-/Loader-/Player-
Anschluss und Moosling-Export. Keine Terrain-/R4-Implementierungsänderung.
Keine Subagents; Produktion und Prüfung erfolgten in diesem Task.
