# Duskroots state — 2026-10-06

At most 60 lines. Phase order and status: `Documentation/alpha-plan.md`. Older
detailed pages: `Project_Knowledge/project-state/history/2026-10-06/`.

## Release path

Closed Playtest A9 (private builds, Spring 2027), then the only performance
test, then the alpha release (Steam Playtest app, date open).

## Done and in `main`

- Phases A1 to A4.5 and A4.7 (terrain v6, closed 2026-09-30).
- Rifthollow: 31 clips plus the movement batch (wade, trudge, stagger,
  knockback, death, respawn, swim); planned locomotion, runtime v4.
- World contact for every actor: `ActorContact`, `Footfalls`, `WorldImpacts`,
  `BlowHold`.
- Locomotion rework: foundation, Moosling (v4), Rifthollow, Fadenfuchs (v2),
  Kiesel-Molch (v2; `FragmentStride` for fragment mobs with gaits).
- Ancients, test stage only: Sylvaroth and Gaiathyr complete.
- Fragment mobs with lava, audio system and sounds, Dämmerkodex review build.
- World props batch 1, plants for the bare biomes, volcanic set, basalt rock
  set, rock recolour; code graph; mode wheel concept (`tools/ui_concepts/`).
- Setup (2026-10-06): lean `CLAUDE.md`, role agents in `.claude/agents/`, the
  `workflow-core` mod (`~/mods/`) for model routing and the usage line.

## In progress

- A4.8 depth, water and caves, branch `claude/priceless-mclean-5e1fa0`: the
  mountain and depth forms are built and approved (2026-10-06); next natural
  streams, then visibility, cliff drops, caves, the mode wheel. Until the
  streams package `tools/check.py` is red on the water tests (roadmap "open").
- Locomotion rework: open are Glutkäfer, Eisschnepfe and Slime, one session
  each; Fadenfuchs and Kiesel-Molch await the play test in the game.
- Nerevyth (water, the third Ancient): phase 1 in its own session.

## Next

A4.9 (rest of the magic and ash biomes, mockups first), the movement package
(swim, pull-up, glide) after A4.8, then A5 co-op core, A5.5 map and compass,
A6 progression, A7 creatures, A7.5 villages and NPCs, A8.5 visual finish, A9.

## Open points

- Props: slag sounds, world checks, the `ground_cover.gd` split, the magic
  cover check, a single re-run for `bp_bush_44`; the props queue is paused.
- Sounds in the backlog: plant rustle, ember crackle, Ancients' blows, fox, newt.
- Ancients: Gaiathyr's fight (test values), the 127 MB export in git, the
  `ancient_actor.gd` split (590 lines) together with Nerevyth.
- World contact, known limits: ponds slow a body but do not count as water; a
  45 degree facing snap at a walk's start.
- Carried over from A4.7, not decided: material warm-up at world start.
- Promo clip 03 waits for the capture release; mode wheel: keys and gamepad.

## Validation

`python3 tools/check.py` runs the Godot import, the file audits, the roadmap
check and `game/tests/`. The old suites were deleted on 2026-09-29 by the
user's decision; each phase adds the tests that guard it. Performance is not
checked during development; findings for the final test are collected in
`Documentation/progress/performance.md`.
