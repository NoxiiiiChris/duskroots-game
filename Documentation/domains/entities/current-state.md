# Current state

Status: `Entity foundation and PlayerEntity implemented — user review pending`
(2026-09-24).

Implemented: the shared Entity record (`game/scripts/entities/entity.gd`),
versioned element and faction matrices, growth profile 1 (level 1–100, XP
curve 40·level^1.6), lifecycle/sleep/wake, strict persistence validation, and
the world-scoped `PlayerEntity` in save schema 6. Manual path: start the game →
"Start Duskroot" → choose an element → the HUD shows `LV 1`, the XP bar and the
element accent; the rift cracks, night glow and motes use the element colour.
The development panel (Animation Lab) grants +100 XP. Regression:
`game/tests/test_entity_foundation.gd`.

Not yet implemented: component/archetype registry beyond the component list,
ecological spawn profiles, hierarchical FSM, Surface-Graph navigation and
authority (M4/M6/M7).

The current player and isolated creature presentation code are not evidence of
this domain:

- Slime v2 is an accepted animation/presentation baseline, not a hostile mob;
- Moosling v3 is an accepted Idle/Walk production baseline, not a world entity;
- no mob spawning, AI, taming, combat authority or entity persistence exists.

R4 remains the active visible-world prerequisite. Entity implementation starts
only after the accepted, playable R4 world slice and follows the sequence in
[milestones](milestones.md).
