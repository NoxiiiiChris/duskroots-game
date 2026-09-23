# quality_v5 — Visuelle Prüfung, 2026-09-10

Status: visuelle Exportprüfung durch Codex bestanden; kein zusätzliches menschliches Abnahmesiegel. Spieleinbindung und Tests sind in runtime_validation.json separat belegt.

Alle 128 neu komponierten Jump-/Sprint-Jump-Frames wurden als vollständige Acht-Richtungs-Kontaktübersichten geprüft. Die 32 Walk/Sprint- und 32 Schlagframes der geänderten Seitenansichten wurden bei 2× einzeln verglichen (`inspection/side_gait_v5.png`, `inspection/side_fight_v5.png`). Die übrigen unveränderten Frames behalten die frühere Einzelbildprüfung. Neue Dateien insgesamt 448, davon 177 gegenüber v4 pixelverschieden; Sleep 64 und Breathing Idle unverändert.

Tatsächliche synchrone Browserwiedergabe aller acht Richtungen: jump, sprint_jump, walk, sprint und beide Einzelangriffe bei 1×/2×; explizites 07→00-Schalten für die beiden Gangarten. Unveränderte Sleep/Idle erneut bei 1× abgespielt, vorherige 2×-Prüfung bleibt erhalten. Alle acht Phasen wurden in der laufenden Vorschau erreicht. Bei einmaligen Sprüngen/Schlägen ist die Vorschauwiederholung keine Loop-Freigabe für das Spiel.

Geprüft: durchgehende Fußkonturen und natürliche Verdeckungen, vollständige Fernarme beim Ausfahren, North-Schläge hinter Kopf/Torso nach vorn, Gesichtsidentität, stabile torsoabhängige Joints, kontrollierte Kopfbewegung und formtreuer Bauch. Keine sichtbaren Löcher, losen Schnittpixel oder abgeschnittenen Gliedmaßen in den geprüften Posen festgestellt. Messbelege stehen in SIDE_PIXEL_REVIEW.md und den JSON-Dateien.

Der ursprüngliche Godot-Clip jump_south wurde früher in diesem Auftrag tatsächlich im isolierten Referenzlabor abgespielt und erfasst. Diese Bewegung, 600 ms und Phasen bleiben der Vergleich. Seine weiche Torso-Skalierung ist auf ausdrücklichen neuen Wunsch durch einen stabilen Torso mit kontrollierter Gewichtsverlagerung ersetzt. Die 3D-Flugkurve bleibt ausschließlich Weltbewegung. Keine erneute Wiedergabe des ursprünglichen Editor-Rigs in diesem v5-Prüfschritt behauptet.

Grenzen: vollständig verdeckte Fernflächen sind lokale Rekonstruktionen, keine vorhandenen vollständigen Originalzeichnungen. Exakte Schrittstrecke zu Weltgeschwindigkeit ist nicht zertifiziert. Eine vorgefundene Änderung Body.visible=false in main.tscn ist in observed_scene_changes.json belegt und wurde nicht zurückgesetzt.

Aktueller Spieltest: 272 Prüfungen ohne Fehler, alle 64 Richtungsclips tatsächlich im vorhandenen Spiel-Lab abgespielt. Alle 32 separat bei unterstütztem Maximalzoom gerenderten E/W-Walk-/Run-Frames wurden als Spiel-Kontaktübersicht visuell geprüft (`artifacts/motion-v5/side-runtime-all-32.png`). Vollständige Projektsuite: 5438 Godot-Prüfungen und neun Python-Tests ohne Fehler. Physikwerte bleiben 4.5 / 7 / 24 / 7.
