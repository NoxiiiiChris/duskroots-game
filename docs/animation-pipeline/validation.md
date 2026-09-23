# Tatsächliche Systemvalidierung — 2026-09-10

Status: Skills und Kernwerkzeuge **Implemented**, begrenzte praktische Produktion/QA/Transfers geprüft. Keine neue gesamte Charakterbibliothek, keine aktive Assetintegration. Die Zahlen unten stammen aus diesem Lauf, nicht aus übernommenen historischen Erfolgsmeldungen.

## Struktur und Umgebung

- Vier Skills: gültige Metadaten, Skill-Creator `quick_validate.py` besteht 4/4. Anfangs fehlte PyYAML in System- und gebündeltem Python; isolierte temporäre venv mit PyYAML 6.0.2 behebt die Validator-Abhängigkeit. Keine Projekt-Python-Abhängigkeit hinzugefügt.
- Echte CLI-App-Server-Discovery: anfangs nur Root; nach relativen `.agents`-Links alle vier in Root, `game`, `game/scripts`. Keine globale Installation. Beliebige tiefere direkte CLI-CWDs siehe [Grenze/Launcher](environment.md).
- [Referenzregister](reference-register.json): 139 Einträge. Alle 64 akzeptierten Idle-Frames gegen erhaltene historische Hashes abgeglichen, alle stimmen. Dateihashes/Skilllinks werden separat durch `verify_skills.py` verifiziert.
- Sechs Sessions plus zwei originale Anhänge historisch analysiert. Grenzen: verschlüsselte historische Kindnachrichten und fehlender damaliger Gesamtabschluss; kein vollständiger Klartextzugriff auf diese Abschnitte behauptet.

## Geforderte praktische Tests

| Test | Tatsächlich ausgeführt | Ergebnis / Grenze |
|---|---|---|
| A Positiv | Original-Breathing-Idle in Arbeitskopie, acht Richtungen/64 Frames, 73 gehashte Inputs | Technisch PASS; historische Nutzerabnahme exakt eingegrenzt. Neue begrenzte Sichtprüfung separat. |
| B Negativ | Synthetisch abgeschnittener Fuß/dünnes Bein mit bekannten lokalen Maßverträgen; echte pre-v5 Fernteile kopiert und gegen neue lokale Teile gemessen | Synthetische Fehler FAIL wie erwartet; gute Referenz besteht. Reale alte/neue Breiten Arm 15/18, 15/21; Bein 13/22, 15/22 px. Kein erfundener Universalgrenzwert; echter Qualitätsmangel visuell bestätigt. |
| C Jump / North | Acht North-Jump-Frames isoliert erzeugt und geprüft; 34 alte/neue Quellhashes, 32 lokale Torso-/Kopf-Messungen | Technisch PASS. Alt 8 normalisierte Torsoformen, neu 1 Form/1715 px konstant. Alter Kopf statisch, neuer Kopf bewegt und Textur erhalten. Gesamtästhetik bleibt REVIEW. North-Fighting-Bildvergleich ergänzend betrachtet, keine vollständige Schlagabnahme. |
| D Produktion | East-Walk acht Frames mit `quality_v5::rig_pose`; zweite Komposition aus relocatiertem Snapshot | Acht identische Framehashes, exakte Layer-/Sheetrekonstruktion. Finaler Guard-Test 12 Prüfkategorien bestanden. Begrenzte Bilder/Wiedergabe betrachtet, keine Welt-Stride-Abnahme. |
| D zusätzlich erfolgreicher Originalworkflow | Rekonstruiertes Idle-Skript über sicheren AST-Adapter: East8, Wiederholung aus Snapshot, South8 aus erhaltenen Teilen/Placements | East und South jeweils 8/8 PNG-SHA und RGBA identisch zum akzeptierten Export. Diagonalen: 24/24 Part-Hashes geprüft; implementiert, nicht gerendert. |
| E Export / Backup / Restore | Geprüfter Kandidatenexport; explizite Sicherung von Manifest+Frame00; Wiederherstellung in neues isoliertes Ziel | Gehashter Export, beide restaurierten Dateien identisch. Manipulation, Traversal, Symlink, vorhandenes Ziel und Godot-Ziel blockieren. Kein aktiver Restore. |

## Werkzeug-Regressionen und korrigierte Fehler

`python3 -m unittest discover -s tools/animation_pipeline -p test_qa.py -v`: **10/10 bestanden**. Echte unabhängige Review fand und korrigierte:

- Produktionsziel wurde vor Prüfung aufgelöst und konnte im Godot-Baum liegen → Symlink-Vorfahren vor `resolve`, `project.godot`-Ancestor-Sperre und `.gdignore`; zwölf Produktionsprüfkategorien bestehen.
- `null`, ungültige verschachtelte JSON-Typen und `schema_version: true` konnten Abstürze/Fehlklassifikation auslösen → strikte Typvalidierung und negative Tests; klare Fehler statt stiller Freigabe.
- Fehlende NumPy-/PyYAML-Abhängigkeiten → geeigneten Interpreter bzw. isolierte Validator-venv verwendet; keine verdeckten Pfad-/Modellannahmen.

`review.py` erzeugt gehashte portable HTML-Ansichten. Finaler Viewer enthält 221 verifizierte Inputkopien. JavaScript-Frameauswahl an variablen Dauergrenzen sowie Loop/One-Shot getestet. Tatsächlich im Codex-Browser geprüft: Abspielen ändert Frames nach Clipdauer; exakte Jump-Auswahl 04/90 ms pausiert und zeigt Frame4; 2× NN zeigt unverwaschene vergrößerte Pixel. Originalgröße ebenfalls betrachtet. Keine automatisch signierte Sichtfreigabe.

## Tatsächliche Sichtbelege

[`visual/review.md`](../../artifacts/animation-pipeline-validation/visual/review.md) und `review-record.json` dokumentieren, was wirklich betrachtet wurde; Quell-/Belegbildhashes in den benachbarten JSON-Dateien. Betrachtet: Idle-Frame0 aller acht Richtungen, East-Walk acht Frames, historische/v5 E/W-Fernteile, altes/neues North-Jump, North-Fighting-Vergleich, alte gesicherte Walks (neun Frames je Seite), Fußdetailvergleich. Native/2× Browserwiedergabe anhand mehrerer tatsächlicher Samples beobachtet. CUA-Screenshots stehen im Aufgabenverlauf; nicht als separat gespeicherte PNG-Dateien ausgegeben.

Das ist keine vollständige neue 64-Clip-Kunstabnahme. Insbesondere tatsächlicher Stride/Weltgeschwindigkeit, beide Fighting-Hände in allen Richtungen und Godot-Landing/Input wurden hier nicht neu live abgenommen. Keine Headless-Prüfung ersetzt diese Grenzen. Diagnostische Ausschnitte schneiden bewusst unbetroffene Canvas/Kopfränder; Produktionsbeschnitt darf daraus nicht abgeleitet werden.

## Belegpfade

Unter `artifacts/animation-pipeline-validation/`:

- `skill-validation-final.json`, `discovery-final.json`, `system-verification.json`.
- `production/guard-validation/test-report.json`, `qa-production/qa.json`.
- `original-idle`, `qa-original-idle`, `historical-limbs`, `qa-historical-limbs`.
- `jump-north`, `qa-jump-north`, `jump-comparison/snapshot/comparison.json`.
- `breathing-east-verified`, `breathing-east-repeat`, `breathing-test-report.json`, `breathing-south`, `breathing-diagonal-inputs.json`, `qa-breathing-rebuilt`, `qa-breathing-south`.
- `export-candidate`, `backup-candidate`, `restored-candidate`.
- `portable-review-final/index.html`, `portable-review-final/review-manifest.json`, `visual/`.
- `documentation-snapshot/manifest.json`: vorhandene Texte vor kleinen angehängten Navigationshinweisen gesichert, Ausgangstext erhalten.

## Bewusst offen

Keine neue Variante oder komplette Sleep-Bibliothek erstellt. Motion-Adapterprofile außer begrenzt Walk/East und Jump/North nicht neu produktionsgetestet; Idle N/W/Diagonalen nicht neu gerendert. Sleep bleibt dokumentierter historischer eigener Quellworkflow ohne neuen dedizierten Adapter. Modellname „GPT 2.0 Image“ ist unbelegt/nicht im aktuellen Tool wählbar. Fehlende komplette verdeckte Referenzflächen benötigen weiterhin lokale Gestaltung und Sichtprüfung. Bestehender Godot-Feature-4.6/Engine-4.5.2-Widerspruch und parallele Projektdokumentationsarbeit bleiben benannt; keine ungefragte Migration.

Drei Hilfsagenten bearbeiteten begrenzt Historienaudit, Produktionsadapter und QA/Transfer; Produktionsagent führte zusätzlich unabhängigen Werkzeugreview aus. Hauptagent übernahm Referenzregister, Skilltexte, Standard/Dokumentation, Discovery und tatsächliche Bild-/Browserprüfung. Verwendet wurde das geerbte konfigurierte Modell; keine erfundenen Modellpreise oder Kostenersparnisbehauptungen.

## Skillrevision: Pixelraster und Referenzrekonstruktion, 2026-09-10

Der [gemeinsame Standard, Version 2](standard.md#pixelperfektion-und-rasterprüfung) macht Quellen-/Rasterprüfung und die eigenständige Zusammensetzung jeder Referenzpose aus vollständigen Spriteparts zur Voraussetzung der Clipproduktion. Die drei Skills `duskroot-animate`, `duskroot-animation-qa` und `duskroot-animation-integrate`, beide Auftrags-/Sichtprüfvorlagen, Ablaufübersicht und Exportvertrag sind entsprechend aktualisiert. Maßstab, Palette und anatomische Schnittentscheidungen bleiben quellenbezogen; Moosling-Werte sind keine universellen Vorgaben.

Ausgeführt: Skill-Creator `quick_validate.py` für die drei geänderten Skills **3/3 PASS**, beide JSON-Vorlagen erfolgreich geparst, **62/62 lokale Dokument-/Skill-Verweise erreichbar**. Der kombinierte `verify_skills.py`-Lauf ist dennoch **FAIL**: Unter 723 geprüften Referenzeinträgen fehlen 581 Dateien; der vorhandene Eintrag `editor_jump_south` (`game/scenes/main.tscn`) weicht vom registrierten Hash ab. Referenzregister und referenzierte Assets wurden in dieser Skillrevision nicht geändert oder neu freigegeben. Diese Lücke bleibt für künftige referenzabhängige Produktionsaufträge offen; die historischen Prüfzahlen oberhalb sind keine aktuelle Registerfreigabe.

Belege und gesicherte Ausgangstexte: [Skillformat/JSON](../../artifacts/animation-pipeline-validation/skill-pixel-standard-20260910-213810/skill-format-and-json.json), [Verifikationszusammenfassung](../../artifacts/animation-pipeline-validation/skill-pixel-standard-20260910-213810/verification-summary.json) und [vollständiger Register-/Linkbericht](../../artifacts/animation-pipeline-validation/skill-pixel-standard-20260910-213810/links-and-references.json). Die 62 Verweise wurden vor Hinzufügen dieser drei Beleglinks gezählt.

Umfang: verbindliche Arbeitsanweisungen und Nachweisvorlagen, keine neuen automatischen semantischen QA-Gates. Keine erneute Animations-, Bild- oder Godot-Liveabnahme; vorhandene Exporte erfüllen den erweiterten Standard nicht automatisch. Keine aktiven Assets, Gameplay-Systeme oder Nutzerfreigaben geändert. Keine Subagents eingesetzt; die begrenzte Skill-/Dokumentationsänderung wurde direkt geprüft.
