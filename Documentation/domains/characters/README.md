# Characters

## Purpose

Own the playable Rifthollow identity, movement, facing, animation states and
character-specific presentation.

## Boundaries

Characters own actor intent and presentation state. Energy rules, farming
mutations, networking and saves belong to their respective domains.

## Code and asset paths

Current paths are `game/scripts/gameplay/player.gd`,
`game/scripts/presentation/sprite_actor.gd`, `game/scripts/assets/`,
`game/assets/`, `game/art/shaders/character/dr_character_white_glow.gdshader`
and retained legacy art under `game/art/2d/`. The active player has a
code-driven directional state machine for idle, walk, run, jump, sprint_jump,
sit, sleep and alternating single-hand punches. The reviewed local `quality_v5`
revision is active; [integration, review and restore](animation-integration.md)
define its source and runtime contract.
The generated Rifthollow player pipeline is implemented offline; a generated
and manually approved new PixelLab body variant remains planned.

The completed-animation Moosling candidate is external to the active player
baseline and is tracked from Codex task
`01a08cb9-77ff-79b0-b43b-3b33a21db9d9`. It becomes an entity-domain dependency
only after its actual candidate evidence is revalidated and the world phase
permits mob integration.
