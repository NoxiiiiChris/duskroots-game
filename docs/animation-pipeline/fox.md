# Fuchs: neue Referenzen und Qualitätsloop

## Frische Bestandsaufnahme 2026-09-13

Die aktuelle Inventarrunde liegt in
`artifacts/fox/2026-09-13-v3/candidate/`. Das dortige `inventory.json` ist
die maßgebliche Quellen-, Hash-, Clip- und Blockerübersicht; `clip-matrix.md`
führt die sechs Zielclips getrennt. Der Kandidat ist weiterhin isoliert und
`integration_requested: false`.

Die Primärquelle ist bytegleich im Snapshot eingefroren. `idle` (1×400 ms)
und `walk` (8×100 ms) bestehen die frische technische CLI-Prüfung, bleiben
aber `VISUAL REVIEW`, weil vollständige richtungsbezogene Parts, Rig und
unabhängige Part-Rekonstruktionen fehlen. `run`, `attack`, `hit` und `death`
sind `PLANNED`/`BLOCKED`. Für diesen Auftrag gilt `pixel-art-only`; normale
Bilder, Fotos, weiche Illustrationen und Checkerboard-Hintergründe sind keine
zulässigen Inputs. Die historische Imagegen-429-Meldung bleibt belegt, die
Live-Verfügbarkeit ist in der Inventarrunde `UNVERIFIED`.

Stand 2026-09-13. Die alte Arbeitsversion unter artifacts/fox/2026-09-12-v1/ ist nach Nutzer-Sichtprüfung verworfen. Die vorherige isolierte v2-Basis bleibt als Vergleich erhalten; der aktuelle Inventar-/Kandidatenstand liegt unter artifacts/fox/2026-09-13-v3/candidate/; aktive Godot-Assets bleiben unverändert.

Der neue Desktop-Ordner /Users/christiandreger/Desktop/fox new/Idle enthält acht Idle-Rotationen und acht Walk-Sätze mit je acht Frames. Die gelieferten PNGs sind RGBA mit Alpha 0/255, transparentem RGB 0 und einer klaren schwarzen Kontur. Die Quellen verwenden uneinheitliche Canvasgrößen (48, 56, 60 Pixel) und eine doppelte Nordost-Walk-Variante; die 60-Pixel-Nordost-Variante wird nicht verwendet.

tools/animation_pipeline/fox_reference.py normalisiert ausschließlich durch ganzzahlige Verschiebung in ein 64×64-Arbeitsraster mit Pivot [32,57]. Kein Resampling, keine Farbneuzeichnung und kein per-Frame-Rezentrieren. Die Normalisierung ist in registration.json belegt. index.html ist die HTML-Sichtprüfung unter http://127.0.0.1:8876/index.html.

Verfügbar sind zunächst Idle mit 1 Frame/400 ms und Walk mit 8 Frames/100 ms pro Richtung, weil genau diese Quellen vorliegen. Die Frameanzahl ist je Animation einzeln dokumentiert. Technische QA steht für beide Manifeste auf PASS; die visuelle Anatomie bleibt REVIEW.

Imagegen wurde für die Ergänzung verdeckter Körperteile angefordert, war beim Lauf aber wegen usage_limit_reached bis 2026-09-19 blockiert. Es wurden keine alten generierten Donor-Bilder wiederverwendet. Deshalb enthält der Kandidat bewusst keine behaupteten Einzelteile, keinen Rig und keine Run-/Angriff-/Treffer-/Tod-Clips. Diese Gates bleiben offen, bis saubere vollständige Teile vorliegen und im Loop geprüft wurden.

quality-loop.json enthält die vier Prüfrunden: Quellenklassifikation, Rasternormalisierung, technische QA und Imagegen-Blocker. Ein technischer PASS ist kein visuelles Qualitäts- oder Nutzerabnahmezeichen.
