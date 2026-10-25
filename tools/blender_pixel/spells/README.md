# Spell effects (spells v1, package 3 and feel pass 2)

The kit that models, renders, posts and exports the spell effects: bolt cores with their comet tails and loose
sparks, flight auras, launch bursts, impacts, ground marks, Erdstoß's earth spikes and their cracks, Glutatem's
fire breath, the smoke where the Rissentladung strikes and the dust round Bruchwelle's rim. Decisions, look rules,
runtime contract and commands: `docs/pipeline/README.md`, sections "Spell effects (spells v1, package 3)" and
"Spell effects, feel pass 2".

```text
python3 tools/blender_pixel/spells/build.py [library ...] [--clips fly,hit] [--jobs 3]
python3 tools/blender_pixel/spells/export.py [library ...] --version v2
python3 tools/blender_pixel/spells/export.py [library ...] --version v2 --pin-import   # after Godot's import
python3 tools/blender_pixel/spells/preview.py <out.html> <title> <group>/<label>=<build dir> ...
python3 tools/blender_pixel/spells/compose.py <out.html> <build root> [--v1-root build/spells]
```

Run the Python tools with numpy and Pillow at hand (`uv run --with pillow --with numpy python ...`).
