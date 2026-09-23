# Known issues

- Entity network authority is `Planned` for M7. This does not block local M4/M6
  Entity implementation, but reconnect/duplicate/spoof tests remain required.

| ID | Status | Issue |
|---|---|---|
| NET-001 | Partially Implemented | Existing ENet groundwork is not a playable co-op slice. |
| NET-002 | Planned | Authenticated reconnect and host migration are unresolved. |
| NET-003 | Implemented | Protocol 2 legacy-field removal passes 32 loopback checks and R2 gate; product co-op remains Planned. |
| NET-004 | Planned | No authoritative server world-catalogue, preview metadata, host, direct join or discovery contract exists before M7. |
