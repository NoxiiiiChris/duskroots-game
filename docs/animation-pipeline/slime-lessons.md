# Bewährte Verfahren aus der Slime-Produktion

Gilt ergänzend zum [Standard](standard.md), wenn der Auftrag elastische Figuren,
Rasterangleichung, Shader-Schatten oder einen Animationsanschluss betrifft.
Ausführbares Beispiel: `tools/animation_pipeline/slime.py`; Runtime:
`game/scripts/gameplay/slime_motion.gd`. Der Adapter ist Slime-spezifisch.

## Produktion

- Elastische Körper brauchen gekoppelte Masse, verzögerte Spitze und ein an
  der Körperverformung befestigtes Gesicht. Nichtlineare Verformung und eigens
  gestaltete Kollapskonturen können sinnvoll sein; humanoide Gelenkabläufe
  sind dafür keine passende Vorlage. Jede Pose entsteht aus stabilen Teilen.
- Pose, visuelle Flugkurve und Weltbewegung getrennt speichern. PNGs enthalten
  ausschließlich die Körperpose; die Runtime wendet die Flughöhe einmal an.
- Wenn der Spielshader Bodenschatten liefert, keinen zusätzlichen Schatten in
  Sprite, Kontaktbogen oder Vorschau einzeichnen. Körperlicher Saum und
  Materialschattierung sind getrennt vom geworfenen Bodenschatten zu beurteilen.
- Ein generiertes Schachbrett ist keine Transparenz. Quellen mit weichem Alpha
  dürfen nicht durch einen Schwarz-Farbschlüssel freigestellt werden. Ein
  verworfener Generierungsversuch bleibt als solcher aus Produktionsinputs fern.
- Stiltreue bedeutet nicht maximale Detaildichte. Der Nutzer hat den Slime als
  passende Detailebene gewählt und die Vereinfachung des Mooslings beauftragt.
  Vergleiche gleiche Pixelgröße und ähnliche Figurenhöhe getrennt. Eine explizit
  verlangte Rasterverkleinerung ist eine abgeleitete Ausgabe vorhandener Frames,
  keine neue Animation oder Behauptung neuer Part-Rekonstruktion. Faktor,
  Rasterphase, Canvas, Pivot und Detailverlust dokumentieren; Augen, Geweih und
  Füße über alle Richtungen und Loop-Übergänge kontrollieren. Kein universeller
  Verkleinerungsfaktor und keine universelle Palette werden daraus abgeleitet.

## QA

- Alpha 0/255 beweist keine optisch harte Kontur: helle Randpixel können trotz
  binärem Alpha weich wirken. Eine gewünschte Outline auf nativer Auflösung
  nach der Komposition anwenden und als reproduzierbare Ebene/Operation führen;
  Innenfarben, Löcher und Canvas-Rand dabei gezielt prüfen.
- Frameslots, unterschiedliche Rasterposen und Laufzeit separat zählen.
  Bewusste Halteposen sind zulässig. APNG-Encoder können identische Bilder
  zusammenfassen; die Summe der tatsächlichen Dateizeiten muss erhalten bleiben.
- Prüfe APNG nicht nur auf Gesamtdauer: dekodiere alle Bilder und vergleiche
  jeden Zeitabschnitt mit dem erwarteten PNG (gegebenenfalls nach dokumentierter
  Hintergrund-/Höhenkomposition). Beim Moosling verursachte `disposal=2`
  verschwindende Körperteile. Die hier geprüfte Vollbildausgabe verwendet
  `disposal=0, blend=0`; dies ist kein Ersatz für den Dekodiervergleich.
- Loops und One-Shots in der interaktiven Wiedergabe korrekt behandeln;
  ein wiederholtes APNG zur Begutachtung darf keine Runtime-Schleife begründen.
- Im Engine-Fenster zusätzlich zur Nearest-Neighbor-Texturfilterung die
  Fenster-/Viewport-Skalierung prüfen. Ein als 4× beschrifteter Zoom kann durch
  geerbtes Stretching trotzdem gebrochene Pixel erzeugen. Labor-Korrekturen
  lokal halten und nicht ungefragt globale Projekteinstellungen ändern.
- Hashgleichheit unabhängiger Neuproduktion, Layerrekonstruktion und
  Export-/Runtime-Abgleich sind unterschiedliche Nachweise. Nach einer Outline-
  oder Rasteränderung alte Bildfreigaben nicht auf neue Hashes übertragen.

## Anschluss und Status

- Eine gemeinsame Millisekunden-Timeline muss auch bei großen Updates alle
  Frame- und Ereignisgrenzen genau einmal verarbeiten. Teste kleine und große
  Zeitschritte, Flugrichtung, Stop/Landung, Angriff während Walk und Tod.
- Prüfe Tod auch synchron in einem Treffer-Callback: danach keine weiteren
  Angriffsmarker oder Treffer senden. Explizite Kontaktziele und Trefferereignisse
  eines Labors sind noch kein Gesundheits-, Schadens- oder Gegner-KI-System.
- Nutzerurteil, technische Prüfung, Agentensichtprüfung und Hauptwelt-Anschluss
  getrennt halten. Eine konkrete Gestaltungsfreigabe ist maßgeblich; allgemeine
  Agentenpräferenzen dürfen sie nicht überstimmen. „Game Ready“ für ein
  Animationspaket behauptet keine implementierte KI, Despawn- oder Netzwerklösung.
- Wiederverwendbare Erkenntnisse hier pflegen, figurspezifische Zahlen und
  aktuelle Belege im [Slime-Bericht](slime.md). Historische Testzahlen sind keine
  frisch ausgeführten Prüfungen einer neuen Version.
