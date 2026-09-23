# Wiederverwendbare Quellen

`parts/<richtung>` enthält die vollständigen aktuellen Körperteile für die stehenden Aktionen. `baseline_parts` ist ausschließlich die unveränderte Referenz der früheren Ausgangskomposition; dort können die ursprünglichen Schnittkerben vorhanden sein. Für neue Posen `parts` verwenden.

- `composition.json`: Originalquelle mit Hash, Normalisierung, anatomische Namen, Schulter-/Ellbogen-/Hand- und Beinpunkte, Ebenenreihenfolge.
- `arm_reconstruction.json`: pro Ansicht lokal ergänzte Pixel und individuell gezeichnete Abschlusskonturen; die dunklen, vorher vollständig verdeckten Seitenarme sind ausdrücklich gekennzeichnet.
- `<clip>_poses.json` und `poses/<clip>/<richtung>/frame_nn/`: alle tatsächlich verwendeten Einzel-Layer, Zielpunkte, Rumpftransformation, Kopfversatz und lokale Rasterkorrekturen. Ihre Komposition ergibt exakt den jeweiligen Export.
- `sleep_parts` und `sleep_poses.json`: eigene Liegevorlagen, fester Auflage-Layer und separat atmender Rumpf. Ruhende Arme werden nicht aus Standbildern gedreht. Sie sind hier Teil der unverändert erhaltenen Auflagegruppe.
- `godot_reference_lab`: isoliertes Prüfprojekt mit kopierten Original-South-Texturen, extrahiertem `jump_south`, Engine-Pose-Captures und ausgelesenen Tracks. Es verändert keine Ressource des Spielprojekts.
- `inspection`: Quellenvergleiche, isolierte Arme aller Frames und vergrößerte Details. Diese Bilder sind Prüfhilfen, keine Spritesheets für Godot.
- `final_validation.json`, `arm_frame_validation.json`, `protected_sources.json`: technische Export-, Part- und Originalintegritätsprüfung.

Der Generator verwendet Pillow und NumPy. Frames entstehen jeweils unabhängig aus den abgeschlossenen Parts und den festgelegten Posen. Keine weichen Zwischenbilder, keine neuen Farbpaletten und keine generierten Acht-Felder-Bilder. Die Armverformung nutzt eine durchgehende Streifen-Geometrie mit Nearest Neighbor; die Eckpunkte und Korrekturen bleiben nachvollziehbar.

## Sicher neu erstellen

`rebuild.py` akzeptiert ausschließlich einen neuen Unterordner unter `animations/versions`. Bestehende Ziele werden abgelehnt. Es kopiert die geprüften Parts und erzeugt daraus eine neue Version, die erneut visuell geprüft werden muss. Es regeneriert keine unvollständigen Ausgangsarme. `make_sources()` in `build_motion.py` ist nur die historische Quellenableitung und kein Befehl für einen finalen Wiederaufbau.

Beispiel mit dem vorhandenen lokalen Interpreter:

```sh
'/Users/christiandreger/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/bin/python3' '/Users/christiandreger/Desktop/Duskroot_Rigging_Final/animations/versions/quality_v3/_source/rebuild.py' --output '/Users/christiandreger/Desktop/Duskroot_Rigging_Final/animations/versions/meine_neue_version'
```

Zum erneuten Prüfen dieser Lieferung: `verify_exports.py`. Zum Start der isolierten Referenz: Godot mit `--path .../_source/godot_reference_lab`. Für die HTML-Vorschau den Ordner `animations` über einen lokalen HTTP-Server bereitstellen.

Die Dateien sind Kompositions- und Exportquellen. Die vollständigen Clips und eine einzelne, alternierende Angriffszustandssteuerung sind im Spiel integriert. Es gibt weiterhin kein dynamisches Smack-Studio-/Godot-Laufzeit-Rig und keine Treffer-/Schadenslogik. Die vollständigen PNG-Parts und dokumentierten anatomischen Drehpunkte können als Grundlage einer späteren Rig-Übernahme dienen.

## Qualitätsversion v3

`side_heel_reconstruction.json` protokolliert lokale E/W-Fersenreparaturen;
`parts_before_quality_v3` bewahrt die alten Parts. `runtime_integration.json`
verweist auf Spiel, Backup und kanonischen Vertrag. Der Generator markiert neue
Versionen weiterhin als ungeprüft und nicht integriert.
