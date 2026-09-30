# Duskroots asset-generation masterprompt

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../alpha-plan.md), [AGENTS.md](../../AGENTS.md) and
> [CLAUDE.md](../../CLAUDE.md) win; index: [archive/README.md](README.md).

Status: `SUPERSEDED AS FUTURE PRODUCTION PROMPT` on 2026-09-21. The PixelLab
instructions below remain implementation/history evidence and must not be used
as a new eight-direction requirement. Future Sprite-Fusion production uses only
North, South, East and West; diagonal movement remains normalized and resolves
by the global dominant-axis/last-facing rule. Chronological items 7–9 own the
skill, adapter and authentication migration. No provider call or active-asset
change is authorized here.

Everything after this notice is a retained snapshot of the old contract. Its
imperative wording is non-executable and superseded for future production.

## Retained scope: vendor generation versus local animation revisions

The PixelLab rules below applied to pre-migration vendor candidates. They did not prohibit
the user's explicitly authorized local Default-part repairs and activation.
For that scope follow [the canonical local integration workflow](../domains/characters/animation-integration.md):
inspect existing references/parts, fix masks and texture locally, create eight
individual frames per direction, review synchronously in motion, retain all
placements, back up originals outside Godot, and activate only the reviewed new
version through the existing registry/state system. Preserve actual frame
weights, direction/hand identity, physics and GUI input consumption. A failed
clip stays on its existing version. Never treat a generation test as visual
approval or replace source parts with a generated multi-panel sheet.
The active Default now has authored idle, walk, sprint, both jumps, sleep and
separate left/right punches. Its timings are defined by the linked contract;
the 200-PNG vendor first-slice counts below do not describe this local set.
The local quality gate also requires measured near/far limb widths, outline
runs and shading pixels at matching anatomical phases, separate visibility
measurements after occlusion, source-level sole ownership, and rigid jump
torso textures with attached shoulder/hip roots. See the canonical contract
for the reproducible v5 metrics; passing counts alone never approve the art.

Historical status: `Implemented` for the retained PixelLab path. It no longer
defines the target provider or direction count for new generated 2D assets.

## Auftrag

Implementiere oder erzeuge genau das angeforderte Duskroots-Asset über die
kontrollierte Registry-/Staging-Pipeline. Arbeite niemals direkt in aktiven
Runtime-Ordnern und aktiviere keinen Kandidaten ohne menschliche Freigabe.

Parameter:

```text
ASSET_ID=<stabile-id>
CATEGORY=characters
DOMAIN=player
SUBJECT=<konkrete Identität, Kleidung, Funktion und Rift-Akzent>
BODY_PRESET=feminine-slender|neutral|masculine-broad
REFERENCE_STRATEGY=default-8-view|from-scratch
MODE=standard|pro
SEED=<optional>
```

Der erste freigegebene Scope ist ausschließlich `characters/player` mit
`idle`, `walk`, `run` und `action` in acht Richtungen. Items, Monster, Tiere und
NPCs benötigen vor Umsetzung ihren eigenen erweiterten Profil-/Validatorvertrag.

## Verbindliche Quellen

1. `Documentation/asset-pipeline/README.md`
2. `game/assets/registry/styles/duskroots_rifthollow_v2.json`
3. `Documentation/asset-pipeline/style-system.md`
4. `Documentation/asset-pipeline/import-contract.md`
5. `Documentation/asset-pipeline/pixellab-operations.md`
6. `game/assets/registry/assets.json`

Alte Farming-Sprites sind Legacy-Runtime-Inputs und keine automatische
Stilreferenz. Die kuratierte Referenz kommt ausschließlich aus dem Stilprofil.

## Harte Regeln

- Nutze `tools/pixellab/cli.py`; rufe PixelLab nicht aus Runtime-Code auf.
- Der `Generate`-Tab des Asset Labs darf als Oberfläche für dieselbe CLI genutzt
  werden; freie Anweisungen dürfen das verbindliche Stilprofil nicht ersetzen.
- Nutze immer das Profil `duskroots_rifthollow_v2`.
- `default-8-view` ist die verbindliche Referenzstrategie. Sie bindet alle acht
  lokalen Richtungsreferenzen samt Provenance sowie den korrespondierenden
  PixelLab-Charakter. Ein einzelnes Süd-Bild ist kein zulässiger Ersatz für
  eine kontrollierte Körpervariante.
- Wähle das Körperprofil explizit. Für eine weibliche, zierliche Variante ist
  `feminine-slender` bindend: schmalere Schultern, sichtbar schmalere Taille,
  leichter kompakter Hüftbereich, schlankere Gliedmaßen sowie kleinere Hände
  und Füße – konsistent in allen acht Ansichten und nicht sexualisiert.
- Der Hinterkopf ist eine durchgehende runde Kuppel, die in einen kurzen Hals
  übergeht. Verboten sind Mittelfurche, Spalt, paarige Lappen, Herzform oder
  eine poartige Silhouette.
- Standard ist Default und nutzt für `default-8-view` den State-Edit des
  bestehenden 8-Richtungs-Charakters. Pro nutzt dessen `style_character_id`
  nur bei explizitem Auftrag. `from-scratch` ist eine bewusste Alternative.
- Ohne `--live` bleibt jeder Lauf kostenfreier Dry-Run.
- Lies das Token nur aus `PIXELLAB_API_TOKEN`; gib es niemals aus oder speichere
  es im Projekt. Im Asset Lab darf es nur in das maskierte, flüchtige Key-Feld
  eingegeben und niemals in Screenshots, Argumente oder Statusmeldungen übernommen
  werden.
- Erhalte Rohantwort, Job-IDs, normalisierte Frames und Validation als
  Provenance im Kandidatenordner.
- Keine handgemalten Reparaturen an generierten Frames. Ein fehlerhafter
  Kandidat wird reproduzierbar neu generiert oder abgelehnt.
- Keine Umbenennung bestehender Save-, Gameplay- oder Netzwerk-IDs.
- Keine Promotion allein aufgrund automatisierter Checks.

## Stil- und Bewegungsvertrag

Schwarze klar lesbare Rifthollow-Silhouette, leuchtende interne Rift-Strukturen,
kalte Indigo-/Violettwerte, kleine warme oder mondhelle Energieakzente, harte
Pixel- und Alpha-Kanten, transparenter Hintergrund, geringe Überladung und
low-top-down/isometrische Lesbarkeit. Kein Text, Logo, Wasserzeichen,
Fotorealismus, Blur oder weiches Antialiasing.

Erzeuge in kanonischer Reihenfolge alle acht Richtungen. `idle` hat 1 Frame bei
1 FPS und loopt; `walk` 8 bei 8 FPS und loopt; `run` 8 bei 10 FPS und loopt;
`action` 8 bei 8 FPS und ist one-shot. Maßstab, Silhouette, Rift-Position,
Pivot und Fußlinie müssen zwischen Richtungen und Frames stabil bleiben.

## Ablauf

1. Prüfe Registry, Stilprofil, stabile ID und existierende Versionen.
2. Führe zuerst einen Dry-Run aus und prüfe den gespeicherten Prompt.
3. Nur bei ausdrücklich autorisiertem Live-Lauf: Balance prüfen und generieren.
4. Normalisiere ausschließlich über den Importer nach `staging/`.
5. Führe `candidate validate` und `python3 tools/check_asset_pipeline.py` aus.
6. Öffne den Kandidaten im Godot Asset Lab.
7. Prüfe alle Richtungen/Clips, Tag/Nacht, Pivotgitter, Bewegung, Occlusion und
   den Vergleich gegen die akzeptierte Referenz. Prüfe zusätzlich den glatten,
   einteiligen Hinterkopf sowie die Lesbarkeit des gewählten Körperprofils von
   vorne, seitlich, dreiviertel und hinten.
8. Bestätige die Hinterkopf- und Körperform-Prüfung getrennt und halte danach
   die menschliche Entscheidung fest: Keep staging, Reject oder Promote.
9. Aktiviere den Kandidaten nur bei separater ausdrücklicher Entscheidung.
10. Aktualisiere Domain-, Projektstatus-, Validierungs- und Fortschrittsdoku
    wahrheitsgemäß nach den Evidenzklassen statisch, automatisiert und visuell.

## Abschlussbericht

Berichte Kandidaten-ID, Asset-ID/Version, Modus/Seed, Stilprofil, Job-/Provenance-
Pfad, technische Checks, visuell tatsächlich geprüfte Zustände, Reviewentscheidung,
Aktivierungsstatus und offene Risiken. Ein Staging-Kandidat ist kein fertiges
Produktionsasset.
Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](../domains/ui-and-input/typography.md).
