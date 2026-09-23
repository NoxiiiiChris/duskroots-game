# Decisions

- Stable `RiftDungeonId` identifies a persistent `RiftPortal`.
- The authority reserves `DungeonRunId` and seed atomically from world seed,
  portal ID and monotonic visit index before activation.
- `Pending`/`Active` runs resume exactly across save/load/reconnect. Leaving or
  completion closes the run; the next visit creates a fresh complete instance.
- Closed-run claims and shared discoveries remain authoritative and idempotent.
- Generation validates a reachable gameplay graph. Bounded anti-repeat may
  reduce immediate repetition but may never reroll an active run.
- Future carried-resource/progression state survives according to its owning
  contract; this does not restore the deprecated inventory implementation.
