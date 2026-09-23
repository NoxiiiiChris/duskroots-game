# Umgebung und Auffindbarkeit

Verifiziert am 2026-09-10 im lokalen Farming-Checkout. Keine benutzerweiten Skills oder Einstellungen verändert.

- Tatsächliches Godot-Projekt: `game/project.godot`, Produkt Duskroots, kompatibler Projektname Duskroot. Kein `.git`; bei der gezielten Suche gab es keine vorhandene lokale/übergeordnete AGENTS.md. Die neue Root-Datei ergänzt die hier gegebenen Userregeln.
- `.tools/Godot.app/Contents/MacOS/Godot --version`: **4.5.2.stable.official.6ce3de25a**. `project.godot` nennt dagegen Feature `4.6`. Dieser bereits bestehende Versionswiderspruch wird dokumentiert, nicht in einem Skill-Auftrag umgeschrieben. Keine erneute Godot-Gesamtabnahme in diesem Lauf.
- `codex --version`: **codex-cli 0.153.4**. Skill-Creator gelesen und dessen `quick_validate.py` verwendet. `name`/`description` im YAML; optionale UI-Dateien sind nicht nötig.
- Python für Produktion: über `load_workspace_dependencies` ermittelt; **3.12.14, Pillow 12.3.0, NumPy 2.3.5**. System-Python besitzt kein NumPy. Für Bildproduktion kein pip-/Netzwerk-Install nötig. Der Skill-Creator-Validator brauchte dagegen fehlendes PyYAML; PyYAML 6.0.2 wurde ausschließlich in einer temporären Validierungs-venv installiert, nicht als Projekt- oder benutzerweite Python-Abhängigkeit. Andere Rechner wählen ihren geeigneten Interpreter und prüfen `import PIL,numpy` vor Aufruf.

## Nachgewiesene Discovery

`tools/animation_pipeline/discovery.py` startet ausschließlich den lokalen App-Server, ruft `initialize` und `skills/list(cwds, forceReload=true)` auf und beendet ihn. Keine Modellturns, kein Userconfig-Write. Die Protokolltypen wurden mit der installierten CLI erzeugt.

Der erste echte Scan fand vier Skills nur an der Wurzel, keine in `game`/`game/scripts`. Ein ausschließlich projektlokaler `project_root_markers`-Versuch löste dies nicht; die Versuchskonfiguration wurde entfernt. Deshalb zeigen `game/.agents` und `game/scripts/.agents` als relative Symlinks auf die eine kanonische `.agents`-Quelle. Der zweite Scan findet alle vier aktiviert und ohne Projektfehler in allen drei Startverzeichnissen. Kein vierfaches Kopieren von Standards.

Belege: `artifacts/animation-pipeline-validation/discovery-initial.json`, `discovery-project-marker.json`, `discovery-final.json`.

```sh
python3 tools/animation_pipeline/discovery.py \
  --output artifacts/animation-pipeline-validation/NEW-discovery.json . game game/scripts
```

Für **jede neue Duskroot-Aufgabe** den gespeicherten Farming-Projektroot wählen. Aus beliebig tiefen Unterordnern lässt sich `tools/codex-duskroot.sh` über seinen Projektpfad starten: der Launcher setzt CWD auf die Wurzel. Direktes `codex` in sonstigen nicht verlinkten tiefen Ordnern erbt hier mangels Git-Wurzel die Skills nicht garantiert. Diese Grenze wird nicht als bestandene universelle Unterordner-Discovery ausgegeben. Eine Projektumwandlung in Git oder benutzerweite Markeränderung ist nicht Bestandteil dieses Auftrags.

[Offizielle Skill-Dokumentation](https://learn.chatgpt.com/docs/build-skills) beschreibt `.agents/skills`, Symlinkunterstützung und explizite Codex-Aufrufe mit `$skill-name` bzw. `/skills` in CLI/IDE. Im Desktop eine neue Farming-Aufgabe öffnen und den Skill beim Namen bzw. `$duskroot-animate` nennen; falls die Oberfläche neue Skills noch nicht zeigt, Aufgabe/App neu laden. Die tatsächliche Selector-UI einer neu gestarteten Desktop-Aufgabe wurde nicht separat getestet. [Konfigurationsreferenz](https://learn.chatgpt.com/docs/config-file/config-reference) dokumentiert `project_root_markers`; das Vorhandensein der Option allein ist kein Discovery-Beweis.

## Bildwerkzeuge

Die aktuelle Sitzung bietet `image_gen__imagegen` mit `prompt`, `referenced_image_paths` oder `num_last_images_to_include`. Es gibt in diesem Toolvertrag **kein wählbares Modell, keinen Seed und keinen separaten Maskenparameter**. „GPT 2.0 Image“ ist deshalb weder als wählbarer Name noch als historisch tatsächlich verwendetes Backend belegt. Keine Netzwerk-Bildgeneration wurde zur Skill-Validierung gestartet.

Das historische erfolgreiche Bodypart/Breathing-Verfahren benutzt Pillow-Pixeloperationen, lokale Masken, Nearest-Neighbor-Abbildung und Alpha-Compositing. Frühere Sit/Sleep-Referenzkonzepte wurden tatsächlich mit `image_gen__imagegen` und echten Referenzpfaden erzeugt; das ist ein anderer Produktionsabschnitt. Kein Wiederholbarkeitsversprechen für generative Ausgaben.

Für spätere lokale generative Reparatur Toolverfügbarkeit neu prüfen, Original und eindeutig markierte Reparaturregion als echte Dateien referenzieren, unveränderte Originalpixel anschließend kontrollieren. Wenn Masken technisch nicht unterstützt sind, keine garantierte lokale Editierung behaupten; akzeptierte Pixel nur durch explizite nachfolgende kontrollierte Komposition bewahren. Die deterministischen bestehenden Werkzeuge können ohne Bildmodell weiterarbeiten.
