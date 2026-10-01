# Claude Code Goal: 3D-Asset-Pipeline für Duskroot

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

> **Rebaseline-Override 2026-09-10:** Dieser historische Asset-Auftrag darf
> während R1-R4 keine Gebäude oder Props in der aktiven Welt platzieren. Exporte
> bleiben Bibliotheks-/Quellassets. Laufzeitplatzierung beginnt erst nach dem
> akzeptierten Chunk-System und einem expliziten Siedlungsvertrag.

> **Scope-Update 2026-09-08:** Dieser Auftrag bleibt ausschließlich für
> Blender-/GLB-Umgebung, Gebäude und Props relevant. Er darf keine 2D-
> Charaktere, NPCs, Tiere, Monster, Inventar-Items oder PixelLab-Kandidaten
> erzeugen und `game/assets/registry/assets.json` nicht umgehen. Neue 2D-Assets
> folgen `Documentation/asset-pipeline/README.md`. Die shader-generierten echten
> 3D-Rift-Energy-Tools bleiben die separate, ausdrücklich dokumentierte
> Ausnahme vom 2D-Entity-Vertrag.

## Auftrag

Arbeite im bestehenden Projekt `/Users/christiandreger/Desktop/Websites - Projekte/Farming` und erstelle mit Claude Code und dem Blender MCP hochwertige, stilistisch passende 3D-Assets für Duskroot.

Lies vor Beginn `AGENTS.md`, `Farming_Game_Master_Prompt.md`, die relevante Dokumentation unter `Documentation/` und `Project_Knowledge/`, `game/art/README.md`, `game/art/2d/README.md` sowie den bisherigen Chatverlauf. Die vorhandene Art-Direction ist verbindlich: eigenständige HD-2D-inspirierte Optik mit kalter Indigo-/Violett-Umgebung, warmen bernsteinfarbenen Lichtinseln, 2D-Charakteren/NPCs/Tieren/Pflanzen/Inventar-Icons und 3D-Gebäuden sowie 3D-Welt-Props. Der aktuelle Filter und die lokalen Lichtanker sind bereits implementiert; diese Aufgabe betrifft nur spätere 3D-Asset-Arbeit.

## Zuständigkeit und paralleler Workflow

- Claude Code ist Eigentümer der Blender-Dateien, 3D-Quelldateien, Blender-Skripte, Materialien und 3D-Exports.
- Blender-Arbeiten erfolgen über den Blender MCP in der Claude-Code-Anwendung.
- Codex/ChatGPT darf diese Dateien nicht überschreiben, ummodellieren oder stilistisch verändern, außer bei einem ausdrücklich vereinbarten Namespace-/Referenz-Migrationslauf.
- Codex/ChatGPT darf exportierte Dateien später lesen und in Godot integrieren.
- Bestehende 2D-Sprites, Charakteranimationen, Tier-/NPC-Sprites, Item-Icons und Gameplay-Code dürfen nicht verändert werden.
- Beide Arbeitsströme laufen simultan. Bei Konflikten nicht überschreiben, sondern dokumentieren.
- Halte den Claude-3D-Stand regelmäßig so fest, dass Codex ihn lesen kann.

## Visuelles Ziel

Erstelle eine hochwertige, warme, handgefertigte und stilisierte 3D-Welt mit klaren Silhouetten, konsistenter Farbpalette und guter Lesbarkeit aus der isometrischen/orthografischen Godot-Kamera. Nutze warme Holz-, Stein-, Erde-, Moos-, Leinen- und Metalltöne, die unter kaltem Indigo-Nachtlicht lesbar bleiben. Kein Fotorealismus, keine generische Asset-Store-Optik und keine exakte Kopie von Octopath Traveler. Blockout-Geometrie bleibt auf frühe Maß- und Layouttests begrenzt.

## Zu erstellende Assets

Gebäude:

- Farmhaus
- Scheune
- Tierstall
- Werkstatt
- Lager-/Saatguthaus
- Marktstand
- Brunnen oder Dorfplatz-Element

Farm- und Welt-Props:

- modulare Zäune und Tore
- Kisten, Fässer, Säcke und Holzstapel
- Heuballen, Wagen und Schubkarren
- Tröge, Wasserfässer und Futterstellen
- Vogelscheuche
- Werkbänke, Regale und Handwerksstationen
- Laternen, Schilder und Marktdekoration
- Wege-, Brücken- und Hofdekoration
- Steine, Baumstümpfe, Büsche und weitere Umweltobjekte
- platzierbare Farmobjekte und dekorative Objektgruppen

Ein „Item“ als sichtbares Objekt in der Welt darf 3D sein. Inventar-Icons, UI-Items und die 2D-Spielrepräsentation bleiben 2D.

## Modulares Baukastensystem

Erstelle wiederverwendbare Module für Wand-, Eck-, Fundament-, Tür-, Fenster-, Dach-, Balken-, Treppen-, Podest- und Dekorationselemente. Gebäude sollen aus gemeinsamen Bauteilen in verschiedenen Größen und Varianten zusammensetzbar sein.

Definiere Raster, Maßeinheiten, Gebäudehöhen, Türgrößen, Origins und Pivotpunkte. Trenne Basisform, Dekoration und Materialvariation. Erstelle Varianten über modulare Anpassungen statt unnötiger Duplikate. Bereite saisonale und regionale Varianten vor.

## Technische Standards

- Godot-kompatibler glTF-2.0-Export
- angewendete Rotation und Skalierung
- korrekte Normalen
- stabile Origins und Boden-Pivots
- keine absoluten Dateipfade
- Godot-kompatible Materialien und Transparenz
- klare Collections und Namenskonventionen, z. B. `DR_BLD_`, `DR_PROP_`, `DR_FARM_`, `DR_MOD_`, `DR_MAT_`, `DR_COLL_`, `DR_LOD_`
- sinnvolle Mesh-Komplexität, Schatten und optionale LODs
- keine unnötigen externen Add-ons

Nutze nach Möglichkeit:

```text
game/art/3d/source/
game/art/3d/export/
game/art/3d/materials/
game/art/3d/modules/
game/art/3d/previews/
game/art/3d/tools/
game/art/3d/docs/
```

## Workshop-Vorbereitung

Implementiere noch keinen vollständigen Online-Workshop. Bereite aber einen Custom-Asset-Vertrag vor: erlaubte Formate, Collection-Struktur, Root-Namen, Maßstab, Pivot-Regeln, Materialien, Texturpfade, Exportprofil, Asset-ID, Version, Kategorie, Lizenz-/Autor-Metadaten, Vorschau, Collision und optionale LODs.

Erstelle nach Möglichkeit eine Blender-Template-Datei, ein Export-Template, ein Prüfskript, eine Beispielstruktur für Custom-Props und eine kurze Dokumentation. Spätere Custom-Modelle müssen ohne Änderungen an Basismodellen oder Gameplay-Code ergänzt werden können.

## Dokumentation und Validierung

Dokumentiere in einem Claude-eigenen 3D-Dokumentationsbereich:

- erstellte Assets und Quellen/Exporte
- Produktions-, Preview- und Teststatus
- Maßstab, Raster, Naming und Materialregeln
- Export- und Godot-Importstatus
- offene Probleme
- Blender-MCP-/Claude-Arbeitsstatus
- Workshop-Custom-Asset-Vertrag
- Dateien, die Codex lesen und integrieren darf
- Dateien, die ausschließlich Claude Code pflegen darf

Halte ausdrücklich fest, dass 3D-Modelle und Props nicht automatisch als finale Spielplatzierung oder Gameplay-Integration gelten. Die aktuell sichtbaren 2D-NPCs und Tiere bleiben ausschließlich Sprite-/Animations-Testplatzierungen.

Prüfe Blender-Szenen, Materialien, Normalen, Skalierung, Pivots, Collections, Exporte, fehlende Texturen, Godot-Import und visuelle Lesbarkeit. Erstelle Preview-Renderings der wichtigsten Asset-Gruppen. Verändere keine Claude-fremden Projektdateien.

## Abschlussbericht

Berichte, welche Gebäude, Module und Props erstellt wurden, welche Dateien exportiert wurden, welche Preview-Bilder existieren, welche Prüfungen liefen, welche Probleme offen sind und wie der spätere Workshop-Workflow vorbereitet wurde. Dokumentiere außerdem klar die Ownership-Grenzen zum Codex-/ChatGPT-Arbeitsstrom.
