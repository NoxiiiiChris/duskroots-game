# Milestones

- Entity/player foundation — `Planned`: add identity, revision, level 1–100,
  XP, faction and primary element without regressing movement or presentation.
- Character setup — `Planned`, post-R4 application shell: persist world-scoped
  player Entity, base element and permitted accent nuance.

- M1 (`Partially Implemented` overall): implement and validate
  `PlayerVitalsState`, authoritative resource transitions, HUD binding and
  private-player snapshot persistence.
- M6 (`Planned`): integrate combat damage, protection, magic and balancing.
- M7 (`Planned`): replicate personal authoritative snapshots and prevent
  reconnect/reset exploits.
- M8 (`Planned`): accessibility, save migration and target-hardware QA.

M1 player-state acceptance requires finite bounds, atomic revision changes,
running/action stamina costs, zero-stamina fallback, delayed recovery,
sleep/rest restoration, save/load/reconnect behavior and negative tests. A
visual HUD bar alone is not acceptance.
