# Known issues

- `ENTITY-002` — `Planned`, P1: active player lacks Entity, level, XP, faction
  and persistent element state; HUD/glow presentation must not mask this gap.

| ID | Status | Issue |
|---|---|---|
| PLAYER-001 | Planned | `PlayerVitalsState` and its save/network representation are specified but not implemented. |
| PLAYER-002 | Planned | Stamina costs, recovery delay/rate and sleep/rest restoration values need data-driven balancing and tests. |
| UI-004 | Partially Implemented | Health, rift-energy and stamina slots are visually implemented, but values are placeholders and the third runtime node retains a legacy mana-oriented internal name. |
| PLAYER-003 | Planned | The current actor/save record still contains the deprecated inventory field. |
