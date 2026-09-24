# Seed-basierte Weltenauswahl mit Shader-Vorschau

Status: `Planned`. Verbindlicher Zusatzauftrag vom 2026-09-11.
Owner: UI/input; Mitverantwortung: persistence, world-generation,
art-and-presentation, multiplayer, testing-and-performance. Issue `WORLD-007`.

## Phasengrenze

Jetzt ausschließlich Dokumentation. Keine Runtime-Implementierung dieses
Features vor akzeptiertem R4; bestehende R3-Seed-/Adress-Datentypen sind kein
Weltkatalog und keine Weltenauswahl. Nach R4 folgt der lokale Teil als eigene
UI/Persistenz-Folgearbeit. Multiplayer-Funktionalität frühestens M7.

## Eine persistente Weltidentität

Ein einziger persistenter `WorldDescriptor` besitzt `world_id` (stabile eindeutige
ID), Seed, Anzeigename, Generatorversion, Erstellzeit und Preview-Version.
Seed und world_id sind nach Erstellung unveränderlich. Gleicher Seed darf bei
bewusster Neuanlage eine andere world_id besitzen; Laden einer bestehenden Welt
verwendet immer deren unveränderten Descriptor. Anzeigename, Dateipfad, Katalog-
Index, UI-Node, Vorschaubild und lokale Engineposition sind keine Identität.
Keine parallele World-/GlobalManager-Wahrheit. WorldAddress.world_id referenziert
später diesen Descriptor; der aktuelle Testnamespace `overworld` ist kein
persistenter Katalogeintrag. Keine Descriptor-Klasse oder Save-Anbindung existiert
durch dieses Dokument.

Versionierte, streng validierte Serialisierung und atomare Katalog-/Descriptor-
Erstellung sind vor Runtime-Arbeit zu spezifizieren und negativ zu testen.
Unbekannte Versionen schlagen klar fehl statt Terrain neu zu generieren.
Erstellzeit wird bei Erstellung festgeschrieben und ist kein Seed-Input.

## Ausschließlich lokale Welten nach R4

- Lokaler Katalog vorhandener eigener WorldDescriptor-Einträge.
- Zufallswelt erzeugt einen validierten Seed genau einmal; eigener Seed wird
  streng und ohne stilles Abschneiden/Coercion validiert.
- Laden verwendet unveränderte world_id/Seed/Generatorversion; Seed wird nie
  beim Öffnen, Preview-Refresh oder Revisit neu gezogen.
- Löschen braucht eindeutige Zielauflösung und ausdrückliche Bestätigung in der
  UI. Nur die gewählte neue Welt und ihre katalogeigenen Daten dürfen betroffen
  sein; sichere Wiederherstellbarkeit und unterbrochene Transaktionen prüfen.
- Existierende Rebaseline- und Legacy-Saves bleiben unberührt: weder lesen als
  Katalogquelle noch überschreiben, automatisch migrieren oder löschen.
  Insbesondere hearth.json und rebaseline-v3.json sind keine Löschziele.

## Shader-Preview, nicht Weltgenerator

PixelPlanets darf erst nach Auswahl eines exakten fixierten Commits,
dokumentierter MIT-Herkunft/Lizenzdatei und isolierter technischer sowie
visueller Prüfung als Preview-Abhängigkeit verwendet werden. Commit, konkrete
Quelle und Integrationsprüfung sind derzeit `Unknown` / NOT_RUN. Keine
Abhängigkeit wurde installiert oder importiert. Ein späterer Abhängigkeits-
entscheid gehört in einen ADR; fehlende Freigabe führt zu einem lokal geprüften
Fallback, nicht zu implizitem Download oder dynamischem Branch-Bezug.

Preview nur in isoliertem SubViewport mit TextureRect-Ausgabe. Palette und
Licht werden deterministisch aus Descriptor-Seed und Preview-Version abgeleitet
(eigene Zufallsdomänen), nicht aus Zeit/Framerate/Katalogreihenfolge. Preview
darf nie Terrain, Chunkdaten, Gameplay, Physik, RNG-Zustand oder Save-Mutationen
beeinflussen. Preview-Version ändert allein die Darstellung, nie den Weltseed.

## Bestehende UI und Multiplayer-Grenze

Logo, UiScale, Rubik-/Pixelify-Sans-Zuordnung, bestehende Panel-/Button-Verträge
und Root-Szene beibehalten; [Typografie](typography.md) ist verbindlich.
Kein neuer Global-/WorldManager-Autoload und kein Scene-Switch ohne akzeptierten
Architekturvertrag. Fokus, Skalierung, Tastaturbedienung, Lade-/Fehler-/Leerzustand
und reduzierte Bewegung müssen mit dem vorhandenen UI-System funktionieren.

Bis M7 ist Multiplayer ein sichtbar als `Planned` markierter Serververtrag,
kein betriebsfähiges Feature: kein Host, Direct Join, Discovery oder behaupteter
Netzwerkbetrieb. Bestehende ENet-Testgrundlagen bleiben isolierte Tests; sie
autorisieren keine vorgezogene Host-/Join-UI.

## Pflichtprüfungen und Dokumentationsgate

Alle Runtimeprüfungen dieses Features derzeit NOT_RUN:
Descriptor-Identität/Seed-Unveränderlichkeit, eigener Seed/Negativfälle,
Katalog/Duplicate-IDs, atomarer Create/Load/Delete-Abbruch, Bestätigung und
Pfadbegrenzung, unveränderte geschützte Saves; Preview-Determinismus und
vollständige Gameplay-Isolation, Hash-/Lizenznachweis; echte Grafik-/Fokus-/
Scale-Prüfung ohne neuen Root-/Autoload-Pfad. M7 separat reale Multiplayer-
Authority; M8 Zielhardware-/Export- und Fehlerfallprüfung.

Nach jeder betroffenen Phase: fokussierte Tests, Dead-Code-Audit sowie
Domain-Current-State, Entscheidungen, Milestones, Validation, Issues und
globaler Status. Kein Featureabschluss nur durch dieses Dokument.
Spritefehler und Moosling bleiben außerhalb dieses Features und folgen ihren
eigenen Erhaltungs- und M4-Integrationsgrenzen.

## Application-shell dependency

The [application-shell contract](decisions.md#2026-09-12--application-shell-contract)
places versioned Settings, real adapters, existing-menu UI and bootstrap before
local catalogue integration. All runtime begins after accepted R4, including
Settings core. A selected descriptor feeds a request-identified, bounded
world-preparation pipeline; collision, required systems and a valid addressed
spawn must be ready before gameplay input. Errors/cancel never replace a save
or let an old request activate a scene. Existing request_id is not load cancellation.
M7/M8 and this contract's catalogue/delete/preview protections remain unchanged.

## Amendment 2026-09-24 (user decisions)

Implemented locally: `WorldDescriptor`, `WorldCatalogue`, world list with
PixelPlanets preview (commit `8ec6ee305527946ae415f4e7875587c974add273`,
provenance `game/art/vendor/pixelplanets/provenance.json`; shown: earth-like Rivers/LandMasses only),
word-or-number seeds, final delete after confirmation. The protected-legacy
clauses above are superseded: old saves are no longer read and the user
removes the files. Details: [decisions](decisions.md#2026-09-24--local-worlds-bootstrap-and-settings-runtime-user-decisions).
Multiplayer tab remains `Planned` (M7).
