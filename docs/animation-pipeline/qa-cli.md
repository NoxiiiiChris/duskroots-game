# Ausführbare QA, Export und Wiederherstellung

Maßgebliches Werkzeug: `tools/animation_pipeline/qa.py` (Python 3 und Pillow).
Es arbeitet ausschließlich mit Kandidaten und neuen isolierten Zielen. Es aktiviert
keine Spielressourcen. Targets innerhalb eines Godot-Projekts werden abgelehnt;
`.gdignore` schützt Arbeitskopien zusätzlich. Keine externen APIs notwendig.

## Historische Foundation-gated Clip-Erzeugung

Der erste wiederverwendbare Clip-Builder des lokalen Acht-Richtungs-Pfads ist
`tools/animation_pipeline/idle.py`. Er akzeptiert nur den aktiven Pointer mit
`FOUNDATION_PROMOTED`, `machine_qa=PASS`, `human_approval=APPROVED` und
`animation_ready=true`; Pointer-, Foundation-, Handoff-, Richtungs- und
gesperrte Datenhashes werden vor dem Schreiben geprüft. Der Builder schreibt
nur in ein neues isoliertes Ziel und kopiert keine Godot-Sidecars.

```sh
python3 tools/animation_pipeline/idle.py --output NEW_IDLE_CANDIDATE
# Reparatur eines erhaltenen Kandidaten in einem neuen Ziel:
python3 tools/animation_pipeline/idle.py --output NEW_REPAIRED_IDLE_CANDIDATE \
  --failed-candidate OLD_IDLE_CANDIDATE
```

Die sieben strukturierten Verträge liegen unter
`docs/animation-pipeline/schemas/`: Clip-Manifest, Richtungsmanifest,
Frame-Pose, Motion-Constraints, Frame-QA, Clip-QA und Review-Paket. Der
erzeugte `idle`-Kandidat enthält je Richtung eigene Frames, Layer, Posen,
Komposition, Provenienz-/Debug-Maps, QA und Review-Artefakte; `frame_00` ist die
byte-identische Foundation-Referenz. Die Frameanzahl wird aus dem jeweiligen
Motion-Plan abgeleitet und ist kein globaler Acht-Frame-Limit; der aktuelle
reparierte Idle-Kandidat hat 13 Frames je Richtung (Ausgangspose + 12 Phasen).
`PASS` der Maschinenprüfung bleibt von `REVIEW` und der menschlichen Freigabe
getrennt.

Dieser Builder und die folgenden QA-v1-Beispiele implementieren keinen Sprite-Fusion-Adapter, keine neue vierkardinale Foundation-Promotion und keine Runtime-Migration. Der zentrale Adapter aus Migrationspunkt 8 existiert getrennt; für seine acht rohen Richtungsoutputs und die vier ausgewählten Kardinalansichten ist noch ein passend geprüftes Kandidatenmanifest nötig. Die alte `FOUNDATION_PROMOTED`-Freigabe darf nicht auf deren Outputs übertragen werden.

```sh
python3 tools/animation_pipeline/qa.py check CANDIDATE --output NEW_REPORT_DIR
python3 tools/animation_pipeline/qa.py export CANDIDATE NEW_EXPORT_DIR
python3 tools/animation_pipeline/qa.py export CANDIDATE NEW_EXPORT_DIR --approvals approvals.json
python3 tools/animation_pipeline/qa.py backup SOURCE_ROOT paths.json NEW_BACKUP_DIR
python3 tools/animation_pipeline/qa.py restore BACKUP_DIR NEW_RESTORED_DIR
python3 -m unittest discover -s tools/animation_pipeline -p 'test_*.py' -v
```

Exitcodes: 0 technisch bestanden / Transfer abgeschlossen; 1 QA mit FAIL;
2 ungültige Eingaben, Sicherheitsverletzung oder blockierter Transfer.
Bestehende Ziele werden immer abgelehnt. Bei Fehler während des Transfers bleibt
gegebenenfalls ein unvollständiges neues Ziel zur Diagnose erhalten; dieses niemals
integrieren. Ein erneuter Versuch braucht ein neues Ziel. macOS `/tmp` und `/var`
können Symlinks sein: explizit den kanonischen Pfad verwenden. Keine Symlinks in
Quellen, Targets oder ihren Vorfahren; keine `..`, absoluten Pfade oder Backslashes
in relativen Dateilisten. Der lokale Dateisystemzustand muss während des Laufs
stabil bleiben; dies ist kein Schutz gegen einen parallel böswillig mutierenden Prozess.

## Kandidatenvertrag v1

`CANDIDATE/manifest.json` enthält das folgende Format. Frames, Sheet, Referenzen
und `extra_files` müssen unter CANDIDATE liegen. Platzhalterlisten sind zu erweitern.

```json
{
  "schema_version": 1,
  "character": "duskroot_default",
  "animation": "walk",
  "expected_directions": ["east"],
  "frame_size": [256, 256],
  "frame_count": 13,
  "frame_count_reason": "Motion-plan derived; current idle uses one start pose plus twelve phases.",
  "durations_ms": [300,300,300,300,300,300,300,300,300,300,300,300,300],
  "loop": true,
  "pivot": [128,192],
  "allowed_alpha": [0,255],
  "directions": {
    "east": {
      "frames": ["walk/east/frames/frame_00.png"],
      "sheet": "walk/east/walk_east_8f.png"
    }
  },
  "extra_files": ["walk/east/poses.json"],
  "local_parts": []
}
```

Die Beispiel-`frames`-Liste ist ausdrücklich verkürzt: im echten Manifest alle
`frame_count`-Dateien von `frame_00.png` bis zum letzten Planindex aufführen.
`frame_count` wird pro Animation aus Bewegungsphasen, Dauer und Lesbarkeit
begründet; es gibt keinen pauschalen Acht-Frame-Standard. Der jeweilige Builder
erzeugt diesen Vertrag und führt seine Begleitdateien in `extra_files` auf.
Optional `palette: [[r,g,b], ...]` enthält die ausdrücklich erlaubte Palette. Ohne
sie wird Palette REVIEW, niemals pauschal bestanden. `allowed_alpha` muss dem
bewilligten Pixelraster entsprechen; für vorhandene quality_v5 sind 0/255 korrekt.

## Messungen und Grenzen

`qa.json` und `qa.md` enthalten für jede Prüfung Animation/Richtung/Frame/Teil,
Methode, Messwert, Referenz, Toleranz, Status und Belegpfad. SHA-256 bindet das
Manifest, jedes geprüfte PNG, lokale Vergleichsbilder sowie alle `extra_files`.
Inputs werden am Ende erneut gehasht; ein veränderter Snapshot wird verworfen.

Technische FAILs: falscher Vertrag/Loop/Timing/Pivot, fehlende Richtung/Frames,
falscher Dateiname, kein natives RGBA-PNG, falsche Dimension, unerlaubtes Alpha
oder deklarierte Palette, leeres Frame, falsches horizontal zusammengesetztes Sheet,
fehlende Quelle oder kalibrierte lokale Geometrieverletzung. Sheets werden aus den
dekodierten Einzel-Frames pixelgenau verglichen (auch transparente RGB-Werte).

Borderkontakt und isolierte 8-Nachbar-Pixel erzeugen REVIEW, weil absichtliche
Auflage oder freie Details möglich sind. Zeitliche Pixeländerungen einschließlich
Loop-Naht werden gemessen, aber ohne kontextfremde Universalgrenze bewertet.
Figurenmaßstab, Bildregistrierung, Fußform, Gelenke, perspektivische Überdeckung,
Outline-Stärke, Kopfbewegung, Weltgeschwindigkeit, Bauchform und Fighting-Richtung
bleiben in komponierten Bildern grundsätzlich Sichtprüfungen. Ein gleicher Pivot
beweist keine gleichbleibende Anatomie oder korrekte tatsächliche Registrierung.

Für vollständige isolierte Teile in lokalen Koordinaten ist beispielsweise erlaubt:

```json
{
  "name": "far_leg", "direction": "east", "frame": 0,
  "path": "parts/far_leg.png", "reference": "references/far_leg.png",
  "axis": [[20,10],[20,40]], "reference_axis": [[20,10],[20,40]],
  "tolerances": {
    "median_perpendicular_width": {
      "range": [18,22],
      "reason": "Beispielwerte: durch tatsächliche richtungsgleiche Referenz ersetzen"
    }
  }
}
```

Fünf Rasterquerschnitte bei 20/35/50/65/80 Prozent entlang der ausdrücklich
angegebenen Knochenachse messen quer zur lokalen Achse. Zusätzlich werden
Segmentlänge (aus den gelieferten Achsen), deckende Fläche und relative
Farbverteilung aufgezeichnet. `tolerances` darf auch `segment_length` und
`opaque_area` enthalten. Ohne begründete `range` bleibt eine Messung REVIEW.
Die Achse ist Metadateninput, keine automatisch erkannte Anatomie. Vorher Rotation,
Verdeckung und perspektivische Unterschiede auflösen; ein Teil mit zwei Knochen
muss pro Segment separat geprüft werden. Die Beispielgrenzen sind kein Standard.
Farbanteile/Schattierung bleiben REVIEW. Quelle und Referenz sind beide gehasht;
eine selbst behauptete Toleranz ist keine menschliche Qualitätsfreigabe.

## Richtungsfreigabe und Export

Export verlangt frische technische PASS-Checks, kopiert ausschließlich die
gehashten Dateien und schreibt `pending_visual_review`. Automatische REVIEWs
werden nie automatisch in eine Kunstfreigabe umgewandelt. Optionales Freigabeformat:

```json
{
  "hashes": {"manifest.json": "EXACT_SHA256", "...": "ALL_QA_INPUT_HASHES"},
  "directions": {
    "east": {
      "status": "approved",
      "reviewer": "Person / explizite Freigabequelle",
      "evidence": "Fundstelle für 1x, Nearest-Neighbor, Wiedergabe und aufgelöste REVIEWs",
      "reference": "Referenzregister-Eintrag mit Zweck und Hash"
    }
  }
}
```

Die Hashmap muss vollständig mit der frisch geprüften Map übereinstimmen. Jede
Richtung benötigt eine begründete Freigabe. Das Werkzeug prüft Vollständigkeit,
nicht Identität/Wahrhaftigkeit der Person oder den Inhalt eines Sichtbelegs. Eine
Agent-Sichtprüfung darf nicht als Nutzerfreigabe eingetragen werden. Externe Belege
mit stabilen Fundstellen und ihren Hashes im Referenzregister führen. Spätere
Dateiänderungen invalidieren die Freigabe. Auch ein freigegebener Export ist noch
keine Integration; das bestehende Godot-Importverfahren und gesonderte tatsächliche
Zustands-/Input-/Wiedergabeprüfungen bleiben verpflichtend.

## Backup und Restore

`paths.json` ist eine explizite Liste, z. B. `["manifest.json", "walk/east/frames/frame_00.png"]`.
Keine rekursive automatische Erfassung; vor Integration auch Registry, Ressourcen,
betroffene Szenen und Skripte explizit aufführen. `transfer-manifest.json` enthält
UTC-Datum, ursprüngliche Wurzel, relative Originalpfade, Hashes und Restore-Hinweis.
Restore prüft sämtliche Backup-Hashes vor jedem Schreiben und kopiert in eine neue
isolierte Wurzel. Geprüfte Dateien werden erst mit ausdrücklichem Integrationsauftrag
gezielt an ihre Originalpfade übertragen; dieses Tool überschreibt keine aktiven Assets.
Export und Restore kopieren keine nicht aufgeführten `.uid`/`.import` Sidecars.

## Tatsächlich ausgeführte Validierung

2026-09-10: zehn isolierte unittest-Fälle bestanden: positiver synthetischer Clip,
falsches Alpha/Sheet, abgeschnittener Fuß und ausgedünntes Bein mit lokalen
Querschnitts-/Flächenprüfungen, unveränderte lokale Referenz, veraltete Freigabe,
Traversal/Symlink/Bestehendes-Ziel, Backup/Restore/Manipulation, Godot-Ziel,
ungültige Metadaten einschließlich null/boolean/falscher optionaler Typen. Synthetische Defekte belegen Detektorverhalten, keine
Wiedererkennung jedes historischen Kunstfehlers.

Der echte begrenzte East-Walk-Produktionslauf unter
`artifacts/animation-pipeline-validation/production/validated/first` bestand
technisch; `qa-production/qa.json` enthält die Belege. `export-candidate`,
`backup-candidate` und `restored-candidate` belegen Kandidatenexport und
hashgetreue Wiederherstellung von Manifest/Frame 00. Kunststatus bleibt REVIEW;
keine produktiven Assets wurden durch diese Tools verändert.

Zusätzlich wurden die tatsächlich vorhandenen ursprünglichen Breathing-Idle-Frames
aller acht Richtungen in `original-idle/` kopiert und unter `qa-original-idle/`
geprüft: technische PASS, 73 gehashte Dateien; die historische Nutzerbewertung ist
separat in der Snapshot-Provenienz vermerkt und wird nicht als aktuelle visuelle
Abnahme ausgegeben. `historical-limbs/` hält die echten East-Teile
`parts_before_quality_v5/{arm_left,leg_left}` und ihre v5-Gegenstücke samt beiden
Kompositionsdateien. `qa-historical-limbs/` misst alte/neue lokale Medianbreiten:
Armsegmente 15/18 und 15/21 px, Beinsegmente 13/22 und 15/22 px. Diese belegbaren
Unterschiede bleiben REVIEW: die neuere Datei ist eine Reparaturvergleichsquelle,
keine automatisch freigegebene Norm. Das Erkennen der historischen Qualität als
schlecht benötigt weiterhin den referenzierten visuellen Befund. Die technische
Gesamt-PASS dieses Vergleichsträgers ist ausdrücklich keine Freigabe der alten Teile.

### Test C: tatsächlicher North-Jump-Vergleich

Der begrenzte Kandidat `artifacts/animation-pipeline-validation/jump-north/`
wurde mit derselben QA geprüft: `qa-jump-north/qa.json`, technische PASS,
visuell REVIEW. Zusätzlich vergleicht der ausführbare, rein lesende Diagnosecode
`artifacts/animation-pipeline-validation/jump-comparison/compare.py` die isolierten
Torso-/Kopf-Layers des ursprünglichen Desktop-Jumps und von quality_v5.
Er kopiert nur zwei Posen-JSONs und 32 PNGs; kein historisches Quellskript wird ausgeführt.

`jump-comparison/snapshot/comparison.json` bindet 34 Originaldateien an Hashes und
enthält 32 Einzelmessungen mit Metadaten, Referenz und Beleg. Methode: deckende
Bounding-Box auf lokalen Ursprung verschieben, unsichtbare RGB-Werte normalisieren,
Größe und sämtliche sichtbaren RGBA-Pixel hashen. Rotation/Skalierung werden
absichtlich nicht entfernt, um Torsoformänderungen sichtbar zu machen.

| North Jump | Original | quality_v5 |
|---|---|---|
| Torso: unterschiedliche translationsbereinigte Formen | 8 | 1 |
| Torso: deckende Fläche Frame 00–07 | 1792, 1789, 1844, 1821, 1777, 1782, 1784, 1715 | 1715 in allen acht Frames |
| Kopf: unterschiedliche lokale Formen | 1 | 1 |
| Kopf: deckende Fläche | 3108 in allen Frames | 3108 in allen Frames |
| Kopf-Y-Versatz laut Metadaten | achtmal 0 | 0, 3, -2, -1, 0, 1, 3, 0 |

Die tatsächlich gemessenen Kopf-Bounding-Box-Ursprünge stimmen mit diesen
Versätzen überein. In v5 ist der lokale Torso tatsächlich form-/texturinvariant
unter Translation, und der Kopf besitzt dokumentiertes Follow-through; diese
geometrische Teilprüfung besteht exakt. Die ältere Variation wird ohne
universelle Grenzwerte als REVIEW ausgewiesen. Die Messung allein beweist weder
unplausibles altes Bauchschwabbeln noch eine insgesamt anatomisch korrekte neue
Jump-Animation. Gelenke, Überdeckungen, Kopfanschluss sowie Weltflug und Landung
bleiben eigene Sicht-/Laufzeitprüfungen.

### Wiederverwendbare portable Sichtprüfung

```sh
python3 tools/animation_pipeline/review.py CANDIDATE_A CANDIDATE_B --output NEW_REVIEW_DIR
```

`index.html` kann direkt lokal im Browser geöffnet werden. Ein Server ist nicht
notwendig; bei Bedarf ausschließlich lokal bereitstellen:

```sh
python3 -m http.server 8765 --bind 127.0.0.1 --directory NEW_REVIEW_DIR
```

Die Seite enthält keine externen Abhängigkeiten oder Netzwerk-APIs. Alle Inputs
werden nach frischer QA in neue isolierte Unterverzeichnisse kopiert; Hashes der
Kopien sowie Seite/Generator stehen in `review-manifest.json`. Jeder Kandidat
behält seine tatsächlichen Dauern und Loop-/One-Shot-Einstellungen. Native Canvas,
1×/2×/4× Nearest Neighbor, gemeinsames Abspielen/Pause, Zeit-Reset und reduziertes
Tempo sind vorhanden. Jedes Clip-Dropdown wählt exakt ein existierendes Frame und
pausiert alle Clips; alle Richtungen dieses Clips zeigen dasselbe Frame. Wiedergabe
hebt Einzelauswahl auf und setzt die gemeinsame Zeit fort.

Verschiedene Clips laufen ab demselben Zeitursprung, wodurch verschiedene
Frame-Anzahlen und Dauern sichtbar bleiben. Dies behauptet keine korrespondierenden
Posen bei gleichem Frameindex; für 9-vs-8 Frames oder unterschiedliche Zykluslängen
passende Phasen anhand der Posen bewusst einzeln auswählen. One-Shots halten ihr
letztes Frame. Die Browser-Animation verwendet reale Zeit plus kumulierte
Frame-Dauern, keine pauschalen 100-ms-Schritte. Die Generatorfunktion prüft Struktur
und lesbare Frames; andere technische FAILs bleiben auf der Seite erkennbar, damit
auch fehlerhafte Kandidaten visuell diagnostiziert werden können. Sie werden dadurch
nicht exportfreigegeben. Ein kaputter Struktur-/Framevertrag blockiert die Seite.

Tatsächlicher Test: `portable-review-final/` kombiniert Original-Idle (acht
Richtungen), den begrenzten East-Walk und North-Jump. Alle 221 kopierten Inputhashes
wurden nachgeprüft. Die tatsächliche JavaScript-Funktion wurde mit variablen
30/40/50-ms-Dauern an allen Übergängen, Loop-Naht und One-Shot-Ende erfolgreich
getestet. Generierung und technische Tests belegen noch keine Betrachtung; die
separaten CUA-Sichtbelege müssen die tatsächlich geöffnete Seite benennen.
