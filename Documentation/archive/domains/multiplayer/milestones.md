# Milestones

> **Archived 2026-09-30.** Historical evidence only; it binds nothing. The
> roadmap [alpha-plan.md](../../../alpha-plan.md), [AGENTS.md](../../../../AGENTS.md) and
> [CLAUDE.md](../../../../CLAUDE.md) win; index: [archive/README.md](../../README.md).

R2 `Implemented` (2026-09-11): complete source/data/modal/payload
excision and minimal schema 3 exist; full phase gate and evidence tracked in
[R2 handoff](../../rebaseline/R2-no-inventory.md). Product milestones remain open.

- R2: remove inventory/storage verbs, fields and assertions from the transport
  without weakening sender/epoch/idempotency protections that remain useful.
- M2: define shared/private state boundaries, including private authoritative
  `PlayerVitalsState` snapshots.
- M7: implement 2–4 player authority, replication and reconnect.
- M7: define and validate authoritative server world-descriptor/preview
  metadata before enabling server catalogue, host, direct join or discovery.
- M8: run adverse-network and target-machine acceptance.

Acceptance requires duplicate, stale-revision, spoofed ownership, stamina-reset
and host-exit tests plus real multi-client sessions.
