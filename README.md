# Duskroots

Duskroots is a co-op game about a changeable world. The player, a
Rifthollow, breaks matter down with the rift tool, keeps it in the
tool's matter memory and builds terrain, blocks and structures from it,
founds a base, catches creatures and grows in level, energy tree and element
abilities, alone or with friends. It is made in Godot as pixel-art sprites in
a 2.5D world; characters and props come from a Blender pixel pipeline.

The binding plan is the roadmap
[Documentation/alpha-plan.md](Documentation/alpha-plan.md): the phases up to
the closed Playtest (A9, target Spring 2027), then the final performance test
and the alpha release.

The product name is **Duskroots**; the existing `Duskroot` project and save
identifiers and the `duskroot` asset paths stay stable.

## Where things are

| What | Where |
|---|---|
| Project facts, binding rules and how Claude works here | [CLAUDE.md](CLAUDE.md), creature and art rules in `.claude/rules/` |
| Roadmap (generated, never edited by hand) | [Documentation/alpha-plan.md](Documentation/alpha-plan.md), from `Documentation/roadmap/roadmap.json` via `tools/roadmap/build_roadmap.py` |
| Decisions and specifications behind the roadmap | [Documentation/plan/](Documentation/plan/) |
| The user's roadmap page with notes | `~/Desktop/Duskroot-Roadmap.html`, refreshed with `python3 tools/roadmap/build_roadmap.py --desktop` |
| Current state, open work, validation | [STATE.md](STATE.md); older pages in [Project_Knowledge/project-state/](Project_Knowledge/project-state/README.md) |
| Documentation index: domains, phase logs, audio, issues | [Documentation/README.md](Documentation/README.md) |
| Character, creature and prop pipeline | [docs/pipeline/](docs/pipeline/README.md), tools in `tools/blender_pixel/`, masters in `art/blender/` |
| Code graph of game, tools and documents (generated per checkout) | `graphify-out/`, built with `uv run tools/code_graph/build.py`, details in [tools/code_graph/README.md](tools/code_graph/README.md) |
| Promo clips | [promo/tiktok/](promo/tiktok/README.md) |
| Retired plans, specifications, prompts and logs | [Documentation/archive/](Documentation/archive/README.md) |

## Run

```sh
sh tools/godot.sh
sh tools/godot.sh --editor
```

The first line starts the game, the second opens the Godot editor.
`tools/godot.sh` uses `.tools/Godot.app/Contents/MacOS/Godot` (Godot 4.5.2,
not tracked) or the executable in `GODOT_BIN`. The project renders with GL
Compatibility.

## Check

```sh
python3 tools/check.py
```

It runs the file audits (naming, roadmap, typography, HUD and surface
assets), the Godot import and `game/tests/test_terrain_v6.gd`; logs go to
`artifacts/`. It imports first, so never run it while the Godot editor is open
on the same checkout.

## Saves and export

Settings and worlds live under `user://duskroot/` (`settings.cfg`, `worlds/`).
Export presets for macOS, Linux and Windows are in `game/export_presets.cfg`;
builds go to `build/`.

Binding game typography: **Rubik** (SIL OFL), Regular 400 / Bold 700 for all screen UI; **Pixelify Sans** (SIL OFL), Regular 400 / Bold 700 for lore, dialogue and Label3D world text.
All game text and future instructions must follow the two-role
[typography contract](Documentation/domains/ui-and-input/typography.md).
