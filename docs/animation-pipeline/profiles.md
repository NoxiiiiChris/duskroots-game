# Clipprofile

Aktuelle Namen aus Registry-/Integrationsvertrag; Produktionsadapter unterstützt nur die in [production.md](production.md) ausgewiesenen Zustände. Profile sind Arbeitspläne, keine Behauptung neuer Kunstproduktion.

| Authoring / Runtime | Phasen / Timing | Besondere Abnahme |
|---|---|---|
| breathing_idle / idle | Individueller Motion-Plan; aktueller foundation-gated Idle: Ausgangspose plus 12 Phasen, 13 × 300 ms; Loop | Dezente Atmung, stabile Auflage/Füße. Frameanzahl ist nicht global auf acht begrenzt; ältere 8-Frame-Referenzen bleiben historische Vergleichsdaten. Alte zusätzliche whole-sprite-Atmung deaktiviert lassen. |
| walk / walk (umgangssprachlich Walk/Run) | Kontakt A, Abrollen, Vorbeiführen, Schwung, Kontakt B, Abrollen, Vorbeiführen, Schwung; 100 ms; Loop | Alle Richtungen gleiche Phase. E/W Ferse, Sohle und ganze Beine; Stützphase mit 4,5 world units/s prüfen, exaktes Stride-Tuning bleibt offen. |
| sprint / run | Eigenständige stärkere Vorneigung, Arm-/Beinschwung und kürzere Kontakte; 70 ms; Loop | Nicht nur schnellerer Walk. E/W vollständig, 7 world units/s aktuell, keine Änderung der Physik im Kunstauftrag. |
| jump / jump | Kompression, Absprung, Steigen, Flug, Apex, Fallen, Landung, Erholung; 50/60/60/80/90/60/90/110 ms; One-Shot | Torso kontrolliert, Kopf/Gelenke gekoppelt. PNG ohne Weltbogen. Runtime hält 04/05 je Flugphase; 06 erst bei Bodenkontakt. |
| sprint_jump / sprint_jump | Laufanlauf/Kompression, Absprung, Steigen, Flug, Apex, Fallen, Landung, Sprint-Rückkehr; 30/40/50/70/70/40/70/80 ms; One-Shot | Feste Vorneigung, 00/07 kompatibel mit Sprint 00; keine doppelt eingebrannte Höhe. |
| sleep / sleep | Dezente langsame Atemfolge in liegender Pose; 450 ms; Loop | Stabile Auflagepunkte, geschlossene Augen nur an sichtbaren Gesichtspartien, keine falschen Augen am Hinterkopf. |
| fight/left / punch_left | Bereitschaft, Ausholen, Start, Strecken, Peak, Rückzug, Erholung, Ruhe; 60/60/40/40/50/60/70/80 ms; One-Shot | Anatomisch links; räumliche Faustbahn/Verkürzung/Überdeckung und North besonders prüfen. |
| fight/right / punch_right | Gleiche zeitliche Phasen, anatomisch anderer Arm; gleiches Timing; One-Shot | Ein Clip pro akzeptiertem Klick; kein Wechsel mitten im Schlag. Kein Spiegelersatz. |

`sit` ist derzeit ein bestehender Einzelpose-Zustand, keine neue achtteilige Sitzanimation. `action/gather` sind vorhandene Kompatibilitätsaliase, keine belegte Fighting-/Erntekunst. Änderungen am State Mapping nur mit Runtime-Auftrag.
