# Moosling – externer Pixelart-Animationskandidat

## Aktuell: 85 %, Outline, individuelle Framezahlen

Folgeauftrag vom 2026-09-12: aktuelle Lieferung ist
`artifacts/slime/2026-09-12-refinement/moosling-v3/`.
85 % der originalen 112 Pixel ergeben 95,2, auf 95 Rasterpixel gerundet und
in eine 96×96-Zelle gesetzt; Anker [48,87]. Schwarze Außenkontur von einem
nativen Pixel, gleiche Methode wie beim Slime. Keine Bodenschatten hinzugefügt.

Vorhandene Clips an Slimes Framezahlen angeglichen: **Idle 8, Walk 12**, jeweils
acht Richtungen, insgesamt 160 Frames. Idle behält 300 ms pro Slot / 2400 ms;
Walk verteilt seine bisherigen 960 ms auf 12×80 ms. Die zwölf Walk-Phasen
werden aus den kontinuierlichen Bewegungsformeln und den vorhandenen Teilen
neu komponiert. Keine Kopien zum Auffüllen: 11–12 unterschiedliche Walk-
Rasterposen je Richtung; Idle behält bewusst zwei Atemposen über acht Slots.
Attack/Death wurden für Moosling nicht neu beauftragt oder hinzugefügt.

`tools/animation_pipeline/moosling_refine.py` sichert die Teile, prüft in jeder
Richtung deren Rekonstruktion gegen die unabhängige vorhandene Idle-Referenz,
exportiert Layer/Posen/Frames/Sheets und prüft dekodierte APNGs einschließlich
zusammengefasster Haltezeiten. 160 PNGs unabhängig bytegleich reproduziert;
Idle 1380 und Walk 2052 QA-Prüfeinträge, technisch PASS. Beide Kontaktbögen und
Browser-Wiedergabe South/Southwest bei integer 2× angesehen. Neue vollständige
Nutzersichtfreigabe oder Gameplay-Integration wird nicht behauptet.

Die verbindliche Regel ist jetzt: **jede Animation erhält eine individuell
begründete Frameanzahl; kein pauschaler Acht-Frame-Standard.** Skills, Standard,
Auftragsvorlage und Root-Guidance sind synchronisiert. Gleiche Zahlen bleiben
bei passender Begründung erlaubt. Keine Subagents; nur Animationskontext geladen.

## Historische 75-%-Rasteranpassung, 2026-09-12

Der Nutzer wünscht weniger Detail als im ursprünglichen Export, verwirft aber
50 % als zu pixelig. Aktuell ist deshalb eine mildere 75-%-Ableitung:
`artifacts/slime/2026-09-12-refinement/moosling-v2/`.
16 Clips / 128 Frames, Canvas 84×84, Anker [42,77] (76,5 auf ganze Pixel
aufgerundet), bestehende Palette und Timings unverändert. Nearest Neighbor,
keine neue Poseproduktion oder behauptete neue Part-Rekonstruktion. Originale
bleiben unverändert; Quelle, Originalframes und Operation sind dokumentiert.
Die neue Rasterwahl ist eine Umsetzung der Korrektur, keine behauptete Nutzerabnahme.

Das gemeldete Flashen war ein APNG-Disposalfehler: `disposal=2` ließ bei
Delta-Frames Teile verschwinden. Aktuell `disposal=0, blend=0`; alle 128
Zeitabschnitte der dekodierten APNGs sind pixelgleich zu den erwarteten PNGs.
`scale_export.verify_preview` prüft dies bei jeder neuen Ausgabe und erkennt
die alte defekte Ausgabe. Beide Clipgruppen technisch PASS. Kein Gameplay-Anschluss.
Die 50-%-Fassung unter `.../moosling/` ist verworfen und wird nicht mehr verlinkt.

## Historischer Originalexport

Stand 2026-09-10. Charakter `moosling`, Typ `friendly_animal`, Rolle `player_companion`. Ausschließlich Animationserstellung und geprüfter Export; keine Änderung von Animal-/NPC-/Companion-Systemen, kein KI-/Navigationscode und keine Spielintegration.

Export: [2026-09-10_21-33-26_pixelart_v01](/Users/christiandreger/Desktop/Moosling_Animations/2026-09-10_21-33-26_pixelart_v01)

16 Clips, 128 RGBA-PNG-Frames: Idle und Walk für North, Northeast, East, Southeast, South, Southwest, West, Northwest. Je acht Frames, 300 ms Idle / 120 ms Walk, Loop. Native Canvas 112×112, Registrierung [56,102], gemeinsame 96-Farben-Palette und Alpha 0/255. Sheets: 896×112, acht Spalten ohne Zwischenraum.

Die acht ursprünglichen Dateien aus `~/Desktop/moosling` enthalten entgegen der ersten Auftragsbeschreibung bereits auseinandergelegte Teile. Alle neun Originalbilder wurden visuell betrachtet und unverändert gehasht kopiert. Die nachgereichte Referenz `~/Downloads/ChatGPT Image 10. Sept. 2026, 21_15_16.png` bestimmt abschließend die sichtbare Zusammensetzung. Die Originalteile liefern ergänzende verdeckte Anschlussflächen; Kopf/Geweih werden starr zusammen bewegt. Das gewählte Arbeitsraster ist aus der skalierten Referenz abgeleitet, keine Behauptung einer wiedergefundenen nativen Originalauflösung.

Technik: vorhandener QA-Helper prüft beide Animationen mit PASS; 16 pixelgleiche Sheet-Zusammensetzungen, vollständige Layerrekonstruktion, Timing, Alpha, Palette, Grenzen und Hashtransfer. 128/128 unabhängig neu gerenderte PNG-SHA-256 stimmen überein. Zwei isolierte Quellkonturpixel wurden anatomisch neu zugeordnet; der finale Scan findet keine isolierten Framepixel.

Sichtprüfung: alle finalen Frameinhalte bei 1×/NN2× auf neutralem und dunklem Hintergrund, isolierte Teile und synchronisierte Browseransicht einschließlich 07→00. Per-Clip-Belege und exakte Framehashes liegen unter `qa/visual-review.json` im Export. Automatische REVIEWs, Agentenprüfung und Nutzerfreigabe bleiben getrennt. Der generische Exportstatus ist `pending_visual_review`; es wurde keine manuelle Nutzerfreigabe eingetragen.

Grenzen: Idle hat bewusst zwei Rasterposen über acht Zeitslots mit einem Pixel Atemhub; APNG/GIF kann identische Slots zusammenfassen, bei unveränderter Gesamtdauer. Walk hat acht unterschiedliche Posen. Verdeckte Flächen sind lokale Quellenrekonstruktionen. Tatsächlicher Spielmaßstab neben Rifthollow, Weltgeschwindigkeit/Schrittabgleich und Begleiterverhalten wurden nicht integriert oder live abgenommen.

Reproduktion aus dem Export: `python3 build_reference_rig.py authoring/reference-fit authoring/previous NEUES_ZIEL` mit Pillow und NumPy. Die unabhängige Reproduktion und Quellenhaltung sind im Export dokumentiert. Der Adapter bleibt auf Moosling und diese Richtungsreferenzen begrenzt; Default-Quellen wurden nicht geändert.
