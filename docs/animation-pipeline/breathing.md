# Wiederverwendbarer Breathing-Idle-Kernpfad

Erhaltener lokaler Vergleichs- und Part-/Rig-Pfad für historische acht
Richtungen, kein Sprite-Fusion-Adapter und keine künftige Richtungsanforderung.
Neue vierkardinale Clips folgen dem [gemeinsamen Vertrag](standard.md).

`tools/animation_pipeline/breathing.py` rekonstruiert den erfolgreichen historischen
 Breathing-Idle-Prozess für alle acht vorhandenen Richtungen: North/East/West aus originalen Idle-PNGs,
South und Diagonalen aus den originalen Körperteilen und historischen Platzierungen.
Dieser historische Adapter rekonstruiert für seine exakte Vergleichsaufgabe acht
Frames mit 300 ms pro Frame, Loop, 256×256 RGBA und Pivot `[128,192]`. Das ist
kein globaler Frame-Standard: der aktuelle foundation-gated `idle`-Builder unter
`idle.py` verwendet einen eigenen Plan mit Ausgangspose plus zwölf Phasen (13
Frames). Begrenzte praktische Tests betreffen East und South. Kein aktives Asset
wird ersetzt.

```sh
python tools/animation_pipeline/breathing.py \
  --historical-script docs/animation-pipeline/recovered/build_breathing.historical.py \
  --references game/art/references/character/Idle/rotations \
  --output artifacts/animation-candidates/breathing-east-001 \
  --direction east
```

Benötigt nur Pillow, kein NumPy. `python` muss Pillow importieren können.
`--direction` darf für alle vorhandenen Richtungen wiederholt werden. Diagonalen
benötigen zusätzlich `--parts-root <Duskroot_Rigging_Final>`. South benötigt
`--south-parts-root <rigging_test/body_parts>` und
`--idle-manifest <breathing_idle/manifest.json>`. Diese Pfade werden ausdrücklich
übergeben; historische absolute Pfade im Manifest dienen nur der Zuordnung, nicht
dem ungeprüften Dateizugriff.
`--compare <breathing_idle-Exportroot>` ergänzt einen unverändernden Framevergleich
gegen `<root>/<direction>/frames/frame_00.png` bis `frame_07.png`.

## Übernommener Originalprozess

Das wiedergefundene Skript ist vollständig archiviert. Sein erwarteter SHA-256 ist
`c105f0d70df32aa04f01f3b6dc89be7aa4658094985f4c74e0fd74168a7b9bd3`.
Der Adapter prüft diesen Hash und extrahiert per AST nur benannte Renderfunktionen und
Konstanten. `__main__`, `build`, historische Pfadzuweisungen und der komplette
Desktop-Ausgabepfad werden nicht ausgeführt. Aus `load_sources` wird ausschließlich
der erste fest verdrahtete Master-Manifest-Lesezugriff entfernt. Der Adapter liefert
für Diagonalen ausschließlich die angeforderten, hashgeprüften Manifestdatensätze
und kopierten Teile. Für South wird `south_alignment.json` aus den erhaltenen
Quellhashes und Platzierungen im Idle-Manifest rekonstruiert; der verlorene
`/tmp`-Zwischenstand wird nicht benötigt.

Damit bleiben die historischen Richtungsmasken, verdeckte Torsoergänzung,
Referenzpixelkorrektur, Palette, einmalige Registrierung und phasengesteuerte
Torso-/Arm-/Kopfbewegung erhalten. Füße beziehungsweise der Bereich ab y=172 bleiben
stabil. Jeder Frame entsteht aus derselben Basis, nicht aus dem Vorgängerframe.
Ein geändertes historisches Skript blockiert bis zu einer erneuten Codeprüfung.

## Schutz und Ausgaben

Neue Ausgabeziele, Symlink- und Godot-Projekt-Sperre sowie `.gdignore` kommen aus der
maßgeblichen `qa.new_target`-Funktion. Ausgaben liegen außerhalb der Quellordner.
Native RGBA-Referenzen mit 256×256, Inhalt und Canvas-Rand werden vor Produktion geprüft.
Historisches Skript und ausgewählte Referenzen werden kopiert und vor/nach der
Produktion gehasht. Der optionale Vergleich prüft auch die unveränderten Desktop-Hashes.

Ausgaben: QA-v1-Manifest, `_source`, Snapshot/Checksummen, vollständige Einzelbilder,
pro Frame isolierte Layer und Motion-Posen, Basis-/Kompositionsdaten, 8×1-Sheet,
vollständige 2×-NN-Kontaktansicht und APNG. `quality_status` bleibt `REVIEW`;
der Vergleich ist keine neue Nutzerfreigabe.

## Tatsächliche Prüfung und Grenzen

`artifacts/animation-pipeline-validation/breathing-east-verified/comparison.json`
belegt **8/8 identische PNG-SHA-256 und 8/8 identische dekodierte RGBA-Frames** zum
Desktop-Export `Duskroot_Rigging_Final/animations/breathing_idle/east`.
`breathing-test-report.json` im übergeordneten Validierungsordner belegt zusätzlich
8/8 identische Framehashes aus dem relocatierten Snapshot, abgelehnte Wiederholung
ins vorhandene Ziel und frühzeitige Ablehnung der South-Auftrags ohne erforderliche zusätzliche Quellparameter. Der historische
Testbericht nennt dies noch `unsupported_direction`; die spätere Erweiterung unten
ersetzt diese ursprüngliche Adaptergrenze.
Dies ist der nachgebaute, technisch überprüfte East-Idle-Prozess; Sichtfreigaben
bleiben separat.

Zusatzlauf `artifacts/animation-pipeline-validation/breathing-south/comparison.json`
belegt auch für South **8/8 identische PNG-Hashes und dekodierte RGBA-Frames**.
Die sechs historischen Körperteile und ihre Platzierungen sind erhalten; das fehlende
`/tmp/duskroot-breathing-work/south_alignment.json` ist aus dem Idle-Manifest eindeutig
rekonstruierbar. Alle 24 Teile der vier Diagonalen wurden gegen die vorhandenen
Master-Hashes überprüft. Ihre Ausführung ist implementiert, wurde in dieser Session
aber bewusst nicht als komplette Bibliothek neu gerendert. Ausdrücklich auf diesen
Legacy-Vergleich bezogene Aufträge dürfen alle acht vorhandenen Richtungen mit den genannten zusätzlichen Quellen ausführen und müssen
anschließend jede Richtung einzeln prüfen.

Der historische Quellprozess bleibt auf die Default-Proportionen und Masken
kalibriert; Varianten benötigen angepasste Geometrie. Ein bestandener technischer
Wiederholungsvergleich ersetzt keine neue Sichtprüfung geänderter Inputs.
