# Current state

Status: `Implemented` minimal local schema 3; shared rift-world and private
vitals/address/run persistence remain `Planned`. R2 phase gate is tracked in
[the handoff](../../archive/rebaseline/R2-no-inventory.md).

Entity delta storage and a world-scoped PlayerEntity profile are also `Planned`.
They require a new versioned boundary; protected schema-3 and legacy files are
not migration targets.

`user://duskroot/saves/rebaseline-v3.json` holds strict clock/calendar/seed/
revision and bounded private records, no legacy resource or plot fields.
Atomic temporary-write verification, checksum, size limits, normalized JSON
integers and two verified backup generations remain. Schema 1/2 and unknown
schemas return explicit incompatibility; saving cannot replace them. The
normalized old `hearth.json` path and its suffixes reject read/write/copy before
FileAccess. No real legacy contents are inspected; preservation tests use
synthetic incompatible files. Position still resets to safe bootstrap spawn;
address persistence belongs to R3/R4, not this minimal schema.

The post-R4 local-world catalogue and `WorldDescriptor` persistence are
`Planned`. They require stable `world_id`, immutable seed, display name,
generator version, creation time and preview version on a new versioned path.
They must preserve every existing rebaseline and legacy save byte-for-byte.

## User settings and loading

User Settings storage is `Planned`, separate from the `Implemented` minimal
schema-3 local save. The [shell contract](../ui-and-input/decisions.md#2026-09-12--application-shell-contract)
specifies version/validation/draft/application/commit; runtime begins only after
accepted R4. No Settings migration or world-save migration was implemented.
Current load_session reads schema 3 synchronously and resets to bootstrap spawn;
it does not restore addressed chunks or implement world loading. Backup-generation
transaction semantics remain CQ-03; per-file atomic writes are not a transaction
across all generations. New Settings/catalogue/load checks remain NOT_RUN.
