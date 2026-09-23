# Player state

## Purpose

Own the canonical personal player-resource model, its invariants and the
boundary between character actions, authority, persistence and HUD projection.

## Boundaries

This domain owns `PlayerEntity`, `PlayerVitalsState` and resource transitions. Characters
request actions; rift energy defines energy-specific costs; persistence stores
validated snapshots; UI only renders authoritative values.

## Current paths

The current local player movement is in `game/scripts/gameplay/player.gd`, the
deprecated inventory-coupled actor record is in `duskroot_world.gd` and
`save_schema.gd`, and HUD presentation is in
`game/scripts/presentation/duskroot_hud.gd`. None currently implements the new
vitals contract.

The target `PlayerEntity` also owns stable Entity identity, level 1–100, XP,
faction, primary element and revision. The current glow/accent colour is not yet
that state; implementation remains `Planned` under `ENTITY-002`.
