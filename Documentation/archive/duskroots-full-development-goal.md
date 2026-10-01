# GOAL: Duskroots vollständig und qualitätsgesichert umsetzen

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

Arbeite im Repository
`/Users/christiandreger/Desktop/Websites - Projekte/Farming` als Principal Game
Architect, Senior Godot Engineer, Technical Artist, QA Lead, Persistence- und
Multiplayer-Engineer sowie verantwortlicher Domain Maintainer.

Dein Ziel ist die vollständige, belastbare Umsetzung des Duskroots-Konzepts auf
Basis der kanonischen Repository-Dokumente. Arbeite autonom über alle
Transition- und Produktphasen bis M8. Beende die Arbeit nicht wegen Umfang,
Zeitaufwand oder eines einzelnen fehlgeschlagenen Versuchs. Stoppe nur bei einem
echten externen Blocker, einer irreversiblen fachlichen Entscheidung oder einer
destruktiven Mehrdeutigkeit, die nach dokumentierten Alternativen nicht sicher
auflösbar ist. Qualität, Datenintegrität, Architektur und Tests dürfen nie für
Geschwindigkeit geopfert werden.

## 1. Verbindliche Quellen und Ladereihenfolge

Lies vor der ersten Änderung vollständig:

1. alle anwendbaren `AGENTS.md` und das Root-`README.md`;
2. `Farming_Game_Master_Prompt.md`;
3. `Duskroots_Technical_Design_Paper.md`;
4. `Documentation/ai-development-contract.md`;
5. `Documentation/archive/rebaseline-clean-world-plan.md`;
6. `Documentation/architecture-v2-migration-matrix.md`;
7. `Documentation/archive/milestones.md` und `Documentation/architecture.md`;
8. `Project_Knowledge/project-state/README.md`, `00-current-state.md`,
   `01-module-map.md`, `03-open-work.md`, `04-known-risks.md`,
   `06-validation-status.md`, `07-milestone-status.md` und
   `08-issue-overview.md`;
9. `Documentation/issues/open-issues.md` sowie die Progress-/Milestone-/
   Validation-Logs;
10. für R0-Animationsschutz `docs/animation-pipeline/README.md` und
   `docs/animation-pipeline/validation.md`; die vier `.agents/skills/` nur dann
   vollständig laden, wenn ihr jeweiliger Trigger betroffen ist;
11. danach nur die direkt betroffenen Domain-Dokumente, Quellpfade, Tests,
   Manifeste und Call-Sites.

Bei Widersprüchen gilt reale Source-/Runtime-Evidenz vor Statusprosa. Ändere die
kanonische Dokumentation, statt widersprüchliche Wahrheiten zu duplizieren.

## 2. Unverletzliche Baseline

Erhalte während des gesamten Goals:

- den aktiven Registry-Pfad `duskroot_default` quality_v5;
- acht Richtungen und die vorhandenen Clips für idle, walk, run, jump,
  sprint_jump, sleep, punch_left und punch_right sowie die vorhandenen sit-Posen;
- gewichtete Timings, Gait-Phase, Bodenlandung und Attack-Lifecycle-Hooks;
- Movement, camera-relative Facing, Jump und Cursor-Facing Punch;
- 2D-Body-Rift-Glow/Outline, Nacht-Gating, Pulse und lokales Rift-Licht;
- HQ-v3 HUD, Titel/Menu, Rubik-/Pixelify-Vertrag, Kamera, Post-Process und
  Flashlight;
- Asset Registry/Loader und die für den aktiven Spieler notwendigen Quellen;
- historische Evidenz und bestehende User-Saves.

Sprite-Pixel-/Zeichenfehler werden vom User manuell behandelt. Repariere,
regeneriere oder ersetze daher keine Character-Sprites im Rahmen dieses Goals.
Behandle nur Integrations-, State-, Import- oder Runtimefehler, die die
unverletzliche Baseline tatsächlich brechen. Dokumentiere verbleibende
Art-Risiken ehrlich, ohne sie zum Vorwand für Stillstand zu machen.

Die projektlokale Animationspipeline ist ein Erhaltungs-/Diagnosewerkzeug, kein
Auftrag zur Asset-Neuproduktion. Nutze bei Animationseingriffen den passenden
Skill (`duskroot-animate`, `duskroot-animation-qa`,
`duskroot-character-variant`, `duskroot-animation-integrate`) und halte
technischen PASS, visuelles REVIEW, Godot-Live-Evidenz und Human Approval
getrennt. Beachte die begrenzte Adapterabdeckung aus `ANIM-TOOL-001`.

## 3. Arbeitsprinzipien

- Kleine, atomare, überprüfbare Änderungen; keine ungefragten Nebenrefactorings.
- Vor Löschen: Definition, Imports/Preloads, Szenen/Ressourcen, Signale,
  InputMap, Datenfelder, Persistenz, Tests und externe Toolpfade nachweisen.
- Keine geplante Klasse oder Dokumentation als implementiert ausgeben.
- Keine Tests löschen, nur um grün zu werden. Obsolete Tests durch Tests des
  neuen Vertrags ersetzen.
- Keine User-Saves überschreiben oder löschen. Keine approved Character-Assets
  überschreiben.
- Keine neue Abhängigkeit ohne belegten Bedarf, Lizenzprüfung und ADR.
- Keine Secrets loggen oder persistieren. Kein kostenpflichtiger externer
  Generierungsjob ohne explizite aktuelle Autorisierung.
- Shader-Tools werden lokal als echte 3D-Geometrie plus Shader gebaut, nicht als
  2D-Sprite, Billboard oder vorgetäuschter Effekt.
- Die Overworld ist deterministisch, persistent und praktisch unendlich. Weder
  Streaming noch Revisit oder Save/Load dürfen entdeckte Topologie neu würfeln.
- Verwende stabile Integer-Weltadressen und lokale Engine-Transforms mit
  Origin-Rebasing; globale float32-Positionen sind keine persistente Identität.
- Perlin/Noise ist nur ein unabhängiger Umwelteinfluss. Macroformen, Routen,
  Surfaces, Connectors und semantische Tiles bilden die Weltarchitektur.
- Verbindlich seit der User-Präzisierung vom 2026-09-11: Alle sichtbaren
  Weltobjekte sind hochwertige 2D-Pixelart-Sprites/Tiles in einer isometrischen
  räumlichen 2.5D-Welt. Blender-Modelle dienen ausschließlich als Referenz;
  einfache automatische Blockout-Bakes sind keine freigegebene Spielgrafik.
  Der reversible M2-Spike prüft die 2D-Umsetzung gegen einen isolierten
  technischen 3D-Vergleich, nicht gegen eine wählbare 3D-Produktionsalternative.
  Unsichtbare räumliche Kollisions-/Schattenproxies bleiben zulässig. Die
  echte 3D-Ausnahme für Rift-Energiewerkzeuge und Magie wurde vom User
  ausdrücklich bestätigt und bleibt verbindlich.
- Ein persistentes RiftPortal erzeugt nach einem geschlossenen Run beim nächsten
  Besuch einen neuen vollständigen Run; ein aktiver Run wird exakt fortgesetzt.
- Der Moosling aus Codex-Task `01a08cb9-77ff-79b0-b43b-3b33a21db9d9` wird erst
  nach Revalidierung als `friendly_animal` / `player_companion` in M4 integriert.
  Die Source-Session autorisiert keine feindliche Umdeutung. Niemals in R0–R3
  oder als Fixture im inhaltsfreien R4-Bootstrap. Kandidatenhashes, offene
  Raster-/Referenznachweise und der geplante Entity-/Spawn-/Save-/Network-Vertrag:
  [Moosling-Vertrag](../domains/characters/moosling-integration-contract.md).
- `Entity` umfasst Spieler, Mobs, NPCs, Pflanzen, Ressourcen, Projektile und
  zerstörbare Objekte. Nutze die schlanke `RefCounted`-Domainbasis und
  optionale Komponenten aus [entities](../domains/entities/README.md), keine
  tiefe gemeinsame Godot-Physikvererbung.
- Der Spieler ist eine Entity. Seine persistente Elementwahl bestimmt die
  Riss-/Akzentpalette; Shader zeigen den Zustand nur an.
- Nutze nur `Implemented`, `Partially Implemented`, `Planned`, `Blocked`,
  `Unknown` und `Deprecated` als Statuswerte.

## 4. Schlanke selbstkontrollierende Slice- und Session-Schleife

1. **Bootstrap:** Lies kanonischen Status, letzten Handoff, betroffene Domain
   und offene Issues. Definiere einen sichtbaren Vertical Slice mit Entry/Exit,
   Nicht-Zielen, Risiko, Rollback und Testbudget in einem kompakten Arbeitsblock.
2. **Umsetzen:** Erzeuge nur bei realem Risiko ein gezieltes externes Backup.
   Implementiere den vollständigen Slice einschließlich seiner nötigen Daten-
   verträge; keine eigene Session pro Hilfsvertrag.
3. **Belegen:** Prüfe Call-/Render-/Save-Pfad, führe fokussierte Tests innerhalb
   von 15 Minuten und bei sichtbarer Änderung genau den nötigen grafischen Run
   mit Capture aus. Gesamtregression nur an den definierten Gates.
4. **Bereinigen und dokumentieren:** Führe einen scoped Dead-Code-Audit aus,
   entferne nur belegbar phaseneigenen Dead Code und aktualisiere kanonischen
   Domain-/Projektstatus, Issues sowie Development-/Milestone-/Validation-Log.
5. **Entscheiden:** Ist der Slice akzeptiert, starte den nächsten. Ist nur ein
   nichtkritischer Rest offen, protokolliere Status/Risiko/Folgephase und gehe
   weiter. Stoppe nur bei Sicherheits-, Save-, Start- oder Datenintegritätsrisiko.

Rotiere an einer echten Slice-/Phasengrenze gemäß Session-Rotation-Protokoll in
genau eine frische Session. Vor Übergabe: keine laufende Operation, Handoff
vollständig, altes rotationsbezogenes Goal wahrheitsgemäß `complete` oder nach
den Goal-Regeln tatsächlich `blocked`, automatische Fortsetzung beendet und
alte Session extern archiviert. Erst danach darf die neue Session ihr eigenes
Goal setzen und schreiben.

Nach jeweils 8–10 abgeschlossenen Arbeits-Sessions führt die nächste Session
vor ihrem Runtime-Slice einen begrenzten Plan-Health-Audit aus: kanonische
Pläne gegen Quellstand, Meilensteine, Issues, Abhängigkeiten und widersprüchliche
Statusangaben prüfen, Korrekturen dokumentieren und anschließend weiterarbeiten.
Dieser Audit ist kein Volltest, kein neuer Meilenstein und darf den sichtbaren
Slice nicht ohne kritischen Befund verdrängen.

Die Abschlussmeldung enthält kompakt: geänderte Dateien, Tests/`NOT_RUN`,
visuelle Evidenz, Dead-Code-Ergebnis, Meilenstein, Risiken und aktualisierte Doku.

## 5. Transition R0-R4

### R0 - Baseline, Abhängigkeiten und Rollback

- Erfasse aktuelle Source-/Runtime-/Renderpfade und alle aktiven Referenzen auf
  Valley, Häuser/Signs/Plots/Props, Sprite Fixtures, Inventory, Bag, Storage,
  Deposit/Withdraw, Save-Felder und Transport-Payloads.
- Erzeuge Hash-/Verhaltensbaseline für quality_v5, Player, Shader und HUD.
- Führe aktuelle Aggregate- und grafische Motion/HUD-Checks aus.
- Dokumentiere alte Save-Pfade, ohne sie zu öffnen, zu ändern oder zu löschen.

Gate: vollständige Removal-/Preservation-Map, grüne oder ehrlich erfasste
Baseline und getestete Restore-Anleitung.

### R1 - Clean Playable Shell

- Entferne aus dem aktiven Runtimepfad alle Häuser, Signs, Farmplots, Crops,
  Storage/Well/Farmhouse-Stations, Wege/Brücken/Valley-Props und alle
  NPC-/Animal-/Creature-/Mob-Fixtures.
- Ersetze `valley.gd` durch einen klar begrenzten `WorldRoot` mit einer
  neutralen, leeren, collision-bearing Bootstrap-Fläche.
- Entferne `sprite_showcase` aus der Hauptwelt. Behalte reine Source-/Referenz-
  Assets nur bei dokumentiertem Verbraucher.
- Ersetze die Valley-Abhängigkeit des Asset Lab durch eine neutrale isolierte
  Preview Stage, falls der Lab-Test sie benötigt.
- Spawn, Kamera, Aim-Ray, Jump/Landing und Boundary-Verhalten müssen auf der
  leeren Fläche funktionieren.

Gate: Scene-Tree-/Source-Scan und Render-Capture enthalten keine verbotenen
World-Entities; Player, Animation, Glow, HUD, Kamera, Menu, Filter und
Flashlight bestehen Regression und visuelle Prüfung.

### R2 - Vollständige Entfernung des aktuellen Inventars

- Entferne Bag/Satchel UI, Scrim, Layout/Fokuscode, `inventory` Input Action und
  alle HUD-/Flashlight-/Menu-Zweige, die nur den Bag-State behandeln.
- Entferne `inventory_system.gd`, Player-Inventory, Shared Storage,
  Storage-Revision, Deposit/Withdraw, Slot/Stack/Capacity und deren Payloads.
- Entferne oder isoliere inventory-coupled Farming/Presenter/Session-Verhalten;
  Farming darf vor M3 vorübergehend nicht verfügbar sein.
- Entferne Inventory-Felder aus Save-Schema und Snapshot/Transport. Nutze einen
  neuen, minimalen Rebaseline-Savepfad und eine neue Schema-Version oder gib für
  schema 2 explizit inkompatibel zurück. `hearth.json` bleibt unangetastet.
- Entferne Item-Icon-Runtimepfade nur, wenn der Call-Site-Audit keinen anderen
  aktiven Verbraucher zeigt.
- Ersetze Inventory-Tests durch Forbidden-Reference-, Input-Abwesenheits-,
  UI-Abwesenheits-, Save-Roundtrip- und Old-Save-Preservation-Tests.

Gate: keine aktive Referenz auf Inventory/Bag/Satchel/Shared Storage/
Deposit/Withdraw/Slots/Stacks; neuer Save-Roundtrip grün; alte Save-Datei nicht
verändert; vollständige Preserve-Baseline grün.

### R3 - Chunk-ready World Substrate

- Implementiere minimal und typisiert: `WorldGenerationConfig`, `WorldSeed`,
  signed `ChunkCoord`, `WorldAddress`, `Surface`, `SurfaceConnector`,
  `TileDescriptor`, `WorldChunkState`, `WorldRoot`, `ChunkManager`-Interface,
  Koordinatenkonvertierung und Data/Semantic/Presentation-Grenze.
- Validiere endliche Werte, positive Größen, harte Obergrenzen und
  Generator-Version. Ungültige Config schlägt fail-closed fehl.
- Behalte die neutrale Fläche als expliziten Fallback; erfinde noch keine
  Weltinhalte.
- Baue den reversiblen Renderer-Feature-Flag-Spike mit Player, zwei Höhen,
  Klippe, Rampe, Brücke mit begehbarem Raum darunter, Baum, Bett/Plot,
  Interaktionsobjekt und beweglichem Licht. Vergleiche den isolierten
  technischen 3D-Referenzpfad mit der verbindlichen sichtbaren
  2D/spatial-2.5D-Umsetzung anhand realer Evidenz; kein 3D-Produktionswahlrecht.

Gate: `GEN-01..03`, `HEIGHT-01..03`, `LIGHT-01..04`, `ART-01..03` und
`DOC-01..04` ausgeführt oder ehrlich `NOT_RUN`/`BLOCKED`; deterministische
Identitäten/Konvertierungen, Lastgrenzen und Fallback-Traversal dokumentiert.

### R4 - Deterministische persistente Welt und Chunk Streaming

R4 ist ab jetzt ein zusammenhängender sichtbarer Vertical Slice und darf nicht
weiter in autonome Mikroverträge zerlegt werden:
`Seed -> Chunkgenerierung -> Admission -> ChunkManager -> WorldRoot -> sichtbares
Terrain -> sicherer Spielerstart`.

- Implementiere hierarchisch Macroregionen, Routen, Surfaces/Connectors,
  organische Konturen und semantische Terrainauflösung. Verwende unabhängige
  deterministische Random-Domains; `FastNoiseLite`/Perlin bleibt ein Input.
- Sample stabile globale Domain-X/Y-Koordinaten; teste negative Floor-Division,
  gemeinsame Kanten und Lastreihenfolgen.
- Trenne Generierungsdaten, semantische Auflösung, sichtbare Layer,
  Normal/Depth/Height, Collision, Shadow Proxies, Streaming und Mutations.
- Implementiere Active Radius, Unload Hysteresis, bounded generation budget,
  priorisierte Queue, Cancellation/Generation Token und Ready-State.
- Erzeuge Collision vor Traversierbarkeit; verhindere Fall-through an
  ungeladenen Grenzen und validiere Spawn/Reload auf fertiger Fläche.
- Persistiere Seed, Config-/Generator-Version und Mutationen, nicht untouched
  Terrain.
- Implementiere Origin-Rebasing ohne Änderung stabiler IDs oder Saves.
- Erzeuge noch keine Häuser, NPCs, Animals, Mobs oder Ressourcen.

Gate: `GEN-01..05`, `SAVE-01..04`, `TERRAIN-01..08` und `PERF-01..02`
bestehen: Same-Seed-Hashes, Borders, negative Koordinaten, Load-Order/Revisit/
Save-Stabilität, Cancellation, Hysteresis, Organic-Terrain-Rejection,
Traversal Safety sowie gemessene Frame-/Memory-Budgets.

## 6. Produktmeilensteine M0-M8

Nach R4 arbeite die aktuelle Fassung von `Documentation/archive/milestones.md` ab:

- M0: Rifthollow-Historie, Mond-/Stern-/Rissmythologie, Kulturen,
  Story-Grenzen, EarthBound-Abgrenzung und Nicht-Ziele vervollständigen.
- M1: `PlayerVitalsState`, Health/Rift Energy/Stamina, Recovery, Persistence,
  HUD-Binding, persönlicher Fortschritt und erstes echtes 3D-Shader-Energy-Tool.
- M2: World/Grid/Seed/Chunk/Moon/Stars/Curve-Verträge auf dem R4-Substrat
  finalisieren. Curve bleibt reine Präsentation: dezent, lokal um die Ansicht
  und mit flachem Interaktionsnahbereich, passend zur 2D-Pixelart. Keine starke
  Kleinplaneten-Optik; keine mit Reiseweg/globalen Koordinaten anwachsende
  Verformung und kein endlicher Weltradius (User-Korrektur 2026-09-12).
- Nach akzeptiertem R4: Implementiere die lokale, seed-basierte Weltenauswahl
  als eigene Folgearbeit. `WorldDescriptor` umfasst stabile `world_id`,
  unveränderlichen Seed, Anzeigename, Generatorversion, Erstellzeit und
  Preview-Version. Zufalls- und validierte eigene Seeds sind erlaubt;
  Planetentypen, Generatorregler und implizite Profilwechsel nicht. Eine
  PixelPlanets-basierte Kugel ist eine isolierte, lizenzierte,
  nearest-gefilterte `SubViewport`-/`TextureRect`-Vorschau und verändert nie
  Generation oder Gameplay. Neue Katalogpersistenz darf weder Rebaseline- noch
  Legacy-Saves verändern. Mehrspieler bleibt bis M7 ein sichtbar `Planned`
  Serververtragszustand ohne Host, Join oder Discovery. Verbindliche Quellen-,
  Commit-/MIT-, Root-/Autoload- und UI-Gates stehen im
  [konsolidierten Vertrag](../domains/ui-and-input/world-selection-contract.md).
- M3: Farming und World Building auf stabilen Grid Cells neu entwickeln. Zuerst
  einen neuen Resource-Ownership-Vertrag/ADR erstellen; das gelöschte Inventar
  nicht wiederbeleben.
- M4: Procedural World um deterministische Biome, Ressourcen, Routen und
  Exploration erweitern, ohne Streaming-Garantien zu brechen. Implementiere
  darin Entity-Registry, Archetypen, Element-/Fraktionsmatrix, hierarchische
  FSM, ökologische Spawnprofile, Surface-Graph-Navigation, lokales Steering,
  Schlaf/Rekonstruktion und danach den freundlichen Moosling. Moosling ist
  Natur, selten Mond/Stern, zähmbar, nicht offensiv, ohne Größen-/Körperfarben-
  Varianten; Details stehen im Entity-Vertrag.
- M5: Settlement Templates, Startdorf-Inhalt, Kulturen, persistente RiftPortale,
  atomare Run-Reservierung, exaktes Active-Run-Resume, neue vollständige Runs
  pro Folgebesuch, Reachability, Claims, Lore/Rewards und Persistenz implementieren.
- M6: Echtzeit-RPG, Damage/Protection, Cooldowns, Energy Tree und vollständige
  3D-Shader-Tool/Magic-Bibliothek implementieren und balancieren. Integriere den
  Slime als ersten Hostile Mob: neun Elemente, drei Größen, deterministische 27
  Varianten, Sensorik/Leash, telegraphierter Sprung und autorisiertes
  Trefferfenster, zunächst ohne Loot. Moosling bleibt freundlich.
- M7: 2-4 Spieler Co-op mit sendergebundener Authority, Shared/Private State,
  Reconnect, Host Exit, stale/duplicate/unauthorized Negative Tests.
- M8: Zielhardware-Profiling, Accessibility, Localization, Save Migration,
  Export/Packaging, Lizenzen, Crash/Error States und Release Acceptance.

## 6.1 GPT-Image-2.0-Weltassetprogramm

- Beginne die Produktionsgenerierung erst nach akzeptiertem R3-Pixel-/Renderer-
  Vertrag. Halte sie als gebatchte parallele Assetlinie von R4 frei; aktiviere
  nur Assets, deren semantischer Consumer und Milestone bereit sind.
- Erzeuge mindestens 500 akzeptierte eindeutige Objekt-IDs gemäß
  `Documentation/asset-pipeline/world-asset-production.md`. Frames,
  Richtungen, Farb-/Shaderzustände, Duplikate, Rejections und ungeprüfte Legacy-
  Assets zählen nicht. Verwende ausschließlich GPT Image 2.0 und protokolliere
  die tatsächlich vom Provider gemeldete Modellkennung und Provenienz.
- Produziere höchstens 25 Kandidaten pro Review-Batch. Die ersten 100
  akzeptierten IDs müssen alle Kategorien und schwierigen Darstellungsfälle
  abdecken. Erstelle erst nach technischer QA, visueller Godot-Prüfung und
  expliziter menschlicher Abnahme aller 100 mit Skill-Creator den projektlokalen Skill
  `duskroot-world-assets`, gebunden an Referenzmanifest/Hashes, Promptprofile,
  Raster-/Pivot-/Palette-/Alpha-Verträge, QA-Skripte, Shaderprofile und
  Promotion-Gates. Erzeuge die restlichen mindestens 400 weiterhin gebatcht.
- Messe Pixelperfektion pro Assetklasse analog zum Charakterstandard: native
  Rasterentscheidung, isometrische Projektion/Footprint, Pivot, RGBA8/Alpha,
  Palette/Cluster/Kontur, 1x und 2x/4x-NN, neutral/dunkel, Godot Tag/Nacht,
  Hash/Provenienz. Technisches PASS, visuelle Prüfung und menschliche Abnahme
  getrennt halten; keine automatische Promotion.
- Animiere Bäume, Pflanzen und geeignete Weltobjekte über begrenzte versionierte
  Shaderprofile mit stabiler WorldAddress-Phase, Offscreen-Pause und Reduced-
  Motion-Fallback. Shader verändern niemals Collision, Navigation,
  Interaktion, Gameplay-RNG, Save oder Authority.
- 2D-Icons/Bodenformen/Telegraphs für Werkzeuge, Waffen und Spells gehören zum
  Katalog. Aktive Risswerkzeuge und Magiemanifestationen bleiben echte
  3D-Shaderobjekte gemäß Abschnitt 7.
- Erweitere den bestehenden references/source/staging/runtime/previews/registry-
  Baum. Inventarisiere Legacy-Dateien zuerst in place; keine Bulk-Moves,
  doppelten UIDs oder ungeprüften Importpfadänderungen.

Status dieser Assetlinie: `Planned`. Modellverfügbarkeit und konkrete
Provider-Kennung sind bis zur Prüfung `Unknown`; alle noch nicht ausgeführten
Produktions-/QA-/Abnahmeprüfungen bleiben `NOT_RUN`. Kein vorgezogener
Skill-Start, keine automatische Assetaktivierung und keine Wiederbevölkerung
des in R4 weiterhin inhaltsfreien Terrain-Bootstraps.

Kein Milestone wird geschlossen, solange eine seiner vier Ebenen fehlt:
Implementierung, Validierung, Domain-Dokumentation und globaler Status/Progress.

## 7. Energy-Tool-Designpflicht

Für jedes Energy Tool zuerst einen Datensatz unter
`Documentation/domains/rift-energy/tool-designs/` erstellen: Purpose,
Gameplay Verbs, Silhouette, Mesh Topology/Construction, Shader Uniforms,
Vertex/Fragment Animation, Energy Source, Collision/Hit Volume, Timing,
Authority Costs, Cooldown, Accessibility, Fallback, Performance Budget und
Capture Plan.

Danach echte Godot-3D-Geometrie und Shader implementieren. Prüfe Depth,
Occlusion, Thickness, Silhouette aus der isometrischen Kamera, Emission,
Collision/Interaction und Performance. Ein Shader ersetzt keine Topologie,
Gameplaylogik oder Authority-Prüfung.

## 8. Mindestvalidierung bis Release

- Parser/import/build ohne Engine Errors.
- Domain-/Unit-/Integration-/Negative Tests pro System.
- Fokustests inklusive Diagnose und höchstens eines begründeten Wiederholungslaufs:
  maximal 15 Minuten pro Runtime-Slice.
- Vollständiges Phasengate inklusive Diagnose: maximal 45 Minuten.
- Genau eine Gesamtregression nur bei Phasenabschluss, gemeinsamer Runtime-
  Integration oder Änderung eines zentralen Save-/Authority-Vertrags.
- Keine Gesamtregression für Dokumentations-/Statusarbeit oder isolierte
  Shaderparameter. Nach Budgetablauf `FAIL`, `BLOCKED` oder `NOT_RUN`
  protokollieren und weiterarbeiten, außer Sicherheit, Save, Start oder
  Datenintegrität ist real gefährdet.
- Echte grafische Tests für Player, HUD, Curve, Chunks, Dungeons, Tools und UI.
- Determinismus über wiederholte Seeds und geänderte Chunk-Load-Reihenfolge.
- Stabile negative Weltkoordinaten, Multi-Surface-Picking, Bridge-over/under,
  Connectors, Origin-Rebasing und Offscreen-Shadow-Caster.
- Die stabilen Architecture-v2-Test-IDs `GEN-*`, `SAVE-*`, `HEIGHT-*`,
  `LIGHT-*`, `ART-*`, `TERRAIN-*`, `DOC-*`, `DUN-*`, `PERF-*` verwenden;
  Ergebnisse nur als `PASS`, `FAIL`, `NOT_RUN` oder `BLOCKED` protokollieren.
- Save corruption, interrupted write, migration/incompatibility und backup.
- Multiplayer mit 2, 3 und 4 realen Peers: join/leave/reconnect, duplicates,
  stale revisions, spoofed actor, contention und host exit.
- Profiling auf definierter Zielhardware mit dokumentierten Szenarien,
  Frametimes, Speicher, Chunk Queue, Draw Calls und Shaderkosten.
- Accessibility: Controls, Rebinding, Fokus, Kontrast, Skalierung,
  Motion/Flash-Reaktionen und verständliche Fehlerzustände.
- Exportierten Build separat starten und Smoke-/Save-/Join-Tests ausführen.

## 9. Completion Definition

Das Goal ist erst abgeschlossen, wenn R0-R4 und M0-M8 ihre dokumentierten Gates
erfüllen, der ausführbare Export auf Zielhardware validiert ist, alle offenen
P0/P1-Issues gelöst oder explizit vom User akzeptiert sind, keine verbotenen
Legacy-World-/Inventorypfade aktiv sind, die Preserve-Baseline intakt ist und
alle Dokumentationsschichten denselben tatsächlichen Stand ausweisen.

Die finale Ausgabe nennt: vollständige Change Map, Architekturentscheidungen,
Testzahlen und Logs, visuelle/Multiplayer/Hardware-Evidenz, Save-Kompatibilität,
Dead-Code-Resultate, offene P2/P3-Risiken, Release-Artefakte sowie jede bewusst
nicht ausgeführte Prüfung. Behaupte keine 100-Prozent-Synchronität oder
Fertigstellung, wenn ein Nachweis fehlt.

## Domain naming rule

Phase labels such as R4 and M4 belong only to milestone/progress mapping and
historical evidence. New classes, runtime files, scenes, APIs, node names, data
contracts and test helpers use domain/responsibility names, never phase prefixes.
Examples: GeneratedWorld, GeneratedWorldScene, ChunkRuntimeCoordinator,
TerrainPresenter and WorldGenerationResultBatch. Frozen historical generator,
save and contract identifiers retain their compatibility; renaming them needs a
separate scoped migration and is not an incidental cleanup.
