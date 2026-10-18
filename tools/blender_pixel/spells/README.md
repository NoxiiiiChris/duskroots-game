# Spell effects (spells v1, package 3)

The kit that models, renders, posts and exports the spell effects: bolt cores, flight auras, trail puffs,
launch bursts, impacts, ground marks and Erdstoß's earth spikes. Decisions, look rules, runtime contract and
commands: `docs/pipeline/README.md`, section "Spell effects (spells v1, package 3)".

```text
python3 tools/blender_pixel/spells/build.py [library ...] [--clips fly,hit] [--jobs 3]
python3 tools/blender_pixel/spells/export.py [library ...] --version v1
python3 tools/blender_pixel/spells/export.py [library ...] --version v1 --pin-import   # after Godot's import
python3 tools/blender_pixel/spells/preview.py <out.html> <title> <group>/<label>=<build dir> ...
python3 tools/blender_pixel/spells/flight.py <out.html> <element>=build/spells/bolt_<element>/chunky ...
```
