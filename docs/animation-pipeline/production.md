# Reproduzierbare Produktion mit dem vorhandenen Rig

Status: **implementierter Adapter; technischer East-Walk-Test bestanden; visuelle Freigabe offen**.
Dies ist der erhaltene lokale Part-/Rig-Adapter für exakt passende historische
`quality_v5`-Eingaben, kein Sprite-Fusion-Adapter und keine künftige
Acht-Richtungs-Anforderung. Neue vierkardinale Produktion folgt dem
[gemeinsamen Vertrag](standard.md) und benötigt Migrationspunkt 8.
Maßgeblicher Aufruf: `tools/animation_pipeline/production.py`. Er führt die vorhandene
`quality_v5/build_motion.py::rig_pose`-Komposition unverändert auf einem Snapshot aus.
Er ist weder ein Bildgenerator noch ein automatischer Reparatur- oder Integrationsschritt.
Die Quelle ist ein Produktionskandidat, keine pauschal freigegebene Qualitätsreferenz.

## Voraussetzungen und Aufruf

Benötigt werden Python, Pillow und NumPy. Der gewählte Interpreter muss beide Pakete
importieren können. Hier hatte `python3` Pillow, aber kein NumPy; der über
`load_workspace_dependencies` ermittelte gebündelte Interpreter wurde mit
Python 3.12.14 / Pillow 12.3.0 / NumPy 2.3.5 verwendet (maßgebliche Versionswerte im
jeweiligen `manifest.json`). Es wurden keine Pakete installiert. Den Interpreter auf
anderen Rechnern neu ermitteln, keinen Benutzerpfad übernehmen.

Aus Projektwurzel; `python` steht für diesen geeigneten Interpreter:

```sh
python tools/animation_pipeline/production.py \
  --source game/assets/source/duskroot_default/quality_v5 \
  --output artifacts/animation-candidates/walk-east-001 \
  --animation walk --direction east
```

`--direction` für jede angeforderte vorhandene Richtung wiederholen. Fehlende oder
doppelte Richtungen werden abgelehnt; es findet keine Spiegelung statt. Dieser
historische `production.py`-Adapter hat für seinen `quality_v5`-Rigvertrag exakt
acht Frames. Das ist keine Grenze der wiederverwendbaren Clip-Architektur:
abweichende Framezahlen werden von einem passenden Motion-Plan/Builder erzeugt;
dieser Adapter darf für seinen historischen Vertrag nicht stillschweigend
resamplen.
Unterstützt: `walk`, `sprint`, `jump`, `sprint_jump`, `fight_left`, `fight_right`.
`run` ist kein zusätzlicher Quellzustand dieses Rigs. `breathing_idle` und `sleep`
benötigen ihre separaten Quellen/Posen-Workflows; dieser Adapter erzeugt sie nicht.

## Snapshot und Sicherheit

Vor Produktion werden die sechs anatomischen Parts der gewählten Richtungen,
`composition.json` und genau fünf Module kopiert: `build_motion.py`, `arm_mesh.py`,
`leg_skin.py`, `audit.py`, `jump_rebuild.py`. Pfad-Traversal, absolute Partpfade und
Symlinks werden abgelehnt. Das Ausgabeziel muss neu sein und außerhalb des Quellbaums
liegen. Ausgabe unter einem Godot-Projekt sowie Symlink-Vorfahren von Quelle und
Ziel werden vor Pfadauflösung abgelehnt. Neue Kandidaten erhalten `.gdignore`;
bestehende Verzeichnisse werden niemals zusammengeführt. Bei einem Fehler
bleibt ein diagnostischer Teilordner bestehen; er gilt nicht als fertiger Export und
wird nicht automatisch gelöscht. Für einen neuen Versuch einen neuen Namen wählen.

`snapshot.json` enthält Originalpfad und Eingangs-, Kopie- und Nachher-Hashes.
Während des Kopierens geänderte Dateien blockieren den Lauf. Nach der Produktion
werden Original und Snapshot erneut gegen diese Hashes geprüft. Importnamen und
Python-Suchpfad werden nach der Komposition zurückgesetzt; es entstehen keine
`__pycache__`-Dateien in der Quelle.

Die Module enthalten historische Desktoppfade. Ihre historischen `make_sources`,
`build_actions`, `build_sleep` und Vollproduktions-Einstiegspunkte werden **nicht**
ausgeführt. Der Adapter ruft ausschließlich die vorhandene Einzelposen-Komposition
mit den kopierten Parts auf. Damit sind diese historischen Pfade für unterstützte
Clips keine Laufzeitabhängigkeit. Ein zweiter Testlauf aus dem relocatierten Snapshot
bestätigt die gleichen Framehashes. Nur vertrauenswürdige projektlokale Rig-Skripte
als `--source` verwenden: diese Option lädt ausführbaren Python-Code.

Der historische `rebuild.py` wurde nicht als Einstieg benutzt: Er verlangt unter
anderem den in dieser kopierten Quelle nicht vorhandenen Ordner `godot_reference_lab`
und startet alle Zustände. Das ist weder ein funktionsfähiger noch begrenzter
Smoke-Test in diesem Projektstand. Die aktive Quelle wurde nicht repariert.

## Artefakte und Exportvertrag

Je Animation/Richtung entstehen:

- `frames/frame_00.png` bis `frame_07.png`: 256×256 RGBA, vollständiger Canvas.
- `<animation>_<direction>_8f.png`: acht Spalten, eine Zeile, 2048×256, keine Abstände.
- `layers/frame_00/<part>.png` usw. sowie `poses.json`: Einzelteile und tatsächliche
  Layer-Reihenfolge, Zielgelenke und Transformationen; exakte Rekonstruktion wird geprüft.
- `contact_nn2.png`: vollständiger Canvas in Nearest-Neighbor 2×, ohne Diagnosezuschnitt.
- `preview.apng`: Timing aus dem Rig; auch One-Shots wiederholen nur zur Prüfung.

Am Exportroot: `_source/`, `snapshot.json`, `manifest.json`, `checksums.json`.
Das Manifest folgt QA-v1 (`expected_directions`, `directions`, `frame_size`,
`frame_count`, `durations_ms`, `loop`, `pivot`). `extra_files` bindet die vollständigen
Quellen, Posen, Layer und Vorschauen an den QA-/Exportpfad. Ursprung ist `[128,192]`;
keine Weltflugkurve wird eingebrannt. `quality_status` bleibt `REVIEW`,
`integration_authorized` bleibt `false`.

## Tatsächlich ausgeführter begrenzter Test

```sh
python tools/animation_pipeline/production_tests.py \
  --source game/assets/source/duskroot_default/quality_v5 \
  --output artifacts/animation-pipeline-validation/production/NEW-TEST
```

Beleg: `artifacts/animation-pipeline-validation/production/guard-validation/test-report.json`.
Die ausgeführte Variante erzeugt nur East-Walk mit acht Frames, danach die gleichen
acht Frames aus dem relocatierten Snapshot. Geprüft wurden RGBA/PNG/Abmessungen,
exakte Sheet- und Layer-Rekonstruktion, acht gleiche Frame-SHA-256 im zweiten Lauf,
Acht-Frame-APNG, sämtliche Ausgabehashes, Überschreibschutz, fehlende Richtung,
absolute Pfade, `..`-Traversal, Godot-Ausgabeziel, Symlink-Zielvorfahren und
`.gdignore` ohne Kollision mit dem QA-Export. Diese Prüfungen bestehen.

Review-Einstieg: `guard-validation/first/walk/east/contact_nn2.png` und `preview.apng`.
Das technische Bestehen belegt keine Fuß-, Gelenk- oder Fernarmqualität und keine
Godot-Integration. Weitere Richtungen und Zustände sind vom Adapter unterstützt,
aber durch diesen begrenzten Produktionslauf nicht als Qualität freigegeben.
