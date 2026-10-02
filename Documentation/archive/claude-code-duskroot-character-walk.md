# Claude-Code-Arbeitsauftrag: Duskroot Character Walk

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

> **Deprecated seit 2026-09-08. Nicht erneut ausführen.** Dieser Auftrag zielte
> auf den alten Manifestpfad. Neue Charaktere und Animationen werden über
> `Documentation/prompts/duskroots-asset-generation-masterprompt.md`,
> `tools/pixellab/` und `game/assets/` erzeugt, validiert und manuell
> freigegeben. Die folgenden Inhalte bleiben nur als historischer Kontext.

Arbeite im Projekt `/Users/christiandreger/Desktop/Websites - Projekte/Farming`.

## Ziel

Erzeuge die fehlenden Richtungen der normalen Walking-Animation des Duskroot-Spielcharakters. Der Charakter darf sich visuell nicht vom vorhandenen Base-Character, den Idle-Rotationen oder der vorhandenen South-Walk-Animation entfernen. Das Ergebnis soll eine konsistente 8-Richtungs-Walk-Referenz sein.

## Verbindliche Quellenhierarchie

Lies vor jeder Änderung:

1. `Farming_Game_Master_Prompt.md`
2. `Documentation/art-direction.md`
3. `game/art/references/README.md`
4. `game/art/references/character/metadata.json`
5. `game/art/2d/duskroot_asset_manifest.json` und den tatsächlichen Ladepfad in `game/scripts/presentation/duskroot_asset_catalog.gd`
6. `game/art/references/character/character_base.png`
7. alle acht Dateien unter `game/art/references/character/Idle/rotations/`
8. die vorhandene Walking-Referenz unter `game/art/references/character/Idle/animations/The_character_performs_a_rhythmic_walking_cycle_sh/south/frame_000.png` bis `frame_008.png`

Quellenpriorität: `character_base.png` definiert Identität, Silhouette, Proportionen und Energie-Risse; die acht Idle-Rotationen definieren die korrekte Ansicht je Richtung; die South-Walk-Sequenz definiert Schritt-Rhythmus, Timing und Bewegungsamplitude.

## Erzeugung

Erzeuge ausschließlich die sieben fehlenden Richtungen:

- `south-east`
- `east`
- `north-east`
- `north`
- `north-west`
- `west`
- `south-west`

Die vorhandene South-Sequenz wird nicht verändert, verschoben oder neu erzeugt.

Lege die neuen Sequenzen bevorzugt unter `game/art/references/character/Idle/animations/Walk/<direction>/frame_000.png` bis `frame_008.png` an. Falls der bereits vorhandene lange Animationspfad als kanonisch bewertet wird, begründe das zuerst und verwende konsistente Pfade. Erzeuge keine doppelten kanonischen Quellen ohne Dokumentation.

Für jede Richtung gelten zwingend:

- genau 9 Frames wie bei South;
- 256×256 Pixel, RGBA und transparenter Hintergrund;
- identischer Fußpunkt, Pivot, Bodenlinie und Canvas-Ausrichtung;
- identische Silhouettenlogik, Proportionen, Palette und Pixelkanten;
- dieselben hellen Riss-/Highlight-Strukturen, richtungsabhängig nur gemäß der jeweiligen Idle-Rotation;
- derselbe Schrittzyklus und dieselbe Bewegungsamplitude wie bei South;
- keine Glättung, kein Antialiasing, keine neuen Kleidungsstücke, Farben, Accessoires, Gesichtszüge oder Körperdetails;
- kein bloßes horizontales Spiegeln, wenn dadurch asymmetrische Risse, Highlights, Füße oder die Orientierung falsch werden;
- keine Laufzeit-Fälschung durch Shader, Scale, Flip-H, Rotation oder wiederholte South-Frames.

Wenn ein benötigtes Bildgenerierungswerkzeug oder eine verlässliche Pixel-art-Bearbeitung nicht verfügbar ist, erzeuge keine Platzhalter und keine erfundenen Frames. Melde den konkreten Blocker.

## Manifest und Runtime-Grenze

Aktualisiere `game/art/references/character/metadata.json` erst nach erfolgreicher Prüfung und trage dort alle acht Walk-Richtungen mit tatsächlich vorhandenen Framepfaden ein. Die South-Referenz bleibt unverändert.

Die aktuelle Runtime verwendet `game/art/2d/characters/player/char_farmer_male.svg` über `game/art/2d/duskroot_asset_manifest.json`. Integriere die neuen PNGs nur, wenn ein bestehender, validierter Atlas-/Manifest-Pfad dafür vorhanden ist. Ersetze den Runtime-Farmer nicht durch lose Einzelbilder und ändere keine Save-, Netzwerk-, Gameplay-, Farming-, Kamera- oder Lichtverträge. Wenn ein neuer Atlas nötig wäre, dokumentiere das als separaten nächsten Schritt statt eine halbfertige Integration zu behaupten.

## Prüfung und Belege

Erstelle einen kleinen Prüfbeleg oder eine Kontaktübersicht unter `artifacts/duskroot-character-walk/`, ohne Originalquellen zu überschreiben. Prüfe automatisiert:

- genau acht Walk-Richtungen;
- je Richtung genau 9 Frames;
- gleiche Maße, RGBA-Modus, Transparenz und Fuß-Baseline;
- vorhandene South-Dateien sind byteweise unverändert;
- keine Änderung an `duskroot_asset_manifest.json`, Save-/Netzwerk-IDs oder Gameplay-Code, sofern keine vollständig validierte Runtime-Integration möglich ist.

Führe danach `python3 tools/check.py` aus. Bei einem Fehler behebe nur den direkten Asset-Vertragsfehler und prüfe erneut. Keine unrelated Refactors.

Aktualisiere erst nach realer erfolgreicher Erzeugung und Prüfung `game/art/references/README.md`, `Documentation/art-direction.md` und den passenden Project-State-Eintrag mit dem tatsächlichen Status. Schreibe nichts als implementiert, was nur geplant oder wegen fehlender Bildgenerierung nicht erzeugt wurde.

## Abschlussbericht

Berichte knapp:

- welche sieben Richtungen tatsächlich erzeugt wurden;
- genaue Ausgabe- und Belegpfade;
- Frame-/Maß-/Baseline-Prüfergebnis;
- Ergebnis von `python3 tools/check.py`;
- ob die Runtime unverändert blieb;
- offene Blocker oder der separat notwendige Atlas-Schritt.
