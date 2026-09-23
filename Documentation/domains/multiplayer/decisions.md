# Decisions

- M7 does not block local Entity/Mob implementation. Local records still carry
  stable IDs/revisions and explicit authority seams so M7 can add host-owned
  spawn, AI, damage, sender binding, reconnect and duplicate prevention.

- R2: protocol 2 removes all legacy resource/action arguments; preserve
  sender binding, exact schema, bounded packets/rate/replay and private records.
  Custom SceneMultiplayer must have an initialized root. Loopback peers within
  one process are transport evidence, not M7 playable/separate-process acceptance.

- Co-op remains a product goal.
- Shared world and private player state are separate.
- Server/host owns canonical mutations and rewards.
- Server/host owns health, rift-energy and stamina transitions; clients receive
  bounded personal snapshots and cannot submit trusted resource values.
- Host migration is not claimed without a tested implementation.
- A new resource model must define its own replication contract; the legacy
  inventory/storage payload is not retained as compatibility state.
- Server-provided world descriptors and preview metadata are an M7 authority
  contract. Before M7, a menu may only state that multiplayer is planned; it
  must not expose an apparently functional connection path.
