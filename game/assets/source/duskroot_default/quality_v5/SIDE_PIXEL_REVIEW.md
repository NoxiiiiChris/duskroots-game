# quality_v5 — Pixelmessung und Rekonstruktion

Aktueller Messbericht: `far_limb_and_jump_validation.json` (2192 bestandene Prüfungen). Alle Breiten beziehen sich auf vollständige Parts vor der Überdeckung. Tatsächlich sichtbare und verdeckte Pixel werden für jeden Frame separat gezählt; eine korrekte Torsoüberdeckung ist kein Materialverlust.

| Richtung / Part | Breite vorn / hinten (Median, px) | Materialfarbtöne vorn / hinten | Schattierungspixel vorn / hinten | Outline-Median vorn / hinten |
|---|---:|---:|---:|---:|
| east / arm | 20.0 / 20.0 | 11 / 11 | 303 / 346 | 2.0 / 2.0 |
| east / leg | 22.5 / 22.5 | 12 / 12 | 252 / 266 | 2.0 / 2.0 |
| west / arm | 22.5 / 22.5 | 13 / 13 | 365 / 418 | 2.0 / 2.0 |
| west / leg | 24.0 / 24.0 | 12 / 11 | 258 / 270 | 2.0 / 2.0 |

Querprofile werden senkrecht zu Ober-/Unterglied an 25, 50 und 75 Prozent gemessen. Material ist die Originalpalette unter Helligkeit 150, Schattierungsdetail deren Pixel ab Helligkeit 25. Diese Zählungen ersetzen keine visuelle Prüfung.

| Animation | Richtung | Hinter-/Vorderbreite min–max | Detailpixel-Verhältnis min–max |
|---|---|---:|---:|
| walk | east | 0.974–1.026 | 1.042–1.171 |
| walk | west | 1.000–1.000 | 1.035–1.158 |
| sprint | east | 0.974–1.075 | 1.024–1.180 |
| sprint | west | 1.000–1.000 | 1.023–1.157 |
| jump | east | 0.974–1.026 | 1.050–1.175 |
| jump | west | 1.000–1.000 | 1.045–1.159 |
| sprint_jump | east | 0.950–1.091 | 1.027–1.150 |
| sprint_jump | west | 0.936–1.095 | 0.987–1.267 |
| fight_left | east | 0.947–1.026 | 1.064–1.182 |
| fight_left | west | 1.000–1.043 | 1.047–1.218 |
| fight_right | east | 0.957–1.018 | 1.064–1.144 |
| fight_right | west | 1.000–1.043 | 1.047–1.209 |

Walk/Sprint vergleichen hinten Frame i mit vorn i+4. Schläge vergleichen die jeweils andere Handvariante in derselben Phase. Sprünge vergleichen dieselbe Phase; sprint_jump hat absichtlich versetzte Beine. Die wenigen Unterschiede in Farbanzahl entstehen durch Palette, originale sichtbare Fußpixel und Nearest-Neighbor-Rasterung; die vollständige Schattierungsfläche bleibt erhalten. Outline-Mediane liegen je nach Pose bei 1–4 px, die entsprechenden Paare sind im JSON einzeln aufgeführt.

Ursachen behoben: Der ehemalige x128-Schnitt teilte einen sichtbaren Stiefel zwischen unabhängig bewegte Beine. Die nahe Sohle ist jetzt vollständig der richtigen Seite zugewiesen: East/right [114,182,140,192), West/left [115,182,141,192), je 26×10 px. Alle 226 bzw. 238 opaken Originalpixel bleiben als starre, ganzzahlig verschobene Textur erhalten. Keine pauschale Fußvergrößerung.

Die vollständig verdeckten Fernarme/-beine fehlten als Originalzeichnung. Sie wurden aus dem Material und vollständigen Volumen derselben Richtungsreferenz rekonstruiert, ohne Spiegelung/Skalierung und ohne zusätzliche Leuchtadern. Bestehende sichtbare Fernfuß-Referenzpixel bleiben erhalten. Die vorherigen vollständigen Quellen liegen in `parts_before_quality_v5`; die Operation ist in `far_limb_reconstruction.json` dokumentiert.

Beide Sprünge wurden aus den Parts und neuen Schlüsselposen aufgebaut: 128 erzeugte Frames. 15 Rand-/Ruheposen stimmen zufällig bzw. absichtlich mit dem Vorgänger überein; kein früherer Jump-Frame dient als Erzeugungsquelle. Der Torso bleibt je Richtung/Animation byte-identisch nach Rücknahme der Translation, einschließlich Outline und Textur. Schulter-/Hüftgelenke folgen derselben Translation. Keine Skalierung, nachträglichen Füllpixel oder weiche Bauchverformung. Sprint-Jump 00/07 entsprechen Sprint 00.

Historisch: `side_gait_measurements.json` und `side_gait_pixel_validation.json` dokumentieren den v4-Nahfuß-Ursprungsfix. Ihre alten Fernbeinmaße sind durch den aktuellen Bericht ersetzt. `verify_side_gait.py` ist der historische v4-Prüfer, kein Freigabeprüfer für v5.
