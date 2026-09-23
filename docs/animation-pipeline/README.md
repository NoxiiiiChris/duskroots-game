# Duskroot-Animationspipeline

Vier projektlokale Skills plus ausführbare historische Produktions-/Prüfwerkzeuge. **Keine aktiven Assets wurden durch den Aufbau oder Migrationspunkt 7 ersetzt.** Der künftige Sprite-Fusion-Pfad beginnt mit einer vollständigen genehmigten Figur, bewahrt alle acht Outputs des offiziellen Richtungsbatches und wählt nur North, South, East und West für einen späteren Integrationskandidaten. Der bestehende lokale Part-/Rig-Pfad bleibt für seine gehashten Legacy-Eingaben erhalten. [Gemeinsamer Vertrag](standard.md) und tatsächliche Sichtprüfung gelten für beide Pfade; neue Kunst und Varianten werden nicht durch Prompts allein als fertig erklärt.

Die Foundation-Kultivierung des bestehenden `$duskroot-animate`-Pfads wurde am
13.09.2026 maschinell geprüft und nach expliziter menschlicher Freigabe als
`FOUNDATION_PROMOTED` versioniert:
[`artifacts/duskroot-skill-foundation/foundation/20260913/`](../../artifacts/duskroot-skill-foundation/foundation/20260913/).
Die Messung bestätigt für die akzeptierte Duskroot-Basis native `256×256`,
Integer-Skala `1`, Alpha `0/255` und Anker `[128,192]`. Die Raster-Hard-Gates
passieren. Der native Pixel-Diagnostikreport, das vollständige semantische
Feature-/Occlusion-Modell, die acht Richtungs- und Kontinuitätsreports, die
isolierte Produktionsregression und der Register-Baseline-Delta-Report sind
maschinenbestanden. Alle acht Richtungen wurden explizit menschlich
freigegeben. Die wiederverwendbare, foundation-gesteuerte Clip-Architektur und
der erste isolierte `idle`-Kandidat wurde am 13.09.2026 erzeugt. Der ursprüngliche
v3-Kandidat wurde nach der Sichtprüfung wegen schwarzer Balken/rechteckiger
Kompositor-Artefakte als `IDLE_CLIP_REPAIR_REQUIRED` zurückgestellt und bleibt
unverändert erhalten. Der reparierte Kandidat `v4-r6` ist maschinell `PASS`,
visuell `REVIEW`, menschlich `PENDING` und enthält 13 Frames je Richtung:
Ausgangspose plus 12 explizite Bewegungsphasen. Godot-Integration bleibt
separat, nicht autorisiert und unverändert.

Review-Einstieg: [foundation_human_review.html](../../artifacts/duskroot-skill-foundation/foundation/20260913/review/foundation_human_review.html)
und [HUMAN_REVIEW_CHECKLIST.md](../../artifacts/duskroot-skill-foundation/foundation/20260913/review/HUMAN_REVIEW_CHECKLIST.md).

## Clip-Architektur und erster Kandidat

`tools/animation_pipeline/idle.py` ist der foundation-gated Builder des erhaltenen
lokalen Acht-Richtungs-Pfads. Er verweigert die Erzeugung ohne
`FOUNDATION_PROMOTED`, `human_approval=APPROVED` und
`animation_ready=true`, prüft die Pointer-/Quellhashes und schreibt ausschließlich
in einen versionierten, isolierten Kandidatenpfad. Die acht Richtungen werden
aus den jeweils kanonischen Foundation-Sprites partitioniert; die
Animationsebene darf die Foundation nicht verändern.

Der aktuelle Reparaturkandidat liegt unter
`artifacts/animation-candidates/duskroot-default-idle-20260913-v4-r6/` und enthält
Manifest, Provenienz, Motion-Constraints, acht Richtungsmanifeste, 13 Frames je
Richtung, per-Frame-Posen/Layer/Provenienz, Forensik, Debug-Differenzbilder,
Frame-/Clip-QA und das Review-Paket. Die Schemas für Clip, Richtung, Pose,
Constraints, Frame-QA, Clip-QA und Review liegen unter
`docs/animation-pipeline/schemas/`. `frame_00` bleibt je Richtung byte-identisch
zur Foundation; alle Bewegungsdeltas sind ganzzahlig, die Füße bleiben auf dem
Support-Anker. `qa_status` ist technisch `PASS`, aber weder visuell noch
menschlich freigegeben.

## Einstieg und Zuständigkeit

| Skill | Aufgabe | Weiterführend |
|---|---|---|
| `$duskroot-animate` | Vierkardinale Sprite-Fusion-Clips planen; lokale Part-/Rig-Kandidaten nur im ausdrücklich passenden Legacy-Auftrag | [Standard](standard.md), [Profile](profiles.md), [Motion-Adapter](production.md), [Breathing-Adapter](breathing.md) |
| `$duskroot-animation-qa` | Technische QA, lokale Messungen, visuelle Diagnose, gezielte Reparatur | [QA-CLI](qa-cli.md), [Fehlerkatalog](standard.md), [Validierungsnachweise](validation.md) |
| `$duskroot-character-variant` | Eigenständige vierkardinale Varianten aus vollständiger Referenz; eigene Anatomie/Pivots | [Varianten-Vorlage](templates/character-variant.json) |
| `$duskroot-animation-integrate` | Gehashter Kandidatenexport, Backup/Restore, autorisierte Godot-Zuordnung | [Integration](integration.md) |

Die Skills liegen genau unter `.agents/skills/<name>/SKILL.md`. Gemeinsame Regeln stehen nur hier, Werkzeuge nur in `tools/animation_pipeline/`. Neue Sitzung im gespeicherten **Farming-Projektroot** öffnen. Die tatsächliche Codex-Discovery aus Root, `game/` und `game/scripts/` ist geprüft; für beliebig tiefe direkte CLI-Starts den Root-Launcher verwenden. Details und aktuelle Toolgrenzen: [environment.md](environment.md).

## Belegte Geschichte und Referenzhierarchie

[Session-Audit](session-audit.md): sechs chronologisch ausgewertete lokale Sessions, zwei ursprüngliche Anhänge, Quellenzeilen, fehlgeschlagene Versuche, Kritik und Korrekturen. [Quellenregister](session-sources.json), [Produktionsschritte](session-steps.json), [Ereignisindex](session-event-index.jsonl). A = Beleg, B = Ableitung, C = neue Verbesserung. Verschlüsselte Kindnachrichten und fehlender Gesamtabschluss der älteren Produktionssession bleiben offen; genaue benötigte Exporte nennt der Audit.

[Referenzregister](reference-register.json): 139 Einträge, getrennt nach Animation/Richtung/Zweck, mit Dateihashes. Originale Breathing-Idle wurde vom Nutzer akzeptiert; alle 64 heutigen Framehashes stimmen mit ihren historischen Prüfdateien überein. V5 bleibt ein aktuell aktiver, historisch vom Agenten geprüfter **Kandidat**, keine nachträglich behauptete Nutzerfreigabe. Frühere gesicherte 9-Frame-Walks bleiben explizite Bewegungskandidaten; die heutige Nutzerpräferenz ist erfasst. Historische Defekte dienen Regressionen.

## Gefundene Quellen

| Zweck | Tatsächlicher Ort |
|---|---|
| Godot-Projekt | `game/project.godot` |
| Originale Idle-Richtungen | `game/art/references/character/Idle/rotations/` (Diagonalnamen mit Bindestrich) |
| Ursprüngliche Schnittteile/Riggingtest | `game/art/2d/characters/player/duskroot/rigging_test/body_parts/` |
| Vervollständigte, registrierte Teile/Pivots/Masks/Posen | `game/assets/source/duskroot_default/quality_v5/` |
| Desktop-Teile und fertige Exporte | `~/Desktop/Duskroot_Rigging_Final/`, `animations/` |
| Akzeptiertes Breathing-Idle | `~/Desktop/Duskroot_Rigging_Final/animations/breathing_idle/` |
| Walk, Sprint, Jump, Sprint-Jump, Sleep, Fight | `animations/` und versionierte `animations/versions/quality_v2` bis `quality_v5` im Desktop-Export |
| Bestehende Backups/älteres Walking | `~/Desktop/Duskroot_Backups/animation_integration_2026-09-10_19-03-03/` |
| Aktuelle Laufzeit | `game/assets/runtime/characters/duskroot_default/quality_v5/`, Registry `game/assets/registry/assets.json` |
| Wiedergefundenes Idle-Skript | [recovered/](recovered/provenance.json); historischer Code als Beleg, nur über geprüften Adapter ausführen |

Diese Ortsangaben beschreiben den untersuchten Rechner. Hilfsprogramme nehmen Eingangs-/Ausgangspfade als Parameter; keine versteckte Benutzerpfad-Abhängigkeit.

## Ablauf

Neuer Pfad: Auftrag und vollständige kanonische Figur hashen → nach verifizierter Providerfähigkeit den offiziellen Acht-Ansichten-Batch über den zentralen Adapter isoliert erzeugen und vollständig gehasht erhalten → alle Richtungen am Bild zuordnen und nur N/S/E/W als Kandidaten wählen → Raster, Identität, Anatomie und jede ausgewählte Ansicht unabhängig prüfen und menschlich freigeben → pro Clip Phasen, Framezahl, Dauer und Loop individuell festlegen → Einzelbilder isoliert erzeugen → technische QA, native/NN-Sichtprüfung und echte Wiedergabe → gezielte Reparatur → gehashter Kandidatenexport → nur bei passendem Auftrag datiertes Backup und geprüfte Godot-Integration. Der Adapter aus Punkt 8 ist lokal vorhanden, aber kein Live-Provider-Lauf wurde verifiziert. Der lokale Part-/Rig-Pfad behält zusätzlich seine eigenständige Rekonstruktion aus vollständigen Teilen und den historischen Foundation-Gate.

Die [Raster- und pfadbezogenen Referenzanforderungen](standard.md#pixelperfektion-und-rasterprüfung) sind verbindlicher Arbeitsstandard. Auflösung und Palette werden aus den jeweiligen Quellen begründet; Werte einzelner Figuren sind keine allgemeinen Vorgaben. Technische CLI-Prüfungen ersetzen diese Arbeits- und Sichtnachweise nicht. Normalisierte diagonale Bewegung bleibt im Runtime-Vertrag, obwohl neue sichtbare Clips nur vier Richtungen benötigen. Aktive `quality_v5`-Acht-Richtungsdateien bleiben unverändert.

Vorlagen: [Animationsauftrag](templates/animation-job.json), [Variante](templates/character-variant.json), [Sichtprüfprotokoll](templates/visual-review.json). Vorlagen sind keine ausgefüllte Abnahme. CLI-Manifest und ausführbare Freigabestruktur stehen in [qa-cli.md](qa-cli.md).

## Direkt verwendbare Aufträge

```text
$duskroot-animate Plane für einen genehmigten neuen Sprite-Fusion-Charakter eine Walk-Animation mit individuell begründeten Phasen, Frameanzahl und Dauer für North, South, East und West. Arbeite erst nach verifizierten vier Grundansichten und vorhandenem zentralen Adapter in einer neuen isolierten Version; QA und Export getrennt von Spielintegration.

$duskroot-animation-qa Prüfe die vorhandene Animation unter [KANDIDATENPFAD] vollständig. Erstelle technische und visuelle Befunde je Richtung/Frame/Teil und ändere vorerst keine Bilder.

$duskroot-animation-qa Korrigiere gezielt die Füße von Walk/Sprint in East/West in einer Arbeitskopie. Vergleiche die besseren Backup-Walks, verfolge Quellmasken und Layering und wiederhole die Regressionen; keine Aktivierung.

$duskroot-animate Baue jump in einer neuen Version mit einem explizit begründeten Motion-Plan neu auf. Verwende den registrierten Godot-jump_south und passende Backup-Referenzen für Bewegung, formtreuen Torso und gekoppelte Gelenke/Kopfbewegung. Keine Weltflugkurve in PNGs einbacken.

$duskroot-character-variant Entwickle aus der genehmigten vollständigen Basisfigur eine kleinere ältere Variante. Bewahre Pixelstil, Material und Risslogik; prüfe South und die drei weiteren Kardinalansichten einzeln. Noch keine vollständige Animationsbibliothek.

$duskroot-animation-integrate Integriere den bereits freigegebenen Export unter [PFAD] in das bestehende System. Verifiziere Freigaben/Hashes, sichere alle betroffenen Pfade und prüfe Wiederherstellung, Import, Zustände und tatsächliche Wiedergabe.
```

## Status und offene Grenzen

[validation.md](validation.md) nennt ausgeführte Checks statt historischer Zahlen als Gegenwartsbeleg. Unterstützte Adapterprofile, Teilabnahmen und verbleibende Werkzeugsgrenzen stehen ausdrücklich in [production.md](production.md) und [breathing.md](breathing.md). Ein neuer Variantenentwurf wurde auftragsgemäß nicht produziert. Vollautomatische ästhetische Fehlererkennung, vollständige neue Live-Godot-Abnahme und Freigabe aller v5-Richtungen werden nicht behauptet.

## Moosling

[Extern exportierter Moosling-Pixelart-Kandidat](moosling.md): 16 Idle-/Walk-Clips, technische und visuelle Evidenz sowie ausdrückliche Grenzen; keine Spielintegration.

## Slime

[Slime-Animationspaket und Godot-Labor](slime.md): 32 Clips mit dezenter schwarzer Kontur, schattenfreier Export und aktuelle Engine-Prüfungen. Die Nutzerentscheidung setzt Slimes Detailebene als passend. [Bewährte Verfahren](slime-lessons.md) ergänzen die drei Animationsskills; Moosling liegt mit 85 %, schwarzer Kontur und Idle 8 / Walk 12 vor. Keine Hauptweltaktivierung.

## Fuchs-Kandidat

[48 Fuchs-Clips und HTML-Sichtprüfung](fox.md): aktuelle isolierte Version, Quellen und Abnahmestatus.
