# Known issues

- `ENTITY-001` / `ENTITY-002` — `Planned`: no versioned Entity delta store or
  world-scoped PlayerEntity profile exists. Protected schema-3/legacy paths
  must remain untouched.

| ID | Status | Issue |
|---|---|---|
| SAVE-001 | Partially Implemented | New shared-world schema remains undefined; private `PlayerVitalsState` is specified but not implemented in the save schema. |
| SAVE-002 | Planned | Online reconnect ownership and credentials remain unresolved. |
| SAVE-003 | Implemented | Strict schema 3/new path, old-save protection and complete R2 gate PASS; see handoff. |
| SAVE-004 | Planned | No architecture-v2 seed/contract, mutation overlay, stable surface/object ID or active-dungeon-run persistence exists. |
| SAVE-005 | Planned | No versioned local-world catalogue or `WorldDescriptor` persistence exists; protected prior saves must remain untouched. |
