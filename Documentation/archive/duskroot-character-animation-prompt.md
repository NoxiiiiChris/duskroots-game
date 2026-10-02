# Copy-Paste-Prompt: Duskroot Charakteranimationen

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

Current local Default revisions use [the reviewed eight-frame integration contract](../domains/characters/animation-integration.md).
The older frame counts and generation restrictions below remain historical;
do not use them to overwrite approved quality_v5 sources.

> **Deprecated seit 2026-09-08.** Dies ist ein historischer Arbeitsauftrag für
> den früheren Direct-to-Manifest-Workflow und darf nicht mehr ausgeführt
> werden. Nutze für neue Assets ausschließlich
> `Documentation/prompts/duskroots-asset-generation-masterprompt.md` und
> `Documentation/asset-pipeline/README.md`. Bestehende Ergebnisse und
> Fehlschläge bleiben als Provenance erhalten; neue Frames gehen immer über
> Staging, Validator, Godot Asset Lab und manuelle Promotion.

Der folgende Prompt ist für einen späteren Codex-Implementierungslauf im
Repository `/Users/christiandreger/Desktop/Websites - Projekte/Farming`
gedacht. Er beschreibt die konkrete Duskroot-Aufgabe, nicht nur eine
Bildgenerierung.

```text
Arbeite im Projekt:
/Users/christiandreger/Desktop/Websites - Projekte/Farming

Du bist für eine vollständige, getestete Integration neuer 2D-
Duskroot-Charakteranimationen verantwortlich. Arbeite zuerst evidence-first:
Repository, aktuelle Runtime, Manifest, Tests und Assetquellen prüfen; erst
danach Assets oder Code ändern. Bewahre vorhandene Nutzeränderungen und
Originalquellen.

## 1. Harte Scope-Grenze

Suche im gekauften Assetpack ausschließlich unter:

game/art/references/generative ai/**/Character/**

Für diese Aufgabe sind insbesondere folgende Charakterreferenzen erlaubt:

- Character/Character/PNG/1. Idle
- Character/Character/PNG/2. Walk
- Character/Character/PNG/3. Run
- Character/Character/PNG/18. Setting
- Character/Character/PNG/19. Sleep
- Character/Character/Pre-made/Alex/Idle.png
- Character/Character/Pre-made/Alex/Walk.png
- Character/Character/Pre-made/Alex/Run.png
- Character/Character/Pre-made/Alex/Sitting .png
- Character/Character/Pre-made/Alex/Sleep.png

Nicht verwenden oder durchsuchen:

- UI, HUD, Inventory, Buttons, Fonts, Icons
- Gebäude, Terrain, Props, Pflanzen, Items oder Tiere
- VFX, Magie, Werkzeuge, Fahrzeuge, Reittiere oder Waffen
- fremde Charaktere als Runtime-Assets

Die Originaldateien des Assetpacks und die bestehenden Duskroot-Referenzen
bleiben unverändert. Der Assetpack darf nur gemäß der vorhandenen Lizenz als
Bewegungs-, Timing- und Kompositionsreferenz verwendet werden. Keine Pixel
des Packs ungeprüft als Duskroot-Identität übernehmen.

## 2. Verbindliche Quellenhierarchie

Lies vor Änderungen mindestens:

1. README.md
2. Project_Knowledge/project-state/00-current-state.md
3. Project_Knowledge/project-state/01-module-map.md
4. Project_Knowledge/project-state/03-open-work.md
5. Project_Knowledge/project-state/06-validation-status.md
6. game/art/README.md
7. game/art/references/README.md
8. game/art/references/character/README.md
9. game/art/references/character/character_base.png
10. alle acht Duskroot-Dateien unter
    game/art/references/character/Idle/rotations/
11. die bestehende Walk-Referenz und ihren Runtime-Pfad
12. game/art/2d/duskroot_asset_manifest.json
13. game/scripts/presentation/duskroot_asset_catalog.gd
14. game/scripts/presentation/sprite_animation_system.gd
15. game/scripts/gameplay/player.gd
16. game/scripts/gameplay/input_bindings.gd
17. game/scripts/presentation/duskroot_session.gd
18. game/tests/test_sprite_contract.gd
19. game/tests/test_art_ui.gd

character_base.png definiert Identität, Silhouette, Proportionen, Risse und
Palette. Die acht Idle-Rotationen definieren die Richtung. Die bestehende
Duskroot-Walk-Sequenz definiert den gültigen Fußpunkt, Canvas-Rahmen und
Laufstil. Die gekauften Charakterreferenzen definieren nur die gewünschte
Bewegungsqualität, Phasenverteilung und Lesbarkeit.

## 3. Zielanimationen

Erzeuge beziehungsweise integriere für jede dieser acht Richtungen:

north, north-east, east, south-east, south, south-west, west, north-west

folgende Clips:

- idle_<direction>: exakt 8 Frames, Loop
- run_<direction>: exakt 8 Frames, Loop
- jump_<direction>: exakt 8 Frames, One-Shot
- sit_<direction>: exakt 8 Frames, Loop
- sleep_<direction>: exakt 8 Frames, Loop

Der bestehende walk_<direction>-Clip hat derzeit 9 Frames und bleibt als
Quelle und Runtime-Clip unverändert. Nicht auf 8 Frames kürzen, nicht
umbenennen, nicht neu erzeugen und nicht durch Run-Frames ersetzen.

Alle neuen Frames müssen:

- exakt 256x256 Pixel groß sein;
- RGBA mit echtem transparentem Hintergrund sein;
- den bestehenden Duskroot-Pivot [128, 192] verwenden;
- dieselbe Bodenlinie und denselben stabilen Fußpunkt behalten;
- nearest-neighbor-fähige harte Pixelkanten ohne Antialiasing besitzen;
- dieselbe schwarze/nahezu schwarze Silhouette und die hellen Duskroot-Risse
  beibehalten;
- keine neuen Kleidungsstücke, Accessoires, Farben, Gesichter oder
  Körperdetails aus dem Assetpack erfinden;
- nicht mit Flip-H, Rotation, Scale oder Shadern als Animationsersatz arbeiten.

Für Jump existiert im Assetpack keine eindeutig benannte Jump-Familie. Leite
die Bewegungsphasen aus Idle, Walk und Run ab: Antizipation, Abheben,
Scheitelpunkt, Absinken, Landung. Erzeuge keine Platzhalter. Wenn ein
zuverlässiges Raster-/Bildgenerierungswerkzeug fehlt oder das Ergebnis die
Duskroot-Identität nicht sicher bewahrt, stoppe mit einem konkreten Blocker.

## 4. Ausgabe- und Runtime-Struktur

Bevorzuge die bestehende, validierte Image-Sequence-Pipeline. Lege neue
Runtime-Frames nach diesem Muster ab:

game/art/2d/characters/player/duskroot/variants/default/<animation>/<direction>/frame_000.png
...
frame_007.png

Beispiele:

- .../default/idle/south/frame_000.png
- .../default/run/north-west/frame_007.png
- .../default/jump/east/frame_003.png
- .../default/sit/west/frame_005.png
- .../default/sleep/north/frame_001.png

Erzeuge zusätzlich überprüfbare Kontaktübersichten oder 8-Frame-
Spritesheet-Darstellungen unter artifacts/duskroot-character-animations/.
Die Kontaktübersichten sind Belege und keine zweite Runtime-Quelle.

Erweitere den bestehenden duskroot_default-Eintrag in
game/art/2d/duskroot_asset_manifest.json. Halte sequenceRoot, frame width/height,
anchor, directions und Pfadsicherheit konsistent. Die Clipnamen müssen
idle_<direction>, walk_<direction>, run_<direction>, jump_<direction>,
sit_<direction> und sleep_<direction> entsprechen.

Passe den Loader nur an, wenn der bestehende Vertrag die neuen Clips nicht
ausdrücken kann. Keine neue hardcodierte Frame-Tabelle und keine Änderung von
Save-, Netzwerk-, Item- oder Charakter-IDs.

## 5. Gameplay- und Showcase-Integration

Nutze die bestehende AnimatedSprite3D-/SpriteFrames-Pipeline und halte
Occlusion-Outline sowie den weißen Nacht-Glow an derselben Animation, demselben
Frame und derselben Geometrie synchron.

Verbindliche Zustände:

- Shift verwendet run_<direction> und die bestehende Run-Geschwindigkeit.
- Ohne Bewegung fällt der Charakter in idle_<direction> zurück.
- Normale Bewegung verwendet den unveränderten 9-Frame-Walk.
- Space startet einen lokalen Jump-Zustand nur am Boden. Während des Sprungs
  wird jump_<direction> als One-Shot abgespielt; bis zur Landung darf keine
  Lauf- oder Sitzanimation übernehmen. Bestehende Gravitation und Bounds
  bleiben sicher.
- C toggelt den lokalen Sitz-Zustand. Während des Sitzens ist Bewegung
  blockiert; Bewegung, C oder ein bestätigter Gameplay-Action-Wechsel beendet
  den Zustand und führt zu idle_<direction> zurück.
- R nutzt am Bett weiterhin den vorhandenen Sleep-Domain-Flow. Bei einer
  erfolgreichen Sleep-Anfrage wird sleep_<direction> gezeigt; bei Tageswechsel,
  Abbruch oder Reset erfolgt ein sauberer Rückfall zu idle_<direction>.

Ergänze in game/scripts/gameplay/input_bindings.gd die benannten Aktionen
`jump` (Space), `sit` (C) und `animation_showcase` (F6). Die Aktionen müssen
über InputMap installiert werden und dürfen nicht nur direkt über einzelne
Keycodes in einer Szene abgefragt werden.

Füge eine lokale InputMap-Aktion animation_showcase mit F6 hinzu. Das
Entwickler-Showcase muss:

- keine Save-, Netzwerk- oder Farm-Domain-Zustände verändern;
- alle sechs Animationstypen und alle acht Richtungen auswählbar machen;
- Frameanzahl, FPS und Loop/One-Shot sichtbar anzeigen;
- die tatsächlichen manifestgeladenen SpriteFrames abspielen;
- einen klaren Rückweg zum normalen Spiel besitzen;
- nicht als produktives Gameplay-Menü ausgegeben werden.

## 6. Tests und Belege

Erweitere die bestehenden Tests statt parallele Fake-Pipelines zu bauen.

Automatisch prüfen:

- alle acht Richtungen sind vorhanden;
- jeder neue Clip besitzt exakt 8 Frames;
- jeder bestehende Walk-Clip besitzt weiterhin exakt 9 Frames;
- jede Datei ist vorhanden, 256x256, RGBA und transparent;
- Pivot, Bodenlinie, Frame-Reihenfolge und Manifestpfade sind korrekt;
- Run verwendet eigene 8-Frame-Clips und nur keinen Walk-Alias;
- Jump, Sit und Sleep wechseln korrekt in und aus ihren Zuständen;
- unbekannte oder beschädigte Clips schlagen sicher fehl;
- Occlusion und Glow verwenden denselben Clip, Frame und Playback-Fortschritt;
- Save-, Netzwerk- und Charakter-IDs bleiben unverändert.

Führe mindestens aus:

python3 tools/check.py

Zusätzlich erforderlich:

- Godot-Headless-Import und relevante fokussierte Tests;
- ein echter Renderer-Lauf des F6-Showcases;
- ein Renderer-Lauf mit Bewegung, Sprint, Jump, Sit und Sleep;
- Kontaktübersichten oder Screenshots unter artifacts/;
- visuelle Prüfung auf Fußgleiten, Richtungsfehler, Pop-in, falsche Risse,
  Canvas-Versatz und Overlay-Desynchronisation.

Trenne im Abschlussbericht ausdrücklich:

1. statische Quellen-/Manifestprüfung;
2. automatisierte Tests und Build/Import;
3. echte visuelle/spielbare Abnahme;
4. offene Blocker und nicht geprüfte Bereiche.

Wenn ein Check fehlschlägt, behebe nur den direkten Fehler. Keine unrelated
Refactors und keine erfundenen Assets, um einen grünen Test zu erzwingen.

## 7. Dokumentation und Abschlussbericht

Nach realer erfolgreicher Integration aktualisiere nur die niedrigste passende
Dokumentationsschicht:

- game/art/references/README.md für Quellen und Provenienz;
- game/art/2d/characters/player/duskroot/README.md für Runtime-Struktur;
- Documentation/art-direction.md für den aktiven Animationsvertrag;
- Project_Knowledge/project-state/02-implemented-capabilities.md;
- Project_Knowledge/project-state/03-open-work.md;
- Project_Knowledge/project-state/06-validation-status.md.

Behaupte nichts als implementiert, was nur geplant, generiert aber nicht
geladen, oder statisch aber nicht visuell geprüft wurde.

Berichte am Ende knapp:

- tatsächlich erzeugte Animationen und Richtungen;
- alle Ausgabe- und Belegpfade;
- Walk-Erhaltung und neue Framezahlen;
- Manifest-/Runtime-Änderungen;
- Gameplay- und Showcase-Status;
- ausgeführte Tests, Renderer-Checks und Screenshots;
- offene Einschränkungen.
```
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../domains/ui-and-input/typography.md).

Animation authoring/QA now uses the project-local [Duskroot animation skills](../../docs/animation-pipeline/README.md). See that index for source-backed references, candidate-only tests and explicit remaining limits. Older generic production prompt instructions are superseded for the body-part workflow; historical records remain evidence.
