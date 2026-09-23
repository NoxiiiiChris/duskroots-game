# Duskroot legacy player art

Status: `Deprecated`

This directory is historical compatibility/source material. It is not the
active production animation set and must not be used to infer current runtime
capabilities.

The active player is the approved registry entry
`characters:duskroot_default` with `motion_revision: quality_v5`:

- registry: `game/assets/registry/assets.json`;
- runtime: `game/assets/runtime/characters/duskroot_default/quality_v5/`;
- authoring source: `game/assets/source/duskroot_default/quality_v5/`;
- canonical contract and validation:
  `Documentation/domains/characters/animation-integration.md`.

The active revision contains eight-direction, eight-frame `idle`, `walk`,
`run`, `jump`, `sprint_jump`, `sleep`, `punch_left` and `punch_right` clips,
plus one-frame directional `sit` poses. Idle breathing and punches are authored
animation data, not the former transform-only/fail-closed placeholders.

Known limits remain binding: `sit` is a static directional pose; hidden far
limbs in east/west views are reconstructed; exact stride-to-world-distance,
damage/hit volumes, stamina costs, multiplayer authority, target-hardware and
export acceptance are not established by the animation evidence. Sprite-pixel
or drawing corrections are reserved for the user's manual art pass.

Do not delete or rewrite this legacy tree merely because it is deprecated.
Before removal, prove that registry compatibility, import scripts, historical
tests and external authoring workflows no longer reference it. The R0-R4
transition requires that dead-code decision to be documented and reversible.
