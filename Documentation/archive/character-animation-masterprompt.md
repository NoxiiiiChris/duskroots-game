# Copy-Paste-Masterprompt: Wiederverwendbare Charakteranimationen

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

Current local Default revisions use [the reviewed eight-frame integration contract](../domains/characters/animation-integration.md).
The older frame counts and generation restrictions below remain historical;
do not use them to overwrite approved quality_v5 sources.

> **Deprecated für Duskroots-Asseterzeugung seit 2026-09-08.** Der folgende
> Text dokumentiert den früheren generischen Animationsworkflow. Er ist keine
> aktive Anweisung und darf weder Runtime-PNGs noch das Legacy-Manifest ändern.
> Der kanonische Ersatz ist
> `Documentation/prompts/duskroots-asset-generation-masterprompt.md` mit dem
> versionierten Stilprofil, technischen Validator und manueller Promotion.

Dieser Prompt ist die parametrisierte Basis für zukünftige Charaktere in
Duskroots. Die Werte in eckigen Klammern werden pro Charakter ersetzt.

```text
Arbeite im Repository:
[WORKSPACE_ROOT]

Erzeuge und integriere den 2D-Charakter [CHARACTER_ID] mit dem Label
[CHARACTER_LABEL]. Der Charakter muss über denselben validierten Manifest-,
Image-Sequence-, AnimatedSprite3D- und Testvertrag wie der bestehende Duskroot-
Charakter laufen. Arbeite zuerst durch Repository- und Quellenprüfung, danach
durch Asset-Erzeugung und Runtime-Integration.

## Parameter

- Character ID: [CHARACTER_ID]
- Label: [CHARACTER_LABEL]
- Referenzbasis: [REFERENCE_ROOT]
- Runtime-Variante: [RUNTIME_VARIANT_ROOT]
- Framegröße: [FRAME_WIDTH]x[FRAME_HEIGHT], Standard 256x256
- Pivot/Anchor: [ANCHOR], Standard [128, 192]
- Richtungen: [DIRECTIONS], Standard north, north-east, east, south-east,
  south, south-west, west, north-west
- Animationen: [ANIMATIONS], Standard idle, walk, run, jump, sit, sleep
- Input-/Gameplay-Hooks: [GAMEPLAY_HOOKS]
- Bestehende Clips, die unverändert bleiben müssen: [PRESERVE_CLIPS]

## 1. Quellen- und Scope-Vertrag

Verwende nur:

1. den Identitäts-/Base-Charakter unter [REFERENCE_ROOT];
2. die dort dokumentierten Richtungs- und Pose-Referenzen;
3. ausdrücklich freigegebene Charakteranimationsreferenzen unter
   game/art/references/generative ai/**/Character/**;
4. die bestehende Runtime-Dokumentation, den Manifestvertrag und die Tests.

Durchsuche keine UI-, Gebäude-, Umwelt-, Tier-, Item- oder VFX-Assets, wenn
deren Nutzung nicht ausdrücklich in [REFERENCE_SCOPE] erlaubt ist.

Originalreferenzen werden niemals überschrieben, verschoben oder direkt von
der Runtime geladen. Dokumentiere Quelle, Lizenzstatus, Ableitung und die
Byte-/Dateigrenze zwischen Referenz und Runtime-Kopie.

## 2. Profil- und Identitätsregeln

Die Identitätsreferenz ist wichtiger als eine fremde Bewegungsreferenz.
Bewahre Silhouette, Proportionen, Palette, Gesicht/Markierungen, Risse,
Accessoires, Fußpunkt, Canvas-Ausrichtung und Lesbarkeit. Übernehme aus einer
fremden Referenz nur Bewegungsphasen, Timing, Komposition und Qualitätsniveau.

Kein Flip-H, keine Rotation, kein Scale-Trick, kein Shader und kein wiederholtes
Einzelbild darf fehlende Animationen ersetzen.

Wenn eine gewünschte Aktion keine geeignete Referenz besitzt, leite sie aus
dem Charakterprofil und den nächstliegenden Bewegungsreferenzen ab. Benenne
diese Ableitung in der Provenienz. Erzeuge bei fehlendem verlässlichem
Raster-/Bildwerkzeug keine Platzhalter, sondern melde den Blocker.

## 3. Frame- und Clipvertrag

Für jede Richtung und jeden neuen Clip gilt:

- exakt [NEW_FRAME_COUNT] Frames, Standard 8;
- [WIDTH]x[HEIGHT] Pixel, Standard 256x256;
- RGBA, transparenter Hintergrund;
- harte, nearest-neighbor-fähige Pixelkanten;
- stabiler Anchor/Pivot und stabile Bodenlinie;
- korrektes Loop- oder One-Shot-Verhalten;
- deterministische Dateinamen frame_000.png bis frame_[N].png.

Der bestehende Walk-Clip [PRESERVE_CLIPS] bleibt mit seiner tatsächlichen
Frameanzahl und seinen Originalbytes erhalten. Nie stillschweigend normalisieren.

Standardsemantik:

- idle: Loop
- walk: Loop
- run: Loop
- jump: One-Shot oder definierter Airborne-Hold
- sit: Loop
- sleep: Loop

## 4. Runtime-Vertrag

Verwende den bestehenden Assetkatalog und die bestehende
SpriteAnimationSystem-Pipeline. Der Manifest-Eintrag muss mindestens enthalten:

- character_id;
- label;
- format image_sequences oder einen bereits validierten Atlas-Vertrag;
- sequenceRoot;
- frame width/height;
- anchor/baseline;
- directions;
- animation metadata mit fps, loop und konkreten Framepfaden.

Die kanonischen Runtime-Dateien liegen unter:

[RUNTIME_VARIANT_ROOT]/<animation>/<direction>/frame_000.png

Keine zweite hartcodierte Frame-Tabelle in Gameplay-Code einführen. Die
Charakterlogik muss über Profil-/Manifestdaten funktionieren und darf keine
Duskroot-spezifischen Sonderfälle enthalten.

Implementiere nur die in [GAMEPLAY_HOOKS] geforderten Zustände. Bestehende
Save-, Netzwerk-, Item- und Charakter-IDs bleiben stabil. Presentation-Overlay,
Occlusion, Glow und Billboard-Geometrie müssen exakt denselben Clip und Frame
verwenden wie der Hauptsprite.

## 5. Entwickler-Showcase

Falls [SHOWCASE_REQUIRED] wahr ist, ergänze ein lokales, nicht persistentes
Entwickler-Showcase. Es muss:

- über [SHOWCASE_INPUT] erreichbar sein;
- alle Animationen und Richtungen auswählbar machen;
- Frames, FPS und Loop/One-Shot anzeigen;
- dieselbe manifestbasierte Runtime laden wie das Spiel;
- keine Domain-, Save- oder Netzwerkmutation durchführen;
- einen sicheren Rückweg ins normale Spiel besitzen.

## 6. Tests und Abnahme

Erzeuge oder erweitere Tests für:

- sichere Pfade und fehlende Dateien;
- exakte Frameanzahl und Maße;
- RGBA/Transparenz, Pivot und Bodenlinie;
- alle konfigurierten Richtungen;
- Loop-/One-Shot-Metadaten und FPS;
- Zustandswechsel und Abbruchverhalten;
- Overlay-/Occlusion-Synchronität;
- Erhalt aller IDs und bewusster Preserve-Clips.

Führe den projektüblichen Aggregate-Check aus:

python3 tools/check.py

Führe zusätzlich einen Godot-Headless-Import und, wenn ein Showcase oder eine
grafische Änderung betroffen ist, einen echten Renderer-Lauf mit gespeicherten
Screenshots aus. Berichte statische, automatisierte und visuelle Evidenz
getrennt. Ein grüner Headless-Check ist keine visuelle Abnahme.

## 7. Dokumentation und Ergebnis

Dokumentiere nach erfolgreicher Integration:

- Quellenhierarchie und Provenienz;
- Profil-/Manifestvertrag;
- Runtime-Ausgabepfade;
- Preserve-Clips und ihre Frameanzahl;
- neue Gameplay-Hooks;
- Test- und Visual-Evidence;
- offene oder bewusst nicht implementierte Zustände.

Berichte niemals geplante, nicht geladene oder nicht visuell geprüfte Assets
als fertig. Der Abschlussbericht muss die tatsächlich erzeugten Dateien,
Manifeständerungen, Tests, Screenshots und offenen Risiken nennen.
```
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../domains/ui-and-input/typography.md).

Animation authoring/QA now uses the project-local [Duskroot animation skills](../../docs/animation-pipeline/README.md). See that index for source-backed references, candidate-only tests and explicit remaining limits. Older generic production prompt instructions are superseded for the body-part workflow; historical records remain evidence.
