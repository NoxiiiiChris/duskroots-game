# Milestones

- M2: define persistent portal IDs, `WorldAddress` and world-facing entrance state.
- M5: reserve and generate runs from world seed, portal ID and visit index;
  persist exact active state and validate gameplay-graph reachability.
- M5 presentation: visible portals, dungeon structures, props, magic and
  effects use sprites, tiles, sheets, decals or masks; this does not alter
  `WorldAddress`, reservation, visit sequencing or exact-run persistence.
- M7: replicate portal/run state and prevent duplicate co-op claims.

Acceptance requires `DUN-01..04`: atomic reservation, stable active-run resume,
a fresh deterministic run after closure, durable visit sequencing, reachable
layouts and duplicate-claim prevention across save/load/reconnect.
