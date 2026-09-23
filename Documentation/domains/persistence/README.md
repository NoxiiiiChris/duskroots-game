# Persistence

## Purpose

Own versioned shared-world saves, private-player records, atomic writes,
backups, migration, corruption recovery and reconnect snapshots.

## Boundaries

Persistence serializes validated domain state. It does not decide gameplay
rules, UI or network authority.

## Current paths

`game/scripts/persistence/save_system.gd` and
`game/scripts/gameplay/save_schema.gd` implement the
minimal schema-3 local save envelope. The inventory-coupled predecessor is
`Deprecated` and was removed in R2. The planned private-player contract is defined in
`Documentation/domains/player-state/`.
