# Current state

Status: `Planned`.

No common Entity class, component registry, archetype schema, element matrix,
progression model, ecological spawn profile, hierarchical FSM or Surface-Graph
navigation implementation exists on the active runtime path.

The current player and isolated creature presentation code are not evidence of
this domain:

- the player has no authoritative Entity, level, XP or element record;
- the current accent/glow colour is presentation tuning, not persistent state;
- Slime v2 is an accepted animation/presentation baseline, not a hostile mob;
- Moosling v3 is an accepted Idle/Walk production baseline, not a world entity;
- no mob spawning, AI, taming, combat authority or entity persistence exists.

R4 remains the active visible-world prerequisite. Entity implementation starts
only after the accepted, playable R4 world slice and follows the sequence in
[milestones](milestones.md).
