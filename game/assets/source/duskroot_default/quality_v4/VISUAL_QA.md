# Duskroot – visuelle Prüfung quality_v3

10. September 2026. Die Fersenbeanstandung des Nutzers widerlegte die pauschale
Fußfreigabe in v2. Diese Revision behebt die geraden Schnittkanten lokal an der
Quelle, nicht durch pauschale Vergrößerung. West leg_right und East leg_left
besitzen jetzt abgeschlossene schattierte Fersen. Vorher-Parts und pixelgenaue
Änderungen sind gespeichert. Alle sechs Standclips wurden damit neu erstellt;
Sleep und ursprüngliches Breathing Idle bleiben bytegleich.

## Tatsächlich gesichtet

- Alle sieben v3-Clips: acht Richtungen × acht Frames auf Kontaktübersichten,
  einschließlich Walk/Sprint-Seitenfüßen, North-Einzelhänden, Rückansichten und
  Kopfmitbewegung. Dazu alle 64 ursprünglichen Idle-Frames.
- Tatsächliche synchrone Browserwiedergabe aller acht Clips bei 1× und 2×
  Nearest Neighbor. Explizit 07→00 für Walk, Sprint, Sleep und Idle.
- Browser-Frame-Besuche der synchronen Uhr: Walk [3,3,3,2,2,2,2,2], Sprint
  [4,4,4,3,3,3,3,3], Jump [4,4,3,3,3,3,3,3], Sprint Jump
  [5,5,4,4,4,4,4,4], beide Schläge [4,4,4,4,4,4,3,3], Sleep/Idle
  [2,1,1,1,1,1,1,1]. Jeweils 64 Bilder geladen. Zähler allein sind kein
  Sichtbeweis; die Übersichten wurden tatsächlich betrachtet.
- Sichtbarer Godot-Lauf der echten main.tscn mit allen 64 integrierten Clips.
  Screenshotprüfung der E/W/N-Spielansichten und beider gestarteter Hände in
  acht Richtungen. Gameplay-Aufnahmen sind im Projekt unter artifacts/motion-v3.
  Diese Einzelaufnahmen allein belegen nicht jeden Zwischenframe; dafür dienen
  die vollständigen Export-Kontaktübersichten und tatsächliche Wiedergabe.

Die frühere Godot-jump_south-Referenz wurde tatsächlich in der isolierten
Referenzszene abgespielt und aufgenommen. Ihre Tracks und acht Engine-Posen sind
weiter erhalten. Keine neue Original-Rig-Abspielung in diesem Integrationspass
behauptet. Der neue reale Spieltest prüft den integrierten Sprite-/Zustandspfad.

## Technische und Laufzeitevidenz

- Exportprüfung: 448 Frames, 56 Sheets, RGBA/Palette/Hardalpha, keine Beschnitte,
  exakte Sheet-Zellen, Rekonstruktion aus Layern, Frame-Timing und Kopfidentität.
- Partprüfung: 48 Quellteile, 768 Bein- und 768 Armzustände; intakte Fußtexel,
  geschlossene Formen und dokumentierte North-Layerfolge. Offene natürliche
  Freiräume außerhalb der Silhouette werden nicht aufgefüllt.
- 258 geschützte Originalgrafiken unverändert; der autorisiert geänderte Player
  besitzt eine hashgeprüfte Originalkopie im datierten Backup.
- Graphischer Integrationstest: 272 Prüfungen, 0 Fehler, mit echter Viewport-
  Eingaberoute, GUI-Consumption, schnellen Klicks/Halten, 16 Richtungs-/Hand-
  Starts, gemessenen Geschwindigkeiten, Sprung-/Landekopplung und Schrittphase.
- Die jeweils letzten Gesamttestzahlen stehen kanonisch im Spielprojekt unter
  Project_Knowledge/project-state/06-validation-status.md.

## Grenzen

Verdeckte E/W-Fernarme sind lokale Rekonstruktionen ohne vollständige Zeichnung.
Jump 07 ist wegen vervollständigter Teile nicht pixelidentisch zum alten Idle;
Anker, Kopf und Maßstab kehren zurück. North-Handbewegungen werden perspektivisch
teilweise vom Körper verdeckt. Initiale Sprungkompression überlappt den sofort
beginnenden Weltaufstieg. Die gemessene Geschwindigkeit ist kein Nachweis einer
vollständig kalibrierten Standbein-Schrittlänge. Treffer/Schaden, Laufzeit-Rig,
Netzwerk und Zielgeräteabnahme sind nicht implementiert bzw. nicht geprüft.
Es wird keine zusätzliche menschliche Abnahme behauptet.

Geladen wurden Root-Guidance, relevante Charakter-/Asset-/Input-/Testdokumente,
Registry, reale Szenen/Skripte sowie Desktop-Quellen und Richtungsreferenzen.
Keine projektlokale AGENTS.md und kein projektlokaler SKILL.md-Workflow gefunden.
Vorhandene kanonische Prompts und Workflowdokumente wurden ergänzt; nicht
betroffene Netzwerk-/Wirtschafts-/Lore-Implementierungen nicht umfassend geladen.
Keine Subagents verwendet.
