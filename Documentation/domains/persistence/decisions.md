# Decisions

- Entity persistence uses a new versioned boundary. Never mutate protected
  schema-3 or legacy saves.
- Unchanged wild Entities reconstruct from stable spawn IDs. Changed, unique or
  tamed Entities persist identity-stable deltas/full state; unloaded Entities
  sleep and defeated IDs remain removed.
- PlayerEntity persists level, XP, element, faction and revision in its world-
  scoped private profile. Shader colour is not save authority.

- R2: schema 3 at `user://duskroot/saves/rebaseline-v3.json`; strict field
  allowlist, no speculative migration from earlier schemas. Protect normalized
  `hearth.json` and suffixes before read/write/copy. Preserve incompatible
  files selected elsewhere instead of replacing them; tests use synthetic
  private paths. Local position/address persistence is deferred to R3/R4.

- Shared world and private player records are separate.
- Saves are versioned, validated, atomic and backup-capable.
- A failed load must report recovery rather than silently reset progress.
- The latest authority-owned `PlayerVitalsState`, including stamina and its
  recovery gate, is persisted in private player state to prevent reload or
  reconnect reset exploits.
- Never overwrite or delete the existing schema-2 `hearth.json` during the
  clean rebaseline. Use a new path/schema or return an explicit incompatible
  result.
- The target private record has no legacy inventory field. A later resource
  model requires a separate versioned contract — since 2026-09-26 the matter
  memory ([ADR](adr-resource-ownership.md)): save schema 7, edit regions v2.
- Untouched overworld base terrain is regenerated from seed and immutable
  generation contract. Persist mutations, player-created objects, stable
  surface/object identities and required caches, never a streaming reroll.
- Persist each portal's monotonic visit sequence and the exact pending/active
  `DungeonRunState`; closed runs remain immutable claim/history records.
- Post-R4 world catalogues use a separate versioned persistence boundary. A
  descriptor stores stable world identity and immutable seed; deletion requires
  explicit UI confirmation and never targets rebaseline or legacy save paths.
